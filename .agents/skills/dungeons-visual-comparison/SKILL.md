---
name: dungeons-visual-comparison
description: >-
  Genera y valida informes comparativos interactivos Antes/Después con superposición al clic
  (mismo encuadre, cámara, resolución y SHA-256) para cambios visuales de Dungeons. Úsala
  siempre que entregues capturas comparativas de mapas, sprites, animaciones o UI.
---

# Dungeons — Comparativas Visuales Antes/Después

## Objetivo

Producir comparativas visuales verificables y reproducibles que permitan revisar cambios en
el mismo rectángulo exacto mediante clic/toque y teclado, conservando trazabilidad SHA-256.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§4)
- [scripts/lib/visual-comparison.mjs](../../../scripts/lib/visual-comparison.mjs)
- [docs/design/VISUAL_ART_DIRECTION.md](../../../docs/design/VISUAL_ART_DIRECTION.md)

## Herramientas recomendadas

- `scripts/lib/visual-comparison.mjs` (componente interactivo reutilizable).
- **Godot 4.7.2 Forward+** para capturar exactamente la misma cámara, resolución y estado.
- **Playwright MCP** para verificar que el HTML generado carga sin errores, sin enlaces rotos y responde al clic/teclado.
- **FFmpeg 9.1** para comparar clips cortos o extraer fotogramas coincidentes.

## Procedimiento

1. **Capturar línea base (`Antes`)** antes de editar, fijando: resolución, posición/rotación/FOV de cámara, hora del día, clima, marea y posición de actores.
2. **Aplicar cambio** dentro del alcance autorizado.
3. **Capturar `Después`** con los mismos parámetros exactos.
4. **Registrar hashes SHA-256** de las imágenes originales (`Get-FileHash -Algorithm SHA256` o Node `crypto`).
5. **Generar informe interactivo** reutilizando [scripts/lib/visual-comparison.mjs](../../../scripts/lib/visual-comparison.mjs):
   - Al pulsar o tocar la imagen `Antes`, superponer `Después` en el mismo rectángulo exacto.
   - Otro clic devuelve a `Antes` conservando encuadre, zoom y desplazamiento.
   - Incluir etiqueta visible (`Antes` / `Después`), soporte de teclado y ampliación para inspeccionar detalles.
6. **Checklist de regresión visual (obligatorio en cada par `Antes / Después`):**
   - **Capturas reproducibles:** misma resolución, cámara exacta (`global_position`, `rotation`, `fov`/`size`, `projection` o `offset`/`zoom` en 2D), hora, clima, marea y animaciones en pausa/fase equivalente.
   - **Objetos desaparecidos o desplazados:** comprobar que no faltan muros, pilares, escaleras, puertas, vegetación, props ni apoyos físicos presentes en `Antes`.
   - **Problemas de sprites:** verificar escala, pivote/contacto con el suelo (sin flotar ni hundirse), recorte alfa, billboard/orden Z y legibilidad de silueta frente al fondo.
   - **Iluminación y color:** detectar sobreexposición, negros aplastados, sombras perdidas/desplazadas, tintes no deseados o cambios accidentales en la temperatura horaria.
   - **Validación del cambio:** confirmar que la mejora pedida se ve con claridad y no introduce regresiones **P0/P1**; en cambios con posible impacto GPU, anotar también el delta de rendimiento (`dungeons-performance`).
7. **Verificar HTML:** comprobar `0` enlaces rotos y probar interacción en navegador (Playwright MCP o Chrome DevTools).

## Restricciones

- Nunca presentar encuadres distintos, resoluciones distintas o arte conceptual como una comparación exacta.
- Guardar informes pesados en `output/` (ignorado por Git), nunca subir capturas temporales ni `.playwright-mcp/`.
- Distinguir claramente entre captura verificada técnicamente, revisada visualmente y aceptada por el usuario.

## Pruebas y criterios de aceptación

- Hashes SHA-256 registrados para cada par `Antes` / `Después`.
- Alternancia clic/toque/teclado funcionando en el mismo rectángulo sin desplazamiento.
- `0` errores de consola y `0` rutas de imagen rotas en el informe HTML.
