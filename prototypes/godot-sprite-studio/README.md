# Dungeons Sprite Studio

Taller de Godot 4.7.2 para producir y evaluar sprites de Trinity de perfil izquierdo. Abre `Abrir Studio.cmd` en Windows o importa `project.godot` y ejecuta la escena. El taller lee las referencias desde la raíz de Dungeons. Usa `-- --repo RUTA` si estás ejecutando el proyecto desde otra carpeta.

## Usar el taller

1. Selecciona la acción. La marcha empieza en la fase 5 de 16 para mostrar una corrección original en C.
2. Usa la línea de tiempo o los botones de fotograma. Ajusta la velocidad de previsualización, activa el esqueleto y los anclajes, o aísla un recorte con **Inspeccionar**.
3. En **Método de exportación**, selecciona Original, Esqueleto o Híbrido. Puedes escribir entre 1 y 64 fases y combinar PNG individuales con una lámina transparente. Cada exportación crea una carpeta propia y un manifiesto con el orden, la referencia, las celdas y el pivote.
4. **Cargar objeto…** conserva la imagen de utilería como textura independiente asociada a la mano cercana en las acciones pertinentes. Prepara el PNG con su punto de agarre en el origen superior izquierdo y con la escala del lienzo. Los contactos específicos con silla, puerta, remo y libro requieren revisión antes de producir sprites finales.

La referencia de marcha conserva el perfil `w`, el orden de ocho poses y el recorte de 332 × 474 px con pivote de suelo (166, 474). El tamaño, altura de referencia de 466 px y pivote se declaran en cada manifiesto. En otras acciones, la columna A coloca la referencia disponible en ese mismo espacio de revisión mediante la altura y el anclaje registrados en su ficha. Las ocho poses de marcha y las cuatro correcciones se copian al PNG manteniendo sus píxeles RGBA.

## Archivos

- `data/trinity-w.json` contiene el perfil de personaje, las máscaras de recorte, los anclajes, las capas, los rangos de las articulaciones y las ventanas de corrección híbrida. Los índices de poses en `corrections` empiezan en cero.
- `assets.gd` consulta las definiciones y atlas existentes, aplica el registro de marcha del catálogo y recorta 17 piezas y una variante de mano. La biblioteca derivada se puede generar con la demostración.
- `rig.gd` configura `Skeleton2D` con 16 `Bone2D`, resuelve la cinemática de las piernas y mantiene rígidas las extremidades. En C aplica el intercambio de mano y desplaza la malla del faldón hasta 8 px en su extremo libre.
- `motions.gd` contiene la biblioteca de 15 movimientos. Comparte las poses sentadas, la marcha/carrera y la base de varios gestos.
- `studio.gd` y `exporter.gd` reproducen y exportan los mismos clips. Las guías y el aislamiento de piezas pertenecen a la vista de inspección.

## Reproducir la prueba

Ejecuta estos comandos desde la raíz del repositorio. Usa el nombre exacto de tu ejecutable si `godot` tiene otro nombre. Elige un directorio de demostración vacío.

```powershell
$demo = Join-Path (Get-Location) 'output/trinity-sprite-studio-review'
New-Item -ItemType Directory -Path $demo -Force | Out-Null
godot --path prototypes/godot-sprite-studio --audio-driver Dummy -- --demo-out $demo
godot --headless --path prototypes/godot-sprite-studio --script verify.gd -- --demo-out $demo --report (Join-Path $demo 'validacion.json')
node prototypes/godot-sprite-studio/audit.mjs --out (Join-Path $demo 'inventario-trinity.json')
node prototypes/godot-sprite-studio/review.mjs --demo $demo
```

Abre `index.html` para reproducir la marcha y alternar A con B o C sobre el mismo encuadre. El inventario requiere el checkout de Dungeons. Para una prueba rápida del rig y del catálogo ejecuta `verify.gd` sin `--demo-out`.

La marcha original conserva la mejor continuidad en ropa, oclusiones y apoyos. Los gestos calculados son candidatos de producción. La ficha de evidencia recoge los defectos visibles y las piezas pendientes.
