# Marcha diagonal de los habitantes del Retiro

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

En la primera tentativa, los contactos de ambos pies no alternaban de forma continua. Se descartaron sus 56 poses para el catálogo. Dos poses se recuperaron más adelante como parte del montaje de Varnoth NE documentado arriba.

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
