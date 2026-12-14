# Descanso de personajes en Godot

Rama `codex/descanso-20261214` · base `89abe9bc` · mantenimiento A, bloque 1.

## Alcance

Campamentos y Retiro. Se conservan las definiciones modulares, los fotogramas, las transiciones y la lógica que permite tumbarse. El complemento de cada definición se documenta en [el manifiesto de vistas](../../evidence/REST_VIEWS_20261214.json). Contiene las fuentes por hash, rectángulos de recorte, identificadores y la ruta de cada atlas. El original de las vistas adicionales se conserva en el paquete de fuentes de la entrega. No hay cambios en inventario ni equipamiento.

La cámara selecciona el ángulo según el eje de la cama, con un margen de cuatro grados para evitar saltos al oscilar sobre un límite. Los laterales opuestos se reflejan. El torso visible usa ilustraciones por ángulo, con un borde curvo en cabecera. La manta conserva la malla, los colores y las dimensiones del personaje y añade un doblez interior, costuras y respiración continua con desfase. Los recursos se cargan al tumbarse y se comparten por personaje. Se conserva la malla anterior para poses sin vistas.

## Verificación y límites

Validación de personajes sin errores bloqueantes. Permanecen advertencias del catálogo sobre personajes aplanados y anclajes antiguos. Inspección en las escenas nativas de Godot 4.7.2 Forward+ con cámara de prueba, sin modificar partidas ni la mesa activa. Comprobar lateral bajo, lateral alto, diagonales, ambos extremos y cenital. Verificar que al levantarse desaparecen torso y manta. Kilnip conserva una variante despierta. Runara queda fuera del descanso automático por diseño. Su petate de invitado no aparece en la escena probada, por lo que la prueba manual usa una cama libre.

Las vistas son discretas. Los cambios de perspectiva no constituyen una animación de giro esquelética. Pendiente de comprobación en la próxima compilación de la mesa unificada. Para revertir, retirar solo el cambio de esta tarea sin alterar las animaciones originales.
