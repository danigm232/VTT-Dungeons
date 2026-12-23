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
