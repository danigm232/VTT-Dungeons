# Mek, Minn y el kobold alado de Stormwreck

Mek, Minn y el kobold alado genérico tienen 96 dibujos nuevos. Cada personaje conserva su reposo original SE de ocho fases y recibe cuatro poses de reposo nuevas (S, E, N y NE), marcha y vuelo sostenido. La marcha y el vuelo tienen ocho fases dibujadas al SE y seis al NE, con la misma duración de ciclo al cambiar de cámara.

| Estado | Vistas dibujadas | Vistas reutilizadas |
| --- | --- | --- |
| Reposo | S, E, SE, NE, N | SW, W y NW reflejadas |
| Marcha y vuelo | SE y NE | SW y NW reflejadas. S, E y W usan el ciclo delantero más próximo. N usa el ciclo trasero NE. |

Los originales de los tres personajes y las láminas derivadas con ImageGen se conservan. El registro incluye los archivos por ID, prompts, hashes y medidas nativas de la silueta. Se usó el apoyo del fotograma en tierra y el torso en vuelo. Retiro aplica su límite vigente de 192 píxeles de alto al cargar ilustraciones modulares. La ropa pintada permanece incorporada al dibujo y los anclajes de equipo quedan fuera de esta entrega.

- [Registro de procedencia, prompts y medidas](../../campaigns/stormwreck-isle/public/art/characters/winged-kobolds-v1/provenance.json)
- [Catálogo compartido](../../prototypes/godot-shared/characters/scopes/winged-kobolds.json)
- [Informe visual local](../../output/winged-kobolds/index.html)
- [Informe técnico local](../../output/winged-kobolds/native-proof.json)

La revisión en Forward+ de Godot 4.7.2 cubrió las tres apariencias con reposo, marcha y vuelo en ocho rumbos. Superó 27 pruebas del pipeline, 939 comprobaciones nativas y 165 capturas de la candidata. Se registraron las huellas de 183 capturas, incluidas 18 parejas con el mismo encuadre. La revisión artística del usuario y el ensayo físico en proyector siguen pendientes.

El catálogo se instala en Retiro, Pecio y Campamentos. El ensamblado aislado de la mesa contiene los tres catálogos y 288 rutas de fotogramas de animación verificadas. El Taller del Retiro aportó las capturas. Los tres registros de juego superaron 100 comprobaciones cada uno, incluida la conservación de las alturas originales y del repertorio terrestre de Myla. Despegue, aterrizaje, virajes con dibujos propios, daga y caída de roca siguen pendientes. La presencia de los personajes y sus reglas de vuelo dependen del encuentro.

## Mantenimiento Nivel A

Un bloque de personajes. Se reutilizaron el registro de clips, la cámara y el inspector. Las vistas reutilizadas comparten las mismas texturas en memoria. Se comprobó el alcance del diff y la ausencia de cambios en escenas, guardados y datos privados.
