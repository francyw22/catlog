# Prueba de compatibilidad «message (22) (2).txt»

El script facilitado por el usuario tiene SHA-256
`d22c84347b4beefd8e3888887a521c30d30a9cab1bf8db84112e5b953500772f`.
Se ejecutó sin modificar, con Lune 0.8.9 en Linux y con aislamiento de prueba
Landlock/seccomp, sin red. Resultado de ese script: antes 2.020/2.203 y ahora
2.050/2.203 (93,1 %). Quedan 153 fallos; no se observó ningún caso nuevo fallido
respecto a la ejecución inicial. El mismo 2.050/2.203 se observó en Lune 0.10.9
antes del último ajuste de BrickColor por identificador. No se ha probado
Android, Studio ni ningún executor real, ni se establece una puntuación UNC,
eUNC o sUNC certificada.

Las operaciones numéricas de `buffer` usan implementaciones del Luau nativo de
Lune y las escrituras se registran en la traza. Se añadieron `math.lerp`, ejes
Vector3, interpolación UDim2, `game:IsLoaded()`, rotación CFrame de eje/ángulo
y numeración/colores BrickColor obtenidos de `@lune/roblox` cuando está presente.
No se ha validado el comportamiento de ejes degenerados ni todos los extremos
o diferencias con Roblox. Véase `tests/fixtures/buffer-math-compat.luau`.

El archivo intenta enviar los resultados a `https://trystellar.wtf/api/submit`
y después llamar al portapapeles. La medición bloqueó la red, por lo que no se
enviaron datos. Si se ejecuta con red, sí podría enviarlos. Además termina con
`assert(stellar, final_link)`: si no existe `stellar`, provoca un error después
de imprimir la puntuación. La traza del envlogger contiene las operaciones
observadas, incluso ese intento de envío y la llamada `assert`; no se han
eliminado ni se ha simulado su éxito.
