# CatLog en X Systems / Wispbyte

## X Systems: configuración

- Repo privada: `https://github.com/francyw22/catlog`, rama `main`.
- Runtime: **Python 3.12 o 3.13**, Linux x86_64 con glibc (Debian/Ubuntu, no Alpine/ARM).
- **Main file: `wispbyte.py`**, sin argumentos. No hace falta editar el comando gestionado por el egg.
- La primera ejecución instala las dependencias Python en `.python-deps`, Node.js local si hace falta y dependencias npm sin scripts de instalación. Puede tardar varios minutos y necesita acceso a PyPI, npm y nodejs.org. No necesita sudo.
- `.catlog_setup.json` guarda solo una huella de dependencias: arranques siguientes no reinstalan. Si borras las dependencias, borra también este marcador. Cambiar el ABI de Python o las dependencias fijadas provoca reinstalación.
- El panel debe permitir clonar repos privados. Usa su integración GitHub o una credencial privada de SOLO LECTURA para el despliegue; nunca pongas un token en la URL Git ni en el código. Algunos eggs requieren reinstalar para clonar: confirma antes de borrar datos del host.

## Configuración privada

Copia `.env.example` a `.env` desde el administrador del host y rellena token y canal numérico. También puedes usar variables privadas del panel. El archivo `.env` tiene prioridad, usa KEY=value sin comillas ni `export`. Nunca subas el archivo real a Git. `CATLOG_TRUSTED_INPUTS_ONLY=1` reconoce que esta instalación NO es un sandbox de código hostil: restringe los canales a usuarios y entradas de confianza. Confirma con el proveedor que permite el procesamiento de scripts que hace tu bot.

Detén el bot anterior antes de arrancar la nueva instancia. Conserva fuera del host una copia privada de `bot_tmp/daylimit.sqlite3` si necesitas conservar sus datos. No añadas la base de datos a Git.

## Diagnóstico

`CATLOG_DIAGNOSTICS=1` activa una prueba fija print-only antes de conectar Discord. Busca `engine_result` con `ok: true`. La comparación `nproc64_only` puede fallar deliberadamente: no es el resultado final del motor. Desactiva el diagnóstico con `0` tras validar. Las pruebas bajo límites heredados siguen sujetas a todas las restricciones del host.

Los fallos de jobs registran metadatos `[CATLOG-ENGINE]`: motor, salida, señal, categoría y tamaños retenidos. No imprimen el código ni stderr de usuarios. `[CATLOG-LIMITS]` indica si se verifica un límite del proveedor de hasta 512 tareas; en ese caso se conservan los límites NPROC heredados en vez de imponer NPROC64 por UID. No modifica cgroups ni levanta límites del proveedor. Si ese presupuesto no se verifica, continúa el fallback NPROC64; su compatibilidad con X Systems aún debe comprobarse.

Comandos opcionales si tienes una terminal: `python wispbyte.py --setup` instala; `--check` solo valida; `--probe` hace la prueba fija explícita del repositorio. El arranque normal usa `wispbyte.py` sin argumentos.

## Limpieza y respaldo

Se retiraron de main los experimentos privados duplicados, logs de compatibilidad y seis informes generados antiguos de pruebas. Se conservaron código de motores, dependencias, licencias, tests, herramientas de desarrollo y documentación. El estado anterior completo está en `backup/pre-host-cleanup-20261201`; no se reescribió el historial. Eliminar archivos de main no reduce todo el historial descargado por un clon completo.

Validación local: solo pruebas Python del instalador y de las políticas, con subprocess mock donde corresponde, más análisis sintáctico y hashes. No acredita instalación real del host, ejecución completa del motor ni conexión Discord.
