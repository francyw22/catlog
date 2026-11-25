# Corrección de loaders HTTP de CatLog

## Diagnóstico

El archivo público entregado por el usuario es un loader que genera cabeceras, hace una solicitud al endpoint de Avantrix y ejecuta el cuerpo recibido con `loadstring`. La URL, método, cabeceras, nonce, timestamp, sesión y algoritmo de fingerprint vienen del código original; PlaceId, GameId, JobId y UserId se leen del entorno. En el simulador sus valores pueden ser ficticios, y el fingerprint se calcula a partir de ellos. No se han borrado las cabeceras reales del loader.

El anterior `request` general solo registraba la llamada pero devolvía una respuesta fingida `Success=true`, `StatusCode=200`, `Body="{}"`. Así se trazaba `loadstring("{}")` aunque nadie hubiera obtenido el payload remoto. Ese éxito y ese cuerpo eran datos del simulador, no del loader ni de Avantrix. Las pruebas del loader se efectuaron sin red. El mensaje que el propio loader emite con código 0 NO prueba que el servidor real haya denegado acceso.

## Cambios

* Un `request` no enviado devuelve `Success=false`, `StatusCode=0`, cuerpo vacío y mensaje explícito. Se conservan la llamada original observada y los aliases. La ruta separada Stellar opt-in mantiene su funcionamiento y sus tests.
* Si un loader llama a `request`, este no se envía y después el script termina con error, CatLog conserva su código fuente en vez de presentarlo como etapa remota descargada. Cuando es posible, descodifica estáticamente llamadas literales a `string.char`; el resto se conserva. Solo se coloca el banner de Catmio delante del código recuperado, no valores de ejemplo del entorno ni diagnósticos incrustados.
* La decodificación estática es conservadora, no un desofuscador universal: no transforma código que pueda haber sombreado la biblioteca `string`, sintaxis interpolada u otros casos inseguros; los preserva como fuente. Puede quedar código ofuscado. El resultado no contiene código de una etapa que no se haya recibido.
* Ambos flujos del bot identifican el resultado parcial como `Static loader recovered; the remote stage was not fetched`. La ejecución sigue marcada como incompleta, pero el archivo se entrega con el loader. El diagnóstico queda fuera del archivo.

## Validación

* Loader fVFqlLjS: los 29 `string.char` literales se descodificaron estáticamente; el loader se probó aislado y sin contactar el endpoint; se preservaron los headers y el código de descarga. No contiene `loadstring("{}")` generado. La segunda etapa no se obtuvo.
* 131/131 pruebas Python con Lune 0.8.9 y 131/131 con Lune 0.10.9; pruebas unitarias, de router `.l` y del runner del bot incluidas. `./lune run tests/run.luau`: 20/20 con 0.8.9.
* eUNC: 1.074/1.076; mismos dos fallos (104 y 395). Benchmark original: 2.194/2.203 con 0.10.9 y los mismos nueve DTC; termina con el error preexistente posterior a la puntuación por `stellar` indefinido.
* No se ejecutó el payload remoto ni se hicieron solicitudes a Avantrix.

## Reproducción

`./lune run tests/run.luau` y `python -m unittest discover -s tests`. Para scripts no confiables usar un entorno realmente aislado. El harness de Linux `scripts/run_isolated_probe.py INPUT PREFIX` limita los recursos y bloquea sockets con Landlock/seccomp; es de mejor esfuerzo, no una sandbox auditada. El ZIP fuente excluye `lune` y `lute`; usar los binarios compatibles de la entrega anterior o las versiones indicadas en README. El ZIP completo incluye los binarios de esa entrega.
