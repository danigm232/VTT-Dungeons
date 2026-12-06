# Marcha diagonal de los habitantes del Retiro

## Pesca de Tarak y Blepp · 06/12/2026

En el muelle, Tarak reutilizaba una pose genérica en los giros −30° y −15°. La cámara veía el cuerpo entre 120° y 135° respecto a su rumbo. Blepp tenía el mismo hueco a +15° y +30°, entre 46° y 61°. Se dibujaron cuatro poses de pesca al SO para Tarak y cuatro al SE para Blepp. La preparación, el lanzamiento, la espera y la recogida tienen, cada una, un punto propio de agarre. Godot elige el dibujo más cercano al giro, con histéresis y reinicio del selector al pasar de fase. El rumbo de la caña, el sedal y el flotador siguen en el sistema 3D del muelle.

La prueba Forward+ pasó 213 comprobaciones. En las 50 muestras del muelle se seleccionaron las dos vistas específicas de cada pescador. La prueba de las cuatro fases conserva el agarre de la caña en los cinco giros. Se repitió la captura de Blepp dentro del arco probado y pasó 113 comprobaciones. La regresión final pasó 265 comprobaciones sin ventana y volvió a registrar los contactos de las 24 rutinas.

El catálogo final pasó 70 definiciones con cero errores. Entre marcha, carga y pesca se produjeron 408 dibujos. Los WebP sin pérdida suman 26.746.116 bytes frente a 39.164.115 de los PNG equivalentes. El ahorro de 12.417.999 bytes (31,7 %) se mide sobre los derivados.

[Comparativas de marcha, carga y pesca](../../output/retreat-diagonal-walk/index.html) · [Prueba Forward+ de pesca](../../output/retreat-diagonal-walk/pesca-final/native.json) · [Regresión final](../../output/retreat-diagonal-walk/rutinas-final/headless.json)

## Marcha de los doce habitantes en la candidata

Runara, Tarak, Varnoth, Agga, Blepp, Frub, Kilnip, Laylee, Mumpo, Myla, Rix y Zark tienen ocho rumbos de marcha de ocho fases. Las 48 diagonales nuevas usan 46 ciclos dibujados y dos reflejos de Kilnip. Las vistas cardinales conservan sus recursos existentes. Las láminas agrupadas se separan a tamaño nativo y se conservan una sola vez. Se corrigieron los pasos altos de las vistas traseras de Tarak, Laylee, Mumpo y Zark. En Blepp NE se sustituyeron las fases 7 y 8 por dibujos del mismo ángulo con la escala ajustada al resto del ciclo.

El catálogo pasó 58 definiciones con cero errores. Godot 4.7.2 Forward+ pasó 516 comprobaciones con la escena de la rama. Se recorrieron los ocho octantes por habitante, se verificó la selección de los dibujos, los reflejos con su fase registrada y el barrido de cinco inclinaciones y giros. En Agga SO y NO, Rix SO y Zark SO, la fase más corta mide entre 263 y 267 píxeles al flexionar las piernas. Se revisó el detalle nativo y se admitió un mínimo local de 260 para esas vistas. Los fotogramas conservan los píxeles de origen.

Los 368 fotogramas WebP suman 22.030.498 bytes. Los PNG equivalentes ocuparían 32.281.394 bytes, una reducción de 10.250.896 bytes (31,8 %) en los derivados. Dos ciclos reflejados reutilizan 16 texturas sin copias adicionales de imagen. El porcentaje excluye los originales conservados y las copias de distribución.

[Manifiesto y huellas de los 46 ciclos](../../output/retreat-diagonal-walk/full-walk-manifest.json) · [Prueba Forward+ de los doce](../../output/retreat-diagonal-walk/todos-native/verificacion-forward-plus.log)

## Carga de Frub y Zark · 06/12/2026

Frub tiene marcha con caja de frente y de perfil E. Zark tiene marcha con saco de frente y de perfil O. Son cuatro secuencias de ocho dibujos a 6 FPS. Cada secuencia registra el agarre de ambas manos y reutiliza el objeto 3D de su rutina. El saco se sitúa 6 cm más cerca del cuerpo y el ajuste nominal de altura es de 4,5 cm antes del límite de apoyo. El levantamiento y la entrega siguen a cargo del sistema existente.

La candidata supera 600 comprobaciones con render Forward+, incluidas vista, cadencia, posición de los agarres y liberación de la caja y el saco. La regresión sin ventana pasó 261 comprobaciones y registró los contactos de las 24 rutinas. Una revisión adicional de cinco giros por cinco inclinaciones pasó 127 comprobaciones con 175 muestras de pesca, cantería, engranaje, carpintería, barrido y limpieza. Godot notificó una instancia de CanvasItem y dos de ObjectDB al cerrar esa sesión.

Los 32 WebP de carga ahorran 1.581.350 bytes frente al PNG sin pérdida equivalente. Marcha y carga suman 400 dibujos y un ahorro de 11.832.246 bytes (31,8 %) en derivados. Se conservaron las fuentes por huella y se comprobó el alcance del diff. La validación no mide rendimiento sostenido ni sustituye una prueba física en proyector.

[Comparativa del ajuste del saco](../../output/retreat-diagonal-walk/carga-ajustada/index.html) · [Prueba de marcha y carga](../../output/retreat-diagonal-walk/carga-ajustada/godot.log) · [Regresión de rutinas](../../output/retreat-diagonal-walk/regresion-final-rutinas/headless.json) · [Matriz de cámara](../../output/retreat-diagonal-walk/matriz-rutinas/headless.json)

## Corrección y cierre del piloto en copia aislada

Las guías por fotograma distinguen el pie derecho del izquierdo. Varnoth NE combina seis fotogramas de la nueva lámina con dos poses de otra lámina del mismo ángulo para reducir la elevación final de la rodilla. Las demás vistas del piloto se dibujaron como ciclos completos. En Kilnip, NO y SO reutilizan las mismas texturas que NE y SE. El desfase de cuatro fotogramas conserva el pie de apoyo cuando la cámara cambia a una vista reflejada.

Varnoth, Myla y Kilnip cubren los ocho rumbos en la copia del Retiro. Se añadieron diez ciclos dibujados de ocho fases, más los dos reflejos de Kilnip. Los 80 WebP sin pérdida suman 7.691.510 bytes, frente a 11.827.455 bytes de los PNG equivalentes. El ahorro de 4.135.945 bytes (35,0 %) corresponde a los derivados. Se conservan las láminas originales.

Godot Forward+ pasó 143 comprobaciones en la copia aislada, incluidas las ocho direcciones, selección al girar e inclinar la cámara, conservación de rumbo y fase, y reutilización del mismo recurso en las vistas reflejadas. Se revisó en pantalla una muestra noreste por PNJ con el suelo visible. La batería de rutinas pasó 226 comprobaciones y registró los 24 contactos. No se rehízo el arte de las rutinas en el piloto.

- [Comparativa en cámara y huellas](../../output/retreat-diagonal-walk/pilot-native/index.html)
- [Captura de Kilnip](../../output/retreat-diagonal-walk/pilot-completo/kilnip-ne-0.png) y [captura de Myla](../../output/retreat-diagonal-walk/pilot-completo/myla-ne-0.png)
- [Manifiesto de los diez ciclos](../../output/retreat-diagonal-walk/guided-pilot-manifest.json)

La producción de los nueve restantes parte de dos láminas por identidad, con dos vistas de 4 × 2 en cada lámina. Se divide a tamaño nativo y se revisa cada vista antes de extraerla. El flujo permite limpiar un mate alpha tenue o neutro conectado al borde y conserva la lámina original con huella.

## Inventario y piloto

| Habitantes | Marcha instalada | Diagonales pendientes |
|---|---|---|
| Myla y Varnoth | N, E, S y O dibujados | NE, SE, SO y NO dibujados. Conservar alas dañadas, prótesis derecha y ojo izquierdo. |
| Runara, Tarak, Agga, Blepp, Frub, Kilnip, Laylee, Mumpo, Rix y Zark | N, E y S dibujados. El Retiro obtiene O con el reflejo existente. | NE, SE, SO y NO. Kilnip es la muestra elegida para ensayar el reflejo diagonal. En los demás se conserva la lateralidad de los rasgos y accesorios del original hasta verificarla por vista. |

El inventario describe 38 ciclos cardinales dibujados y 48 huecos diagonales. Se generaron siete láminas de prueba al NE a partir de las referencias originales de Agga, Kilnip, Myla y Varnoth. Agga sirve de control adicional porque su bolsa con pergaminos tiene lado propio. Los originales, las huellas SHA-256 y su evaluación quedan en `output/retreat-diagonal-walk/pilot-manifest.json`. Las hojas de contacto componen el alfa sobre un fondo uniforme.

En la primera tentativa, los contactos de ambos pies no alternaban de forma continua. Se descartaron las siete láminas completas. Dos poses se recuperaron más adelante como parte del montaje de Varnoth NE documentado arriba.

## Extracción y almacenamiento

`scripts/prepare-retreat-diagonal-walk.py` consulta las definiciones y emite el inventario. Con `--resident`, `--direction` y `--sheet` produce una hoja de contacto por huella. `--extract-reviewed` prepara un borrador y delega el recorte, anclaje, verificación de fases y compresión al importador existente. Una segunda ejecución con la misma lámina y el borrador completo reutiliza los derivados.

En un directorio aislado, el ensayo de extracción del segundo NE de Agga pasó el control de ocho recortes distintos, márgenes y WebP sin pérdida. La segunda ejecución reutilizó los ocho archivos previos. Los derivados ocuparon 929.382 bytes frente a 1.415.292 de los PNG equivalentes, un ahorro de 485.910 bytes (34,3 %), excluyendo el original conservado. El ensayo solo mide la extracción de una muestra rechazada. Ahorro en la escena jugable y pruebas nuevas en Godot pendientes.

## Rutinas y vistas que requieren revisión

Clasificación inicial basada en los contactos y las matrices ya registradas para las veinticuatro actividades. C corresponde a utilería 3D separada, D a dibujos específicos y E a un puesto con un arco de cámara limitado.

| Rutina | Reutilización y deuda |
|---|---|
| Pesca de Tarak y Blepp | C/E para cañas, sedal, flotador y puesto. D en las vistas alcanzables fuera del perfil donde cambia el agarre. Revisar cada puesto antes de reflejar las manos. |
| Carga de Frub y Zark | B/C para depositar invirtiendo la secuencia de alzar y conservar caja o saco como objeto. D para los contactos frontales y por el lado opuesto del recorrido. |
| Cantería, engranaje y banco de Varnoth, Myla y Laylee | C/E en las estaciones existentes. D para vistas fuera del arco trasero donde se vea el contacto. Conservar prótesis, alas y puntos de agarre por fase. |
| Barrido de Rix y limpieza de Zark | C/E para escoba, paño y superficies. D únicamente en los giros donde se pierde el contacto al salir del arco probado. |
| Las demás actividades de los doce habitantes | B/E donde una pose o gesto existente conserva el rumbo y el apoyo. La lectura y la meditación de Runara ya tienen selecciones por ángulo, y el reposo de Kilnip reutiliza su soporte. Verificar los casos restantes con cámara antes de autorizar reflejos (A) o encargar más ciclos. |

Referencia de las poses y contactos ya probados: [Rutinas características del Retiro](RETIRO_RUTINAS_CARACTERISTICAS_20261125.md).
