import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const repoRoot = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '..');
const outRoot = path.join(repoRoot, 'output', 'exp01-r1');
const baseDir = path.join(outRoot, 'baseline');
const afterDir = path.join(outRoot, 'after');
const extraDir = path.join(outRoot, 'views');
const benchPath = path.join(outRoot, 'bench', 'bench_forward_plus.json');
const reportDir = path.join(outRoot, 'report');
fs.mkdirSync(reportDir, { recursive: true });

const esc = s => String(s ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
const sha256 = filePath => crypto.createHash('sha256').update(fs.readFileSync(filePath)).digest('hex');

const registry = [];
function regImg(absPath, label, role, camera, driver = 'Forward+ Vulkan (MX350)') {
  if (!fs.existsSync(absPath)) return null;
  const rel = path.relative(reportDir, absPath).replaceAll('\\', '/');
  const hash = sha256(absPath);
  const sizeKb = (fs.statSync(absPath).size / 1024).toFixed(1);
  registry.push({ label, role, rel, camera, driver, sizeKb, hash });
  return { rel, hash };
}

const pairsDef = [
  { file: 'muelle-day.png', title: 'Retiro 3D · Muelle y costa oeste (Día)', cam: 'pos=(44, 5.2, 128.5) look=(8.5, 4.0, 86) fov=44°' },
  { file: 'muelle-dusk.png', title: 'Retiro 3D · Muelle y costa oeste (Atardecer)', cam: 'pos=(44, 5.2, 128.5) look=(8.5, 4.0, 86) fov=44°' },
  { file: 'muelle-night.png', title: 'Retiro 3D · Muelle y costa oeste (Noche)', cam: 'pos=(44, 5.2, 128.5) look=(8.5, 4.0, 86) fov=44°' },
  { file: 'retiro-maritime-3d-day.png', title: 'Retiro 3D · Vista marítima completa S→N (Día)', cam: 'pos=(92, 21, 238) look=(92, 14.5, 76) fov=38°' },
  { file: 'retiro-maritime-3d-dusk.png', title: 'Retiro 3D · Vista marítima completa S→N (Atardecer)', cam: 'pos=(92, 21, 238) look=(92, 14.5, 76) fov=38°' },
  { file: 'retiro-maritime-3d-night.png', title: 'Retiro 3D · Vista marítima completa S→N (Noche)', cam: 'pos=(92, 21, 238) look=(92, 14.5, 76) fov=38°' },
  { file: 'retiro-east-a2-day.png', title: 'Retiro 3D · Flanco este tras cabrestante A2 (Día)', cam: 'pos=(196, 15.5, 136) look=(168, 10.5, 74) fov=44°' },
  { file: 'retiro-west-overview-day.png', title: 'Retiro 3D · Panorámica elevada costa oeste (Día)', cam: 'pos=(24, 32, 154) look=(-12, 6, 82) fov=46°' },
  { file: 'r1-01-ida-dia.png', title: 'Viaje 2D R1.1 · Salida del Retiro en bote (Día · Proyector)', cam: 'Travel 2D km=0.12 h=11:00 despejado' },
  { file: 'r1-01-ida-atardecer.png', title: 'Viaje 2D R1.1 · Salida del Retiro en bote (Atardecer · Proyector)', cam: 'Travel 2D km=0.12 h=18:42 despejado' },
  { file: 'r1-01-ida-noche.png', title: 'Viaje 2D R1.1 · Salida del Retiro en bote (Noche · Proyector)', cam: 'Travel 2D km=0.12 h=23:00 despejado' },
];

const comparisonsHtml = [];
for (const p of pairsDef) {
  const b = regImg(path.join(baseDir, p.file), `${p.title} — ANTES`, 'antes', p.cam);
  const a = regImg(path.join(afterDir, p.file), `${p.title} — DESPUÉS`, 'después', p.cam);
  if (b && a) {
    comparisonsHtml.push(visualComparison({ before: b.rel, after: a.rel, title: p.title, width: 1280, height: 720 }));
  }
}

const galleryDefs = [
  { p: path.join(afterDir, 'r1-01-ida-dia-player.png'), t: 'R1.1 · Modo Jugador (control manual de remo sin autoavance)', c: 'Travel 2D km=0.12 role=player' },
  { p: path.join(afterDir, 'r1-02-cala-dia.png'), t: 'R1.2 · Aguas frías y señalización de cala lateral (Playa)', c: 'Travel 2D km=1.65 mist' },
  { p: path.join(afterDir, 'r1-03-huesos-dia.png'), t: 'R1.3 · Huesos de Clyssavar y escollos de aproximación', c: 'Travel 2D km=2.65 mist' },
  { p: path.join(afterDir, 'r1-04-pecio-dia.png'), t: 'R1.4 · Aproximación al Rosa de los Vientos (C1/C9)', c: 'Travel 2D km=3.75 mist' },
  { p: path.join(extraDir, 'pecio-starboard-mooring-c1.png'), t: 'Pecio 3D · Bote único amarrado a estribor junto a jarcia C1 (P01)', c: 'Pecio 3D pos=(11.5,4.2,23.5)', d: 'Forward+ D3D12/Vulkan' },
  { p: path.join(extraDir, 'pecio-stern-breach-c9-approach.png'), t: 'Pecio 3D · Brecha sumergida de popa (P16 → Bodega C9)', c: 'Pecio 3D pos=(-41.5,4.0,8.5)', d: 'Forward+ D3D12/Vulkan' },
  { p: path.join(extraDir, 'camp-playa-cove.png'), t: 'Campamento Playa (camp_wreck_beach.tscn) · Cala lateral opcional de R1.2', c: 'Campamentos 3D Playa' },
];
const galleryCards = [];
for (const g of galleryDefs) {
  const rec = regImg(g.p, g.t, 'evidencia', g.c, g.d || 'Forward+ Vulkan (MX350)');
  if (rec) {
    galleryCards.push(`<figure class="card"><img src="${esc(rec.rel)}" alt="${esc(g.t)}" width="1280" height="720" loading="lazy"><figcaption><strong>${esc(g.t)}</strong><br><small>${esc(g.c)} · SHA-256 ${esc(rec.hash.slice(0, 12))}…</small></figcaption></figure>`);
  }
}

let benchSection = '<p>Pendiente de ejecución de bench_forward_plus.json.</p>';
if (fs.existsSync(benchPath)) {
  const b = JSON.parse(fs.readFileSync(benchPath, 'utf8'));
  const rows = (b.segments || []).map(s => {
    const ok = Number(s.avg_fps) >= 30.0;
    return `<tr><td><code>${esc(s.label)}</code></td><td class="${ok ? 'ok' : 'warn'}"><strong>${esc(s.avg_fps)}</strong></td><td>${esc(s.worst_1s_fps)}</td><td>${esc(s.avg_ms)} ms</td><td>${esc(s.p95_ms)} / ${esc(s.p99_ms)} ms</td><td>${esc(s.frames_over_33_33ms)}/${esc(s.frames)}</td><td>${esc(s.avg_cpu_render_ms)} / ${esc(s.avg_gpu_render_ms)} ms</td><td>${esc(s.avg_draw_calls)}</td><td>${esc(s.ram_static_mb)} / ${esc(s.vram_mb)} MB</td></tr>`;
  }).join('');
  const transRows = Object.entries(b.transitions_ms || {}).map(([k, v]) => `<li><code>${esc(k)}</code>: <strong>${esc(Math.round(Number(v)))} ms</strong></li>`).join('');
  benchSection = `<p><strong>Driver:</strong> <code>${esc(b.driver)}</code> (${esc(b.graphics_api || 'Vulkan/D3D12')}) · <strong>GPU:</strong> ${esc(b.adapter)} · <strong>Resolución:</strong> ${esc(b.resolution)}</p>
  <div class="table-wrap"><table><thead><tr><th>Tramo / Modo</th><th>FPS medio</th><th>Peor 1s FPS</th><th>Frame medio</th><th>p95 / p99</th><th>&gt;33,33 ms</th><th>CPU / GPU render</th><th>Draw calls</th><th>RAM / VRAM</th></tr></thead><tbody>${rows}</tbody></table></div>
  <h3>Tiempos de transición medidos</h3><ul class="inline-list">${transRows}</ul>`;
}

const regRows = registry.map(r => `<tr><td>${esc(r.label)}</td><td>${esc(r.role)}</td><td><a href="${esc(r.rel)}">${esc(r.rel)}</a></td><td>${esc(r.camera)}</td><td>${esc(r.sizeKb)} KB</td><td><code>${esc(r.hash)}</code></td></tr>`).join('');

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>DUNGEONS · EXP01-R1 — Informe Visual y Técnico (Expedición 01 · Retiro ↔ Pecio)</title>
<style>
:root{--bg:#0d1920;--panel:#13232c;--line:#314952;--text:#e9eef0;--muted:#b2c4c7;--gold:#e6c278;--ok:#6ee7a8;--warn:#f6c177}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:15px/1.55 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;padding:24px}
main{max-width:1360px;margin:0 auto}h1,h2,h3{color:var(--gold);font-weight:650}h1{margin-top:0}
.meta{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:14px 18px;margin-bottom:24px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(420px,1fr));gap:18px}
.card{margin:0;background:var(--panel);border:1px solid var(--line);border-radius:6px;overflow:hidden}
.card img{display:block;width:100%;height:auto}.card figcaption{padding:10px 12px;font-size:13px;color:var(--muted)}
.table-wrap{overflow-x:auto;background:var(--panel);border:1px solid var(--line);border-radius:6px;margin:14px 0}
table{width:100%;border-collapse:collapse;font-size:13px}th,td{padding:8px 10px;border-bottom:1px solid #243840;text-align:left;vertical-align:top}
th{background:#182c36;color:var(--gold)}code{font-family:Consolas,monospace;font-size:12px;color:#cde7e2}
.ok{color:var(--ok)}.warn{color:var(--warn)}a{color:#9ad7d0}
.inline-list{display:flex;flex-wrap:wrap;gap:14px;padding-left:18px}
</style>
${visualComparisonAssets()}
</head>
<body>
<main>
<h1>DUNGEONS — Expedición 01 (EXP01-R1 · Retiro ↔ Pecio del Rosa de los Vientos)</h1>
<div class="meta">
<p><strong>Candidata aislada:</strong> rama <code>feat/exp01-r1</code> (base integrada <code>f80afb8e</code>) · worktree <code>tmp/exp01-r1</code> · puerto LAN aislado <code>127.0.0.1:47941</code> · modelo <strong>Gemini 4 Neon (High)</strong>.</p>
<p><strong>Política de comparación (V5):</strong> Todas las parejas antes/después mantienen exactamente la misma cámara, resolución (1280×720), hora y estado. Pulsa cualquier imagen «ANTES» para superponer «DESPUÉS» en el mismo rectángulo; vuelve a pulsar para alternar, o usa «Ampliar» para zoom hasta 300 %.</p>
</div>

<section>
<h2>1. Comparativas Exactas Antes / Después (Fase 2 · Continuidad Costera 3D y R1.1 2D)</h2>
<p>Las mejoras nacen en la geometría 3D del Retiro (<code>WestCoastContinuity</code> y <code>EastCoastContinuity</code> en <code>retreat_layout_builder.gd</code>) y se proyectan directamente a 2D mediante <code>capture_3d_to_2d.gd --target=retiro_maritime</code> + <code>stylize_3d_to_2d.gd --retiro-maritime-only</code>, preservando intactos el templo A5, el muelle Z1, las escaleras Z2, el cabrestante A2, las salidas y la cuadrícula navegable.</p>
${comparisonsHtml.join('\n')}
</section>

<section>
<h2>2. Registro de Cambios de Arte (ID · Propietario · Antes → Después · VA)</h2>
<div class="table-wrap"><table><thead><tr><th>ID / Objeto</th><th>Archivo propietario</th><th>Valor actual (Antes)</th><th>Candidato (Después)</th><th>VA / Criterio</th></tr></thead><tbody>
<tr><td><code>WestCoastContinuity</code> + prolongación visual <code>pleamar-low</code></td><td><code>prototypes/godot-retiro/scripts/retreat_layout_builder.gd</code></td><td>Borde recto en <code>PleamarCoveBeach</code> (<code>x=-32</code>) y corte oscuro plano tras la cala en <code>muelle-day.png</code></td><td>Prolongación curva del sendero hasta <code>(-44, 1.92, 64.5)</code> tras espolón basáltico y promontorio escalonado con pinos costeros</td><td>EXP01 Fase 2 · Continuidad costera 3D sin romper <code>pleamar-low</code> ni <code>retreat-terrain-v2.json</code></td></tr>
<tr><td><code>EastCoastContinuity</code> (promontorio bajo tras A2)</td><td><code>prototypes/godot-retiro/scripts/retreat_layout_builder.gd</code></td><td>Caída vertical negra abrupta inmediatamente al este del cabrestante A2</td><td>Promontorio rocoso escalonado descendente (<code>x=174..232</code>, <code>y=15.4m→3.0m→mar</code>) en basalto unificado + pinos dispersos</td><td>EXP01 Fase 2 · Continuidad isleña preservando A2 y <code>WinchSeaRocks</code></td></tr>
<tr><td><code>v4_retiro_maritime.png</code> + <code>v4_retiro_pier_3d.png</code> + <code>emissive</code> + <code>shore_foam</code></td><td><code>prototypes/godot-travel/assets/art/v4_3d2d/</code> (generado desde <code>scripts/travel-3d-to-2d/</code>)</td><td>Silueta recortada justo tras A2 (derecha) y tras el muelle (izquierda)</td><td>Reproyección perspectiva S→N (<code>fov=38.5°</code>) desde el Retiro 3D actualizado en rectángulo unión compartido (0 px de desfase del muelle)</td><td>EXP01 Fase 2 · Misma fuente 3D→2D sin marcos inventados</td></tr>
</tbody></table></div>
</section>

<section>
<h2>3. Galería de Fases 1, 3 y 4 (Recorrido R1, Amarre C1, Brecha C9 y Cala Playa)</h2>
<div class="grid">${galleryCards.join('\n')}</div>
</section>

<section>
<h2>4. Certificación de Rendimiento Forward+</h2>
${benchSection}
</section>

<section>
<h2>5. Registro de Originales y Hashes SHA-256 (${registry.length} archivos verificados)</h2>
<div class="table-wrap"><table><thead><tr><th>Captura</th><th>Tipo</th><th>Ruta relativa</th><th>Cámara / Estado</th><th>Tamaño</th><th>SHA-256</th></tr></thead><tbody>${regRows}</tbody></table></div>
</section>
</main>
</body>
</html>`;

const outHtml = path.join(reportDir, 'index.html');
fs.writeFileSync(outHtml, html, 'utf8');
console.log(`EXP01_REPORT_WRITTEN=${outHtml} images=${registry.length} comparisons=${comparisonsHtml.length}`);
