# CatLog directamente en Termux (sin Debian)

Este modo experimental ejecuta el bot de Discord y el envlogger directamente
en Android ARM64, **sin Debian ni proot**. No instala Roblox Studio y no hace
que el mock sea 1:1 con Roblox.

## Antes de empezar

- Android **9 o superior**, procesador aarch64 y Termux actualizado.
- Conexión a internet y espacio libre para Python, Node, clang y dependencias.
- Esta opción usa **Lune 0.10.9 de terceros**, publicado por
  [yanlvl99/lune-custom-build](https://github.com/yanlvl99/lune-custom-build),
  no la versión oficial de Lune. El instalador descarga una versión concreta y
  verifica SHA-256; eso comprueba que el archivo coincide con el esperado, no
  que el autor o el ejecutable sean seguros. Revísalo antes de aceptar.
- No instala `lute` Android. `.l` usa Lune; `.prom` y la opción
  Prometheus de `.d` usan Node y `luau-web`. Si dependes de funciones externas
  que necesiten el binario `lute`, no estarán cubiertas por este modo.
- El instalador prueba el motor y la carga de `luau-web` en tu dispositivo.
  No prueba conexión a Discord ni garantiza todos los scripts o dispositivos.

## Instalar

Desde Termux, en la raíz del repositorio actualizado a `main`:

```sh
cd ~/catlog
git switch main
git pull --ff-only
sh scripts/install_termux_native.sh --accept-third-party-lune
```

No uses la última opción si no quieres instalar el ejecutable de terceros.
El script no modifica `.env`, no borra el contenedor Debian si ya lo tienes,
y guarda su binario como `$PREFIX/bin/catlog-lune` sin sobrescribir `lune`.
Si alguna prueba falla, no indica que la instalación haya terminado bien.

## Configurar y arrancar el bot

Si aún no lo tienes, crea `.env` a partir de `.env.example` y configura el
`DISCORD_TOKEN` y el `CHANNEL_ID` privado. Nunca compartas el token.

```sh
cd ~/catlog
sh scripts/start_termux_bot.sh
```

La sesión debe seguir activa para que Discord responda. En el servidor y canal
configurados podrás usar `.l`, `.d`, `.prom`, `.support` y `.help`;
`.l` necesita un adjunto, enlace o respuesta a un mensaje con script. El
launcher fija `LUNE_BIN` al ejecutable Android y evita una ruta antigua de
`/opt/crock-bin/lune`. Conceder el intent Message Content al bot también puede
ser necesario en el portal de Discord.

Los archivos grandes pueden tardar más en móviles. `TIMEOUT` en `.env` limita
los segundos por trabajo (el valor predeterminado es 300); no se cambia tu
configuración existente. Si el motor se detiene, el bot marca la traza como
incompleta en lugar de anunciarla como una desofuscación terminada.

## Comprobaciones y límites

- El proceso debe estar ejecutándose en Termux, no en otro ordenador o Docker.
- El bot debe tener permisos para leer y responder en el canal configurado.
- Si `catlog-lune --version` falla, copia el mensaje de error **sin compartir
  tokens**; puede ser una incompatibilidad del móvil o una librería que falte.
- Si `.prom` falla para un script específico, puede ser una limitación del
  desofuscador, no necesariamente de Termux.
- La selección automática de scripts y todas las APIs de Roblox no están
  garantizadas. Roblox Studio no se ha convertido a Android.
