# Environment v3: MemoryStore local y enlaces de acciones

Documento histórico de v3. La revisión posterior está descrita en [ENVIRONMENT_V4_ES.md](ENVIRONMENT_V4_ES.md).

Actualización acumulativa sobre [v2](ENVIRONMENT_V2_ES.md), las mejoras de jerarquía y la extracción genérica interna. No añade comandos al bot ni cambia `.l`. No es Roblox 1:1 ni una desvirtualización universal.

## MemoryStore

Subconjunto implementado y probado con el runtime Lune del repositorio:

- `GetHashMap` y `GetSortedMap`: handles estables por nombre y clase, aislados por trabajo.
- `GetAsync`, `SetAsync`, `RemoveAsync`, `UpdateAsync`: dispatch por receptor, sin sobrescribir las implementaciones de DataStore ni la ruta HTTP.
- Copias independientes al almacenar, leer y transformar. `false` no se confunde con ausencia; devolver `nil` cancela una actualización.
- `SetAsync` distingue inserción (`false`) y reemplazo (`true`). Los mapas ordenados devuelven valor y sort key; los hash maps devuelven solo el valor.
- Expiración perezosa por reloj virtual: un registro con TTL cero ya está vencido al consultarlo. Reescribir renueva su TTL.
- Transform ejecutado una vez: sus errores, suspensión o resultado inválido no confirman la nueva escritura. No se ejecuta una función devuelta por el transform para intentar serializarla.
- `GetRangeAsync` con sentido, límite y cotas exclusivas; orden numérico, después strings y después entradas sin sort key, con clave como desempate.
- `GetSizeAsync` excluye entradas vencidas del mapa consultado.
- `ListItemsAsync`, `GetCurrentPage` y `AdvanceToNextPageAsync`: snapshot local, páginas y copias profundas independientes. El orden alfabético de las páginas hash es una decisión determinista del mock, **no** una garantía del servicio real.

### Límites y diferencias

Estado exclusivamente en memoria de **un trabajo**, sin conexión a Roblox ni persistencia. No se implementan colas, expiración activa, CAS distribuido, conflictos concurrentes, reintentos, cuotas de solicitudes, throttling ni permisos reales. Los vencimientos se recolectan al operar sobre el mapa afectado; el presupuesto local es conservador respecto a otros mapas todavía no consultados.

Límites del analizador: nombres/claves de 1–128 bytes; TTL entero de 0–3888000 segundos; 32 KiB por valor serializado más su sort key; 8 MiB y 4096 registros agregados por trabajo; páginas/rangos de 1–200 entradas. Se hereda la validación conservadora de valores de DataStore: profundidad 32, 10000 nodos, sin ciclos ni valores no serializables. Estas restricciones no certifican las cuotas exactas del backend.

El diagnóstico `SIMULATED BACKEND API: MemoryStore` obliga a devolver estado **parcial** sin descartar la traza. Un error de ejecución posterior tiene prioridad sobre ese aviso.

## ContextActionService

- `BindAction`, `BindActionAtPriority` y el alias legado `BindActionToInputTypes` conservan argumentos y estado sin ejecutar el callback durante el registro.
- `GetBoundActionInfo` y `GetAllBoundActionInfo` devuelven copias de las listas de inputs, prioridad, orden de registro, solicitud de botón y descripción.
- Reenlazar un nombre sustituye su registro; `UnbindAction` y `UnbindAllActions` eliminan los enlaces locales.
- `SetDescription` actualiza la descripción del enlace.
- En este perfil desktop `TouchEnabled` es falso: `GetButton` devuelve `nil`; `SetTitle`, `SetImage` y `SetPosition` se registran, pero no fabrican UI ni modifican metadatos de un botón inexistente.
- Validación de callback, tipos de input y prioridad antes de sustituir el enlace. Límites locales: 512 enlaces y 64 inputs por enlace.

**No hay entrega real de teclado/táctil, procesamiento de prioridades/Sink/Pass, cancelación de inputs activos ni acciones de núcleo.** `stackOrder` es un contador local de registros. El callback no observado se marca explícitamente y el runner devuelve estado parcial, en vez de fingir haber recuperado su cuerpo. No se afirma equivalencia del motor ni del orden de eventos nativo.

## Validación adicional de Instance

`SetAttribute` rechaza valores no soportados y nombres vacíos o de más de 100 bytes; `GetAttribute` exige string. No se afirma validación exhaustiva de todas las reglas de nombres nativas. `GetPropertyChangedSignal` rechaza métodos y nombres inexistentes, también cuando no hay suscriptores.

## Verificación

Ejecutado desde la raíz del repositorio:

```bash
python -m pytest -q
```

Resultado de esta revisión: **357 passed, 11 skipped, 39 subtests passed**. Incluye 20 pruebas nuevas de v3 y las regresiones previas; no implica que los 11 tests omitidos hayan sido verificados.

No se han probado un cliente real de Roblox, un bot Discord conectado ni un despliegue Docker en esta revisión. Se preservan el caso Volt auditado, Orvyn y el filtrado léxico que deja únicamente el banner Catmio como comentario en la salida.

El inventario conserva su ruta estable `docs/environment_surface_v2.json`, pero está regenerado contra el `main.luau` actual:

```bash
python scripts/audit_environment_surface.py docs/environment_surface_v2.json
```

Resultado estático: 3655 entradas declaradas de métodos, 459 con coincidencia de nombre y 3196 sin handler explícito coincidente; ninguna asignación duplicada en la tabla de métodos. **Coincidir por nombre no mide cobertura funcional** y las entradas ausentes no equivalen a una lista completa de trabajo pendiente.

Referencias de contratos consultadas: documentación oficial de [MemoryStoreHashMap](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreHashMap), [MemoryStoreSortedMap](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreSortedMap) y [ContextActionService](https://create.roblox.com/docs/reference/engine/classes/ContextActionService). Las pruebas son del modelo local, no pruebas de conformidad contra esos servicios.
