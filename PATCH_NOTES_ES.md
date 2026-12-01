# CatLog: fixes locales + backend Orvyn

Base: revisión `8b0699d552f59cbe670848364513c957790fb785`.
Trabajo en copia local; sin commit, push ni despliegue. El snapshot original no se modificó.

## Aplicar el ZIP de cambios

El ZIP contiene **archivos completos**, nuevos y modificados, con las rutas del repositorio; no es un repositorio independiente. Descomprímelo primero en un directorio nuevo, revisa `changes.diff` y haz copia de tu instalación antes de copiar los archivos sobre esa revisión del proyecto. No se incluye ni se reemplaza tu `.env`, ni los binarios originales.

Desde la raíz del proyecto actualizado:

```bash
python -m pip install -r requirements.txt
npm ci --omit=dev --prefix v1sexy
chmod +x lune lute
python router.py archivo.lua recuperado.lua --orvyn
```

Para Discord conserva la configuración local y usa `python bot.py bot`. `.l` selecciona automáticamente Orvyn si lo reconoce; `.d` también ofrece Orvyn. El otro entrypoint (`python -m bot.main`) usa el mismo runner. `.cfg` y `.ticket` ya no están registrados.

## Cambios

- Se eliminaron `.cfg`, `.ticket` y el modal muerto.
- Un solo worker en reconexiones; cola legacy limitada a 128 trabajos.
- Ambos bots/router comparten directorio temporal, entorno de proceso permitido, límites y manejo de timeout/cancelación. Logs y archivos de salida acotados; no se siguen symlinks de salida.
- URLs legacy pasan por el fetcher con controles DNS/SSRF, redirects y tamaño. Límites antes/después de leer adjuntos. El bot alternativo respeta MAX_INPUT_BYTES y aplica concurrencia por usuario antes de descargar.
- HTTP de scripts desactivado por defecto en el motor y en sus procesos. `CATLOG_HTTP=on` es una opción **sin restricciones de destinos**: no activarla para entradas hostiles. Stellar conserva su opt-in independiente.
- Docker usa UID 10001, capabilities eliminadas y límites de CPU/memoria/procesos. Revisar permisos del bind mount `bot_tmp` en README.
- Backend Orvyn por perfiles instalados: tokenización, descifrado/autenticación de páginas, lifting semántico de 73 handlers y reconstrucción de CFG. No ejecuta la entrada ni los handlers del script enviado.

## Alcance real de Orvyn

Perfil instalado: `orvyn-arx73-59474`. En la muestra suministrada recupera **43 funciones, 1700 instrucciones, entry 37**, sin regiones que requieran fallback de bloques. El resultado coincide con la recuperación independiente previa a nivel de instrucciones decodificadas.

El perfil exige el mismo scaffold ejecutable, identificadores/semillas/layout y literales de control; tolera comentarios/espacios/punto y coma y comillas equivalentes. Solo permite variar los 16 literales de páginas cifradas, sujetos a autenticación. No se ha probado otro payload válido de ese perfil. Otras versiones necesitan un perfil auditado y muestras adicionales: se diagnostican como no compatibles **sin fallback al tracer**, incluso si se fuerza envlog.

Se recuperan semántica y registros, no nombres/comentarios originales. No se verificó equivalencia en Roblox ni el comportamiento de código externo. No es soporte universal de toda la familia.

## Verificación local

Comando ejecutado con CLIs oficiales Luau disponibles:

```bash
LUAU_COMPILE_BIN=/ruta/luau-compile LUAU_TEST_BIN=/ruta/luau python -m pytest -q --disable-warnings -rs
```

**253 tests pasaron, 5 omitidos, 28 subtests pasaron.**

Incluye compilación del recuperado, 1290 comparaciones de trazas CFG, 20 comprobaciones semánticas con mocks, coincidencia de instrucciones, rechazo de páginas corruptas/scaffolds cambiados, ruta real del worker, reconexión y smoke test de Prometheus bajo los límites compartidos. No se invocó la entrada original ni la reconstruida.

Omitidos: 3 pruebas que necesitan Lune 0.10.9, 1 de extracción con zstandard opcional y 1 de runtime nativo Termux. Sin variables LUAU_* las verificaciones oficiales opcionales también se omiten.

**No probado:** login/eventos reales de Discord, build de Docker, ejecución Roblox, otras variantes Orvyn. El proceso limitado NO es un sandbox de sistema operativo: para código hostil se necesita aislamiento separado, sin secretos y con egress controlado externamente.

`verification.txt` conserva el resultado de pytest. `manifest.json` enumera hashes de los archivos incluidos; `changes.diff` permite revisar los cambios contra la revisión base.

## Ajuste de presentación solicitado

El output Lua entregado y el recuperado por Orvyn en CLI conservan únicamente el banner de Catmio. Se eliminan comentarios de explicación, funciones y bloques; los literales que contienen `--` permanecen intactos porque son datos del programa. Estados y diagnósticos permanecen fuera del código. No se reescribe especulativamente una entrada léxicamente malformada.
