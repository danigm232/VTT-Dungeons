# Runara cambia de forma en el Retiro · 03/12/2026

La Runara residente pasa de humana a dragón y vuelve a humana con su misma identidad. En **DM → Mesa → Rutinas del Retiro**, el botón cambia según la forma y se desactiva mientras transcurre la animación. Jugador y proyector comparten la escena y carecen del control. La revelación narrativa A5 conserva sus propios controles.

## Sprites y efectos

- 14 poses distintas por secuencia, con 24 intermedias nuevas y dos extremos tomados de los reposos originales del proyecto.
- Vista sureste. La ida baja hacia las cuatro patas y desarrolla hocico, garras, cola, alas y escamas. La vuelta pliega las alas, recoge la cola y recupera el hábito, el apoyo humano y la postura erguida a través de otros dibujos.
- Los recortes RGBA conservan los píxeles de los originales. Las intermedias miden entre 347 y 543 px de alto. El anclaje de apoyo y la escala se calibran por pose, con los reposos en torno a 1,65 m y 4 m. Godot crea mipmaps a partir de las texturas nativas.
- En la ida se expanden círculos de luz y parten chispas de bronce. En la vuelta, los círculos se cierran y las chispas se recogen. La opción de efectos reducidos atenúa el conjunto.
- La forma dracónica queda en reposo en el lugar y la forma humana recupera sus rutinas. El destino del cambio se recuerda durante los viajes en la sesión.

Los atlas originales, la referencia intermedia, los prompts y los hashes constan en el [manifiesto de procedencia](../../campaigns/stormwreck-isle/public/art/characters/runara-transformation-v1/provenance.json). El [alcance de animación](../../prototypes/godot-retiro/characters/scopes/runara-transformation.json) define la duración, la escala y el punto de apoyo de cada pose. La Mesa unificada incorpora estos recursos al preparar el proyecto.

## Verificación

El validador de personajes aceptó las 550 definiciones, incluidas las dos de Runara, con 0 errores. Godot 4.7.2 verificó 175 comprobaciones en la escena nativa del Retiro. Se probó el botón real del DM, el permiso de función, las 14 texturas por sentido, el contacto al suelo, el reposo final, la identidad y la limpieza de los efectos. La captura Forward+ con D3D12 permitió revisar ambos sentidos en el mismo lugar y encuadre. Pendiente de aceptación artística en mesa.
