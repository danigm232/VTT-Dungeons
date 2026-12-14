# Sprites de Stormwreck · integración y caras de combate

## Integración

La rama local reúne el repertorio del gul y las dos arpías (314f79a2), las 24 rutinas direccionales del Retiro (f8643e41) y el reposo, marcha y vuelo de los tres alados (9085740b). La base incluye Expedición 01 y los cambios confirmados del Pecio hasta 345d816e. La copia de trabajo aislada preserva los cambios abiertos del escritorio.

Godot 4.7.2 verificó 950 comprobaciones de rutinas, 588 de marcha del Retiro, 148 de direcciones de monstruos y 559 de repertorio del Pecio. Las cuatro pruebas registraron cero fallos.

## Expresión de combate y nuevas secuencias

La aventura distingue la emboscada de los renegados (pp. 14–15) y la hostilidad inicial del campamento (p. 31). Mek y Minn combaten a las estirges y pueden defenderse del grupo o colaborar, según la escena. La guardia dibuja ceño bajo, ojos estrechos y mandíbula tensa. Se mantienen los hocicos azules de Mek y Minn, vestuario, cuernos y anatomía. Las páginas comerciales se consultaron en local.

Las doce secuencias nuevas contienen 72 dibujos derivados con ImageGen de los originales propios. Mek, Minn y el alado genérico tienen guardia, despegue, aterrizaje reutilizando el despegue invertido y viraje de SE a NE. El alado genérico añade daga y soltar roca, y el renegado terrestre recibe guardia. Los clips pintados de guardia, despegue y ataques usan vista SE y reflejo SW. Los rumbos delanteros sin dibujo propio reutilizan el ángulo más cercano. El viraje usa también el ciclo inverso y sus reflejos.

Viajes 2D selecciona las guardias cuando el encuentro declara el gesto hostil. Los atacantes miran al grupo en ida y vuelta. El reposo original permanece disponible para instancias neutrales. El catálogo conserva las reglas, el estado de vuelo y la autoridad del encuentro.

- [Capturas y comparativas locales](../../output/stormwreck-sprites-20261212/index.html)
- [Originales, prompts, hashes, apoyos y compatibilidad](../../campaigns/stormwreck-isle/public/art/characters/kobold-combat-motion-v1/provenance.json)

El validador comprobó 781 definiciones. El Taller de Godot Forward+ pasó 241 comprobaciones y capturó 36 fases. La prueba de Viajes 2D pasó 43 comprobaciones. Los tres catálogos de juego superaron 31 comprobaciones cada uno. 1274 referencias a fotogramas verificadas en la mesa aislada. Quedan la aceptación artística del usuario y la prueba en proyector.

## Mantenimiento Nivel A

Las vistas reflejadas e invertidas reutilizan texturas. Se comprobaron el alcance del diff, los recursos de la mesa ensamblada y las regresiones de personajes. Quedan los ciclos propios en las vistas cardinales, los dibujos de aterrizaje independientes y los ataques de Mek y Minn.
