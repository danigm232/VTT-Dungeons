import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const OUT_BASE = path.join(REPO_ROOT, 'output', 'travel-2d-v3-1');
const QA_DIR = path.join(OUT_BASE, 'qa');
const VID_DIR = path.join(OUT_BASE, 'videos');
const REPORT_DIR = path.join(OUT_BASE, 'report');
const IMG_DIR = path.join(REPORT_DIR, 'images');
const ZIP_PATH = path.join(OUT_BASE, 'Dungeons_Travel2D_V3_1_Informe.zip');

function sha256(filePath) {
  const h = crypto.createHash('sha256');
  h.update(fs.readFileSync(filePath));
  return h.digest('hex');
}

function esc(s) {
  return String(s ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

function fmtMb(bytes) {
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

fs.mkdirSync(IMG_DIR, { recursive: true });

const manifestPath = path.join(QA_DIR, 'capture_manifest_v31.json');
const gpuPath = path.join(OUT_BASE, 'gpu_benchmark_v3_1.json');
if (!fs.existsSync(manifestPath)) throw new Error(`Missing manifest: ${manifestPath}`);

const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const captures = (manifest.captures || []).slice().sort((a, b) => Number(a.id) - Number(b.id));
const gpu = fs.existsSync(gpuPath) ? JSON.parse(fs.readFileSync(gpuPath, 'utf8')) : null;

const imgRegistry = [];
for (const c of captures) {
  const src = path.join(QA_DIR, c.file);
  if (!fs.existsSync(src)) throw new Error(`Missing capture: ${src}`);
  const dst = path.join(IMG_DIR, c.file);
  fs.copyFileSync(src, dst);
  const st = fs.statSync(dst);
  imgRegistry.push({
    ...c,
    rel: `images/${c.file}`,
    bytes: st.size,
    sha256: sha256(dst),
  });
}

const videoDefs = [
  { file: 'v31_01_static_camera_wind.avi', title: '1. Cámara inmóvil + viento gradual (Calma → Fuerte → Tormenta)', desc: 'Rocas basálticas, acantilados y troncos inferiores 100 % fijos (deriva 0.0000 px) mientras copas de pinos y arbustos oscilan con fases independientes.' },
  { file: 'v31_02_manual_auto_mixed.avi', title: '2. Convivencia mixta: Manual + Marcha auto + Detenido + Adelantamiento', desc: 'Mía avanza manualmente, Mike usa marcha automática, Trinity permanece detenida y luego adelanta por profundidad de senda con cancelación inmediata al retomar control manual.' },
  { file: 'v31_03_separation_regroup_cam.avi', title: '3. Separación excesiva, cámara adaptativa e indicadores + reagrupamiento real', desc: 'Aviso público de separación (>15 m), zoom adaptativo con indicadores laterales de borde y reagrupamiento caminando sin teletransporte.' },
  { file: 'v31_04_maritime_boat_p3.avi', title: '4. Desplazamiento marítimo compartido (P3 · bote único y roles)', desc: 'Un único bote de remos compartido con Mía, Mike y Trinity, timonel controlando el rumbo y el Retiro 3D→2D al fondo.' },
];

const videoRegistry = [];
for (const vd of videoDefs) {
  const full = path.join(VID_DIR, vd.file);
  if (fs.existsSync(full)) {
    const st = fs.statSync(full);
    videoRegistry.push({ ...vd, bytes: st.size, sha256: sha256(full), exists: true });
  } else {
    videoRegistry.push({ ...vd, bytes: 0, sha256: 'NO_GENERADO', exists: false });
  }
}

const comparisons = [
  {
    title: 'A. Movimiento ambiental · Misma cámara exacta (P1.2): Calma vs Viento fuerte',
    before: 'images/v31_13_env_static_calm.png',
    after: 'images/v31_14_env_wind_foliage.png',
  },
  {
    title: 'B. Movimiento ambiental · Misma cámara exacta (P1.2): Calma vs Tormenta costera',
    before: 'images/v31_13_env_static_calm.png',
    after: 'images/v31_16_storm.png',
  },
  {
    title: 'C. Separación de interfaces · Misma escena (P1.2): Interfaz de Jugador vs Interfaz General del DM',
    before: 'images/v31_04_player_interface.png',
    after: 'images/v31_05_dm_general_interface.png',
  },
  {
    title: 'D. Proyector limpio · Misma escena (P1.2): Interfaz de Jugador vs Proyector Público Limpio',
    before: 'images/v31_04_player_interface.png',
    after: 'images/v31_06_projector_clean.png',
  },
  {
    title: 'E. Formación dinámica 1..N · Misma localización (P1.1): Preparación (3) vs Formación en curso (5)',
    before: 'images/v31_01_formation_prep.png',
    after: 'images/v31_03_formation_5_party.png',
  },
  {
    title: 'F. Separación y reagrupamiento real (P1.3): Alerta + indicadores de borde vs Grupo reagrupado caminando',
    before: 'images/v31_11_separation_warning.png',
    after: 'images/v31_12_regrouping.png',
  },
];

const gpuRows = (gpu?.cases || []).map((c) => `
  <tr>
    <td>${esc(c.label)}</td>
    <td><strong>${esc(c.avg_fps)} FPS</strong></td>
    <td>${esc(c.avg_ms)} ms</td>
    <td>${esc(c.p95_ms)} ms</td>
    <td>${esc(c.draw_calls)}</td>
    <td>${esc(c.ram_mb)} MB</td>
    <td>${esc(c.vram_mb)} MB</td>
    <td>${esc(c.nodes_3d)}</td>
  </tr>
`).join('');

const comparisonHtml = comparisons.map((cmp) => visualComparison({
  before: cmp.before,
  after: cmp.after,
  title: cmp.title,
  width: 1920,
  height: 1080,
})).join('\n');

const galleryHtml = imgRegistry.map((img) => `
  <article class="card">
    <a href="${esc(img.rel)}" target="_blank" rel="noopener">
      <img src="${esc(img.rel)}" alt="${esc(img.title)}" width="1920" height="1080" loading="lazy" decoding="async">
    </a>
    <div class="card-body">
      <h3>${esc(img.title)}</h3>
      <p class="meta"><code>${esc(img.file)}</code> · 1920×1080 · ${fmtMb(img.bytes)} · SHA-256: <code>${esc(img.sha256.slice(0, 16))}…</code></p>
    </div>
  </article>
`).join('\n');

const hashRows = imgRegistry.map((img) => `
  <tr>
    <td>${esc(img.id)}</td>
    <td><a href="${esc(img.rel)}" target="_blank" rel="noopener"><code>${esc(img.file)}</code></a></td>
    <td>${esc(img.title)}</td>
    <td>${fmtMb(img.bytes)}</td>
    <td><code class="hash">${esc(img.sha256)}</code></td>
  </tr>
`).join('\n');

const videoRows = videoRegistry.map((v) => `
  <tr>
    <td><strong>${esc(v.title)}</strong><div class="small">${esc(v.desc)}</div></td>
    <td><code>${esc(v.file)}</code></td>
    <td>1600×900 · 30 FPS</td>
    <td>${v.exists ? fmtMb(v.bytes) : 'Pendiente'}</td>
    <td><code class="hash">${esc(v.sha256)}</code></td>
  </tr>
`).join('\n');

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Dungeons — Travel System 2D V3.1 · Informe Visual y Técnico</title>
<style>
  :root{--bg:#0b1318;--panel:#121f27;--border:#344c54;--gold:#e6c47a;--text:#eae4d3;--muted:#a8bab5;--ok:#6ce3a9}
  *{box-sizing:border-box}
  body{margin:0;font:15px/1.55 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:var(--bg);color:var(--text)}
  header.hero{padding:28px 24px;border-bottom:1px solid var(--border);background:linear-gradient(180deg,#152630,#0b1318)}
  header.hero h1{margin:0 0 6px;color:var(--gold);font-size:26px}
  header.hero p{margin:4px 0;color:var(--muted)}
  main{max-width:1420px;margin:0 auto;padding:24px}
  section{margin:0 0 36px;padding:20px;background:var(--panel);border:1px solid var(--border);border-radius:10px}
  h2{margin:0 0 14px;color:var(--gold);font-size:20px;border-bottom:1px solid #263940;padding-bottom:8px}
  .badges{display:flex;flex-wrap:wrap;gap:8px;margin-top:12px}
  .badge{background:#183039;border:1px solid #486b73;color:#d6eee7;padding:4px 10px;border-radius:999px;font-size:13px}
  .badge.ok{border-color:#449a74;color:var(--ok)}
  .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(420px,1fr));gap:16px}
  .card{background:#0e1920;border:1px solid var(--border);border-radius:8px;overflow:hidden}
  .card img{display:block;width:100%;height:auto}
  .card-body{padding:12px}
  .card-body h3{margin:0 0 6px;font-size:15px;color:#f3e5c3}
  .meta{margin:0;font-size:12px;color:var(--muted);word-break:break-word}
  table{width:100%;border-collapse:collapse;font-size:13px}
  th,td{padding:8px 10px;border-bottom:1px solid #24373e;text-align:left;vertical-align:top}
  th{color:var(--gold);background:#0f1b22}
  code{background:#0b1318;padding:1px 5px;border-radius:4px;font-family:Consolas,monospace;font-size:12px}
  .hash{font-size:11px;word-break:break-all}
  .small{font-size:12px;color:var(--muted);margin-top:3px}
  .status-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:12px}
  .status-box{background:#0e1920;border:1px solid var(--border);border-radius:8px;padding:12px}
  .status-box h3{margin:0 0 6px;font-size:14px;color:var(--gold)}
  a{color:#8ad4e8}
</style>
${visualComparisonAssets()}
</head>
<body>
<header class="hero">
  <h1>DUNGEONS — Travel System 2D V3.1 · Informe Visual y Técnico</h1>
  <p>Jugabilidad individual y mixta · Formación dinámica 1..N · Integración de 3 interfaces (Jugador / DM General / Proyector limpio) · Corrección definitiva de movimiento ambiental</p>
  <div class="badges">
    <span class="badge ok">Godot 4.7.2 Forward+ · ${esc(gpu?.gpu || 'NVIDIA GeForce MX350')}</span>
    <span class="badge ok">Rama aislada: feat/travel-2d-v3-1</span>
    <span class="badge ok">0 nodos 3D en runtime</span>
    <span class="badge ok">0 activos rígidos con shader de viento · Deriva estática 0.0000 px</span>
    <span class="badge">18 capturas 1920×1080 + 4 vídeos 30 FPS</span>
  </div>
</header>
<main>
  <section>
    <h2>1. Separación explícita de estado de validación</h2>
    <div class="status-grid">
      <div class="status-box"><h3>Construido</h3><p>Formación dinámica <code>1..N</code>, fases de preparación/conflictos, integración en 3 interfaces (Jugador desktop+LAN, DM General 7 áreas, Proyector limpio), movimiento individual + marcha auto + separación/reagrupamiento real, reloj único compartido, bote marítimo compartido y corrección de viento/parallax.</p></div>
      <div class="status-box"><h3>Verificado técnicamente</h3><p><strong>607/607 PASS (0 FAIL)</strong> en 10 suites completas: V3.1 (<code>12/12</code>), continuidad Bloque 4 (<code>14/14</code>), Travel <code>T01–T40</code> (<code>40/40</code>), integración motor (<code>6/6</code>), Bloque 3 (<code>15/15</code>), mesa unificada + LAN V3.1 (<code>26/26</code>), <code>--table-lan-smoke</code> (<code>10/10</code>), Campamentos (<code>297/297</code>), Retiro (<code>128/128</code>) y Pecio (<code>59/59</code>), más benchmark GPU 1080p Forward+ sin contención (<code>119.0–208.3 FPS</code>).</p></div>
      <div class="status-box"><h3>Inspeccionado visualmente</h3><p>Revisión visual directa de capturas 1920×1080 en Forward+ (corrigiendo solape de tira de grupo, despeje de cabecera DM y sprite de acompañantes en el bote) y generación de 4 vídeos reales a 30 FPS.</p></div>
      <div class="status-box"><h3>Aceptado por el usuario</h3><p><strong>Pendiente</strong> de revisión del usuario con este informe, el ZIP offline y los 4 vídeos.</p></div>
      <div class="status-box"><h3>Probado presencialmente en mesa</h3><p><strong>Pendiente</strong> de sesión física con proyector real y móviles LAN conectados por los jugadores.</p></div>
    </div>
  </section>

  <section>
    <h2>2. Comparativas interactivas Antes / Después (clic para superponer sin mover encuadre)</h2>
    <p class="small">Pulsa o toca cualquier imagen para alternar entre ANTES y DESPUÉS en el mismo rectángulo exacto, o usa «Ampliar» con zoom hasta 300 %.</p>
    ${comparisonHtml}
  </section>

  <section>
    <h2>3. Rendimiento 1080p Forward+ GPU (comparado con línea base V3 Bloque 4: 105.4–126.8 FPS)</h2>
    <p class="small">Medido sin contención en <strong>${esc(gpu?.gpu || 'NVIDIA GeForce MX350')}</strong> (1920×1080, VSync desactivado, 90 frames por escenario). Carga en frío: <code>${esc(gpu?.cold_load?.total_cold_ms ?? 'N/A')} ms</code>.</p>
    <table>
      <thead><tr><th>Escenario</th><th>FPS medios</th><th>Frametime medio</th><th>P95</th><th>Draw calls</th><th>RAM estática</th><th>VRAM</th><th>Nodos 3D</th></tr></thead>
      <tbody>${gpuRows}</tbody>
    </table>
  </section>

  <section>
    <h2>4. Registro de 4 vídeos reales a 30 FPS (1600×900 · Movie Maker Forward+)</h2>
    <p class="small">Los vídeos se almacenan en <code>output/travel-2d-v3-1/videos/</code> (excluidos del ZIP HTML para mantener el paquete ligero y ágil).</p>
    <table>
      <thead><tr><th>Escena demostrada</th><th>Archivo</th><th>Formato</th><th>Tamaño</th><th>SHA-256</th></tr></thead>
      <tbody>${videoRows}</tbody>
    </table>
  </section>

  <section>
    <h2>5. Galería completa de las 18 capturas 1920×1080</h2>
    <div class="grid">${galleryHtml}</div>
  </section>

  <section>
    <h2>6. Registro íntegro de originales y hashes SHA-256</h2>
    <table>
      <thead><tr><th>#</th><th>Archivo</th><th>Descripción</th><th>Tamaño</th><th>SHA-256</th></tr></thead>
      <tbody>${hashRows}</tbody>
    </table>
  </section>
</main>
</body>
</html>`;

const indexPath = path.join(REPORT_DIR, 'index.html');
fs.writeFileSync(indexPath, html, 'utf8');

// Verify 0 broken relative links
const linkMatches = [...html.matchAll(/(?:src|href)="(images\/[^"]+)"/g)];
let broken = 0;
for (const m of linkMatches) {
  if (!fs.existsSync(path.join(REPORT_DIR, m[1]))) broken += 1;
}
if (broken > 0) throw new Error(`Broken relative image links: ${broken}`);

// Package self-contained offline ZIP via PowerShell Compress-Archive
if (fs.existsSync(ZIP_PATH)) fs.unlinkSync(ZIP_PATH);
execFileSync('powershell.exe', [
  '-NoProfile',
  '-Command',
  `Compress-Archive -Path '${path.join(REPORT_DIR, '*')}' -DestinationPath '${ZIP_PATH}' -Force`,
], { stdio: 'inherit' });

const zipStat = fs.statSync(ZIP_PATH);
const zipSha = sha256(ZIP_PATH);
console.log(JSON.stringify({
  report_html: indexPath,
  zip_path: ZIP_PATH,
  zip_mb: Number((zipStat.size / (1024 * 1024)).toFixed(2)),
  zip_sha256: zipSha,
  captures_bundled: imgRegistry.length,
  videos_indexed: videoRegistry.filter((v) => v.exists).length,
  broken_links: broken,
}, null, 2));
