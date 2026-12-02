# Environment v2: servicios con estado y consultas coherentes

Documento histórico de v2. La revisión actual y su inventario regenerado están descritos en [ENVIRONMENT_V3_ES.md](ENVIRONMENT_V3_ES.md).

Esta es una actualización acumulativa del envlogger. No añade comandos al bot: la interfaz sigue siendo `.l`. No convierte el mock en Roblox 1:1 ni promete recuperar cualquier VM.

## Cambios de esta tanda

### CollectionService y tags

- Una única implementación por método: eliminadas las definiciones duplicadas que sobrescribían `GetTagged` y las señales de tags.
- Señales Added/Removed estables por tag y con suscripciones funcionales, sin eventos ficticios al conectar.
- `AddTag`/`RemoveTag` de Instance y CollectionService comparten el mismo estado.
- Las operaciones duplicadas no vuelven a emitir el mismo cambio.
- `GetTagged` solo incluye instancias etiquetadas descendientes del DataModel representado, no objetos sueltos ni destruidos.
- Entrar/salir del DataModel con un árbol previamente etiquetado emite las señales correspondientes. Moverlo dentro del mismo DataModel no vuelve a emitirlas.
- Consultas que devuelven listas nuevas; modificar una lista de resultados no modifica el registro.

Esto cubre las señales por instancia/tag descritas, no todas las APIs nuevas de colecciones ni el orden exacto de eventos y reentrancias del motor.

### Jerarquía y consultas

- Implementados `FindFirstAncestor`, `FindFirstDescendant`, `GetActor` y `FindService` dentro del modelo local.
- `FindFirstAncestorWhichIsA` recorre toda la cadena de herencia, no solo un nivel.
- Búsqueda de hijos, recorridos y asignación de clones mediante estructuras iterativas; prueba de un árbol de 300 niveles.
- `GetChildren` del DataModel ya no fabrica servicios duplicados. Enumera los objetos conocidos del mock; no representa todos los servicios presentes en un cliente real.
- `GetDescendants` ya no crea animaciones por el nombre `Animate` ni muta el árbol al consultarlo.
- Una propiedad, método o evento nativo tiene prioridad sobre un hijo con el mismo nombre; el hijo sigue accesible mediante búsquedas explícitas.

### DataStores por trabajo, sin backend

Se corrige la colisión entre `GetAsync` de DataStore y de HTTP mediante dispatch por el estado del receptor. No se redirigen claves de DataStore hacia la ruta HTTP.

El subconjunto de DataStore ahora tiene:

- Handles reutilizados por nombre, scope y clase, con separación entre stores ordinarios, globales y ordenados.
- Copias de valores al escribir, leer y entregar valores previos a un transform; no comparte las tablas del usuario con el almacén.
- `SetAsync`, `GetAsync`, `RemoveAsync`, `IncrementAsync` y `UpdateAsync` con manejo diferenciado de `false`, ausencia y cancelación con `nil`.
- Errores de transform propagados sin confirmar el valor propuesto; un transform suspendido se rechaza y se cierra.
- Rechazo de ciclos, valores no serializables, números no finitos y arrays mixtos/dispersos en este subconjunto conservador.
- Stores ordenados con rango, sentido, páginas y snapshot local de resultados.
- KeyInfo de simulación: versiones `mock-*`, tiempos virtuales, metadata y user IDs vacíos. No son identificadores ni timestamps del backend real.

**Importante:** todo esto es estado en memoria de UN trabajo. No hay persistencia entre trabajos, red, credenciales, datos reales, permisos de servidor, consistencia distribuida, caché nativa, reintentos optimistas, presupuestos RPC ni throttling de Roblox. Las opciones y escrituras de metadata no implementadas se rechazan en vez de fingir que funcionan. Los transform se ejecutan una vez en este modelo local.

Se emite `SIMULATED BACKEND API` y el runner devuelve estado parcial, conservando la traza para que el script pueda seguir siendo observado. Ese aviso no oculta un error de ejecución posterior.

Límites locales de DataStore: profundidad 32, 10000 nodos por copia, 1 MiB agregado de strings y 1 MiB de JSON por valor; 8 MiB y 4096 registros agregados por trabajo. Son límites de este analizador, no cuotas del servicio real.

### JSON y GUID

- Eliminadas también las definiciones duplicadas de JSON/GUID.
- JSON inválido genera error en lugar de convertirse silenciosamente en `{}`.
- Validación acotada de ciclos, tipos y tamaño antes de serializar; no se reemplazan estructuras no soportadas por valores inventados.
- Este es un subconjunto JSON de datos ordinarios. No certifica todas las peculiaridades nativas de userdata, buffers, tablas mixtas, NaN o infinitos.
- GUID con representación UUID v4, bits de versión/variante y llaves por defecto. Usa el PRNG del runtime: no es una garantía de entropía criptográfica ni debe emplearse para emitir credenciales.

## Inventario de lo pendiente

`docs/environment_surface_v2.json` y `scripts/audit_environment_surface.py` inventarían las funciones del API dump frente a asignaciones explícitas de nombres en la tabla de métodos. El análisis es estático: no ejecuta la muestra ni el motor.

El inventario recoge 3655 entradas de métodos declarados en 492 clases. 3213 entradas no tienen una coincidencia de nombre explícita en esa tabla. Pueden existir aliases u otros caminos de dispatch; una coincidencia tampoco prueba semántica, tipo de receptor, permisos ni comportamiento en vivo. **No es un porcentaje de compatibilidad.** No cubre por sí solo propiedades, eventos, enums ni todas las rutas de emulación.

En esta versión no quedan asignaciones duplicadas detectadas en esa tabla. Esto evita otra clase de sobrescrituras silenciosas, pero no demuestra que todos los handlers sean correctos.

## Pruebas

Batería completa ejecutada en el proyecto actualizado:

```
python -m pytest -q
```

**337 passed, 11 skipped, 39 subtests passed.** Sin fallos en la ejecución final. Son 31 pruebas nuevas respecto de la tanda anterior de 306 pruebas pasadas.

Las pruebas usan el envlogger/Lune y procesos reales, con red desactivada en las muestras de esta tanda. Las pruebas omitidas no cuentan como verificadas. No hubo validación contra un cliente vivo de Roblox, despliegue Discord ni Docker real.

## Instalación y seguridad

Superponer los archivos del ZIP sobre el proyecto Catmio correspondiente. Es acumulativo: incluye las tandas anteriores, sin reintroducir el comando retirado. No contiene credenciales, `.env`, bases de datos, ejecutables ni dependencias instaladas. No cambia `requirements.txt`.

El directorio temporal y los límites de proceso no son aislamiento del sistema operativo. El tracer ejecuta código bajo un entorno simulado y debe desplegarse con aislamiento y restricciones de red adecuados para entradas no confiables.

No se hizo push ni despliegue. La copia original `catlog_fixed` no se modificó en código; los cambios de esta actualización están en `catlog_general` y el ZIP.
