# Tarea: Pulpo siervo espora — arte y combate anfibio

- **Identificador de tarea:** `PLEAMAR-OCTOPUS-20261227`
- **Agente responsable:** ChatGPT (Codex).
- **Rama y worktree:** `feat/godot-camps-redesign`, raíz; solo esta ficha propia, sin modificar escenas ni recursos de otros agentes.
- **Estado:** EN CURSO — dirección artística 2 elegida por Dani; máster y estudio contextual candidatos, pendientes de revisión y producción.
- **Fecha de actualización:** 2026-12-27.
- **Objetivo:** producir el pulpo siervo espora `sw-spore-octopus` con identidad visual marina seleccionada (piel gris azul-verde, algas oliva, hongos beige, ojos ciegos), conservando ocho brazos y anatomía original. Preparar combate coherente con la profundidad real del agua y las mareas de Pleamar, sin cambiar el layout ni el canon de la criatura.
- **Fuente original preservada:** `campaigns/stormwreck-isle/public/art/characters/base-v1/spore-octopus.png` y `spore-octopus/idle-01.png`–`idle-08.png`; definición en `prototypes/godot-shared/characters/definitions/characters/sw-spore-octopus.json`. `node scripts/character-pipeline.mjs reuse --query spore-octopus` consultado; reposo existente en una única dirección SE, no locomoción certificada.
- **Dependencias:** `docs/CHARACTER_ASSET_PIPELINE.md`, `docs/design/STORMWRECK_MOTION_MATRIX_20261118.md`, `docs/governance/tasks/20261226-antigravity-cuevas-pleamar.md`, `prototypes/godot-retiro/scripts/pleamar/pleamar_tide_controller.gd` y `pleamar_structure.gd`. B1 tiene `ELEV_TIDE_LOW=0`, `ELEV_TIDE_HIGH=3`, fondo profundo `-4.50` y pasarelas que quedan sumergidas 2,45 m en pleamar; reutilizar el controlador y no fijar una segunda marea en la criatura.

## Alcance artístico y funcional propuesto

1. Máster aislado RGBA con perspectiva coherente y margen para los ocho brazos. Conservar original y registrar derivados; la variante elegida no sustituye automáticamente los fotogramas vigentes.
2. Ciclos: reposo y arrastre sobre roca, avance en agua somera, nado superficial y sumergido (propulsión cefalópoda y giro), entrada/salida del agua, golpe de brazo en tierra o desde agua, reacción a daño y colapso en cada medio. Reutilizar poses/ciclos si la silueta y los apoyos lo permiten. No atribuirle tinta, camuflaje ni agarre de pulpo vivo; no derivar reglas del arte.
3. La profundidad de inmersión se calcula con el nivel del agua y la posición 3D del actor. No pintar agua en los sprites de producción. Separar visualmente por plano de agua, aplicar refracción/atenuación a las partes sumergidas y efectos de ondulación, espuma o splash contextuales. Evitar brazos flotantes, duplicados, recortes bruscos, sombras en el aire y cambios de escala entre estados.
4. Mantener el mismo actor y estado de combate al pasar de roca a agua, de superficie a sumergido y entre mareas. Distinguir render, colisión, huella táctica y alcance; respetar perfil de movimiento documentado (1,5 m terrestre / 15 m nado), sin introducir ataques o reglas nuevas. La información no revelada debe permanecer bajo autoridad del DM.
5. Validar escenarios equivalentes en bajamar y pleamar, junto al borde/pasarelas, en el canal, ataque desde el agua contra objetivo en tierra/agua/bote si el contexto lo permite y transición sin salto de pivote. Comprobar alfa, anatomía, direcciones necesarias, escala, contactos, profundidad, colisión, sincronía DM/jugador y rendimiento en Godot Forward+ antes de promover. Ejecutar validación estructural y revisión nativa de sprites.

## Siguiente paso

Revisar el máster candidato y el estudio de los estados acuáticos con Dani; producir ciclos direccionales priorizados tras fijar el máster y coordinar la integración con la tarea activa de Pleamar. No hay integración, mediciones de FPS ni pruebas de combate nuevas efectuadas en esta ficha. No commit, merge ni push.
Máster elegido guardado en Biblioteca, Pulpo reanimado con algas y hongos.png. Candidata local output/pulpo-v2-27/atlas.png SHA256 C9E483DC949A04F79CAB2BB80559E094DB16B59274EA28F7B718DE684C65C1A0. ImageGen, Node y FFmpeg. SE 01–03 fondo, 04–06 impulso, 07–09 ascenso. PNG 480x480 y revision.gif a 5 fps. Pendiente suavizar 06–07, revisar anatomía, definir e integrar con mareas y validar en Godot.

## Revisión de alcance de Dani del 28/12/2026 (prevalece sobre el plan anterior)

Solo reposo. Aplazar tierra, desplazamientos y ataques. Sumergido en B1, ocultar por completo el cuerpo, incluso la silueta. Intervalos largos de calma interrumpidos muy ocasionalmente por burbujas grandes, un remolino de paso, un brazo aislado que asoma o una captura ambiental de un pez presente. No reproducir como ciclo regular ni revelar la posición táctica mediante etiquetas o efectos. Semisumergido, mostrar la parte emergida y ocultar la sumergida o insinuarla muy difuminada. Los nueve dibujos previos quedan como estudio interno.
 
Pleamar queda en nueve ciclos de diez fotogramas para una vista. Seis normales (adulto, brote, hongo violeta, estirge, draco de humo y serpiente de fuego), pulpo semisumergido y dos estados de Sinensa 5. B5, aventura p. 20, confirma inconsciencia, aspecto consumido y manchas moradas. Dirección elegida para enfermo, sentado postrado con respiración mínima y luz apagada. Recuperado erguido y de colores vivos. Mantener el estado narrativo bajo autoridad del DM. Sin promoción automática.
28/12. Candidata en output/pleamar-idle-28/Pleamar.html. ImageGen sobre originales de base-v1 y pulpo-v2-27/se-09.png. Nueve series de diez PNG RGBA. Extracción split.cjs y process.cjs para estirge con corrección alfa. verify.cjs comprueba visor simulado, dimensiones y hashes (90 distintos). Pendiente definición, revisión en Godot y ajuste de respiración enferma. Sin cambios en mesa.
