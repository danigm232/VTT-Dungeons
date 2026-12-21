# Dungeons Review
- Agente responsable Codex
- Rama y worktree codex/dungeons-review · tmp/dungeons-review
- Objetivo y alcance · revisión privada en mesa Godot y mando DM
- Archivos y sistemas afectados · godot-table, scripts de construcción y relay, guía de agentes
- Estado LISTA PARA REVISIÓN
- Dependencias · rol DM, LAN existente, viewport principal
- Bloqueos · ninguno
- Último commit funcional 9962f323 sobre e2d586f1
- Fecha de actualización 2026-12-21
- Siguiente paso · revisión del usuario en el ordenador. El móvil es opcional por indicación posterior del usuario.

## Ampliación de escritorio

F8 y Revisar admiten la pantalla de carga en la vista privada del DM. La ficha conserva la captura de interfaz aunque la transición termine, con destino, habilidad, variante y tiempo. En el mapa vuelve a estar disponible la selección 3D. Las capturas de carga se consultan en la galería sin repetir la transición.

Prueba en Godot 4.7.2 Forward+ a 1280 × 720 con `--table-test --table-local-only`, sin mando. Pasaron 52 comprobaciones sobre las cinco cargas, sus cinco campamentos (bosque, playa, acantilados, refugio y A1), filtro y detalle. La prueba dejó el editor abierto hasta entrar en cada mapa y verificó el guardado separado. Godot volvió a avisar de 8 instancias ObjectDB al salir. Consulta del listado y actualización de Markdown probadas con una copia aislada de la ficha del bosque.

Auditoría de escritorio · La barra superior ocultaba el título durante la carga. Se desplazó abajo solo en esa vista. Evidencia local final `tmp/review-camps/loading-camp-bosque.jpg`, SHA-256 `AD9AE7DD836059FB88CD226E008CBC7B6CE17D2123FB4994CA39B101581C31BF`. Mantenimiento A, un bloque desde la revisión anterior. No se modifican escenas ni recursos de los campamentos.

Repetición final en bosque con 15 comprobaciones correctas, incluidas la identificación de Religión, la protección de la entrada del mapa durante la edición y la restauración de controles al guardar.

## Evidencia local y mantenimiento

Se reutilizan la mesa autoload, el control de cámara, el rol, el QR, el servidor y el relay existentes. La interfaz se dibuja en Godot y canvas web. El comparador HTML de informes no se ejecuta en Godot. No se modifican mapas, materiales, personajes, guardados ni servicios vivos. Sin dependencias nuevas de producción.

Validación incremental sobre una copia aislada de la mesa preparada, Godot 4.7.2 Forward+, 1280 × 720, loopback 49721. La primera carga de Retiro excedió 120 s. Se amplió el plazo, se corrigieron el filtrado vacío y el acceso sin resultados. En la repetición pasaron Retiro y Viaje, incluida galería, hash, cámara, borrador y estados. Las dos aserciones fallidas de vídeo en A1 se debían a iniciar la grabación antes de la apertura del editor en el test. Repetición acotada de A1 con 31 verificaciones correctas, incluido clip, combate activo, fotogramas de personajes y anotación remota. La prueba corta confirmó F8, clic, foco en texto, anclaje UI, cuota y bloqueo del QR. CLI verificada con una ficha sintética, de Pendiente a Para validar. Chromium táctil emulado a 390 × 844 sobre servidor Godot aislado en 49723. El panel de sonido se simuló y la API de Review fue real.

Capturas privadas en `tmp/review-proof/`. SHA-256 de originales de control

| Imagen | SHA-256 |
|---|---|
| camp-a1.jpg | D2949CFA0E904CBDE70DAF88F200A9702DA964B40085057B0CF74D26C2F83CCF |
| combat.jpg | F5649C128DF082DCBFF06453EB3B3B5AF532254C82A7ED0F36751AC6FF953E19 |
| travel.jpg | F8FE1B235643C38F710BC9DE6D770F2205909438770A2F34B09D5846764E152E |
| retiro-gallery.jpg | 10F433AE5556548269E3034712FE729DD597030FE59AD388E29B770F0F11B2F2 |

Auditoría visual de barra, tarjetas y detalle. Se añadió una división visible al deslizador, se ocultó Observaciones fuera de validación y se separó la consulta de marcas del resultado. El resultado del test A1 es sintético. Las capturas de prueba no son aprobación artística. La última revisión menor del comparador y la escritura de decisiones se verifican aparte de las pasadas integradas.

Nivel A en tres bloques, interfaz y persistencia, mando y controles de acceso, pruebas y documentación. Nivel B de alcance local con repaso de duplicados, privacidad, cuota, diff y artefactos ignorados. Contador local reiniciado. Sin limpieza de originales ni actualización de estado global de la rama compartida antes de integrar.

- P2 · El anclaje sin colisión usa una estimación. Los modales y las cámaras controladas por scripts pueden no recuperarse. No se ha medido carga sostenida ni probado cada ficha o inventario real.
- Repetición sobre 9962f323 en el proyecto mínimo con 11,5 s de entrada. Búfer de 49 fotogramas en 9864 ms, reproducción confirmada, deslizador a 25 % en Godot y 35 % en Chromium. Aprobación y reapertura desde el mando emulado contra Godot correctas.
- P2 · Sin prueba física de pantalla proyectada, LAN, dictado ni respuesta a una caída real durante escritura. Queda validar la grabación larga.
- P3 · Godot informó de 8 instancias ObjectDB al salir de la prueba A1 y 23 tras la secuencia completa. No se aisló su origen. En la captura de combate se aprecia solapamiento de texto del HUD en el margen inferior, fuera de la barra de Review.
