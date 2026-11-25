# Catmio: comprobación `_G` y revisión de eUNC

## Resultado

El fragmento aportado por el usuario (`tests/fixtures/user-global-check.luau`) imprimió `ud` y el output contiene `print("ud")`. Se probó también a través del flujo de la orden `.l` del bot (`test_reported_global_probe_through_l_command`). `_G` es ahora una tabla compartida de script independiente del entorno de ejecución; sigue admitiendo escrituras. Las funciones de executor siguen disponibles como globales del entorno, y no se afirma que el entorno sea Roblox nativo.

| Prueba | Antes de este trabajo | Resultado actual |
|---|---:|---:|
| eUNC v5 | 1.052/1.076, 24 fallos | 1.074/1.076, 2 fallos (99,8 %) |
| Benchmark original | 2.194/2.203, 9 DTC | 2.194/2.203, mismos 9 DTC (99,6 %) |
| Suite interna `tests/run.luau`, Lune 0.8.9 | 20/20 | 20/20 |
| Python unittest, Lune 0.8.9 y 0.10.9 | 125/125 con cada versión | 126/126 con cada versión |

El eUNC actual se ejecutó con Lune 0.8.9 y con 0.10.9; ambos imprimieron 1.074/1.076. La ejecución con 0.10.9 se repitió con el mismo resultado. El benchmark original imprimió 99,6 % y posteriormente terminó con error en `assert(stellar, final_link)` porque `stellar` no está definido; la ejecución no terminó limpiamente. No se realizó ningún POST ni existe un nuevo enlace Stellar.

Los 22 checks corregidos entre los fallos inicialmente observados cubren el orden de hijos, pivotes y escalado básico de modelos, conexiones por weld, RigType por defecto, cámara y límites de FOV, Tweens, SmoothDamp, GUI básico, consultas por caja, datos del raycast, gravedad básica, curvas de rotación y lista de tracks vacía. Las comprobaciones públicas se ejecutaron sin modificaciones. Algunas comprueban solo tipos o existencia.

## Dos fallos restantes y por qué no se fuerzan

* **104**: el rayo toca primero el `HumanoidRootPart` del personaje simulado. La prueba supone que no hay ningún otro objeto entre el origen del rayo y el Part que crea. Un rayo de Roblox puede chocar con otro objeto de la escena: ignorar el personaje específicamente para esta prueba produciría un resultado engañoso. Una prueba funcional independiente crea objetos lejos de otros y verifica el objeto más cercano, distancia, normal y filtrado.
* **395**: el test espera exactamente dos elementos de `AvatarSettingsHitAndTouchDetectionMode`. El API dump de Studio incluido contiene `UseParts`, `UseCollider` y `UseHitbox`; el registro público de cambios documenta la adición de `UseHitbox`. La expectativa de dos elementos puede ser válida en versiones anteriores, pero es incompatible con el dump utilizado. No se elimina un elemento real para mejorar la puntuación. Referencia: https://robloxapi.github.io/ref/updates/index.html (buscar `AvatarSettingsHitAndTouchDetectionMode.UseHitbox`).

## Alcance de las implementaciones

* Las consultas de geometría usan cajas orientadas para las partes y devuelven el impacto más cercano. No simulan la geometría exacta de meshes/esferas ni Terrain o grupos de colisión. El filtrado y el valor `CanQuery` básico sí se consideran.
* La gravedad calcula caída balística **solo** para partes independientes sin colisión y sin anclar; no resuelve colisiones, fuerzas, ensamblajes ni humanoides. No equivale al motor de física.
* Los tweens manejan estado, pausa, cancelación, repeticiones y ciertos tipos interpolables mediante el reloj virtual. CFrame y otros tipos sin interpolación implementada se mantienen hasta el extremo. Las curvas de rotación admiten modos Linear y Constant; Cubic lanza un error explícito.
* El modelo de cámara usa una proyección pinhole sin insets; el layout GUI es limitado. `ScaleTo` y `PivotTo` cubren BaseParts descendientes pero no reproducen todas las reglas de ensamblajes, accesorios y pivotes de Roblox. La lista de animaciones solo incluye tracks que el simulador registre; no es un motor de animación.
* Las señales de la entrega anterior usan dispatch sincrónico para algunas familias; el scheduler real de Roblox difiere. El ajuste de `_G` no oculta funciones del entorno global directo ni prueba que Catmio sea indetectable.
* No hay comparación diferencial con cliente o Studio ejecutable. El runtime Lune y el API dump son referencias parciales, no un sustituto de Roblox. El aislamiento de scripts de terceros con Linux Landlock/seccomp es de mejor esfuerzo y no reemplaza una sandbox auditada.
* Se preservaron los cambios previos para omitir el comentario y POST opt-in de Stellar. El runner de producción no es una sandbox completa. La comprobación externa de sintaxis con `luau-compile` fue omitida por no estar disponible.

## Reproducir

En la raíz del proyecto completo: `./lune run tests/run.luau`; `./lune run main.luau tests/fixtures/user-global-check.luau /tmp/global-output.lua`; `./lune run main.luau tests/fixtures/compat-user-regressions.luau /tmp/compat-output.lua`.

Para pruebas externas aisladas en Linux: `CATMIO_RESTRICTED_LUNE=/ruta/lune-0.10.9 python scripts/run_isolated_probe.py INPUT PREFIX`. 0.10.9 Linux utilizado: SHA-256 `65dbe3496103e34c9fb07195f6540fde6d7688fece4c29736245dc0d4949e6ce`. Logs en `logs-compat/`. Requiere Landlock y libseccomp. La fuente de eUNC y el benchmark del usuario se proporcionan por separado; no se modificaron ni redistribuyeron en este paquete.

El ZIP fuente excluye los ejecutables `lune` y `lute` para ahorrar espacio; se pueden obtener del paquete base anterior `catmio-correccion-lune.zip` o de las versiones compatibles indicadas en README. El ZIP completo sí los incorpora. Los parches se aplican por orden sobre la reconstrucción anterior, no son directamente un diff único contra la rama GitHub. Estos cambios se aplicaron sobre la historia real de la rama principal del repositorio antes de su publicación.
