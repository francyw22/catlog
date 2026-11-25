# Estado de UNC, eUNC v5 y sUNC

Catmio es un simulador/trazador basado en Lune, no Roblox ni un executor. La
presencia de una función o un resultado aprobado no demuestra que implemente
completamente la operación real. Studio es útil como referencia de API, pero
no provee las funciones específicas de los executors. No se ha ejecutado Studio
ni comprobado estos resultados dentro de Roblox o en un móvil.

## Fuentes identificadas

* UNC: `https://raw.githubusercontent.com/unified-naming-convention/NamingStandard/main/UNCCheckEnv.lua`, SHA-256 `068447242986b338036a4a80288762ea20be51e6b2d6e4c14530a83e33cbb1a9`.
* eUNC: archivo `eunc_v5.txt` facilitado por el usuario, SHA-256 `6395e309d2d2708827013d10022fc73c0f7a773a9c90318902752727b7f39f8d`. Es el benchmark que se identifica como eunc v5 by kolenvlogger; no se asume que sea equivalente a otras suites eUNC.
* sUNC: `https://script.sunc.su/`, redirigido a `https://script.sunc.io/`, SHA-256 del cargador `dc3c22ab2b71d20c0cf02003c9f0bb0b6f22a878d6151e9bd32ae240980394e2`. Su carga enlazada en GitHub tenía SHA-256 `d7140e4f75468f89c1d7317862c9395c89619314fee1acde1f1c2f3871cf79f8`; fue ejecutada directamente para evitar red en tiempo de prueba. Es una carga ofuscada, por lo que no se afirma que sea funcionalmente equivalente al cargador con acceso a red.

## Medición y límites

Ejecución local Linux x86-64 con Lune 0.8.9. Para este experimento se
restringieron lecturas y escrituras con Landlock, se prohibieron syscalls de red
con seccomp y se limitaron tiempo, CPU, memoria y tamaño de archivo. No es una
prueba de seguridad del bot de producción. Las pruebas de red necesariamente
pueden fallar por el aislamiento y se anotan como tales.

* eUNC v5: antes 800/1076, después 808/1076; 268 fallos pendientes. La mejora
  corresponde a búsquedas de jerarquía, hijos y etiquetas; ningún fallo nuevo
  en este benchmark. La cifra es la reportada por el propio script en el mock.
* UNC: 57/83 y 26 fallos, 69 %, una categoría de aliases no definidos, sin
  cambio. Los tests sin callback no cuentan en ese denominador. Incluye prueba
  de red, que no puede pasar en este aislamiento; otras implementaciones mock
  pueden aprobar comprobaciones limitadas sin tener semántica completa.
* sUNC: la carga enlazada no completó tras el límite de CPU de 45 segundos;
  produjo una traza de ejecución, no un resultado o porcentaje verificable.
  No se infiere un resultado de sUNC.

Los 26 fallos UNC observados incluyen caché de instancias, hooking, bytecode,
debug (constantes/upvalues/stack), archivos, metatablas, propiedades y request.
La llamada request requiere red y quedó bloqueada a propósito. No se alteraron
los benchmarks ni se suplantaron sus resultados. Algunas de esas capacidades
dependen del VM o del proceso de Roblox y no pueden garantizarse mediante mocks
ni obtenerse con solo inspeccionar un ZIP de Studio.

## Cambios implementados

Las búsquedas `FindFirstChildOfClass` ya no devuelven una instancia inventada;
`FindFirstChildWhichIsA` busca subclases y admite recursión. `GetChildren`
refleja el estado actual y la asignación `Parent = nil` desprende el objeto.
Las etiquetas admiten alta y baja mediante Instance o CollectionService y
`HasTag` devuelve booleanos. Pruebas concretas en
`tests/fixtures/hierarchy-tags-regression.luau`.

No se declara 100 % UNC, eUNC ni sUNC. Quedan 268 fallos del eUNC v5 aportado,
26 del UNC medido, y sUNC sin puntuación. Muchas APIs y casos continúan siendo
simulados o incompletos; los resultados pueden variar entre versiones.
