# Senda y escaleras exteriores de Pleamar

- **Identificador de tarea:** PLEAMAR-SENDA-28
- **Agente responsable:** Codex (inicio y `v2`) · Antigravity (cierre visual, integración y validación final a petición del usuario)
- **Rama y worktree:** `feat/godot-camps-redesign`, raíz. Desarrollo y pruebas en copia aislada en `tmp/senda28`.
- **Objetivo:** Naturalizar la senda y ambas escaleras y transmitir peligro por su exposición al mar. Conservar el acceso y la navegación.
- **Archivos y sistemas afectados:** `prototypes/godot-retiro/scripts/pleamar/pleamar_basalt_kit.gd` y `prototypes/godot-retiro/scripts/pleamar/pleamar_cave_builder.gd`.
- **Estado:** LISTA PARA REVISIÓN (integrada en raíz)
- **Dependencias:** [Acantilados y farallones](20261228-codex-rocas-pleamar.md).
- **Bloqueos:** Ninguno.
- **Último commit:** Pendiente, la base de Cuevas es local.
- **Fecha de actualización:** 2026-12-28
- **Siguiente paso:** Revisar [las 7 vistas comparativas autocontenidas](../../../output/pleamar-senda-28/index.html) y probar el recorrido en mesa en bajamar y pleamar.

## Mejoras aplicadas (Codex `v2` + cierre Antigravity)
- **Escaleras exteriores peligrosas y naturales (`ExteriorWestCliffStaircase`, `ExteriorEastCliffStaircase`):**
  - Sustitución de la cortina vertical plana bajo los peldaños por núcleo retraído oscuro + nervios/salientes erosionados de acantilado cayendo en picado al mar y colmillos rocosos dentados en la espuma al pie de la caída.
  - Peldaños fracturados con `append_coastal_tread` y erosión más profunda + verdín húmedo resbaladizo en el borde expuesto al vacío marino (`sea_edge_local`), leve serpenteo natural y variación orgánica de anchura sin alterar `Safe_Ramp_*`.
- **Senda costera naturalizada (`ShoreLedges` / `MM_ShorePath`):**
  - Ruptura completa del patrón de cuadrícula de 1,5 m mediante desfase orgánico, giros continuos, losas solapadas de tamaño irregular y borde sur mordido por el oleaje sobre cantos y espuma blanca.
- **Verificación:** 7 pares `1600×900` en `Vulkan Forward+` con cámaras/mareas idénticas (`output/pleamar-senda-28/index.html`, 14 JPEG embebidos + `hashes-sha256.json`), `DRAWS=117/64`, `VRAM=797,7 MiB`, conservando exactamente `653` casillas en bajamar y `584` en pleamar y todas las suites headless en verde.
