# Primera tanda: jerarquía, ciclo de vida y señales

La actualización más reciente está en [ENVIRONMENT_V2_ES.md](ENVIRONMENT_V2_ES.md).

## Interfaz

Se elimina el alias/comando `.static` añadido en la actualización anterior. El bot conserva `.l` y los comandos que ya existían. No se añade ningún comando nuevo. La extracción estática interna preexistente sigue disponible como etapa del pipeline, no como comando del bot.

## Cambios implementados en main.luau

- `IsDescendantOf` y `IsAncestorOf` consultan el grafo de padres. Ya no devuelven siempre `true`.
- Las señales y conexiones internas no aparecen como hijos en `GetChildren`/`GetDescendants`.
- Las transiciones de `Parent` comparten una operación de actualización de jerarquía.
- `ChildAdded`, `ChildRemoved`, `AncestryChanged`, `DescendantAdded`, `DescendantRemoving` y `Destroying` pasan a ser señales funcionales: sus callbacks se suscriben y se ejecutan por las operaciones implementadas, no por el simple hecho de conectar.
- La señal de propiedad `Parent` se emite una vez por transición efectiva. Reasignar el mismo padre no vuelve a emitirla.
- `Clone` copia el árbol de instancias, omite ramas no archivables, separa atributos/tags y reasigna referencias internas como `Model.PrimaryPart` y `ObjectValue.Value`. Las referencias externas siguen apuntando al objeto externo.
- `Destroy` destruye recursivamente, bloquea la reasignación posterior de `Parent` en los descendientes y desconecta sus suscripciones. Una segunda destrucción no repite `Destroying`.
- `ClearAllChildren` destruye los árboles hijos, sin destruir el contenedor.
- `Remove` se diferencia de `Destroy`: separa el árbol sin bloquearlo ni destruirlo.
- Las conexiones `Connect` y `Once` quedan registradas para la limpieza. Los callbacks inválidos se rechazan y una conexión desconectada no se ejecuta desde un snapshot de emisión ya creado.
- Las señales obtenidas tras destruir una instancia no generan conexiones activas dentro del subconjunto implementado.

La clonación de este cambio cubre propiedades y referencias de instancias, atributos, tags y jerarquía. No certifica la copia de todo estado interno de todas las clases del motor; por ejemplo, no se presenta como validación del estado nativo de física, audio, render o splines.

## Evitar éxitos falsos

Un fallo en un callback observado se registra como `SIGNAL CALLBACK ERROR` y produce estado parcial, sin revelar su contenido privado en el estado público. Otros handlers y el hilo principal pueden continuar.

Si se usa el fallback genérico de un método nativo no implementado, se registra `UNSUPPORTED MOCK API`. La llamada observada se conserva en la traza, pero su proxy de retorno no se presenta como una emulación verificada ni permite marcar el resultado como completo. El runner y el router reconocen ambas condiciones.

Esto no identifica todas las aproximaciones históricas: algunas APIs existentes ya tienen implementaciones parciales y no pasan por ese fallback.

## Verificación realizada

Se ejecutó la batería completa del proyecto actualizado:

```
python -m pytest -q
```

**306 passed, 11 skipped, 39 subtests passed.** Sin fallos en la ejecución final. Se añadieron 16 pruebas del ciclo de vida, señales, límites de fidelidad y retirada del comando. Las pruebas corren por el envlogger y Lune reales, con red desactivada para sus muestras; no son comparaciones contra un cliente vivo de Roblox.

No se probaron despliegue real de Discord, Docker, física/render nativos ni servicios de backend de Roblox. Las pruebas omitidas no cuentan como verificadas.

## Lo que NO promete

No es Roblox 1:1 ni un dumper universal. Sigue siendo un entorno simulado con un subconjunto de señales inmediatas: el orden exacto de eventos y reentrancias, `SignalBehavior` diferido, scheduling, conexiones paralelas, `Wait`, replicación, física, render, permisos y servicios remotos no quedan certificados por estos cambios. Tampoco se ha completado la desvirtualización de Soteria ni la de cualquier VM arbitraria.

El directorio temporal y los límites del proceso NO sustituyen el aislamiento del sistema operativo al ejecutar muestras no confiables. El tracer heredado debe desplegarse con aislamiento y política de red apropiados.

## Instalación

El ZIP es una actualización acumulativa para superponer sus archivos sobre Catmio. Incluye también las mejoras estáticas anteriores, pero con la interfaz del bot corregida y sin `.static`. No contiene credenciales, `.env`, bases de datos, ejecutables ni dependencias instaladas. No cambia `requirements.txt`.

No se hizo push ni despliegue. La copia original `catlog_fixed` no se modificó; los cambios están en `catlog_general` y en este paquete.
