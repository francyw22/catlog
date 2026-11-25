# Compatibilidad de grafemas

El envlogger anterior separaba `utf8.graphemes` por puntos de código. Por eso,
la secuencia de emoji con uniones de anchura cero del probe del usuario se
contaba como siete unidades y devolvía `dtc`. Ahora se segmentan grafemas
extendidos con tablas Unicode 15.1 y reglas de UAX #29, sin red ni dependencia
adicional en tiempo de ejecución. Se conservan índices en bytes.

Las tablas proceden de los archivos oficiales Unicode 15.1
`GraphemeBreakProperty.txt`, `emoji-data.txt` y `DerivedCoreProperties.txt`;
`core/io/graphemes/UNICODE-LICENSE.txt` contiene la licencia Unicode. Se pueden
regenerar con `scripts/generate_grapheme_data.py` a partir de copias locales.
El módulo pasa los 1.187 casos del archivo oficial `GraphemeBreakTest.txt`
incluido para pruebas, y se comprobaron en el sandbox secuencias de familia,
acentos combinantes, tonos de piel, banderas, CRLF, Hangul y caracteres índicos.

También se corrigió la cantidad de valores devueltos por `gcinfo`,
`collectgarbage("count")` y `coroutine.resume` cuando hay `nil` finales.
Las cifras de memoria siguen siendo simuladas. Las pruebas del usuario y las
pruebas Unicode no demuestran equivalencia completa con Roblox Studio: la
versión Unicode exacta de Studio, los límites, los errores y los casos extremos
no se han comparado con un Studio real. Pueden existir otros probes con `dtc`.

```sh
./lune run tests/grapheme-conformance.luau
python -m unittest discover -s tests -p 'test_grapheme_compatibility.py' -v
```

## Compatibilidad con Lune 0.8.9 y 0.10.9

El módulo de directorio se resuelve de forma diferente en ambas versiones; el
cargador admite los dos formatos. En 0.10.9 se usa `@lune/luau.load` para
entregar explícitamente el entorno del script, porque el `loadstring` global
no acepta ese entorno como cuarto argumento. La ruta de Discord simulada y la
suite Unicode se probaron en Linux x86-64 con ambos ejecutables. El ejecutable
Android y su dispositivo no se probaron aquí. Para la prueba adicional del
worker con 0.10.9, poner la ruta de ese binario en `CATMIO_LUNE_0109`.
