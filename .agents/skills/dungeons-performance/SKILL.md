---
name: dungeons-performance
description: >-
  Mide, diagnostica y optimiza el rendimiento gráfico y de memoria (FPS, frame time,
  draw calls, CPU, GPU, RAM, VRAM y tiempos de carga) de Dungeons en Godot 4.7.2 Forward+
  con GPU GeForce MX350 (2 GB VRAM). Úsala ante caídas de FPS, exceso de VRAM o auditorías Nivel B.
---

# Dungeons — Rendimiento Gráfico y Perfilado (MX350 / Forward+)

## Objetivo

Ejecutar mediciones reproducibles de rendimiento sobre la GPU real de desarrollo
(`NVIDIA GeForce MX350`, 2048 MiB VRAM, 16 GB RAM, Intel i7-10510U) y detectar cuellos
de botella antes de optimizar.

## Fuentes de verdad obligatorias

- [docs/governance/PERFORMANCE_PROFILING_GUIDE.md](../../../docs/governance/PERFORMANCE_PROFILING_GUIDE.md)
- [docs/governance/AI_TOOLCHAIN_SETUP_20261225.md](../../../docs/governance/AI_TOOLCHAIN_SETUP_20261225.md)
- [ROADMAP_V1.md](../../../ROADMAP_V1.md) (objetivos y deuda conocida de VRAM/duplicación)
- [PROJECT_STATE.md](../../../PROJECT_STATE.md)

## Herramientas recomendadas

- **Monitores nativos de Godot 4.7.2:** `Performance.get_monitor(...)`, Profiler de Godot y `--print-fps`.
- **RenderDoc 1.47 portable** (cuando esté instalado) para captura de frame único Vulkan (draw calls, overdraw, shaders, texturas en VRAM).
- **NVIDIA `nvidia-smi`** y contadores de Windows PowerShell (`Get-Process`, `Get-CimInstance`) para VRAM/RAM/CPU.
- **Godot MCP** (`run_project`, `get_debug_output`) para lanzar pruebas y capturar métricas.

## Procedimiento

1. **Preparar entorno limpio:** cerrar navegadores/procesos pesados, verificar corriente conectada y registrar `nvidia-smi` + RAM libre.
2. **Medir línea base:** ejecutar exactamente la misma escena, resolución (`1280×720` o `1920×1080`), cámara, clima y hora antes de tocar código.
3. **Recoger métricas obligatorias:** FPS medio/p95, frame time (ms), draw calls, primitivas/triángulos, VRAM (MB), RAM (MB), carga fría y carga caliente (ms).
4. **Identificar cuello de botella:** diferenciar *CPU-bound* (scripts/física/draw calls), *GPU-bound* (fillrate/shaders/sombras/SSAO) y *VRAM-bound* (texturas > 2048 MiB en MX350).
5. **Optimizar de forma focalizada:** priorizar deduplicación, `MultiMeshInstance3D`, LOD, ajuste de mipmaps/compresión de texturas y culling antes de recortar calidad artística.
6. **Re-medir:** repetir exactamente la misma prueba y comparar `antes → después` con números reales.

## Restricciones

- Prohibido dejar procesos de monitoreo residentes innecesarios.
- No falsificar ni extrapolar FPS de un escenario a otro ni mezclar ejecuciones `headless` con `Forward+`.
- No degradar la dirección artística ni romper colisiones/apoyos por optimizar.

## Pruebas y criterios de aceptación

- Tabla comparativa `Antes vs Después` con hardware, resolución, backend Vulkan y métricas reales verificadas.
- Ausencia de errores nuevos y preservación de las suites funcionales afectadas.
- Registro explícito de cuellos de botella residuales clasificados **P0–P3**.
