# Pleamar — ciclos de reposo y camuflaje (2026-12-28)

- Agente: ChatGPT. Estado: candidata aislada, no promovida.
- Petición de Dani: adultos, brotes y especialmente hongos violetas visibles como setas ambientales; añadir otros ángulos y transformación a idle. No ocultar la criatura por invisibilidad.
- Fuente: arte original de personajes del proyecto, nuevos idles seleccionados y captura de B2 existente. Derivados originales con ImageGen, separación técnica con Node y FFmpeg. Originales intactos.
- Exclusión: no cambios de mapas/escenas en la copia de producción ni trabajo ajeno; no commit/merge/push. La raíz tiene cambios concurrentes.

## Entrega candidata

- `output/pleamar-idle-28/native-candidate/`: copia aislada de Godot Retiro con nombre y directorio de datos independientes. No usa la mesa viva.
- `characters/pleamar-idle-candidate/manifest.json`: 9 ciclos × 10 fotogramas, 90 PNG. Sinensa enfermo y recuperado son un solo actor; pulpo sumergido invisible, semi-emergido por orden DM. No hay ataque ni comportamiento terrestre nuevo.
- `characters/pleamar-idle-candidate/fungi.json`: 3 especies × 3 vistas estáticas (central, −30°, +30°) y 8 intermedios únicos por especie. Los fotogramas 1 y 10 de cada transición son la seta central y el primer idle existente, respectivamente. 33 PNG nuevos, todos RGBA, hashes SHA-256 distintos y verificados. El paso a idle es un one-shot; ángulos intermedios usan la vista central. La transición generada corresponde a la vista central, no a todas las orientaciones.
- Camuflaje opcional de 18 actores ya existentes (10 adultos, 5 brotes, 3 violetas); inicio camuflado en B2/B3, B4/B5 conservan su actividad narrativa. Oculta anillo de facción; mantiene posiciones, altura canónica y los 29 actores. Controles privados DM: elegir criatura, seta/despertar, pulpo y Sinensa.
- `output/pleamar-idle-28/Hongos_Pleamar.html`: visor autocontenido con vistas y transición interactiva, y captura real B2.

## Validación y límites

- Revisión visual de tres hojas de transición y vistas de camuflaje; corrección técnica de alfa residual de las hojas adulto y laterales. Godot 4.7.2 Forward+ capturó B2, Vulkan MX350, a 1600 × 900 (`b2-camouflage.png`).
- Suite nativa aislada `test_pleamar_npcs_and_poison.gd` adaptada a 10 fotogramas y nuevos estados: 137 PASS, 0 FAIL, `camo-test-final.log`. Comprueba transición intermedia del violeta, conservación de identidad y posición, ocultación de anillo, Sinensa y pulpo, y regresiones existentes. No es una medición de rendimiento, inspección de cada orientación ni validación física en mesa.
- Pendiente revisar con Dani el encaje visual del camuflaje, las variantes de transición laterales si se requieren, la integración con combate/descubrimiento y la promoción al registro general de personajes. No se ha certificado aún el inspector canónico. Los VFX esporádicos del pulpo sumergido (burbujas, remolinos, tentáculo, pez) y la aparición desde el fondo siguen pendientes.
- Herramientas: pipeline de sprites y animación, reutilización de originales, ImageGen, Node, FFmpeg, Godot 4.7.2; revisión no destructiva, manifiesto y hashes. Sin publicación ni promoción.
