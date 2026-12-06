# Marcha y reposo de Trinity, Mike y Mía

- **Identificador:** `STORMWRECK-MARCHA-20261203`
- **Responsable:** Codex
- **Rama:** `feat/godot-camps-redesign`
- **Estado:** Lista para revisión en mesa
- **Fecha:** 2026-12-03
- **Objetivo:** comprobar las 192 poses de marcha y la transición desde el reposo en los ocho rumbos de cada personaje.
- **Recursos afectados:** `cleric-walk` y `wizard-walk`, por medio de `prototypes/godot-shared/sprites/sprite_library.gd` y sus tres copias de ejecución. La marcha de Trinity usa los atlas `trinity-*-walk-v2`.

## Hallazgo P2 y corrección

Las marchas de Mike y Mía usaban un único divisor por atlas. Las referencias de reposo y las proporciones dibujadas variaban según el rumbo. La escala pasa a usar una referencia por fila, ajustada a la mediana de la altura visible del reposo correspondiente, con alfa de al menos 32/255. Cada fila conserva un único factor para mantener el movimiento de las piernas y el apoyo. Los atlas originales siguen siendo las fuentes. La auditoría visual comprobó la marcha lateral de Trinity en ambos rumbos y su transición sin ajustes de escala.

| Personaje y rumbo | Primer paso frente al reposo antes | Primer paso frente al reposo después |
| --- | ---: | ---: |
| Mike hacia el sureste | −3,18 % | −0,33 % |
| Mía hacia el sur | +4,11 % | −0,01 % |

## Verificación

Godot 4.7.2 ejecutó 288 comprobaciones por mapa con `PlayerToken` en Retiro, Pecio y Campamentos. Incluyeron la selección de los ocho fotogramas de cada marcha, su repetición y el retorno al reposo. Se revisó cada pose del Retiro en una lámina a escala fija. La batería del pipeline de personajes pasó 27 pruebas. La revisión en mesa física y la aceptación del usuario quedan pendientes.

Mantenimiento de nivel A. Se revisó el diff, la igualdad de las tres copias de la biblioteca y la ausencia de cambios en arte, guardados y archivos de importación. La calibración se resuelve al cargar la fila del atlas. No se midieron FPS.
