# Continuación del comprobador message (22) (2)

## Resultado medido

Se ejecutó el archivo original, sin editar (SHA-256
`d22c84347b4beefd8e3888887a521c30d30a9cab1bf8db84112e5b953500772f`),
en un directorio temporal, con Landlock, seccomp sin sockets de red y límites
CPU, fichero y memoria. El mínimo para 99,5 % es 2.192/2.203.

| Entorno | Aprobados | Fallos | Resultado impreso |
|---|---:|---:|---:|
| Anterior, Lune 0.8.9 | 2.050 | 153 | 93,1 % |
| Actual, Lune 0.8.9 | 2.162 | 41 | 98,1 % |
| Actual, Lune 0.10.9 | 2.168 | 35 | 98,4 % |

Faltan 24 aprobados con 0.10.9 y 30 con 0.8.9 para el objetivo. No se ha
alcanzado. En 0.10.9 se fijó un límite de 4 GiB de espacio de direcciones;
con 1 GiB la compresión zstd de Lune falló por reserva de memoria aunque el
ejemplo fuera pequeño. 0.8.9 se probó con 1 GiB y no ofrece zstd.

La prueba intenta subir datos por POST a `https://trystellar.wtf/api/submit`.
Se bloqueó la red. Después de imprimir el porcentaje el script termina con
`COROUTINE ERROR` por su `assert(stellar, final_link)`; no es una ejecución
con final normal. No se alteraron sus checks ni se suprimió ese error.

## Qué cambió y qué significa

* Los métodos de instancia son funciones Luau cacheadas. Esto corrige el tipo,
  pero el fallback de métodos sin implementación sigue siendo un proxy de traza;
  **pasar un test que solo comprueba `type(...) == "function"` no prueba el
  comportamiento de ese método**. Una parte importante de la mejora se debe a
  esa distinción.
* BLAKE2b-256 se corrigió (rotación, palabras little-endian, contador, ronda y
  bloques); BLAKE3-256 se obtiene de `@lune/serde`. Hay vectores para datos
  vacíos, cortos y multibloque; Base64 rechaza entrada inválida.
* Zstd usa el compresor/descompresor real de Lune cuando está disponible;
  sin soporte informa del error, no devuelve datos sin comprimir como si fueran
  comprimidos. Consultar el tamaño descomprime el contenido entero: no es un
  parser de encabezados ni protege por sí solo frente a archivos enormes.
* Se añadieron operaciones y valores para CFrame, Region3, ColorSequence,
  vectores int16, Axes, Faces y RaycastParams; jerarquía de servicios y registro
  de instancias, ajustes simulados, estado de Humanoid, emotes y métodos de
  animación. Path devuelto comienza en NoPath: no se simula pathfinding real.
* Los bounds de modelos son una aproximación alineada al mundo, no replican
  necesariamente el bounding box orientado del motor Roblox. Interfaces,
  ajustes y servicios son simulaciones y no informan del estado de un cliente.

## Otras pruebas

* eUNC v5 aportado (`6395e309d2d2708827013d10022fc73c0f7a773a9c90318902752727b7f39f8d`):
  **1.016/1.076, 60 fallos, 94,4 %**, frente a 808/1.076 anteriores; 208 checks
  pasan ahora y no se observaron fallos nuevos por nombre. La advertencia sobre
  pruebas de existencia de métodos también se aplica a esta subida.
* UNC oficial: **66/83**, 17 fallos y ningún alias ausente. Antes 65/83.
* Python: **117/117** en Lune 0.8.9 y **117/117** en 0.10.9, sin omisiones.
  `tests/run.luau`: **20/20** en 0.8.9. El harness Luau no es compatible con
  la carga en 0.10.9; ese resultado no se extrapola.
* sUNC: sin resultado; su payload ofuscado no finalizó bajo el límite previo.
  No se ha evaluado Studio ni un executor real.

Los fallos restantes abarcan, entre otros, detalles de GUI/audio, Random,
DateTime, capacidades de hooks/debug nativas y Zstd en 0.8.9. El objetivo y
las afirmaciones de 100 % de compatibilidad UNC/eUNC/sUNC siguen sin probarse.
