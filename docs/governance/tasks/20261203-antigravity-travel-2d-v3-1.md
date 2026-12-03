# Tarea: Travel System 2D V3.1 — Jugabilidad, formación dinámica, integración de interfaces y corrección del movimiento ambiental

- **Identificador de tarea:** TRAVEL-2D-V3-1-20261203
- **Agente responsable:** Antigravity
- **Rama y worktree:** `feat/travel-2d-v3-1` · `tmp/travel-2d-v3-1` (partiendo de referencia estable `feat/travel-2d-v3` `14c856e7`)
- **Objetivo:** Evolucionar Travel System 2D V3 (Bloques 1–4) hacia jugabilidad activa y plena integración dentro de Dungeons sin reconstruir escenarios ni perder calidad artística:
  1. Selección dinámica de orden de marcha (`1..N` participantes, compañeros/PNJ/criaturas) en fase de preparación y en vivo con sincronización anti-conflictos.
  2. Integración unificada en las tres modalidades reales de Dungeons (Interfaz General del DM, Interfaz de Jugadores escritorio/LAN móvil y Proyector limpio sin controles privados) sobre una única fuente de verdad.
  3. Corrección del movimiento ambiental (anclaje estricto de raíces/troncos en shader por píxel, clasificación rígido/flexible/dinámico, coherencia del viento y alineación de planos Parallax2D).
  4. Movimiento manual individual (horizontal + profundidad transitable), marcha automática opcional cancelable, convivencia mixta, separación configurable (`15 m` por defecto) y reagrupamiento real, cámara adaptativa con foco DM e indicadores de borde, reloj único compartido, adaptación marítima (`P3`/`R1`) y persistencia/reconexión segura.
- **Archivos y sistemas afectados:** `prototypes/godot-travel/core/*`, `prototypes/godot-travel/shaders/travel_foliage_sway.gdshader`, `godot-table/{table.gd,lan.gd,mobile_bridge.gd,mobile.html}`, pruebas y documentación en `docs/`.
- **Estado:** CERRADA (verificación técnica y visual completadas; pendiente aceptación del usuario y prueba física en mesa/móviles)
- **Dependencias:** `feat/travel-2d-v3` (`14c856e7`), contrato 3D↔2D y activos V3/V4 existentes.
- **Bloqueos:** ninguno.
- **Coordinación y exclusiones estrictas:** No se tocaron `tmp/travel-2d-v2` (Codex `ROWBOAT-20261202`), la raíz `feat/godot-camps-redesign` ni `tmp/skill-transition`. No se inició Entrega 2 (`O1–O3`, `G1`). Rama `feat/travel-2d-v3-1` sincronizada sin fusionar para evitar interferencias.
- **Evidencia final:** [`docs/evidence/TRAVEL_2D_V3_1_20261203.md`](../../evidence/TRAVEL_2D_V3_1_20261203.md) · **607/607 PASS (0 FAIL)** · GPU `119.0–208.3 FPS` (1080p Forward+) · `18` capturas + `4` vídeos 30 FPS + informe HTML/ZIP offline (`39.45 MB`).
- **Fecha de actualización:** 2026-12-03
- **Siguiente paso:** Revisión/aceptación del usuario, prueba física presencial con proyector y móviles LAN, y fusión coordinada cuando Codex cierre sus ramas activas.
