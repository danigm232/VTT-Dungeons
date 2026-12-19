# Registro Ligero de Coordinación Multi-IA y Mantenimiento

**Propósito:** evitar duplicaciones y colisiones entre Antigravity, Codex, ChatGPT y colaboradores humanos manteniendo trazabilidad ligera de tareas activas y auditorías de mantenimiento (Nivel A y Nivel B).

**Regla clave anti-conflictos entre ramas:**
- Un registro documental **no sustituye** a trabajar en ramas o `git worktree` separados cuando haya cambios concurrentes en código o escenas.
- Cuando se inicie una tarea en paralelo o de varios bloques, crear/editar **un archivo propio** en `docs/governance/tasks/<YYYYMMDD>-<agente>-<slug>.md` en vez de modificar la misma tabla desde varias ramas.
- Al integrar o cerrar un bloque en la rama principal del equipo, actualizar la instantánea consolidada y el contador de mantenimiento en este archivo.

---

## 1. Plantilla obligatoria por tarea (`docs/governance/tasks/<YYYYMMDD>-<agente>-<slug>.md`)

```markdown
# Tarea: <ID o título corto>
- **Identificador de tarea:** <ej. GOV-20261201-UNIFICACION>
- **Agente responsable:** <Antigravity / Codex / ChatGPT / Humano> (modelo si procede registrar)
- **Rama y worktree:** <rama> · <ruta relativa de worktree o raíz>
- **Objetivo:** <descripción breve del alcance autorizado>
- **Archivos y sistemas afectados:** <rutas clave o módulos>
- **Estado:** <PLANIFICADA | EN CURSO | BLOQUEADA | LISTA PARA REVISIÓN | CERRADA>
- **Dependencias:** <tareas, contratos o ficheros requeridos>
- **Bloqueos:** <ninguno | descripción P0/P1>
- **Último commit:** <hash o "pendiente (cambios locales sin commit)">
- **Fecha de actualización:** <YYYY-MM-DD>
- **Siguiente paso:** <acción concreta o relevo recomendado según V5 §8>
```

---

## 2. Instantánea de frentes activos auditados (01/12/2026)

**13/12 · Candidata separada.** [P1 · Fases 1 y 2](tasks/20261213-codex-p1-diorama.md) en revisión en `codex/p1-diorama-20261213`. Sin cambios en la mesa.

| ID | Responsable | Rama / Worktree | Objetivo | Archivos / Sistemas | Estado | Siguiente paso |
| --- | --- | --- | --- | --- | --- | --- |
| `RETIRO-INTEGRAL-20261213` | Antigravity (`Gemini 4 Neon`) | `feat/retiro-integral-20261213` (`tmp/retiro-integral-20261213`, base `345d816e`) | Auditoría, reconstrucción y mejora integral del Retiro del Dragón (Fases 0–11): cementerio de Brastos + ritual talismán, escaleras/colisiones/`ModularRailingBuilder`, `RiverWaterfallKit` + puente, evasión PNJ, pérgola/hoguera compartidas, carteles y batching `MultiMesh`. | `prototypes/godot-retiro/`, `prototypes/godot-shared/{architecture,water,retreat_a1}/`, `docs/evidence/RETIRO_INTEGRAL_20261213.md` | **LISTA PARA REVISIÓN** en candidata aislada | Revisión visual de `output/retiro-integral-20261213/index.html`, prueba física en mesa y autorización de merge/push. [Ficha](tasks/20261213-antigravity-retiro-integral.md) · [Evidencia](../evidence/RETIRO_INTEGRAL_20261213.md) |
| `EXP01-R1 / EXP01-R2` | Antigravity (`Gemini 4 Neon · High`) | `feat/exp01-r1` (`tmp/exp01-r1`, base `f80afb8e`) | Expedición 01 completa (`R1` Fases 0–5 + `R2` Fases 0–12): ida/vuelta manual Retiro↔Pecio, reconstrucción geográfica 3D/2D, salto HD-2D (`3D-to-2D-V2`), coherencia nocturna, Campamento Playa 3D real, Pecio Z-holdout y optimización GPU/VRAM. | `godot-table/`, `prototypes/godot-{retiro,travel,pecio,campamentos}/`, `scripts/travel-3d-to-2d/` | **LISTA PARA REVISIÓN** en candidata aislada | Revisión visual de `output/exp01-r2/report/index.html`, ensayo físico en mesa y decisión sobre commit/promoción. [Ficha](tasks/20261205-antigravity-expedicion-01.md) · [Evidencia R2](../evidence/EXPEDICION_01_R2_20261206.md) |
| `RETIRO-WALK-20261205` | Codex | `feat/godot-camps-redesign` | Límites de paso y cuadrícula del Retiro. | Jugador, colisiones y cuadrícula del Retiro. | **LISTA PARA REVISIÓN** | Recorrido de los bordes en mesa. [Ficha](tasks/20261205-codex-retiro-walkable-grid.md) |
| `DM-MOBILE-20261204-VFX-SFX` | Codex, relevo de Antigravity | `feat/godot-camps-redesign` (raíz) | Consola privada DM, audio y controles nativos compartidos. | `godot-table/`, relay y estilo compartido | **LISTA PARA REVISIÓN** en candidata aislada | Ensayo físico y promoción posterior de la candidata. [Ficha](tasks/20261204-antigravity-dm-mobile-qr-audio.md) |
| `TABLE-LAN-20261128` | Sesión activa (Godot Mesa Unificada / LAN) | `feat/godot-camps-redesign` (raíz, **cambios locales sin commit**) | Integrar mando móvil LAN en Node.js (`mobile_bridge.gd`, `godot-table-relay.mjs`), reglas firewall/red Windows, mejoras compartidas de combate/ficha/cámara/cargas y documentación en `README.md` y `GODOT_UNIFIED_TABLE_20261128.md`. | `README.md`, `docs/evidence/GODOT_UNIFIED_TABLE_20261128.md`, `godot-table/*`, `prototypes/godot-{campamentos,pecio,retiro,shared}/*`, `scripts/build-godot-table.mjs`, `scripts/start-godot-table.ps1` | **EN CURSO (no tocar ni pisar)** | Concluir prueba en teléfono físico/proyector y revisar commit en su sesión. |
| `SKILL-TRANSITION-WT` | Rama / worktree paralelo | `dev/skill-transition` (`tmp/skill-transition`, commit `45eafc1e`) | Worktree auxiliar de desarrollo/pruebas de ampliaciones de carga web/habilidades. | Worktree aislado `tmp/skill-transition` | **ACTIVO AISLADO** | Conservar sin interferir desde raíz. |
| `GOV-20261201-V1` | Antigravity | `feat/godot-camps-redesign` (raíz, solo archivos de gobernanza y `.gitignore`) | Unificación documental Multi-IA V1 + preservación íntegra de V5 y normas existentes. | `AGENTS.md`, `docs/governance/*`, `ROADMAP_V1.md`, `PROJECT_STATE.md`, `.gitignore`, enlaces en `VISUAL_ART_DIRECTION.md` y `WORKSPACE_MAINTENANCE.md` | **EN CIERRE (pendiente revisión del usuario y prueba real en nueva sesión Codex/Antigravity)** | Validar carga real en un chat nuevo de Codex y otro de Antigravity. |
| `D0 / F0 (Dani + Fer)` | Colaboradores Dani y Fer | Hitos históricos / backlog de coordinación (`main` en `d9ff5e17`) | Líneas específicas definidas en `ROADMAP_COMPARTIDO_DANI_FER.md`, `docs/CODEX_DANI_NEXT.md` y `docs/CODEX_FER_NEXT.md`. | `campaigns/`, `engine/` | **REFERENCIA CONSERVADA** | Consultar antes de cambios compartidos de plataforma/campaña. |

---

## 3. Contador y Registro de Mantenimiento Proactivo (Nivel A y Nivel B)

> Política según [`DUNGEONS_INSTRUCTIONS.md`](DUNGEONS_INSTRUCTIONS.md) §VI (Instrucciones V5 §10): ejecutar **Nivel A** al cerrar cada bloque funcional y lanzar **Nivel B** (auditoría profunda de arquitectura, duplicados, huérfanos, tamaño, CPU/GPU/VRAM/FPS/carga) cada **3–5 bloques importantes** o antes de una nueva versión.

- **Última auditoría profunda relevante (Nivel B / limpieza equivalente):**
  - Espacio/dependencias/limpieza: `2026-11-15` ([`docs/evidence/WORKSPACE_CLEANUP_20261115.md`](../evidence/WORKSPACE_CLEANUP_20261115.md))
  - Tamaño unificación Godot inventariado: `2026-11-28` ([`ROADMAP_V1.md`](../../ROADMAP_V1.md) §2: 2.278 grupos duplicados / ~1,86 GiB entre los 3 prototipos antes de consolidar distribución)
- **Bloques importantes registrados desde la última auditoría Nivel B:** `32` *(+1 Mike y Mía HD, +2 reposo y grupo, +1 integración local 18/12, +1 Trinity, +1 combate, +1 RETIRO-AAA-4OBJ-20261214, +1 INICIO-PNJ-20261214, +2 de `P1-DIORAMA-20261213` integrados junto a Retiro AAA 11 puntos + Agua/Mar/DM global 14/12, Retiro Integral 13/12, Pecio audio/pisadas/fauna +6 de Codex 13/12, sprites integrados 12/12, rutinas 07/12, Audio Pecio y monstruos 06/12, Mesa unificada Godot 28/11 y bloques previos).* La auditoría profunda de distribución (Nivel B, deduplicación de activos compartidos para bajar Pecio <2 GB VRAM en MX350) sigue pendiente en `ROADMAP_V1.md` §2.
- **Umbral objetivo para próxima auditoría Nivel B:** al completar el bloque `3-5` de la mesa unificada Godot o antes de empaquetar distribución jugable (lo que ocurra antes).

### Registro de revisiones Nivel A / Nivel B

| Fecha | Nivel | Bloque evaluado | Comprobaciones realizadas | Ahorro / hallazgo / deuda registrada | Evidencia |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | Nivel A | Mike y Mía HD (+1) | 528 imágenes cotejadas, 4 conjuros, mapa y LAN | P2 al salir de Retiro | [Pruebas](../evidence/GUARDIA_GRUPO_20261219.md) |
| 2026-12-19 | Nivel A | Reposo y grupo (+2) | Taller, laboratorio y Retiro | Pendiente sesión física | [Pruebas](../evidence/GUARDIA_GRUPO_20261219.md) |
| 2026-12-18 | Nivel A | Integración de combate | Mesa y Retiro | Conservados Retiro AAA y Pecio | [Validación](tasks/20261218-integracion-combate.md) |
| 2026-12-17 | Nivel A | Trinity (+1 en rama) | Fuentes, importación, visor, controles y rendimiento | 80 fotogramas compartidos. Aceptación y mesa física pendientes. | [Pruebas](../evidence/TRINITY_COMBATE_20261217.md) |
| 2026-12-16 | Nivel A | Combate táctico (+1 en rama) | Motor, red, proyección y animación | Sin binarios nuevos. Importación limpia y sesión física pendientes. | [Pruebas](../evidence/COMBATE_20261215.md) |
| 2026-12-15 | **Nivel A** | Retiro y personajes globales · 4 objetivos AAA (+1, Pass 3–4 sobre `8e4ea836`) | Compilación Vulkan Forward+, 11 capturas `1440×810` (4 pasadas + informe SHA-256), 13 suites headless (`>3.940` checks, `0` fallos nuevos; `8` fallos preexistentes `Featured.HEIGHTS` en `test_retreat_residents.gd`) y comparativa MX350 en corriente (`60,0 fps`, VSync 60 Hz). | `0` activos externos nuevos; ruido periódico en `RiverWaterfallKit` (sin aliasing temporal), `distance_fade` en `NightstandCandleLight`, `-57` draw calls frente a `8e4ea836`. Pendiente auditoría Nivel B de deduplicación. | [Evidencia](../evidence/RETIRO_AAA_4OBJ_20261214.md) |
| 2026-12-14 | Nivel A | Inicio y PNJ (+1) | Selector, búsqueda, colisiones y roles en Godot | Sin arte nuevo. Avisos ObjectDB al salir. | [Pruebas](../evidence/INICIO_PNJ_20261214.md) |
| 2026-12-14 | **Nivel A** | Retiro AAA 11 puntos + Agua/Mar/DM global + integración unificada (`feat/godot-camps-redesign` + `runtime/godot-table`) | Suites Retiro, Pecio, Campamentos, Viajes 2D y `godot-table`, verificación Forward+ `1440×810` (`12` capturas + informe interactivo SHA-256) y reconstrucción de `runtime/godot-table`. | `0` dependencias externas nuevas; normas de cuerdas catenarias corregidas, trim AABB sin asignaciones en `ObsNorth`, pradera visible del cementerio, sistema compartido `SeaStateProfile` en 4 proyectos. | [Informe visual](../../output/retiro-aaa-11-report-20261214/index.html) |
| 2026-12-13 | **Nivel A** | Empaquetado del Pecio, interfaz de sonido y grabaciones de madera (+3 bloques) | Revisión de cambios, simulación de la consola web, paquete aislado y pruebas nativas del Pecio. | Los tres Ogg suman 453.994 bytes. Pendiente de escucha y revisión visual en mesa. | [Ficha](tasks/20261213-codex-pecio-consola-audio.md) |
| 2026-12-13 | Nivel A × 2 | P1, diseño y marcha | Capturas, anclas, controles y regresión, medidas a 1080p y comprobación de informes | Sin duplicar fuentes. Diferencia de cota en la llegada alta. | [Registro](../evidence/P1_DIORAMA_20261213.md) |
| 2026-12-13 | **Nivel A** | Retiro del Dragón Integral (`RETIRO-INTEGRAL-20261213` · Fases 0–11) | 9 suites (`1.099/1.099 PASS`, `0 FAIL`), 10 pares Antes/Después `1440×810` Forward+ con SHA-256, verificación de aislamiento de worktree y limpieza de archivos copiados de Codex (`fauna/`). | `−200` a `−345` draw calls en escaleras/panorámica mediante `MultiMeshInstance3D`; `61.8–65.4 FPS` en 8/10 vistas en MX350 (`10_overview` `29.9 → 31.3 FPS`); 0 activos externos nuevos; parche `gull_brain.gd` documentado sin colisionar con Codex. | [Evidencia](../evidence/RETIRO_INTEGRAL_20261213.md) |
| 2026-12-12 | **Nivel A** | Integración de sprites y guardia de los kobolds | Pruebas Godot de Retiro, Pecio, Taller y emboscada | 12 secuencias, 72 dibujos y referencias del catálogo comprobadas | [Ficha](tasks/20261212-codex-stormwreck-sprites-integracion.md) |
| 2026-12-07 | **Nivel A** | Contactos y rutinas de los habitantes del Retiro | Inventario de 24 rutinas, matrices Godot, inspector y ahorro WebP. | 19 ciclos y 146 fotogramas. 33,6 % de ahorro sobre PNG equivalente. | [Ficha](tasks/20261206-codex-retiro-pnj-rutinas.md) |
| 2026-12-06 | **Nivel A** | Audio del Pecio | Diff, decodificación, catálogo DM, señales de combate y mantenimiento del alcance. | Una copia por sonido y 2,00 MB de medios. Escucha física y perfil de rendimiento pendientes. | [Evidencia](../evidence/PECIO_AUDIO_20261206.md) |
| 2026-12-06 | **Nivel A** | Repertorio del gul y las dos arpías | Taller nativo, mesa ensamblada, Forward+ y regresiones. | 68 ciclos nuevos, 544 fotogramas con 30,9 % de ahorro frente a PNG. | [Ficha](tasks/20261206-codex-pecio-monstruos.md) |
| 2026-12-06 | **Nivel A** | Direcciones del gul y de las arpías del Pecio | Catálogo, extracción sin pérdida, contacto, fase y regresión de combate. | 10 secuencias nuevas, 14 pares Forward+ y recuperación de carrera y acecho. | [Ficha](tasks/20261206-codex-pecio-monstruos.md) |
| 2026-12-06 | **Nivel A + auditoría VRAM/GPU** | Expedición 01 (`EXP01-R2` · Fases 0–12) | 17 suites (`1.846/1.846 PASS` + `test_pecio_integrity` `EXIT=0`), informe offline `43` imágenes (`13` pares `R1→R2` + `3` `3D↔2D` + `6` anim, `0` rotos), benchmark D3D12 `1280×720` y limpieza `.png.import` sin cambios reales. | `Retiro` sube `13,4 → 54,7 FPS`; `R1.1–R1.4` y proyector `60,0 FPS`; `Pecio` GPU `−60,6 %` (`12,56 ms`) y VRAM `−1,21 GB` (`−1,51 GB` en Retiro caliente). Residual P1: Pecio `22,9 FPS` por `2.452,6 MB` sobre MX350 2 GB (requiere deduplicación Nivel B). | [Evidencia R2](../evidence/EXPEDICION_01_R2_20261206.md) |
| 2026-12-06 | **Nivel A** | Expedición 01 (`EXP01-R1` · Fases 0–5) | 15 suites (`1.757/1.757 PASS` + `test_pecio_integrity` `EXIT=0`, incluyendo `41/41` manual sin saltos QA), 11 pares antes/después Forward+ (`80/80` enlaces HTML), perfil GPU D3D12 `1280×720` y limpieza de `.png.import` CRLF-only. | `R1.1–R1.4` escritorio/proyector, `Playa` y `Retiro` caliente a `58,7–62,2 FPS`; hallazgo P1 registrado en `Pecio 3D` (`23,4 FPS`, `3.663 MB` VRAM en MX350) y carga fría 3D (`51,6–86,3 s`). Ensayo físico y aceptación pendientes. | [Evidencia](../evidence/EXPEDICION_01_20261206.md) |
| 2026-12-06 | **Nivel A** | Integración y verificación para publicación | Importación limpia, pruebas de mesa, consola DM, viajes y marcha en Forward+. | Corregido el contenedor huérfano de mochila. Pendientes las pruebas físicas y la auditoría profunda de distribución. | [Ficha](tasks/20261206-codex-integracion-worktrees.md) |
| 2026-12-05 | **Nivel A** | Navegación y cuadrícula del Retiro | Colisiones, desniveles, cuadrícula por zonas y vista general. | Deduplicación por casilla y altura. Recorrido físico y perfil de GPU pendientes. | [Evidencia](../evidence/RETIRO_WALKABLE_GRID_20261205.md) |
| 2026-12-05 | **Nivel A** | Contorno de los nueve kobolds | 14 pares Forward+, 153 comprobaciones de marcha, control de oclusión, 152 pruebas de mapa y ensamblado separado. | Reutiliza el alfa de los fotogramas instalados. Ensayo físico y perfil de GPU pendientes. | [Evidencia](../evidence/RETIRO_KOBOLD_LEGIBILITY_20261205.md) |
| 2026-12-05 | **Nivel A** | Relleno de Tarak y Runara | Revisión de alcance, seis pares Forward+, máscara de residentes y 152 comprobaciones de mapa. | Dos luces locales en la escena. La suite de residentes reproduce las ocho aserciones previas de altura. Ensayo físico y perfil de fotogramas pendientes. | [Evidencia](../evidence/RETIRO_RESIDENT_FILL_20261205.md) |
| 2026-12-04 | **Nivel A** | Consola DM remota | Revisión de permisos, relay, carga de mapas y mezcla de audio. | Se reutilizaron controladores, recursos y estilos existentes. Ensayo físico pendiente. | [Evidencia](../evidence/GODOT_UNIFIED_TABLE_20261128.md#consola-dm-remota-y-mezcla-de-audio--2026-12-04) |
| 2026-12-03 | **Nivel A** | Marcha de Runara | Recortes, poses, resolución nativa y giro en el Taller Forward+. Regresión del inspector. | 40 fotogramas fuente para ocho rumbos de ocho fases. | [Pruebas del Taller](../evidence/STORMWRECK_RUNARA_WALK_20261203.md#marcha-en-ocho-rumbos) |
| 2026-12-02 | **Nivel A** | Barca de Stormwreck | Validación de personajes, prueba nativa de embarque y boga, regresiones de salida y comparativas 2D con encuadre fijo. | Casco 3D común, sprites existentes. La boga usa la pose sentada y un movimiento del torso sincronizado. | [Auditoría de la barca](../evidence/STORMWRECK_ROWBOAT_20261202.md) |
| 2026-12-01 | **Nivel A (documental/gobernanza)** | `GOV-20261201-V1` (Unificación Multi-IA V1) | Verificación de rutas en `AGENTS.md` y `docs/`, revisión de `git status`/`worktree`, comprobación de `.codex/` y reglas de Antigravity, detección de PDF comerciales sin ignorar en `Campaña y Reglamento/`. | Añadida protección en `.gitignore` para `Campaña y Reglamento/` y `.codex-attachments/`; resueltas documentalmente 7 tensiones históricas sin pérdida de reglas previas; pendiente validación en sesión viva de Codex. | [`PROJECT_STATE.md`](../../PROJECT_STATE.md#unificación-de-instrucciones-y-coordinación-multi-ia-v1--2026-12-01) |
| 2026-11-28 | **Referencia previa (pendiente Nivel B de unificación)** | `TABLE-LAN-20261128` (Mesa Stormwreck unificada) | Inventario de duplicación entre `godot-retiro`, `godot-pecio` y `godot-campamentos` (`2.278` grupos idénticos / `~1,86 GiB`) + pruebas `32/32` locales. | Queda pendiente en la fase 4 de unificación (Rendimiento y distribución) consolidar copias sin perder las fuentes ni `.uid` antes del lanzamiento. | [`ROADMAP_V1.md`](../../ROADMAP_V1.md), [`GODOT_UNIFIED_TABLE_20261128.md`](../evidence/GODOT_UNIFIED_TABLE_20261128.md) |
