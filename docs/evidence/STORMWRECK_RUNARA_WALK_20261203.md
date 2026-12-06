# Stormwreck · marcha de Runara en forma dracónica

Primera tanda de locomoción terrestre de `sw-runara-dragon`. Se producen ocho fases a 8 fps por cada vista, sureste y noroeste. Las láminas se derivan de la imagen de Runara y su reposo sureste registrados en `characters/base-v1`. El ciclo noroeste es un dibujo dorsal propio. En esa lámina se elevó la punta de la cola por encima de las garras apoyadas para que la silueta no atraviese el plano de suelo.

| ID | Altura visible de la silueta original | Calibración del reposo | SHA-256 de la lámina |
| --- | ---: | ---: | --- |
| `sw-runara-dragon-walk-se` | 291–293 px | 294 px | `be6c79f39a90d3c5fe67ca8b02fb17884dedc327b83ef05c6ed4bf2fd4fba65f` |
| `sw-runara-dragon-walk-nw` | 349–362 px | 360 px | `d928fa0b3a3670c7793fbecf53fb02ff8a2135243790d271960dd35a06640b47` |

Los originales, los prompts de ImageGen, los recortes y sus referencias quedan registrados por cada definición en `prototypes/godot-shared/characters/definitions/animations/`. El recortador de Stormwreck admite `production.tightCanvas` para usar el dibujo completo y un margen de cuatro píxeles. La conversión a WebP conserva los píxeles RGBA y las coordenadas del pivote, con la escala fija durante cada ciclo. Criterios VA-03/10/14 y REF-01, con la identidad original del proyecto como referencia directa.

## Auditoría de nitidez al escalar

El cargador del Retiro reducía el lienzo de marcha a 192 px y el de reposo a 224 px en carga directa. La opción `preserveNativeResolution` conserva la resolución de los 24 dibujos de Runara. El cargador sigue preparando mipmaps y usa el mismo pivote y la misma escala de mundo. La precarga y la carga directa de reposo respetan la opción.

| Ciclo | Altura visible anterior en Godot | Altura visible con la corrección |
| --- | ---: | ---: |
| Reposo | 205–212 px | 328–337 px |
| Marcha sureste | 186–187 px | 291–293 px |
| Marcha noroeste | 187–188 px | 349–362 px |

El alcance `runara-marcha` se importó como candidata para inspección, revisión `c3a4746a3e4ae7086bbf61c5bf8d4b58159f43c6dfbcae0128c3436c5e04b2f4`. El validador completo comprobó 542 definiciones con cero errores. Godot 4.7.2 pasó 167/167 comprobaciones tanto en Forward+ (D3D12) como en compatibilidad (OpenGL). Se comprobó la igualdad del alfa y del RGB con alfa ≥ 128, el apoyo, el bucle, el retorno a reposo y la escala de mundo a tres niveles de zoom. [Forward+](../../output/runara-marcha-20261203/native-proof.json), [comparación de referencia con reducción](../../output/runara-marcha-20261203/native-reduced.json) y [visor de las fases](../../output/runara-marcha-20261203/index.html).

Mantenimiento de nivel A. Se conservaron las láminas originales y se revisó el diff del recortador y del cargador. El alcance se revisó en el Taller. La primera tanda dejó pendientes seis rumbos, la revisión en partida y la aceptación del usuario.

## Marcha en ocho rumbos

La ampliación añade tres láminas de ocho fases generadas con ImageGen a partir del sprite original de Runara. El este es un perfil, el norte la espalda y el sur la vista frontal. Los rumbos noreste, suroeste y oeste reutilizan sus vistas bilaterales mediante el reflejo nativo del catálogo. El resultado tiene 40 fotogramas fuente y 64 posiciones reproducibles a 8 fps en el Taller del Retiro.

| Rumbo | Fuente | Altura visible en la textura de Godot |
| --- | --- | ---: |
| N | `sw-runara-dragon-walk-n` | 402–409 px |
| NE | Reflejo de `sw-runara-dragon-walk-nw` | 349–362 px |
| E | `sw-runara-dragon-walk-e` | 317–319 px |
| SE | `sw-runara-dragon-walk-se` | 291–293 px |
| S | `sw-runara-dragon-walk-s` | 409–420 px |
| SW | Reflejo de `sw-runara-dragon-walk-se` | 291–293 px |
| O | Reflejo de `sw-runara-dragon-walk-e` | 317–319 px |
| NO | `sw-runara-dragon-walk-nw` | 349–362 px |

Las definiciones identifican las láminas, los prompts y los informes de recorte. Este y sur pasaron una edición de transparencia con ImageGen. Se limpiaron los restos de alfa inferior a 24/255 al extraer cada lámina y se comprobó la igualdad RGBA al guardar los WebP. Cada fotograma registra el pivote en la línea de las garras apoyadas. La altura media de la silueta por rumbo queda entre 3,96 y 3,99 m en coordenadas de Godot. El promedio del reposo es 3,97 m. El plano de las garras se conserva al girar y al cambiar el zoom. Criterios VA-03, VA-10 y VA-14.

**P2 resuelto en el Taller.** El selector de los personajes con fotogramas individuales ofrecía solamente el rumbo base del reposo. Ahora ofrece los rumbos registrados para la acción elegida. El alcance `runara-marcha` se carga por la entrada normal del Taller del Retiro. Estado local de inspección en la revisión `a076653bbcddb8e2210172b906d903947794bdc28964ce92da9647d743bb7de7`.

Godot 4.7.2 Forward+ pasó 737/737 comprobaciones. Se verificaron los ocho ciclos, la igualdad de resolución y alfa, el RGB con alfa ≥ 128, los apoyos, el retorno a reposo y las capturas a tres distancias. El giro de cámara recorrió los ocho rumbos conservando el índice y el tiempo del paso. El catálogo completo validó 548 definiciones con cero errores. Pasó también la prueba de regresión del Taller con Mike, Anteros y la vaca. [Visor de las ocho vistas](../../output/runara-marcha-20261203/ocho-rumbos/index.html) · [Prueba nativa](../../output/runara-marcha-20261203/ocho-rumbos/native-proof.json).

Mantenimiento de nivel A. Se revisó el diff y se comprobó que las imágenes reflejadas reutilizan archivos fuente. Pendientes la revisión en una partida y la aceptación del usuario.
