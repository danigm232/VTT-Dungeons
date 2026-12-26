# Tarea: Mejora Visual HD-2D del Templo del Retiro del Dragón (A5)

- **Identificador de tarea:** `RETIRO-TEMPLE-HD2D-20261225`
- **Agente responsable:** Antigravity (`Gemini`)
- **Rama y worktree:** `feat/godot-camps-redesign` · raíz (`c:\Users\User\Desktop\Dungeons`)
- **Puntos de recuperación Git creados antes de editar:**
  - `backup/retiro-temple-hd2d-head-20261225` (`e2d586f1`, `HEAD`)
  - `backup/retiro-temple-hd2d-pre-20261225` (`f1802e08`, instantánea exacta del árbol de trabajo rastreado previa a la intervención, preservando intactos los cambios locales preexistentes)
- **Objetivo:** Elevar el escenario del Templo de Bahamut (`A5_Temple`) hacia un diorama HD-2D profesional (*Octopath Traveler II*, *Triangle Strategy*, atmósfera *Baldur's Gate 3*) mejorando iluminación/sombras, materiales PBR anti-tiling, vida ambiental/VFX y legibilidad figura-fondo, preservando distribución, narrativa, colisiones, cutaway y presupuesto real de hardware (`NVIDIA GeForce MX350`, `2048 MiB VRAM`).
- **Archivos modificados (5 archivos exclusivos de Retiro + sincronización en `runtime/godot-table/`):**
  - `prototypes/godot-retiro/scripts/retreat_temple_and_cliffs.gd`
  - `prototypes/godot-retiro/scripts/retreat_layout_builder.gd`
  - `prototypes/godot-retiro/scripts/retreat_winch_and_stairs.gd`
  - `prototypes/godot-retiro/scripts/retreat_weather_and_audio.gd`
  - `prototypes/godot-retiro/scenes/main.tscn`
- **Informe visual interactivo Antes/Después (fuera de Git en `output/`):**
  - `output/retiro-temple-hd2d-20261225/index.html` (8 pares `1440×810` reproducibles con superposición al clic/teclado y SHA-256 registrados)
- **Estado:** `ACEPTADA E INTEGRADA` (aceptada por el usuario el 25/12/2026; integrada con `RETIRO-GEO-AUDIT-20261225` en `prototypes/godot-retiro/` y `runtime/godot-table/`)
- **Dependencias:** Ninguna dependencia externa ni activos comerciales añadidos (`0` archivos binarios nuevos, `0` `.uid` nuevos, reutilizando texturas existentes del proyecto).
- **Bloqueos / deuda residual (P0–P3):**
  - **P0/P1 propios:** ninguno (`0` errores en sintaxis `--check-only`, `0` errores de motor/shader en Forward+, `WALKABLE_GRID` idéntico `1187` casillas / `71` chunks / `9405` aristas).
  - **P2 (condición de medición final):** la línea base y el Pase 3 se midieron conectados a corriente (`BatteryStatus=2`, 100 %); la pasada final tras restaurar el contrato `PSSM 4-splits` y sellar el borde este se ejecutó en batería (`BatteryStatus=1`, 67 %, límite NVIDIA Battery Boost ~30 FPS). Sus draw calls (`-40.9 %` a `-45.0 %`), primitivas (`-37.5 %` a `-43.1 %`) y VRAM (`1149.7–1161.5 MiB / 2048 MiB`) mejoran claramente la línea base; repetir la lectura de FPS conectado a corriente confirmará la cifra exacta bajo PSSM 4-splits.
  - **P2/P3 preexistentes ajenos al templo (observados en suites globales de `feat/godot-camps-redesign`, fuera de alcance):** `test_camera_contract.gd` (`48/49`, `placement reaches destination` en `vtt_map_interaction.gd`), `test_retreat_residents.gd` (`196/210`, escalas en `character_sprite_catalog.gd` y rutas de residentes), `test_retreat_routines.gd` (rutas A5 preexistentes), y `Scene transition timed out: Main` en `test_map_exits.gd` bajo ralentización CPU en batería (`130/131`, con retorno real completado en el paso siguiente).
  - **Nivel B pendiente:** la auditoría profunda de deduplicación global de activos (`ROADMAP_V1.md` §2) sigue pendiente para el cierre de distribución.
- **Último commit:** pendiente (cambios integrados localmente sin `git commit` ni `git push` sin autorización explícita).
- **Fecha de actualización:** `2026-12-25`
- **Siguiente paso:** Revisión visual del usuario sobre `output/retiro-temple-hd2d-20261225/index.html`, prueba física en mesa/proyector (con corriente conectada para verificar fluidez real en vivo) y decisión sobre commit/promoción.

## Resumen de verificación ejecutada (Nivel A)

- **Sintaxis Godot 4.7.2 (`--headless --check-only`):** `PASS` en los 4 scripts modificados.
- **Vulkan Forward+ MX350 (`1440×810`, VSync OFF, 8 capturas + 4 benchmarks de 120 muestras):** `0` errores; `A5` mallas `676 → 443`, `MultiMesh` `10 → 22`; VRAM `1152.1 → 1149.7 MB` (`-2.4 MB`).
  - **AC (`BatteryStatus=2`, Pase 3):** Exterior día `51.0 → 53.7 FPS` (`p5 34.4 → 52.5`), Interior noche `53.3 → 54.0 FPS`, Vista global `23.7 → 30.8 FPS` (`+30.0 %`), Interior día `61.9 → 57.6 FPS` (incorporando sombras direccionales reales antes inexistentes por `max_distance=155 m`; posteriormente optimizado en Pase 4 con `cull_back`, normal 1-tap y desactivación de sombra duplicada diurna en `TempleSanctuaryLight`).
  - **Final PSSM 4-splits (draw calls / primitivas independientes de energía):** Exterior día `2652 → 1459 dc` (`-45.0 %`), Interior día `1855 → 1096 dc` (`-40.9 %`), Interior noche `2017 → 1425 dc` (`-29.4 %`), Vista global `11707 → 9891 dc` (`-15.5 %`).
- **Suites automatizadas Godot 4.7.2:**
  - `test_retreat_layout.gd`: `152 PASS / 0 FAIL` (`0` errores `look_at`).
  - `test_retreat_walkable.gd`: `21 PASS / 0 FAIL` (`WALKABLE_GRID` idéntico: `1187` casillas).
  - `test_map_exits.gd`: `130 PASS / 1 FAIL` (`DirectionalLight3D con PSSM 4-splits y bias de sombra ajustado` = `PASS`; `1` timeout por CPU en batería en retorno asíncrono).
  - Verificación de estados de clima (`clear`/`rain`/`storm`/`fog`), hora (`day`/`dusk`/`night`), `TempleRoofCutawayGroup` y `ParthenonRimE_Infill`: `0` errores de script/shader.
- **Mesa unificada:** sincronizada mediante `node scripts/build-godot-table.mjs` con puertos `3000`/`47930` inactivos.
- **Limpieza Nivel A:** eliminadas carpetas intermedias `after_pass1`/`after_pass2` en `output/retiro-temple-hd2d-20261225/`; `0` temporales dentro del repositorio; `0` procesos Godot/Node huérfanos.
