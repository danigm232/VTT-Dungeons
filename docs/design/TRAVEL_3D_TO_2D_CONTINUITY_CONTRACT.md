# Contrato de Continuidad Geográfica 3D ↔ 2D — Travel System 2D V3 (Bloque 4/4 V2)

- **Fecha:** 2026-12-02
- **Alcance:** Primera entrega (`P1`, `P2`, `P3`, `R1`) — Continuidad estricta entre los escenarios 3D construidos en Godot (`prototypes/godot-retiro/`, `prototypes/godot-pecio/`), el mapa oficial de *Los Dragones de la Isla de las Tempestades* y las referencias aportadas (`Cuevas de pleamar - Dia Grid.*`, `Agitación aguas termales - Dia.jpg`), manteniendo ejecución **100% 2D** en tiempo real (cero carga ni renderizado de escenas 3D durante el viaje).

---

## 1. Jerarquía oficial de referencias

1. **Escenario 3D original de Godot** (`prototypes/godot-retiro/scenes/main.tscn`, `prototypes/godot-pecio/scenes/main.tscn`).
2. **Adaptaciones previamente aprobadas** en el proyecto (V5 / `ROADMAP_V1.md`).
3. **Mapa y descripción oficial de la aventura** (`Aventura Los Dragones de la Isla de las Tempestades.pdf`, caps. 1–3, pp. 6–27).
4. **Referencias artísticas específicas aportadas por el responsable** (`Campaña y Reglamento/Mapas/Cuevas de pleamar - Dia Grid.png`, `Cuevas de pleamar - Noche.jpg`, `Agitación aguas termales - Dia.jpg`, `Agitación aguas termales - noche.jpg` — conservadas localmente en `Campaña y Reglamento/`, jamás redistribuidas en Git).
5. **Propuestas propias coherentes con Bloques 2 y 3** únicamente donde no exista geometría 3D construida.

*(Nota de auditoría Fase 0: el archivo suelto `image.webp` no figuraba físicamente en `Campaña y Reglamento/` en esta copia local; se han inspeccionado y empleado directamente `Cuevas de pleamar - Dia Grid.png`, `Cuevas de pleamar - Noche.jpg`, `Agitación aguas termales - Dia.jpg`, `Agitación aguas termales - noche.jpg`, `campaigns/stormwreck-isle/public/images/stormwreck/loc-cuevas-pleamar.jpg` y el canon topológico B1–B6 de la aventura oficial pp. 17–19.)*

---

## 2. Tabla de correspondencia de hitos 3D ↔ 2D (reutilizable para Entrega 2)

| ID estable | Localización | Escena / Referencia de origen | Coordenadas / AABB 3D (metros) | Altura s.n.m. | Dirección cardinal y ángulo 2D | Elementos y accesos preservados | Estado narrativo | Recurso 2D derivado (`assets/art/v4_3d2d/`) | Máscara luz nocturna |
| --- | --- | --- | --- | ---: | --- | --- | --- | --- | --- |
| `retiro_land_west` | Retiro del Dragón (salida/regreso terrestre `P1.1`/`P2.1`) | `prototypes/godot-retiro/scenes/main.tscn` | `X: 18..167, Y: 0.25..37.4, Z: 49..115` | `0.25–37.4 m` | Vista desde sendero oeste/suroeste mirando al E-NE hacia el claustro | Templo A5 de Bahamut en risco oeste con puente de arcos, terrazas Z7, plaza A1 + 6 celdas excavadas + estatua Astalagan, A3/A4 excavados, casa cabrestante A2 | Persistente (día/atardecer/noche/tormenta) | `v4_retiro_terrestrial.png` | `v4_retiro_terrestrial_emissive.png` |
| `retiro_sea_south` | Retiro del Dragón (vista marítima `P3.1`/`R1.1`) | `prototypes/godot-retiro/scenes/main.tscn` | `X: 18..167, Y: 0.25..37.4, Z: 49..115` | `0.25–37.4 m` | Vista ortográfica desde el mar al Sur (`+Z → -Z`) | Playa Z1, escalera Z2 de 3 tramos en basalto, plaza A1, jardines Z7, A3/A4, cabrestante A2 y Templo A5 coronando el farallón izquierdo | Persistente (compartido `P3.1`/`R1.1`) | `v4_retiro_maritime.png` | `v4_retiro_maritime_emissive.png` |
| `retiro_pier_3d` | Embarcadero del Retiro (`Z1`) | `prototypes/godot-retiro/scenes/main.tscn` (`RicketyWoodenPier`) | `Z1_BEACH` (`X: 28..45, Y: 0.25..3.2, Z: 102..114`) | `0.25–3.2 m` | Vista marítima Sur (`+Z → -Z`, plano separado para paralaje) | Pilotes de roble, tablones, cabos de amarre, red de pesca y farol de muelle; conexión directa con `retiro_rowboat_01` | Persistente (`rowboat_state.location_id`) | `v4_retiro_pier_3d.png` | `PointLight2D` en poste |
| `pecio_ship_3d` | Pecio del *Rosa de los Vientos* (`R1.4`) | `prototypes/godot-pecio/scenes/main.tscn` (`ShipVessel`) | `X: -35.3..+42.1, Y: -7.25..+24.1, Z: -10.9..+11.0` | `-7.25..+24.1 m` (`mar = -3.05 m`) | Aproximación marítima Sur/Estribor (`+Z → -Z`), popa izquierda (`-X`), proa derecha (`+X`), escora `0.86°` | Casco dañado, brecha de popa `C9` (`X=-30.75..-24`), obenques `C1`, palos, velas rasgadas, cofa `C10` (`Y=15 m`), escalas y cubierta | 8 estados canónicos (`undiscovered` → `curse_broken_mist` → `vanished_forever`) | `v4_pecio_ship.png` y derivado `v4_pecio_ship_ghost.png` (mismo casco) | Reflejo + bruma maldición |
| `pecio_dragon_bones_3d` | Esqueleto de Clyssavar (`R1.4` acoplado al pecio) | `prototypes/godot-pecio/scenes/main.tscn` (`DragonBones`) | `X: -50.6..+37.3, Y: -5.9..+6.8, Z: -15.7..+20.5` | `-5.9..+6.8 m` | Misma cámara ortográfica exacta que `pecio_ship_3d` (alineación píxel-exacta) | Cráneo de Clyssavar en arrecife SO `(-23.2, 3.65, 15.1)`, columna vertebral hacia `-50.6`, 10 costillas titánicas acunando popa/estribor y costillas de proa | Persistente junto al arrecife (permanece aunque el barco desaparezca) | `v4_pecio_bones.png` | N/A |
| `pecio_approach_bones_3d` | Espolones óseos exteriores y arrecifes (`R1.3`) | `prototypes/godot-pecio/scenes/main.tscn` (`VertebraeSpine`, `DistantSkeletalSpires`, `Reefs`) | `X: -55..+61, Y: -15..+7.6` | `-3.05..+7.6 m` | Aproximación marítima Sur (`+Z → -Z`, plano intermedio de revelación progresiva) | Primeras vértebras sumergidas, puntas óseas y bajíos rocosos previos a la silueta completa del barco | Persistente | `v4_pecio_approach_bones.png`, `v4_pecio_reefs.png` | N/A |
| `pleamar_b1_exterior` | Cuevas de Pleamar — Entrada `B1` (`P1.4`/`P2.4`/`P3.4`) | Mapa oficial PDF pp. 17–19 + `Cuevas de pleamar - Dia Grid.png` / `Noche.jpg` | Localización compartida al pie del acantilado de 60 m | `0..60 m` | Vista lateral costera compartida y adaptada a llegada alta (`P1`), baja (`P2`) y marítima (`P3`) | Promontorio de basalto estratificado con vegetación húmeda, grieta marina natural `B1` entre dos cabos rocosos, agua turquesa, hongos/cristales tenues sin revelar `B2–B6`, islotes costeros | Persistente y único en las 3 rutas | `v4_pleamar_b1_headland.png`, `v4_pleamar_islet.png` | `v4_pleamar_b1_emissive.png` + `PointLight2D` |
| `pleamar_tidal_walkway` | Pasarela costera sumergible hacia `B1` (`P2.4`) | Mapa oficial PDF p. 17 + `Cuevas de pleamar - Dia Grid.png` | Franja costera intermareal al pie del farallón oeste de `B1` | `0.0..1.4 m` | Mismo plano `L5_WalkPath` conectado a `B1` | Calzada rocosa natural emergida en bajamar (`water_height_norm < 0.35`) y sumergida bajo oleaje, espuma y reflejos en pleamar (`>= 0.65`) | Dinámico ligado a `TravelTide` (ciclo real 6 h) | `v4_pleamar_tidal_walkway.png` + `travel_tidal_walkway.gdshader` | Reflejos lunares/solares |
| `hot_springs_cove` | Ensenada de las Aguas Termales (`loc_hot_springs`, `P2.3`/`P3.3`) | `Agitación aguas termales - Dia.jpg` / `noche.jpg` + PDF p. 14 | Localización única compartida entre calas (`P2.3`) y costa marítima (`P3.3`) | `0.25..14 m` | Adaptación lateral 2D desde la planta de referencia separando pared posterior, sendero, barrera en herradura y laguna | Pared volcánica posterior (`v3_cliff_stepped`/`v3_cliff_buttress`), sendero costero exterior, barrera rocosa irregular en herradura abierta al océano con flora verde-turquesa, laguna turquesa con 4 chorros espumosos, vapor y burbujas | Persistente único (`hot_springs_state`: dracos ocultos/avistados/resueltos, esporas, baño 1/día) | `v4_hot_springs_cove.png` | `v4_hot_springs_emissive.png` + `PointLight2D` |

---

## 3. Pipeline reproducible y regeneración sin 3D en ejecución

- **Herramientas versionadas en el repositorio:**
  - `scripts/travel-3d-to-2d/capture_3d_to_2d.gd` — captura ortográfica/direccional transparente + máscaras emisivas nocturnas + vistas 3D de referencia desde `godot-retiro` y `godot-pecio`.
  - `scripts/travel-3d-to-2d/stylize_3d_to_2d.gd` — adaptación artística HD-2D (escala de trazo coherente con personajes/pinos V3, contornos tinta selectivos por profundidad/alfa, armonización cromática con iluminación neutra para relighting 24 h y variante espectral de maldición disipada del mismo barco).
  - `scripts/convert-travel-3d-to-2d.mjs` — orquestador único que ejecuta ambos pasos, actualiza `prototypes/godot-travel/assets/art/v4_3d2d/CONTINUITY_MANIFEST_3D2D.json` con hashes SHA-256 de escenas fuente, capturas brutas y PNG finales, y no requiere 3D alguno al jugar.
- **Regla de no-contradicción:** si se edita en el futuro el Retiro 3D o el Pecio 3D, basta ejecutar `node scripts/convert-travel-3d-to-2d.mjs` para regenerar los sprites 2D actualizados manteniendo posiciones, accesos y estado narrativo.

---

## 4. Ampliación `EXP01-R2` — Contrato Geográfico, Cámaras y Capas de Profundidad (2026-12-06)

### 4.1. Resolución de orientación geográfica (PDF oficial ↔ Escenarios 3D ↔ Viajes 2D)

| Referencia | Orientación y ejes canónicos | Correspondencia con la Expedición 01 (`R1`) |
| --- | --- | --- |
| **PDF oficial pp. 5, 10–11** (*Isla de las Tempestades* y *Retiro del Dragón*) | El Retiro se enclava en la costa de la isla (no es un islote); hacia el oeste/SO discurre el litoral hacia las Cuevas de Pleamar, hacia el interior/SE ascienden las crestas volcánicas hacia el Observatorio y mar adentro al NO (~4 km, ~100 min remando) yace el pecio del *Rosa de los Vientos*. | El Retiro 3D y el Retiro 2D deben mostrar la continuidad montañosa interior detrás del claustro y los cabos volcánicos prolongándose hacia ambos flancos costeros, sin cortes rectangulares ni islotes desconectados. |
| **Retiro 3D (`prototypes/godot-retiro/scenes/main.tscn`)** | Eje `X`: flanco oeste/Templo A5 (`X ≈ 35..50`) → plaza A1 (`X ≈ 78..132`) → Cabrestante A2 (`X ≈ 156..165`). Eje `Z`: interior montañoso de la isla (`Z < 40`, `-Z`), terrazas del claustro (`Z ≈ 45..100`), playa y muelle Z1 (`Z ≈ 102..115`), mar abierto (`+Z`). Elevaciones: mar `Y = -0.30 m`, playa/muelle `0.25 m`, A1 `9.0 m`, A2 `15.0 m`, A3/A4 `18.0 m`, A5 `27.0 m`, crestas interiores `38..72 m`. | Cámara marítima 3D→2D en perspectiva real S→N (`+Z → -Z`): mantiene Templo A5 a la izquierda, muelle Z1 abajo-izquierda, terrazas A1/A3/A4 al centro, Cabrestante A2 a la derecha, cordillera interior detrás y continuación costera basáltica a ambos lados. |
| **Campamento Playa (`prototypes/godot-campamentos/scenes/camp_wreck_beach.tscn`)** | Ensenada arenosa costera en `R1.2` con barca varada, refugio, hoguera y cantil volcánico posterior. | Capturado directamente desde el 3D real (`--target=camp_playa` → `v4_camp_playa_cove.png`) para sustituir cualquier recorte genérico en `R1.2` y garantizar correspondencia exacta al desembarcar. |
| **Pecio 3D (`prototypes/godot-pecio/scenes/main.tscn`) y PDF pp. 23, 25** | Eje `X`: popa con brecha sumergida C9 a la izquierda (`X ≈ -33..-24`), cubierta principal C1 y mástil/cofa C10 al centro (`X ≈ -10..+12`, `Y_top = 23.9 m`), proa y bauprés a la derecha (`X ≈ +25..+38.5`). Eje `Z`: babor (`-Z`), estribor de aproximación y amarre `P01` (`+Z`). Nivel del mar: `OceanWaves.SEA_LEVEL = -3.05 m`. Esqueleto de Clyssavar (`X = -50.2..+39.0`, cráneo en arrecife SO, costillas acunando casco y popa). | Cámara marítima 3D→2D en **perspectiva real desde aproximación de estribor (`+Z → -Z`)** con recorte/oclusión exacta en `Y = SEA_LEVEL` (`-3.05 m`) y separación en profundidad real (`reefs_back`, `bones_back`, `ship`, `bones_front`, `shore_foam`) para que ninguna costilla trasera atraviese el casco ni flote sobre el agua. La brecha C9 queda sumergida/sugerida a popa sin spoilers visuales. |

### 4.2. Contrato de cámaras de captura 3D→2D (`scripts/travel-3d-to-2d/capture_3d_to_2d.gd`)

| Target | Escena 3D fuente | Proyección y cámara exacta | Capas generadas (unión compartida) |
| --- | --- | --- | --- |
| `retiro_maritime` | `prototypes/godot-retiro/scenes/main.tscn` | `PERSPECTIVE`, `fov = 38.0°`, `far = 920.0`, `pos = (84, 21.5, 298)`, `look_at = (84, 15.5, 68)` | `v4_retiro_maritime.png` (claustro + costa + interior), `v4_retiro_hinterland.png` (cordillera interior lejana), `v4_retiro_pier_3d.png` (muelle 0 px desfase), `v4_retiro_maritime_emissive.png` (luces nocturnas), `v4_retiro_maritime_shore_foam.png` (contacto orilla/espuma) |
| `camp_playa` | `prototypes/godot-campamentos/scenes/camp_wreck_beach.tscn` | `PERSPECTIVE`, `fov = 36.0°`, `far = 420.0`, vista frontal desde el mar mirando la cala y el promontorio | `v4_camp_playa_cove.png` (cala 3D real de `R1.2`), `v4_camp_playa_emissive.png` (hoguera nocturna), `v4_camp_playa_foam.png` |
| `pecio` | `prototypes/godot-pecio/scenes/main.tscn` | `PERSPECTIVE`, `fov = 33.5°`, `far = 460.0`, `pos = (-3.0, 7.8, 86.0)`, `look_at = (-3.0, 2.2, 0.0)` + plano de oclusión de mar en `Y = -3.05 m` | `v4_pecio_reefs.png` (arrecifes + bases sumergidas), `v4_pecio_bones_back.png` (costillas/huesos tras el casco), `v4_pecio_ship.png` + `v4_pecio_ship_ghost.png`, `v4_pecio_bones.png` (huesos frontales en estribor con z-oclusión real contra el casco), `v4_pecio_water_foam.png`, `v4_pecio_approach_bones.png` (arrecife + puntas óseas semisumergidas para `R1.3`, sin duplicar la columna completa del pecio) |

### 4.3. Jerarquía canónica de 8 capas de profundidad (Travel 2D V3.2 / `EXP01-R2`)

1. **Cielo y nubes lejanas** (`SkyBackdrop` + `CloudsFar/Mid/Near`, parallax `0.02..0.10`, cero recortes rectangulares, respuesta atmosférica 24 h).
2. **Relieve distante de la isla** (`FarIslandMassLayer`, parallax `0.10..0.14`, silueta continua de la Isla de las Tempestades, sin islotes sueltos detrás del claustro).
3. **Montañas y bosques intermedios** (`MidIslandRidgeLayer`, parallax `0.24..0.34`, laderas volcánicas y neblina de profundidad).
4. **Retiro del Dragón / Localización ancla** (`trail_backdrop_container`, parallax `1.00`, ahora modulado por iluminación 24 h compartida `world_grade`, con emisivos aditivos nocturnos calibrados).
5. **Costa, muelle, arrecifes y acantilados próximos** (`props_container`, parallax `1.00`, espuma animada y reflejos en agua).
6. **Mar navegable** (`OceanLayer`, shader `travel_ocean_2d.gdshader` con 3 bandas de profundidad, horizonte fundido en neblina atmosférica y espuma/oleaje diferenciado).
7. **Barca y personajes** (`TravelVehicle` / `TravelParty`, parallax `1.00`, línea de flotación, oclusión de quilla, reflejo deformado, estela según velocidad/marcha atrás y farol cálido).
8. **Elementos próximos de primer plano y bancos de bruma rasantes** (`foreground_container` + `FogBanksLayer` estratificada, parallax `1.12..1.20`).

