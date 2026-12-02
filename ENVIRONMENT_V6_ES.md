# Environment v6: MessagingService y consultas de equipos/jugadores

Documento histórico de v6. La continuación está descrita en [ENVIRONMENT_V7_ES.md](ENVIRONMENT_V7_ES.md).

Continuación de [v5](ENVIRONMENT_V5_ES.md). **No están implementadas todas las APIs de Roblox.** Esta revisión añade comportamiento local probado en lugar de dar por implementadas las entradas del inventario. No añade comandos al bot ni cambia `.l`.

## MessagingService: PublishAsync y SubscribeAsync

- `SubscribeAsync` registra callbacks sin ejecutarlos y devuelve una conexión con estado `Connected` y `Disconnect()` idempotente.
- `PublishAsync` entrega mensajes únicamente a las suscripciones locales del mismo topic. No hay mensajes ficticios al suscribirse ni objetos de conexión en la jerarquía de hijos.
- Cada callback recibe `{Data, Sent}`. `Data` es una copia independiente por receptor; preservar `false` no se confunde con ausencia. Modificar el mensaje de un receptor no altera al publicador ni al resto.
- `Sent` utiliza un epoch Unix tomado al abrir el estado del trabajo, más segundos de tiempo virtual. No es un timestamp confirmado por Roblox.
- Los destinatarios se capturan al publicar. Se comprueba de nuevo la conexión antes de entregar; desconectar durante otra entrega evita una llamada todavía pendiente.
- Las publicaciones anidadas se procesan mediante una cola FIFO local, sin recursión de despacho. Las nuevas suscripciones no se añaden retroactivamente a la publicación en curso.
- Un error en un callback no impide observar el siguiente. El diagnóstico no expone el texto privado del error.
- Un callback que se suspende se cierra y se marca como fallido; no se finge que terminó ni se reanuda posteriormente.

### Límites y diferencias deliberadas

Es una simulación **sin red, de un solo trabajo**. No hay servidores externos, persistencia, acuse del backend, entrega best-effort real, latencias de red, control de autoridad de servidor, cuotas nativas por minuto ni desconexión automática al destruir el Script que creó una suscripción.

El despacho es síncrono dentro del modelo local y FIFO para publicaciones anidadas; no reproduce el orden/concurrencia nativo. No se permiten callbacks suspendibles. Los `task.spawn` u otras operaciones que un callback cree explícitamente siguen el scheduler general existente, no una cola de Roblox MessagingService.

Límites locales:

- Topics UTF-8 válidos de 1–80 **bytes**, no una certificación del conteo de caracteres nativo.
- Mensajes no nulos de hasta 1024 bytes serializados, mediante el subconjunto conservador de valores de DataStore. Ciclos, funciones y tipos no serializables se rechazan antes de entregar.
- 128 suscripciones activas, con recolección de las desconectadas al operar de nuevo.
- 1024 publicaciones, 4096 entregas y 128 publicaciones pendientes por trabajo.

Los errores de presupuesto interrumpen la operación afectada; no se promete una transacción distribuida ni rollback de callbacks ya ejecutados.

Usar el servicio mantiene el aviso de backend simulado. Los cuerpos de callbacks no recuperados se siguen marcando como no observados en la salida, aunque se hayan observado efectos de alguna invocación. El resultado permanece **parcial**; no se reemplaza el cuerpo original por una recuperación inventada.

## Teams y Players: consultas y asignación local

- `Teams:GetTeams()` devuelve únicamente los Team hijos directos representados del servicio, en una lista nueva. Excluye carpetas y equipos anidados bajo ellas.
- `Players:GetPlayers()` devuelve los Player hijos directos representados. No crea un usuario si la lista está vacía, no devuelve siempre únicamente LocalPlayer y no altera el árbol al consultar.
- `Team:GetPlayers()` comparte el nombre de handler pero despacha por clase: filtra jugadores activos en ese equipo y excluye neutrales.
- `GetPlayerByUserId` busca en todos los jugadores locales representados, no solo LocalPlayer.
- `GetPlayerFromCharacter` compara la identidad de los modelos Character conocidos; una consulta sin coincidencia devuelve `nil`, no un Player fabricado.
- Las consultas devuelven listas independientes y respetan los cambios reales de Parent y destrucción de jugadores.

### Team, TeamColor, Neutral y señales

La asignación local de `Player.Team` valida Team o nil, sincroniza su color y deja de ser neutral al asignar un equipo. Asignar nil activa Neutral. Cambiar `Player.TeamColor` selecciona el primer equipo hijo directo de Teams con el color correspondiente, o deja al jugador neutral si no existe coincidencia.

`Player.Neutral=true` conserva Team y TeamColor, pero lo excluye del conteo activo. Cambios de las propiedades sincronizadas emiten las señales de propiedad implementadas. `Team.PlayerAdded` y `Team.PlayerRemoved` ya no ejecutan el callback al conectarlo; se emiten ante transiciones locales efectivas de asignación/neutralidad o al entrar/salir un Player del servicio Players. Reasignar el mismo estado no duplica eventos.

Los colores se validan como BrickColor. El valor inicial local de TeamColor en estos getters es White. Un equipo activo para estas consultas debe estar directamente bajo Teams, y el jugador directamente bajo Players.

### Lo que NO implementa esta revisión

No reproduce autobalanceo, asignación automática al unirse por `AutoAssignable`, party matching, spawn locations, UI, color de personajes, replicación, permisos o todas las relaciones de lifecycle nativas de equipos. No propaga automáticamente a los jugadores un cambio posterior de `Team.TeamColor`. No se certifica el orden de señales bajo reentrancia ni el comportamiento de eliminar/reparentar el propio equipo. Las señales usan el modelo inmediato existente, no el sistema diferido completo del motor.

`RebalanceTeams` sigue sin un handler funcional. La documentación oficial lo considera obsoleto y no fiable: esta revisión no inventa un balanceador bajo ese nombre. Las otras familias de eventos de Players y Character conservan sus límites anteriores.

## Diagnósticos y regresiones

Un error del coroutine principal tiene prioridad sobre avisos anteriores, incluidos los de cuerpo de callback no observado. Un aviso de suscripción ya no puede ocultar un fallo posterior del script.

Las pruebas históricas del fallback de APIs desconocidas ahora usan `PhysicsService:IkSolve/LocalIkSolve`, todavía no implementados, en lugar de exigir que los métodos de MessagingService recién implementados sigan siendo desconocidos.

Inventarios regenerados: `docs/environment_surface_v2.json` y `docs/environment_api_catalog.json`. Continúan distinguiendo metadata, coincidencia de nombre y ausencia de handler; no son una medida de fidelidad funcional. Function: 491 entradas con coincidencia y 3164 sin coincidencia; YieldFunction: 4 y 25 respectivamente. Ninguna asignación duplicada de métodos.

## Verificación

```bash
python -m pytest -q
```

**433 passed, 11 skipped, 39 subtests passed**, incluyendo 24 pruebas nuevas. Log: `docs/environment_v6_tests.txt`. Los omitidos no se presentan como verificados.

Se mantiene la salida con únicamente el banner Catmio como comentario y las regresiones anteriores de extracción/envlogger. No se han probado un cliente Roblox, una sesión Discord conectada ni un despliegue Docker.

Contratos consultados: documentación oficial de [MessagingService](https://create.roblox.com/docs/reference/engine/classes/MessagingService), [Teams](https://create.roblox.com/docs/reference/engine/classes/Teams) y [Team](https://create.roblox.com/docs/reference/engine/classes/Team). Las pruebas verifican exclusivamente el modelo local descrito.
