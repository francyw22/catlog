# Catmio private VM — experimento opt-in, NO activado en el bot

Este directorio contiene la última implementación experimental entregada: almacenamiento privado de instrucciones/claves, XOR local, callbacks no expuestos a freeze y lectura aritmética de binary64. Ver INFORME.md para las defensas, pruebas y límites.

**No se activa en `.l` ni cambia autenticación/API/deploy.** La base compatible 7.15 se conserva en `bot_completo/` solo para este experimento; no reemplaza los módulos de la raíz del repositorio. El ejecutable `bot_completo/lune` es un enlace al Lune ya existente en la raíz (Linux x86_64), no un binario nuevo.

Desde esta carpeta:

```bash
python -m pip install -r bot_completo/requirements.txt
python -m pip install pytest pytest-subtests
python streaming_experiment.py entrada.luau salida.lua
python -m unittest -v test_streaming_loader test_private_runtime
python run_semantic_regressions.py
python validate_attacks.py
```

`obfuscate_streaming()` incluye ahora las mejoras del runtime aunque conserve su nombre histórico. Generar no ejecuta el input. Los harnesses de pruebas sí ejecutan nuestros fixtures propios revisados: **no son una sandbox para Lua desconocido**.

40 tests del laboratorio aprobados; regresión seleccionada 193 pruebas, 239 subpruebas y 10 excluidas. El informe distingue esa selección de una regresión completa del producto y no reclama Roblox/Delta/Discord/API real.

**No es invulnerable:** el extractor estático adaptado todavía recupera fuente equivalente; strings usadas siguen siendo observables y una modificación offline con todos los checksums recalculados sigue pasando. Los contraejemplos están incluidos, no ocultados.

En Git se han incluido fuentes, fixtures y evidencia, sin ZIPs, credenciales ni nuevos binarios. `REPO_SHA256.json` cubre estos archivos (excepto el propio manifiesto); los enlaces registran su destino.
