#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const ROOT = path.resolve(process.cwd());
const B3_DIR = path.join(ROOT, 'output', 'travel-2d-v3-b3');
const B3_QA = path.join(B3_DIR, 'qa');
const B3_VID = path.join(B3_DIR, 'videos');
const B2_QA = path.join(ROOT, 'output', 'travel-2d-v3-b2', 'qa');
const V2_QA = path.join(ROOT, 'output', 'travel-2d-v2', 'qa');

function sha256(filePath) {
  if (!fs.existsSync(filePath)) return null;
  const h = createHash('sha256');
  h.update(fs.readFileSync(filePath));
  return h.digest('hex').slice(0, 16);
}

function relToReport(targetAbs) {
  return path.relative(B3_DIR, targetAbs).replace(/\\/g, '/');
}

const b2ToB3Pairs = [
  { id: 'b2b3-p1-1', title: 'Bloque 2 → Bloque 3 · P1.1 Salida del Retiro (09:30)', file: 'qa_seg_P1_1.png', note: 'Iluminación matutina continua, sombras proyectadas en sendero, polen solar y shader físico de terreno.' },
  { id: 'b2b3-p1-2', title: 'Bloque 2 → Bloque 3 · P1.2 Pinar y Campamento (11:00)', file: 'qa_seg_P1_2.png', note: 'Zonas de sombra bajo pinos, PointLight2D en hoguera/farol, hojas arrastradas por ráfagas y mariposas/aves.' },
  { id: 'b2b3-p1-3', title: 'Bloque 2 → Bloque 3 · P1.3 Gran Mirador (13:00)', file: 'qa_seg_P1_3.png', note: 'Luz natural diferenciada, reflejo marino alineado, rayos crepusculares sutiles y encuadre cinematográfico.' },
  { id: 'b2b3-p1-4', title: 'Bloque 2 → Bloque 3 · P1.4 Escaleras 60m y Boca B1 (17:48)', file: 'qa_seg_P1_4.png', note: 'Luz rasante vespertina, sombras orientadas en pendiente, luz bioluminiscente en B1 y bruma costera.' },
  { id: 'b2b3-dawn', title: 'Bloque 2 → Bloque 3 · P1.3 Amanecer (06:12)', file: 'qa_state_p1_dawn.png', note: 'Luz rasante cálida desde el este, rim direccional contextual en copas/héroes y bruma baja.' },
  { id: 'b2b3-nstorm', title: 'Bloque 2 → Bloque 3 · P1.3 Noche y Tormenta (22:30)', file: 'qa_state_p1_night_storm.png', note: 'Paleta nocturna auténtica, manto nuboso oscuro de tormenta (cero nubes blancas), lluvia oblicua 2 planos, charcos y antorcha PointLight2D.' },
  { id: 'b2b3-return', title: 'Bloque 2 → Bloque 3 · P1.4 Regreso ascendiendo (17:48)', file: 'qa_dir_p1_return_stairs.png', note: 'Sentido de vuelta real sin espejar el mundo, biomecánica de pendiente y sombra orientada.' },
  { id: 'b2b3-p3', title: 'Bloque 2 → Bloque 3 · P3.2 Bote costero día (11:30)', file: 'qa_seg_P3_2.png', note: 'Salpicaduras de remos, cabeceo suavizado, reflejo y coherencia lumínica de tripulación.' },
  { id: 'b2b3-r1', title: 'Bloque 2 → Bloque 3 · R1.4 Pecio Rosa de los Vientos (17:12)', file: 'qa_seg_R1_4.png', note: 'Contraste dramático con bancos de niebla multicapa y tensión cromática/sonora del norte.' },
];

const isolatedPairs = [
  { id: 'iso-noon-dawn', title: 'Variable aislada · Mediodía (13:00) → Amanecer (06:10)', before: 'b3_time_noon.png', after: 'b3_time_dawn.png', note: 'Misma cámara exacta (5802.0, 386.8), clima despejado: solo varía la hora.' },
  { id: 'iso-noon-sunset', title: 'Variable aislada · Mediodía (13:00) → Atardecer (19:05)', before: 'b3_time_noon.png', after: 'b3_time_sunset.png', note: 'Misma cámara exacta: luz lateral dorada/rojiza, contraluz y sombras alargadas.' },
  { id: 'iso-noon-night', title: 'Variable aislada · Mediodía (13:00) → Noche sin antorcha (22:30)', before: 'b3_time_noon.png', after: 'b3_time_night_no_torch.png', note: 'Misma cámara exacta: paleta nocturna auténtica, luna, estrellas y nubes oscuras (cero nubes blancas).' },
  { id: 'iso-night-torch', title: 'Variable aislada · Noche sin antorcha → Noche con antorcha (22:30)', before: 'b3_time_night_no_torch.png', after: 'b3_time_night_torch.png', note: 'Misma cámara exacta: PointLight2D funcional en vanguardia iluminando héroes, cartel y basalto.' },
  { id: 'iso-clear-mist', title: 'Variable aislada · Despejado → Niebla multicapa (13:00)', before: 'b3_wx_clear.png', after: 'b3_wx_mist.png', note: 'Misma cámara exacta: bancos de bruma en 3 planos de profundidad.' },
  { id: 'iso-clear-rain', title: 'Variable aislada · Despejado → Lluvia + Charcos (13:00)', before: 'b3_wx_clear.png', after: 'b3_wx_rain.png', note: 'Misma cámara exacta: lluvia oblicua 2 planos, salpicaduras, roca húmeda oscurecida y charcos con reflejo.' },
  { id: 'iso-clear-storm', title: 'Variable aislada · Despejado → Tormenta (13:00)', before: 'b3_wx_clear.png', after: 'b3_wx_storm.png', note: 'Misma cámara exacta: manto nuboso tormentoso oscuro, viento en pinos y lluvia densa.' },
  { id: 'iso-storm-flash', title: 'Variable aislada · Tormenta → Relámpago (13:00)', before: 'b3_wx_storm.png', after: 'b3_wx_storm_lightning.png', note: 'Misma cámara exacta: retroiluminación momentánea en fisuras de nubes y relieve de acantilado.' },
  { id: 'iso-drakes', title: 'Encuentro Aguas Termales · Ocultos (sin spoiler) → Avistados (CD 10)', before: 'b3_enc_drakes_hidden.png', after: 'b3_enc_drakes_spotted.png', note: 'Revelación progresiva de los 3 dracos originales tras superar Percepción + encuadre compartido.' },
];

const blocksB2B3 = [];
const blocksIso = [];
const blocksV2B3 = [];
const registry = [];

for (const item of b2ToB3Pairs) {
  const b2Path = path.join(B2_QA, item.file);
  const b3Path = path.join(B3_QA, item.file);
  if (fs.existsSync(b2Path) && fs.existsSync(b3Path)) {
    blocksB2B3.push(`<div class="card">${visualComparison({ before: relToReport(b2Path), after: relToReport(b3Path), title: item.title, width: 1920, height: 1080 })}<p class="note">${item.note}</p></div>`);
    registry.push({ id: item.id, before: `${item.file} (B2)`, beforeSha: sha256(b2Path), after: `${item.file} (B3)`, afterSha: sha256(b3Path) });
  }
}

for (const item of isolatedPairs) {
  const bPath = path.join(B3_QA, item.before);
  const aPath = path.join(B3_QA, item.after);
  if (fs.existsSync(bPath) && fs.existsSync(aPath)) {
    blocksIso.push(`<div class="card">${visualComparison({ before: relToReport(bPath), after: relToReport(aPath), title: item.title, width: 1920, height: 1080 })}<p class="note">${item.note}</p></div>`);
    registry.push({ id: item.id, before: item.before, beforeSha: sha256(bPath), after: item.after, afterSha: sha256(aPath) });
  }
}

for (const [id, title, file] of [
  ['v2b3-p1-3', 'Salto global V2 → V3 Bloque 3 · P1.3 Gran Mirador (13:00)', 'qa_seg_P1_3.png'],
  ['v2b3-nstorm', 'Salto global V2 → V3 Bloque 3 · P1.3 Noche y Tormenta (22:30)', 'qa_state_p1_night_storm.png'],
]) {
  const v2p = path.join(V2_QA, file);
  const b3p = path.join(B3_QA, file);
  if (fs.existsSync(v2p) && fs.existsSync(b3p)) {
    blocksV2B3.push(`<div class="card">${visualComparison({ before: relToReport(v2p), after: relToReport(b3p), title, width: 1920, height: 1080 })}<p class="note">Misma cámara base y resolución 1920×1080 (comparación exacta V2 vs V3 Bloque 3).</p></div>`);
    registry.push({ id, before: `${file} (V2)`, beforeSha: sha256(v2p), after: `${file} (B3)`, afterSha: sha256(b3p) });
  }
}

const showcaseExtras = [
  ['b3_night_camp_p1_2.png', 'P1.2 · Campamento nocturno con hoguera PointLight2D, farol y luciérnagas'],
  ['b3_night_pleamar_b1_p1_4.png', 'P1.4 · Boca de Pleamar B1 nocturna con bioluminiscencia y farol'],
  ['b3_wx_postrain_rainbow.png', 'P1.3 · Post-lluvia con arcoíris óptico sobre el mar'],
  ['b3_living_bird_flock_p1_3.png', 'P1.3 · Mundo vivo: bandada de aves costeras + luz vespertina'],
  ['qa_p3_boat_night_lantern.png', 'P3.1 · Regreso nocturno en bote con farol de proa hacia el Retiro'],
  ['qa_p1_return_homecoming.png', 'P1.1 · Regreso al Retiro al atardecer'],
];

const videoFiles = fs.existsSync(B3_VID)
  ? fs.readdirSync(B3_VID).filter((f) => f.endsWith('.avi')).sort()
  : [];

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Dungeons — Travel System 2D V3 · Bloque 3/4 (Revisión Visual Interactiva)</title>
<style>
  body{margin:0;background:#0a1118;color:#e6eef5;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;line-height:1.5}
  main{max-width:1460px;margin:0 auto;padding:24px}
  h1{color:#f5d594;margin:0 0 8px}
  h2{color:#9fd3e8;margin:32px 0 12px;border-bottom:1px solid #233447;padding-bottom:6px}
  .lead{color:#b7c9db;margin:0 0 20px}
  .grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(580px,1fr));gap:20px}
  .card{background:#121c27;border:1px solid #26384c;border-radius:8px;padding:14px}
  .note{font-size:13px;color:#b8cade;margin:8px 0 0}
  .box{background:#121c27;border:1px solid #26384c;border-radius:8px;padding:16px;margin:16px 0}
  a{color:#86d2ff}
  table{width:100%;border-collapse:collapse;font-size:12px}
  th,td{padding:6px 8px;border-bottom:1px solid #1f2e40;text-align:left}
  th{color:#f5d594}
</style>
${visualComparisonAssets()}
</head>
<body>
<main>
  <h1>Dungeons — Travel System 2D V3 · Bloque 3/4</h1>
  <p class="lead">Iluminación artística 2D, integración de actores, meteorología cinematográfica, mundo vivo y audio. Pulsa o toca cualquier imagen <strong>ANTES</strong> para superponer <strong>DESPUÉS</strong> exactamente en el mismo rectángulo (o usa «Ampliar» con zoom hasta 300 %).</p>

  <h2>1. Vídeos reales de ejecución (Godot 4.7.2 Forward+ · 30 FPS fijos)</h2>
  <div class="box">
    <p>Grabados directamente desde el motor con <code>--write-movie --fixed-fps 30</code> (1600×900 MJPEG AVI):</p>
    <ul>
      ${videoFiles.map((f) => {
        const fp = path.join(B3_VID, f);
        const mb = (fs.statSync(fp).size / (1024 * 1024)).toFixed(1);
        return `<li><a href="videos/${f}">${f}</a> — ${mb} MB · SHA-256 <code>${sha256(fp)}</code></li>`;
      }).join('\n      ')}
    </ul>
  </div>

  <h2>2. Comparativas con variables aisladas (exactamente misma cámara · P1.3 km 6.0)</h2>
  <div class="grid">${blocksIso.join('\n')}</div>

  <h2>3. Evolución Bloque 2 → Bloque 3 (misma cámara, hora y clima)</h2>
  <div class="grid">${blocksB2B3.join('\n')}</div>

  <h2>4. Salto global V2 → V3 Bloque 3</h2>
  <div class="grid">${blocksV2B3.join('\n')}</div>

  <h2>5. Muestras destacadas Bloque 3 (1920×1080 Forward+)</h2>
  <div class="grid">
    ${showcaseExtras.filter(([f]) => fs.existsSync(path.join(B3_QA, f))).map(([f, cap]) => `
      <figure class="card" style="margin:0;">
        <img src="qa/${f}" alt="${cap}" style="width:100%;display:block;border-radius:4px;" />
        <figcaption class="note">${cap} · SHA-256 <code>${sha256(path.join(B3_QA, f))}</code></figcaption>
      </figure>
    `).join('')}
  </div>

  <h2>6. Registro criptográfico SHA-256 de originales y candidatas</h2>
  <div class="box">
    <table>
      <thead><tr><th>ID</th><th>Antes</th><th>SHA-256 Antes</th><th>Después</th><th>SHA-256 Después</th></tr></thead>
      <tbody>
        ${registry.map((r) => `<tr><td><code>${r.id}</code></td><td>${r.before}</td><td><code>${r.beforeSha}</code></td><td>${r.after}</td><td><code>${r.afterSha}</code></td></tr>`).join('')}
      </tbody>
    </table>
  </div>
</main>
</body>
</html>`;

const outHtml = path.join(B3_DIR, 'review_bloque3.html');
fs.writeFileSync(outHtml, html, 'utf8');
fs.writeFileSync(
  path.join(B3_DIR, 'hashes_b3.json'),
  JSON.stringify({
    comparisons: registry,
    videos: videoFiles.map((f) => ({
      file: f,
      sha256: sha256(path.join(B3_VID, f)),
      bytes: fs.statSync(path.join(B3_VID, f)).size,
    })),
  }, null, 2),
);
console.log(`B3_REPORT_OK html=${outHtml} comparisons=${registry.length} videos=${videoFiles.length}`);
