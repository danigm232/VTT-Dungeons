# Marcha de Trinity y natación de los tres jugadores

14 de diciembre de 2026 · revisión de movimiento · mantenimiento A, bloque 2.

## Alcance

Se revisaron las ocho direcciones de marcha de Trinity y las ocho de natación de Trinity, Mike y Mía en Retiro, Pecio y Campamentos. Cada ciclo tiene ocho posiciones. Las ilustraciones y los archivos originales de personajes se conservan.

La marcha de Trinity utiliza 56 dibujos fuente y 64 posiciones reproducibles. La vista este refleja la oeste. El reflejo se desfasa medio ciclo para alternar el pie adelantado. Se iguala la marcha a la cadencia de 12 fps del resto del grupo. La carrera mantiene su propia velocidad.

En natación se mantiene el ciclo a 9 fps. Cada vista tiene una línea de agua de referencia medida con una estatura de 90 píxeles. La corrección coloca los hombros respecto a la profundidad superficial del mapa y conserva el movimiento vertical dibujado dentro de la brazada. Solo cambia la presentación. El contacto con el suelo se oculta durante la natación y la inmersión.

Mía conservaba equipo visible en seis rumbos y lo perdía en oeste y suroeste. El controlador emplea las vistas reflejadas de este y sureste en esos dos rumbos cuando está disponible el ciclo modular correspondiente. Las manos y los detalles asimétricos también se reflejan. Quedan disponibles los 64 originales de Mía y se reproducen 48 dibujos distintos en 64 posiciones.

## Alcance de las pruebas

El control de Godot 4.7.2 recorre las secuencias del controlador de cada mapa, selecciona las texturas con sus reflejos y aplica las posiciones y escalas. Comprueba longitud, repetición y cadencia de los 32 ciclos por mapa. Las hojas de revisión muestran la línea teórica en agua profunda y en calma. Queda pendiente la observación con oleaje y cámara de mesa en una partida. El visor de revisión usa los resultados del Retiro, con las estaturas igualadas para comparar los movimientos.
