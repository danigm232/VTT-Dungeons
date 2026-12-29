# Ecosistema de Herramientas IA para Dungeons — Auditoría, Instalación y Validación

- **Fecha:** 2026-12-25
- **Equipo:** `MSI Modern 14 B10RBSW` · Windows 11 Home 64 bits (`10.0.26300`)
- **Hardware auditado:**
  - CPU: `Intel(R) Core(TM) i7-10510U @ 1.80GHz` (4 núcleos / 8 hilos)
  - RAM: `16 GB` (`16.996.192.256 B`; `~7 GB` libres al auditar)
  - GPU dedicada: `NVIDIA GeForce MX350` (**`2048 MiB` VRAM**), Driver `441.87`, `CUDA 10.2`
  - GPU integrada: `Intel(R) UHD Graphics` (`1 GB` compartida)
  - Disco `C:`: **`922,24 GB` usados / `12,07 GB` libres** al inicio → **`~11,2 GB` libres** tras las instalaciones (restringido: evitar descargas pesadas)
- **Copia de seguridad de configuraciones previas:** `%USERPROFILE%\.dungeons-tools\backups\20261225\`
  - `config_mcp_config.json` (respaldo de `~/.gemini/config/mcp_config.json`, antes 0 bytes)
  - `config_config.json` (respaldo de `~/.gemini/config/config.json`)
  - `.codex_config.toml` (respaldo de `~/.codex/config.toml`)
- **Política aplicada:** 100 % herramientas gratuitas/open-source, cero API keys de pago, telemetría desactivada (`DISABLE_TELEMETRY=true`), cero mensajes enviados a Codex (sin cuota), cero modificaciones funcionales al videojuego, instalación única compartida en `%USERPROFILE%\.dungeons-tools\`.

---

## 1. Tabla maestra de herramientas

| Herramienta | Versión | Licencia | Fuente oficial | Ruta de instalación | Espacio ocupado | Compatibilidad Codex | Compatibilidad Antigravity | Pruebas realizadas | Estado | Limitaciones | Actualización | Desinstalación |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Godot Engine** | `4.7.2.stable.official.ed1daf0bf` | MIT | `godotengine.org` / WinGet `GodotEngine.GodotEngine` | `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\` | `172,7 MB` | Sí (vía CLI y `godot-mcp`) | Sí (vía CLI y `godot-mcp`) | `--version` OK; Vulkan Forward+ en MX350 OK | **Operativo** | No está en `PATH` global (WinGet guarda en carpeta de paquete); hay copia adicional en `tmp\retreat-walk-guided-engine\` (`172,7 MB`). No subir a `4.8` sin decisión de proyecto. | `winget upgrade GodotEngine.GodotEngine` (solo si el proyecto migra) | `winget uninstall GodotEngine.GodotEngine` |
| **Blender LTS** | `4.5.14 LTS` (incluye Python `3.11.15`) | GPL-3.0 | `blender.org` | `tmp\tools\blender-4.5.14-windows-x64\` | `897,4 MB` *(+ `380,2 MB` del `.zip` residual)* | Sí (vía CLI y `blender-mcp`) | Sí (vía CLI y `blender-mcp`) | `--version`, carga de `blender_mcp_addon.py` y creación de geometría en escena temporal | **Operativo** | No está en `PATH`; ubicación actual dentro de `tmp\tools\`. Conservar hasta migrar si se desea. | Reemplazar carpeta por nueva LTS oficial | Borrar carpeta `tmp\tools\blender-4.5.14-windows-x64\` |
| **Node.js / npm** | `v24.21.0` / `11.19.0` | MIT | `nodejs.org` | `C:\Program Files\nodejs\` | Preexistente | Sí | Sí | `node --version`, `npm.cmd --version` OK | **Operativo** | En PowerShell 5.1 usar `npm.cmd`/`npx.cmd` (`ExecutionPolicy` bloquea `.ps1`). | Instalador oficial Node.js | Panel de Aplicaciones de Windows |
| **Git** | `2.56.0.windows.4` | GPL-2.0 | WinGet `Git.MinGit` | `%LOCALAPPDATA%\Microsoft\WinGet\Packages\Git.MinGit_*\` | Preexistente | Sí | Sí | `branch`, `status`, `worktree`, `log` OK | **Operativo** | MinGit portátil (sin Git Bash GUI). | `winget upgrade Git.MinGit` | `winget uninstall Git.MinGit` |
| **Codex CLI** | `0.180.0` | Propietario OpenAI (CLI instalada) | `@openai/codex` | `%APPDATA%\npm\node_modules\@openai\codex` | Preexistente | Nativo | N/A | `codex.cmd --version` OK; sin tareas lanzadas | **Pendiente de validación** *(sin cuota)* | Actualmente sin cuota de uso; `config.toml` preparado con `godot`, `blender` y `playwright`. | `npm.cmd i -g @openai/codex` | `npm.cmd uninstall -g @openai/codex` |
| **uv** | `0.14.0` | Apache-2.0 / MIT | `astral-sh/uv` (WinGet) | `%LOCALAPPDATA%\Microsoft\WinGet\Packages\astral-sh.uv_*\` | `32,1 MB` | Sí | Sí | `uv --version`, creación de `.venv` con Python `3.11.15` de Blender | **Operativo** | — | `winget upgrade astral-sh.uv` | `winget uninstall astral-sh.uv` |
| **Multi-Agent Bridge** | `2.1.1` | MIT | `github.com/KeeVeeG/multi-agent-bridge` | `%USERPROFILE%\.gemini\config\plugins\multi-agent-bridge\` + plugin Codex | `1,2 MB` | Configurado (`enabled = true`) | Operativo (host Node sistema) | `bridge_doctor`, `list_conversations({app:"antigravity"})` (15 chats OK), `list_conversations({app:"codex"})` | **Parcialmente operativo** | El **sidecar** interno de Antigravity falla en bucle con `OPENSSL_internal:NO_CIPHER_MATCH` (TLS 1.2 PSK); el host lanzado con `node` del sistema (`antigravity-host.mjs`) **sí funciona**. Codex no tiene sesión registrada/daemon activo ni cuota ahora mismo. | Actualizar plugin desde repo oficial | Desactivar/borrar plugin y quitar bloque `sidecars.multi-agent-bridge-host` |
| **Godot MCP** | `0.1.1` *(commit `1209744`)* | MIT | `github.com/Coding-Solo/godot-mcp` | `%USERPROFILE%\.dungeons-tools\mcp\godot-mcp\` | `29,9 MB` | Configurado (`[mcp_servers.godot]`) | Configurado (`mcpServers.godot`) | Stdio JSON-RPC: 14 herramientas, `get_godot_version` (`4.7.2`), `list_projects`, `get_project_info` (`godot-retiro`), `create_scene` temporal, `run_project` + `get_debug_output` + `stop_project` | **Parcialmente operativo** | En Windows, `run_project` usa flag `-d` y solo devolvió banner Vulkan en `get_debug_output` tras 7,5 s (sin capturar `push_error`); por CLI `--headless` directo sí capturó `DUNGEONS_MCP_PROBE_OK` y `ERROR: DUNGEONS_MCP_TEST_ERROR`. Para pruebas con errores usar CLI `--headless`. | `git pull && npm.cmd install && npm.cmd run build` | Borrar carpeta y quitar entrada `godot` de `mcp_config.json` / `config.toml` |
| **Blender MCP (`mcp-for-blender`)** | `2.7.0` *(addon protocolo 23)* | GPL-3.0-or-later (+ `LICENSE-MIT`) | `github.com/ahujasid/mcp-for-blender` | `%USERPROFILE%\.dungeons-tools\mcp\blender-mcp\` + addon en `%APPDATA%\Blender Foundation\Blender\4.5\scripts\addons\blender_mcp_addon.py` | `49,6 MB` *(reutiliza Python 3.11.15 de Blender)* | Configurado (`[mcp_servers.blender]`) | Configurado (`mcpServers.blender`) | Stdio JSON-RPC: 14 herramientas + `DISABLE_TELEMETRY=true`; prueba real en Blender 4.5.14 LTS (`get_scene_info` + `execute_code` creando `Icosphere`) OK | **Parcialmente operativo** | El servidor MCP espera Blender **abierto** con el addon activo en `localhost:9876` (cerrado da `WinError 10061`). Herramientas `generate_3d`, `rig_model`, `generate_gaussian_world`, `generate_image`, `generate_video`, `render_cloud` requieren API keys/créditos de pago y **NO** deben usarse. | `git pull` + `uv pip install -e .` + recopiar `addon.py` | Borrar carpeta + `blender_mcp_addon.py` y quitar entrada `blender` de configs |
| **Playwright MCP** | `0.0.88` *(Playwright `1.67.0-alpha`)* | Apache-2.0 | `github.com/microsoft/playwright-mcp` (`@playwright/mcp`) | `%USERPROFILE%\.dungeons-tools\mcp\playwright-mcp\` (reutiliza `ms-playwright\chromium-1248`) | `18,5 MB` *(+ `718,0 MB` preexistentes de `ms-playwright`)* | Configurado (`[mcp_servers.playwright]`) | Configurado (`mcpServers.playwright`) | Stdio JSON-RPC: 25 herramientas; carga real de `godot-table/mobile.html`, screenshot (`209 KB` b64) y resize `390×844` OK | **Operativo** | Se fijó `--executable-path` a `chromium-1248` para evitar descargar `chromium-1259` (~400 MB) y `--output-dir` fuera del repo. Solapa parcialmente con `chrome-devtools-plugin` (DevTools para depuración profunda; Playwright para automatización, capturas y viewports móviles). | `npm.cmd i @playwright/mcp@latest` (revisar versión Chromium) | Borrar carpeta y quitar entrada `playwright` de configs |
| **Chrome DevTools Plugin** | `1.14.0` | Oficial Antigravity | Marketplace oficial Antigravity | `%USERPROFILE%\.gemini\config\plugins\chrome-devtools-plugin\` | Preexistente | No (específico Antigravity) | Sí | Plugin activo (`skills` de a11y, LCP, cookies, memory leaks) | **Operativo** | Solo Antigravity; se complementa con Playwright MCP compartido para Codex y automatización web. | Desde Plugins Manager | Desde Plugins Manager |
| **RenderDoc** | `1.47` (portable x64) | MIT | `renderdoc.org/builds` (`github.com/baldurk/renderdoc`) | `%USERPROFILE%\.dungeons-tools\renderdoc\RenderDoc_1.47_64\` | `202,5 MB` | Bajo demanda (CLI/GUI) | Bajo demanda (CLI/GUI) | `renderdoccmd.exe --version` → `x64 v1.47` OK | **Operativo** *(pendiente primera captura `.rdc` en escena real)* | No incluye elevación ni procesos residentes. Borrar capturas `.rdc` tras analizar por límite de disco (`~11 GB`). | Descargar nuevo ZIP portable oficial y reemplazar | Borrar carpeta `%USERPROFILE%\.dungeons-tools\renderdoc\` |
| **FFmpeg (Essentials)** | `9.1` | LGPL / GPL (según códec) | `gyan.dev` / WinGet `Gyan.FFmpeg.Essentials` | `%LOCALAPPDATA%\Microsoft\WinGet\Packages\Gyan.FFmpeg.Essentials_*\` | `329,2 MB` | Sí (CLI) | Sí (CLI) | Pruebas sintéticas OK: MP4 (`libx264`), WebM (`libvpx-vp9`), OGG (`libvorbis`), GIF (`palettegen/use`), extracción 8 frames PNG, sprite sheet `tile=4x2`, `ffprobe` | **Operativo** | Requiere nueva terminal para heredar `PATH` actualizado. | `winget upgrade Gyan.FFmpeg.Essentials` | `winget uninstall Gyan.FFmpeg.Essentials` |
| **ComfyUI** | No instalado | GPL-3.0 | `github.com/Comfy-Org/ComfyUI` | — | `0 MB` | No | No | Evaluación de hardware (`MX350` 2 GB VRAM, `CUDA 10.2`, `11 GB` libres en `C:`) | **Incompatible** *(en este equipo sin actualización de driver, GPU y disco)* | Ver sección 3 abajo. | — | — |
| **Skills de Dungeons (9)** | `1.0` | Proyecto Dungeons | Repositorio local (`.agents/skills/`) | `.agents/skills/dungeons-*/SKILL.md` | `< 0,1 MB` | Compatible (`.agents/skills/` estándar) | Compatible (`.agents/skills/` estándar) | Validador YAML frontmatter + links relativos: `9/9 OK`, `0` rotos | **Operativo** | Cargar tras reiniciar/abrir nueva sesión en Codex y Antigravity. | Editar `SKILL.md` en Git | Borrar carpeta `.agents/skills/dungeons-*` |

> **Espacio total nuevo instalado en disco:** ~`633 MB` (`godot-mcp` 29,9 + `blender-mcp` 49,6 + `playwright-mcp` 18,5 + `uv` 32,1 + `ffmpeg` 329,2 + `renderdoc` 202,5 − pequeños ajustes). Reutilizados sin duplicar: `Godot 4.7.2`, `Blender 4.5.14`, `Python 3.11.15` embebido en Blender, y `chromium-1248`.

---

## 2. Nota de Fase 1: Multi-Agent Bridge

- **Host operativo:** `C:\Program Files\nodejs\node.exe ...\scripts\antigravity-host.mjs` mantiene `antigravity_host: pass` y permite listar las 15 conversaciones locales de Antigravity.
- **Error detectado en sidecar:** `~/.gemini/antigravity/sidecar_data/multi-agent-bridge-host/logs/sidecar.log` repite cada minuto:
  `Antigravity bridge host failed to start: error:100000b1:SSL routines:OPENSSL_internal:NO_CIPHER_MATCH`
  El host usa un endpoint **TLS 1.2 PSK** efímero incompatible con el runtime TLS BoringSSL del sidecar de Antigravity, pero compatible con Node.js 24 del sistema. No se modificó el código del plugin externo.
- **Codex:** sin registro activo en el bridge ni daemon (`codex app-server daemon start` no ejecutado por restricción de cuota). Se respetó la orden de **no enviar mensajes a Codex**.
- **Prueba bidireccional futura:** documentada paso a paso en [AGENT_COORDINATION_PROTOCOL.md](AGENT_COORDINATION_PROTOCOL.md#6-procedimiento-de-prueba-bidireccional-futura-multi-agent-bridge).

---

## 3. Nota de Fase 7: Evaluación de Hardware para ComfyUI e IA Visual

| Criterio | Requisito ComfyUI / SD 1.5 | Este equipo | Resultado |
| --- | --- | --- | --- |
| **VRAM** | Mín. `4 GB` (óptimo `8–12+ GB`) | **`2 GB`** (`GeForce MX350`) | **Insuficiente** (forzaría CPU/RAM offloading extremadamente lento) |
| **CUDA / Driver** | PyTorch actual exige CUDA `12.x` | **`CUDA 10.2`** / Driver `441.87` | **Incompatible** con builds actuales de PyTorch sin actualizar driver NVIDIA |
| **Disco libre `C:`** | `15–40+ GB` (entorno + PyTorch + modelos) | **`~11,2 GB` libres** | **Insuficiente** (riesgo real de llenar el disco del sistema) |
| **RAM** | `16 GB` mínimo justo | `16 GB` (~7 GB libres con IDE) | Ajustado |

**Decisión:** **No instalar ComfyUI ni descargar modelos pesados.**

### Alternativas gratuitas y ligeras viables en este equipo (CPU / navegador / 0 GB VRAM)

| Necesidad | Herramienta gratuita / open-source ligera | Licencia | Ejecución |
| --- | --- | --- | --- |
| Limpieza de sprites, rejilla pixel art, borrado de fondo sólido y anti-aliasing | **`PixelRefiner`** (`HappyOnigiri/PixelRefiner`) | Open-source | 100 % local en navegador, 0 GB VRAM |
| Eliminación de fondos en lote por línea de comandos | **`rembg`** con modelo ligero `u2netp` (~4,7 MB) en CPU | MIT | Python CPU (sin GPU) — *no instalado para ahorrar disco; instalar solo bajo demanda* |
| Edición de pixel art y spritesheets | **LibreSprite** (fork gratuito de Aseprite) o **Krita** | GPL | Escritorio ligero CPU |
| Texturas PBR seamless y HDRI | **Poly Haven** / **ambientCG** / **Kenney** | CC0 | Descarga puntual de assets `1k` (no saturar VRAM MX350) |
| VFX, shaders y postprocesado | Shaders nativos Godot 4.7.2 + `GPUParticles3D` / **FFmpeg** | MIT | Nativo en el motor |
| Generación IA pesada (si se necesita en el futuro) | Solo en equipo secundario con GPU ≥ 8 GB VRAM o servicios gratuitos con cuota web puntual bajo autorización | Variable | Fuera de este portátil |

---

## 4. Aviso de espacio en disco (oportunidades de limpieza NO ejecutadas)

No se ha borrado ningún archivo previo del usuario. Se registran duplicados/cachés existentes solo como recomendación para una futura autorización:

1. `tmp\tools\blender-4.5.14-windows-x64.zip` (**`380,2 MB`**) — ya extraído en la carpeta adyacente.
2. `tmp\retreat-walk-guided-engine\Godot_v4.7.2-stable_win64.exe` (**`172,7 MB`**) — duplicado de la instalación oficial WinGet.
3. Existen múltiples copias de `runtime\` y worktrees en `tmp\` que pueden auditarse con `dungeons-project-maintenance` (Nivel B).
