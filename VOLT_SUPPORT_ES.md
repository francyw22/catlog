# Voltfuscator v8.1 — muestra recuperada y fallback parcial

## Dos rutas distintas

1. **Muestra exacta auditada:** `volt.txt`, SHA-256 `e811fd168262e50eef979e38c96cd173b9e4b7baeb5a760c65bc3a6ff1cd10df`. Se entrega un resultado Lua sin VM, reconstruido mediante análisis estático. El bot marca éxito y el CLI termina con código 0.
2. **Otros inputs del scaffold auditado:** se mantiene el desempaquetado de strings anterior. La VM permanece, el bot avisa de salida parcial y el CLI termina con código 2. Otros scaffolds se rechazan sin fallback al tracer.

**No se ha implementado un devirtualizador general de Voltfuscator.** La nueva ruta de éxito es un resultado auditado y almacenado para un único archivo, seleccionado por el hash de todos sus bytes. No debe confundirse con soporte general de la versión 8.1. Incluso añadir un comentario desvía la entrada a la ruta parcial; alterar instrucciones no hereda el resultado conocido.

## Cómo se recuperó esta muestra

- Se extrajo el prototipo de entrada sin despachar handlers del payload.
- Se descifraron 136 bloques siguiendo destinos y semillas de ambos sucesores, no buscando opcodes plausibles por fuerza bruta.
- Se compararon los 136 bloques con los accessors Lua originales: coincidieron las 1199 palabras y trailers comprobados.
- Se recuperaron las 15 constantes; las cadenas incluyen `assert`, `print`, `above zero`, `below zero`, `at zero` y `Voltfuscator example passed`.
- Los handlers se interpretaron estáticamente como AST, sin invocar las funciones del payload. Se normalizaron los desplazamientos de operandos y registros.
- Tras resolver ramas de condición constante quedaron 125 bloques alcanzables. Se reconstruyeron como asignaciones e `if`, sin dispatcher, stream cifrado ni intérprete VM.
- La salida compila con el compilador oficial de Luau. En una prueba del código recuperado con `assert` y `print` simulados se observaron seis comprobaciones verdaderas y una impresión final: `Voltfuscator example passed`.

Los seis bloques adicionales del contenedor no son alcanzables desde la entrada según el grafo reconstruido; no se inventaron semillas para ellos. La rama que imprime `Running the source preview` es inalcanzable tras resolver la condición inicial.

Esto recupera el comportamiento del payload de la muestra, **no el texto original, sus nombres de variables ni todos los errores y efectos anti-análisis del wrapper**. No se afirma equivalencia de errores del wrapper ni soporte de otros payloads. No se ejecutó la VM original completa para comparar trazas; la ejecución de prueba se limita al Lua recuperado, previamente revisado, con primitivas simuladas.

## Integración

`catlog/volt/recovered.py` compara el SHA-256 completo antes de leer `recovered-e811fd16.lua`. También autentica el resultado instalado. El runner vuelve a comprobar los hashes de entrada y salida antes de permitir `ok=True`. Ningún texto Lua subido se carga o ejecuta en esta ruta.

El resultado tiene 2359 bytes y solo el banner de Catmio como comentario. Su SHA-256 es `6696ece3485944fd3a21aaaca728b8203277fd63cbd69d088769d6ba992619f0`.

El API `catlog.volt.backend.unpack()` sigue siendo exclusivamente parcial. El worker selecciona primero `recover_exact()` y solo utiliza `unpack()` si no coincide el hash. De esta manera no se cambia silenciosamente el contrato anterior.

```bash
python -m pip install -r requirements.txt
python router.py volt.txt volt_recovered.lua --volt
```

La detección automática de `.l`, el selector Voltfuscator de `.d` y `--volt` comparten esta selección. No hace falta ejecutar un decoder ni código del input para la recuperación exacta.

## Ruta parcial conservada

El perfil `voltfuscator-8.1-gbxeb` valida el scaffold, los literales de control, los parámetros numéricos y los hashes de los nombres exteriores descifrados. Desempaqueta 93 strings exteriores y 97 consultas interiores para el fixture. Tolera cambios léxicos equivalentes, pero no renombrados ni instrucciones distintas. El contenedor VM retenido por esa ruta no se declara devirtualizado ni equivalente.

La plantilla Lua instalada procesa literales como datos. Sus límites de recursos y deadline no sustituyen un sandbox del sistema operativo. No se probó una sesión real de Discord, Roblox ni Docker. No se hizo push ni despliegue de este incremento.

## Validación reproducible

```bash
LUAU_COMPILE_BIN=/ruta/luau-compile LUAU_TEST_BIN=/ruta/luau python -m pytest -q
```

Para reproducir la recuperación desde el fixture, sin confiar únicamente en el resultado almacenado:

```bash
python tools/volt_audit/rebuild.py
```

La herramienta offline extrae los datos, descifra los bloques, los compara con el accessor Lua original, levanta los handlers estáticamente y reconstruye el Lua. Exige el hash exacto del fixture y del resultado final. Sus referencias y límites se explican en `tools/volt_audit/README.md`.

Las pruebas cubren autenticación, separación de las rutas completa/parcial, rechazo de inputs alterados, autenticación del artefacto instalado, rechazo de informes con hashes incorrectos, compilación, ejecución simulada del código recuperado, CLI y entrega por el runner. `verification.txt` en el ZIP registra el resultado de esta entrega.
