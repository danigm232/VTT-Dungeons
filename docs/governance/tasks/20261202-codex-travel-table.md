# Viajes 2D desde la Mesa Godot

- **Identificador:** TABLE-TRAVEL-20261202
- **Responsable:** Codex
- **Rama y worktree:** `feat/godot-camps-redesign` en la raíz.
- **Objetivo:** Incorporar a la Mesa habitual las cuatro rutas de Antigravity, con accesos desde el Retiro y selector en Escena / Zona del DM.
- **Dependencia:** Implementación de Antigravity en `feat/travel-2d-v3` (`14c856e7`) y embarque local de la tarea ROWBOAT-20261202.
- **Estado:** INSTALADO EN LA MESA LOCAL. Validado sin ventana.
- **Fecha:** 2026-12-02

## Accesos

| Ruta | Salida en el Retiro |
| --- | --- |
| P1, acantilados de Pleamar | Cartel del Collado de Pleamar por la senda alta. También opción alternativa `M` en el cartel del sendero costero. |
| P2, calas y marea | Cartel Cuevas de Pleamar en el sendero costero occidental de la playa. Confirmación habitual `T` en marea baja. |
| P3, Pleamar por mar | Cartel Bote · Mar junto al embarcadero. Opción alternativa `M`. |
| R1, Rosa de los Vientos | El mismo embarcadero. Confirmación habitual `T`. |

El DM puede elegir cualquiera de las cuatro rutas en ida y vuelta en **Escena / Zona → Viajes 2D**, entre los mapas de campaña y las zonas de cámara. La opción alternativa del cartel costero abre P1 aunque el camino bajo esté bloqueado por la marea.

## Validación de Nivel A

- Ensamblado normal e importación incremental de 18.023 archivos. Godot 4.7.2 compiló el script de Mesa y la escena del Retiro.
- Prueba de integración sin ventana con la Mesa ensamblada. Se creó el HUD del DM en el Retiro, se encontraron los ocho botones, se pudo entrar por el botón de P2 y se cargaron los cuatro tramos de P1, P2, P3 y R1. Se comprobó el punto de embarque y que la salida alternativa del cartel costero elige P1 con marea alta. Cero comprobaciones fallidas. Godot notificó instancias pendientes de liberar al cierre.
- La integración incorpora la interfaz de escritorio y los recursos de la rama de viajes. La prueba se ejecutó en modo local sin LAN. Pendiente la revisión en una sesión presencial con proyector.
