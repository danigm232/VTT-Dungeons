# Dungeons Sprite Studio · Trinity de perfil izquierdo

**12/12/2026. Candidata aislada de producción.** Construida, ejecutada en Godot 4.7.2 Compatibility y revisada visualmente en una muestra. La aceptación artística y el ensayo de importación en una escena jugable están pendientes.

## Inventario y procedencia

La búsqueda de reutilización empleó `character-pipeline.mjs reuse` y el inventario existente. `prototypes/godot-sprite-studio/audit.mjs` recorrió 2.410 rutas versionadas por alias, atlas y definiciones. Obtuvo 707 contenidos distintos por SHA-256, 613 grupos de copias idénticas, 76 fichas de animación y cuatro atlas compartidos. El inventario registra dirección, perspectiva, acción, resolución y fotograma donde existe un registro. La revisión de calidad y anatomía se hizo en las ocho poses de marcha `w`. Los candidatos restantes conservan su indicación de revisión individual pendiente.

| Recurso | Procedencia y operación |
| --- | --- |
| Marcha A y correcciones C | Ocho poses de `campaigns/stormwreck-isle/public/art/player-walks-v2/trinity-w-walk-v2.png`, SHA-256 `4e53ef7b669a3d0ba56380b3ebfa323ad4a9ed69976b5880589c2eebb7d8db91`. Mismos rectángulos, umbral de recorte, anclaje horizontal y apoyo inferior de `TRINITY_WALK_V2`. Cuatro poses correctivas se insertan sin remuestreo. |
| Biblioteca de recortes | Pose 5 para 17 piezas y pose 6 para una variante de mano. Derivación mediante máscaras poligonales sobre RGBA. `biblioteca.json` registra origen del recorte, polígono, articulación, índice de pose, ángulo local, profundidad y huella de origen. |
| Referencias adicionales del visor | Carrera y daga de los atlas compartidos, reposo oeste de Retiro, asiento oeste y secuencias oeste de boga y puerta de Stormwreck. Los manifiestos de esas exportaciones conservan la procedencia. La comparación de esas fuentes usa su escala declarada y el pivote de su ficha. |

Los recortes usan arte del repositorio. La implementación usa nodos nativos `Skeleton2D`, `Bone2D`, `Polygon2D` y `SubViewport`; el informe reutiliza `scripts/lib/visual-comparison.mjs`. La proyección del taller usa el renderizador 2D Compatibility. La lectura del `SubViewport` se convierte de alfa premultiplicado a alfa recto para PNG. Los fotogramas originales se copian directamente. [Bone2D](https://docs.godotengine.org/en/4.5/classes/class_bone2d.html) · [Alfa del SubViewport](https://github.com/godotengine/godot/issues/99715)

## Comparación de marcha

| Criterio | A · Dibujada | B · Esqueleto | C · Híbrida |
| --- | --- | --- | --- |
| Identidad, proporciones y silueta | Referencia del personaje y sombras pintadas. | Cabeza y ropa reconocibles. Longitudes constantes, con cortes y solapes visibles en las uniones. | Las poses correctivas recuperan la silueta original. Las intermedias conservan imperfecciones de B. |
| Naturalidad y fluidez | Las ocho fases conservan la intención del dibujo. | El muestreo es continuo. La profundidad fija y la rotación rígida hacen visibles algunas costuras. | Cuatro correcciones exactas en 16 muestras. Hay saltos visibles de textura y contorno al entrar y salir de las correcciones. |
| Textura, iluminación y efecto de papel | Textura y luz continuas dentro de cada pose. | El material es el del original. Se aprecian costuras y zonas ocultas incompletas en mangas, caderas y faldones. | El faldón tiene desplazamiento acotado y la mano cambia de variante. Las sombras de contacto entre recortes siguen pendientes. |
| Suelo | Fila final de los 16 registros en 474. | Fila final del alfa significativo en 472 en las 16 muestras. La marcha calcula el apoyo a dos segmentos. | 474 en las cuatro correcciones y 472 en la interpolación. Esta medida vertical no acredita ausencia de deslizamiento en el mundo del juego. |
| Formato | PNG RGBA. | PNG RGBA con las mismas dimensiones y pivote. | PNG RGBA con las mismas dimensiones y pivote. Los tres se pueden revisar con idéntico encuadre. |

**Decisión artística**. Mantener A como referencia de producción. B permite diagnosticar proporciones y movimiento. C demuestra el mecanismo de corrección y sigue en revisión artística.

## Pruebas y auditoría de producción

- Godot 4.7.2, OpenGL Compatibility, NVIDIA MX350. Captura nativa del taller y comparación de las tres marchas de 16 muestras, con superposiciones de las fases 2 y 8.
- `verify.gd` completó 4.464 comprobaciones con cero errores. Verificó 16 huesos, rotación y escala en todas las fases de las 15 acciones, longitudes de segmentos, alfa recto, igualdad RGBA entre celdas y PNG individuales y correspondencia exacta de las poses correctivas con A. En la tanda calculada se preservó el margen del lienzo. Los contactos al borde en A y en las cuatro poses correctivas proceden del registro nativo.
- La validación estructural de `character-pipeline.mjs` se ejecutó en memoria sobre el catálogo general de Dungeons. Resultado válido, cero errores y 40 advertencias preexistentes en el catálogo. Se mantuvo la candidata fuera de la importación y promoción del juego.
- 15 animaciones de prueba, 204 celdas híbridas y 32 celdas de comparación. Se produjeron 17 láminas, 48 PNG individuales de marcha y 18 PNG de biblioteca. Se reutilizaron ocho fotogramas de marcha, cuatro como correctivos y dos como fuentes de piezas. Las otras referencias del visor contienen 34 fotogramas. Se generaron cero imágenes fuente con IA. Los PNG exportados son derivados de esas fuentes.
- La ejecución completa de la demostración en el worktree duró 27,05 s, desde el lanzamiento de Godot hasta su salida. El tiempo total de producción artística y el ahorro frente al flujo anterior quedan sin medir. Las 204 celdas son muestras de la candidata, con distinta calidad por acción.
- Mantenimiento del bloque. Se revisaron las rutas del diff, la separación de catálogos y movimientos, la ausencia de nuevos activos fuente duplicados y la propiedad de las salidas. Las pruebas leen originales y escriben únicamente la biblioteca y los artefactos en la carpeta elegida.

## Recursos pendientes agrupados

El inventario provisional agrupa 13 necesidades de arte corporal: torso bajo, pelvis, brazo lejano, antebrazo lejano, muslo lejano, pantorrilla lejana, pelo separado, faldón trasero, suela apoyada, suela levantada, tobillo flexionado, mano abierta y mano de agarre. La revisión de nuevas máscaras determinará cuáles requieren dibujos adicionales.

| Prioridad | Recursos que requiere el prototipo |
| --- | --- |
| P1 · Anatomía y oclusión | Plano limpio de perfil izquierdo del torso bajo, pelvis y lado lejano de brazos y piernas, con las capas de ropa superpuestas por separado. Separar cabeza y pelo posterior. Mantener el cuello de borreguito que ya se puede recortar. |
| P1 · Apoyos, capa y faldón | Suela apoyada y levantada, tobillo flexionado con caña intacta, faldón trasero aislado y transición de asiento sin oclusiones. Afinar las máscaras de muslo y rodilla. |
| P1 · Manos y utilería | Mano abierta para saludo y manos de agarre por pose. Coordinar con libro, alimento, recipiente, daga, caña, pomo y remo como objetos separados, priorizando los existentes. Las acciones correspondientes prueban el movimiento corporal y el anclaje genérico de la mano. |
| P2 · Temporización | Corregir las transiciones hacia y desde poses originales, y validar contactos con asiento y utilería usando capturas consecutivas. Probar eventuales sustituciones en el inspector central cuando se apruebe una secuencia. |

Los archivos del taller, los movimientos y la biblioteca corporal se versionan por separado. Una ampliación de perspectiva o de reparto requiere su propio perfil de anclajes y revisión visual.
