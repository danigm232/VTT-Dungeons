---
name: dungeons-godot-testing
description: >-
  Ejecuta pruebas funcionales, validación de escenas, comprobación de scripts y verificación
  no destructiva en Godot 4.7.2 (proyectos Retiro, Pecio, Campamentos, Viajes 2D y Mesa Unificada)
  más pruebas de interfaces web/móvil con Playwright MCP o Chrome DevTools.
---

# Dungeons — Pruebas en Godot 4.7.2 e Interfaces VTT

## Objetivo

Validar cambios técnicos y escenas de Dungeons con rigor reproducible, sin contaminar escenas
reales, guardados (`data/`), puertos vivos (`3000`, `47930`) ni cambios ajenos.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md)
- [docs/evidence/GODOT_UNIFIED_TABLE_20261128.md](../../../docs/evidence/GODOT_UNIFIED_TABLE_20261128.md)
- [PROJECT_STATE.md](../../../PROJECT_STATE.md)

## Herramientas recomendadas

- **Godot MCP** (`get_godot_version`, `list_projects`, `get_project_info`, `run_project`, `get_debug_output`, `stop_project`, `get_uid`).
- **Godot CLI consola (`Godot_v4.7.2-stable_win64_console.exe`)** para suites `--headless --script ...` y `--check-only`.
- **Playwright MCP** (`browser_navigate`, `browser_snapshot`, `browser_take_screenshot`, `browser_resize`, `browser_console_messages`) para `godot-table/mobile.html`, `dm_mobile.html` e informes HTML.
- **Chrome DevTools MCP** cuando se requiera depuración interactiva de DOM, cookies, accesibilidad, LCP o memoria.

## Procedimiento

1. **Verificar estado Git y aislamiento:** confirmar que no hay procesos de la mesa viva usando `3000`/`47930` y aislar pruebas que escriban archivos en carpetas temporales.
2. **Validación rápida de sintaxis y proyecto:** usar Godot MCP (`get_project_info`) o `--headless --check-only` sobre los scripts modificados.
3. **Suites automatizadas:** ejecutar las suites pertinentes al módulo tocado (layout, cámara, salidas, rutinas, combate, mochila, viajes, mesa unificada) registrando exactamente `PASS / FAIL`.
4. **Prueba en Forward+:** para cambios visuales, shaders, UI o físicas de cámara, ejecutar siempre una pasada real en Vulkan Forward+ además de `--headless`.
5. **Interfaces web/móvil:** usar **Playwright MCP** con viewport escritorio y móvil (`390×844`) para comprobar consola sin errores, diseño responsivo y flujos táctiles.
6. **Cierre limpio:** verificar que no quedan procesos Godot/Node huérfanos ni artefactos temporales dentro del repositorio.

## Restricciones

- No usar `create_scene`, `add_node` ni `save_scene` de Godot MCP sobre escenas reales sin autorización explícita; validar en proyecto temporal.
- No afirmar que una prueba pasó si no se ejecutó tras el último cambio.
- No tocar `data/`, PDF comerciales ni credenciales.

## Pruebas y criterios de aceptación

- `0` errores bloqueantes en consola / `get_debug_output`.
- Resultados exactos `PASS/FAIL` citando el comando o suite ejecutada.
- Distinción explícita entre prueba técnica, revisión visual, aceptación del usuario y ensayo físico en mesa.
