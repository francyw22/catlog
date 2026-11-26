# Seguridad del bot: limitaciones y despliegue

Los scripts recibidos son código no confiable. El sandbox Luau no es una
frontera de seguridad. El worker ahora exige Linux con Landlock ABI >= 2 y
libseccomp: si cualquiera falla, se rechaza la ejecución. Cada trabajo recibe
un directorio propio, sin secretos del entorno ni archivos del checkout. El
kernel bloquea sockets de red, acceso al resto del sistema de archivos, las
llamadas de inspección de otros procesos y operaciones peligrosas; se aplican
límites de CPU, salida, memoria y descriptores. Esto es defensa en profundidad,
no una garantía de contención absoluta. Ejecute el bot en una VM dedicada sin
credenciales de terceros ni acceso a redes internas. Mantenga kernel, Docker y
dependencias actualizados y monitorice actividad. El bot de Discord y el
fetcher necesitan red, por lo que el contenedor completo no es una barrera de
red para el proceso principal.

Use Docker Compose sobre un host con Landlock y seccomp habilitados y un perfil
que permita `landlock_create_ruleset`, `landlock_add_rule` y
`landlock_restrict_self`: usuario no root, root de solo lectura, sin
capacidades, no-new-privileges, tmpfs y límites de memoria/procesos. Se prueba
al ejecutar, y si la política del host impide la configuración, falla cerrado.
En Windows, Android o kernels incompatibles no se ejecutan scripts con esta
versión: no hay modo de retroceso inseguro. Node/Prometheus también queda
deshabilitado hasta disponer de su propio aislamiento evaluado. Stellar sigue
siendo opt-in (`CATMIO_STELLAR_POST=1`): un broker del proceso principal valida
y limita el contenido, usa solo el endpoint fijo de Stellar, comprueba las IP
públicas y no sigue redirecciones. Activarlo autoriza la publicación de datos a
un tercero; si no se desea esa salida, déjelo apagado.

El fetcher solo acepta HTTPS, puerto 443 y una lista estricta de hosts
predeterminados; valida DNS y cada redirección. `CATLOG_FETCH=off` deshabilita
la descarga; `CATLOG_FETCH_ALLOW` sustituye la lista. Confiar un dominio puede
revelarle la IP de salida del servidor; una allowlist no proporciona anonimato.
No use hosts arbitrarios. Discord y las dependencias siguen teniendo acceso a
red, y un atacante puede intentar ataques a nivel de aplicación o denegación
de servicio. Un proxy de salida y políticas de red del host siguen siendo
necesarios; no hay defensa perfecta ni garantía de cero vulnerabilidades.

Los diagnósticos del archivo `catmio'4209350.lua.txt` muestran una enumeración
del entorno simulado y el texto `executor_info.txt`; no demuestran que ese
archivo existiera, que alguien lo eliminase o que se hayan extraído secretos.
Se deben revisar registros reales del servidor para determinar qué ocurrió.
Si se expuso cualquier token, revóquelo y genere uno nuevo. Nunca publique el
contenido de `.env` ni suba credenciales al repositorio.

## Límites adicionales de la evidencia

El sandbox permite que el worker lea su copia del motor, los datos de `core`
y bibliotecas compartidas necesarias del sistema. No coloque secretos en esas
ubicaciones ni considere que su código es secreto frente a un atacante. El
proceso principal conserva el token de Discord y acceso a la red; un fallo en
Python, Discord o sus dependencias no queda aislado por el sandbox del worker.
Los ZIP y analizadores también son superficies de ataque. No se han auditado
formalmente todos los caminos, ni probado el despliegue Docker en este entorno.
