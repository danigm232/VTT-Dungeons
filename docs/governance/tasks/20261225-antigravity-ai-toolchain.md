# Tarea: Instalación y configuración del ecosistema de herramientas IA

- **Identificador de tarea:** `AI-TOOLCHAIN-20261225`
- **Agente responsable:** Antigravity (`Gemini Helium`)
- **Rama y worktree:** `feat/godot-camps-redesign` · raíz (solo archivos nuevos de `.agents/skills/` y `docs/governance/`, sin tocar cambios locales previos de otras sesiones)
- **Objetivo:** Auditar hardware/software del PC Windows, instalar herramientas gratuitas compartidas (MCP de Godot, Blender y Playwright; RenderDoc portable; FFmpeg; uv), evaluar ComfyUI, crear las 9 skills compartidas en `.agents/skills/` y documentar protocolo de coordinación y perfilado.
- **Archivos y sistemas afectados:**
  - Fuera del repo: `%USERPROFILE%\.dungeons-tools\`, `%USERPROFILE%\.gemini\config\mcp_config.json`, `%USERPROFILE%\.codex\config.toml`, `%APPDATA%\Blender Foundation\Blender\4.5\scripts\addons\blender_mcp_addon.py`
  - En el repo (nuevos): `.agents/skills/dungeons-*/SKILL.md` (9 skills), `docs/governance/AGENT_COORDINATION_PROTOCOL.md`, `docs/governance/PERFORMANCE_PROFILING_GUIDE.md`, `docs/governance/AI_TOOLCHAIN_SETUP_20261225.md`, esta ficha.
- **Estado:** **LISTA PARA REVISIÓN**
- **Dependencias:** Ninguna (solo lectura de archivos de gobernanza existentes).
- **Bloqueos:**
  - Codex sin cuota (configuración lista, **0** mensajes enviados).
  - Disco `C:` con `~11,2 GB` libres (ComfyUI marcado como incompatible en este equipo).
  - Sidecar de `multi-agent-bridge` falla con `OPENSSL_internal:NO_CIPHER_MATCH`; host Node.js de sistema sigue operativo.
- **Último commit:** pendiente (cambios locales sin commit; esperando revisión del usuario).
- **Fecha de actualización:** 2026-12-25
- **Siguiente paso:** Reiniciar/abrir nuevas sesiones de Antigravity y Codex (cuando recupere cuota) para cargar los 3 MCP (`godot`, `blender`, `playwright`) y las 9 skills de `.agents/skills/`.
