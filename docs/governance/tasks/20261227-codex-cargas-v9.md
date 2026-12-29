# CARGAS-20261227 · Segunda revisión de personajes y desenlaces

Codex · 27/12/2026 · Candidata local para revisión. Continúa [la primera revisión](20261227-codex-cargas.md). Trabajo aislado en `tmp/cargas27` y `output/cargas28`, trasladado a `feat/godot-camps-redesign`. Sin publicación ni actualización de la mesa activa.

## Alcance e identidad

Las tres copias de `prototypes/godot-{retiro,pecio,campamentos}/loading/` conservan las diferencias locales de Review y del poste. Los propietarios son `loading_stage.gd`, `catalog.json`, `ground_contacts.json`, `review_loading_frames.gd` y `test_loading.gd`. Se mantiene el soporte local `acrobatics-post.res` de Retiro. No regenerar el catálogo con las herramientas históricas v6/v7.

| ID | Observación de partida | Candidata y comprobación |
|---|---|---|
| VA-01, VA-03 · mia | El paso cambiaba la longitud aparente de las piernas y el salto perdía el escudo | Marcha, sigilo, carrera, equilibrio, salto y esporas. 143 dibujos de catálogo frente a su original |
| VA-01, VA-03 · maria (Trinity) | Cabeza más grande, botas acortadas, tres poses repetidas bajo el sombrero | 151 dibujos. Marcha, sigilo, carrera, equilibrio, salto, esporas, disfraz, lectura, paciente y viajero. Dos ciclos distintos bajo el sombrero |
| VA-01, VA-03 · mike | El libro, las orejas y el faldón variaban con la postura | 148 dibujos. Se mantienen los ciclos v8 y se añaden equilibrio y sigilo. Caída propia en lugar del salto |
| VA-10, VA-11 · horse | El hocico no se detenía en la mano | Ocho poses, pasto, apoyos bajo los cascos, contacto según personaje, un golpe y retirada |
| VA-12, VA-13 · cloister | Fondo verde y poca profundidad | Arcos, faroles y costa en `art/cloister.png`, fundido con piedra y abismo originales. Escena de referencia en el visor |
| VA-14, VA-16 · desenlaces | Vacío tras caer, cartel y guardia muy próximos, resultado fugaz | Retorno a la plataforma individual, ganador sobre la cuerda en duelo, separación de siluetas y resultado persistente |
| VA-17, VA-18 · atlas | Once texturas de personajes v8 | Ocho `art/cast-v9-*.webp` sin pérdida, sombras y bruma con gradiente. Cadencia de redibujado según fase |

Referencias directas de la campaña en `campaigns/stormwreck-isle/public/art/characters/base-v1/{mia,maria,mike}/idle-01.png`, `apps/web/ui/art/skill-horse-v3.webp` y placas originales del suelo. Derivados propios con OpenAI ImageGen y Godot 4.7.2, sin activos comerciales nuevos. Originales en `motion-detail-v1/originals/`, 21 definiciones `sw-*-loading-*-v9.json` y `characters/horse.json` en `prototypes/godot-shared/characters/definitions/`. Referencia, método y huella en cada definición. 168 dibujos producidos, 164 usados. Cuatro variantes del disfraz quedan como fuente. Atlas anteriores conservados. Las parejas y el caballo son imágenes de una pieza sin equipo modular. La aceptación artística y física corresponde al usuario.

## Evidencia local y mantenimiento A · bloque 2

- P1 · Identidad en movimiento. `output/cargas28/index.html` compara las referencias con las 193 selecciones utilizadas, incluidas 116 poses fijas. Los ciclos tienen 8–12 fps nominales. Gestos, saltos y esperas siguen la acción. Se conservan dibujos anteriores, entre ellos las parejas de Mía y Mike y el apretón de manos. La perspectiva y el cambio de equipo visible todavía pueden variar.
- En el visor hay 108 pares a 12 s con la misma lechuza, posición, resolución y tirada. Huellas en `sha256.json`. Vídeo de 1656 imágenes del inspector, 69 s a 24 fps con los dos duelos y las caídas. Chrome mediante Playwright verificó selectores, carga de imágenes, teclado, cambio de versión y ampliación.
- Godot 4.7.2 en proyectos de prueba aislados. 296 comprobaciones sin ventana por mapa y 304 gráficas de Retiro, sin fallos. Validación de personajes con cero errores y 41 avisos de cuerpos planos. Empaquetado de prueba con la ruta de destino aislada de `scripts/build-godot-table.mjs --scripts-only`, tres catálogos y 27 texturas importadas. Se revisó el diff acotado y se preservaron las modificaciones ajenas.
- P2 · Medición consecutiva en `output/cargas27/pair.txt` y `output/cargas28/pair.txt`. MX350 Forward+, 1280 × 720, sin VSync, 1080 muestras por versión desde redibujado hasta fin de dibujo. Mediana 2,556 → 2,090 ms, p95 4,354 → 3,683 ms. Última muestra de 35 → 19 llamadas, 240506880 → 195944448 bytes de vídeo y 69241085 → 69354994 bytes estáticos de Godot. Falta medir durante la carga real de un mapa y en proyector.
