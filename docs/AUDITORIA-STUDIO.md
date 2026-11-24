# Auditoría de compatibilidad con Roblox Studio

## Fuentes y límites

La revisión usa la distribución oficial de Windows Studio `0.748.0.7481526`,
`version-8d7a1009c17e4ff8`: documentación inglesa del paquete `content-api-docs.zip`,
`ReflectionMetadata.xml` y el ejecutable incluidos en `RobloxStudio.zip`. El ZIP del
programa se verificó frente al tamaño y MD5 del manifiesto oficial: 121.733.637
bytes, `97b8e07846bae48e71e272ec8feac338`. La reflexión extraída coincide byte a byte
con la del ZIP. El EXE tiene 223.949.776 bytes, SHA-256
`c862fc233283a246197fa6ff167e99a31bcb90008e69f39b4a5743ed54a79017`: es un binario
PE32+ x86-64 con 10 secciones, código nativo y datos, **no fuente Luau**. Se
inspeccionó sin ejecutarlo; sus cadenas o secciones no demuestran el comportamiento
real de una función. No se incorpora el ejecutable al repositorio.

**Corrección de procedencia:** `core/io/apidump.json` ya estaba en el proyecto.
No se ha demostrado que ese archivo proceda del Studio oficial ni que coincida
con la versión examinada. Una comparación de nombres con documentación oficial
no establece su origen ni valida permisos, tipos o comportamiento. Los 489
suplementos fijados en el código tampoco se convierten en datos oficiales por
coincidir con un nombre; algunos son aproximaciones no verificadas.

La documentación inglesa tiene 19.835 entradas. Se identificaron 632 clases con
páginas de referencia y todas aparecen por nombre en el dump existente. De 4.502
nombres de miembros de esas clases, 4.495 aparecen en la clase o en su herencia
en el dump. Siete no aparecen; corresponden a ajustes/etiquetas de Studio, no se
añadieron automáticamente porque la documentación no determina su API ejecutable.
El XML de reflexión contiene 428 entradas de clase y 1.197 de miembros, no un
dump completo. El informe se reproduce sin red con:

```sh
python scripts/audit_studio_metadata.py Roblox-api-docs-en-us.json ReflectionMetadata-Studio.xml
```

Los dos archivos oficiales se pasan por ruta; no se redistribuyen en el repositorio.
El resultado no prueba los tipos ni el comportamiento, ni que esos miembros sean
accesibles a un script normal. No se ha comparado ejecutando Studio o un executor
real, ni en Android/Termux.

## Defectos reproducidos y correcciones

En el simulador y basándose en la documentación incluida en Studio se corrigieron:

- `UDim2.X/Y` tenían tipo `UDim2` en vez de `UDim`; se corrigen también `new`
  con dos `UDim`, `fromScale`, `fromOffset`, suma y resta.
- `Vector2.one.Magnitude` daba raíz de 3, ahora da raíz de 2.
- `CFrame` ignoraba la orientación al comparar, perdía rotación al multiplicar
  y `lookAt` no orientaba; ahora conserva una matriz de rotación, orienta para
  vectores no degenerados, admite multiplicación con `Vector3` y la sobrecarga
  de 12 números. También corrige `Rotation` y componentes de la traslación.
- El filtro de líneas repetidas podía omitir la siguiente línea diferente; se
  comprueban las dos mitades completas de la ventana.

Las pruebas están en `tests/fixtures/studio-datatypes-regression.luau` y
`tests/test_rendering_trace.py`. Son pruebas de CatLog/Lune: no certifican Roblox.

## Pendiente importante

`CFrame.lookAt` usa una aproximación para posiciones iguales o ejes paralelos;
no se han validado casos extremos y errores contra Studio. Faltan muchas
sobrecargas y semánticas nativas (por ejemplo la sobrecarga de cuaternión de
`CFrame.new`), propiedades, permisos y servicios; `CFrame`, señales, física,
renderizado y red no son el motor de Roblox. La extracción de plugins/bytecode
existente es solo para investigación: no reconstruye los fuentes ni instala el
motor. No se garantiza evitar `dtc` en otros detectores. La traza no es una
reconstrucción completa del script y el `script-v4.lua.txt` sigue sin un dump
completo verificado.
