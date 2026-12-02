# Environment v5: catálogo de servicios y APIs, grupos de colisión

Documento histórico de v5. La continuación está descrita en [ENVIRONMENT_V6_ES.md](ENVIRONMENT_V6_ES.md).

Revisión sobre [v4](ENVIRONMENT_V4_ES.md). No añade comandos al bot ni cambia `.l`. **No implementa todas las APIs de Roblox.** Completa el registro y el inventario del dump incluido, añade un subconjunto funcional de PhysicsService y corrige efectos laterales del fallback.

## Servicios del dump

El registro ya no mantiene una copia manual incompleta: se construye desde las clases con tag `Service` en `core/io/apidump.json` y se ordena de forma determinista.

- 352 servicios declarados por el dump.
- Se conservan por compatibilidad 20 nombres anteriores que no tienen ese tag en el dump. Están identificados separadamente; no se presentan como servicios nativos actuales.
- Total del catálogo: 372 nombres.
- Se añaden los 8 ausentes: `BackendReplicatedStorage`, `BackendServerStorage`, `Packages`, `PlaceSettings`, `Preloaded`, `SessionStorage`, `SlimDebugSettings`, `WrapContentProvider`.
- `GetService` valida nombre y receptor, mantiene identidad y devuelve los handles existentes. `FindService` consulta sin crear el servicio.
- Se mantiene el bloqueo previo de `GetService("DebuggerManager")`.
- Prueba contra todos los servicios del dump, salvo ese bloqueo explícito, y contra la superficie callable de sus métodos declarados. **Se comprueba descubrimiento/tipo de función, no el comportamiento de todos esos métodos.**

Registrar un servicio no reproduce sus privilegios, disponibilidad de cliente/servidor/Studio, backend, estado interno, renderizado o RPC. No se afirma que esos servicios sean accesibles en un cliente Roblox real.

## Inventario completo del dump incluido

Archivo generado: `docs/environment_api_catalog.json`.

| Elemento | Cantidad |
|---|---:|
| Clases | 975 |
| Miembros declarados | 8473 |
| Function | 3655 |
| YieldFunction legado | 29 |
| Propiedades | 3888 |
| Eventos | 880 |
| Callbacks | 21 |
| Enums | 717 |
| Elementos de enums | 4299 |

Conserva las firmas, parámetros/defaults, tipos de retorno, propiedades, tags, security, capabilities y metadatos disponibles seleccionados del dump. Las superclases permiten resolver miembros heredados sin contarlos repetidamente. Incluye hashes de las entradas para comprobar su reproducibilidad.

Los métodos distinguen **coincidencia de nombre de handler** y **ausencia de handler explícito coincidente**. Los demás miembros se marcan como metadata, no como implementación verificada. El runtime también reconoce `YieldFunction` como método callable, evitando tratar un método legado desconocido como propiedad u objeto hijo.

Para regenerar ambos informes:

```bash
python scripts/audit_environment_surface.py docs/environment_surface_v2.json
python scripts/build_api_catalog.py docs/environment_api_catalog.json
```

Inventario de nombres Function: 487 coincidencias y 3168 entradas sin coincidencia. YieldFunction: 4 coincidencias y 25 sin coincidencia. Cero asignaciones duplicadas en la tabla de métodos. Una coincidencia no certifica receptor, retorno, permisos ni semántica nativa. Tampoco se afirma que este dump sea la versión más reciente publicada por Roblox o que incluya todas las APIs globales de Luau/executors.

## PhysicsService: 15 operaciones de grupos con estado local

- `RegisterCollisionGroup`, `CreateCollisionGroup`, `IsCollisionGroupRegistered`.
- `GetMaxCollisionGroups`, `GetCollisionGroupId`, `GetCollisionGroupName`.
- `GetRegisteredCollisionGroups`, `GetCollisionGroups`.
- `CollisionGroupSetCollidable`, `CollisionGroupsAreCollidable`.
- `UnregisterCollisionGroup`, `RemoveCollisionGroup`, `RenameCollisionGroup`.
- `SetPartCollisionGroup`, `CollisionGroupContainsPart`.

El registro comienza con `Default`/ID 0 y está acotado a 32 grupos. Las máscaras de colisión son simétricas y soportan los 32 bits, incluyendo el ID 31 y las relaciones de un grupo consigo mismo. Los listados son copias; las escrituras inválidas no confirman cambios. Los slots liberados se reutilizan con máscaras restablecidas, sin heredar exclusiones del grupo eliminado.

Las propiedades locales `BasePart.CollisionGroup` y el acceso legado `CollisionGroupId` son coherentes con ese registro. Cambiar el nombre de un grupo o eliminarlo no reescribe automáticamente los nombres conservados por las partes. El modelo usa ID 0 al leer el ID de un nombre no registrado; no certifica la semántica física de esos grupos huérfanos.

**Limitaciones:** son metadatos de un trabajo, no un motor de contactos, broadphase, solver, filtrado completo de raycasts ni autoridad real de servidor. La mutación local no comprueba permisos nativos de servidor y no cambia `RunService:IsClient/IsServer`. No se implementan `IkSolve` ni `LocalIkSolve`. Los nombres se restringen conservadoramente a 1–100 bytes; registros duplicados, nombres reservados y argumentos inválidos se rechazan según el subconjunto probado, sin certificar todas las peculiaridades del motor.

Se emite `SIMULATED ENGINE API` y tanto runner como CLI mantienen estado **parcial** conservando la traza. Los errores de ejecución posteriores tienen prioridad sobre ese aviso. Las reglas originales de simulación de backend siguen intactas.

## Fallback de APIs no implementadas

- Serializar un argumento callback ya no lo ejecuta para intentar inferir su cuerpo. Se emite el aviso de cuerpo no observado.
- El resultado opaco del fallback ya no se añade como hijo ficticio del receptor.
- El fallback sigue siendo una aproximación de traza y mantiene el aviso `UNSUPPORTED MOCK API`. **No se cuenta como una API funcional ni como un retorno nativo correcto.**

## Pruebas

```bash
python -m pytest -q
```

Resultado: **409 passed, 11 skipped, 39 subtests passed**, incluyendo 22 pruebas nuevas. Log: `docs/environment_v5_tests.txt`.

Se conservan las regresiones anteriores y la salida sin comentarios salvo el banner Catmio. No se han verificado un cliente Roblox, una sesión Discord conectada o un despliegue Docker. Los tests omitidos no se presentan como verificados.

Contrato de grupos consultado: documentación oficial de [PhysicsService](https://create.roblox.com/docs/reference/engine/classes/PhysicsService). Las pruebas verifican el modelo local descrito, no conformidad con un engine Roblox real.
