# Relleno de luz para Tarak y Runara

Primera muestra del 05/12/2026 en la escena nativa del Retiro. Se priorizaron los habitantes que no son kobolds. Tarak recupera la silueta detrás del fogón con un relleno suave. Runara recibe un relleno más tenue delante de la celda de A1. [Comparativas](../../output/retreat-resident-fill-20261205/index.html) · [Auditoría de partida](RETIRO_SPRITE_LEGIBILITY_20261205.md).

## Alcance e implementación

| Objeto | Ubicación y propietaria | Valor anterior | Candidata |
| --- | --- | --- | --- |
| `ResidentActorFill/A3Kitchen` | `scenes/main.tscn`, cocina A3 | Iluminación ambiental y focos del escenario | `OmniLight3D` en `(117.3, 19.65, 54.15)` con energía `1.5`, alcance `5.2 m`, atenuación `1.65` y color `(0.94, 0.96, 1.0)`. |
| `ResidentActorFill/A1Cloister` | `scenes/main.tscn`, acceso a la celda en A1 | Iluminación ambiental y focos del escenario | `OmniLight3D` en `(100.5, 10.8, 95.30)` con energía `0.65`, alcance `4.5 m`, atenuación `1.55` y color `(0.96, 0.94, 1.0)`. |
| `Sprite3D` de `tarak` y `runara` | `scripts/main_controller.gd`, instanciación de residentes | Máscara visual de escena `1` | Se añade el bit de la capa 20 al entrar en escena. Ambos rellenos iluminan esa capa. La máscara base sigue dando entrada a la luz normal. |

El relleno usa dos luces locales con energía indirecta, volumétrica y especular a cero. Las dos conservan desactivada la proyección de sombras. Los sprites siguen usando sus fotogramas, pivotes, alturas, materiales y sombras de contacto actuales. El ajuste aplica VA-02/10–12 y REF-01. [Escena propietaria](../../prototypes/godot-retiro/scenes/main.tscn) · [Asignación de capa](../../prototypes/godot-retiro/scripts/main_controller.gd).

La prueba inicial añadió un tercer foco a Varnoth en la biblioteca. Su separación de luma pasó de **42,1 a 43,1** frente al fondo. La mejora fue pequeña frente a las líneas del estante y el marco de piedra. El foco de A4 se descartó y Varnoth queda como control en la muestra final.

## Comprobación

Se instanció `scenes/main.tscn` en Godot 4.7.2 Forward+, D3D12, 1280 × 720, con la cámara y la pose fijas dentro de cada par. El follaje y el fuego siguen su animación entre fotogramas. La luma indica la diferencia mediana en los píxeles internos de muestra respecto al mismo fondo con el sprite oculto. [Cámaras y puestos](../../output/retreat-resident-fill-20261205/encuadres.json) · [Mediciones](../../output/retreat-resident-fill-20261205/mediciones.json) · [Capturas SHA-256](../../output/retreat-resident-fill-20261205/sha256.json).

| Encuadre | Antes | Después |
| --- | ---: | ---: |
| Tarak en el fogón de A3, cámara a 23 m | 19,0 | 66,4 |
| Tarak en A3, cámara a 26 m y giro de 15° | 22,4 | 38,2 |
| Runara en A1, noche | 41,0 | 43,1 |
| Runara en A1, día | 55,2 | 66,2 |

- Comprobación de máscara, pose y posición al instanciar los doce habitantes y en los seis pares. Tarak y Runara conservan su iluminación ambiental. Se verificó la máscara base de héroes y kobolds.
- `test_retreat_layout.gd` con los dos focos finales, **152 PASS / 0 FAIL**. `test_retreat_residents.gd` obtuvo **202 PASS / 8 FAIL** tanto en el punto de partida como en la primera prueba de relleno. Las ocho aserciones se refieren a alturas de kobolds fijadas por las rutinas frente a la altura de catálogo. [Render](../../output/retreat-resident-fill-20261205/render.log) · [Pruebas de mapa](../../output/retreat-resident-fill-20261205/layout.log) · [Suite de residentes en el punto de partida](../../output/retreat-resident-fill-20261205/residents-baseline.log) · [Suite en la primera prueba](../../output/retreat-resident-fill-20261205/residents-trial.log).
- Validación visual local completada y copia de los dos archivos verificados a la fuente jugable del Retiro. La aceptación artística y la prueba en proyector físico siguen pendientes. El coste en fotogramas de mesa queda por medir.
