# Reproducción estática de la muestra e811fd16

Esta herramienta offline reproduce la recuperación en lugar de confiar únicamente en el Lua instalado. No es un devirtualizador genérico ni se usa al procesar archivos en el bot.

Desde la raíz del proyecto:

```bash
python -m pip install -r requirements.txt
python tools/volt_audit/rebuild.py
```

La muestra debe estar en `tests/fixtures/volt-8.1.lua` y coincidir exactamente con su SHA-256 auditado. Una muestra diferente falla antes de inicializar el loader. El script reconstruye `tools/volt_audit/volt_devirtualized.lua` y exige que su hash coincida con el resultado instalado.

Etapas ejecutadas:

1. `extract_vm.py`: usa el desempaquetador de strings, elimina por completo la definición de `bq`, sustituye la entrada por una exportación y ejecuta solamente inicialización/lectura de datos en Lupa. Obtiene prototipo, macros y aliases. No despacha handlers.
2. `decode_blocks.py`: descifra bloques y calcula las semillas de sucesores a partir de trailers y destinos obtenidos de los handlers de bifurcación auditados. Verifica conflictos de semillas, handlers, palabras fusionadas y destinos.
3. `verify_decode.py`: compara 1199 palabras y trailers de 136 bloques con los accessors Lua originales. El hook de prueba inyecta la semilla para permitir comparar cada bloque, sin efectuar transiciones del payload ni ejecutar handlers.
4. `lift_vm.py`: interpreta estáticamente el AST de los handlers. Las llamadas a funciones del payload se convierten en instrucciones de salida; jamás se invocan. Un resultado desconocido de una llamada, una operación no soportada o una arista inconsistente produce un error, no código inventado.
5. `structure_cfg.py`: elimina ramas de condición constante y reconstruye el DAG mediante postdominadores, generando asignaciones e `if`. Rechaza ciclos; comprueba que se emitieron todos los bloques alcanzables.

`trusted_decoder.lua`, `bq_ast.json` y `branch_ast.json` son referencias instaladas del scaffold revisado; no se construyen a partir de un input arbitrario. El AST del handler tiene rangos sobre el source instalado para seleccionar los handlers sin ejecutar su dispatcher. Los artefactos intermedios JSON y `vm_export.lua` se generan localmente durante la reproducción.

La ruta de producción sigue siendo deliberadamente más estrecha: autentica la entrada exacta y el resultado estático almacenado. Si no coincide la entrada, mantiene el resultado parcial anterior o rechaza el scaffold. No hay descarga de código ni fallback al tracer.

Los límites de memoria de Lupa no son un sandbox del sistema operativo. Ejecuta esta herramienta solo con la instalación y el fixture auditados. No prueba equivalencia de todos los errores del wrapper, una VM original completa, otros payloads ni Roblox.
