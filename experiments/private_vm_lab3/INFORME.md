# Catmio — runtime privado, laboratorio 3

## Estado

Se implementó un **generador funcional endurecido**, no una promesa de «mejor anti-dump del mundo». Produce outputs ejecutables conservando el compilador/IR 7.15 y cambiando almacenamiento y decodificación del runtime.

**No desplegado.** No se editaron producción, `.l`, autenticación, claves, colas ni API. Los compiladores locales de bot y web se compararon con la entrega 7.15 y siguen idénticos. No se volvió a probar el sitio en vivo en esta ronda.

La petición anterior de analizar solo el sample se respetó durante aquellas auditorías. Para esta implementación se volvió explícitamente al código propio de Catmio. Los reataques incluidos operan sobre el output y no importan el compilador ni el adaptador de tests del proyecto.

## Cierres implementados

### 1. Sin XOR nativo en el runtime de VM

El laboratorio anterior quitaba XOR nativo del loader, pero las instrucciones decodificadas seguían saliendo por `bit32.bxor` durante verificación y ejecución. Ahora la VM usa helpers locales de XOR por nibbles para dos o tres operandos, también en el descifrado de strings.

El intérprete no entrega opcode/operandos a XOR nativo. Esto elimina aquella traza, no convierte XOR en criptografía secreta. Las funciones bit32 que el programa del usuario invoque expresamente mediante su entorno siguen siendo funciones del host; el resultado de cero llamadas corresponde a los fixtures y la maquinaria del runtime, no a cualquier código de usuario imaginable.

Se comprobaron las **65536 parejas de bytes** y **1002 triples de palabras**, comprobando XOR de dos y tres entradas.

### 2. Programa y parámetros fuera de buffers/records públicos

El parser deja de reconstruir el programa mediante `buffer.fromstring`. Lee sus bytes directamente del cursor a una tabla local privada. Un mapa léxico privado asocia cada prototipo con:

- Bytes de programa todavía codificados según el formato de registro.
- Claves de operandos.
- Layout de campos.
- Coeficientes de máscara por PC.
- Salt usado por strings.

Esas tablas no se entregan a primitivas host ni se añaden al prototipo que podía observarse al congelarlo. El decoder es una función local, no un método en la tabla host ni una función guardada en un record pasado por freeze.

Por tanto los hooks de `buffer.fromstring`, `buffer.readu32` y la retención del antiguo buffer de programa ya no ofrecen aquella vía. No se afirma resistencia a debug/introspección privilegiada, reescritura del source o control total del intérprete.

### 3. Sin tablas de validadores/handlers entregadas a freeze

Se atacó una versión intermedia de esta misma implementación: aunque ya no exponía buffers ni XOR, `table.freeze` recibía las tablas de funciones del verificador y dispatcher. Un hook podía envolver esas funciones antes de congelarlas.

Resultado intermedio: **16 llamadas del verificador y 14 del dispatcher capturadas**, con cero llamadas a XOR nativo. La versión se rechazó; se conservan código, sample y evidencia en `rejected_exposed_maps/`.

La implementación final mantiene privadas las tablas de validación, costes, dispatch, prototipos y constantes. No las pasa a freeze. El lector todavía puede congelar mapas de alfabeto/orden del transporte, que son datos públicos del propio output, sin callbacks de instrucciones.

**No se eliminó el verificador de bytecode.** Sigue validando todos los registros y límites antes de ejecutar. La invariancia frente al host depende ahora de no entregar referencias al almacenamiento privado, no de pedirle al propio host que congele esos objetos.

### 4. IEEE754 sin scratch buffer

La lectura de números ya no escribe ocho bytes claros en un buffer temporal ni llama a `buffer.readf64`. Reconstruye signo, exponente y fracción con aritmética local. Así se cierra también la captura de constantes numéricas por escritura/lectura de ese scratch.

Se compararon **5106 patrones binary64** con la implementación nativa: ambas señales para todos los exponentes, valores aleatorios, ceros con signo, subnormales, máximos finitos, infinitos y NaN. Los NaN se comparan como NaN, no por su payload binario; no se promete preservar ese payload.

El cierre del cursor y los límites/checksums se mantienen. No hay una promesa de borrado seguro del heap ni de ausencia de todos los valores claros durante la ejecución.

## Evidencia dinámica final

Sobre el sample propio revisado, con hooks instalados antes de cargarlo:

| Observador | Resultado final |
|---|---:|
| `bit32.bxor` | **0 llamadas** |
| `buffer.fromstring` | **0 llamadas** |
| `buffer.readu32` | **0 llamadas** |
| `buffer.writeu8` | **0 llamadas** |
| Campos de función entregados a `table.freeze` | **0** |
| Tuplas capturadas por wrappers del verificador | **0** |
| Tuplas capturadas por wrappers del dispatcher | **0** |

Además, un programa con aritmética, float, closure y string se ejecutó con XOR nativo y las primitivas de buffer (`create`, `fromstring`, `tostring`, `readu8`, `readu32`, `readf64`, `writeu8`, `fill`) sustituidas por funciones que lanzan error. Eso comprueba que el cero no se obtiene desactivando el observador o dejando de ejecutar el programa.

El observador es un harness independiente escrito para estos fixtures; no importa el compilador ni los tests del proyecto. La compatibilidad `getfenv` se implementa con un entorno explícito. No es una sandbox de sistema operativo para Lua desconocido.

## Límites reatacados: siguen abiertos

### Extracción estática — éxito

El decoder anterior dejó de reconocer el cierre de la tabla de rutas porque ya no tiene `freeze({...})`. **Eso no cuenta como seguridad.** Se adaptaron únicamente la firma de apertura y el delimitador final de esa tabla en `adapted_static_audit.py`.

El auditor adaptado vuelve a extraer el transporte, constantes, instrucciones y fuente equivalente:

```lua
return (7 + 5), (20 - 8), (19 // 2), ("PRIVATE_VM_LAB3_SENTINEL" .. "!")
```

La ejecución de la fuente recuperada coincidió con el output en los cuatro resultados y su aridad. No lee el original fuente para recuperarlo y no importa Catmio. Es conocimiento del formato, no análisis ciego ni decompilador general.

### Captura de strings activas — éxito

El hook de `table.concat` sigue viendo `PRIVATE_VM_LAB3_SENTINEL` y `!` cuando se materializan. El código debe producir strings utilizables por el programa; este cierre no vuelve invisible su valor al host.

La carga conserva las strings cifradas y la materialización sigue siendo perezosa: una constante de rama no ejecutada no se descifra por adelantado. Eso reduce exposición innecesaria, no impide capturar strings que sí se usan.

### Modificación offline con reparación — éxito

Se adaptó el mutador sample-only a la forma de la llamada y tabla de rutas del nuevo output. Cambiar el operando C de una suma para usar 19 en vez de 5, recalculando Adler del programa y Adler/FNV del envelope, **todavía permite ejecutar el sample alterado y devolver 26 en vez de 12**.

No se tocaron handlers ni verificador. Las variantes sin reparación, con solo reparación exterior y con A=0 pese a checksums reparados siguieron rechazándose. Así se conserva la distinción entre integridad estructural y autenticación del contenido.

El formato serializado continúa siendo 7.15 y sus parámetros siguen embebidos. Estas mejoras se centran en **exposición dinámica de primitivas**, no en autenticación frente a un adversario capaz de regenerar el archivo. No se añade un hash/clave local para simular una garantía que no existe.

## Tests y regresión

- **40 tests del laboratorio aprobados**: 26 del lector (tres adaptados al nuevo almacenamiento/float) y 14 del runtime privado.
- Incluyen reataques, rechazo de bytecode inválido, corrupción, reparación offline como contraejemplo, strings activas observables y equivalencia del fixture recuperado.
- Regresión seleccionada final con el generador experimental: **193 passed, 10 deselected, 239 subtests passed en 101,93 s** (`semantic_regressions_final.txt`). No es la suite completa de producción.
- El runner cubre nueve suites semánticas/verificador. Excluye diez casos worker porque la sustitución del generador dentro del proceso no cruza subprocesses. No se atribuyen esas pruebas a la nueva implementación.

Los tests de closures, loops, recursión, yields, nil/false, varargs, límites de profundidad y presupuesto de instrucciones se conservan. No se ejecutó Luraph ni código exterior desconocido. No hay pruebas reales en Roblox/Delta, Discord o API desplegada.

## Coste local observado

Mediana de tres ejecuciones por modo, incluyendo arranque de Lune:

| Fixture | Base 7.15 | Runtime privado |
|---|---:|---:|
| Aritmética pequeña | 0,0761 s | 0,0954 s |
| Bucle de 5000 iteraciones | 0,1499 s | 0,2492 s |
| String de 50000 bytes | 0,1665 s | 0,4574 s |

Hay sobrecoste real. Son mediciones locales pequeñas, no significancia estadística ni benchmark Roblox/Delta. No se midió RSS/heap total: **una tabla de bytes puede consumir más memoria que el buffer nativo anterior**, aunque no exponga su referencia a las mismas APIs. No se anuncia una mejora global de memoria ni tiempo constante.

## Uso

Este paquete incorpora la base 7.15 compatible, sin cambiar su ruta predeterminada. Para generar con el nuevo runtime hay que invocar el generador experimental explícitamente:

```bash
python streaming_experiment.py entrada.luau salida.lua
```

O importar `obfuscate_streaming` de ese módulo; el nombre se conserva por compatibilidad del laboratorio, pero ya incluye el endurecimiento del runtime. **Instalar el bot base por sí solo no activa la capa nueva en `.l`.** No se ha desplegado ni se ha anunciado una nueva revisión de producción.

Requisitos: Python, dependencias de `bot_completo/requirements.txt`, pytest/pytest-subtests para regresión, Lune compatible. El binario incluido en la base es Linux x86_64.

```bash
python -m unittest -v test_streaming_loader test_private_runtime
python run_semantic_regressions.py
python validate_attacks.py
python benchmark.py
```

Para usar otra base 7.15 puede establecerse `CATMIO_SOURCE_ROOT`. El generador verifica revisión/anchors y falla si la base no es compatible. No modifica los globals del compilador al generar; la sustitución temporal del runner de regresión está confinada a ese proceso de tests.

## Archivos

- `streaming_experiment.py`: generador opt-in.
- `harden_runtime.py`: transformación de runtime con anchors comprobados.
- `stream_reader.luau`: lector secuencial, XOR local y float aritmético.
- `test_streaming_loader.py`, `test_private_runtime.py`: 40 tests.
- `audit_observers.py`: hooks dinámicos adaptados.
- `manual_reverse_715.py`: auditor anterior sin modificar.
- `adapted_static_audit.py`: auditor adaptado al delimitador de rutas.
- `sample_data.py`, `mutate_sample.py`: mutación desde el sample, sin compilador.
- `execute_fixture.luau`, `validate_attacks.py`: harness y reataques reproducibles.
- `audit_final/`, `audit_static_adapted/`, `audit_mutation/`, `attack_summary.json`: evidencia final.
- `rejected_exposed_maps/`: versión intermedia descartada y ataque que motivó el cierre de mapas.
- `benchmark.json`, `production_unchanged.json`: costes e invariantes.
- `bot_completo/`: base compatible sin cambios.
- `experimento_solo_adiciones.patch`: archivos nuevos del laboratorio, no cambios de producción.

## Conclusión

**Sí hay un endurecimiento funcional verificable:** se cerraron la traza nativa de instrucciones, el alias de buffer, la exposición de mapas de callbacks a freeze y el scratch de números. **No se ha logrado el anti-dump global solicitado:** estática, strings activas y modificación offline siguen siendo contraejemplos demostrados.

Si se necesita una garantía fuerte para secretos o lógica crítica, la arquitectura debe reservarlos a un servidor confiable o a otra frontera que el cliente no controle. Ejecutar todo localmente en un host adversario limita cualquier promesa honesta de secreto. Este paquete no crea una frontera externa ni conecta el código del usuario a un servicio nuevo.

## Nota para esta copia en Git

Esta copia excluye el ZIP y el patch de distribución. Incluye solo las carpetas de fuentes `catlog/`, `bot/`, `tests/` y requirements de la base compatible, y reutiliza por enlace el Lune ya existente en la raíz. La estructura del bot fuera de este directorio no cambia. Para instrucciones de esta copia, ver README.md.
