#!/usr/bin/env node
/**
 * Generates interactive visual QA HTML report at output/travel-2d-v2/index.html
 * reusing scripts/lib/visual-comparison.mjs (click-to-overlay Before/After, keyboard, zoom, SHA-256 registry).
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const workRoot = path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Z]:)/, '$1')), '..');
const outRoot = path.join(workRoot, 'output', 'travel-2d-v2');
const qaDir = path.join(outRoot, 'qa');
const refsDir = path.join(outRoot, 'refs-3d');

function sha256File(fp) {
  return crypto.createHash('sha256').update(fs.readFileSync(fp)).digest('hex');
}

const pairs = [
  {
    title: 'Comparación 1 (Misma cámara P1.3 km 6.0): Día despejado vs Amanecer',
    before: 'qa/qa_seg_P1_3.png',
    after: 'qa/qa_state_p1_dawn.png',
  },
  {
    title: 'Comparación 2 (Misma cámara P1.3 km 6.0): Día despejado vs Noche y Tormenta',
    before: 'qa/qa_seg_P1_3.png',
    after: 'qa/qa_state_p1_night_storm.png',
  },
  {
    title: 'Comparación 3 (Misma cámara P1.4 km 9.6): Ida Este vs Vuelta Oeste (sin espejar hitos)',
    before: 'qa/qa_seg_P1_4.png',
    after: 'qa/qa_dir_p1_return_stairs.png',
  },
  {
    title: 'Comparación 4 (Misma cámara P2.4 km 9.8): Cuevas de Pleamar Bajamar vs Pleamar',
    before: 'qa/qa_seg_P2_4.png',
    after: 'qa/qa_tide_p2_b1_high.png',
  },
  {
    title: 'Comparación 5 (Misma cámara R1.4 km 3.68): Rosa de los Vientos intacto vs Bruma maldición disipada',
    before: 'qa/qa_seg_R1_4.png',
    after: 'qa/qa_pecio_curse_mist.png',
  },
  {
    title: 'Comparación 6 (Misma cámara R1.4 km 3.68): Vista Proyector sin spoilers vs Panel DM completo',
    before: 'qa/qa_ui_projector_clean.png',
    after: 'qa/qa_ui_dm_panel.png',
  },
];

const hashRows = [];
for (const p of pairs) {
  for (const rel of [p.before, p.after]) {
    const abs = path.join(outRoot, rel);
    if (fs.existsSync(abs)) {
      hashRows.push({ file: rel, bytes: fs.statSync(abs).size, sha256: sha256File(abs) });
    }
  }
}

const metricsPath = path.join(qaDir, 'metrics.json');
const metrics = fs.existsSync(metricsPath) ? JSON.parse(fs.readFileSync(metricsPath, 'utf8')) : {};

const segmentsGallery = [
  'qa_seg_P1_1.png', 'qa_seg_P1_2.png', 'qa_seg_P1_3.png', 'qa_seg_P1_4.png',
  'qa_seg_P2_1.png', 'qa_seg_P2_2.png', 'qa_seg_P2_3.png', 'qa_seg_P2_4.png',
  'qa_seg_P3_1.png', 'qa_seg_P3_2.png', 'qa_seg_P3_3.png', 'qa_seg_P3_4.png',
  'qa_seg_R1_1.png', 'qa_seg_R1_2.png', 'qa_seg_R1_3.png', 'qa_seg_R1_4.png',
];

const extraGallery = [
  ['qa_enc_fume_drakes.png', 'Encuentro Oficial 1: Agitación en las aguas termales (Dracos de humo)'],
  ['qa_enc_kobolds.png', 'Encuentro Oficial 2: Los kobolds renegados (Sprites reales)'],
  ['qa_enc_owlbear.png', 'Encuentro Oficial 3: La escaramuza con el oso lechuza (Silbato)'],
  ['qa_retiro_night_homecoming.png', 'Regreso nocturno en bote al Embarcadero del Retiro con faroles'],
];

const refs3d = fs.existsSync(refsDir) ? fs.readdirSync(refsDir).filter(f => f.endsWith('.png')).sort() : [];

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>Dungeons · Travel System 2D V2 · QA Visual & Métricas</title>
<style>
  body { font-family: system-ui, sans-serif; background: #0c1017; color: #e8eef5; margin: 0; padding: 24px; max-width: 1480px; margin-inline: auto; }
  h1, h2 { color: #f4dcb0; }
  .metrics { display: grid; grid-template-columns: repeat(auto-fit, minmax(180px, 1fr)); gap: 12px; margin: 16px 0 28px; }
  .card { background: #141b26; border: 1px solid #354155; border-radius: 8px; padding: 12px 14px; }
  .card strong { display: block; color: #8ad8d0; font-size: 1.25rem; }
  .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(460px, 1fr)); gap: 18px; margin-bottom: 32px; }
  .thumb { background: #131922; border: 1px solid #2b3545; border-radius: 8px; padding: 10px; }
  .thumb img { width: 100%; height: auto; border-radius: 4px; display: block; }
  .thumb p { margin: 8px 0 0; font-size: 0.9rem; color: #c7d4e2; }
  table { width: 100%; border-collapse: collapse; font-size: 0.85rem; margin-top: 12px; }
  th, td { border: 1px solid #2c384a; padding: 6px 8px; text-align: left; }
  th { background: #182130; color: #f2dfb8; }
  code { color: #90e2d8; font-size: 0.8rem; }
</style>
${visualComparisonAssets()}
</head>
<body>
<h1>Dungeons · Travel System 2D V2 · Informe Visual QA y Benchmarks Forward+</h1>
<p>Validación interactiva (clic/tocar imagen para superponer Después sobre Antes, teclas flecha/Espacio y botón Ampliar · todos los pares comparan exactamente la misma cámara, resolución 1920x1080 y estado comparable).</p>

<div class="metrics">
  <div class="card"><span>GPU Forward+</span><strong>${metrics.gpu || 'MX350'}</strong></div>
  <div class="card"><span>FPS Promedio (1080p)</span><strong>${metrics.fps_avg ?? 'N/D'}</strong></div>
  <div class="card"><span>FPS p1 (1%)</span><strong>${metrics.fps_p1 ?? 'N/D'}</strong></div>
  <div class="card"><span>Frame Time Prom.</span><strong>${metrics.frame_time_avg_ms ?? 'N/D'} ms</strong></div>
  <div class="card"><span>Draw Calls Prom.</span><strong>${metrics.draw_calls_avg ?? 'N/D'}</strong></div>
  <div class="card"><span>Carga Escena</span><strong>${metrics.load_time_ms ?? 'N/D'} ms</strong></div>
  <div class="card"><span>RAM Estática</span><strong>${metrics.ram_static_mb ?? 'N/D'} MB</strong></div>
</div>

<h2>1. Comparaciones Exactas Antes / Después (Clic para Superponer)</h2>
<div class="grid">
${pairs.map(p => visualComparison({ before: p.before, after: p.after, title: p.title, width: 1920, height: 1080 })).join('\n')}
</div>

<h2>2. Los 16 Tramos Ambientales (P1, P2, P3, R1)</h2>
<div class="grid">
${segmentsGallery.map(f => `<div class="thumb"><a href="qa/${f}" target="_blank"><img src="qa/${f}" loading="lazy"></a><p>${f.replace('qa_seg_', '').replace('.png', '')}</p></div>`).join('\n')}
</div>

<h2>3. Encuentros Oficiales y Regreso Nocturno</h2>
<div class="grid">
${extraGallery.map(([f, desc]) => `<div class="thumb"><a href="qa/${f}" target="_blank"><img src="qa/${f}" loading="lazy"></a><p>${desc}</p></div>`).join('\n')}
</div>

<h2>4. Referencias 3D Originales del Repositorio (Continuidad Visual)</h2>
<div class="grid">
${refs3d.map(f => `<div class="thumb"><a href="refs-3d/${f}" target="_blank"><img src="refs-3d/${f}" loading="lazy"></a><p>Referencia 3D: ${f}</p></div>`).join('\n')}
</div>

<h2>5. Registro SHA-256 de Originales Comparados</h2>
<table>
<thead><tr><th>Archivo</th><th>Bytes</th><th>SHA-256</th></tr></thead>
<tbody>
${hashRows.map(r => `<tr><td><code>${r.file}</code></td><td>${r.bytes}</td><td><code>${r.sha256}</code></td></tr>`).join('\n')}
</tbody>
</table>
</body>
</html>`;

fs.writeFileSync(path.join(outRoot, 'index.html'), html);
console.log(`BUILT_TRAVEL_QA_HTML file=${path.join(outRoot, 'index.html')} hashes=${hashRows.length}`);
