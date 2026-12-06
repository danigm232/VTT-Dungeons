# Integración de worktrees — 2026-12-06

- **Agente:** Codex.
- **Rama de integración:** `codex/integracion-worktrees-20261206`, worktree aislado `retiro-marcha-diagonal`.
- **Objetivo:** reunir la marcha diagonal y las líneas paralelas de viaje y mesa sin modificar sus worktrees de origen.
- **Origen confirmado:** `codex/retiro-marcha-diagonal` (`5d53a2ed`) y `feat/travel-2d-v3-1` (`b6369a55`). La rama de sprites se publicó separadamente.
- **Instantáneas locales de cambios sin confirmar:** `codex/snapshot-raiz-20261206` (`09811be3`) y `codex/snapshot-viajes-20261206` (`b14e2513`). Preservan los estados originales sin alterarlos.
- **Candidata:** conflictos de mesa, roles, rutas y bote resueltos localmente; se conservan la boga dibujada y el regreso marítimo del Pecio. Los cambios de las instantáneas y sus precedentes permanecen disponibles en el historial.
- **Verificación ejecutada en copia:** suites de viaje 40/40, 12/12 y 14/14; bote visual 486/486 y farol 21/21. La mesa de revisión se ha construido.
- **Pendiente:** validación integrada de la mesa y recorridos, revisión visual/aceptación y prueba física; revisar el contenido antes de publicar la integración. La repetición integrada histórica de R1 agotó su tiempo al cargar el Pecio.
- **Alcance:** no se modificaron la mesa original, sus puertos ni sus guardados.
