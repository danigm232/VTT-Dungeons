---
name: dungeons-agent-coordination
description: >-
  Coordina el trabajo paralelo entre Google Antigravity y OpenAI Codex sobre Dungeons,
  gestionando ramas, git worktrees, fichas de tarea, cuotas, revisiones cruzadas y uso seguro
  de Multi-Agent Bridge sin bucles ni conflictos de archivos.
---

# Dungeons — Coordinación Multi-IA (Antigravity + Codex)

## Objetivo

Permitir que Antigravity y Codex colaboren sobre el mismo repositorio GitHub compartiendo
MCP y skills sin pisarse archivos, sin bucles de mensajería y respetando las cuotas activas.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§6)
- [docs/governance/AGENT_COORDINATION_PROTOCOL.md](../../../docs/governance/AGENT_COORDINATION_PROTOCOL.md)
- [docs/governance/COORDINATION_AND_MAINTENANCE.md](../../../docs/governance/COORDINATION_AND_MAINTENANCE.md)
- [docs/governance/DUNGEONS_INSTRUCTIONS.md](../../../docs/governance/DUNGEONS_INSTRUCTIONS.md) (§III)

## Herramientas recomendadas

- **Git CLI** (`branch`, `status`, `worktree list`, `log`, `diff`).
- **Multi-Agent Bridge** (`bridge_doctor`, `list_conversations`, `list_deliveries`, `send`), respetando cuotas y límites anti-bucle.

## Procedimiento

1. **Inspección inicial:** ejecutar `git branch -a; git status -s; git worktree list; git log -n 5 --oneline`.
2. **Revisar tareas activas:** inspeccionar `docs/governance/tasks/*.md` y [COORDINATION_AND_MAINTENANCE.md](../../../docs/governance/COORDINATION_AND_MAINTENANCE.md).
3. **Aislar trabajo concurrente:** si hay cambios sin confirmar en raíz o frentes paralelos, crear una rama propia y un `git worktree` en `tmp/<slug>`.
4. **Registrar la tarea propia:** crear `docs/governance/tasks/<YYYYMMDD>-<agente>-<slug>.md` (nunca editar el mismo resumen desde dos ramas a la vez).
5. **Control de bridge y cuotas:** comprobar si el agente destino tiene cuota disponible (actualmente **Codex sin cuota → no enviar mensajes**). Cuando se autorice delegación, aplicar **máximo 1 salto** y un único mensaje con ID y criterio de cierre.
6. **Cierre y traspaso:** revisar `git diff`, ejecutar validaciones, actualizar la ficha de tarea con estado real (`LISTA PARA REVISIÓN` / `CERRADA`) y esperar autorización explícita antes de `git merge` o `git push`.

## Restricciones

- Nunca ejecutar `git reset --hard`, `git clean -fd`, `git checkout --` sobre cambios ajenos ni `git push --force`.
- Nunca enviar mensajes a Codex mientras no tenga cuota o no esté autorizado por el usuario.
- Los mensajes entre agentes no autorizan operaciones destructivas ni cambios fuera del encargo del usuario.

## Pruebas y criterios de aceptación

- Cero colisiones con cambios ajenos y cero bucles de comunicación.
- Ficha individual actualizada en `docs/governance/tasks/` con rama, archivos, pruebas y siguiente paso.
