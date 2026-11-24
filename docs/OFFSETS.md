# Catálogo de offsets aportados

Catmio incluye un **catálogo de referencia sin conexión**, no un parcheador.
Contiene las tres listas con versión declarada, dos listas sin versión y los
104 valores/nombres transcritos del mensaje del usuario. Los cinco enlaces y
los tres adjuntos corresponden a cinco archivos distintos: los adjuntos son
idénticos byte a byte a tres de los enlaces. Los duplicados se conservan y
`INLINED`/`MERGED` son etiquetas, no direcciones.

| Fuente | Entradas | Versión declarada por la fuente |
|---|---:|---|
| chat | 104 | desconocida |
| CobraMenacing | 177 | 0.743.0.7431129 / version-7a0c6d10fcb34a2c |
| ManicLooked | 177 | 0.742.0.7421053 / version-cec3ad5889b447cf |
| RooneyDames / message (25).txt | 176 | 0.743.0.7431134 |
| WatchesHayes / message.c | 515 | desconocida |
| SpeckMarriage / day2.c | 470 | desconocida |

La fuente ManicLooked anuncia 176 y RooneyDames 174; el catálogo conserva las
177 y 176 asignaciones realmente analizadas, respectivamente. La diferencia
no demuestra un error del autor ni validez de los valores. Referencias, hashes y
líneas originales se guardan en `core/offsets/catalog.json`. El hash de la lista
del chat es `null` porque se transcribió manualmente, no es el hash del mensaje.
Las versiones son afirmaciones de las fuentes, **no están verificadas**. No se
ha establecido arquitectura, módulo, binario o semántica de cada valor. Los
números no se deben mezclar entre versiones y no forman una lista exhaustiva.

Para consultar sin ejecutar C/C++ ni conectarse a Roblox:

```sh
python -m catlog.offsets sources
python -m catlog.offsets find LuaBPrint
python -m catlog.offsets find LuaBPrint --version 0.743.0.7431129
python -m catlog.offsets find integrity --source chat
```

La búsqueda por versión excluye las fuentes sin versión. Los resultados son
valores registrados, no direcciones comprobadas. Para regenerar el catálogo a
partir de copias locales, el importador `scripts/import_offset_catalog.py` solo
analiza texto y no descarga, compila, ejecuta ni aplica los datos.

El motor `.l` sigue siendo un simulador Luau: añadir números no implementa las
funciones nativas asociadas ni evita `dtc`. Catmio no aplica los saltos ni cambia
comprobaciones de integridad/procesos; sin el ejecutable exacto y contexto no
sería una operación verificable. No se puede prometer «todos los offsets de
Roblox»: cambian según versión y objetivo, y estas listas no acreditan exhaustividad.
