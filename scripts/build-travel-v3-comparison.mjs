#!/usr/bin/env node
/**
 * Reproducible V2 (Before) -> V3 (After) Visual Comparison HTML Builder.
 * Always reads immutable V2 baseline captures from output/travel-2d-v2-baseline/qa/
 * and compares matching camera/resolution/state candidates from output/travel-2d-v3-candidate/qa/
 * (or custom CLI dirs), reusing scripts/lib/visual-comparison.mjs with SHA-256 registry.
 *
 * Usage:
 *   node scripts/build-travel-v3-comparison.mjs [--before=<dir>] [--after=<dir>] [--out=<dir>]
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const workRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const args = Object.fromEntries(process.argv.slice(2).map(a => a.replace(/^--/, '').split('=')));
const beforeDir = path.resolve(workRoot, args.before || 'output/travel-2d-v2-baseline/qa');
const afterDir = path.resolve(workRoot, args.after || 'output/travel-2d-v3-b1/qa');
const outDir = path.resolve(workRoot, args.out || 'output/travel-2d-v3-b1');

fs.mkdirSync(outDir, { recursive: true });

function sha256File(fp) {
  return crypto.createHash('sha256').update(fs.readFileSync(fp)).digest('hex');
}

const canonicalShots = [
  ['qa_seg_P1_1.png', 'P1.1 · Salida del Retiro (km 0.5 · 09:30 Despejado)'],
  ['qa_seg_P1_2.png', 'P1.2 · Cornisa de los acantilados (km 2.9 · 11:00 Brisa)'],
  ['qa_seg_P1_3.png', 'P1.3 · Cresta basáltica y mirador (km 6.0 · 13:00 Despejado)'],
  ['qa_seg_P1_4.png', 'P1.4 · Escaleras 60 m hacia Pleamar (km 9.6 · 17:48 Despejado)'],
  ['qa_seg_P2_1.png', 'P2.1 · Bajada a playa y rocas (km 0.7 · 13:30 Bajamar)'],
  ['qa_seg_P2_2.png', 'P2.2 · Calas y arcos marinos (km 2.9 · 14:12 Bajamar)'],
  ['qa_seg_P2_3.png', 'P2.3 · Ensenada aguas termales (km 6.0 · 15:00 Bajamar)'],
  ['qa_seg_P2_4.png', 'P2.4 · Pasarela hundida y boca B1 (km 9.8 · 16:00 Bruma)'],
  ['qa_seg_P3_1.png', 'P3.1 · Embarcadero Retiro en bote (km 0.45 · 09:00)'],
  ['qa_seg_P3_2.png', 'P3.2 · Mar abierto frente a los acantilados (km 2.6 · 11:30)'],
  ['qa_seg_P3_3.png', 'P3.3 · Aguas termales vistas desde el bote (km 4.9 · 14:30)'],
  ['qa_seg_P3_4.png', 'P3.4 · Aproximación Pleamar B1 en bote (km 7.1 · 18:48)'],
  ['qa_seg_R1_1.png', 'R1.1 · Salida del Retiro rumbo norte (km 0.4 · 15:30)'],
  ['qa_seg_R1_2.png', 'R1.2 · Mar brumoso hacia el pecio (km 1.5 · 16:12)'],
  ['qa_seg_R1_3.png', 'R1.3 · Arrecife huesos de dragón (km 2.75 · 16:48)'],
  ['qa_seg_R1_4.png', 'R1.4 · Rosa de los Vientos intacto (km 3.68 · 17:12)'],
  ['qa_state_p1_dawn.png', 'P1.3 · Amanecer (misma cámara km 6.0 · 06:12)'],
  ['qa_state_p1_night_storm.png', 'P1.3 · Noche y Tormenta (misma cámara km 6.0 · 22:30)'],
  ['qa_dir_p1_return_stairs.png', 'P1.4 · Vuelta Oeste subiendo escaleras sin espejar hitos (km 9.6)'],
  ['qa_tide_p2_b1_high.png', 'P2.4 · Pleamar cubriendo acceso B1 (km 9.8 · 19:00)'],
  ['qa_enc_fume_drakes.png', 'P2.3 · Encuentro oficial Dracos de humo en Aguas Termales'],
  ['qa_pecio_curse_mist.png', 'R1.4 · Rosa de los Vientos · Bruma de maldición disipada'],
  ['qa_retiro_night_homecoming.png', 'P3.1 · Regreso nocturno al Embarcadero del Retiro'],
];

const rows = [];
const pairsHtml = [];

for (const [fname, title] of canonicalShots) {
  const bAbs = path.join(beforeDir, fname);
  const aAbs = path.join(afterDir, fname);
  if (!fs.existsSync(bAbs)) continue;
  const bRel = path.relative(outDir, bAbs).replace(/\\/g, '/');
  rows.push({ role: 'baseline_v2', file: fname, bytes: fs.statSync(bAbs).size, sha256: sha256File(bAbs) });
  if (fs.existsSync(aAbs)) {
    const aRel = path.relative(outDir, aAbs).replace(/\\/g, '/');
    rows.push({ role: 'candidate_v3', file: fname, bytes: fs.statSync(aAbs).size, sha256: sha256File(aAbs) });
    pairsHtml.push(visualComparison({ before: bRel, after: aRel, title, width: 1920, height: 1080 }));
  } else {
    pairsHtml.push(`<div class="pending-card"><h3>${title}</h3><p>Baseline V2 preservada (<code>${fname}</code>). Pendiente candidata visual de Bloque 2/3/4.</p><img src="${bRel}" loading="lazy"></div>`);
  }
}

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>Dungeons · Travel System 2D · Comparación Reproducible V2 → V3</title>
<style>
  body { font-family: system-ui, sans-serif; background: #0c1017; color: #e8eef5; margin: 0; padding: 24px; max-width: 1480px; margin-inline: auto; }
  h1, h2 { color: #f4dcb0; }
  .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(460px, 1fr)); gap: 18px; margin-bottom: 32px; }
  .pending-card { background: #131922; border: 1px dashed #43536b; border-radius: 8px; padding: 12px; }
  .pending-card img { width: 100%; height: auto; border-radius: 4px; display: block; margin-top: 8px; }
  table { width: 100%; border-collapse: collapse; font-size: 0.85rem; margin-top: 12px; }
  th, td { border: 1px solid #2c384a; padding: 6px 8px; text-align: left; }
  th { background: #182130; color: #f2dfb8; }
  code { color: #90e2d8; font-size: 0.8rem; }
</style>
${visualComparisonAssets()}
</head>
<body>
<h1>Dungeons · Travel System 2D · Comparación Reproducible V2 (Antes) → V3 (Después)</h1>
<p>Baseline V2 preservada intacta en <code>${path.relative(workRoot, beforeDir).replace(/\\/g, '/')}</code>. Al generar candidatas V3 con la misma cámara/resolución/estado, cada bloque se superpone en el mismo rectángulo mediante <code>visual-comparison.mjs</code>.</p>
<div class="grid">
${pairsHtml.join('\n')}
</div>
<h2>Registro SHA-256 de Capturas Baseline y Candidatas</h2>
<table>
<thead><tr><th>Rol</th><th>Archivo</th><th>Bytes</th><th>SHA-256</th></tr></thead>
<tbody>
${rows.map(r => `<tr><td>${r.role}</td><td><code>${r.file}</code></td><td>${r.bytes}</td><td><code>${r.sha256}</code></td></tr>`).join('\n')}
</tbody>
</table>
</body>
</html>`;

const htmlPath = path.join(outDir, 'comparison_v2_to_v3.html');
fs.writeFileSync(htmlPath, html);
fs.writeFileSync(path.join(outDir, 'baseline_v2_hashes.json'), JSON.stringify(rows, null, 2));
console.log(`BUILT_V3_COMPARISON html=${htmlPath} entries=${rows.length}`);
