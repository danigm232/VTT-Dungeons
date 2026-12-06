# Despegue de Runara en el Retiro

**DM → Mesa → Rutinas del Retiro → Despegar con Runara.** El control está disponible en forma dracónica. La secuencia sureste tiene 13 poses distintas, la primera del reposo registrado y 12 dibujos nuevos. El aumento de altura se aplica en Godot. Las alas pueden crecer dentro del encuadre sin que la altura de su punta dicte la escala de todo el dibujo.

El efecto reutilizable recibe el suelo, la envergadura y la configuración de efectos reducidos. Hay una ráfaga al soltar las garras y otra, mayor, con el primer golpe de alas. El suelo conserva el origen de las partículas durante el ascenso. El Retiro reutiliza la detección de piedra, arena, madera y agua de los pasos. La tierra, la hierba y las hojas se pueden declarar con el metadato `takeoff_surface` del colisionador. Agua y madera no generan polvo por defecto.

En la primera revisión el plano terminaba en una pose aérea fija. La ampliación enlaza con el [vuelo sostenido en ocho rumbos](STORMWRECK_RUNARA_FLIGHT_20261204.md). El DM puede reponer a Runara en el suelo desde el mismo control. El clip de aterrizaje queda pendiente.

La prueba sin pantalla en Godot registró 26 comprobaciones sin fallos, incluidas las 13 poses servidas por el bucle de física. La prueba gráfica Forward+ registró 25 comprobaciones sin fallos. La captura del primer impulso muestra la separación de las garras y la ráfaga sobre el pavimento del Retiro.

[Originales, referencia, prompts y hashes](../../campaigns/stormwreck-isle/public/art/characters/runara-takeoff-v1/provenance.json).
