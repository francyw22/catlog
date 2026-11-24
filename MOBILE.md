# Usar el envlogger desde el móvil

El envlogger puede ejecutarse en un teléfono Android ARM64 con Termux y Debian en proot. Esta guía instala CatLog, **no Roblox Studio**: no convierte el ejecutable de Windows a ARM ni incorpora el motor propietario de Roblox. La compatibilidad del mock sigue siendo parcial.

La pieza clave: el móvil es **aarch64 (ARM)**, y los binarios que van dentro de la repo (`lune`, `lute`) son x86_64, pensados para PC. Los oficiales aarch64 de [Lune 0.8.9](https://github.com/lune-org/lune/releases/tag/v0.8.9) y [Lute 1.0.0](https://github.com/luau-lang/lute/releases/tag/v1.0.0) sí existen, pero son glibc — y Termux es Bionic, así que no pueden correr nativos. La solución es un contenedor Debian dentro de Termux (proot-distro), donde esos binarios corren tal cual salieron, sin compilar nada ni rootear el teléfono.

El instalador ejecuta una prueba en el propio teléfono. No se ha verificado esta revisión en todos los modelos Android; el resultado depende del dispositivo y del entorno.

## Instalación (una sola vez, ~15-25 min)

Necesitas Termux **de F-Droid** (la de Play Store está abandonada), ~2.5 GB libres y wifi.

1. Copia la repo al teléfono (Descargas o el home de Termux). Si ya la tenías clonada en el móvil, omite esto.
2. Entra a la repo y ejecuta el instalador:

```bash
cd ~/catlog            # donde esté la repo en el teléfono
sh scripts/install_mobile.sh
```

El instalador hace todo solo: instala `proot-distro`, crea un contenedor Debian 12, instala python3/node, descarga los binarios aarch64 oficiales de Lune y Lute **verificados con sha256**, copia la repo dentro del contenedor, corre un self-test del motor, e instala el comando `catmio` en ambos lados (y conserva `crock` como alias de compatibilidad). Al final corre un smoke test desde Termux, así que si termina sin error, todo funciona.

Si `/sdcard` no funciona: corre `termux-setup-storage` una vez y reintenta el installer.

### Qué instalar lute "en el móvil" significa aquí

`lute` 1.0.0 aarch64 se descarga de [su release oficial](https://github.com/luau-lang/lute/releases/tag/v1.0.0), se verifica su sha256, y queda en `/opt/crock-bin/lute` dentro del contenedor — además disponible como comando `lute` directo. Ese es el lute de tu móvil — el mismo binario de la release, solo que ARM. Ejecutarlo:

```bash
proot-distro login debian
lute run tu_script.luau
lute --version    # 1.0.0
# (equivalente a la ruta completa: /opt/crock-bin/lute)
```

(El `lute` x86_64 de la raíz de la repo es para PC; en el teléfono se usa el de `/opt/crock-bin`.)

## Uso diario

**Dump desde Termux (lo más simple):**

```bash
catmio script.lua out.lua
catmio /sdcard/Download/roblox_script.lua /sdcard/Download/out.lua
```

`catmio` existe en ambos lados: desde Termux invoca al del contenedor con tus rutas tal cual (el home y `/sdcard` se montan con la misma ruta, sin traducción).

**Otros usos, dentro del contenedor** (`proot-distro login debian`):

```bash
catmio -p script.lua out.lua      # fuerza el engine Prometheus (necesita node)
lute run x.luau            # lute mismo: correr un .luau
cd /opt/crock/catlog
python3 router.py in.lua out.lua # auto-detecta el engine
python3 bot.py                   # menú interactivo: dump / bot / obfuscar
```

**El bot de Discord** (opcional — puede vivir solo en tu PC; ver abajo):

```bash
proot-distro login debian
cd /opt/crock/catlog
cp .env.example .env && nano .env     # DISCORD_TOKEN y CHANNEL_ID
export LUNE_BIN=/opt/crock-bin/lune HOOKOP_BIN=/opt/crock-bin/lute
/opt/crock/venv/bin/python bot.py      # o bot.py bot para arrancar directo
```

Un bot corriendo en el móvil debe estar SIEMPRE encendido para responder; como la pantalla suele bloquearse y Termux muere con la app, usa **adquirir wakelock** en Termux (notificación) o corre el bot en el PC y deja el móvil solo para dumps manuales con `catmio`.

Un detalle honesto: los dumps van un poco más lento en el teléfono que en un PC (proot añade una capa) — pero es un solo dump puntual, no un batch.

## Actualizar la repo en el móvil

```bash
cd ~/catlog && git pull
sh scripts/install_mobile.sh    # refresca la copia del contenedor y re-testea
```

Al repetirlo, el instalador reutiliza el contenedor y copia la versión actual sobre la anterior. Conserva el `.env` y los archivos que ya existan en el contenedor; al no borrar archivos antiguos, pueden quedar archivos obsoletos. Hace de nuevo descargas, comprobaciones y pruebas.

## Desinstalar todo

```bash
proot-distro reset debian        # borra el contenedor entero
rm ~/bin/crock                   # el atajo de Termux
```

## Por qué no lute nativo en Termux

Dos razones técnicas, por si las quieres:
1. **Bionic vs glibc**: Termux usa Bionic, la libc de Android; los binarios oficiales aarch64 traen un loader glibc (`/lib/ld-linux-aarch64.so.1`), que Bionic no tiene.
2. **Compilarlo**: se puede — es C++/CMake con un bootstrap (vía `luthier`), y algunas personas lo logran en Termux con clang — pero no es trivial, toma bastante tiempo y no hay soporte oficial de Termux. La ruta proot usa los binarios oficiales verificados, que ya fueron probados funcionando en este proyecto.

Un consejo extra: para sacarle jugo al teléfono, cambia el teclado a uno con fila de símbolos (p.ej. GBoard: números y símbolos siempre visibles), o instala Hacker's Keyboard; editar `.env` y escribir rutas con la AOSP teclado puro es tortura.

## Pegar comandos dentro del contenedor

**Primero asegúrate de dónde estás.** La línea de `lute`/`crock` NO funciona en la shell de Termux (prompt `~/catlog $`): ahí `/opt` es read-only y salen errores como `mkdir: cannot create directory '/opt': Read-only file system`. Esos comandos son para **dentro del contenedor Debian** (prompt `root@localhost:~#`), al que se entra con `proot-distro login debian`. Termux solo se usa para: el instalador (`sh scripts/install_mobile.sh`) y el atajo `crock`.

Además, al pegar varias líneas de golpe en la sesión del contenedor, la primera línea corre en primer plano y consume las siguientes como stdin: solo la primera y la última llegan a ejecutarse y las demás se pierden (el síntoma típico es `command not found` de algo que sí pegaste, o un `apt-get` que se traga el resto). No rompe nada, solo deja la instalación a medias. Dos formas de evitarlo:

- Pega y ejecuta **una línea a la vez**, o
- Usa una sola línea encadenada con `&&` (instalación manual de lute, ya logueado en Debian):

```bash
mkdir -p /opt/crock-bin /tmp/crock-dl && cd /tmp/crock-dl && wget -q https://github.com/luau-lang/lute/releases/download/v1.0.0/lute-linux-aarch64.zip -O lute-arm.zip && echo "78638a2013f38e365b31272b60853eb74dc0e0e425a71d806c4930ebd004b318  lute-arm.zip" | sha256sum -c && unzip -o -q lute-arm.zip lute -d /opt/crock-bin && chmod +x /opt/crock-bin/lute && ln -sf /opt/crock-bin/lute /usr/local/bin/lute && lute --version
```

O mejor: sal del contenedor (`exit`) y corre `sh scripts/install_mobile.sh` desde Termux — hace los mismos pasos con verificación sha256 y self-test, sin depender de cómo pegues los comandos.

## Resumen de comandos

| Quiero | Comando |
| --- | --- |
| Dump de un script | `catmio script.lua out.lua` |
| Dump desde Descargas | `crock /sdcard/Download/x.lua /sdcard/Download/out.lua` |
| Engine Prometheus | `catmio -p script.lua out.lua` |
| Usar lute directo | `proot-distro login debian` → `lute run x.luau` |
| El bot | `proot-distro login debian` → `cd /opt/crock/catlog && /opt/crock/venv/bin/python bot.py` |
| Menú interactivo | `proot-distro login debian` → `cd /opt/crock/catlog && python3 bot.py` |
| Actualizar | `cd ~/catlog && git pull && sh scripts/install_mobile.sh` |
| Desinstalar | `proot-distro reset debian` |

(En la tabla, "proot-drops" era un typo mío; el comando real siempre es `proot-distro login debian`.)

## Qué no instala

El ejecutable `RobloxStudioBeta.exe` es Windows x86-64, no un binario Android ARM64. La instalación anterior no lo ejecuta ni añade Studio al envlogger. Wine y Box64 podrían servir como capas de compatibilidad en algunas configuraciones, pero no hacen que Studio y CatLog sean el mismo programa ni garantizan que funcione en tu móvil.

## Error: `/opt/crock-bin/lune` no existe

Esa ruta pertenece al contenedor Debian que crea el instalador; no es la ruta
normal de Termux ni de un PC o contenedor Docker. `No such file or directory`
también puede indicar que existe el ejecutable pero falta su cargador glibc.

1. En Termux, desde la copia actualizada de la repo, ejecuta
   `sh scripts/install_mobile.sh` y comprueba que termina sin errores.
2. Abre Debian con `proot-distro login debian` y comprueba
   `/opt/crock-bin/lune --version`.
3. En esa misma sesión de Debian, entra en `/opt/crock/catlog`, exporta
   `LUNE_BIN=/opt/crock-bin/lune` y arranca el bot como se indica arriba.

Si ejecutas el bot en un PC o Docker, **no configures esa ruta del móvil**;
elimina el `LUNE_BIN` incorrecto de su entorno o configuración y reinicia el
proceso. Como medida de compatibilidad, el router recurre al Lune incluido
solo cuando falta esa ruta móvil y el binario local coincide con la CPU y el
cargador. Otros valores de `LUNE_BIN` erróneos siguen dando error explícito.
