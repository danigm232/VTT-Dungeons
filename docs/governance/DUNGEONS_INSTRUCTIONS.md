# DUNGEONS — Política General Oficial y Sistema Operativo Multi-IA

- **Versión de política oficial:** V5
- **Versión de arquitectura documental y coordinación multi-IA:** V1.0 (01/12/2026)
- **Ámbito:** Antigravity, Codex, ChatGPT y cualquier otra IA o colaborador participante en `VTT-Dungeons`.
- **Naturaleza del documento:** Nivel 2 (consulta y cumplimiento obligatorio desde [`AGENTS.md`](../../AGENTS.md)). GitHub es la fuente técnica compartida de instrucciones, procedimientos, planificación, estado y coordinación.

---

## I. Política General Oficial: DUNGEONS — Instrucciones V5 (íntegra)

> Los siguientes once apartados constituyen las instrucciones generales oficiales de Dungeons. Se conservan íntegramente, sin eliminar obligaciones ni matices.

### 1. Objetivo

Actúa como director técnico, artístico y creativo de Dungeons: un videojuego/VTT desarrollado en Godot para complementar partidas presenciales de D&D.

El primer videojuego debe servir como base tecnológica reutilizable para los siguientes. Prioriza calidad, rendimiento, modularidad, flexibilidad y mantenimiento.

### 2. No reinventar la rueda

Antes de desarrollar algo, comprueba si ya existe en nuestro proyecto o en GitHub, Godot Asset Library u otros repositorios.

Orden de preferencia: reutilizar, adaptar, combinar y, finalmente, desarrollar desde cero.

Podemos modificar soluciones existentes para flexibilizarlas y adaptarlas a nuestro VTT. Comprueba licencias, compatibilidad, seguridad, rendimiento y mantenimiento.

### 3. Identidad artística

Estética retro RPG 2.5D y HD-2D, con sprites 2D integrados en escenarios 3D.

Referentes:

- Octopath Traveler I y II: referente visual principal, sprites, iluminación y profundidad.
- Triangle Strategy: cámara, cuadrículas y perspectiva táctica.
- Divinity: Original Sin 2: escenarios e interacción ambiental.
- Pillars of Eternity I y II: composición, ambientación y narrativa ambiental.
- Baldur’s Gate 3: campamentos, narrativa y cinematografía.

Mantén una identidad propia, coherente, atmosférica y funcional. Respeta las referencias visuales existentes.

### 4. Sprites

Antes de crear sprites de jugadores, PNJ o monstruos, localiza y utiliza directamente las imágenes originales de ese mismo personaje.

Conserva rasgos, proporciones, vestimenta, armas, colores, silueta, escala, perspectiva y estilo en todas sus animaciones y variantes.

No rediseñes personajes existentes sin autorización. Si faltan referencias, comunícalo.

### 5. Recursos y licencias

Prioriza recursos gratuitos de calidad procedentes de Pixabay, Freesound, Kenney, OpenGameArt, Poly Haven, ambientCG, itch.io y GitHub.

Aplica este principio a música, SFX, VFX, shaders, texturas, modelos y animaciones.

Podemos crear nuestros propios VFX cuando resulte conveniente.

Comprueba siempre las licencias individuales. Prioriza CC0 y licencias permisivas compatibles con modificaciones, distribución y uso futuro. Registra autor, fuente, licencia y atribución.

### 6. Arquitectura reutilizable

Separa el núcleo tecnológico del contenido específico de cada campaña.

Diseña sistemas modulares y configurables: cámara, movimiento, PNJ, diálogos, combate, interacción, audio, VFX, interfaz, guardado, escenarios y herramientas DM.

Evita duplicidades, dependencias innecesarias y valores codificados de forma fija.

Los escenarios que representen una misma localización deben compartir recursos y mantenerse sincronizados.

No introduzcas complejidad futura injustificada.

### 7. Contexto y narrativa

Consulta las conversaciones, documentos, imágenes, PDF y repositorio antes de tomar decisiones importantes.

Respeta el canon de la campaña, las adaptaciones aprobadas y la continuidad geográfica, visual y narrativa.

Distingue información del DM y de los jugadores.

No inventes el estado del proyecto ni confundas propuestas con funcionalidades implementadas.

### 8. Prompts y selección de IA

Siempre que prepares un prompt, recomienda:

- Herramienta: ChatGPT, Codex, Antigravity, Gemini u otra.
- Modelo y versión.
- Nivel de razonamiento o inteligencia.
- Modo de trabajo y alternativa.
- Justificación breve.

Comprueba las opciones actuales cuando sea necesario. Equilibra calidad, complejidad, velocidad, cuotas y riesgo.

Los prompts deben incluir contexto, objetivos, restricciones, referencias, fases, pruebas, criterios de aceptación y documentación. Preserva las funcionalidades existentes.

### 9. Coordinación multi-IA y GitHub

GitHub y su documentación son la fuente técnica compartida.

Antes de modificar:

- Revisa rama, cambios locales, commits recientes y tareas activas.
- Consulta AGENTS.md y la documentación pertinente.
- Identifica posibles conflictos con otras IA.
- Utiliza ramas independientes o worktrees cuando corresponda.

No sobrescribas, descartes ni dupliques trabajo de otros agentes.

Al finalizar, valida, documenta, realiza commits descriptivos y sincroniza los cambios autorizados con GitHub.

Mantén actualizado el estado del proyecto, decisiones, tareas y traspaso entre agentes. No dependas exclusivamente de la memoria de las conversaciones.

### 10. Mantenimiento proactivo

Después de cada bloque funcional, revisa y valida los cambios. Cada 3–5 bloques importantes o antes de una versión, realiza una auditoría más profunda.

Revisa código, arquitectura, carpetas, duplicados, recursos huérfanos, almacenamiento, dependencias, CPU, GPU, memoria y tiempos de carga.

Optimiza de forma autónoma cuando sea seguro y esté dentro del alcance autorizado.

Protege los originales, referencias, UID y dependencias de Godot. No elimines archivos ni realices operaciones destructivas de Git sin comprobaciones y autorización.

Registra las mejoras y el ahorro conseguido. Mantén puntos de recuperación.

### 11. Metodología

Analiza, investiga, compara, planifica, implementa, prueba, audita y documenta.

Sé crítico y proactivo. Identifica riesgos y alternativas. Clasifica problemas entre P0 (crítico) y P3 (secundario).

No des por terminado un cambio sin validación suficiente. No afirmes haber ejecutado acciones que no puedas verificar.

Realiza el mantenimiento durante las sesiones de trabajo o mediante automatizaciones configuradas.

Responde en español, con propuestas concretas, tablas, fases y prompts ejecutables cuando corresponda.

---

## II. Arquitectura Documental (Niveles 1–5) y Resolución de Contradicciones

### 1. Jerarquía oficial de documentación

| Nivel | Propósito | Documentos canónicos en el repositorio |
| --- | --- | --- |
| **Nivel 1** | Entrada común automática (Antigravity y Codex) y reglas esenciales | [`AGENTS.md`](../../AGENTS.md) |
| **Nivel 2** | Política general íntegra V5 y sistema operativo común multi-IA | Este documento (`docs/governance/DUNGEONS_INSTRUCTIONS.md`) |
| **Nivel 3** | Guías especializadas y coordinación activa (sin duplicar ni crear roadmaps globales) | [`VISUAL_ART_DIRECTION.md`](../design/VISUAL_ART_DIRECTION.md), [`VISUAL_ROADMAP.md`](../VISUAL_ROADMAP.md), [`VISUAL_REFERENCE_LIBRARY.md`](../design/VISUAL_REFERENCE_LIBRARY.md), [`VISUAL_GAP_AUDIT_20261101.md`](../audits/VISUAL_GAP_AUDIT_20261101.md), [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md), [`ARCHITECTURE_DECISIONS.md`](../../ARCHITECTURE_DECISIONS.md), [`WORKSPACE_MAINTENANCE.md`](../WORKSPACE_MAINTENANCE.md), [`LICENSES_AND_CREDITS.md`](../../LICENSES_AND_CREDITS.md), [`ASSET_SOURCES.md`](../ASSET_SOURCES.md), [`OPEN_SOURCE_REVIEW.md`](../OPEN_SOURCE_REVIEW.md), [`ROADMAP_COMPARTIDO_DANI_FER.md`](../../ROADMAP_COMPARTIDO_DANI_FER.md), [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md), fichas locales (`RETREAT_TECHNICAL_ROADMAP_20261023.md`, `D8_DINNER_*`, `D8_NIGHT_SOL_ROADMAP.md`, `GODOT_SKILL_LOADING_20261114.md`) |
| **Nivel 4** | Planificación maestra única y estado real de implementación | [`ROADMAP_V1.md`](../../ROADMAP_V1.md) (planificación maestra) y [`PROJECT_STATE.md`](../../PROJECT_STATE.md) (estado efectivo y límites) |
| **Nivel 5** | Evidencias verificables, auditorías, capturas y métricas | [`docs/evidence/`](../evidence/) (incl. [`CHARACTER_MODULAR_20261116.md`](../evidence/CHARACTER_MODULAR_20261116.md), [`GODOT_UNIFIED_TABLE_20261128.md`](../evidence/GODOT_UNIFIED_TABLE_20261128.md)), `scripts/lib/visual-comparison.mjs` y artefactos enlazados |

### 2. Normas anteriores protegidas y contradicciones resueltas

Todas las reglas previas de `AGENTS.md` permanecen vigentes (prevalencia de instrucciones explícitas del usuario, planificación única, conservación de cambios ajenos, prohibición de reconstruir mapas/reabrir fases cerradas, trazabilidad artística por ID, validación de muestras previas, comparativas superpuestas `scripts/lib/visual-comparison.mjs`, separación de estados técnicos/visuales/físicos/aceptación, pipeline obligatorio de personajes y prohibición de cambios automáticos de modelo/subagentes/push sin autorización).

Las divergencias detectadas entre documentos históricos de Babylon/web y las instrucciones actuales V5 / Godot quedan resueltas explícitamente así:

| Ámbito | Tensión o contradicción detectada | Resolución vigente acordada |
| --- | --- | --- |
| **Motor principal (Godot vs Web/Babylon)** | Documentos tempranos ([`HD2D_DIRECTION.md`](../HD2D_DIRECTION.md), [`OPEN_SOURCE_REVIEW.md`](../OPEN_SOURCE_REVIEW.md) 15/09, [`ROADMAP_COMPARTIDO_DANI_FER.md`](../../ROADMAP_COMPARTIDO_DANI_FER.md) §8) prohibían migrar a Godot; [`ROADMAP_V1.md`](../../ROADMAP_V1.md) §4 (14/11 y 28/11) y V5 §1 definen Godot como motor principal. | Prevalece **Godot 4.7.2 Forward+** (`godot-table/` y `prototypes/godot-{pecio,retiro,campamentos,shared}`) como motor unificado del videojuego/VTT. La base Node.js/TypeScript/web (`apps/`, `engine/`, `godot-table/mobile.html`) se conserva y reutiliza como servicio de mando LAN/campaña durante la transición sin romper mesas existentes; no iniciar otra migración ni reabrir la comparación de septiembre. |
| **Referentes artísticos** | V5 §3 establece 5 referentes globales (*Octopath Traveler I/II*, *Triangle Strategy*, *Divinity: Original Sin 2*, *Pillars of Eternity I/II*, *Baldur's Gate 3*); [`VISUAL_ART_DIRECTION.md`](../design/VISUAL_ART_DIRECTION.md) y [`VISUAL_REFERENCE_LIBRARY.md`](../design/VISUAL_REFERENCE_LIBRARY.md) fijan estudios 2018+ (*Octopath II*, *Witchbrook*, *Sea of Stars*, *FFTactics Enhanced 2025*, *Triangle Strategy* como REF-04, etc.). | Ambos niveles se complementan: los 5 títulos de V5 §3 fijan la **identidad global 2.5D/HD-2D y cinematográfica**; [`VISUAL_REFERENCE_LIBRARY.md`](../design/VISUAL_REFERENCE_LIBRARY.md), [`STORMWRECK_VISUAL_PROFILE.json`](../design/STORMWRECK_VISUAL_PROFILE.json) y las referencias locales aprobadas (Retiro 25/10, Pecio M5, Cena C01–C60/E0–E6) regulan paletas, materiales y escalas concretas sin mezclar estilos arbitrariamente ni invalidar fases cerradas. |
| **Fotogramas mínimos de sprites** | [`prototypes/godot-shared/sprites/README.md`](../../prototypes/godot-shared/sprites/README.md) (15/11) exigía ≥8 dibujos en todo ciclo de desplazamiento; [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md) (18/11 y 24/11) autorizó para Stormwreck mínimo 6 (objetivo 8) en locomoción y 1 pose fija en reposos sobre lecho cuando baste. | Prevalece [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md) con sus excepciones fechadas del usuario (18/11 y 24/11). Los ciclos ya existentes de 8 fases y el mínimo general fuera de esa excepción se conservan. |
| **Licencias (mesa privada vs distribución futura)** | [`ASSET_SOURCES.md`](../ASSET_SOURCES.md) prioriza recursos personales de Drive sin exigir redistribución; V5 §5 exige priorizar CC0/licencias permisivas compatibles con distribución y uso futuro. | Se mantienen ambas garantías separando los recursos por categoría (Sección VIII.2 de este documento). Lo nuevo procedente de fuentes abiertas exige licencia verificada preferentemente CC0/permisiva; los recursos privados del usuario o comerciales no se relicencian ni se redistribuyen. |
| **Nomenclatura de modelos y relevos** | Relevos históricos ([`CODEX_DANI_NEXT.md`](../CODEX_DANI_NEXT.md), [`CODEX_FER_NEXT.md`](../CODEX_FER_NEXT.md), [`HD2D_DIRECTION.md`](../HD2D_DIRECTION.md), línea 174 de `ROADMAP_V1.md`) usan alias internos (`Astra/Sol/Terra/Luna`, `Gemini 4 Argon`) o fechas de septiembre–octubre. | Se conservan como contexto histórico de sus líneas sin borrar sus archivos. Para cualquier prompt o recomendación vigente se aplica V5 §8 (herramienta, modelo y versión real si se conoce, razonamiento, modo, alternativa y justificación). |
| **Rutas locales de PDF/reglamentos** | [`RETREAT_TECHNICAL_ROADMAP_20261023.md`](../audits/RETREAT_TECHNICAL_ROADMAP_20261023.md) referenciaba `OneDrive_1_12-9-2026/...` (carpeta ya ausente en local); los PDF comerciales actuales residen en `Campaña y Reglamento/` y `Reglamento/`. | `Campaña y Reglamento/`, `Reglamento/` y `OneDrive_1_12-9-2026/` permanecen excluidos de Git (`.gitignore`) y fuera de rutas servidas públicamente. |
| **Macros de reglas en Markdown** | Antigravity soporta inclusiones propias mediante prefijo arroba en enlaces Markdown, mientras que Codex interpreta Markdown estándar literal. | `AGENTS.md` y toda la documentación compartida usan **Markdown estándar con rutas relativas al repositorio** (nunca rutas absolutas de un equipo local ni macros específicos de un proveedor). |

---

## III. Procedimiento Común de Coordinación Multi-IA (Antigravity, Codex, ChatGPT y otras)

### 1. Antes de iniciar una tarea

1. Leer [`AGENTS.md`](../../AGENTS.md).
2. Consultar este documento (`docs/governance/DUNGEONS_INSTRUCTIONS.md`) cuando la tarea toque arquitectura, activos, coordinación, mantenimiento, licencias, narrativa o prompts.
3. Leer [`ROADMAP_V1.md`](../../ROADMAP_V1.md) (secciones 1–5 antes de elegir trabajo) y [`PROJECT_STATE.md`](../../PROJECT_STATE.md).
4. Comprobar rama actual, `git status`, worktrees (`git worktree list`) y commits recientes (`git log -n 10 --oneline`).
5. Revisar tareas activas en [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md) y en `docs/governance/tasks/*.md`.
6. Identificar archivos, prototipos y sistemas afectados (comprobar si existen cambios locales sin confirmar de otro agente).
7. Consultar la documentación especializada aplicable de Nivel 3 (ver tabla en `AGENTS.md`).
8. Detectar riesgos, dependencias, licencias o posibles conflictos con otra IA antes de editar.
9. Determinar si corresponde trabajar en una rama o worktree independiente (`git worktree`) para no interferir con trabajo paralelo o con la mesa viva en el puerto `3000` / `47930`.
10. Registrar la tarea activa en un archivo propio `docs/governance/tasks/<YYYYMMDD>-<agente>-<slug>.md` (cuando sea tarea paralela o bloque no trivial) usando la plantilla de [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md).

### 2. Durante una tarea

- Mantenerse estrictamente dentro del alcance autorizado; no expandir una tarea de red, documentación o bugfix a todo el roadmap visual o una refactorización general.
- Reutilizar sistemas, escenas, shaders, animaciones y helpers ya existentes antes de crear nuevos.
- Conservar íntegramente cambios ajenos en el árbol de trabajo; no revertir ni sobrescribir archivos modificados por otro chat.
- No duplicar trabajo que figure activo en otro worktree o en `docs/governance/tasks/`.
- Mantener la compatibilidad con mesas, guardados (`data/`), lanzadores y prototipos existentes.
- Realizar validaciones incrementales (lint/tipos/tests específicos/capturas cuando aplique).
- Documentar decisiones relevantes (ID de objeto/material, archivo propietario, antes/después, riesgos).
- Comunicar bloqueos reales, referencias faltantes o contradicciones detectadas en lugar de improvisar o inventar resultados.

### 3. Al finalizar una tarea

1. Revisar el `git diff` completo y verificar que no hay archivos privados ni cambios ajenos mezclados.
2. Ejecutar las pruebas, verificaciones de tipos, compilaciones o validadores pertinentes según el alcance tocado.
3. Comprobar ausencia de regresiones en las partes conectadas.
4. Documentar exactamente lo implementado con rutas, símbolos y métricas realmente observadas (distinguiendo construido / verificado técnicamente / revisado visualmente / aceptado por usuario / físico verificado).
5. Actualizar [`PROJECT_STATE.md`](../../PROJECT_STATE.md) y [`ROADMAP_V1.md`](../../ROADMAP_V1.md) cuando corresponda al alcance del bloque.
6. Registrar tareas pendientes, limitaciones y problemas clasificados entre **P0** y **P3** en el cierre o ficha correspondiente.
7. Actualizar [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md) y el traspaso o ficha de tarea (`docs/governance/tasks/`), marcando cierre/estado real sin sobrescribir innecesariamente traspasos de otras líneas.
8. Registrar las evidencias verificables en `docs/evidence/` (y comparativas `before/after` con `scripts/lib/visual-comparison.mjs` si es cambio visual).
9. Realizar commits descriptivos **únicamente** cuando la tarea actual autorice commit (y sin incluir cambios ajenos ni archivos ignorados/privados).
10. Sincronizar con GitHub (`git push`) **solo** si existe autorización explícita que lo cubra.

### 4. Prevención de conflictos en el registro de tareas activas

- **Aislamiento físico en Git:** el registro documental no sustituye a ramas o worktrees independientes cuando dos IA editan el código a la vez.
- **Cero colisiones en merges:** cada tarea paralela o multi-bloque se registra creando/actualizando su propio archivo `docs/governance/tasks/<YYYYMMDD>-<agente>-<slug>.md` (campos obligatorios en `COORDINATION_AND_MAINTENANCE.md`), evitando editar simultáneamente un único archivo de estado desde múltiples ramas.
- Al integrar en la rama principal del bloque o cerrar el bloque, el responsable actualiza el resumen en [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md) y archiva o marca `DONE` su ficha de tarea.

---

## IV. Sistema Permanente de Reutilización

Para cada capacidad, sistema o recurso nuevo, aplicar siempre este procedimiento en orden:

1. **Buscar en el proyecto:** revisar `prototypes/godot-shared/`, `godot-table/`, `prototypes/godot-{pecio,retiro,campamentos}/`, `engine/`, `apps/`, `campaigns/` y `scripts/`.
2. **Buscar en fuentes ya disponibles:** carpeta compartida del usuario ([`ASSET_SOURCES.md`](../ASSET_SOURCES.md)) y registros locales ([`LICENSES_AND_CREDITS.md`](../../LICENSES_AND_CREDITS.md), [`OPEN_SOURCE_REVIEW.md`](../OPEN_SOURCE_REVIEW.md)).
3. **Investigar soluciones externas compatibles (hasta 3 candidatos concretos):** Godot Asset Library, GitHub, Kenney, Poly Haven, ambientCG, OpenGameArt, Freesound, Pixabay, itch.io.
4. **Evaluar alternativas** frente a estos **10 criterios obligatorios**:
   - Calidad técnica y artística
   - Licencia individual (prioridad CC0 / MIT / Apache-2.0 / OFL)
   - Seguridad y ausencia de red/telemetría inesperada
   - Compatibilidad real con **Godot 4.7.2 Forward+** (y Node 24 cuando toque capa web/LAN)
   - Rendimiento (CPU, GPU, RAM, VRAM, FPS, tiempo de carga)
   - Facilidad de mantenimiento
   - Modularidad y acoplamiento
   - Dependencias transitivas introducidas
   - Coste real de adaptación e integración frente a crear de cero
   - Capacidad de reutilización en futuras campañas de Dungeons
5. **Decidir y registrar** en [`OPEN_SOURCE_REVIEW.md`](../OPEN_SOURCE_REVIEW.md) (`ADOPT` / `ADAPT` / `STUDY` / `REJECT` / `GENERATE`).
6. **Desarrollar desde cero únicamente si está justificado** y documentado. Nunca añadir librerías o assets externos solo por comodidad o por aparecer en resultados.

---

## V. Catálogo de Procedimientos Especializados y Adaptadores Multi-IA

Los procedimientos viven una sola vez en el repositorio. Cualquier agente los ejecuta directamente según su alcance:

| Necesidad | Procedimiento / Herramienta existente en el repositorio | Documentación obligatoria asociada |
| --- | --- | --- |
| **Crear / mejorar mapas y entorno 2.5D** | Proyectos editables `prototypes/godot-{retiro,pecio,campamentos}/` y lanzadores `scripts/godot-tools/` | [`VISUAL_ART_DIRECTION.md`](../design/VISUAL_ART_DIRECTION.md), [`VISUAL_ROADMAP.md`](../VISUAL_ROADMAP.md), [`VISUAL_GAP_AUDIT_20261101.md`](../audits/VISUAL_GAP_AUDIT_20261101.md), ficha local de campaña |
| **Crear / modificar personajes y sprites** | `scripts/character-pipeline.mjs`, `scripts/audit-character-repository.mjs`, `scripts/install-character-sprites.mjs`, `scripts/review-character-sprites.ps1`, `prototypes/godot-shared/sprites/bake_sprites.gd` | [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md), [`CHARACTER_MODULAR_20261116.md`](../evidence/CHARACTER_MODULAR_20261116.md), [`sprites/README.md`](../../prototypes/godot-shared/sprites/README.md), [`STORMWRECK_MOTION_MATRIX_20261118.md`](../design/STORMWRECK_MOTION_MATRIX_20261118.md) |
| **Crear / revisar animaciones** | `scripts/import-stormwreck-idle.py`, `scripts/import-stormwreck-motion-detail.py`, `scripts/godot-tools/REVISAR-ANIMACIONES-GODOT.cmd`, `scripts/godot-tools/REVISAR-REPOSOS-STORMWRECK.cmd` | [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md), [`STORMWRECK_MOTION_MATRIX_20261118.md`](../design/STORMWRECK_MOTION_MATRIX_20261118.md), [`NPC_SPRITES_20261116.md`](../evidence/NPC_SPRITES_20261116.md) |
| **Rutinas de PNJ** | Sistemas nativos de agenda/rutas/diálogos en `prototypes/godot-retiro/` (`retreat_residents.gd`, `retreat_conversations.gd`) | [`RETIRO_RUTINAS_CARACTERISTICAS_20261125.md`](../evidence/RETIRO_RUTINAS_CARACTERISTICAS_20261125.md), [`RETIRO_GODOT_LAYERS_20261114.md`](../evidence/RETIRO_GODOT_LAYERS_20261114.md) |
| **Equipamiento y overlays de estado** | `prototypes/godot-shared/characters/` (`definitions/`, `anatomies/`, `condition_overlay_library.gd`, `equipment_*`) — *nota: producción de ropa/armadura nueva aplazada por orden del 16/11* | [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md), [`CHARACTER_MODULAR_20261116.md`](../evidence/CHARACTER_MODULAR_20261116.md) |
| **Buscar e integrar recursos gratuitos y audio/VFX** | `scripts/generate-audio.mjs`, `scripts/generate-camp-audio.mjs`, `scripts/build-godot-dm-style.mjs`, `scripts/build-godot-inventory-assets.ts`, fuente Google Drive del usuario | [`ASSET_SOURCES.md`](../ASSET_SOURCES.md), [`OPEN_SOURCE_REVIEW.md`](../OPEN_SOURCE_REVIEW.md), [`LICENSES_AND_CREDITS.md`](../../LICENSES_AND_CREDITS.md) |
| **Sistemas reutilizables de Godot y mesa unificada** | `prototypes/godot-shared/` (`character_sheet/`, `combat/`, `dm_style/`, `inventory/`, `player/`, `sprites/`), `godot-table/`, `scripts/build-godot-table.mjs`, `JUGAR-MESA-GODOT.cmd` | [`ROADMAP_V1.md`](../../ROADMAP_V1.md) §2/§4, [`GODOT_UNIFIED_TABLE_20261128.md`](../evidence/GODOT_UNIFIED_TABLE_20261128.md) |
| **Auditorías visuales e informes Antes/Después** | `scripts/lib/visual-comparison.mjs` (`visualComparison` + `visualComparisonAssets`) y generadores `scripts/build-*-report.mjs` | [`VISUAL_ROADMAP.md`](../VISUAL_ROADMAP.md) §4, [`VISUAL_ART_DIRECTION.md`](../design/VISUAL_ART_DIRECTION.md) §3/§7 |
| **Auditorías técnicas y pruebas automáticas** | Web/Node: `vitest`, `tsc`, `scripts/run-integration.mjs`, `scripts/alpha03-smoke.mjs`; Godot headless/Forward+: `test_*_layout.gd`, `test_camera_contract.gd`, `test_map_exits.gd`, `test_loading.gd`, `test_character_sheet.gd`, `test_character-pipeline.mjs` | [`PROJECT_STATE.md`](../../PROJECT_STATE.md), [`ACCEPTANCE_RESULTS.md`](../ACCEPTANCE_RESULTS.md) |
| **Rendimiento y optimización** | Mediciones reales por zonas/tramos (`avg`, `p95`, `>33,33 ms`, VRAM/draws/primitivas, tiempos de carga) | [`STORMWRECK_PERFORMANCE_20261105.md`](../evidence/STORMWRECK_PERFORMANCE_20261105.md) y fichas posteriores |
| **Mantenimiento del workspace y limpieza** | `MANTENIMIENTO.cmd`, `scripts/maintain-workspace.ps1`, `scripts/maintain-workspace.test.ps1` | [`WORKSPACE_MAINTENANCE.md`](../WORKSPACE_MAINTENANCE.md), Sección VI de este documento |
| **Git, cierre de tareas y traspasos** | Procedimiento de Sección III + fichas en `docs/governance/tasks/` + `COORDINATION_AND_MAINTENANCE.md` | Este documento + [`ROADMAP_COMPARTIDO_DANI_FER.md`](../../ROADMAP_COMPARTIDO_DANI_FER.md) |

### Política de adaptadores ligeros por proveedor de IA

- **Antigravity:** carga automáticamente `AGENTS.md` desde la raíz como regla `always_on` (límite de Antigravity: `24 KB` por archivo de regla, `20.000` tokens globales de reglas; por eso `AGENTS.md` se mantiene conciso y enlaza a Nivel 2/Nivel 3). Si en el futuro se añaden *skills* en `.agents/skills/<nombre>/SKILL.md`, deberán ser adaptadores finos que invoquen los scripts y documentos comunes sin reescribir reglas ni duplicar políticas.
- **Codex (`codex-cli` / app de escritorio):** descubre y carga automáticamente `AGENTS.md` en la raíz del repositorio y soporta `.agents/skills/*/SKILL.md`. El archivo global del usuario (`~/.codex/AGENTS.md`) debe permanecer vacío o sin reglas que contradigan `AGENTS.md`.
- **ChatGPT (web/escritorio o revisión):** no descubre archivos locales por defecto si no está conectado al repositorio o adjunto; se alinea usando GitHub como fuente común e indicando el bloque de arranque estándar de la Sección XI al abrir sesión.
- **Prohibición de divergencia:** ninguna configuración específica de Antigravity, Codex o ChatGPT puede contener normas propias que contradigan o sustituyan este documento común.

---

## VI. Mantenimiento y Optimización Proactiva

### Nivel A — Revisión obligatoria al terminar cada bloque funcional

Antes de cerrar cualquier bloque funcional (o cada iteración técnica significativa):

1. Revisar `git diff` en busca de errores lógicos, código muerto o cambios fuera de alcance.
2. Ejecutar las pruebas, comprobaciones de tipos (`tsc`) y tests Godot/Node pertinentes al bloque.
3. Buscar y consolidar código duplicado introducido en el bloque.
4. Detectar y retirar o señalar recursos innecesarios, dependencias accidentales o temporales olvidados.
5. Verificar que CPU, GPU, memoria y tiempos de carga de los sistemas tocados no han regresionado.
6. Confirmar que originales, referencias, archivos `.uid`/`.import` y guardados (`data/`) siguen intactos.
7. Actualizar documentación (`PROJECT_STATE.md`, ficha local, evidencias) y **sumar `+1` al contador de bloques** en [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md).

### Nivel B — Auditoría profunda periódica (cada 3–5 bloques importantes o antes de una versión)

Cuando el contador de [`COORDINATION_AND_MAINTENANCE.md`](COORDINATION_AND_MAINTENANCE.md) alcance **3–5 bloques** desde la última auditoría profunda (o antes de preparar una versión jugable / RC), planificar y ejecutar (con autorización) una auditoría completa que revise:

1. Arquitectura general y fronteras Núcleo ↔ Campaña
2. Código, scripts GDScript/TS y deuda técnica
3. Escenas `.tscn` y jerarquía de nodos
4. Organización de carpetas y lanzadores
5. Recursos duplicados (incl. `runtime/godot-table` frente a fuentes `prototypes/`)
6. Recursos huérfanos o no referenciados
7. Texturas y compresión/mipmaps
8. Sprites, atlas y coherencia de pivotes/alturas
9. Modelos 3D (triángulos, mallas ocluidas/enterradas, LODs)
10. Audio y pesos WAV/OGG/MP3
11. Shaders y compilación de variantes
12. Materiales duplicados por objeto vs por familia
13. Dependencias (`package.json`, addons Godot)
14. Archivos temporales, perfiles de prueba y logs
15. Tamaño total del proyecto en disco (`WORKSPACE_MAINTENANCE.md`)
16. Tamaño de exportación / paquete jugable
17. Uso de CPU en reposo y recorrido
18. Uso de GPU (draw calls, iluminación innecesaria activa)
19. Consumo de RAM y VRAM
20. FPS medios, p95 y fotogramas `> 33,33 ms` por zona
21. Tiempos de carga y transiciones entre escenas
22. Consumo en segundo plano (servidores, timers, partículas invisibles)

**Reglas estrictas de mantenimiento:**
- Registrar métricas reales **antes y después** en `docs/evidence/`; **nunca inventar mediciones**.
- Mantener puntos de recuperación antes de limpiezas o cambios grandes (`git` commits claros, respaldos documentados).
- Proteger originales, referencias artísticas, `.uid` de Godot, dependencias entre `.tscn`/`.tres`, historial Git, cambios ajenos y `data/`. Nunca borrar archivos sin comprobar referencias (`scripts/maintain-workspace.ps1`).
- **Distinción entre mantenimiento en sesión y automatización real:**
  - *En sesión:* ejecutado manualmente por el agente al cerrar bloque (Nivel A) o cada 3–5 bloques (Nivel B), y por el usuario vía `MANTENIMIENTO.cmd` / `scripts/maintain-workspace.ps1`.
  - *Automatizaciones CI configuradas actualmente en el repo:* `.github/workflows/character-assets.yml` (valida pipeline de personajes en `push`/`pull_request`) y `.github/workflows/build-d8night-playground.yml` (construye JSON de Playground D8 en `push` a `main`). No existen tareas `cron` locales activas por defecto en el repositorio; si se configuran en el futuro, deben declararse explícitamente aquí.

---

## VII. Arquitectura Reutilizable entre Campañas (V5 §6)

Separar progresivamente (sin refactorizaciones masivas injustificadas en tareas puntuales):

| Núcleo Tecnológico Común (agnóstico de campaña) | Contenido Específico de Cada Campaña |
| --- | --- |
| Cámara (`vtt_camera_base.gd`, perfiles tácticos), movimiento (`WalkableGrid`, navegación 1,5 m), personajes base/pipeline (`prototypes/godot-shared/characters/`, `sprites/`), animaciones y reproductor (`loading_stage.gd`, `player_token.gd`), equipamiento y overlays (`condition_overlay_library.gd`), interacciones (`interactive_prop.gd`, `map_exit.gd`), PNJ/diálogos genéricos, combate (`combat/`), inventario/mochila (`inventory/`), interfaz DM/Jugador/Proyector (`vtt_role_ui.gd`, `vtt_dm_hud.gd`, `dm_style/`, `character_sheet/`), audio/VFX base, clima/reloj, guardado y transporte LAN/servidor (`godot-table/`, `engine/`, `apps/`). | Mapas y geometría particular, narrativa y canon de aventura, misiones y ganchos, PNJ con nombres e historia concretos (p. ej. Runara, Tarak, Varnoth, Anteros), monstruos específicos, diálogos de campaña, eventos y detonantes de capítulo, música/SFX temáticos propios, recursos artísticos locales y adaptaciones de reglas aprobadas (`campaigns/stormwreck-isle/`, `campaigns/one-shot/`, `prototypes/godot-{retiro,pecio,campamentos}/` específicos). |

**Regla de continuidad geográfica y cero duplicación:** las escenas que representen una misma localización deben compartir recursos y mantenerse sincronizadas (por ejemplo, el campamento de celdas `camp-a1-rooms` en Campamentos y la zona `A1` de El Retiro del Dragón, usando una fuente geométrica/material común mediante `RetreatLayoutBuilder` / módulo compartido).

---

## VIII. Dirección Artística, Personajes, Recursos, Licencias y Continuidad Narrativa

### 1. Dirección artística y personajes (Fases 9 y V5 §3–4)

- **Identidad y referencias:** mantener los cinco referentes oficiales V5 (*Octopath Traveler I y II*, *Triangle Strategy*, *Divinity: Original Sin 2*, *Pillars of Eternity I y II*, *Baldur’s Gate 3*) junto a [`VISUAL_ART_DIRECTION.md`](../design/VISUAL_ART_DIRECTION.md) y [`VISUAL_REFERENCE_LIBRARY.md`](../design/VISUAL_REFERENCE_LIBRARY.md), sin modificar la identidad aprobada ni reconstruir un mapa completo cuando se solicita una mejora localizada.
- **Personajes existentes:** localizar las imágenes originales, comprobar identidad/referencias, conservar anatomía, vestimenta, colores y equipamiento, respetar perspectivas, escalas y proporciones, mantener continuidad entre animaciones, cumplir [`CHARACTER_ASSET_PIPELINE.md`](../CHARACTER_ASSET_PIPELINE.md), reutilizar poses/animaciones/máscaras/recursos, priorizar equipamiento modular y overlays (respetando el aplazamiento vigente del 16/11 en nuevas prendas) frente a la regeneración innecesaria de sprites completos, comunicar la ausencia de referencias originales y validar técnica y visualmente antes de integrar.
- **Escenarios:** consultar mapa y referencias existentes, canon de la campaña, mantener continuidad geográfica y funcionalidades, reutilizar materiales/recursos y ejecutar comparativas equivalentes mediante [`scripts/lib/visual-comparison.mjs`](../../scripts/lib/visual-comparison.mjs).

### 2. Clasificación obligatoria de recursos y licencias

| Categoría | Ejemplos en Dungeons | Uso permitido y obligación |
| --- | --- | --- |
| **1. Recursos jugables propios o con licencia abierta verificada** | Código propio, fuentes OFL (`Metamorphous`, `Almendra`, `Cinzel`, `Crimson Pro`), modelos CC0 Quaternius, Kenney, Poly Haven, ambientCG, Freesound/Pixabay CC0 o permisivos, dependencias MIT/Apache-2.0. | Utilizables en el juego y futuras campañas. Registrar en [`LICENSES_AND_CREDITS.md`](../../LICENSES_AND_CREDITS.md) y [`OPEN_SOURCE_REVIEW.md`](../OPEN_SOURCE_REVIEW.md): nombre, autor, URL original, licencia individual, fecha de consulta, atribución, modificaciones y ruta local. |
| **2. Material de estudio / referencia artística** | Capturas de *Octopath Traveler*, *Triangle Strategy*, *Divinity: Original Sin 2*, *Pillars of Eternity*, *Baldur's Gate 3*, *Witchbrook*, *Sea of Stars*, etc., o láminas de estilo aportadas. | Solo para estudio en `docs/references/` o galerías `output/`. **Nunca** copiar como texturas, modelos o UI dentro del juego ni declarar CC0. |
| **3. Recursos privados aportados por el usuario** | Imágenes y tokens de Google Drive del usuario ([`ASSET_SOURCES.md`](../ASSET_SOURCES.md)) o artes generados en sesión para su mesa privada. | Utilizables en su mesa privada conservando procedencia y originales; no relicenciar como CC0 ni redistribuir públicamente sin confirmación. |
| **4. Material comercial protegido por derechos de autor** | PDFs y manuales (`Campaña y Reglamento/`, `Reglamento/`, `campaigns/one-shot/source/adventure.pdf`). | Uso exclusivo como fuente de consulta canónica local. Ignorado en `.gitignore`; **prohibido** subir a GitHub, servir en rutas web estáticas o copiar fragmentos textuales literales extensos en el cliente. |
| **5. Contenido restringido al DM / seguridad** | `campaigns/*/private/`, notas secretas de tramas/trampas/CA/botín oculto, `data/saves/`, contraseñas y tokens de sesión. | Nunca exponer al cliente Jugador ni Proyector; no subir guardados reales ni credenciales a GitHub. |

### 3. Continuidad narrativa y verificación de estado (V5 §7)

Distinguir siempre explícitamente:
1. **Canon oficial** (PDF oficial de la aventura consultado, indicando páginas si fueron verificadas).
2. **Adaptaciones aprobadas por el usuario** (p. ej. embarcadero a la derecha y arquitectura de Retiro aceptada en [`RETREAT_TECHNICAL_ROADMAP_20261023.md`](../audits/RETREAT_TECHNICAL_ROADMAP_20261023.md) §1).
3. **Propuestas pendientes** (diseños documentados aún no implementados).
4. **Funcionalidades implementadas** (existen en código verificable).
5. **Funcionalidades verificadas** (pasaron pruebas/capturas/juego físico tras el último cambio).
6. **Información exclusiva del DM** vs **Información visible para jugadores / proyector**.

Si una conversación histórica previa no es accesible directamente para el agente, consultar exclusivamente la documentación compartida del repositorio (`ROADMAP_V1.md`, `PROJECT_STATE.md`, `docs/evidence/`, `COORDINATION_AND_MAINTENANCE.md`) y **nunca inventar acuerdos o historiales no verificados**.

---

## IX. Selección de Herramientas y Modelos de IA (V5 §8)

Siempre que un agente prepare un prompt de trabajo o recomiende delegar una tarea a otra sesión/herramienta, incluirá obligatoriamente esta ficha:

- **Herramienta:** ChatGPT / Codex / Antigravity / Gemini / otra aplicable
- **Modelo y versión:** modelo real y versión conocida (sin inventar nombres ni capacidades no comprobadas)
- **Nivel de razonamiento o inteligencia:** p. ej. Low / Medium / High / XHigh / Max / Ultra según la herramienta real
- **Modo de trabajo:** p. ej. Agente / Edición autónoma / Planificación / Solo lectura-auditoría
- **Alternativa:** segunda opción viable equilibrando calidad, velocidad, cuota y riesgo
- **Justificación breve:** motivo técnico/visual (capacidad de lectura de imágenes, precisión arquitectónica, coste, riesgo de regresiones)

Todo prompt ejecutable incluirá además: **contexto, objetivos, restricciones, referencias exactas, fases, pruebas requeridas, criterios de aceptación y obligación de documentar** preservando lo existente.

- **Registro empírico inicial (nota práctica, no dogma universal):** según la experiencia inicial del usuario, **Antigravity con Neon High** ha dado buenos resultados en construcción y mejora visual de mapas. Se conserva como referencia empírica revisable según evolucionen los modelos y las capacidades de cada herramienta.
- **Límite estricto:** ningún agente cambia de modelo automáticamente ni lanza subagentes o despliegues sin autorización que lo cubra.

---

## X. Control de Versiones de estas Instrucciones

Cualquier actualización futura (`V5` → `V6`, o `Coordinación V1.x`):

1. Identificar explícitamente número de versión y fecha en cabecera.
2. Registrar qué cambia en el historial de versiones inferior sin borrar obligaciones vigentes silenciosamente.
3. Comprobar contradicciones con `AGENTS.md`, `ROADMAP_V1.md`, `VISUAL_ART_DIRECTION.md`, `CHARACTER_ASSET_PIPELINE.md` y `WORKSPACE_MAINTENANCE.md`.
4. Mantener **una única fuente en GitHub**: no crear versiones divergentes por proveedor de IA ni copias paralelas en carpetas locales personales (`~/.codex/AGENTS.md` debe mantenerse vacío o sin reglas conflictivas).

### Historial de versiones de gobernanza

| Versión | Fecha | Resumen del cambio |
| --- | --- | --- |
| **V5 + Multi-IA V1.0** | 2026-12-01 | Unificación inicial en GitHub: conservación íntegra de `DUNGEONS — Instrucciones V5` (apartados 1–11) y reglas previas de `AGENTS.md`; jerarquía documental Niveles 1–5; protocolo multi-IA inicio/desarrollo/cierre; registro anti-conflictos y contador Nivel A/B (`COORDINATION_AND_MAINTENANCE.md`); gate de reutilización; resolución de contradicciones históricas; protección `.gitignore` de `Campaña y Reglamento/` y `.codex-attachments/`. |

---

## XI. Arranque Rápido para Nuevas Sesiones (Antigravity, Codex y ChatGPT)

- **En Antigravity o Codex (en este repositorio o cualquier worktree):** `AGENTS.md` se carga automáticamente al abrir el workspace. El agente debe empezar ejecutando los pasos 1–5 de la Sección III (`AGENTS.md` → `ROADMAP_V1.md` §1–5 → `PROJECT_STATE.md` → `git status` / rama / worktrees → `COORDINATION_AND_MAINTENANCE.md` + documentación especializada pertinente) antes de editar nada.
- **En ChatGPT:** enlazar el repositorio de GitHub (`VTT-Dungeons`) o proporcionar la rama actual y pedir al inicio que lea `AGENTS.md`, `docs/governance/DUNGEONS_INSTRUCTIONS.md`, `ROADMAP_V1.md` (§1–5), `PROJECT_STATE.md` y `docs/governance/COORDINATION_AND_MAINTENANCE.md`.
