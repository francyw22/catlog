# Correcciones de los casos reportados de `.l`

## Cambios

- Las propiedades `DataType ContentId` devuelven `""` por defecto, no proxies `Instance`. Se valida que sus asignaciones sean cadenas. Cubre ColorMap/NormalMap/MetalnessMap/RoughnessMap/TexturePack de SurfaceAppearance y otros ContentId declarados en el dump. Esto no implementa el datatype moderno `Content` ni toda la semántica de assets de Roblox.
- Ambos puntos de entrada usan el mismo extractor de destinos Markdown. Un enlace con una URL como etiqueta no genera dos trabajos ni descarga la etiqueta en lugar del destino. Un `2` escrito **fuera** del enlace no se añade silenciosamente al destino.
- La entrada de scripts rechaza páginas HTML con un mensaje fijo y útil. El fetcher general y `.get` conservan su comportamiento; no se relajan las comprobaciones SSRF, redirecciones ni límites.
- Prom informa explícitamente cuando falta `luau-web`, con el comando de instalación. No se descargan dependencias automáticamente desde un trabajo. En el host: `npm ci --omit=dev --prefix v1sexy`. El Dockerfile ya instala el lockfile.
- Un `loadstring("")` tras una petición fallida/offline ya no convierte un loader sin payload en un resultado completo. Se conserva el loader estático con estado parcial.
- El proceso CLI termina explícitamente después de finalizar el scheduler virtual, guardar el resultado y emitir diagnósticos. Trabajos nativos pendientes podían mantener Lune abierto aunque ya hubiera guardado la salida. Importar el módulo no fuerza el cierre. Un error del script sigue clasificándose como error aunque el proceso termine limpiamente.
- No se añaden comandos. La entrega conserva solo el banner de Catmio como comentario, sin eliminar `--` que forme parte de cadenas.

## Resultados de las muestras recibidas

Los siguientes resultados corresponden a los bytes descargados durante esta investigación; las URL pueden cambiar.

| Caso | Resultado y límites |
|---|---|
| Probe SurfaceAppearance | `string`, `string`, vacío; imprime `pass`. Pruebas adicionales de los cinco mapas, aislamiento, asignaciones e IDs heredados pasan. |
| Gist `aquzeh/.../cpstfb` | Con las dependencias del lockfile instaladas, Prom devuelve 3862 bytes en aproximadamente 1 segundo. El código conserva una llamada a un loader remoto de Polsec: no significa que se haya recuperado ese payload remoto. |
| `obf_extreme.lua.txt` | Tras el cierre explícito, tres ejecuciones aisladas consecutivas terminan correctamente en 2.09–2.13 segundos y conservan `print("oi")`. Salida de 1052091 bytes, incluidos los loadstrings anidados: no se recorta ni se presenta como una devirtualización compacta. Una repetición concurrente con la suite completa produjo un error de script y se mantuvo como fallo; no se garantiza equivalencia del entorno ni éxito universal bajo carga. |
| Lakany `/V` | HTTP 404. En el mensaje recibido, el `2` estaba fuera del enlace Markdown; el extractor respeta el destino escrito. |
| Lakany `/V2` | Descarga válida, pero ejecución incompleta: alcanza el presupuesto tanto a 20 como a 60 segundos. Se conserva la traza parcial. **No resuelto como recuperación completa**. |
| Pastefy `Eyzgs7no/raw` | El texto llama a `_G['LUAOBFUSACTOR_DECRYPT_STR_0']` sin incluir su definición. Solo extracción estática parcial; no se inventa el descifrador ni el payload faltante. |
| ORRXL4 `api/raw?id=n0y7tmw4` | HTTP 200 con HTML de landing, no Lua. Ahora se rechaza al introducir el script; hace falta un enlace raw funcional o el archivo. |

No se han ejecutado los payloads remotos referenciados por el código recuperado. Las pruebas de ejecución usan el runner acotado y HTTP del script desactivado. No se ha verificado un despliegue vivo en Discord ni Docker.

## Verificación

- Archivo nuevo: `tests/test_reported_dump_regressions.py`: **19 pruebas**, más 8 subtests; sin dependencia de URLs vivas ni de los archivos privados del usuario.
- Suite completa: **485 passed, 9 skipped, 47 subtests passed**, 202.34 segundos.
- Evidencia de la suite: `docs/dumper_fixes_tests.txt`.
- Los dos inventarios del entorno se regeneraron para reflejar el hash actual del motor; sus conteos siguen siendo metadatos, no una certificación de conformidad Roblox.
