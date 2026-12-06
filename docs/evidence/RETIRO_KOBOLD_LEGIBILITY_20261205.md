# Legibilidad de los nueve kobolds del Retiro

Se añade un contorno estrecho a Agga, Blepp, Frub, Kilnip, Laylee, Mumpo, Myla, Rix y Zark. La escena reutiliza el alfa del fotograma instalado, incluida su región de atlas y su espejo. La menor separación medida durante la auditoría inicial correspondía a los kobolds que más se confundían con el pavimento cálido de A1. [Auditoría de partida](RETIRO_SPRITE_LEGIBILITY_20261205.md#tarak-varnoth-y-los-nueve-kobolds).

## Recurso y alcance

| Objeto | Propietario | Anterior | Candidata |
| --- | --- | --- | --- |
| `KoboldContour` en los nueve `Sprite3D` | `scripts/retreat_kobold_contour.gd` de Retiro | Sprite iluminado con filtrado lineal y mipmaps | Máscara exterior derivada del alfa del mismo fotograma. Banda oscura junto a la silueta de hasta 0,79 píxeles internos de render y transición cálida tenue hasta 1,15. El efecto se atenúa entre 18 y 42 px internos de altura proyectada. La prueba de profundidad del mundo se aplica al borde. |
| Identificación de residentes | `scripts/main_controller.gd` de Retiro | Los residentes se instancian con sus definiciones registradas | El contorno se asigna a los perfiles `reptilian-small` y `reptilian-winged-small` del grupo de habitantes del Retiro. |

El cuerpo visible conserva su textura, estatura, pivote, pose y material. El contorno ocupa solo la capa de presentación del mapa y no proyecta sombras. Se reutilizaron el cálculo de cartel vertical y el muestreo de alfa de la silueta existente. El objetivo es que la figura pequeña se separe del pavimento y el mobiliario con VA-02/03/10/12 y REF-01. [Contorno existente para héroes](../../prototypes/godot-retiro/scripts/player_token.gd) · [Implementación de esta muestra](../../prototypes/godot-retiro/scripts/retreat_kobold_contour.gd).

## Auditoría 1. Lectura por personaje

Siete pares desde la cámara del jugador. La plaza se revisa al ocaso a 24 y 44 m y de noche a 24 m. Se añaden los puestos de Kilnip en el comedor, Myla en la biblioteca, Myla y Laylee en el taller y Rix en el pórtico. [Ver primera auditoría](../../output/retreat-kobold-legibility-20261205/index.html#audit1).

| PNJ | Observación de la revisión |
| --- | --- |
| Agga, Blepp y Mumpo | El borde separa cabeza, lomo y cola de la piedra cálida en las posiciones de plaza. Las figuras de la vista amplia siguen siendo diminutas. |
| Frub y Zark | Se reconoce mejor la forma en la plaza al ocaso. Frub queda parcialmente detrás del poste en el giro derecho. La ropa oscura de Zark sigue dando contraste nocturno. |
| Kilnip | El borde mejora la lectura de la parte visible en A3. La mesa y los objetos siguen ocupando el primer plano. |
| Myla y Laylee | Se distinguen mejor las siluetas del taller. Con Myla también se comprobó la separación de la alfombra y la madera de la biblioteca. |
| Rix | En el pórtico, la túnica sigue recogiendo la luz de la piedra clara. El contorno se atenúa en la vista cercana. |

## Auditoría 2. Cámara, marcha y oclusión

Siete pares adicionales con giros de ±30°, dos fotogramas de marcha con los cinco kobolds de la plaza, vista girada del taller y una vista cercana de Rix. Se comprueba que la región de alfa, la escala del quad y el espejo siguen el sprite activo. En el caso de control, se coloca un muro opaco delante de Agga y se compara la región proyectada con el contorno activado y desactivado. [Ver segunda auditoría](../../output/retreat-kobold-legibility-20261205/index.html#audit2).

En la vista amplia a 44 m, los cinco lienzos de la plaza ocupan **13–17 px** verticales, incluidos márgenes transparentes. En el control de Agga, la región del muro opaco tuvo **0 píxeles alterados**. La prueba de marcha verificó **153 comprobaciones**, que incluyen todos los fotogramas de los nueve kobolds hacia este y oeste y la ocultación del sprite. [Prueba de marcha](../../output/retreat-kobold-legibility-20261205/motion.log).

Godot 4.7.2 Forward+, D3D12, 1280 × 720, con la misma cámara, posición, textura y pose dentro de cada par. Las diferencias de fuego y follaje entre fotogramas pertenecen a la animación ambiente. Se anotan la altura de lienzo proyectado y los cambios de RGB en una región local, sin usar esa cifra como puntuación artística. [Cámaras y fotogramas](../../output/retreat-kobold-legibility-20261205/encuadres.json) · [Mediciones](../../output/retreat-kobold-legibility-20261205/mediciones.json) · [Originales SHA-256](../../output/retreat-kobold-legibility-20261205/sha256.json).

La versión final se comprobó en la copia aislada y se integró en la fuente jugable del Retiro. `test_retreat_layout.gd` terminó con **152 PASS / 0 FAIL**. El validador del catálogo registró **590 definiciones, 0 errores y 40 avisos** de cuerpos heredados. Se comprobó que el ensamblador recoge los dos scripts en un destino separado. [Mapa](../../output/retreat-kobold-legibility-20261205/layout.log) · [Alcance integrado](../../output/retreat-kobold-legibility-20261205/scope-integrated.log) · [Ensamblado](../../output/retreat-kobold-legibility-20261205/table-build.log).

La revisión es de escritorio. La aceptación artística, el ensayo en proyector físico y un perfil de tiempo de GPU durante el recorrido quedan pendientes.
