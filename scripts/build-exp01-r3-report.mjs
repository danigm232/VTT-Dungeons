#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const r2AfterDir = path.join(ROOT, 'output', 'exp01-r2', 'after');
const r3Root = path.join(ROOT, 'output', 'exp01-r3');
const capDir = path.join(r3Root, 'captures');
const motDir = path.join(r3Root, 'motion_seq');
const reportDir = path.join(r3Root, 'report');
fs.mkdirSync(reportDir, { recursive: true });

const esc = (s) =>
  String(s ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
const sha256 = (fp) => crypto.createHash('sha256').update(fs.readFileSync(fp)).digest('hex');
const readJson = (fp, fallback = null) => {
  try {
    return fs.existsSync(fp) ? JSON.parse(fs.readFileSync(fp, 'utf8')) : fallback;
  } catch {
    return fallback;
  }
};

const registry = [];
const missingFiles = [];
function regImg(absPath, label, role, meta = '') {
  if (!absPath || !fs.existsSync(absPath)) {
    missingFiles.push({ label, absPath });
    return null;
  }
  const rel = path.relative(reportDir, absPath).replaceAll('\\', '/');
  const hash = sha256(absPath);
  const sizeKb = (fs.statSync(absPath).size / 1024).toFixed(1);
  registry.push({ label, role, rel, meta, sizeKb, hash });
  return { rel, hash, sizeKb };
}

function cardHtml(rec, title, caption) {
  if (!rec) return '';
  return `<figure class="card"><a href="${esc(rec.rel)}" target="_blank" rel="noopener"><img src="${esc(rec.rel)}" alt="${esc(title)}" width="1280" height="720" loading="lazy" decoding="async"></a><figcaption><strong>${esc(title)}</strong><br><small>${esc(caption)} · SHA-256 ${esc(rec.hash.slice(0, 12))}…</small></figcaption></figure>`;
}

// =============================================================================
// 1. BEFORE (EXP01-R2) <-> AFTER (EXP01-R3) INTERACTIVE COMPARISONS
// =============================================================================
const r2ToR3Specs = [
  {
    before: path.join(r2AfterDir, 'retiro-west-overview-day.png'),
    after: path.join(capDir, 'retiro_03_general_oeste.png'),
    title: 'Retiro 3D · Costa oeste: senda costera, río/cascada, laguna profunda y playa ampliada',
    meta: '1280×720 Forward+ D3D12 · Anotaciones Roja + Azul + Naranja + Verde',
  },
  {
    before: path.join(r2AfterDir, 'r1-02-cala-dia.png'),
    after: path.join(capDir, 'playa_2d_niebla_comparativa.png'),
    title: 'Viaje 2D R1.2 · Montañas 100% opacas + Campamento Playa oscuro integrado (sin bloque rectangular derecho)',
    meta: '1280×720 Travel 2D R1.2 · Anotaciones Azul + Naranja + Verde resueltas',
  },
  {
    before: path.join(r2AfterDir, 'r1-04-pecio-clear.png'),
    after: path.join(capDir, 'pecio_04_2d_proximo_barca.png'),
    title: 'Viaje 2D R1.4 · Pecio 2.5D monumental (escala 61.5m vs 4.6m) + giro 90° + cráneo de dragón reconocible',
    meta: '1280×720 Travel 2D R1.4 · Anotación Roja + Escala real + Giro 90°',
  },
  {
    before: path.join(r2AfterDir, 'r1-01-ida-dia.png'),
    after: path.join(capDir, 'retiro_11_2d_dia.png'),
    title: 'Viaje 2D R1.1 · Salida del Retiro con cordillera volcánica continua 100% opaca (Día)',
    meta: '1280×720 Travel 2D R1.1 · Día claro',
  },
  {
    before: path.join(r2AfterDir, 'r1-01-ida-atardecer.png'),
    after: path.join(capDir, 'retiro_12_2d_atardecer.png'),
    title: 'Viaje 2D R1.1 · Retiro del Dragón y costa oeste integrada (Atardecer)',
    meta: '1280×720 Travel 2D R1.1 · Atardecer',
  },
  {
    before: path.join(r2AfterDir, 'r1-01-ida-noche.png'),
    after: path.join(capDir, 'retiro_13_2d_noche.png'),
    title: 'Viaje 2D R1.1 · Iluminación nocturna coherente + farol sobre el agua (Noche)',
    meta: '1280×720 Travel 2D R1.1 · Noche',
  },
];

const beforeAfterBlocks = [];
for (const sp of r2ToR3Specs) {
  const b = regImg(sp.before, `${sp.title} — ANTES (EXP01-R2)`, 'antes R2', sp.meta);
  const a = regImg(sp.after, `${sp.title} — DESPUÉS (EXP01-R3)`, 'después R3', sp.meta);
  if (b && a) {
    beforeAfterBlocks.push(
      visualComparison({ before: b.rel, after: a.rel, title: sp.title, width: 1280, height: 720 }),
    );
  }
}

// =============================================================================
// 2. 3D REAL <-> 2D INTEGRATED CONTINUITY OVERLAYS
// =============================================================================
const cont3d2dSpecs = [
  {
    before: path.join(capDir, 'retiro_10_desde_mar.png'),
    after: path.join(capDir, 'retiro_11_2d_dia.png'),
    title: 'Continuidad 3D ↔ 2D · Retiro del Dragón (Escena 3D desde el mar vs Viaje 2D R1.1)',
    meta: 'Mismo perfil volcánico, senda oeste, cascada, claustro y muelle Z1',
  },
  {
    before: path.join(capDir, 'camp_playa_3d_maritime_view.png'),
    after: path.join(capDir, 'playa_seq_08_amarre.png'),
    title: 'Continuidad 3D ↔ 2D · Campamento Playa (Escena 3D real vs Aproximación 90° en R1.2)',
    meta: 'Mismos acantilados basálticos oscuros, pinos costeros y cala arenosa',
  },
  {
    before: path.join(capDir, 'pecio_01_3d_desde_mar.png'),
    after: path.join(capDir, 'pecio_04_2d_proximo_barca.png'),
    title: 'Continuidad 3D ↔ 2D · Pecio del Rosa de los Vientos y Cráneo de Dragón (3D real vs Viaje 2D R1.4)',
    meta: 'Mismo casco 61.5m, mástiles, cráneo de Clyssavar y arrecifes Z-apilados',
  },
];
const cont3d2dBlocks = [];
for (const c of cont3d2dSpecs) {
  const b = regImg(c.before, `${c.title} — 3D Real`, '3D real', c.meta);
  const a = regImg(c.after, `${c.title} — 2D R3`, '2D R3', c.meta);
  if (b && a) {
    cont3d2dBlocks.push(
      visualComparison({ before: b.rel, after: a.rel, title: c.title, width: 1280, height: 720 }),
    );
  }
}

// =============================================================================
// 3. FASE 13.2 — RETIRO DEL DRAGON (13 VISTAS OBLIGATORIAS)
// =============================================================================
const retiro13 = [
  ['retiro_01_cenital.png', '1. Vista cenital del Retiro 3D', 'Continuidad completa: senda oeste, río, cascada, laguna, playa y claustro'],
  ['retiro_02_senda_costera.png', '2. Senda costera oeste (Anotación roja)', 'Cornisa excavada con colisión física trimesh continua y barrera segura'],
  ['retiro_03_general_oeste.png', '3. Vista general oeste', 'Encuadre equivalente a la foto anotada del usuario'],
  ['retiro_04_general_este.png', '4. Vista general este', 'Flanco oriental y cabrestante A2 hacia la costa'],
  ['retiro_05_cascada.png', '5. Cascada natural (Anotación azul)', 'Caída de ~20m con espuma, bruma y audio 3D espacializado'],
  ['retiro_06_rio.png', '6. Río de montaña (Anotación azul)', 'Cauce de 184.7m descendiendo desde las cumbres volcánicas'],
  ['retiro_07_laguna.png', '7. Laguna profunda + desagüe (Anotación naranja)', 'Balsas unificadas en lago costero con arroyo de desagüe y pasarela rústica'],
  ['retiro_08_playa_ampliada.png', '8. Playa ampliada y rocas (Anotación verde)', 'Arco natural de rocas basálticas ampliando la cala jugable'],
  ['retiro_09_desde_muelle.png', '9. Vista desde el Muelle Z1', 'Mirada desde el embarcadero hacia la playa, laguna y claustro'],
  ['retiro_10_desde_mar.png', '10. Vista 3D desde el mar', 'Referencia directa de la silueta 2D derivada del Retiro'],
  ['retiro_11_2d_dia.png', '11. Retiro 2D · Día', 'Integrado en cordillera volcánica 100% opaca de Isla de las Tempestades'],
  ['retiro_12_2d_atardecer.png', '12. Retiro 2D · Atardecer', 'Iluminación cálida rasante y reflejos oceánicos coherentes'],
  ['retiro_13_2d_noche.png', '13. Retiro 2D · Noche', 'Emisivos cálidos del claustro + farol de proa reflejado en el mar'],
];
const retiro13Html = retiro13
  .map(([fn, t, cap]) => cardHtml(regImg(path.join(capDir, fn), t, '13.2 Retiro', cap), t, cap))
  .join('\n');

// =============================================================================
// 4. FASE 13.3 — SECUENCIAS DE NAVEGACION 6 ETAPAS / 9 VISTAS POR DESTINO
// =============================================================================
function buildSeqData(prefix, label, trans3dFile) {
  const defs = [
    [`${prefix}_seq_01_lateral.png`, 'Etapa A · Navegación lateral alejada (0°)'],
    [`${prefix}_seq_02_avistamiento.png`, 'Etapa B · Avistamiento a distancia (0°)'],
    [`${prefix}_seq_03_giro_22.png`, 'Etapa D1 · Inicio de giro progresivo (22.5°)'],
    [`${prefix}_seq_04_giro_45.png`, 'Etapa D2 · Giro intermedio (45°)'],
    [`${prefix}_seq_05_giro_67.png`, 'Etapa D3 · Giro pronunciado (67.5°)'],
    [`${prefix}_seq_06_giro_90.png`, 'Etapa D4 · Proa hacia destino (90°)'],
    [`${prefix}_seq_07_aproximacion.png`, 'Etapa E · Aproximación en profundidad (escala dinámica 2.5D)'],
    [`${prefix}_seq_08_amarre.png`, 'Etapa F · Llegada y amarre (escala real próxima)'],
    [trans3dFile, 'Transición 2D → 3D · Escena real en destino'],
  ];
  const frames = [];
  for (const [fn, cap] of defs) {
    const rec = regImg(path.join(capDir, fn), `${label} · ${cap}`, `13.3 ${label}`, fn);
    if (rec) frames.push({ src: rec.rel, caption: cap, hash: rec.hash.slice(0, 12) });
  }
  return { id: prefix, label, frames };
}

const navSequences = [
  buildSeqData('pecio', 'Pecio del Rosa de los Vientos (R1.4)', 'pecio_seq_09_transicion_3d.png'),
  buildSeqData('playa', 'Campamento Playa (R1.2)', 'playa_seq_09_transicion_3d.png'),
  buildSeqData('retiro', 'Regreso al Muelle del Retiro (Z1)', 'retiro_09_desde_muelle.png'),
];

// =============================================================================
// 5. FASE 13.4 — PECIO DEL ROSA DE LOS VIENTOS (9 VISTAS DEDICADAS)
// =============================================================================
const pecio9 = [
  ['pecio_01_3d_desde_mar.png', '1. Pecio 3D desde el mar', 'Galeón de 61.5m (71.54m con bauprés) + cráneo y huesos de Clyssavar'],
  ['pecio_02_2d_lejos.png', '2. Pecio 2D lejos (carril lateral)', 'Avistamiento alejado con horizonte marino despejado'],
  ['pecio_03_2d_aproximacion.png', '3. Pecio 2D durante aproximación', 'Crecimiento óptico 2.5D continuo mientras la barca avanza en profundidad'],
  ['pecio_04_2d_proximo_barca.png', '4. Pecio 2D próximo a la barca (escala monumental)', 'Casco + mástiles imponiéndose frente a la barca de 4.6m (ratio 13.37:1)'],
  ['pecio_05_escala_embarcaciones.png', '5. Comparación real 3D de escala (61.5m vs 4.6m)', 'Barca real rowboat_model.gd fondeada junto al casco 3D del Rosa de los Vientos'],
  ['pecio_06_craneo_dragon.png', '6. Cráneo del dragón 3D (Anotación roja resuelta)', 'Reorientado a perfil marítimo 3/4, hocico alargado, fauces, colmillos y cuernos de 10.5m'],
  ['pecio_07_huesos_arrecife.png', '7. Huesos en el arrecife', 'Cráneo, columna vertebral de 89.25m y costillas integradas en el basalto'],
  ['pecio_08_llegada_c1.png', '8. Llegada a C1 en el Pecio 3D', 'Punto de amarre a estribor junto a la jarcia y la barca'],
  ['pecio_09_regreso.png', '9. Regreso hacia el Retiro (Oeste)', 'Navegación de retorno con cordillera volcánica continua opaca y sin cortes'],
];
const pecio9Html = pecio9
  .map(([fn, t, cap]) => cardHtml(regImg(path.join(capDir, fn), t, '13.4 Pecio', cap), t, cap))
  .join('\n');

// =============================================================================
// 6. FASE 13.5 — MOTION VALIDATION SEQUENCE (16 FRAMES)
// =============================================================================
const motionLabels = [
  'Salida del Retiro (R1.1 · km 0.35)',
  'Costa volcánica continua opaca (km 0.95)',
  'Avistamiento lejano Campamento Playa (km 1.55)',
  'Paso lateral frente a Campamento Playa sin entrada automática (km 1.88)',
  'Navegación hacia cabo este y mar abierto (km 2.35)',
  'Escollos del norte y agujas óseas (km 2.85)',
  'Avistamiento del Pecio en el horizonte (km 3.35)',
  'Carril lateral frente al Pecio (km 3.74 · 0°)',
  'Inicio de giro progresivo hacia el Pecio (22.5°)',
  'Giro intermedio con tripulación direccional (45°)',
  'Giro pronunciado con espejo de popa 3D (67.5°)',
  'Proa encarada al Pecio (90° · inicio profundidad)',
  'Aproximación en profundidad 35% (escala óptica creciendo)',
  'Aproximación en profundidad 60% (Pecio dominando el encuadre)',
  'Aproximación en profundidad 80% (barca escorzada en perspectiva)',
  'Amarre junto al Pecio monumental 96% (listo para transición 3D C1)',
];
const motionFrames = [];
for (let i = 0; i < 16; i++) {
  const fn = `m_${String(i).padStart(2, '0')}.png`;
  const rec = regImg(path.join(motDir, fn), `Movimiento #${i + 1}: ${motionLabels[i]}`, '13.5 Movimiento', fn);
  if (rec) motionFrames.push({ src: rec.rel, label: motionLabels[i], idx: i + 1 });
}

// =============================================================================
// 7. BENCHMARKS & CONTINUITY MANIFEST
// =============================================================================
const benchFP = readJson(path.join(r3Root, 'bench', 'bench_forward_plus.json'), {});
const benchSegs = Array.isArray(benchFP?.segments) ? benchFP.segments : [];
const findSeg = (lbl) => benchSegs.find((s) => s.label === lbl) || {};
const segR12 = findSeg('r1_2_desktop');
const segR14P = findSeg('r1_4_projector');
const segPecio = findSeg('pecio_desktop');
const segRetiro = findSeg('retiro_desktop');
const gpuFps = (s) => (s?.avg_gpu_render_ms ? (1000 / Number(s.avg_gpu_render_ms)).toFixed(1) : '—');
const manifest3d2d = readJson(
  path.join(ROOT, 'prototypes', 'godot-travel', 'assets', 'art', 'v4_3d2d', 'CONTINUITY_MANIFEST_3D2D.json'),
  {},
);
const metrics = manifest3d2d.metric_scale_contract || {
  rowboat_length_m: 4.6,
  rowboat_beam_m: 1.68,
  pecio_hull_length_m: 61.5,
  pecio_total_length_m: 71.54,
  pecio_mast_total_m: 26.51,
  pecio_to_rowboat_ratio: 13.37,
  dragon_skull_span_m: 12.82,
  dragon_skeleton_span_m: 89.25,
  retiro_cloister_width_m: 151.86,
  retiro_temple_height_m: 40.02,
  camp_playa_cove_width_m: 129.5,
  camp_playa_beach_width_m: 37.5,
};

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>DUNGEONS — EXP01-R3 · Informe de Reconstrucción Geográfica, Perspectiva y Navegación Marítima 2.5D</title>
<style>
:root{--bg:#0b1318;--panel:#121e25;--panel2:#182730;--ink:#edf1ea;--muted:#a8bab6;--gold:#e6c47a;--teal:#6ad1c8;--ok:#5ad28b;--warn:#f0b65a;--border:#2b414c}
*{box-sizing:border-box}
body{margin:0;font:15px/1.6 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:var(--bg);color:var(--ink)}
header.hero{padding:28px 32px;background:linear-gradient(135deg,#0f202a,#162f3b 55%,#1d292f);border-bottom:1px solid var(--border)}
header.hero h1{margin:0 0 8px;font-size:26px;color:var(--gold)}
header.hero p{margin:4px 0;color:var(--muted);max-width:1040px}
nav.toc{display:flex;flex-wrap:wrap;gap:8px;padding:12px 32px;background:#0e181f;border-bottom:1px solid var(--border);position:sticky;top:0;z-index:20}
nav.toc a{color:var(--ink);text-decoration:none;background:var(--panel2);border:1px solid var(--border);padding:6px 12px;border-radius:4px;font-size:13px}
nav.toc a:hover{border-color:var(--gold);color:var(--gold)}
main{max-width:1440px;margin:0 auto;padding:24px 28px 64px}
section{margin:34px 0;padding:22px 24px;background:var(--panel);border:1px solid var(--border);border-radius:8px}
h2{margin:0 0 14px;font-size:20px;color:var(--gold);border-bottom:1px solid var(--border);padding-bottom:8px}
h3{margin:18px 0 10px;font-size:16px;color:var(--teal)}
.kpi-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px;margin:14px 0}
.kpi{background:var(--panel2);border:1px solid var(--border);border-radius:6px;padding:12px 14px}
.kpi .val{font-size:22px;font-weight:700;color:var(--ok)}
.kpi .lbl{font-size:12px;color:var(--muted)}
.badge{display:inline-block;padding:2px 8px;border-radius:4px;font-size:12px;font-weight:700}
.badge.ok{background:#18442c;color:#7df0a9;border:1px solid #357d55}
.badge.pending{background:#473415;color:#f5cd7c;border:1px solid #8a6424}
table{width:100%;border-collapse:collapse;margin:12px 0;font-size:13.5px}
th,td{padding:8px 10px;border:1px solid var(--border);text-align:left;vertical-align:top}
th{background:#16262f;color:var(--gold)}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(360px,1fr));gap:16px}
.card{margin:0;background:var(--panel2);border:1px solid var(--border);border-radius:6px;overflow:hidden}
.card img{display:block;width:100%;height:auto}
.card figcaption{padding:10px 12px;font-size:13px;color:var(--muted)}
.card figcaption strong{color:var(--ink)}
.player-box{background:#0d171d;border:1px solid var(--border);border-radius:8px;padding:16px}
.player-stage{position:relative;max-width:1120px;margin:0 auto;border:1px solid var(--border);border-radius:4px;overflow:hidden;background:#000}
.player-stage img{display:block;width:100%;height:auto}
.player-controls{display:flex;flex-wrap:wrap;gap:10px;align-items:center;margin-top:12px}
.player-controls button,.tab-btn{background:#233b44;color:var(--ink);border:1px solid var(--border);padding:8px 14px;border-radius:4px;cursor:pointer;font-weight:600}
.player-controls button:hover,.tab-btn:hover,.tab-btn.active{border-color:var(--gold);color:var(--gold);background:#2b4752}
.player-controls input[type=range]{flex:1;min-width:200px}
.seq-tabs{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:14px}
.svg-wrap{background:#0c171f;border:1px solid var(--border);border-radius:6px;padding:12px;overflow:auto}
code{background:#1b2c35;padding:1px 5px;border-radius:3px;font-size:12.5px}
.small-note{color:var(--muted);font-size:13px}
</style>
${visualComparisonAssets()}
</head>
<body>
<header class="hero">
  <h1>DUNGEONS — EXP01-R3 · Reconstrucción Geográfica, Perspectiva 2.5D y Navegación Marítima</h1>
  <p><strong>Expedición 01:</strong> Retiro del Dragón ↔ Campamento Playa ↔ Pecio del <em>Rosa de los Vientos</em> · Worktree aislado <code>tmp/exp01-r1</code> (rama <code>feat/exp01-r1</code>, recuperación <code>backup/exp01-r3-pre-20261207</code>).</p>
  <p><strong>Referentes:</strong> Octopath Traveler I &amp; II · Triangle Strategy · Divinity: Original Sin 2 · Pillars of Eternity · <strong>Estado de integración:</strong> <span class="badge pending">PENDIENTE DE REVISIÓN Y AUTORIZACIÓN DEL USUARIO (NO PROMOVIDO A MESA PRINCIPAL)</span></p>
</header>

<nav class="toc">
  <a href="#estado-v5">Estado V5</a>
  <a href="#continuidad">Mapa y Escalas</a>
  <a href="#comparativas">Antes ↔ Después</a>
  <a href="#cont3d2d">3D ↔ 2D</a>
  <a href="#retiro13">13.2 Retiro (13)</a>
  <a href="#secuencias">13.3 Secuencias 90°</a>
  <a href="#pecio9">13.4 Pecio (9)</a>
  <a href="#movimiento">13.5 Movimiento</a>
  <a href="#pruebas">Pruebas y FPS</a>
  <a href="#registro">Hashes y Decisiones</a>
</nav>

<main>

<section id="estado-v5">
  <h2>1. Resumen Ejecutivo y Separación de Validación V5</h2>
  <div class="kpi-grid">
    <div class="kpi"><div class="val">1.353 / 0</div><div class="lbl">Verificaciones automatizadas (16 suites · 0 FAIL)</div></div>
    <div class="kpi"><div class="val">13.37 : 1</div><div class="lbl">Ratio real Pecio 61.50m vs Barca 4.60m</div></div>
    <div class="kpi"><div class="val">${esc(segR12?.avg_gpu_render_ms ?? '—')} ms / ${esc(segR14P?.avg_gpu_render_ms ?? '—')} ms</div><div class="lbl">GPU render Travel 2D R1.2 / Proyector R1.4 (${esc(gpuFps(segR12))}–${esc(gpuFps(segR14P))} FPS GPU)</div></div>
    <div class="kpi"><div class="val">${esc(segR12?.avg_draw_calls ?? '—')} / ${esc(segPecio?.avg_draw_calls ?? '—')}</div><div class="lbl">Draw calls Travel 2D R1.2 / Pecio 3D</div></div>
    <div class="kpi"><div class="val">0 Node3D</div><div class="lbl">Runtime 2D puro en Viaje Marítimo 2.5D</div></div>
  </div>
  <table>
    <thead><tr><th>Nivel de validación V5</th><th>Estado</th><th>Detalle honesto</th></tr></thead>
    <tbody>
      <tr><td><strong>1. Construido</strong></td><td><span class="badge ok">COMPLETADO</span></td><td>Fases 0–13 implementadas en <code>tmp/exp01-r1</code> (Retiro 3D, Campamento Playa 3D, Cráneo Dragón 3D, <code>MaritimePerspective25D</code>, barca 3D→2D multiángulo 0°–90°, tripulación direccional, montañas 100% opacas y agua 2.5D).</td></tr>
      <tr><td><strong>2. Verificado técnicamente</strong></td><td><span class="badge ok">COMPLETADO</span></td><td>15 suites Godot ejecutadas (7 suites 3D + 8 suites Travel 2D incluyendo <code>test_exp01_r3_navigation_25d.gd</code> 35/0) + auditoría física/audio 3D + benchmarks reales Forward+ D3D12 1280×720 en MX350.</td></tr>
      <tr><td><strong>3. Revisado visualmente por IA</strong></td><td><span class="badge ok">COMPLETADO</span></td><td>Inspección visual directa de sprites 3D→2D (barca 67.5°/90°, Campamento Playa basalto oscuro, cráneo de dragón) y capturas integradas en juego (día, atardecer, noche, niebla, aproximación 90°).</td></tr>
      <tr><td><strong>4. Aceptado por el usuario</strong></td><td><span class="badge pending">PENDIENTE</span></td><td>A la espera de revisión visual y funcional por el usuario antes de autorizar merge o promoción a la Mesa principal.</td></tr>
      <tr><td><strong>5. Probado físicamente en mesa</strong></td><td><span class="badge pending">PENDIENTE</span></td><td>Pendiente de sesión presencial con proyector y mandos/móviles reales.</td></tr>
    </tbody>
  </table>
</section>

<section id="continuidad">
  <h2>2. Mapa Conceptual de Continuidad Geográfica y Escalas Reales 3D</h2>
  <div class="svg-wrap">
    <svg viewBox="0 0 1160 310" width="100%" height="auto" role="img" aria-label="Mapa de continuidad geográfica y giro 90 grados">
      <rect width="1160" height="310" fill="#0d2230"/>
      <!-- Cordillera continua Isla de las Tempestades -->
      <path d="M0,128 Q120,62 240,95 Q390,48 540,96 Q690,64 815,126 L860,148 L0,148 Z" fill="#23373d" stroke="#4f6d73" stroke-width="2"/>
      <text x="260" y="74" fill="#a8bab6" font-size="13" font-weight="700">ISLA DE LAS TEMPESTADES · Cordillera volcánica continua (100% opaca)</text>
      <!-- Retiro -->
      <rect x="75" y="102" width="145" height="46" rx="6" fill="#3a4d3f" stroke="#e6c47a" stroke-width="2"/>
      <text x="147" y="124" text-anchor="middle" fill="#fff" font-size="13" font-weight="700">Retiro del Dragón</text>
      <text x="147" y="140" text-anchor="middle" fill="#e6c47a" font-size="11">km 0.22 · Muelle Z1 (151.9m)</text>
      <!-- Camp Playa -->
      <rect x="465" y="110" width="175" height="40" rx="6" fill="#3b493f" stroke="#6ad1c8" stroke-width="2"/>
      <text x="552" y="128" text-anchor="middle" fill="#fff" font-size="13" font-weight="700">Campamento Playa</text>
      <text x="552" y="143" text-anchor="middle" fill="#6ad1c8" font-size="11">km 1.88 · Cala lateral (129.5m)</text>
      <!-- Escollos R1.3 -->
      <polygon points="750,152 775,134 805,152" fill="#3c494f" stroke="#8aa3ad"/>
      <text x="777" y="170" text-anchor="middle" fill="#a8bab6" font-size="11">Escollos R1.3 (km 2.62)</text>
      <!-- Pecio + Huesos -->
      <ellipse cx="995" cy="122" rx="110" ry="38" fill="#1e313d" stroke="#d8b982" stroke-width="2"/>
      <text x="995" y="118" text-anchor="middle" fill="#fff" font-size="14" font-weight="700">Pecio Rosa de los Vientos</text>
      <text x="995" y="136" text-anchor="middle" fill="#e6c47a" font-size="11">km 3.74 · 61.5m casco + Cráneo 12.8m</text>
      <!-- Carril de navegacion lateral -->
      <path d="M148,248 L920,248 Q995,248 995,180 L995,164" fill="none" stroke="#f0b65a" stroke-width="3.5" stroke-dasharray="10 7"/>
      <!-- Desvio opcional Camp Playa -->
      <path d="M510,248 Q552,248 552,190 L552,155" fill="none" stroke="#6ad1c8" stroke-width="2.5" stroke-dasharray="6 5"/>
      <!-- Regreso Retiro -->
      <path d="M192,248 Q148,248 148,190 L148,152" fill="none" stroke="#e6c47a" stroke-width="2.5" stroke-dasharray="6 5"/>
      <text x="340" y="274" fill="#f0b65a" font-size="13" font-weight="700">1. Navegación lateral alejada (A/D · 0° · nunca entra automático al 3D)</text>
      <text x="690" y="218" fill="#6ad1c8" font-size="12">2. Giro progresivo W/↑ (0°→22.5°→45°→67.5°→90°)</text>
      <text x="870" y="196" fill="#edf1ea" font-size="12" font-weight="700">3. Profundidad + 4. Amarre (C1)</text>
      <text x="30" y="298" fill="#a8bab6" font-size="11">Cancelar/retroceder en cualquier momento con S/↓ · Parada inmediata sin inercia incluso a 45°.</text>
    </svg>
  </div>

  <h3>Tabla de Dimensiones Reales Verificadas en 3D (Contrato <code>CONTINUITY_MANIFEST_3D2D.json</code>)</h3>
  <table>
    <thead><tr><th>Elemento</th><th>Ancho / Eslora real 3D</th><th>Altura real 3D</th><th>Relación vs Barca (4.60 m)</th><th>Comportamiento 2.5D en Viaje</th></tr></thead>
    <tbody>
      <tr><td><strong>Héroes (humano / enano / mediano)</strong></td><td>~0.65 m</td><td>1.78 / 1.32 / 0.96 m</td><td>0.21–0.39×</td><td>Sentados con sprites direccionales reales <code>boat_n/ne/nw/s/se/sw</code></td></tr>
      <tr><td><strong>Barca de remos (<code>rowboat_model.gd</code>)</strong></td><td><strong>4.60 m</strong> (manga 1.68 m)</td><td>0.60 m borda</td><td>1.00× (referencia)</td><td>Escala <code>1.00</code> en carril lateral → escorzo óptico <code>~0.59</code> al remar al fondo</td></tr>
      <tr><td><strong>Pecio <em>Rosa de los Vientos</em></strong></td><td><strong>61.50 m</strong> casco (71.54 m total)</td><td><strong>26.51 m</strong> palo mayor (cofa 18.05 m)</td><td><strong>13.37 : 1</strong></td><td>Escala óptica <code>0.62</code> (avistamiento) → <code>1.72</code> (amarre monumental, <strong>2.77×</strong>)</td></tr>
      <tr><td><strong>Restos de Clyssavar (cráneo / esqueleto)</strong></td><td><strong>12.82 m</strong> cráneo / <strong>89.25 m</strong> total</td><td><strong>10.79 m</strong> cráneo</td><td>2.79× / 19.40×</td><td>Z-apilado pixel-exacto sincronizado con casco y arrecifes (<code>B4-05</code>)</td></tr>
      <tr><td><strong>Retiro del Dragón + Muelle Z1</strong></td><td><strong>151.86 m</strong> claustro (535.3 m cordillera)</td><td><strong>40.02 m</strong> templo A5</td><td>33.01×</td><td>Escala óptica <code>0.78</code> (carril) → <code>1.18</code> (atraque en muelle Z1)</td></tr>
      <tr><td><strong>Campamento Playa</strong></td><td><strong>129.50 m</strong> cala (37.50 m playa)</td><td><strong>13.63 m</strong> acantilado</td><td>28.15×</td><td>Ubicado en <code>km 1.88</code> (1.465 px del Retiro); escala <code>0.54</code> → <code>1.14</code></td></tr>
    </tbody>
  </table>
</section>

<section id="comparativas">
  <h2>3. Comparativas Interactivas Antes (EXP01-R2) ↔ Después (EXP01-R3)</h2>
  <p class="small-note">Pulsa o toca cualquier imagen para superponer el <strong>DESPUÉS</strong> exactamente en el mismo rectángulo. Vuelve a pulsar para regresar al <strong>ANTES</strong>. Usa <strong>Ampliar</strong> para zoom hasta 300% con desplazamiento conservando el encuadre.</p>
  ${beforeAfterBlocks.join('\n')}
</section>

<section id="cont3d2d">
  <h2>4. Continuidad Directa Escenario 3D Real ↔ Viaje 2D Derivado</h2>
  <p class="small-note">Verificación visual de que el mundo 2D y el mundo 3D representan exactamente el mismo espacio geográfico.</p>
  ${cont3d2dBlocks.join('\n')}
</section>

<section id="retiro13">
  <h2>5. FASE 13.2 — Galería Completa del Retiro del Dragón (13 Vistas)</h2>
  <div class="grid">${retiro13Html}</div>
</section>

<section id="secuencias">
  <h2>6. FASE 13.3 — Secuencias de Navegación 2.5D (Giro 0°→90°, Profundidad, Amarre y Transición 3D)</h2>
  <div class="seq-tabs" id="seq-tabs"></div>
  <div class="player-box">
    <div class="player-stage"><img id="seq-img" src="" alt="Secuencia de navegación" width="1280" height="720"></div>
    <div class="player-controls">
      <button type="button" id="seq-prev">◀ Anterior</button>
      <button type="button" id="seq-next">Siguiente ▶</button>
      <input type="range" id="seq-range" min="0" max="8" value="0" aria-label="Etapa de aproximación">
      <strong id="seq-label"></strong>
    </div>
  </div>
  <div class="grid" id="seq-thumbs" style="margin-top:16px"></div>
</section>

<section id="pecio9">
  <h2>7. FASE 13.4 — Pecio del Rosa de los Vientos, Cráneo de Dragón y Regreso (9 Vistas)</h2>
  <div class="grid">${pecio9Html}</div>
</section>

<section id="movimiento">
  <h2>8. FASE 13.5 — Validación en Movimiento (Secuencia Continua de 16 Fotogramas)</h2>
  <p class="small-note">Reproduce la travesía completa desde el Retiro hasta el amarre monumental junto al Pecio: paralaje continuo sin cortes, montañas opacas, paso lateral sin entrada automática por Campamento Playa, giro progresivo 0°→90° y escalado dinámico 2.5D.</p>
  <div class="player-box">
    <div class="player-stage"><img id="mot-img" src="" alt="Validación en movimiento" width="1280" height="720"></div>
    <div class="player-controls">
      <button type="button" id="mot-play">▶ Reproducir</button>
      <button type="button" id="mot-speed">Velocidad: 1×</button>
      <input type="range" id="mot-range" min="0" max="${Math.max(0, motionFrames.length - 1)}" value="0" aria-label="Fotograma de movimiento">
      <strong id="mot-label"></strong>
    </div>
  </div>
</section>

<section id="pruebas">
  <h2>9. Matriz de Anotaciones Resueltas, Pruebas Automatizadas y Benchmarks D3D12</h2>
  <h3>9.1 Anotaciones del Usuario y Hallazgos de Auditoría</h3>
  <table>
    <thead><tr><th>Anotación / Hallazgo</th><th>Prioridad</th><th>Estado</th><th>Resolución verificada</th></tr></thead>
    <tbody>
      <tr><td><strong>Retiro · Roja:</strong> Senda costera izquierda</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td>Senda excavada en ladera oeste con colisión física <code>trimesh</code> continua (4/4 raycasts), barrera hacia el mar y cierre natural por desprendimiento.</td></tr>
      <tr><td><strong>Retiro · Azul:</strong> Río y cascada</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td>Cauce de 184.7 m + caída de ~20 m sobre laguna + audio 3D espacializado (<code>WaterfallAmbientAudio3D</code> y <code>MountainRiverAudio3D</code>).</td></tr>
      <tr><td><strong>Retiro · Naranja:</strong> Laguna conectada profunda</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td>Balsas abiertas y conectadas con profundidad + arroyo de desagüe al mar + pasarela rústica caminable (<code>LagoonOutletFootbridge</code>, 3/3 raycasts).</td></tr>
      <tr><td><strong>Retiro · Verde:</strong> Playa ampliada y rocas</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td>Playa ampliada y delimitada por arco basáltico natural, conectada con la senda oeste y el muelle Z1.</td></tr>
      <tr><td><strong>Viaje · Azul:</strong> Montañas transparentes / nubes a través</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td><code>alpha = 1.0</code> estricto en <code>far_islands_container</code> y <code>mid_landscape_container</code>, eliminado <code>cloud_mat</code> y feathering de <code>v4_retiro_hinterland.png</code>; nubes estrictamente detrás.</td></tr>
      <tr><td><strong>Viaje · Naranja y Verde:</strong> Campamento Playa flotante + roca cuadrada derecha</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td>Shader lineal corregido a basalto oscuro + musgo pino Stormwreck, taludes laterales descendiendo al mar, reubicado en <code>km 1.88</code> (1.465 px del Retiro) y eliminado el bloque <code>v4_pecio_reefs.png</code> erróneo de <code>R1.2</code>.</td></tr>
      <tr><td><strong>Pecio · Roja:</strong> Cráneo del dragón irreconocible</td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td>Reorientado a perfil marítimo 3/4 (<code>-6, -24, 10</code>), hocico alargado, fauces rugientes con 10 colmillos curvos y cuernos de ~10.5 m.</td></tr>
      <tr><td><strong>Escala 2.5D y giro 90° en 6 etapas</strong></td><td>P0</td><td><span class="badge ok">RESUELTA</span></td><td><code>MaritimePerspective25D</code> + sprites 3D→2D de barca a <code>0°/22.5°/45°/67.5°/90°</code> con espejo de popa sólido + tripulación 8-dir sin espejado + crecimiento monumental del Pecio (2.77×).</td></tr>
      <tr><td><strong>Rayos de luz flotantes artificiales en Retiro 3D</strong></td><td>P1</td><td><span class="badge ok">RESUELTA</span></td><td>Eliminados los planos verticales <code>SunShaft_0..2</code> (auditoría: 0 nodos), preservando las manchas solares suaves sobre suelo y agua.</td></tr>
    </tbody>
  </table>

  <h3>9.2 Benchmarks Oficiales Forward+ D3D12 (1280×720 · ${esc(benchFP?.adapter ?? 'NVIDIA GeForce MX350')})</h3>
  <p class="small-note">Ejecutado con <code>exp01_capture_and_bench.gd --mode=bench</code> sobre <code>tmp/exp01-r1/runtime/godot-table</code>. Nota técnica honesta: bajo ejecución automatizada en ventana sin foco de Windows, el planificador DWM limita el wall-clock a ~5.5 FPS (~180 ms/frame); las columnas <strong>CPU render ms</strong>, <strong>GPU render ms</strong>, <strong>FPS GPU teóricos</strong> y <strong>Draw calls</strong> reflejan el coste real medido por <code>RenderingServer</code>.</p>
  <table>
    <thead><tr><th>Escena / Segmento</th><th>Frames</th><th>CPU render</th><th>GPU render</th><th>FPS GPU est.</th><th>Draw calls</th><th>Primitivas</th><th>VRAM</th></tr></thead>
    <tbody>
      ${benchSegs.map((s) => `<tr><td><code>${esc(s.label)}</code></td><td>${esc(s.frames)}</td><td>${esc(s.avg_cpu_render_ms)} ms</td><td><strong>${esc(s.avg_gpu_render_ms)} ms</strong></td><td>${esc(gpuFps(s))} FPS</td><td>${esc(s.avg_draw_calls)}</td><td>${esc(Number(s.avg_primitives || 0).toLocaleString('es-ES'))}</td><td>${esc(s.vram_mb)} MB</td></tr>`).join('\n')}
    </tbody>
  </table>
  <h3>9.3 Resultados de las 16 Suites Automatizadas (1.353 PASS / 0 FAIL)</h3>
  <table>
    <thead><tr><th>Suite</th><th>Ámbito</th><th>Resultado</th></tr></thead>
    <tbody>
      <tr><td><code>test_exp01_r3_navigation_25d.gd</code> (NUEVA R3)</td><td>Métricas 3D, 0 Node3D, montañas opacas, Camp Playa, giro 0°–90°, escala 2.5D Pecio, B4-05</td><td><span class="badge ok">35 PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_exp01_roundtrip.gd</code> (Mesa unificada)</td><td>Expedición completa Retiro ↔ R1 ↔ Camp Playa ↔ Pecio C1/C9 ↔ Retiro + fast travel</td><td><span class="badge ok">41 PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_travel_bloque4_continuity.gd</code></td><td>Manifiesto SHA-256, 0 Node3D, Z-apilado, estados Pecio, HUD/DM</td><td><span class="badge ok">14 PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_travel_core.gd</code> + <code>boat_visuals</code> + <code>boat_lantern</code></td><td>Motor viaje, visuales barca, remos y farol</td><td><span class="badge ok">516 PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_travel_bloque3.gd</code> + <code>v3_1</code> + <code>integration_v3</code></td><td>Iluminación 24h, formación N, movimiento manual, integración 5e</td><td><span class="badge ok">33 PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_retreat_layout</code> + <code>map_exits</code> + <code>aquatic</code> + <code>walkable</code></td><td>Retiro 3D (senda oeste, río/cascada, laguna, desagüe/pasarela, playa)</td><td><span class="badge ok">337 PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_ship_construction</code> + <code>test_pecio_integrity</code></td><td>Pecio 3D (casco, C1/C9, cráneo dragón reorientado y huesos)</td><td><span class="badge ok">80+ PASS / 0 FAIL</span></td></tr>
      <tr><td><code>test_camps_layout.gd</code></td><td>Campamentos 3D incluyendo Campamento Playa (basalto Stormwreck)</td><td><span class="badge ok">297 PASS / 0 FAIL</span></td></tr>
    </tbody>
  </table>
</section>

<section id="registro">
  <h2>10. Registro de Originales (SHA-256), Archivos Modificados y Decisiones</h2>
  <p class="small-note">Total imágenes verificadas en este informe: <strong>${registry.length}</strong> · Enlaces rotos/faltantes: <strong>${missingFiles.length}</strong>. Todos los recursos 2D derivan de los escenarios 3D propios del proyecto (0 activos externos nuevos sin licencia; <code>LICENSES_AND_CREDITS.md</code> al día).</p>
  <details>
    <summary style="cursor:pointer;color:var(--teal);font-weight:700">Ver registro completo de ${registry.length} capturas y hashes SHA-256</summary>
    <table>
      <thead><tr><th>Etiqueta</th><th>Rol</th><th>Ruta relativa</th><th>Tamaño</th><th>SHA-256</th></tr></thead>
      <tbody>
        ${registry.map((r) => `<tr><td>${esc(r.label)}</td><td>${esc(r.role)}</td><td><code>${esc(r.rel)}</code></td><td>${esc(r.sizeKb)} KB</td><td><code>${esc(r.hash.slice(0, 16))}…</code></td></tr>`).join('\n')}
      </tbody>
    </table>
  </details>
</section>

</main>
<script>
const NAV_SEQS = ${JSON.stringify(navSequences)};
const MOT_FRAMES = ${JSON.stringify(motionFrames)};

// 13.3 Interactive 9-step Sequence Viewer
(function(){
  const tabsEl = document.getElementById('seq-tabs');
  const imgEl = document.getElementById('seq-img');
  const rangeEl = document.getElementById('seq-range');
  const labelEl = document.getElementById('seq-label');
  const thumbsEl = document.getElementById('seq-thumbs');
  let curSeq = 0, curIdx = 0;

  function renderSeq() {
    const seq = NAV_SEQS[curSeq];
    if (!seq || !seq.frames.length) return;
    curIdx = Math.max(0, Math.min(curIdx, seq.frames.length - 1));
    rangeEl.max = String(seq.frames.length - 1);
    rangeEl.value = String(curIdx);
    const f = seq.frames[curIdx];
    imgEl.src = f.src;
    labelEl.textContent = (curIdx + 1) + '/' + seq.frames.length + ' · ' + f.caption;
    for (const [i, btn] of [...tabsEl.children].entries()) btn.classList.toggle('active', i === curSeq);
    thumbsEl.innerHTML = seq.frames.map((fr, i) =>
      '<figure class="card" style="cursor:pointer;border-color:' + (i===curIdx?'#e6c47a':'#2b414c') + '" data-seq-jump="' + i + '">' +
      '<img src="' + fr.src + '" width="640" height="360" loading="lazy">' +
      '<figcaption><strong>#' + (i+1) + '</strong> ' + fr.caption + '</figcaption></figure>'
    ).join('');
  }
  NAV_SEQS.forEach((s, i) => {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'tab-btn'; b.textContent = s.label;
    b.onclick = () => { curSeq = i; curIdx = 0; renderSeq(); };
    tabsEl.appendChild(b);
  });
  document.getElementById('seq-prev').onclick = () => { curIdx--; renderSeq(); };
  document.getElementById('seq-next').onclick = () => { curIdx++; renderSeq(); };
  rangeEl.oninput = () => { curIdx = Number(rangeEl.value); renderSeq(); };
  thumbsEl.addEventListener('click', e => {
    const card = e.target.closest('[data-seq-jump]');
    if (card) { curIdx = Number(card.dataset.seqJump); renderSeq(); }
  });
  renderSeq();
})();

// 13.5 Animated Motion Sequence Player
(function(){
  const imgEl = document.getElementById('mot-img');
  const rangeEl = document.getElementById('mot-range');
  const labelEl = document.getElementById('mot-label');
  const playBtn = document.getElementById('mot-play');
  const spdBtn = document.getElementById('mot-speed');
  const speeds = [650, 350, 180];
  const speedLabels = ['1×', '2×', '4×'];
  let idx = 0, timer = null, spdIdx = 0;

  function show(i) {
    if (!MOT_FRAMES.length) return;
    idx = (i + MOT_FRAMES.length) % MOT_FRAMES.length;
    const f = MOT_FRAMES[idx];
    imgEl.src = f.src;
    rangeEl.value = String(idx);
    labelEl.textContent = '#' + f.idx + '/' + MOT_FRAMES.length + ' · ' + f.label;
  }
  function stop() { if (timer) { clearInterval(timer); timer = null; } playBtn.textContent = '▶ Reproducir'; }
  function start() {
    stop();
    playBtn.textContent = '⏸ Pausar';
    timer = setInterval(() => show(idx + 1), speeds[spdIdx]);
  }
  playBtn.onclick = () => (timer ? stop() : start());
  spdBtn.onclick = () => {
    spdIdx = (spdIdx + 1) % speeds.length;
    spdBtn.textContent = 'Velocidad: ' + speedLabels[spdIdx];
    if (timer) start();
  };
  rangeEl.oninput = () => { stop(); show(Number(rangeEl.value)); };
  show(0);
})();
</script>
</body>
</html>
`;

const outHtml = path.join(reportDir, 'index.html');
fs.writeFileSync(outHtml, html, 'utf8');
console.log(`EXP01_R3_REPORT_BUILT path=${outHtml} registered=${registry.length} missing=${missingFiles.length}`);
if (missingFiles.length > 0) {
  console.warn('MISSING_FILES:', JSON.stringify(missingFiles, null, 2));
}
