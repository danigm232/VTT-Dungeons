# Exploración y correcciones de Review

- **Identificador** EXP-20261223 · Codex · 23/12/2026
- **Rama** `codex/exploracion-20261223` en `tmp/exploracion-23`, base `e2d586f1`, commit funcional `b948adcc`. Cambios aplicados también a las fuentes de la raíz, respetando las ediciones concurrentes. El commit aislado contiene solo el trabajo propio. Sin publicación ni cambios en la mesa en uso.
- **Estado** LISTA PARA REVISIÓN. Cuatro P2 remitidos a validación local. La aceptación y la prueba física siguen pendientes.
- **Dependencias** El ensayo integrado usa los recursos y las ediciones locales presentes de Retiro, Campamentos, Viaje y Review. El ensamblador admite el módulo local `camp_shipwreck_builder.gd` requerido por Campamentos. El módulo sigue siendo trabajo de su autor y queda fuera del commit.

## Controles y alcance

- **P1 · Conjuros.** En Acciones, elige un truco o conjuro dirigido. Pulsa **Al aire** o señala una superficie dentro del alcance. El DM confirma el efecto y se descuenta el coste una sola vez. Cancelar conserva el espacio. El escenario recibe la indicación visual en el punto marcado. Las consecuencias sobre objetos corresponden al DM. Se mantienen los objetivos personales, las áreas, las reacciones y las restricciones del combate. Fuentes en `prototypes/godot-shared/combat/` y las copias de Retiro, Pecio y Campamentos.
- **P2 · Cuadrícula.** `player/walkable_grid.gd` usa el apoyo intermedio de las aristas en cambios bruscos de pendiente y recorta grupos por el volumen de la cámara. `walkable_grid.gdshader` destaca las aristas del alcance normal en verde y largo en ámbar con el límite más grueso. Se retira el marco plano de `combat/combat_overlay.gd` donde existe la cuadrícula de suelo. Se conserva el control de visibilidad del proyector. Referencias de lectura táctica REF-04 y BG3.
- **P2 · Marcha lateral.** En viaje a pie, **Correr** o **Mayús** alternan el ritmo del PJ seleccionado. `travel_party.gd` conserva la fase de apoyo al invertir el rumbo, parar y cambiar de marcha. `travel_controller.gd` conserva el límite de separación y evita sumar otro incremento al ritmo rápido. `travel_ui.gd` refleja el estado. Se reproducen las filas de marcha y carrera propias de cada héroe y la compensación de espejo ya existente de Trinity. Sin modificar atlas, anatomía ni originales.
- **P2 · Llegada a Pleamar.** En P3 de ida, al mantener el avance desde el km 7,15 se entra en el giro de la navegación 2,5D. El timonel puede detenerse durante la maniobra. La llegada se comunica al atracar. En `maritime_perspective_25d.gd`, `pleamar_b1` pasa de 576 a 540 de línea de agua, de 0 a 378 de desplazamiento horizontal y de 0,36 a 0,28 de escala. Solo afecta a este destino.

## Mantenimiento A

Pruebas con Godot 4.7.2, datos temporales, sin LAN y render Forward+ con audio simulado. Revisión privada en el Retiro, el bosque P1 y la entrada de P3. Las capturas y sus hashes permanecen en Dungeons Review.

- `test_combat_rules.gd` pasó 142 comprobaciones. Antes del cambio fallaban 12 aserciones nuevas. Se comprobó el punto de impacto, la cancelación, el gasto, el caso multidardo, las salvaciones y la protección del combate.
- `test_player_preferences.gd` pasó 134 comprobaciones. `test_direct_actions.gd` pasó 227 en el campamento del bosque, incluida la selección de una caja de prueba con colisión propia. En Retiro se verificaron la selección del mapa, el botón de aire y la confirmación de Llama sagrada y Rayo de escarcha.
- `test_exploration_controls.gd` pasó 11 comprobaciones y la suite de movimiento local pasó 518. El validador de personajes informó de 0 errores y 40 advertencias. No se importaron recursos.
- En la playa se mantuvieron 1.187 casillas y 71 grupos, 6 dentro de la cámara examinada. En el mismo proceso, dos reconstrucciones del trazado anterior tardaron 1.773 y 778 ms. Con el cambio tardaron 1.426 y 1.557 ms. La dispersión impide atribuir una diferencia estable. La primera construcción de la candidata en esa ejecución tardó 810 ms. El movimiento de la cámara solo cambia la visibilidad.
- Ensamblado de scripts en copia aislada con 22.531 entradas de manifiesto. Persiste el aviso de instancias ObjectDB al cerrar pruebas. Falta perfilado sostenido de GPU y validación en dispositivos físicos. El Nivel B de distribución sigue pendiente.

## Relevo para Antigravity · pendiente

Antigravity en modo local con razonamiento alto para correlacionar el perfil de Godot con el ciclo de vida de los nodos. Modelo y versión sin confirmar, registrar los que muestre la herramienta. Alternativa si no está disponible, Codex con GPT-6 y razonamiento alto. Partir de la copia local integrada y aislar las pruebas con datos temporales, sin LAN ni mesa viva.

1. **P3 · Cierre.** Reproducir la salida del Retiro y del viaje con Godot 4.7.2 y `--verbose`. Comparar las instancias ObjectDB con la base y localizar quién las conserva. Corregir las atribuibles a este bloque y documentar las restantes con su propietario.
2. **P3 · Rendimiento.** Medir en la misma cámara de playa la construcción en frío y varias reconstrucciones en caliente, tiempos de GPU y estabilidad al mover la cámara. Conservar 1.187 casillas, alcance y ajuste a pendientes. Registrar medianas y dispersión antes de decidir si hay regresión.
3. **P2 · Comprobación en mesa cuando esté disponible.** Revisar las pisadas de Trinity al alternar Mayús y cambiar de dirección en P1, el atraque de P3 y la visibilidad de la cuadrícula en jugador y proyector. Confirmar que lanzar al aire o a un objeto no activa iniciativa y que cancelar no gasta espacio. Dejar las cuatro notas de F8 para aprobación exclusiva del usuario.

## Seguimiento de Antigravity · 23/12/2026

- **Agente y entorno:** Antigravity en modo local con razonamiento alto (el entorno del agente no expone una cadena de versión de modelo concreta). Godot `4.7.2.stable.official` (Forward+, GPU `NVIDIA GeForce MX350`, `1280×720`, `--audio-driver Dummy`, `--user-data-dir` temporales en scratch, sin LAN ni cambios en `runtime/godot-table` ni en la mesa viva).
- **Estado tras seguimiento técnico:** P3 de cierre y P3 de rendimiento auditados y documentados sin regresiones atribuibles a `EXP-20261223`; comprobaciones funcionales locales completadas en entorno aislado. **Pendientes:** prueba física en mesa/proyector/móviles y aceptación exclusiva del usuario de las cuatro notas F8 en Dungeons Review (intactas).

### 1. P3 · Cierre (auditoría `--verbose` de fugas ObjectDB y RID)

Comparativa directa entre base `e2d586f1` (`runtime/godot-table` sin sobrescribir, con `--table-test --table-local-only`) y candidata `EXP-20261223` (`prototypes/godot-retiro`, `prototypes/godot-travel`, `prototypes/godot-campamentos` y `prototypes/godot-shared`):

| Prueba / escenario (`Godot 4.7.2 --verbose`) | Base `e2d586f1` | Candidata `EXP-20261223` | Huérfanos / RID |
| --- | --- | --- | --- |
| Carga síncrona `load("res://scenes/main.tscn")` | `0` fugas | `0` fugas | `0` / `0` |
| Carga síncrona `load("res://travel/scenes/travel_stage.tscn")` | `0` fugas | `0` fugas | `0` / `0` |
| `ResourceLoader.load_threaded_request("res://scenes/main.tscn")` (sin instanciar) | `9` `RefCounted` (`refcount=0`) | `9` `RefCounted` (`refcount=0`) | `0` / `0` |
| `ResourceLoader.load_threaded_request("res://travel/scenes/travel_stage.tscn")` (sin instanciar) | `6` `RefCounted` (`refcount=0`) | `6` `RefCounted` (`refcount=0`) | `0` / `0` |
| Mesa integrada `boot` sin cargar mapa | `0` fugas | — | `0` / `0` |
| Mesa integrada `test_table.gd --table-retreat-only` (vía `SkillLoading`) | `9` `RefCounted` (`refcount=0`) | — | `0` / `0` |
| Mesa integrada viaje P1 (vía `SkillLoading`, incluso con `active_map.queue_free()`) | `7` `RefCounted` (`refcount=0`) | — | `0` (`nodes 991→72`) / `0` |
| Pruebas aisladas `EXP-20261223` (`combat_rules` 142, `direct_actions` 227, `player_preferences` 134, `exploration_controls` 11, `travel_hero_motion` 518, Retiro interactivo 21, Trinity P1 9) | — | **`0` fugas** en todas | `0` / `0` |

- **Propietario localizado:** las instancias `RefCounted` (`Reference count: 0`) NO pertenecen a `EXP-20261223` ni a fugas de nodos/RID de escena. Proceden de `ResourceLoader.load_threaded_request()` en Godot `4.7.2` cuando `prototypes/godot-retiro/loading/loading_coordinator.gd:194` (`SkillLoading`) precarga escenas cuyos scripts tienen `preload()` de shaders en hilo secundario (`thread 0`). Prueba mínima de aislamiento: `load_threaded_request("res://player/walkable_grid.gd")` (`1` shader `preload`) deja exactamente `1` `RefCounted` (`refcount=0`); `travel_party.gd` (`0` shaders) deja `0`; `travel_controller.gd` (`6–7` shaders en `thread 0`) deja `6`.
- **Decisión:** `0` correcciones necesarias en `EXP-20261223`; el aviso queda clasificado como **P3 preexistente del cargador con hilos de Godot 4.7.2** (propietario: `loading/loading_coordinator.gd` → `ResourceLoader.load_threaded_request`), sin alterar el arranque asíncrono para no introducir bloqueos al cambiar de mapa.

### 2. P3 · Rendimiento (`WalkableGrid` y cámara de playa en Vulkan Forward+)

Medido en `prototypes/godot-retiro` (`1280×720`, `GeForce MX350`, cámara preset `beach`, rol `player`, con resaltado de alcance activo `9/18 m` en la candidata y la misma sobrecarga de `TacticalGridOverlay` para la base `e2d586f1`):

- **Invariantes conservados:** `1.187` casillas transitables (`1.818` candidatas, `631` rechazadas) y `71` grupos (`chunks`) en ambas variantes; `9.405` aristas en candidata frente a `9.407` en base (`-2` al proyectar extremos al plano del punto medio `_floor_hit(mid)` en cambios de pendiente `> 0,045 m`). En código, `_floor_hit(mid)` reutiliza `_hit_cache` poblado por `_supported(mid)` sin raycasts físicos adicionales.
- **Construcción en frío (`3` pares alternos en procesos independientes, Vulkan Forward+):**
  - Candidata `EXP-20261223`: `[842,38 · 1.095,69 · 1.246,07] ms` → **mediana `1.095,69 ms`** (`IQR 201,84 ms`; `1.477,52 ms` en la ejecución completa adicional).
  - Base `e2d586f1`: `[815,78 · 1.187,34 · 1.542,20] ms` → **mediana `1.187,34 ms`** (`IQR 363,21 ms`).
- **Reconstrucciones en caliente emparejadas (`n = 7` alternas en el mismo proceso y mundo físico):**
  - Candidata `EXP-20261223`: `[921,01 · 1.181,37 · 858,83 · 898,81 · 885,56 · 846,32 · 904,75] ms` → **mediana `898,81 ms`**, media `928,09 ms`, `Q1–Q3 872,19–912,88 ms`, **`IQR 40,69 ms`**, `p95 1.103,26 ms`.
  - Base `e2d586f1`: `[1.749,78 · 881,51 · 863,63 · 842,36 · 885,26 · 854,85 · 1.198,98] ms` → **mediana `881,51 ms`**, media `1.039,48 ms`, `Q1–Q3 859,24–1.042,12 ms`, **`IQR 182,88 ms`**, `p95 1.584,54 ms`.
  - Diferencia de medianas: `+17,30 ms` (`+1,96 %`), muy inferior a la dispersión base (`IQR 182,88 ms`).
- **Estabilidad GPU/CPU al mover la cámara en la playa (`180` fotogramas continuos de desplazamiento, órbita `±24°` y zoom; draw calls equivalentes: mediana `2.174` vs `2.173`, `Q1–Q3 2.051–2.962`):**
  - **Grupos visibles de cuadrícula (`WalkableGrid`):** **`5`** (rango `4–7`, `IQR 1`) en candidata frente a **`56`** fijos en base (**`-91 %` de grupos activos**).
  - **GPU (`viewport_get_measured_render_time_gpu`):** candidata mediana **`13,50 ms`** (`IQR 0,88`, `p95 14,58`, máx `15,58`) frente a base **`13,56 ms`** (`IQR 0,98`, `p95 14,86`, máx `15,25`). En cámara estática (`90` f): `13,49 ms` (`IQR 0,08`) vs `13,51 ms` (`IQR 0,18`).
  - **CPU render y tiempo de fotograma (en movimiento):** CPU mediana `4,10 ms` (`IQR 1,14`, `p95 7,28`) vs `4,00 ms` (`IQR 0,74`, `p95 6,12`); `frame_ms` mediana `17,12 ms` (`IQR 2,13`, `p95 23,26`) vs `16,63 ms` (`IQR 2,31`, `p95 19,17`).
- **Veredicto de rendimiento:** **sin regresión real** atribuible a `EXP-20261223`. El recorte por frustum reduce en un `91 %` los chunks activos de cuadrícula con GPU igual o ligeramente mejor y un coste CPU en movimiento continuo despreciable (`+0,10 ms` en mediana).

### 3. P2 · Verificación funcional aislada (pendiente mesa física y aprobación F8)

- **Verificado técnicamente en aislado (Godot 4.7.2, sin LAN):**
  - Suites existentes reejecutadas en verde: `test_combat_rules.gd` (`godot-shared`: `142/142`), `test_direct_actions.gd` (`godot-shared` en Campamentos: `227/227`), `test_player_preferences.gd` (`134/134`), `test_exploration_controls.gd` (`11/11` en headless y Vulkan Forward+), `test_travel_hero_motion.gd` (`518/518`). *(Nota P3 menor: las copias de test `prototypes/godot-retiro/combat/test_combat_rules.gd` [124] y `prototypes/godot-campamentos/combat/test_direct_actions.gd` [221] conservan la batería previa; el runtime sí coincide con `godot-shared`.)*
  - **Retiro interactivo (`21/21 PASS`, `0` fugas):** botón `Al aire` en exploración, lanzamiento `Al aire` y sobre superficie sin activar iniciativa (`rules.active == false`, `rules.order.is_empty()`), cancelación preservando espacio de conjuro (`2 → 2`), confirmación descontando una sola vez (`2 → 1`), visibilidad de `WalkableGrid` activa en `Jugador` y oculta en `Proyector`, y limpieza de `attack_range` al cancelar.
  - **Trinity en P1 (`9/9 PASS`, `0` fugas):** `Mayús` alterna `Correr`/`Caminar` (`1,33×`: `4,1400 → 5,5062` por paso) solo para Trinity sin afectar a Mía ni Mike; la fase de apoyo (`0,419`) se conserva al detenerse, invertir Este↔Oeste y pasar de caminar a correr; se mantiene su compensación de espejo (`walk_e` `flip_h=true`, `run_e`/`walk_w`/`run_w` `flip_h=false`).
  - **P3 Pleamar:** giro 2,5D desde km `7,17`, parada intermedia durante el giro y llegada única a `pleamar` comprobados (`test_exploration_controls.gd` `11/11`).
- **Pendiente exclusivo de mesa física y usuario:** comprobación visual/táctil en mesa real (proyector + jugadores + mandos LAN) y aprobación o reapertura por parte del usuario de las cuatro notas de F8 en Dungeons Review.
