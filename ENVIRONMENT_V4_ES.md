# Environment v4: colas MemoryStore y Debris

Documento histórico de v4. La revisión posterior está descrita en [ENVIRONMENT_V5_ES.md](ENVIRONMENT_V5_ES.md).

Actualización sobre [v3](ENVIRONMENT_V3_ES.md). No añade comandos al bot: se mantiene `.l`. Son modelos locales comprobados con Lune; no completan todo Roblox ni recuperan automáticamente cualquier VM.

## MemoryStoreQueue

Implementados `GetQueue`, `AddAsync`, `ReadAsync`, `GetSizeAsync` y `RemoveAsync` dentro del modelo de un trabajo:

- Estado compartido por nombre de cola, separado del de mapas hash y ordenados. Los handles locales se reutilizan por nombre y timeout de invisibilidad; dos handles con distintos timeouts comparten los ítems, pero no su configuración de lectura.
- Prioridad numérica descendente y FIFO cuando la prioridad coincide.
- Copias de los valores al añadir y leer, preservando `false` y rechazando ciclos o tipos no serializables.
- Expiración perezosa por reloj virtual: afecta tanto a ítems visibles como reservados.
- Lecturas no destructivas: crean un recibo de simulación y ocultan el lote durante el timeout de invisibilidad del handle lector.
- `allOrNothing` no reserva un lote incompleto. Una lectura vacía devuelve una lista vacía y `nil` como recibo en este modelo.
- `GetSizeAsync()` incluye reservados; `GetSizeAsync(true)` solo cuenta los disponibles.
- `RemoveAsync` confirma únicamente el lote de un recibo todavía vigente de esa cola. Recibos desconocidos, caducados, ya usados o de otra cola no borran ítems. Un recibo viejo no elimina una reserva posterior.
- Los recibos activos se escriben en la traza mediante la variable devuelta por `ReadAsync`, no mediante un identificador ficticio de backend.
- Se liberan tanto los registros vencidos como las referencias de sus lotes, aunque la invisibilidad original todavía no haya terminado.
- Dispatch por receptor de `GetSizeAsync` y `RemoveAsync`: se preservan las rutas de mapas y DataStore.

### Esperas y límites

`waitTimeout=0` hace una lectura inmediata. Las esperas finitas de hasta 60 segundos usan el scheduler virtual: reintentan cada dos segundos y también al alcanzar un último intervalo parcial. Así pueden observar productores programados con `task.delay`/`task.defer`, sin esperar tiempo real.

El valor nativo por defecto, `-1`, permite leer si ya hay suficientes ítems. Si exige esperar, **se rechaza la espera indefinida** con un error explícito. No se devuelve éxito ficticio, no se bloquea indefinidamente al analizador y no se simula un productor remoto. Una espera finita fuera del scheduler también se rechaza.

Límites locales, no certificación de cuotas nativas:

- De 1 a 100 ítems solicitados por lectura.
- Hasta 256 handles de cola por trabajo.
- Nombres de 1–128 bytes; expiración e invisibilidad enteras de 0–3888000 segundos.
- 32 KiB serializados por ítem, con la validación conservadora de datos de v2/v3.
- 8 MiB y 4096 registros agregados, **compartidos con los mapas MemoryStore**. Se recupera presupuesto al confirmar o recolectar ítems vencidos de la cola consultada.

Los recibos son identificadores locales `mock-*`, no tokens ni recibos reales. No hay red, persistencia entre trabajos, CAS distribuido, múltiples servidores, cuotas de solicitudes ni throttling de Roblox. Como en v3, usar MemoryStore emite un aviso y mantiene el resultado **parcial**; un error de ejecución posterior no queda oculto por ese aviso.

## Debris

- `AddItem` y su alias legado `addItem` programan la destrucción sin suspender al llamador. Lifetime por defecto: 10 segundos.
- Timers integrados en el reloj virtual, independientes del cupo de 50 ejecuciones de tareas de usuario. No se fabrican callbacks `task.delay` para representar el servicio.
- Destrucción mediante la misma rutina de lifecycle que `Instance:Destroy`: incluye descendientes, señales inmediatas implementadas, desconexión de suscripciones y bloqueo posterior de Parent.
- Destrucción manual previa y registros repetidos no vuelven a emitir `Destroying` de una instancia ya destruida.
- Los timers siguen existiendo si se destruye la instancia Script que los originó; también se drenan después de terminar el cuerpo principal.
- Capacidad fija de 1000 registros pendientes. Al superarla se destruye el registro más antiguo. `MaxItems` devuelve 1000 y rechaza escrituras.
- Validación del receptor, del ítem y del lifetime antes de programar. El modelo rechaza programar la destrucción de servicios protegidos, señales y valores que no sean instancias.

### Diferencias deliberadas

No hay heartbeat ni cliente real. Los lifetime no positivos se programan para el siguiente avance del scheduler; se rechazan NaN e infinitos. En empates, este scheduler procesa Debris antes de una tarea de usuario con el mismo deadline; no se afirma que sea el orden nativo. La destrucción y sus señales conservan el subconjunto inmediato de lifecycle documentado en versiones anteriores, no la semántica completa de señales diferidas o callbacks suspendibles de Roblox. El límite cuenta registros de programación locales; no se certifica la deduplicación nativa de entradas repetidas.

## Verificación de esta revisión

```bash
python -m pytest -q
```

**387 passed, 11 skipped, 39 subtests passed**, incluyendo 30 pruebas nuevas. Log conservado en `docs/environment_v4_tests.txt`. Los tests omitidos no se presentan como verificados. Se mantienen las regresiones de Volt/Orvyn, la extracción genérica y la salida con únicamente el banner Catmio como comentario, preservando `--` dentro de strings.

Inventario estático regenerado mediante:

```bash
python scripts/audit_environment_surface.py docs/environment_surface_v2.json
```

La ruta se conserva por compatibilidad. Resultado: 3655 entradas declaradas de métodos; 465 con coincidencia de nombre, 3190 sin handler explícito coincidente y ninguna asignación duplicada de métodos. **Esto no mide cobertura funcional ni conformidad**: sigue habiendo APIs no implementadas y diferencias de semántica.

No se han probado un cliente Roblox, un bot Discord conectado ni un despliegue Docker en esta revisión.

## Contratos consultados

Documentación oficial de [MemoryStoreQueue](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreQueue), [MemoryStoreService](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreService) y [Debris](https://create.roblox.com/docs/reference/engine/classes/Debris). Las pruebas verifican el modelo local descrito, no el backend real.
