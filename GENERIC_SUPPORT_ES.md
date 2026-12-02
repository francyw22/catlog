# Soporte genérico de Catmio: extracción estática, no un desvirtualizador universal

Esta actualización amplía los patrones recuperables sin afirmar que cualquier obfuscador pueda convertirse en su fuente original. Una VM nueva necesita reconstruir sus opcodes, operandos, flujo y estado; extraer sus cadenas no elimina la VM.

## Uso

En el bot `python -m bot.main`:

- `.l` conserva los motores existentes y reconoce automáticamente la familia custom64/ChaCha del adjunto. Esa familia se dirige a extracción estática.
- No se añade ningún comando al bot; la interfaz sigue siendo `.l`.
- Ante un fallo de envlog sin salida, con tiempo restante y señales de literales codificados, hay un rescate estático acotado. No sustituye trazas válidas, no oculta errores de compilación y no modifica el resultado de los motores auditados Orvyn/Volt.

CLI:

```
python router.py entrada.lua salida.lua --generic
```

La salida parcial usa código de salida **2**, no 0. Se genera `salida.artifacts.zip` con el informe y candidatos. `salida.lua` solo existe si hay normalización de literales; su contenido sigue siendo la entrada, NO un payload desvirtualizado. Usa una ruta de salida nueva para no confundir archivos anteriores con esta ejecución.

API:

```python
from bot.runner import run_job
result = await run_job(source_bytes, engine="generic", timeout=15)
```

La API devuelve `ok=False`, estado parcial, posible entrada normalizada y `recovered` con informe y artefactos. No necesita Lune, Node ni Lupa para este modo.

## Cobertura añadida

| Operación | Alcance real |
| --- | --- |
| Escapes decimales, hexadecimales y Unicode en strings Lua/Luau | Normalización léxica con comprobación del mismo valor en bytes |
| Long strings, comentarios y backticks interpolados | Escaneo conservador; las plantillas se conservan opacas |
| `loadstring`/`load` de literales, concatenaciones literales y capas anidadas | Extracción de la entrada del loader, no invocación ni equivalencia del wrapper |
| `string.char` con argumentos numéricos literales | Candidato de bytes; NO se reemplaza la llamada, porque puede estar sobrescrita |
| Hex, Base64 canónico, Base64URL canónico, Adobe ASCII85 | Candidatos con codec, hash y procedencia; no se confunden con payloads alcanzables |
| SOTR base85 little-endian | Desempaquetado de esa capa, no descifrado universal de Soteria |
| gzip, zlib y XZ | Expansión acotada; rechaza salidas excesivas y datos sobrantes |
| custom64 + ChaCha20 con clave/nonce literales y formato reconocido | Extracción de contenedor, verificación rolling32 y análisis parcial de datos de VM |

El plugin custom64/ChaCha implementa ChaCha20 como operación sobre datos y tiene una prueba del vector RFC 8439. Nunca llama al decoder ni a los handlers proporcionados por el usuario. La suma rolling32 solo verifica integridad del formato; NO es autenticación criptográfica.

## Resultado del adjunto message (39).txt

- 187 literales string inventariados.
- Contenedor ChaCha extraído: 13940 bytes, con comprobación rolling32 coincidente.
- 12 prototipos; 966 palabras de instrucciones sin semántica de opcodes resuelta.
- 586 constantes para el estado inicial (`NuX=0`, `yVlK=0`). Pueden cambiar si el estado de ejecución altera las claves.
- El primer prototipo declara un sled virtual de 100000000 posiciones: se conserva como metadato; NO se materializan cien millones de instrucciones.
- 0 bytes pendientes dentro del bloque de estructuras leído; 4 bytes finales del contenedor sin interpretar.
- **La VM permanece. No se recuperó el programa original completo.**

La entrada Lua normalizada conserva la VM y sus comprobaciones. No es una versión con protecciones eliminadas.

## Entrega y límites

El `.lua` principal conserva únicamente el banner de Catmio como comentario. Los candidatos son evidencia cruda: sus bytes no se modifican para que sus hashes sigan siendo comprobables. El ZIP conserva nombres de candidatos y referencias del informe. Cada candidato incluye hash SHA-256, codec, padre, profundidad y rol.

Límites por análisis: entrada de 4 MiB, blob de 2 MiB, hasta 48 candidatos, profundidad 3 y presupuesto de artefactos de 6 MiB. Se suman el límite de salida y los límites de tiempo/proceso del runner. El inventario se omite si no cabe en el presupuesto. El informe indica presupuestos alcanzados; esto no convierte una extracción truncada en un éxito.

La extracción estática no tiene `eval`, ejecución Lua, HTTP, carga de módulos de la muestra ni llamadas al sistema originadas por la muestra. El tracer envlog preexistente sigue siendo simulación, NO aislamiento del sistema operativo; debe desplegarse con aislamiento apropiado si procesa archivos no confiables.

## Instalación de la actualización

El paquete de actualización contiene únicamente archivos nuevos/modificados y una muestra de regresión. Superponerlo sobre la versión de Catmio correspondiente a este proyecto; no incluye tokens, `.env`, bases de datos ni ejecutables. No requiere dependencias nuevas en `requirements.txt`. Conserva las credenciales fuera del código y no las incluyas al publicar el proyecto.

No se hizo push, despliegue ni modificación de `catlog_fixed` en esta actualización.
