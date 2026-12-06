import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const repoRoot = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '..');
const r1AfterDir = path.join(repoRoot, 'output', 'exp01-r1', 'after');
const r1ViewsDir = path.join(repoRoot, 'output', 'exp01-r1', 'views');
const r1BenchPath = path.join(repoRoot, 'output', 'exp01-r1', 'bench', 'bench_forward_plus.json');

const r2Root = path.join(repoRoot, 'output', 'exp01-r2');
const r2AfterDir = path.join(r2Root, 'after');
const r2RefsDir = path.join(r2Root, 'refs_3d');
const r2BenchPath = path.join(r2Root, 'bench', 'bench_forward_plus.json');
const r2TestSummaryPath = path.join(r2Root, 'tests_summary.json');
const manifest3d2dPath = path.join(repoRoot, 'prototypes', 'godot-travel', 'assets', 'art', 'v4_3d2d', 'CONTINUITY_MANIFEST_3D2D.json');
const reportDir = path.join(r2Root, 'report');
fs.mkdirSync(reportDir, { recursive: true });

const esc = s => String(s ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
const sha256 = filePath => crypto.createHash('sha256').update(fs.readFileSync(filePath)).digest('hex');

const registry = [];
const brokenLinks = [];
function regImg(absPath, label, role, camera, driver = 'Forward+ D3D12 (NVIDIA GeForce MX350)') {
  if (!fs.existsSync(absPath)) {
    brokenLinks.push({ label, absPath });
    return null;
  }
  const rel = path.relative(reportDir, absPath).replaceAll('\\', '/');
  const hash = sha256(absPath);
  const sizeKb = (fs.statSync(absPath).size / 1024).toFixed(1);
  registry.push({ label, role, rel, camera, driver, sizeKb, hash });
  return { rel, hash };
}

// 1. Exact EXP01-R1 -> EXP01-R2 Before/After Pairs (identical camera, resolution 1280x720, hour & weather)
const r1ToR2Pairs = [
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'retiro-west-overview-day.png', title: 'Retiro 3D · Costa oeste y transición playa/acantilado (Día)', cam: 'pos=(24,32,154) look=(-12,6,82) fov=46°' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'retiro-east-a2-day.png', title: 'Retiro 3D · Flanco oriental tras cabrestante A2 (Día)', cam: 'pos=(196,15.5,136) look=(168,10.5,74) fov=44°' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'retiro-maritime-3d-day.png', title: 'Retiro 3D · Vista marítima S→N + Cordillera interior (Día)', cam: 'pos=(92,21,238) look=(92,14.5,76) fov=38°' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'muelle-day.png', title: 'Retiro 3D · Muelle Z1 y costa oeste (Día)', cam: 'pos=(44,5.2,128.5) look=(8.5,4.0,86) fov=44°' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-01-ida-dia.png', title: 'Viaje 2D R1.1 · Salida del Retiro en Isla continua (Día · Proyector)', cam: 'Travel 2D km=0.12 h=11:00 clear' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-01-ida-atardecer.png', title: 'Viaje 2D R1.1 · Salida del Retiro (Atardecer · Proyector)', cam: 'Travel 2D km=0.12 h=18:42 clear' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-01-ida-noche.png', title: 'Viaje 2D R1.1 · Coherencia nocturna integral + farol sobre agua (Noche)', cam: 'Travel 2D km=0.12 h=23:00 clear' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-01-ida-dia-player.png', title: 'Viaje 2D R1.1 · HUD Jugador sin truncado ni solapamiento (Día)', cam: 'Travel 2D km=0.12 role=player' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-02-cala-dia.png', title: 'Viaje 2D R1.2 · Cala real 3D Campamento Playa + niebla luminosa', cam: 'Travel 2D km=1.65 mist' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-03-huesos-dia.png', title: 'Viaje 2D R1.3 · Escollos y agujas óseas reales (sin espina flotante)', cam: 'Travel 2D km=2.65 mist' },
  { bDir: r1AfterDir, aDir: r2AfterDir, file: 'r1-04-pecio-dia.png', title: 'Viaje 2D R1.4 · Pecio perspectiva 3D→2D + Z-holdout huesos y espuma', cam: 'Travel 2D km=3.75 mist' },
  { bDir: r1ViewsDir, aDir: r2AfterDir, file: 'pecio-starboard-mooring-c1.png', title: 'Pecio 3D · Estribor y amarre C1 (post-optimización Fase 10)', cam: 'Pecio 3D pos=(11.5,4.2,23.5)' },
  { bDir: r1ViewsDir, aDir: r2AfterDir, file: 'pecio-stern-breach-c9-approach.png', title: 'Pecio 3D · Brecha de popa C9 (post-optimización Fase 10)', cam: 'Pecio 3D pos=(-41.5,4.0,8.5)' },
];

const r1r2Html = [];
for (const p of r1ToR2Pairs) {
  const b = regImg(path.join(p.bDir, p.file), `${p.title} — EXP01-R1 (ANTES)`, 'EXP01-R1 antes', p.cam);
  const a = regImg(path.join(p.aDir, p.file), `${p.title} — EXP01-R2 (DESPUÉS)`, 'EXP01-R2 después', p.cam);
  if (b && a) {
    r1r2Html.push(visualComparison({ before: b.rel, after: a.rel, title: p.title, beforeLabel: 'EXP01-R1 (Antes)', afterLabel: 'EXP01-R2 (Después)', width: 1280, height: 720 }));
  }
}

// 2. Direct 3D <-> 2D Continuity Comparisons (reference 3D capture vs live Travel 2D scene)
const cont3d2dHtml = [];
const contPairs = [
  {
    before: path.join(r2RefsDir, 'retiro_3d_ref_maritime.png'),
    after: path.join(r2AfterDir, 'r1-01-ida-dia.png'),
    title: 'Continuidad 3D ↔ 2D · Retiro del Dragón (Escena 3D real S→N vs Viaje 2D R1.1)',
    cam: '3D fov=38° pos=(84,21.5,298) vs Travel 2D R1.1',
  },
  {
    before: path.join(r2RefsDir, 'pecio_3d_ref_full.png'),
    after: path.join(r2AfterDir, 'r1-04-pecio-clear.png'),
    title: 'Continuidad 3D ↔ 2D · Pecio Rosa de los Vientos (Escena 3D real estribor vs Viaje 2D R1.4)',
    cam: '3D fov=33.5° pos=(-2,8.2,84) vs Travel 2D R1.4 despejado',
  },
  {
    before: path.join(r2RefsDir, 'camp_playa_3d_ref.png'),
    after: path.join(r2AfterDir, 'r1-02-cala-dia.png'),
    title: 'Continuidad 3D ↔ 2D · Campamento Playa (Escena 3D real vs Cala lateral en R1.2)',
    cam: 'Campamento Playa 3D vs Travel 2D R1.2',
  },
];
for (const c of contPairs) {
  const b = regImg(c.before, `${c.title} — 3D Real`, '3D referencia', c.cam);
  const a = regImg(c.after, `${c.title} — Viaje 2D`, '2D integrado', c.cam);
  if (b && a) {
    cont3d2dHtml.push(visualComparison({ before: b.rel, after: a.rel, title: c.title, beforeLabel: 'Escenario 3D real', afterLabel: 'Viaje 2D EXP01-R2', width: 1280, height: 720 }));
  }
}

// 3. Extra Lighting, Inland 3D & Return Gallery
const extraGalleryDefs = [
  { p: path.join(r2AfterDir, 'retiro-inland-day.png'), t: 'Retiro 3D · Cordillera interior Isla de las Tempestades (sin árboles flotantes)', c: 'pos=(86,44,126) look=(86,24,-10)' },
  { p: path.join(r2AfterDir, 'r1-04-pecio-clear.png'), t: 'R1.4 · Pecio del Rosa de los Vientos (Día despejado · Proyector)', c: 'Travel 2D km=3.75 h=11:30 clear' },
  { p: path.join(r2AfterDir, 'r1-04-pecio-noche.png'), t: 'R1.4 · Pecio del Rosa de los Vientos (Noche + reflejo de farol en el agua)', c: 'Travel 2D km=3.75 h=23:00 clear' },
  { p: path.join(r2AfterDir, 'r1-05-vuelta-atardecer.png'), t: 'R1 Vuelta · Regreso hacia el Retiro del Dragón al atardecer', c: 'Travel 2D dir=return km=0.32 h=18:48' },
  { p: path.join(r2AfterDir, 'camp-playa-cove.png'), t: 'Campamento Playa 3D · Cala del pecio menor', c: 'camp_wreck_beach.tscn' },
];
const extraGalleryHtml = extraGalleryDefs.map(g => {
  const rec = regImg(g.p, g.t, 'galería R2', g.c);
  if (!rec) return '';
  return `<figure class="card"><img src="${esc(rec.rel)}" alt="${esc(g.t)}" width="1280" height="720" loading="lazy"><figcaption><strong>${esc(g.t)}</strong><br><small>${esc(g.c)} · SHA-256 ${esc(rec.hash.slice(0, 12))}…</small></figcaption></figure>`;
}).filter(Boolean).join('\n');

// 4. 6-Frame Dynamic Rowing & Parallax Motion Sequence
const animCards = [];
for (let i = 1; i <= 6; i++) {
  const fn = `r1-anim-0${i}.png`;
  const phase = i <= 4 ? `Avance manual + remo (fotograma ${i}/4)` : `Inversión / vuelta atrás (fotograma ${i - 4}/2)`;
  const rec = regImg(path.join(r2AfterDir, fn), `Secuencia animada · ${phase}`, 'animación', `R1.1 movimiento continuo paso ${i}`);
  if (rec) {
    animCards.push(`<figure class="card"><img src="${esc(rec.rel)}" alt="${esc(phase)}" width="1280" height="720" loading="lazy"><figcaption><strong>#${i} · ${esc(phase)}</strong><br><small>SHA-256 ${esc(rec.hash.slice(0, 12))}…</small></figcaption></figure>`);
  }
}

// 5. Before (R1) vs After (R2) Forward+ Benchmark Comparison
let benchHtml = '<p>Pendiente de ejecución de <code>output/exp01-r2/bench/bench_forward_plus.json</code>.</p>';
if (fs.existsSync(r2BenchPath)) {
  const b2 = JSON.parse(fs.readFileSync(r2BenchPath, 'utf8'));
  const b1 = fs.existsSync(r1BenchPath) ? JSON.parse(fs.readFileSync(r1BenchPath, 'utf8')) : null;
  const b1Map = new Map(((b1 && b1.segments) || []).map(s => [s.label, s]));
  const rows = (b2.segments || []).map(s => {
    const prev = b1Map.get(s.label);
    const prevFps = prev ? `${prev.avg_fps} FPS` : '—';
    const deltaFps = prev ? (Number(s.avg_fps) - Number(prev.avg_fps)) : null;
    const deltaStr = deltaFps === null ? '—' : `${deltaFps >= 0 ? '+' : ''}${deltaFps.toFixed(1)} FPS`;
    const ok = Number(s.avg_fps) >= 30.0;
    const prevDc = prev ? `${prev.avg_draw_calls}` : '—';
    const prevVram = prev ? `${prev.vram_mb} MB` : '—';
    return `<tr>
      <td><code>${esc(s.label)}</code></td>
      <td>${esc(prevFps)}</td>
      <td class="${ok ? 'ok' : 'warn'}"><strong>${esc(s.avg_fps)} FPS</strong></td>
      <td class="${deltaFps !== null && deltaFps >= 0 ? 'ok' : 'warn'}">${esc(deltaStr)}</td>
      <td>${esc(s.worst_1s_fps)} FPS</td>
      <td>${esc(s.avg_ms)} / ${esc(s.p95_ms)} / ${esc(s.p99_ms)} ms</td>
      <td>${esc(prevDc)} → <strong>${esc(s.avg_draw_calls)}</strong></td>
      <td>${esc(prevVram)} → <strong>${esc(s.vram_mb)} MB</strong></td>
    </tr>`;
  }).join('');
  const transRows = Object.entries(b2.transitions_ms || {}).map(([k, v]) => {
    const pv = b1 && b1.transitions_ms && b1.transitions_ms[k] !== undefined ? `${Math.round(Number(b1.transitions_ms[k]))} ms → ` : '';
    return `<li><code>${esc(k)}</code>: ${esc(pv)}<strong>${esc(Math.round(Number(v)))} ms</strong></li>`;
  }).join('');
  benchHtml = `<p><strong>Driver:</strong> <code>${esc(b2.driver)}</code> (${esc(b2.graphics_api || 'D3D12')}) · <strong>GPU:</strong> ${esc(b2.adapter)} · <strong>Resolución:</strong> ${esc(b2.resolution)}</p>
  <div class="table-wrap"><table><thead><tr><th>Escena / Tramo</th><th>R1 FPS</th><th>R2 FPS</th><th>Δ FPS</th><th>Peor 1s</th><th>Avg / p95 / p99 ms</th><th>Draw calls (R1→R2)</th><th>VRAM (R1→R2)</th></tr></thead><tbody>${rows}</tbody></table></div>
  <h3>Tiempos de carga / transición (R1 → R2)</h3><ul class="inline-list">${transRows}</ul>`;
}

// 6. Test Matrix Summary
let testsHtml = '<p>Resumen de suites pendiente.</p>';
if (fs.existsSync(r2TestSummaryPath)) {
  const ts = JSON.parse(fs.readFileSync(r2TestSummaryPath, 'utf8'));
  const trows = (ts.suites || []).map(s => `<tr><td><code>${esc(s.name)}</code></td><td>${esc(s.project)}</td><td class="${s.ok ? 'ok' : 'warn'}"><strong>${esc(s.status)}</strong></td><td>${esc(s.details)}</td></tr>`).join('');
  testsHtml = `<p><strong>Resultado global:</strong> <span class="${ts.all_pass ? 'ok' : 'warn'}"><strong>${esc(ts.summary)}</strong></span></p>
  <div class="table-wrap"><table><thead><tr><th>Suite</th><th>Proyecto</th><th>Estado</th><th>Detalle</th></tr></thead><tbody>${trows}</tbody></table></div>`;
}

// 7. 3D->2D Continuity Manifest table
let manifestRows = '';
if (fs.existsSync(manifest3d2dPath)) {
  const m = JSON.parse(fs.readFileSync(manifest3d2dPath, 'utf8'));
  manifestRows = (m.entries || []).map(e => `<tr><td><code>${esc(e.id)}</code></td><td><code>${esc(e.derived)}</code></td><td>${esc(e.camera)}</td><td>${esc(e.orientation || '—')}</td><td><code>${esc((e.derived_sha256 || '').slice(0, 16))}…</code></td></tr>`).join('');
}

const regRows = registry.map(r => `<tr><td>${esc(r.label)}</td><td>${esc(r.role)}</td><td><a href="${esc(r.rel)}">${esc(r.rel)}</a></td><td>${esc(r.camera)}</td><td>${esc(r.sizeKb)} KB</td><td><code>${esc(r.hash)}</code></td></tr>`).join('');

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>DUNGEONS · EXP01-R2 — Auditoría, Reconstrucción Geográfica y Mejora Artística</title>
<style>
:root{--bg:#0b151c;--panel:#12202a;--line:#2d4652;--text:#eaf0f2;--muted:#adc0c6;--gold:#e8c47a;--ok:#6ee7a8;--warn:#f6c177;--bad:#f87171}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:15px/1.55 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;padding:24px}
main{max-width:1380px;margin:0 auto}h1,h2,h3{color:var(--gold);font-weight:650}h1{margin-top:0}
.meta{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:14px 18px;margin-bottom:22px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(410px,1fr));gap:18px}
.grid-3{display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:14px}
.card{margin:0;background:var(--panel);border:1px solid var(--line);border-radius:6px;overflow:hidden}
.card img{display:block;width:100%;height:auto}.card figcaption{padding:10px 12px;font-size:13px;color:var(--muted)}
.table-wrap{overflow-x:auto;background:var(--panel);border:1px solid var(--line);border-radius:6px;margin:14px 0}
table{width:100%;border-collapse:collapse;font-size:13px}th,td{padding:8px 10px;border-bottom:1px solid #223540;text-align:left;vertical-align:top}
th{background:#162934;color:var(--gold)}code{font-family:Consolas,monospace;font-size:12px;color:#cde7e2}
.ok{color:var(--ok)}.warn{color:var(--warn)}.bad{color:var(--bad)}a{color:#9ad7d0}
.inline-list{display:flex;flex-wrap:wrap;gap:14px;padding-left:18px}
</style>
${visualComparisonAssets()}
</head>
<body>
<main>
<h1>DUNGEONS — EXP01-R2 · Auditoría, Reconstrucción Geográfica y Mejora Artística</h1>
<div class="meta">
<p><strong>Candidata aislada:</strong> rama <code>feat/exp01-r1</code> · worktree <code>tmp/exp01-r1</code> · Mesa aislada <code>127.0.0.1:47941</code> · línea base recuperable <code>output/exp01-r2/baseline-r1/</code> · modelo <strong>Gemini 4 Neon</strong>.</p>
<p><strong>Política de comparación visual (V5):</strong> Pulsa o toca cualquier captura «Antes / 3D» para superponer «Después / 2D» en el mismo rectángulo exacto (misma resolución 1280×720, misma cámara y estado); pulsa de nuevo para alternar o usa «Ampliar» para inspeccionar detalles hasta 300 %.</p>
<p><strong>Separación V5 de estado:</strong> <em>Construido</em> (código y artefactos en worktree) · <em>Verificado técnicamente</em> (suites automatizadas y benchmarks Forward+) · <em>Revisado visualmente</em> (inspección directa de todas las capturas) · <em>Aceptado por el usuario</em> (<strong>pendiente de tu revisión</strong>) · <em>Probado físicamente en mesa/proyector</em> (<strong>pendiente</strong>).</p>
</div>

<section>
<h2>1. Comparativas Directas EXP01-R1 → EXP01-R2 (Misma Cámara y Estado)</h2>
<p>Evidencia directa de la corrección de todos los hallazgos P0–P2: reconstrucción volcánica natural de las costas oeste/este e interior del Retiro 3D (sin árboles flotantes, sin losa oeste ni muros lisos), integración isleña del Retiro 2D, iluminación nocturna integral con reflejo de farol sobre el agua, Campamento Playa 3D real en R1.2, escollos/agujas en R1.3 sin espina flotante, Pecio perspectiva 3D→2D con Z-holdout de costillas/arrecifes/agua, niebla estratificada luminosa y HUD sin truncado.</p>
${r1r2Html.join('\n')}
</section>

<section>
<h2>2. Comparativas Directas de Continuidad 3D ↔ 2D</h2>
<p>Superposición directa entre las capturas 3D de referencia (<code>output/exp01-r2/refs_3d/</code>) y las escenas 2D integradas en tiempo real.</p>
${cont3d2dHtml.join('\n')}
</section>

<section>
<h2>3. Galería Adicional EXP01-R2 (Interior 3D, Pecio Día/Noche y Regreso)</h2>
<div class="grid">${extraGalleryHtml}</div>
</section>

<section>
<h2>4. Secuencia Animada de Movimiento, Remo, Paralaje e Inversión (6 Fotogramas)</h2>
<p>Secuencia capturada en ejecución continua sobre R1.1: avance manual con ciclo de remos, estela y paralaje multicapa (fotogramas 1–4) seguido de inversión de rumbo manual (fotogramas 5–6).</p>
<div class="grid-3">${animCards.join('\n')}</div>
</section>

<section>
<h2>5. Rendimiento Forward+ (EXP01-R1 vs EXP01-R2 · MX350 · 1280×720)</h2>
${benchHtml}
</section>

<section>
<h2>6. Validación Funcional Automatizada (Todas las Suites)</h2>
${testsHtml}
</section>

<section>
<h2>7. Contrato de Continuidad Geográfica y Pipeline 3D→2D-V2</h2>
<div class="table-wrap"><table><thead><tr><th>ID Asset</th><th>Sprite Derivado</th><th>Cámara / Proyección</th><th>Rol Geográfico</th><th>SHA-256</th></tr></thead><tbody>${manifestRows}</tbody></table></div>
</section>

<section>
<h2>8. Registro de Originales y Hashes SHA-256 (${registry.length} imágenes · ${brokenLinks.length} enlaces rotos)</h2>
<div class="table-wrap"><table><thead><tr><th>Captura</th><th>Tipo</th><th>Ruta relativa</th><th>Cámara / Estado</th><th>Tamaño</th><th>SHA-256</th></tr></thead><tbody>${regRows}</tbody></table></div>
</section>
</main>
</body>
</html>`;

const outHtml = path.join(reportDir, 'index.html');
fs.writeFileSync(outHtml, html, 'utf8');
console.log(`EXP01_R2_REPORT_WRITTEN=${outHtml} images=${registry.length} r1r2=${r1r2Html.length} c3d2d=${cont3d2dHtml.length} anim=${animCards.length} broken=${brokenLinks.length}`);
if (brokenLinks.length > 0) {
  console.error('BROKEN_LINKS:', JSON.stringify(brokenLinks, null, 2));
  process.exit(2);
}
