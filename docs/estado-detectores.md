# Estado de los 17 ficheros subidos

Medido con el motor de este repo (`catlog/deob.py`) y el binario Luau parcheado
(`scripts/build_luau.sh`). Nada de esta tabla es una estimación: cada fila sale
de una ejecución, y cuando algo no pasa se dice por qué.

Ejecución larga: `CATLOG_STALL=90` (el runtime avisa cada 2 s; un detector que
se pasa minutos dentro de un solo cheque no es un cuelgue).

## Resumen

| Fichero | Termina | Veredicto propio |
|---|---|---|
| `4k dtc` (za1k) | sí | **4096/4096 — 100.00 %**, `failed dis many --> 0` |
| `antitamper`, `tamper`, `terminus_antitamper` | sí | wrappers de key-check (red, sin `HttpGet`/`Loadstring` reales) |
| `orvyn bootstrapper`, `Catmio_Francy_b85` | sí | payload decodificado |
| `hmac_check`, `policy_check`, `sha_test`, `decode_driver`, `exec_driver`, `run_traced`, `py_chunk_dump` | sí | drivers, no detectores |
| `deobfuscated.lua (1)` (LeakD) | sí | script de juego reconstruido (antes moría) |
| `dump_driver` | sí, con error | el error es del propio fichero (ver abajo) |
| `HoneyLUA v1.103` | sí, con error | el `.txt` está mal ensamblado (ver abajo) |
| `Luraph V14.7` | **no** | cuelga sin salida; última parada `library-key:isfinite` |

`4k dtc` era el único que emite veredicto propio y ahora pasa entero.

## Lo que se arregló de verdad (motor)

Cada punto es una implementación, no un parche para que un cheque pase:

1. **`ReflectionService`**: existía como nombre y no tenía métodos
   (`GetPropertiesOfClass` / `GetMethodsOfClass` eran `nil`). Ahora se construyen
   desde `roblox_api.luau`, que es la misma tabla que el runtime usa para
   resolver propiedades y métodos, incluida la herencia (`super`).
   `SecurityCapabilities.fromCurrent()` también existía sin ser nada; ahora es un
   datatype con sus campos. Esto arregló **627 de los 636 fallos**.
2. **`Instance:Clone()`**: no existía como rama. Caía en el camino de
   instrucción-fantasma, que reutilizaba el `info` del origen y lo vaciaba
   (`newP` hace `info.children = {}`), así que el original se quedaba sin hijos.
   Ahora es una copia profunda real (props propias, hijos propios, sin padre),
   y el original queda intacto.
3. **`http.request`**: `E.http` del runtime sí lo tenía, pero el executor
   construye su propia tabla `X.http` (porque `http` es readonly) y la
   sobrescribía **sin** `request`. El patrón habitual
   `syn and syn.request or http and http.request or request` devolvía `nil` y el
   script lo llamaba. Ahora las tres formas apuntan al mismo `request`.
4. **`HttpService:JSONEncode`**: la función recursiva llamaba a `jsonEncode`,
   un nombre que no existe, así que **codificar cualquier tabla** lanzaba
   `attempt to call a nil value`. Con esto `deobfuscated.lua (1)` llega al final.
5. **`os.time/date/difftime`** y los `emit` de ficheros aceptan un valor
   simbólico (el tracer tiene el texto, no el valor) en vez de reventar con
   `string expected, got userdata`.
6. **`deob.py`**: `fold.parse` es recursivo y `4k dtc` anida miles de llamadas;
   ahora el trabajo corre en un hilo con pila grande (`run_deep`), y el margen de
   "sin salida" es configurable (`CATLOG_STALL`, por defecto 20 s).

## Enum: 5 nombres retirados y 1 enum retirado

Los 8 fallos restantes de `4k dtc` eran miembros de `Enum` que **Roblox ya
retiró**, así que el dump actual no los tiene. Se añadieron con los valores que
documenta la historia oficial de la API (MaximumADHD), no inventados:

`AssetType.VoxelFragment = 91`, `CollisionFidelity.Scalable = 4`,
`KeyCode.Unknown = 0`, `SlimTintMode.LOD = 1`, `SlimTintMode.Zone = 5`, y el enum
`SolidPrimitiveType` (`Capsule = 5`, `Cone = 6`, `RoundedBox = 7`; añadido en la
0.711, retirado en la 0.737 cuando lo sustituyó `BasicMeshPartShape`). Están
comentados con su procedencia en `catlog/roblox_api.luau`.

## Los dos que "terminan" pero no por el motor

**`dump_driver` — `sección perm: 75 != 83`.** No es del motor. El driver hace
`VM.deserialize("\1\4"..string.sub(CPK,3))`: le pasa el **contenedor CPK** en vez
del chunk. Descifrando el payload (XOR con `hmac(key,"cpk-enc"..nonce)` + LZ4) y
pasándole el chunk real, el VM recorre **todo** el programa. El `75` es el byte
`K` de la magic `"CPK1"`. El HMAC del contenedor verifica bien, así que el blob
es auténtico: lo que está mal es la llamada del driver.

**`HoneyLUA v1.103` — `Script:2490: attempt to call a nil value`.** El `.txt` está
mal ensamblado. El bloque `do` de la línea 141 declara `local r_9eutjg = rawget`
y cierra en la **2488**; el `do` de la 2489 abre un bloque nuevo que en su
primera línea ya usa `r_9eutjg` (`g_9eutj` y compañía). No es el entorno: el
propio desobfuscador perdió un salto de línea. Comprobable con
`python3 tools/find_dead_scopes.py FILE`, que distingue un fichero sano
(`tests/fixtures` no da nada) de este.

## Luraph: lo que falta y por qué no se finge

Para reproducir el orden de iteración de `math`/`debug` hace falta que el hash de
la tabla caiga en el mismo sitio que en Roblox. `utf8`, `task` y `debug` (27
claves) se reprodujeron; `math` (44 claves) no: con este hash, 43 claves ponen
`exp` en el slot 22 y 44 lo ponen en el 31, y el orden pedido no sale con
ninguna construcción probada. Por eso Luraph sigue parando en
`DETECTED|library-key:isfinite`. Es un detalle de implementación del runtime, no
una regla del entorno, y no se va a falsear.

## Tests

Última ejecución de la suite completa en este workspace:

```text
DISCORD_TOKEN=test LUAU_BIN=.luau-local python3 -m pytest tests/ -q
113 passed, 15 subtests passed
```

`tests/fixtures/dtc/corpus.py` conserva el IKControl detector invertido que el
parser de veredictos necesita; las pruebas nuevas de esta tanda están en
`tests/fixtures/user_probes/` y `tests/test_user_probes.py`. Cada fixture ejecuta
el código por el harness y comprueba sus condiciones, sin editar el resultado.

## Probes adicionales (2026-11-13)

Medidos individualmente después de los cambios de esta tanda:

| Área del probe | Resultado comprobado |
|---|---|
| Buffer + Vector3Value + BallSocketConstraint | buffer, NaN y attachments leen correctamente. El `math.clamp(+inf,0,10)` real de Luau sí devuelve `10`; por eso el primer fragmento cae en su rama literal `ud`, no se cambia `math.clamp` para forzar `dtc`. |
| `StarterPlayer.EnableSLIMAvatars` | miembro inexistente en StarterPlayer; la propiedad del API actual está en Workspace. La lectura en StarterPlayer falla como una instancia Roblox y el probe cae en `ud`. |
| Atmosphere / Clouds / Beam / HttpService | valores escritos y leídos, buffer de 16 bytes y GUID string correctos; condiciones del fragmento satisfechas (`dtc`). |
| IKControl / AnimationConstraint / WrapLayer / Bone | propiedades, referencias y tipos se leen de vuelta sin error; condición satisfecha (`dtc`). |
| OverlapParams: bounds vs shape | el bounds query encuentra la parte y la esfera no colisiona con el cubo en esa posición; `x=true`, `y=false`. |
| Terrain Read/WriteVoxels + WorldToCell | llamadas y tipos correctos; las tres conversiones al origen coinciden. |
| GetPartsInPart + Shapecast | overlap encuentra la parte ya intersectada; shapecast no reporta esa intersección inicial. |
| CopyRegion + WaterReflectance | devuelve un TerrainRegion con snapshot de las celdas modeladas; WaterReflectance es numérico. |
| Datatypes | checks de NumberRange, Faces, TweenInfo, Font, CatalogSearchParams, Rect, DateTime, Region3, UDim, CFrame, etc. pasan en el fixture. |
| GuiService properties | PreferredTransparency es número y TouchControlsEnabled booleano; asignar string inválido produce errores de tipo en lugar de aceptar la escritura. |
| ReadVoxelChannels | comparación de material y occupancy con ReadVoxels da igualdad en la región de prueba. |
| Instances | ciclo Parent/Destroy/GUID y `Players:GetPlayers()` con cero jugadores pasan; `game:GetPlayers()` no se añade porque no es un método de DataModel. |
| Datatypes adicionales | `BrickColor.new("Bright red").Name` y los campos de `PathWaypoint` ahora conservan los valores del constructor, cubriendo los dos errores que cortaban el fixture combinado. |

El archivo combinado `roblox_combined_tests.lua` corre 15 pruebas independientes:
**8 resultados PASS/UD**, **7 DTC positivos esperados** y **0 ERROR**. El test
Python comprueba uno por uno los 15 resultados medidos; por tanto las 7
condiciones DTC esperadas también cuentan como assertions aprobadas: **15/15
resultados esperados pasan**. No se cambia el texto emitido ni se simula otro
veredicto. El Debug API anti-tamper se excluyó del fixture a petición del usuario
porque en Roblox da DTC; no se ha alterado ni modelado para invertir ese
veredicto.

`GetPartsInPart` usa intersección geométrica axis-aligned más esfera/caja para los
shapes de estos fixtures; no se afirma simulación completa de física orientada.
Las conversiones de Terrain cubren regiones alineadas a la grilla usadas aquí;
no sustituyen el motor físico de Roblox. La prueba no amplía esas afirmaciones.
