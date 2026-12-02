# Environment v7: RunService con frames virtuales acotados

Continuación de [v6](ENVIRONMENT_V6_ES.md). **No implementa todas las APIs de Roblox ni sustituye su motor.** Esta revisión corrige el registro de callbacks de RunService y añade un scheduler local probado para un subconjunto de sus bindings y eventos. No añade comandos al bot.

## Bindings funcionales

- `BindToRenderStep(name, priority, callback)` conserva el binding sin ejecutar el callback al registrarlo. Prioridades numéricas menores se procesan antes.
- Reenlazar un nombre sustituye su registro, sin acumular callbacks. `UnbindFromRenderStep` lo elimina; un nombre ausente no produce una llamada ficticia.
- La lista se captura por frame. Desenlazar o sustituir un binding antes de su turno evita ejecutar el registro viejo de esa captura. Un binding nuevo se observa a partir del siguiente frame.
- `BindToAnimation` y `BindToSimulation` devuelven conexiones locales desconectables. Admiten `StepFrequency.Hz60`, `Hz30`, `Hz15`, `Hz10`, `Hz5`, `Hz1`; por defecto Hz30 y prioridad 2000.
- Los callbacks seriales de cada fase se ordenan por prioridad. Las conexiones desconectadas se recolectan y liberan su slot de binding.
- `IsResimulating()` devuelve false en este perfil local, que no implementa rollback.

Los nombres de render se limitan localmente a 1–128 bytes, las prioridades a enteros signed de 32 bits y los bindings activos combinados a 256. La validación ocurre antes de sustituir un registro existente.

## Señales y esperas de frame

Se soporta entrega local para:

- `PreRender`
- `RenderStepped`
- `PreAnimation`
- `Stepped`
- `PreSimulation`
- `PostSimulation`
- `Heartbeat`

Conectarlas ya no dispara inmediatamente un callback con argumentos fabricados. Conservan identidad, estado de conexión, `Once()` y desconexión. Las esperas de estas señales se resuelven contra un frame virtual observado: devuelven deltaTime; `Stepped:Wait()` devuelve time y deltaTime. No se generaliza esta garantía a Wait de otras familias de señales.

El reloj usa 60 Hz fijos. Las frecuencias seriales se derivan de ese reloj, con vencimientos relativos al registro. El orden local probado es PreRender → bindings de render → RenderStepped → PreAnimation → bindings de Animation → Stepped → PreSimulation → bindings de Simulation → actualización física/tweens local del intervalo pendiente → PostSimulation → Heartbeat. **Ese orden y ese deltaTime son decisiones del modelo, no certificación de las fases nativas.**

Las esperas desde tareas diferidas se reanudan con el scheduler existente. Un coroutine de transform no suspendible que intenta esperar sigue siendo rechazado por su API de origen; se recolecta su waiter cerrado en lugar de mantener frames ficticios pendientes.

## Progreso de tiempo y finalización

El reloj solo produce frames cuando hay bindings, suscripciones activas o waiters y el scheduler avanza tiempo. Al reactivarse después de un período inactivo no inventa todos los frames omitidos.

Los bindings de frame por sí solos **no mantienen vivo un trabajo terminado**. Si existen tareas diferidas, timers de usuario o Debris pendientes, el reloj puede avanzar durante esos intervalos. Se elimina el avance artificial previo de 100 segundos al finalizar el cuerpo principal; el scheduler drena defers vencidos y después avanza hasta cada timer realmente pendiente. Las regresiones de tareas, Debris, MemoryStore y tweens siguen comprobadas por la suite.

En empates, el scheduler local procesa Debris antes de un frame y un frame antes de una tarea de usuario con el mismo deadline. No se promete ese orden fuera del analizador.

## Límites y fallos

- Máximo de 240 frames observados y 4096 invocaciones de callbacks de frame por trabajo.
- Máximo de 128 waiters simultáneos en este subconjunto.
- Un error en un callback se aísla, se marca como fallo y permite observar los demás bindings.
- Un callback que se suspende se cierra y se diagnostica; no se finge que terminó. Una espera de frame dentro de uno de estos callbacks se rechaza explícitamente.
- Al agotar el presupuesto, se emite `ENGINE STEP LIMIT REACHED`, se detiene la entrega de nuevos callbacks de frame y el script puede continuar con su traza marcada como **parcial**. Una nueva espera de frame que no pueda satisfacerse no devuelve éxito ficticio.
- Un error posterior del coroutine principal tiene prioridad sobre el aviso de presupuesto.

Leer/usar las señales de frame o los bindings emite el aviso de motor simulado. El runner y el CLI conservan estado parcial; los cuerpos de funciones no recuperados continúan marcados como no observados.

## Qué queda fuera

No hay renderizado real, VSync, medición de FPS nativo, múltiples Actor VMs, ejecución paralela, sincronización de propiedades, predicción/rollback, autoridad de servidor, permisos de Studio/plugin ni cierre automático de bindings al destruir el Script que los creó. Las variantes `BindToAnimationParallel` y `BindToSimulationParallel` siguen sin implementación nativa; no se simula concurrencia mediante llamadas seriales bajo sus nombres.

Las APIs de predicción, pausa/control de Studio, versiones/canales del cliente y demás métodos no incluidos aquí conservan sus limitaciones anteriores. El solver físico y los tweens siguen siendo los modelos locales previos. No se certifica su equivalencia bajo las fases de este scheduler ni el comportamiento de todos los casos reentrantes. El orden de empate entre bindings se estabiliza por registro localmente, aunque el contrato nativo no lo garantiza.

## Verificación

```bash
python -m pytest -q
```

**464 passed, 11 skipped, 39 subtests passed**, incluyendo 31 pruebas nuevas. Log completo: `docs/environment_v7_tests.txt`. No se presentan los tests omitidos como verificados.

Inventarios regenerados: `docs/environment_surface_v2.json` y `docs/environment_api_catalog.json`. Coincidencias de nombres Function: 494; sin coincidencia explícita: 3161. YieldFunction: 4 y 25. Cero asignaciones duplicadas. Estos números **no** miden cobertura funcional: el inventario sigue distinguiendo metadata de implementación y no afirma que todas las APIs funcionen.

No se han probado un cliente Roblox, una sesión Discord conectada ni Docker en esta revisión. Se mantienen las regresiones y el filtrado que deja solo el banner Catmio como comentario en la salida.

Contrato consultado: [RunService, documentación oficial](https://create.roblox.com/docs/reference/engine/classes/RunService). Las pruebas verifican el modelo local descrito, no la conformidad de un cliente Roblox real.
