# Auditoría de Studio y RenderingTest

## Alcance y fuentes

El material examinado procede de la distribución oficial de Studio para Windows
`0.748.0.7481526`, `version-8d7a1009c17e4ff8`. Su `ReflectionMetadata.xml`
menciona `RenderingTest` como clase insertable, pero ese fragmento no define
su comportamiento. La documentación `Roblox-api-docs-en-us.json` incluida en
Studio documenta, entre otros, `CFrame.new(Vector3)` y `CFrame.Position`.

La carpeta de scripts y las fuentes recuperadas de plugins se extrajeron para
investigación: **no se integraron como un motor funcional**. CatLog usa un
simulador Luau sobre Lune y los datos de `core/io/apidump.json` ya presentes en
el repositorio. No se ha establecido aquí la procedencia ni la equivalencia de
versión de ese API dump con el Studio mencionado. El ejecutable de Studio es
código nativo Windows; importar scripts o metadatos no lo convierte a Luau.

## Hallazgos reproducidos

Con el ejemplo de `tests/fixtures/rendering-probe.luau`, antes del arreglo
`c1` y `c3` eran verdaderas, pero `c2` era falsa: escribir `CFrame` dejaba
`Position` en `(0, 0, 0)`. El resultado fue `dtc`.

En pruebas adicionales del simulador se observó:

| Observación inicial | Cambio realizado |
| --- | --- |
| `CFrame.new(Vector3.new(4,5,6))` provocaba un error | Se acepta la sobrecarga de un vector y se conserva la posición. |
| `typeof(CFrame.new(1,2,3).Position)` devolvía `CFrame` | Devuelve `Vector3`; también se corrigieron `identity`, `Angles` y `lookAt`. |
| Dos accesos al mismo evento devolvían proxys distintos | Se guarda por instancia y evento; no se comparte entre instancias. |
| `RenderingTest` aceptaba cadenas para `Position` y `FieldOfView` | Se valida el tipo de esas propiedades y de `CFrame` y `QualityLevel`. |
| `RenderdocTriggerCapture` devolvía un proxy como si hubiese tenido éxito | Registra el intento e indica que RenderDoc no está disponible en el simulador. |

También se sincroniza `RenderingTest.Position` al escribir `CFrame`. El ejemplo
ahora produce `ud` en CatLog, pero la tercera condición acepta el error que
contiene «RenderDoc»: eso **no significa que se haya capturado una imagen**.

## Pendiente y límites

- Escribir `RenderingTest.Position` todavía no actualiza `CFrame` en sentido
  inverso; falta comprobar los detalles en Studio antes de definir el cambio.
- `CFrame.lookAt` conserva la posición, pero no calcula la orientación completa.
- `CFrame` compara la traslación pero puede ignorar la rotación.
- `typeof(UDim2.new(1,2,3,4).X)` devolvió `UDim2`, no `UDim`.
- Leer una propiedad inexistente de `Part` devolvió `nil`; el comportamiento
  esperado y los mensajes exactos deben validarse frente a Studio.
- Las señales son proxys simulados; estabilidad de identidad no implementa
  toda la conexión, temporización y entrega de eventos de Roblox.
- Los valores iniciales, permisos, asignaciones y operaciones nativas no se
  han comparado contra una ejecución de Studio real. Un detector que pasa no
  demuestra compatibilidad global ni que otras pruebas vayan a pasar.

## Reproducir las pruebas de CatLog

```sh
python -m unittest discover -s tests -p 'test_rendering_trace.py' -v
./lune run tests/run.luau
```

Requiere Lune compatible y dependencias del proyecto. Estas pruebas ejecutan
CatLog en Lune, no Studio ni Android. Los resultados pueden diferir entre
versiones de Studio, permisos y entornos. La comprobación diferencial contra
Studio real sigue pendiente.
