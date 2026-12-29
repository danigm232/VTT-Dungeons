# Guía Reproducible de Perfilado y Rendimiento Gráfico — Dungeons

- **Versión:** 1.0 (2026-12-25)
- **Hardware de referencia real del equipo:**
  - CPU: `Intel(R) Core(TM) i7-10510U @ 1.80GHz` (4 núcleos / 8 hilos)
  - RAM: `16 GB` (`~15,8 GiB` utilizables)
  - GPU dedicada: `NVIDIA GeForce MX350` (**`2048 MiB` VRAM**) · Driver `441.87` (CUDA `10.2`)
  - GPU integrada: `Intel(R) UHD Graphics` (`1 GB` compartida)
  - Motor: `Godot 4.7.2.stable.official.ed1daf0bf` (`Forward+`, Vulkan `1.1.119`)

---

## 1. Herramientas gratuitas utilizadas (sin procesos residentes)

| Herramienta | Qué mide | Cómo se lanza |
| --- | --- | --- |
| **Monitores nativos Godot (`Performance`)** | FPS, frame time, draw calls, objetos/primitivas, RAM estática, VRAM de texturas/buffers | Desde script GDScript o Debugger/Monitors del editor Godot |
| **Godot CLI (`--print-fps`)** | FPS real por segundo en ejecución gráfica | `Godot_v4.7.2-stable_win64_console.exe --path <proyecto> --print-fps` |
| **RenderDoc 1.47 portable** (bajo demanda) | Captura de frame único Vulkan: draw calls, overdraw, shaders, texturas en VRAM, pipeline | `qrenderdoc.exe` en `%USERPROFILE%\.dungeons-tools\renderdoc\` (solo cuando se perfila) |
| **`nvidia-smi`** | Uso instantáneo de VRAM, temperatura, reloj y utilización GPU | `nvidia-smi --query-gpu=memory.used,memory.total,utilization.gpu,temperature.gpu --format=csv` |
| **PowerShell / Monitor de recursos Windows** | RAM (`WorkingSet64`), CPU% del proceso Godot | Bajo demanda durante la prueba |

> **Regla:** No instalar telemetría ni servicios residentes. Abrir RenderDoc únicamente durante sesiones de análisis gráfico.

---

## 2. Protocolo reproducible paso a paso

### Paso A. Preparación del entorno
1. Portátil conectado a corriente (evita estrangulamiento energético de la MX350).
2. Cerrar aplicaciones pesadas (navegadores con muchas pestañas, editores duplicados).
3. Anotar estado previo:
   ```powershell
   nvidia-smi --query-gpu=memory.used,memory.total,utilization.gpu,temperature.gpu --format=csv
   Get-CimInstance Win32_OperatingSystem | Select-Object @{N='FreeRAM_MB';E={[math]::Round($_.FreePhysicalMemory/1024,0)}}
   ```
4. Registrar commit/rama, proyecto (`godot-retiro`, `godot-pecio`, `godot-campamentos`, `godot-travel` o `runtime/godot-table`), resolución (`1280×720` o `1920×1080`), estado de VSync, hora del día, clima y marea.

### Paso B. Medición de tiempos de carga (fría y caliente)
- **Carga fría:** medir `Time.get_ticks_msec()` desde inicio del proceso hasta el primer frame completamente interactivo tras la inicialización de escena.
- **Carga caliente:** cambiar de mapa o escena ya precargada/en caché de shaders y medir `ms` hasta primer frame renderizado.

### Paso C. Captura de métricas por frame en GDScript (ejemplo ligero)
```gdscript
func sample_perf(label: String) -> Dictionary:
    return {
        "label": label,
        "fps": Engine.get_frames_per_second(),
        "frame_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
        "physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
        "draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
        "primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
        "ram_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0),
        "vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0),
        "tex_vram_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / (1024.0 * 1024.0),
    }
```
Tomar al menos **120 muestras** tras un calentamiento de 30–60 frames (evita picos de compilación de shaders). Calcular **media**, **mínimo** y **p95** de frame time.

### Paso D. Captura de GPU profunda con RenderDoc (opcional)
1. Abrir `qrenderdoc.exe`.
2. **Launch Application** → Ejecutable: `Godot_v4.7.2-stable_win64.exe` (sin `_console` o con él), Working Directory: ruta del proyecto (o copia aislada), Arguments: `--rendering-driver vulkan --path <proyecto>`.
3. Pulsar **F12** o **PrintScreen** para capturar **1 frame**.
4. Revisar en **Event Browser** y **Resource Inspector**:
   - Total de `vkCmdDraw*` / `vkCmdDrawIndexed*`.
   - Passes más caros (sombras, SSAO, post-procesado, agua/transparencias).
   - Overdraw en vegetación/partículas/cascadas.
   - Texturas de mayor peso en VRAM (`> 1024×1024` innecesarias o sin compresión).
5. Guardar la captura `.rdc` **fuera de Git** (en `%USERPROFILE%\.dungeons-tools\tests\` o `tmp/`) y borrarla al terminar para cuidar el espacio en disco (`~12 GB` libres en `C:`).

---

## 3. Diagnóstico de cuellos de botella en MX350 (2 GB VRAM)

| Síntoma | Probable cuello de botella | Acción prioritaria |
| --- | --- | --- |
| `vram_mb > 1800 MB` + caídas bruscas a `10–25 FPS` | **VRAM-bound** (paginación PCIe a RAM) | Deduplicar texturas compartidas, revisar `.import` (compresión VRAM / mipmaps), bajar resoluciones no heroicas. |
| `draw_calls > 1500` + CPU alta | **CPU / Driver-bound** | Agrupar con `MultiMeshInstance3D`, reducir luces con sombra activas, trimming AABB. |
| `frame_ms` GPU alto con VRAM < 1600 MB | **Fillrate / Shader-bound** | Simplificar overdraw de partículas/niebla/agua, revisar `distance_fade` y calidad SSAO/sombras. |
| Carga fría > 30 s | **I/O / Shader compile** | Reutilizar caché `.godot/` y evitar reimportaciones innecesarias. |

---

## 4. Plantilla de tabla para informes

| Escena / Cámara | Res. | Antes FPS (ms) | Después FPS (ms) | Draw calls | VRAM (MB) | RAM (MB) | Carga fría / caliente |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `<id>` | `1280×720` | — | — | — | — | — | — |
