# Dados de práctica, Atletismo y Acrobacias

Codex · 27/12/2026 · Candidata local, bloque 3 tras [la segunda revisión de cargas](20261227-codex-cargas-v9.md). Preparación en `tmp/cargas27`, pruebas aisladas y traslado comprobado a la copia local de Retiro, Pecio y Campamentos. Sin publicación ni sustitución de la mesa activa.

## Cambios y aceptación pendiente

| Prioridad e ID | Hallazgo y cambio | Propietario |
|---|---|---|
| P1 · D20 · VA-01, VA-17 | El dado cambiaba de malla al parar y en móvil se superponían dos giros. El mismo icosaedro orienta la cara natural hacia la cámara, rebota dos veces y conserva el resultado. Mía usa cobre con remaches, Mike azul y oro con estrellas y Trinity jade y marfil con hojas. Estilos propuestos, con variante neutra. | `loading/loading_d20_button.gd`, `loading/loading_coordinator.gd`, `apps/web/ui/skill-d20.ts`, componente web de transición y `loading/mobile.html` |
| P1 · Atletismo · VA-03, VA-14 | El ápice de Mía invadía el resultado. Se reservó espacio sobre el salto y se coordinaron carrera, impulso, parábola, caída y flexión de recepción. | `loading/loading_stage.gd` |
| P1 · Acrobacias · VA-10, VA-11 | La posición de los pies ignoraba el hundimiento de la cuerda. El error vertical calculado llegaba a 12,17 unidades. La cuerda y las botas ahora comparten curva. Se midieron 24 apoyos de los ciclos de equilibrio. La postura de reposo se adelantaba 11 fotogramas por personaje y ahora espera a la plataforma. | `loading/loading_stage.gd`, `loading/ground_contacts.json` |
| P2 · Desenlaces · VA-16 | El personaje se recupera en la repisa de salida tras un fallo individual. En el duelo se mantiene el ganador y la cuerda recupera la tensión. | Escena de carga de los tres mapas |

Se reutilizan los atlas y definiciones de los propios personajes. No hay dibujos ni recursos de terceros nuevos. Las coordenadas de suela de `ropeFeet` dependen del catálogo v9 y se deben volver a medir al modificar la escala o reordenar esos dibujos. El dado es el de práctica de las cargas. Se conserva la autoridad de la sesión, el modo de movimiento reducido y el flujo de dados físicos de la campaña.

## Evidencia local

- `output/dados27/index.html`, `sha256.json`, `dados.mp4` y `saltos.mp4`. Conservar `output/cargas28/jumps/{before,after}/` y `output/cargas28/dice/` junto al visor. La captura a 60 muestras por segundo es determinista. No es una medición de rendimiento de la mesa.
- 15 secuencias con 4194 pares a 960 × 540. Registro y análisis automático de cada fotograma, más revisión visual de momentos clave, apoyos y desenlaces. Ningún dibujo de salto permanece más de 8 muestras a 60 Hz. La separación calculada entre suela y curva durante la marcha individual da 0,00 a dos decimales. No mide la rasterización subpíxel. Se repitió la toma redimensionada de Mike. Las capturas del panel aislado incluyen 1280 × 720, 1366 × 768, 1920 × 1080 y 2560 × 1440.
- Godot 4.7.2, 355 comprobaciones sin ventana por mapa y 363 con render en la copia aislada de Retiro. Comprobados los tres coordinadores. Chrome con Playwright contra sesiones HTTP de prueba en localhost, las 20 caras de los tres estilos, movimiento reducido, doble tirada rechazada, reconexión y visor. TypeScript cliente y `git diff --check` acotado sin errores.
- `node scripts/export-godot-skill-die.mjs` regenera los tres `die.js`. El empaquetado aislado con `--scripts-only` incorpora también el HTML móvil. No se modifican los formularios para registrar dados físicos de la mesa.
- Mantenimiento A. Se conservaron las evidencias y cambios preexistentes. Pendientes la aceptación del usuario, teléfonos físicos, proyector y prueba con carga simultánea de un mapa.
