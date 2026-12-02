# Verificación anterior de la extracción estática

La verificación más reciente del envlogger está en `ENVLOGGER_MEJORAS_ES.md`.

## Pruebas

Comando, ejecutado desde el proyecto actualizado:

```
python -m pytest -q
```

Resultado: **290 passed, 11 skipped, 39 subtests passed**. No hubo fallos en la ejecución final. Las pruebas omitidas no cuentan como verificadas. Las 22 pruebas nuevas de extracción genérica están incluidas en este resultado.

No se verificaron un despliegue real en Discord, Docker ni la ejecución de esta muestra en Roblox. No se ejecutó su payload.

## Muestra adjunta

Se procesó `message (39).txt` con el worker real en modo genérico.

- Estado devuelto: parcial, `ok=False`.
- 12 prototipos, 966 palabras de instrucciones, 586 constantes de estado inicial.
- Contenedor: 13940 bytes.
- 23 entradas en el ZIP de artefactos, incluyendo informe e inventario.
- Sin avisos de presupuesto agotado para esta muestra.
- Todos los hashes SHA-256 de candidatos cotejados con sus bytes dentro del ZIP.
- Los 85635 tokens de la muestra original y de la entrada normalizada conservan clase y contenido; los strings conservan exactamente su valor en bytes.
- SHA-256 de la entrada normalizada entregada: `7301f5e0467a524d9085f6e325599b2008031d4c3d7d452b422f2514574914c5`.

El compilador oficial de Luau aceptó tanto la muestra original como la entrada normalizada en **-O1 y -O2**, sin invocar ninguna de las dos. En **-O0 ambas fallan por el mismo límite de 200 registros locales**. No se presenta -O0 como una validación pasada.

El contenedor incluye un sled virtual enorme y la VM no ha sido eliminada. La normalización no convierte esta muestra en fuente desofuscada.

## Aplicación

El ZIP de actualización incluye archivos nuevos/modificados para superponer sobre el proyecto anterior. No incluye credenciales, `.env`, bases de datos, ejecutables ni dependencias instaladas. No se realizó ningún push ni despliegue.
