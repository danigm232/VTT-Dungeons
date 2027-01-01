# Licencias y créditos

### Cuevas de Pleamar · PNJ de B1–B6 · 28–29/12/2026

Arte de la mesa de Dani, preparado por Codex con ImageGen a partir de los diseños propios de [base-v1](campaigns/stormwreck-isle/public/art/characters/base-v1/), las pruebas del pulpo y los reposos de Pleamar del 28/12. Seis láminas nuevas y 69 imágenes reutilizadas en [pleamar-idle-v2](campaigns/stormwreck-isle/public/art/characters/pleamar-idle-v2/). Separación RGBA, ajuste de pivotes y fotogramas con Node y FFmpeg. Uso privado de la campaña, sin licencia abierta ni autorización de redistribución. [Trazabilidad](docs/governance/tasks/20261228-codex-auditoria-sinensa-pulpo.md).

Pulpo de B1 · 29/12/2026. Codex e ImageGen adaptaron el pulpo original del proyecto en diez láminas y 100 fotogramas adicionales de [cuerpo, vistas y ataques](campaigns/stormwreck-isle/public/art/characters/pleamar-octopus-v1/). Cuatro [efectos de sonido](prototypes/godot-retiro/assets/audio/pleamar-octopus/) originales generados con OpenAI Sound. Recorte, mezcla y conversión a WAV mono de 32 kHz mediante FFmpeg. Uso privado en la mesa, sin licencia abierta.

## Retiro y viaje · 27/12/2026

Recursos propios de Dungeons, generados por Codex para el proyecto en Blender 4.5.10 y Godot 4.7.2. [Modelado y render](scripts/retreat-props/model.py) y [empaquetado](scripts/retreat-props/pack.gd) de la tabla biselada de Brastos (`prototypes/godot-retiro/assets/brastos-plank.tres`) y del poste de Acrobacias (`prototypes/godot-retiro/loading/acrobatics-post.res`). La ensenada de P3 usa geometría y material propios en `prototypes/godot-travel/core/travel_thermal_cove.gd` y `shaders/travel_thermal_pool.gdshader`. Se mantienen las licencias originales de las texturas, ilustraciones y animaciones ya presentes. Sin material nuevo de terceros ni cambio de licencia del proyecto.

## Bosque de Pleamar · 20/12/2026

Dungeons, material ya presente en el proyecto. El [bosque](docs/evidence/BOSQUE_HD_20261220.md) reutiliza las ilustraciones de `prototypes/godot-travel/assets/art/v3/`, la fauna de `core/travel_living_world.gd` y los materiales de `prototypes/godot-campamentos/assets/textures/` para suelo, puente y agua. Los originales conservan sus autores y condiciones. El código de iluminación, reacción al paso, proyección de sombras y corriente de `prototypes/godot-travel/core/woodland/` pertenece al proyecto. Sin activos externos nuevos.

## Acantilado de Pleamar · 20/12/2026

El usuario aportó `Gemini_Generated_Image_88b0bbc9a11f4f4a.jpeg` para representar el acceso a las cuevas en su mesa privada. Se conserva sin modificar en [acantilado.jpeg](prototypes/godot-travel/campaigns/stormwreck/pleamar/acantilado.jpeg). Autor y licencia de redistribución sin acreditar. No se clasifica como recurso libre. El encuadre, el oleaje, la iluminación y las huellas son del proyecto y se aplican al representar la escena. [Registro y huella digital](docs/evidence/P1_BOSQUE_20261220.md).

## Reposo y guardia · 18–19/12/2026

Dungeons, arte original m3 y atlas de los PJ y marineros ya aportados al proyecto. Derivación con Godot 4.7.2, 528 fases de reposo, guardia, lanzamiento y reacción a partir de m3 y base-v1, montaje de poses, efectos geométricos y luz. Se conservan las condiciones originales de uso. [Fuentes, IDs y modificaciones](docs/evidence/GUARDIA_GRUPO_20261219.md).


## Trinity · 16–17/12/2026

Arte base aportado por el proyecto Dungeons, `campaigns/stormwreck-isle/public/art/m3/trinity/maria_combate_idle_01.png`. Derivados con ImageGen de OpenAI bajo dirección del proyecto. [Diez hojas, instrucciones y 80 fotogramas](prototypes/godot-shared/characters/sources/trinity-combat/), extraídos e importados para uso interno con las condiciones del original. Sin licencia externa nueva ni autorización adicional de redistribución. [Registro técnico](docs/evidence/TRINITY_COMBATE_20261217.md).


## Laboratorio táctico · 15/12/2026

- El laboratorio usa las imágenes de Trinity y los atlas individuales de marineros ya presentes en Stormwreck. Procedencia en [el catálogo original](prototypes/godot-shared/combat/asset-provenance.json) y el registro de sprites. Sin edición de píxeles, nuevas prendas ni cambio de licencia. El uso privado de la mesa no autoriza distribuir las imágenes por separado.
- Sonidos de arma y transición en `combat/audio/weapon.ogg` y `spell.ogg` de artisticdude y JaggedStone, CC0, con sus [créditos originales](campaigns/one-shot/public/D8_NIGHT_ASSET_CREDITS.md). Gemido de saturn91, [Zomby sfx pack](https://opengameart.org/content/zomby-sfx-pack), CC0, derivado instalado en `assets/audio/pecio/zombie-moaning.ogg`. Paso corto `deck-step-a.ogg` de la familia de [pisadas de TheBuilder15](campaigns/stormwreck-isle/public/STORMWRECK_AUDIO_CREDITS.md#madera-del-pecio-en-la-mesa-godot--13122026). Se conserva la licencia de contenido de Pixabay del corte de proyecto. Se modifican tono y volumen en reproducción. El dado se sintetiza en el director de audio.
- Código propio sobre Godot 4.7.2 para huellas, cintas de trayectoria, arco de golpe, polvo y texto. Se reutilizan las fuentes OFL del VTT. [Evaluación de alternativas sin importación](docs/OPEN_SOURCE_REVIEW.md).

## Madera del Pecio en Godot · 13/12/2026

Grabaciones de laft2k y TheBuilder15 obtenidas de Pixabay bajo Pixabay Content License. Sus publicaciones originales en Freesound están bajo CC0. [Fuentes, rutas, licencia y edición de cada recurso](campaigns/stormwreck-isle/public/STORMWRECK_AUDIO_CREDITS.md#madera-del-pecio-en-la-mesa-godot--13122026).

## 13/12/2026 · Prototipo local P1

- Equipo Dungeons. Arte local de Viajes en `prototypes/godot-travel/assets/art/` según [manifiesto V3](prototypes/godot-travel/assets/art/v3/SOURCE_MANIFEST_V3.json) y [continuidad 3D→2D](prototypes/godot-travel/assets/art/v4_3d2d/CONTINUITY_MANIFEST_3D2D.json). Se reutiliza por referencia. Los estudios A y B son composiciones de revisión.
- Recursos locales de la mesa. Se mantienen los términos de origen de `prototypes/godot-campamentos/assets/textures/{path.jpg,moss.jpg,stream.jpg,basalt-coastal-albedo-v1.webp}` y `prototypes/godot-shared/sprites/baked/{cleric-walk,wizard-walk,rogue-run}.png`. Solo lectura y reproducción de sus filas existentes. Sin redistribución, cambio de licencia ni atribución CC0. El [plano derivado](prototypes/godot-travel/campaigns/stormwreck/p1/plano.json) registra las huellas de las fuentes del campamento.
- Godot Engine 4.7.2, colaboradores de Godot, [MIT](https://godotengine.org/license/). Se reutiliza AStarGrid2D. FFmpeg local se usa como herramienta de compresión, sin incluir ejecutables. El manual comercial se consultó localmente. Los informes solo incluyen capturas del proyecto y esquemas propios.

## Pecio Godot · ambiente y criaturas · 06/12/2026

Siete derivados CC0 1.0 de Rmutt, JaggedStone, transitking/qubodup, polymorpheva/AntumDeluge, saturn91 y StarNinjas. [Fuentes individuales, archivos y ediciones](docs/evidence/PECIO_AUDIO_20261206.md#fuentes-y-edición).

## Corrección selectiva de identidades en cargas Godot — 25/11/2026

Once láminas seleccionadas y 88 fotogramas nuevos, derivados con la herramienta de imágenes integrada de las identidades originales del VTT (Mike, Mía y Trinity). Se conservan originales, recortes sin ampliar, WebP sin pérdida, huellas y prompts en las definiciones `sw-*-loading-*-v6` del registro central. Los demás recursos de locomoción/reposo, objetos y fondos se reutilizan. Las pruebas exploratorias no seleccionadas no se instalan ni se promueven. [Procedencia y revisión](docs/evidence/captures/loading-identities-20261125/prompts-and-sources.json), [evidencia y límites](docs/evidence/GODOT_SKILL_LOADING_20261114.md#corrección-selectiva-instalada--25112026). Se incluye el dado nativo añadido por Antigravity, adaptación del d20 proyectado propio del VTT; sin música ni activos comerciales nuevos. Aceptación artística del usuario pendiente.

## Tipografía VTT y letreros de salida — 18/11/2026

Fuentes incluidas para todo el juego en `prototypes/godot-shared/ui/fonts/` y copias nativas (`assets/ui/fonts/` en `godot-retiro`, `godot-pecio` y `godot-campamentos`):
- [Metamorphous](https://github.com/google/fonts/tree/main/ofl/metamorphous) (`Metamorphous-Regular.ttf`, licencia **SIL Open Font License 1.1** en `Metamorphous-OFL.txt`): títulos, nombres de destinos y letreros.
- [Almendra](https://github.com/google/fonts/tree/main/ofl/almendra) (`Almendra-Regular.ttf`, `Almendra-Bold.ttf`, `Almendra-Italic.ttf`, licencia **SIL Open Font License 1.1** en `Almendra-OFL.txt`): textos narrativos, diálogos y botones.

Recursos gráficos de letreros aportados por el usuario para salidas de mapa y confirmación de viaje, conservados en `prototypes/godot-shared/ui/signs/` y copiados en `assets/ui/signs/`:
- `sign_hanging_ropes.png`: derivado con recorte alfa limpio desde `media_1794993453022_9250d7eb.jpg`.
- `sign_dragon_plaque.png`: cartela de madera con dragón alado y cadenas (`media_1794993453100_6db1b095.png`).
- `sign_dragon_post.png`: poste tallado con escamas de dragón y cartel direccional (`media_1794993453223_e649bc4b.png`).

## Ficha de personaje ilustrada en Godot — 16/11/2026

Refinamiento con Inventario: cinco PNG originales adicionales creados con la herramienta integrada de imágenes —cartela de estadísticas/ranuras, atlas de seis ornamentos, quince iconos pintados, tres cartelas y paisaje a tinta/acuarela—, hasta diecisiete materiales raster conservados. Se componen con controles nativos y sin texto de personaje incrustado. [Prompts y originales de esta pasada](prototypes/godot-shared/character_sheet/art/v4/sources.json), [manifiesto combinado](prototypes/godot-shared/character_sheet/asset-manifest.json). Referencia artística del usuario solo para estudio; ningún recurso se atribuye a un RPG comercial ni se declara CC0.

Tercera revisión: reutiliza esos materiales y añade dibujo nativo original en `character_sheet/sheet_widgets.gd`: esquinas a tinta, cartelas con textura del cuero existente, insignias, escudo, pictogramas y viñeta de montaña/fortaleza. Crimson Pro 700/650 conserva la caja normal del nombre y los títulos; no se modifica ningún binario de fuente. [Propietarios y derivación](prototypes/godot-shared/character_sheet/art/v3/sources.json). No se incorpora arte de un RPG comercial ni se genera una ficha completa como imagen.

Doce recursos originales creados con la herramienta integrada de imágenes: los cuatro materiales iniciales (pergamino, hornacina, cartela y atlas de doce grabados) más tres retratos basados en los sprites actuales, tres escenarios vacíos decorativos, una cenefa de hojas talladas y un atlas de 24 ilustraciones adicionales. Son materiales reutilizables; los textos y datos siguen siendo controles nativos. Sprites y capas de estados reutilizados de los perfiles actuales, sin una licencia nueva para ese arte. Las imágenes aportadas por el usuario son referencias de estudio, copiadas únicamente a la galería, no recursos del juego. [Fuentes, prompts y hashes](prototypes/godot-shared/character_sheet/asset-manifest.json) · [ampliación y originales](prototypes/godot-shared/character_sheet/art/v2/sources.json) · [implementación y evidencia](docs/evidence/GODOT_CHARACTER_SHEET_20261116.md). No se atribuyen estos recursos a un RPG comercial ni se declaran CC0.

Fuentes incluidas: [Cinzel](https://github.com/google/fonts/tree/main/ofl/cinzel) (Copyright 2020 The Cinzel Project Authors) y [Crimson Pro](https://github.com/google/fonts/tree/main/ofl/crimsonpro) (Copyright 2018 The Crimson Pro Project Authors), ambas bajo **SIL Open Font License 1.1**. Se distribuyen los archivos originales variables y las licencias en `prototypes/godot-shared/character_sheet/fonts/` y sus copias nativas; pesos 600/500 de la familia original y 700/650 de la jerarquía editorial de la tercera revisión, mediante FontVariation. Se conserva el aviso de copyright completo de cada licencia.

## Aspecto del DM en Godot — 15/11/2026

32 recursos SVG originales (3 plantillas de marco, 3 grabados transparentes de nueve parches, 3 miniaturas y 23 iconos) generados por `scripts/build-godot-dm-style.mjs`, registrados con hashes en `prototypes/godot-shared/dm_style/manifest.json`. Los controles también reutilizan los glifos locales de inventario cuando procede. Los retratos proceden de los perfiles actuales de personajes, sin reemplazar sus atlas. Georgia/Segoe UI y sus alternativas son fuentes del sistema; no se distribuyen archivos de fuentes nuevos. Octopath Traveler II y Sea of Stars son referencias de estudio, no recursos incorporados al juego ni una declaración de parecido aprobado. [Registro de arte e implementación](docs/evidence/GODOT_DM_APPEARANCE_20261115.md).

## Combate nativo Godot — 15/11/2026

Reutilización de los iconos y atlas actuales de D8/Stormwreck en ambos prototipos. Cinco SVG nuevos de autoría propia amplían la familia existente (`sacred-flame`, `bless`, `shield-of-faith`, `zombie-slam`, `thrown-handaxe`). Los 642 recortes preparados no se reescalan ni sustituyen los originales. [Procedencia y SHA-256](prototypes/godot-shared/combat/asset-provenance.json), [registro de implementación](docs/evidence/GODOT_COMBAT_20261115.md). Los sonidos de arma y conjuro reutilizan Swishes Sound Pack (artisticdude) y Magic Spell SFX (JaggedStone), con sus créditos CC0 conservados en `campaigns/one-shot/public/D8_NIGHT_ASSET_CREDITS.md`. No hay descargas nuevas ni recursos comerciales incorporados. La niebla y las manchas de estado se dibujan mediante código propio y alfa procedural. No se declara una licencia nueva para el arte existente.

## Mochila RPG Godot — 15/11/2026

Tres atlas nuevos generados mediante ImageGen integrada a partir de los sprites existentes de Mia (clérigo), Trinity y Mike: poses de mochila y caminar con antorcha. Se conservan originales, instrucciones y referencias en `prototypes/godot-shared/inventory/art-sources.json` y `art/`. Los 101 SVG de `inventory/icons/` son trazados propios y derivados de la biblioteca local `engine/client/inventory-icons.ts`; generador y manifiesto conservan la procedencia. Las referencias Octopath Traveler y Sea of Stars se usan para estudiar claridad y jerarquía; sus capturas no se incorporan al juego ni se atribuyen derechos nuevos sobre recursos heredados. [Registro](docs/evidence/GODOT_INVENTORY_RPG_20261115.md).

## Pecio Godot, capas 1–6 — 14/11/2026

La construcción, materiales de intemperie, luces y control de clima añadidos en `prototypes/godot-pecio` son código propio reproducible en GDScript/shaders. Se reutiliza el lino de 512×512 `campaigns/camp-rests/public/art/a1-hd2d-v1/linen-v4.webp`, copiado sin modificar como `assets/textures/linen-reused-v4.webp`; su atlas de ImageGen y procedencia constan en el README de A1. Se reutilizan también las texturas ilustradas del 02/11 ya acreditadas. No se importan capturas comerciales ni modelos nuevos de terceros. Los modelos heredados del prototipo requieren conciliar sus créditos con el registro general anterior; esta entrega no los declara CC0 ni resuelve licencias por sus nombres. [Registro de implementación y recursos](docs/evidence/PECIO_GODOT_LAYERS_20261114.md).

El 02/11/2026 se generan con ImageGen integrada tres albedos ilustrados para muestras Retiro/Pecio: `basalt-illustrated-v1.png`, `oak-illustrated-v1.png` y `ship-timber-illustrated-v1.png`, en `campaigns/stormwreck-isle/public/art/visual-style-v1/`. Son derivados de texturas ya existentes del proyecto, usando las dos láminas aprobadas como guía de estilo. [Manifiesto con fuentes, prompts exactos, dimensiones y hashes](campaigns/stormwreck-isle/public/art/visual-style-v1/SOURCE_MANIFEST.json). Originales conservados; no se usan capturas comerciales como texturas, ni se atribuyen a Octopath/Witchbrook/Sea of Stars, ni se declaran CC0 o nuevos derechos sobre sus fuentes. Código de aplicación y mejora geométrica del cráneo: implementación propia que conserva el diseño/material recibido de Antigravity, sin bibliotecas nuevas.

El 21/10/2026 se incorporan cuatro WAV originales para la caverna del Espejo: rumor interior, dos gotas aisladas y asentamiento de hielo, en `campaigns/one-shot/public/audio/d8-night/mirror-cave-v1/`. Síntesis determinista sin muestras externas; fuente y medidas en su README y `scripts/generate-mirror-cave-audio.mjs`. La gota adapta el generador original del abrigo del propio proyecto. No se atribuyen a Octopath ni se declaran CC0.

Actualizado: 2026-09-28, fauna CC0 del bosque. Los avisos de terceros permanecen en `node_modules` y deben conservarse al empaquetar. El barco C1–C9 se renderiza como escena continua de terreno Babylon; Pixi mantiene escenas/runtime heredados. Los recursos añadidos tienen registros separados y algunos originales aportados aún carecen de licencia verificable; no se afirma que todo lo existente esté certificado para redistribución.

El reloj global y el clima dinámico (12/10/2026) no añaden dependencias, fuentes de audio ni imágenes externas. Su presentación reutiliza Babylon.js y PixiJS ya instalados y registrados abajo, junto con código propio del proyecto.

## Dependencias directas

Metadatos y archivos `LICENSE` comprobados en la instalación bloqueada de esta candidata:

| Dependencia | Versión | Licencia |
|---|---:|---|
| Babylon.js core | 9.26.0 | Apache-2.0; package.json y license.md locales comprobados21/09 |
| Babylon.js loaders | 9.26.0 | Apache-2.0; importador glTF/GLB oficial |
| PixiJS | 8.20.1 | MIT |
| Express | 5.1.0 | MIT |
| Socket.IO / socket.io-client | 4.8.1 | MIT |
| Howler | 2.2.4 | MIT |
| NippleJS | 0.10.2 | MIT |
| qrcode | 1.5.4 | MIT |
| Zod | 4.1.8 | MIT |
| TypeScript | 5.9.2 | Apache-2.0 |
| Vite / Vitest / tsx | 7.1.5 / 3.2.4 / 4.20.5 | MIT |

El archivo `node_modules/pixi.js/LICENSE` confirma MIT para la versión exacta usada. `pnpm-lock.yaml` fija versiones y hashes; no se copian runtimes ni dependencias desde la caché de Codex al producto. Las transitivas se instalan desde el lockfile y sus avisos no deben eliminarse al empaquetar.

## Arte y audio del proyecto

El atlas de materiales `campaigns/camp-rests/public/art/a1-hd2d-v1/a1-material-atlas-v5.png`, la vegetación V4 y los cuatro materiales extraídos del atlas se generaron con ImageGen integrada. Prompts, originales y transformaciones constan en `campaigns/camp-rests/public/art/a1-hd2d-v1/README.md` y `A1_V5_PROVENANCE.md`. Son VTT_AMBIENCE; no se declaran CC0 ni arte oficial.

La revisión artística A1 V6 añade `a1-material-atlas-v6.png`, `bay-v3.png` y `foliage-atlas-v5.png`, también generados con ImageGen integrada y no declarados CC0. La evaluación del recurso Poly Haven estudiado y los prompts originales están en `campaigns/camp-rests/public/art/a1-hd2d-v1/A1_V6_PROVENANCE.md`; no se incorporó ningún archivo externo.

La revisión A1 V7 conserva los materiales V6 para pavimentos y roca tallada y añade la textura rocosa orgánica `a1-cliff-organic-v7.png`, oleaje, espuma y relieve con Babylon Core. Un atlas alternativo generado durante la revisión se descartó por su repetición fotográfica. La procedencia y el límite de importación del paquete FBX constan en `campaigns/camp-rests/public/art/a1-hd2d-v1/A1_V7_PROVENANCE.md`.

La fauna de fondo de Bosque camino a Pleamar usa `quaternius_cc0-deer-908.glb` y `quaternius_cc0-stag-1373.glb`, aportados para esta integración como recursos Quaternius CC0. Se conservan los modelos fuente; el acabado mate y la ligera corrección cromática se aplican al cargarlos. Se usan únicamente Idle, Idle_2, Idle_Headlow y Walk. Los archivos están en `campaigns/camp-rests/public/art/forest-fauna-v1/`.

Los fondos `campaigns/stormwreck-isle/public/art/wreck-deck.png` y `wreck-approach.png`, el atlas y las cuatro fichas se generaron el 2026-09-13 con ImageGen integrada de Codex usando prompts originales de dirección visual táctica pixel art. No se asignan CC0 ni se presentan como arte oficial de Wizards of the Coast. El manifiesto con prompts resumidos, transformaciones y condiciones está en `campaigns/stormwreck-isle/public/art/ASSET_MANIFEST.md`.

La base original de audio es PCM WAV sintetizado por `scripts/generate-audio.mjs`: música de64s, cuatro ambientes y tresSFX. **Ya no es toda la biblioteca.** El pack actual referencia46URLs distintas de audio, incluidas grabaciones y música externas. Fuentes/autores y condiciones registradas en [STORMWRECK_AUDIO_CREDITS.md](campaigns/stormwreck-isle/public/STORMWRECK_AUDIO_CREDITS.md): mezcla de CC0 y Pixabay Content License, no todoCC0. Este21/09 se comprobaron archivos/rutas y esos registros locales; no se realizó una nueva certificación externa de todas las licencias ni escucha integral. Conservar avisos y verificar cada recurso seleccionado antes de distribuir.

Para Alpha 0.2 RC2 se generaron con la misma herramienta integrada un fondo limpio del interior del pecio y cuatro sprites transparentes: puerta cerrada, puerta abierta, caja horizontal y caja vertical. `scripts/process-object-art.py` recorta transparencia y ajusta las dimensiones de archivo; el runtime conserva tamaños lógicos declarados por el pack. Su procedencia y prompts resumidos constan en el manifiesto. No se declaran CC0 ni arte oficial. Miniplex y Matter.js sólo se evaluaron, no son dependencias ni código distribuido del proyecto.

Para Alpha 0.2.1 RC1 se generaron también mediante ImageGen integrada los recursos de `campaigns/stormwreck-isle/public/art/objects-v3/`: cubierta sin timón ni soporte horneados, soporte fijo, estados y orientaciones del timón, variantes intacta/dañada/destruida de puerta y caja, y restos. Se normalizaron como PNG RGBA con transparencia real y sin incorporar archivos externos. La puerta cerrada se regeneró como barrera estrecha vista desde arriba para respetar la cámara cenital/oblicua. `wheel-debris-v3.png` se reutiliza simétricamente para las cuatro orientaciones lógicas; no son cuatro obras distintas. Los detalles constan en el manifiesto.

Las imágenes de referencia del usuario están en `OneDrive_1_12-9-2026/Referencias estilo/`; no se sirven ni se incorporan a los assets. Los PDF, fichas y notas privadas de la aventura de Stormwreck Isle son material aportado por el usuario y relacionado con D&D/Wizards of the Coast: permanecen locales, ignorados por Git y fuera del servidor. No se relicencian como contenido abierto.

Los cuatro fondos ilustrados de `public/art/m25/` se generaron con ImageGen integrada el 22–23/09/2026 a partir de guías geométricas propias y referencias de estilo del usuario. Los originales de referencia no se copiaron al servidor. `private/m25/ART_WORKLOG.md` registra hashes, transformación de la cubierta principal y límites del manifiesto (los prompts exactos de la segunda pasada no quedaron preservados). No se declaran CC0 ni se confunden con arte oficial.

Las texturas `campaigns/camp-rests/public/art/forest-hd2d-v1/{moss,path,stream}.jpg` se usan en el primer pase visual del campamento `camp-forest-pleamar`. El repositorio no conserva la fuente, el prompt ni una licencia verificable para estos tres archivos; no se declaran CC0 ni se atribuyen a un autor o catálogo. Su procedencia debe confirmarse o los recursos deben sustituirse antes de autorizar otros usos o redistribuciones.

La textura candidata `campaigns/stormwreck-isle/public/art/ship/deck-planks-m5-candidate.png` se generó con ImageGen integrada de Codex el 25/09/2026 mediante un prompt original para una textura repetible de madera. Es un albedo modular, sin grid, objetos ni composición de mapa. No se declara CC0 ni arte oficial; se conserva como candidata de M5 hasta revisión visual. Procedencia e integración: `campaigns/stormwreck-isle/private/m5/ART_WORKLOG_20260925.md`.

La textura candidata `campaigns/stormwreck-isle/public/art/ship/water-ripples-m5-candidate.png` se generó con ImageGen integrada de Codex el 25/09/2026 mediante un prompt original de oleaje y espuma repetibles. No se declara CC0 ni arte oficial; es candidata de M5, compartida por el agua visible y el plano oceánico decorativo. Procedencia e integración: `campaigns/stormwreck-isle/private/m5/ART_WORKLOG_20260925.md`.

El token `campaigns/one-shot/public/art/tokens/fritz-v3.png` se generó el 2026-09-16 con ImageGen integrada de Codex a partir del retrato que el usuario aportó, convertido a personaje 2D. Su transparencia alfa se comprobó antes de incorporarlo; es arte de mesa privado y sustituye la visualización circular anterior de la señorita Fritz. No se declara CC0 ni recurso oficial.

No se ha copiado código de RPGJS, VeilCast, Open-VTT, MiniVTT ni RPGAtlas. Kenney Pirate Kit no consta incorporado, pero sí hay audio externo y partículas con procedencia Kenney/OpenGameArt registrada en los créditos de campaña. Las menciones a candidatos no adoptados en `docs/OPEN_SOURCE_REVIEW.md` no son licencia de otros archivos de esos catálogos.

## Originales aportados y revisión pendiente

El 03/12/2026 se generaron con ImageGen cuatro láminas de transformación de Runara y un estudio anatómico intermedio a partir de sus dos ilustraciones del proyecto. El recorte RGBA conserva el tamaño nativo de cada dibujo. Arte derivado para la mesa Dungeons, sin licencia abierta asignada. [Originales, referencias y procesamiento](campaigns/stormwreck-isle/public/art/characters/runara-transformation-v1/provenance.json).

El 04/12/2026 se generaron con ImageGen dos láminas de despegue a partir del sprite dracónico original de Runara. Los recortes se conservan como PNG RGBA a tamaño nativo. Arte derivado para la mesa Dungeons, sin licencia abierta asignada. [Originales, prompts y hashes](campaigns/stormwreck-isle/public/art/characters/runara-takeoff-v1/provenance.json).

El 04/12/2026 se generaron con ImageGen cinco láminas de vuelo sostenido de Runara a partir del reposo dracónico y la última pose del despegue. El recorte RGBA conserva la resolución nativa. Arte derivado para la mesa Dungeons, sin licencia abierta asignada. [Originales, prompts y hashes](campaigns/stormwreck-isle/public/art/characters/runara-flight-v1/provenance.json).

El 03/12/2026 se generaron tres láminas de la marcha de Runara con ImageGen integrada a partir de la ilustración del personaje que ya usa el proyecto. El Taller reutiliza tres vistas bilaterales y el recorte de Stormwreck genera WebP sin pérdida. Arte derivado para la mesa Dungeons, sin licencia abierta asignada. [Procedencia y definiciones](docs/evidence/STORMWRECK_RUNARA_WALK_20261203.md#marcha-en-ocho-rumbos).

El 02/12/2026 se recuperaron de Google Drive 16 láminas de remo aportadas por el usuario para Mike y Trinity. Se reutilizó su lámina oeste de Mía. Las otras siete orientaciones de Mía y la corrección noroeste de Mike se obtuvieron con ImageGen a partir de sus poses oficiales del proyecto. Los originales se conservan en el directorio de trabajo de la auditoría. El [manifiesto de remo](campaigns/stormwreck-isle/public/art/characters/rowing-v1/SOURCE_MANIFEST.json) registra referencias, transformación y hashes. Arte derivado para la mesa de Dungeons, sin licencia abierta asignada.

El 20/10/2026 se generaron con `imagegen` integrada dos albedos originales para el Espejo, sin imágenes de entrada: `campaigns/one-shot/public/art/materials/mirror/glacial-{slate,floor}-v1.png`. Prompts exactos y trazabilidad en [materiales del Espejo](campaigns/one-shot/public/art/materials/mirror/README.md). No son arte oficial ni recursos declarados CC0; no contienen capturas de Octopath ni de la referencia del usuario.

El 13/10/2026 se generaron con ImageGen integrada siete PNG de D8 V52: fondo costero de isla plana, cuatro vistas de tres parroquianos bebiendo, oración de los dos personajes y Margaret sujetando una cuerda. Destinos en `campaigns/one-shot/public/art/v52/`; referencias, prompts de trabajo, originales y límites de aceptación en `docs/evidence/D8_V52_ASSET_PROMPTS.md` y `docs/evidence/D8_V52_CORRECTIONS_20261013.md`. Son derivados para la mesa privada, no arte oficial ni recursos declarados CC0. La generación no certifica derechos de redistribución de las referencias.

El 2026-10-12 se generaron con ImageGen integrada 14 atlas aceptados de caminata para Trinity y Silverfarben, tomando sus bases existentes como referencias, en `campaigns/one-shot/public/art/player-walks-v2/`. Las siete imágenes de Trinity se copian idénticas a `campaigns/stormwreck-isle/public/art/player-walks-v2/`. Los originales se conservan; dos candidatos mal orientados no se incorporan. Prompts, referencias y rutas: `docs/PLAYER_LOCOMOTION_PROMPTS.json`; revisión y aliases espejados: `docs/PLAYER_LOCOMOTION_AUDIT.md`. Son derivados para mesa privada, no arte oficial ni recursos declarados CC0. La generación no certifica derechos de redistribución de las referencias.

El 2026-10-12 se generaron con ImageGen integrada cinco atlas de vistas quietas para Mike, Mia, zombi, arpía y gul en `campaigns/stormwreck-isle/public/art/m3/facing-20261012/`, usando sus PNG existentes como referencias de identidad. Los originales se conservan. Prompts exactos, referencias y destinos: `docs/SPRITE_FACING_PROMPTS.json`; recortes alfa e integración: `docs/PERSISTENT_SPRITE_FACING.md`. Son derivados para la mesa privada, no arte oficial ni recursos declarados CC0. La generación no certifica derechos de redistribución de las referencias.

`Imagenes VTT/DnD VTT/` contiene231PNG:40zombi,57arpía,104María y30condiciones. No se localizó un manifiesto de origen/condiciones para este conjunto durante la auditoría. No atribuirles CC0 ni afirmar que todos fueron generados por una herramienta concreta. Los30recursos de condiciones tienen copias en arte servido; debe completarse su procedencia antes de una distribución pública. M3 seleccionó sólo ciclos mínimos de zombi, arpía, Trinity y gul para el pack Stormwreck; trazabilidad en [M3_ASSET_PROVENANCE_20260923.md](campaigns/stormwreck-isle/private/M3_ASSET_PROVENANCE_20260923.md). La revisión visual de las bases no certifica toda la tanda.

La carpeta privada de Google Drive aportada por el usuario es una fuente viva autorizada para este uso personal: contiene, entre otros,23PNG del gul,43 de Zombie1,2 de Arpía1,62 de Arpía3 y9 de entorno del pecio según inventario de metadatos del21/09. Uno de entorno está marcado `REJECTED_` y queda excluido. La autorización de uso privado no convierte estos archivos en CC0 ni prueba su derecho de redistribución. Los recursos seleccionados se copiarán al proyecto con ID remoto, fecha, hash, ruta, derivados y revisión visual en el manifiesto correspondiente; el inventario está en `campaigns/stormwreck-isle/private/DRIVE_ASSET_INDEX_20260921.json`.

M1a revisó el 22/09 los recursos de entorno actualizados de Drive: cofa (`sw_env_traversal_005`), brecha (`004`), jarcia (`003`) y escalera (`002`). Son candidatos `STUDY` de uso privado; ningún original se descargó ni se añadió a `public/`. Se excluyen `REJECTED_offtarget_B2_rope_ladders`, `REJECTED_offtarget_B4_hull_breach` y `DUPLICATE_prior_B4_hull_breach`. Las fuentes `campaigns/stormwreck-isle/private/m1a/layers/*.svg` son geometría/arte vectorial original de M1a, no contienen píxeles del PDF oficial ni los originales de Drive. M1b publicó sólo cuatro derivados estáticos versionados en `public/art/m1b/`; su manifiesto identifica fuente, exclusiones y condiciones, y confirma que retícula, puertos y mutables no se hornearon. Procedencia completa en `private/m1a/asset-provenance.json` y `public/art/m1b/manifest.json`.

La reparación de puerta v4 tiene entradas/salidas y hashes en `campaigns/stormwreck-isle/public/art/objects-v4/SOURCE_MANIFEST.json`, que registra tratamiento determinista de originales previos; no es una licencia nueva. Se conserva aceptación visual física pendiente. Los documentos de auditoría/plan del capítulo están en la carpeta privada, fuera de las rutas estáticas del servidor.

### Microescenas nativas de Godot · 14/11/2026

`prototypes/godot-pecio/loading/art/` y su copia sincronizada en Retiro reutilizan los originales del VTT (personajes, objetos y fondos de las microescenas web). Son recortes y empaquetados deterministas, no arte generado nuevo ni una nueva licencia. `loading/SOURCE_MANIFEST.json` registra entradas y hashes; `scripts/export-godot-skill-loading.ts` conserva trazabilidad de los 576 recortes y seis atlas. Se mantienen las condiciones de sus originales y los registros de `docs/design/SKILL_ANIMATION_V5_PROMPTS_20261107.json`. Las fuentes tipográficas se consultan al sistema, no se redistribuyen. El d20 adapta el módulo propio `apps/web/ui/skill-d20.ts`; los tonos de interpretación reproducen mediante síntesis el timbre original de `skill-performance-sound.ts`, sin melodías ni grabaciones externas. [Registro de recursos y aceptación](docs/evidence/GODOT_SKILL_LOADING_20261114.md).

### Ficha de personaje: materiales de la guía y auditoría · 17/11/2026

Cuatro recursos originales producidos con la herramienta integrada de generación de imágenes: `character_sheet/art/v5/paper.png`, `action-icons.png` (doce pictogramas), `ink-places.png` (seis ilustraciones) y `arch-frame.png`. Prompts completos, originales conservados, edición del fondo transparente, dimensiones y SHA-256 en [fuentes V5](prototypes/godot-shared/character_sheet/art/v5/sources.json) y [manifiesto combinado](prototypes/godot-shared/character_sheet/asset-manifest.json). La infografía del usuario se conserva como referencia de estudio en el informe, sin convertirse en una textura de la ficha. Se mantienen las fuentes tipográficas y licencias OFL anteriores.

La auditoría V6 reutiliza estas imágenes y los atlas/retratos existentes; no genera personajes, equipo, ropa ni animaciones. Sus cambios de componentes y procedencia están en [el registro V6](prototypes/godot-shared/character_sheet/art/v6/sources.json). El visor conserva el actor real y sus materiales; no se apilan nuevas piezas sobre equipo pintado. Aceptación artística del usuario y dispositivos físicos separados.

La pasada focalizada de cabecera y vida añade `character_sheet/art/v7/royal-controls.png`: cuatro elementos UI originales producidos mediante `image_gen` (placa roja, cartela de nombre, pestaña de cuero y corazón dorado). [Prompt completo, original y alcance](prototypes/godot-shared/character_sheet/art/v7/sources.json). Retratos V2 reutilizados con encuadre facial en pantalla; no se genera ni modifica el bitmap del personaje. Las seis fases del corazón son texturas escaladas en memoria del mismo emblema UI.

### Sistema de viajes 2D V2 (Entrega 1: Pleamar y Rosa de los Vientos) · 01/12/2026

- **Arte pixel-art 2D propio (`prototypes/godot-travel/assets/art/`):** 36 recursos PNG originales generados de forma determinista mediante [`scripts/build-travel-2d-art.mjs`](scripts/build-travel-2d-art.mjs) siguiendo las paletas y criterios visuales de [`docs/design/TRAVEL_2D_VISUAL_REFERENCES_20261201.md`](docs/design/TRAVEL_2D_VISUAL_REFERENCES_20261201.md). Se distribuyen bajo licencia `CC0-1.0 / Proyecto Dungeons original` con dimensiones y hashes SHA-256 registrados en [`prototypes/godot-travel/assets/art/SOURCE_MANIFEST.json`](prototypes/godot-travel/assets/art/SOURCE_MANIFEST.json). No incluyen capturas ni activos extraídos de juegos comerciales.
- **Recursos reutilizados del propio proyecto:** sprites de Mía, Mike, Trinity y criaturas en `prototypes/godot-shared/sprites/` y `characters/imported/` (uso privado de mesa; conservan las condiciones y no relicenciamiento de sus originales previos), pistas ambientales y efectos sonoros de `campamentos`/`pecio`/`campaigns/stormwreck-isle/public/audio/` (bajo sus avisos registrados en [STORMWRECK_AUDIO_CREDITS.md](campaigns/stormwreck-isle/public/STORMWRECK_AUDIO_CREDITS.md)), y tipografías `Metamorphous` y `Almendra` (`SIL OFL 1.1`).
- **Trazabilidad e informe QA:** métricas y capturas comparativas compiladas localmente (fuera de Git en `output/travel-2d-v2/index.html`) por [`scripts/build-travel-qa-report.mjs`](scripts/build-travel-qa-report.mjs) y documentadas en [`docs/evidence/TRAVEL_2D_V2_20261201.md`](docs/evidence/TRAVEL_2D_V2_20261201.md).

### Sistema de viajes 2D V3 — Bloque 2/4 (Reconstrucción artística 2D premium) · 02/12/2026

- **Biblioteca 2D pintada original V3 (`prototypes/godot-travel/assets/art/v3/`):** 45 recursos PNG transparentes de alta resolución (8 nubes asimétricas, 3 siluetas de islas/farallones lejanos, 4 acantilados y arcos basálticos columnares, 6 pinos costeros y troncos diferenciados, 5 elementos de flora/rocas costeras, 3 franjas continuas de terreno sin costuras `1024×665` para basalto/bosque/cala, hitos 2D del Retiro del Dragón, Campamento del Bosque, Aguas Termales, Embarcadero, Bote de remos, Arrecife de Huesos del Dragón, Rosa de los Vientos y su variante espectral de bruma, boca marina B1 de Pleamar compuesta sobre basalto V3, barandilla rústica, murete de caliza, hito de Bahamut y farol de sendero) generados con la herramienta integrada `image-generator` para la mesa privada de Dungeons (sin activos ni capturas extraídas de juegos comerciales). No son arte oficial ni recursos declarados CC0; se conservan para uso privado de campaña con dimensiones, procedencia y hashes SHA-256 registrados en [`prototypes/godot-travel/assets/art/v3/SOURCE_MANIFEST_V3.json`](prototypes/godot-travel/assets/art/v3/SOURCE_MANIFEST_V3.json) y contrato artístico en [`docs/design/TRAVEL_2D_V3_ART_CONTRACT.md`](docs/design/TRAVEL_2D_V3_ART_CONTRACT.md).
- **Señalética reutilizada del proyecto:** `v3_sign_dragon_post.png` y `v3_sign_dragon_plaque.png` reutilizan directamente los recursos propios de `prototypes/godot-shared/ui/signs/` combinados con tipografía `Metamorphous` (`SIL OFL 1.1`).
- **Trazabilidad visual V2→V3:** comparativa interactiva clic-superponer de 23 pares exactos `1920×1080` con registro SHA-256 en `output/travel-2d-v3-b2/comparison_v2_to_v3.html` (fuera de Git) y ficha de evidencia en [`docs/evidence/TRAVEL_2D_V3_BLOQUE2_20261201.md`](docs/evidence/TRAVEL_2D_V3_BLOQUE2_20261201.md).

### Sistema de viajes 2D V3 — Bloque 4/4 V2 (Conversión 3D→2D y reconstrucción geográfica fiel) · 02/12/2026

- **Activos 2D convertidos desde escenarios 3D propios (`prototypes/godot-travel/assets/art/v4_3d2d/`):** 10 archivos PNG derivados directamente de `prototypes/godot-retiro/scenes/main.tscn` y `prototypes/godot-pecio/scenes/main.tscn` mediante el pipeline offline reutilizable [`scripts/convert-travel-3d-to-2d.mjs`](scripts/convert-travel-3d-to-2d.mjs) (`capture_3d_to_2d.gd` + `stylize_3d_to_2d.gd`): `v4_retiro_maritime.png`, `v4_retiro_maritime_emissive.png`, `v4_retiro_terrestrial.png`, `v4_retiro_terrestrial_emissive.png`, `v4_retiro_pier_3d.png`, `v4_pecio_ship.png`, `v4_pecio_ship_ghost.png`, `v4_pecio_bones.png`, `v4_pecio_reefs.png` y `v4_pecio_approach_bones.png`. Son derivados propios del proyecto Dungeons con ejecución 100% 2D (cero nodos 3D en tiempo de ejecución); procedencia, cámaras y SHA-256 registrados en [`prototypes/godot-travel/assets/art/v4_3d2d/CONTINUITY_MANIFEST_3D2D.json`](prototypes/godot-travel/assets/art/v4_3d2d/CONTINUITY_MANIFEST_3D2D.json).
- **Activos 2D fieles a referencias locales de Pleamar y Aguas Termales (`prototypes/godot-travel/assets/art/v4_3d2d/`):** 6 archivos PNG (`v4_pleamar_islet.png`, `v4_pleamar_tidal_walkway.png`, `v4_pleamar_b1_headland.png`, `v4_pleamar_b1_emissive.png`, `v4_hot_springs_cove.png`, `v4_hot_springs_emissive.png`) generados/compuestos con `image-generator` y [`scripts/travel-3d-to-2d/extract_v4_landmarks.gd`](scripts/travel-3d-to-2d/extract_v4_landmarks.gd) tomando como estudio espacial privado `Cuevas de pleamar - Dia Grid.png`, `Cuevas de pleamar - Noche.jpg`, `Agitación aguas termales - Dia.jpg` y `Agitación aguas termales - noche.jpg` (material de estudio privado nunca redistribuido a GitHub ni copiado como textura directa). No son arte oficial ni recursos CC0; se conservan para uso privado de campaña junto al shader propio [`prototypes/godot-travel/shaders/travel_tidal_walkway.gdshader`](prototypes/godot-travel/shaders/travel_tidal_walkway.gdshader).
- **Trazabilidad visual y paquete offline:** informe interactivo clic-superponer + sección «Continuidad de escenarios 3D y representaciones 2D» + paquete ZIP autocontenido en `output/travel-2d-v3-b4/Dungeons_Travel2D_V3_Bloque4_Informe.zip` (fuera de Git) y ficha completa en [`docs/evidence/TRAVEL_2D_V3_BLOQUE4_20261202.md`](docs/evidence/TRAVEL_2D_V3_BLOQUE4_20261202.md).

### Kobolds alados · acciones y vistas del 12/12/2026

Las 31 láminas se generaron con ImageGen integrada a partir de los diseños existentes de Mek, Minn y el kobold alado. Se conservaron los originales y se registraron los recortes y pivotes. La procedencia se documenta como arte derivado para el proyecto, sin atribución CC0. [Manifiesto](campaigns/stormwreck-isle/public/art/characters/kobold-actions-v2/provenance.json).

### Kobolds alados de espaldas · 12/12/2026

Seis láminas nuevas ilustradas con ImageGen integrada sobre los diseños existentes. Se conservaron los originales y sus hashes. [Procedencia](campaigns/stormwreck-isle/public/art/characters/kobolds-rear-transitions/provenance.json).

### Runara humana y gul · 12/12/2026

Tres láminas derivadas con ImageGen integrada a partir de los diseños existentes de Runara y el gul. [Procedencia por personaje](docs/evidence/STORMWRECK_RUNARA_GUL_20261212.md).

### Incorporación del gul · 12/12/2026

Siete láminas de ImageGen integrada, derivadas de la caída en cada rumbo y de la incorporación N del mismo personaje. [Procedencia](campaigns/stormwreck-isle/public/art/characters/pecio-gul-reposo-recuperacion/provenance.json).

### Pleamar B1 · 30/12/2026

Arte de la mesa de Dungeons derivado de las referencias originales de Mike, Mía, Trinity y el pulpo mediante ImageGen, con preparación de atlas por Codex, Node y FFmpeg. Cuatro láminas y 48 PNG en `campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/`. [Fuentes y modificaciones](docs/governance/tasks/20261228-codex-auditoria-sinensa-pulpo.md). Uso privado de la mesa sujeto a los derechos de los originales. Sin licencia abierta añadida.

### Barrido bajo · 30/12/2026

Arte privado de Dungeons preparado con ImageGen y Codex a partir de las referencias de los cuatro actores de B1. En `campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/`, láminas `masters/sweep.png` y `masters/sweep2.png`, 32 derivados en `sweep/`. Extracción RGBA con Node y FFmpeg, ajuste del alfa, anclaje y secuenciación. Se mantienen los derechos de los originales. Sin licencia de redistribución.

### Pleamar B1 · Agarre y barca · 2026-12-30

Arte de la mesa de Dungeons, preparado por Codex con ImageGen desde los cuatro originales locales. Lámina en campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/masters/grip.png. Dieciséis poses y ocho transiciones derivadas del barrido de los mismos actores, separadas y alineadas en grip/. Fuentes y hashes en las definiciones de animación pleamar-grip. Uso interno conforme a los permisos de los originales, sin nueva licencia de redistribución. Casco y fragmentos derivados del modelo local retiro_rowboat_01 y la textura oak-v4.webp, sin nuevos recursos externos.

### Pleamar · Rescate en B1

Dungeons, Codex e ImageGen. Tres originales de personaje y tentáculo registrados en las definiciones pleamar-hold, struggle, haul y recover. Láminas en campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/masters/rescue-*.png. Extracción RGBA con Node y FFmpeg, 48 imágenes en rescue/. Uso interno de la mesa conforme a las fuentes originales. Equipo integrado en el dibujo.

### Pulpo P1 · 2026-12-30

Codex e ImageGen para la mesa Dungeons a partir de pleamar-octopus-v1/breach/06.png y pleamar-duels-v1/grip/arm/03.png. En campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1 se conservan masters/p1-0.png a p1-4.png y 80 recortes p1/ con anclaje en la base. Node y FFmpeg para extracción RGBA. Huellas en las nueve definiciones de animación. Uso interno según los permisos originales.

### Pulpo de B1 · Derrota · 30/12/2026

Dungeons, Codex e ImageGen a partir de base-v1/spore-octopus.png y pleamar-idle-v2/wide/01.png de la propia campaña. Original en campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/masters/fall.png, doce recortes con referencia de agua común en fall/. Extracción con FFmpeg. Huellas en sw-spore-octopus-pleamar-fall.json. Uso interno según los permisos originales.

### Pleamar B1 · Tentáculo desprendido · 30/12/2026

Codex e ImageGen para Dungeons. Referencias de la campaña en pleamar-octopus-v1/breach/06.png y pleamar-duels-v1/grip/arm/03.png. Lámina campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/masters/sever.png. Seis fases RGBA en sever/ separadas y reducidas con FFmpeg. Huellas en sw-spore-octopus-pleamar-sever.json. Uso interno sujeto a los permisos originales.

### Pleamar B1 · Brazo amputado · 31/12/2026

Codex e ImageGen para Dungeons. Originales de campaña spore-octopus.png, pleamar-idle-v2/wide/01.png y pleamar-duels-v1/sever/06.png. Derivado campaigns/stormwreck-isle/public/art/characters/pleamar-duels-v1/masters/wounded.png. Máscaras por ángulo con Node y FFmpeg sobre poses originales en scar/. Huellas y bases en las definiciones sw-spore-octopus-pleamar-scar*. Uso interno sujeto a los permisos originales.

### Pleamar y protagonistas · Reposo direccional · 31/12/2026

Dungeons y Codex. Arte de la campaña con los mismos permisos de uso interno. Derivados WebP sin pérdida en prototypes/godot-shared/characters/sources/idle-compass y pleamar-current. Orígenes y huellas en definitions/animations/sw-compass-* y sw-spore-octopus-pleamar-flow*. scripts/export-compass-idles.gd usa las poses del perfil nativo. scripts/bake-compass-idles.py adapta la articulación de bake-idle-hd.gd y calcula fases intermedias del pulpo mediante flujo óptico. No se distribuyen las herramientas de producción.

### Pleamar · Fauna B1/B3/B6 · 31/12/2026

Codex e ImageGen para Dungeons. Originales de la campaña en campaigns/stormwreck-isle/public/art/characters/base-v1/{stirge,fume-drake,fire-snake}/idle-01.png. Láminas derivadas en pleamar-fauna-v1/masters. Reacciones de héroes basadas en sw-compass-{mia,mike,maria}-guard-se. Recorte, limpieza del mate, animación y registro mediante scripts/bake-pleamar-fauna.mjs y FFmpeg. WebP sin pérdida en pleamar-fauna-v1. Huellas en las definiciones de pleamar-fauna. Uso interno sujeto a los permisos originales.

### Pleamar · Desplazamiento y ataques de fauna · 31/12/2026

Codex e ImageGen para Dungeons. Láminas derivadas de campañas propias en campaigns/stormwreck-isle/public/art/characters/pleamar-fauna-v1/masters/*-motion.png a partir de base-v1/{stirge,fume-drake,fire-snake}/idle-01.png. Mismos permisos internos. Animaciones direccionales mediante scripts/bake-pleamar-fauna.mjs --motion y FFmpeg. Huellas en las definiciones de cada secuencia. Sin distribución de las fuentes originales fuera del proyecto.

### Pleamar · Hongo violeta B2 · 31/12/2026

Codex e ImageGen para Dungeons. Lámina campaigns/stormwreck-isle/public/art/characters/pleamar-fauna-v1/masters/violet-fungus.png a partir de base-v1/violet-fungus/idle-01.png y pleamar-idle-v2/rest/violet-fungus-01.png y violet-fungus-wake-08.png. Animaciones derivadas y reacciones wither basadas en sw-compass-*-guard-se, mediante scripts/bake-pleamar-fauna.mjs --violet y FFmpeg. Huellas en las definiciones. Uso interno sujeto a los permisos originales.

2026-12-31 · Pleamar, colonia. Arte original del proyecto y derivados con ImageGen, Node y FFmpeg. Uso interno bajo las condiciones de los originales, sin licencia abierta añadida. campaigns/stormwreck-isle/public/art/characters/pleamar-colony-v1. Véase docs/evidence/PLEAMAR_COLONY_20261231.md.
Actualización local de la colonia de Pleamar. Hoja de brotes entregada por el usuario desde Gemini, conservada en campaigns/stormwreck-isle/public/art/characters/pleamar-colony-v1/masters/spread.webp. Adaptación de poses con el generador del proyecto, cinco vistas, 24 fases a 10 FPS. Uso interno, sin atribución de licencia abierta.
Pleamar B2 y B5 · El usuario aportó las hojas de Gemini tend.png, ruby.png, emission.png y protect.png de pleamar-colony-v1/masters. Adaptadas mediante Node y FFmpeg para cultivo, cuidados, comunicación y protección. Sin licencia abierta declarada.
Pleamar B3 y B5 · flee.png y sovereign.png, hojas de Gemini aportadas por el usuario en pleamar-colony-v1/masters. Adaptadas para alarma, carrera, escucha, comprensión y alucinaciones. Sin licencia abierta declarada.

- Pleamar · 2027-01-01. 19 hojas de Gemini aportadas por el usuario. Originales y SHA-256 en `campaigns/stormwreck-isle/public/art/characters/pleamar-gemini-v1/sources.json`. Recorte, alineación y variaciones de movimiento con `scripts/bake-pleamar-plates.mjs`. Uso interno para revisión. Licencia de redistribución sin verificar.
- Pleamar · 2027-01-01. Seis hojas adicionales de Gemini aportadas por el usuario, con dos variantes de la unión. Originales y SHA-256 en `campaigns/stormwreck-isle/public/art/characters/pleamar-gemini-v1/revised.json`. Recorte y animación con `scripts/bake-pleamar-plates.mjs`. Revisión local, licencia de redistribución sin verificar.
- Pleamar · 2027-01-01. Sinensa, recuperación. OpenAI ImageGen a partir de las referencias del proyecto pleamar-colony-v1/masters/sinensa.png y extra-sinensa.png. Original en `campaigns/stormwreck-isle/public/art/characters/pleamar-gemini-v1/masters/sinensa-04.png`, SHA-256 9c445c99ae734cb21cd2fc3ef0070de41d42c27d1b74b094c1c27ae7ded43e48. Recorte y poses con scripts/bake-pleamar-plates.mjs. Uso interno, redistribución sin verificar.
- Pleamar · 2027-01-01. OpenAI ImageGen, diez originales derivados de fire-snake.png y stirge.png de pleamar-fauna-v1 y las referencias mike.png, mia.png, maria.png de pleamar-duels-v1. Fuentes, hashes y sprites en `campaigns/stormwreck-isle/public/art/characters/pleamar-embers-v1/index.json`. Recorte, limpieza alfa, escala y animación por scripts/bake-pleamar-embers.mjs. Uso interno, redistribución sin verificar.

2027-01-01 · Pleamar · campaigns/stormwreck-isle/public/art/characters/pleamar-shores-v1/masters. 13 láminas generadas con OpenAI ImageGen desde referencias locales de pleamar-duels-v1 y pleamar-fauna-v1. Recorte, composición y temporización en scripts/bake-pleamar-shores.mjs. Huellas en shore.json y water.json. linked.json reutiliza sprites locales. Candidata interna, redistribución sin verificar.

2027-01-01 · Pleamar, exploración y cuidados. Seis láminas de OpenAI ImageGen basadas en los originales de pleamar-duels-v1 (mike, mia y maria) y pleamar-colony-v1 (myconid-adult, myconid-sprout y sinensa). Derivados internos en campaigns/stormwreck-isle/public/art/characters/pleamar-shores-v1/masters/*-cave.png y *-care.png. Separación, escalado y animación con scripts/bake-pleamar-shores.mjs. Huellas en cave.json y care.json. Redistribución sin verificar.
