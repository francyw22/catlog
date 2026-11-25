# Continuación: objetivo 99,5 %

## Resultado

Prueba: `/home/user/uploads/message (22) (2).txt`, 2.203 checks, sin cambios.
SHA-256: `d22c84347b4beefd8e3888887a521c30d30a9cab1bf8db84112e5b953500772f`.
Mínimo para 99,5 %: 2.192 aprobados. Se ha alcanzado con **Lune 0.10.9**:

| Entorno | Aprobados | Fallos | Porcentaje impreso |
|---|---:|---:|---:|
| Estado anterior, Lune 0.10.9 | 2.168 | 35 | 98,4 % |
| Esta versión, Lune 0.10.9 | **2.194** | **9** | **99,6 %** |
| Esta versión, Lune 0.8.9 | 2.188 | 15 | 99,3 % |

Son 26 checks adicionales en 0.10.9, sin regresiones por nombre respecto a la
medición anterior. El ZIP incluye Lune 0.8.9, **no** la versión 0.10.9. Esta
última es una compilación Linux x86-64 del proyecto de terceros
[yanlvl99/lune-custom-build v0.10.9](https://github.com/yanlvl99/lune-custom-build/releases/tag/v0.10.9):
SHA-256 del ejecutable usado `65dbe3496103e34c9fb07195f6540fde6d7688fece4c29736245dc0d4949e6ce`.
No se ha probado la compilación Android ni se certifica su procedencia.

La prueba se ejecutó en un directorio temporal con Landlock, seccomp sin red,
límite de 4 GiB de espacio de direcciones, 45 s CPU y 30 MiB de archivos.
Su POST a `https://trystellar.wtf/api/submit` no salió a la red. El propio test
imprime el porcentaje y después termina en `COROUTINE ERROR`, porque su
`assert(stellar, final_link)` falla; no terminó normalmente.

## Alcance de los cambios

* Se implementó un grafo de audio **simulado**: nombres de pines, enlaces,
  detección conservadora de ciclos, lista de usuarios y defaults de `Wire` y
  `AudioFader`. No procesa ni capta audio, ni simula eventos de cableado. Un
  analizador desconectado entrega una lista vacía; uno conectado informa que el
  espectro no está disponible. Las conexiones cíclicas se invalidan todas y
  pueden diferir del orden de resolución del motor real.
* Se añadió `Random` con estado independiente PCG XSH-RR, `Clone`, `Shuffle`
  y vectores unitarios; se compararon 70 números de siete semillas con una
  referencia Python de enteros arbitrarios. Mapea intervalos de hasta 32 bits
  igual que la implementación PCG de `math.random` probada. No se ha
  certificado que todas sus secuencias e intervalos coincidan con Roblox.
* Se corrigieron defaults de `UIGradient`, proyección básica de `ContentText`,
  ISO 8601 sin fracción cuando los milisegundos son cero y tokens frecuentes de
  formato de `DateTime`. RichText y formatos de fecha/idiomas no son completos.
* El CoreGui representado es un árbol de **pantallas simuladas**, no una copia
  del cliente. `PlayerList`, `ExperienceChat` y `RobloxPromptGui` se basan en
  CoreScripts locales de Studio (`PlayerListController.lua`,
  `ExperienceChatMain.lua` y `Connection.lua`); su presencia y aspecto en un
  cliente real dependen de versión, flags y plataforma. Se simula el estado de
  `SetCoreGuiEnabled`, pero no se ejecutan los CoreScripts ni se dibuja UI.
  Cinco checks adicionales de este benchmark corresponden a esas pantallas.
* `bot/runner.py` incluye el módulo PCG al preparar el directorio temporal;
  la prueba de integración ejecuta Random a través del runner real.

Por tanto, **el 99,6 % es del comprobador en este entorno simulado**, no una
certificación de compatibilidad del motor Roblox ni de un executor real. Algunas
comprobaciones anteriores solo prueban existencia o tipo de función.

## Nueve fallos restantes con 0.10.9

`hookfunction` y `getnamecallmethod` al interceptar, `debug.getupvalues`,
`debug.getconstants`, `debug.getprotos`, `VoiceChatService.UserTurnAuth` y
`UserTurnAuthV2`, `Stats:GetTotalMemoryUsageMb` y `Stats.Workspace.Heartbeat`.
No se han inventado sus resultados. Los seis fallos extra de 0.8.9 son Zstd,
que esa compilación no ofrece; la implementación no finge comprimir.

## Otras pruebas

* eUNC v5 aportado (SHA-256 `6395e309d2d2708827013d10022fc73c0f7a773a9c90318902752727b7f39f8d`):
  **1.017/1.076, 59 fallos, 94,5 %**, frente a 1.016/1.076. Una mejora y
  ningún fallo nuevo por nombre en las ejecuciones comparadas.
* UNC oficial (SHA-256 `068447242986b338036a4a80288762ea20be51e6b2d6e4c14530a83e33cbb1a9`):
  **66/83**, 17 fallos, cero alias ausentes.
* **120/120 pruebas Python** en Lune 0.8.9 y **120/120** en Lune 0.10.9,
  incluidas las regresiones de audio, PCG, fechas y runner Discord.
  El verificador de sintaxis opcional `luau-compile` no estaba instalado.
  `tests/run.luau` con 0.8.9: **20/20**; el harness no carga en 0.10.9.
* sUNC no se ha reevaluado; el payload ofuscado no terminó en el límite de la
  prueba anterior. No hay puntuación sUNC ni prueba real en Studio o Android.

Fuentes de comportamiento: [API Wire](https://robloxapi.github.io/ref/class/Wire.html),
[API AudioEmitter](https://robloxapi.github.io/ref/class/AudioEmitter.html),
[documentación DateTime](https://github.com/Roblox/creator-docs/blob/main/content/en-us/reference/engine/datatypes/DateTime.yaml)
y [anuncio original de Random/PCG](https://devforum.roblox.com/t/a-random-feature/64517).
