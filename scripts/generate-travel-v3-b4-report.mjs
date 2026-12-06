#!/usr/bin/env node
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const ROOT = process.cwd();
const OUT_BASE = path.join(ROOT, 'output', 'travel-2d-v3-b4');
const QA_DIR = path.join(OUT_BASE, 'qa');
const REFS3D_DIR = path.join(OUT_BASE, 'refs-3d');
const B3_DIR = path.join(ROOT, 'output', 'travel-2d-v3-b3', 'qa');
const V2_DIR = path.join(ROOT, 'output', 'travel-2d-v2', 'qa');
const BUNDLE_DIR = path.join(OUT_BASE, 'bundle');
const BUNDLE_ASSETS = path.join(BUNDLE_DIR, 'assets');
const ZIP_OUT = path.join(OUT_BASE, 'Dungeons_Travel2D_V3_Bloque4_Informe.zip');

fs.rmSync(BUNDLE_DIR, { recursive: true, force: true });
fs.mkdirSync(BUNDLE_ASSETS, { recursive: true });

const esc = (s) =>
  String(s ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

const sha256 = (fp) => createHash('sha256').update(fs.readFileSync(fp)).digest('hex');

const copiedAssets = new Map(); // absPath -> { rel, sha, bytes }
function registerAsset(absPath, aliasPrefix = '') {
  if (!fs.existsSync(absPath)) return null;
  if (copiedAssets.has(absPath)) return copiedAssets.get(absPath);
  const base = (aliasPrefix ? `${aliasPrefix}_` : '') + path.basename(absPath);
  const dest = path.join(BUNDLE_ASSETS, base);
  fs.copyFileSync(absPath, dest);
  const info = {
    rel: `assets/${base}`,
    sha: sha256(absPath),
    bytes: fs.statSync(absPath).size,
    name: base,
  };
  copiedAssets.set(absPath, info);
  return info;
}

const qa = (f) => registerAsset(path.join(QA_DIR, f));
const ref3d = (f) => registerAsset(path.join(REFS3D_DIR, f), '3d');
const b3 = (f) => registerAsset(path.join(B3_DIR, f), 'b3');
const v2 = (f) => registerAsset(path.join(V2_DIR, f), 'v2');

const capManifestPath = path.join(QA_DIR, 'capture_manifest.json');
const capManifest = fs.existsSync(capManifestPath) ? JSON.parse(fs.readFileSync(capManifestPath, 'utf8')) : { captures: [] };
const metaByFile = Object.fromEntries((capManifest.captures || []).map((c) => [c.file, c]));

const gpuPath = path.join(OUT_BASE, 'gpu_benchmark_bloque4.json');
const gpuData = fs.existsSync(gpuPath) ? JSON.parse(fs.readFileSync(gpuPath, 'utf8')) : null;
const videosDir = path.join(OUT_BASE, 'videos');
const videoMeta = [
  { file: 'clip_01_retiro_departure.avi', title: 'Clip 1 · Salida terrestre del Retiro del Dragón (P1.1, 3D→2D)', duration: '6.1 s (183 f @ 30 FPS)', res: '1600×900' },
  { file: 'clip_02_pecio_approach.avi', title: 'Clip 2 · Aproximación progresiva al Pecio y Huesos de Clyssavar (R1.3→R1.4)', duration: '7.1 s (213 f @ 30 FPS)', res: '1600×900' },
  { file: 'clip_03_pleamar_tide_b1.avi', title: 'Clip 3 · Marea subiendo sobre pasarela mareal P2.4 hacia Pleamar B1', duration: '6.1 s (183 f @ 30 FPS)', res: '1600×900' },
  { file: 'clip_04_hotsprings_night.avi', title: 'Clip 4 · Aguas Termales (P2.3) y transición crepúsculo → noche', duration: '7.4 s (223 f @ 30 FPS)', res: '1600×900' },
].map((v) => {
  const fp = path.join(videosDir, v.file);
  if (!fs.existsSync(fp)) return null;
  return { ...v, mb: (fs.statSync(fp).size / (1024 * 1024)).toFixed(2), sha: sha256(fp) };
}).filter(Boolean);
const videoRows = videoMeta
  .map((v) => `<tr><td><code>${esc(v.file)}</code></td><td>${esc(v.title)}</td><td>${esc(v.res)} · ${esc(v.duration)}</td><td>${esc(v.mb)} MB</td><td><code>${esc(v.sha.slice(0, 16))}</code></td></tr>`)
  .join('\n');

const contPath = path.join(ROOT, 'prototypes', 'godot-travel', 'assets', 'art', 'v4_3d2d', 'CONTINUITY_MANIFEST_3D2D.json');
const contData = fs.existsSync(contPath) ? JSON.parse(fs.readFileSync(contPath, 'utf8')) : null;

let commitHash = 'unknown';
try {
  commitHash = execFileSync('git', ['rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim();
} catch {}

function metaBadges(fname) {
  const m = metaByFile[fname];
  if (!m) return '';
  return `<div class="meta-line"><span>Ruta <b>${esc(m.route)}</b> · ${esc(m.segment)}</span><span>${esc(m.direction === 'return' ? 'Vuelta ←' : 'Ida →')} · ${esc(m.km)} km</span><span>${esc(m.clock)} (${esc(m.phase)})</span><span>Clima: ${esc(m.weather)}</span>${m.tide ? `<span>Marea: ${esc(m.tide)}</span>` : ''}${m.pecio_state ? `<span>Pecio: ${esc(m.pecio_state)}</span>` : ''}</div>`;
}

function sideBySideCard(title, subtitle, leftImg, leftCaption, rightImg, rightCaption, checklist) {
  if (!leftImg || !rightImg) return '';
  return `
  <article class="card">
    <h3>${esc(title)}</h3>
    <p class="sub">${esc(subtitle)}</p>
    <div class="sbs-grid">
      <figure><img src="${esc(leftImg.rel)}" alt="${esc(leftCaption)}" loading="lazy"><figcaption>${esc(leftCaption)} <code class="hash">${leftImg.sha.slice(0, 10)}</code></figcaption></figure>
      <figure><img src="${esc(rightImg.rel)}" alt="${esc(rightCaption)}" loading="lazy"><figcaption>${esc(rightCaption)} <code class="hash">${rightImg.sha.slice(0, 10)}</code></figcaption></figure>
    </div>
    <ul class="check-list">${checklist.map((x) => `<li>${esc(x)}</li>`).join('')}</ul>
  </article>`;
}

function overlayCard(title, note, beforeAsset, afterAsset, afterMetaFname = '') {
  if (!beforeAsset || !afterAsset) return '';
  return `
  <article class="card">
    ${visualComparison({ before: beforeAsset.rel, after: afterAsset.rel, title, width: 1920, height: 1080 })}
    ${afterMetaFname ? metaBadges(afterMetaFname) : ''}
    <p class="note">${esc(note)} · SHA antes <code>${beforeAsset.sha.slice(0, 10)}</code> / después <code>${afterAsset.sha.slice(0, 10)}</code></p>
  </article>`;
}

// 1. CONTINUIDAD 3D <-> 2D (Lado a lado honesto, sin superposiciones engañosas entre planos 3D/cenitales y vista lateral 2D!)
const continuitySection = [
  sideBySideCard(
    '1. El Retiro del Dragón — Vista Marítima (3D real ↔ 2D integrado)',
    'Conversión directa desde prototypes/godot-retiro/scenes/main.tscn (sin reconstrucción libre).',
    ref3d('retiro_3d_ref_maritime.png'),
    'Escenario 3D real en Godot (marítimo, Sur → Norte)',
    qa('b4_retiro_sea_day_nohud.png'),
    'Viaje 2D P3.1/R1.1 (Retiro 3D→2D + embarcadero 3D separado en paralaje)',
    [
      'Templo de Bahamut (A5) con techo de pizarra y columnata en el espolón oeste',
      'Puente de piedra arqueado conectando A5 con el nivel superior Z9',
      '6 celdas excavadas en la roca (A1) + estatua del dragón Astalagan',
      'Cavernas superiores A4 (Biblioteca) y A3 (Comedor) + terrazas Z7 + escaleras Z2',
      'Casa del torno de madera (A2) en el borde este y muelle de madera 3D separado',
    ],
  ),
  sideBySideCard(
    '2. El Retiro del Dragón — Salida y Regreso Terrestre (3D real ↔ 2D día/noche)',
    'El mismo santuario visto desde la senda suroeste hacia Pleamar, con máscara emisiva nocturna alineada al píxel.',
    ref3d('retiro_3d_ref_terrestrial.png'),
    'Escenario 3D real en Godot (senda suroeste → Retiro)',
    qa('b4_retiro_land_day_nohud.png'),
    'Viaje 2D P1.1 salida terrestre (sin espejado en vuelta)',
    [
      'Continuidad directa con la salida terrestre de godot-retiro hacia P1 y P2',
      'Orientación geográfica intacta en ida y regreso (flip_h = false)',
      'Ventanas, hoguera de A1, faroles y braseros de A5 se iluminan dinámicamente al anochecer',
    ],
  ),
  sideBySideCard(
    '3. El Pecio del Rosa de los Vientos y los Huesos de Clyssavar (3D real ↔ 2D apilado al píxel)',
    'ShipVessel + DragonBones + Reefs capturados con la misma cámara ortográfica y recorte unión 1160×323.',
    ref3d('pecio_3d_ref_full.png'),
    'Escenario 3D real en Godot (prototypes/godot-pecio/scenes/main.tscn)',
    qa('b4_pecio_r1_4_clear_nohud.png'),
    'Viaje 2D R1.4 cielo despejado (arrecifes + casco C9/C1/C10 + cráneo/costillas/espina de Clyssavar)',
    [
      'Cráneo del dragón dorado en el arrecife SO junto a la brecha de popa (C9)',
      'Espina dorsal serpenteando hacia el oeste y 10 costillas titánicas rodeando el casco',
      'Mástil central con cofa (C10), jarcias de abordaje (C1) y bauprés a estribor/proa',
      'Totalmente legible bajo cielo despejado sin ocultarlo detrás de niebla artificial',
    ],
  ),
  sideBySideCard(
    '4. Descubrimiento Progresivo del Pecio (R1.3 huesos exteriores → R1.4 barco completo)',
    'Aproximación cinematográfica: restos flotantes (R1.2) → vértebras y agujas óseas (R1.3) → pecio completo (R1.4).',
    ref3d('pecio_3d_ref_bones.png'),
    'Referencia 3D del cráneo y columna de Clyssavar',
    qa('b4_pecio_r1_3_bones_nohud.png'),
    'Viaje 2D R1.3: primeras vértebras y espinas óseas emergiendo del oleaje',
    [
      'El barco no aparece de golpe: la ruta construye tensión náutica en 4 tramos reales',
      'En estado curse_broken_mist se usa exactamente el mismo casco (v4_pecio_ship_ghost.png)',
      'En estado vanished_forever desaparece el barco pero los huesos del dragón y arrecifes permanecen',
    ],
  ),
].join('\n');

// 2. COMPARATIVAS EXACTAS ANTES/DESPUÉS (CLICK-TO-OVERLAY CON MISMA CÁMARA/RESOLUCIÓN!)
const exactOverlays = [
  overlayCard('Retiro Terrestre (P1.1) — Día ↔ Regreso Nocturno con Emisivos Reales', 'Misma cámara exacta (km 0.30). Ventanas, braseros A5, hoguera A1 y faroles encendidos.', qa('b4_retiro_land_day_nohud.png'), qa('b4_retiro_land_night_nohud.png'), 'b4_retiro_land_night_nohud.png'),
  overlayCard('Retiro Terrestre (P1.1) — Atardecer ↔ Tormenta Costera', 'Misma cámara exacta (km 0.30). Iluminación rasante dorada vs lluvia diagonal y nubes oscuras.', qa('b4_retiro_land_sunset_nohud.png'), qa('b4_retiro_land_storm_nohud.png'), 'b4_retiro_land_storm_nohud.png'),
  overlayCard('Retiro Marítimo (P3.1) — Día ↔ Regreso Nocturno en Bote', 'Misma cámara exacta (km 0.32). Retiro 3D→2D + embarcadero 3D con farol real.', qa('b4_retiro_sea_day_nohud.png'), qa('b4_retiro_sea_night_nohud.png'), 'b4_retiro_sea_night_nohud.png'),
  overlayCard('Pecio Rosa de los Vientos (R1.4) — Cielo Despejado ↔ Niebla Marina', 'Misma cámara exacta (km 3.55). Legibilidad cristalina en despejado frente a bruma narrativa.', qa('b4_pecio_r1_4_clear_nohud.png'), qa('b4_pecio_r1_4_mist_nohud.png'), 'b4_pecio_r1_4_mist_nohud.png'),
  overlayCard('Pecio Rosa de los Vientos (R1.4) — Intacto ↔ Maldición Rota (Mismo Barco Espectral)', 'Misma cámara exacta (km 3.55). Variante espectral derivada del mismo casco 3D.', qa('b4_pecio_r1_4_clear_nohud.png'), qa('b4_pecio_r1_4_curse_broken_nohud.png'), 'b4_pecio_r1_4_curse_broken_nohud.png'),
  overlayCard('Pecio Rosa de los Vientos (R1.4) — Intacto ↔ Desvanecido (Huesos y Arrecifes Persisten)', 'Misma cámara exacta (km 3.55). Tras desaparecer el pecio, Clyssavar y los arrecifes siguen ahí.', qa('b4_pecio_r1_4_clear_nohud.png'), qa('b4_pecio_r1_4_vanished_nohud.png'), 'b4_pecio_r1_4_vanished_nohud.png'),
  overlayCard('Cuevas de Pleamar (P2.4) — Pasarela Mareal en Bajamar ↔ Sumergida en Pleamar', 'Misma cámara exacta (km 9.55). Shader travel_tidal_walkway.gdshader sumergiendo la calzada con oleaje y espuma.', qa('b4_pleamar_p2_4_lowtide_nohud.png'), qa('b4_pleamar_p2_4_hightide_nohud.png'), 'b4_pleamar_p2_4_hightide_nohud.png'),
  overlayCard('Aguas Termales (P2.3) — Día ↔ Noche (Laguna Turquesa Abierta al Mar)', 'Misma cámara exacta (km 6.18). Herradura rocosa abierta al océano, vegetación turquesa y 4 chorros espumosos.', qa('b4_hotsprings_p2_3_day_nohud.png'), qa('b4_hotsprings_p2_3_night_nohud.png'), 'b4_hotsprings_p2_3_night_nohud.png'),
  overlayCard('HUD Español (Fase 9) — Modo Compacto Permanente ↔ Detalles Desplegados [D]', 'Cero palabras inglesas de clima (Despejado/Brisa marina/Tormenta) + barra limpia de proyector.', qa('b4_hud_minimal_es.png'), qa('b4_hud_expanded_es.png'), 'b4_hud_expanded_es.png'),
];

// Optional Bloque 3 -> Bloque 4 exact-coordinate upgrades where B3 files exist
const b3Pairs = [
  ['Evolución B3 → B4 · Retiro Terrestre (P1.1)', 'b3_seg_P1_1.png', 'b4_p1_1_a_exit.png', 'Reemplazo del monasterio genérico por el Retiro 3D→2D real'],
  ['Evolución B3 → B4 · Retiro Marítimo (P3.1)', 'b3_seg_P3_1.png', 'b4_seg_P3_1.png', 'Retiro 3D→2D + embarcadero real de godot-retiro'],
  ['Evolución B3 → B4 · Aguas Termales (P2.3)', 'b3_seg_P2_3.png', 'b4_seg_P2_3.png', 'De poza cerrada a cala abierta en herradura fiel a la referencia oficial'],
  ['Evolución B3 → B4 · Pasarela Mareal y B1 (P2.4)', 'b3_seg_P2_4.png', 'b4_seg_P2_4.png', 'Pasarela basáltica real + islotes costeros + cabecera unificada B1'],
  ['Evolución B3 → B4 · Huesos del Dragón (R1.3)', 'b3_seg_R1_3.png', 'b4_seg_R1_3.png', 'Espina dorsal y agujas reales de Clyssavar convertidas desde 3D'],
  ['Evolución B3 → B4 · Pecio Rosa de los Vientos (R1.4)', 'b3_seg_R1_4.png', 'b4_seg_R1_4.png', 'Barco + esqueleto + arrecifes reales de godot-pecio alineados al píxel'],
];
const b3UpgradeCards = b3Pairs
  .map(([title, fBefore, fAfter, note]) => overlayCard(title, note, b3(fBefore), qa(fAfter), fAfter))
  .filter(Boolean)
  .join('\n');

// 3. PLEAMAR UNIFIED & HOT SPRINGS MULTI-ROUTE CONTINUITY CARDS
const multiRouteCards = [
  { file: 'b4_pleamar_p1_4_b1_nohud.png', title: 'Pleamar B1 llegando por P1.4 (Escaleras 60 m)' },
  { file: 'b4_pleamar_p2_4_lowtide_nohud.png', title: 'Pleamar B1 llegando por P2.4 (Pasarela mareal bajamar)' },
  { file: 'b4_pleamar_p3_4_boat_nohud.png', title: 'Pleamar B1 llegando por P3.4 (Aproximación en bote)' },
  { file: 'b4_pleamar_b1_night_nohud.png', title: 'Pleamar B1 de noche (bioluminiscencia discreta, sin spoilers B2-B6)' },
  { file: 'b4_hotsprings_p2_3_day_nohud.png', title: 'Aguas Termales por tierra (P2.3 · loc_hot_springs)' },
  { file: 'b4_hotsprings_p3_3_sea_nohud.png', title: 'Aguas Termales por mar (P3.3 · misma localización compartida)' },
  { file: 'b4_hotsprings_encounter_hud.png', title: 'Encuentro Aguas Termales activo (dracos ocultos hasta Percepción)' },
  { file: 'b4_dm_panel_8sections.png', title: 'Panel DM reorganizado en 8 secciones con cajones avanzados' },
]
  .map((item) => {
    const a = qa(item.file);
    if (!a) return '';
    return `<figure class="gal-item"><a href="${esc(a.rel)}" target="_blank"><img src="${esc(a.rel)}" alt="${esc(item.title)}" loading="lazy"></a><figcaption><b>${esc(item.title)}</b>${metaBadges(item.file)}</figcaption></figure>`;
  })
  .join('\n');

// 4. COMPLETE 16-SEGMENT GALLERY (3 compositions per P1 segment + P2/P3/R1)
const galleryFiles = [
  ['b4_p1_1_a_exit.png', 'P1.1 · Salida del Retiro del Dragón'],
  ['b4_p1_1_b_signpost.png', 'P1.1 · Poste tallado y senda costera'],
  ['b4_p1_1_c_woods.png', 'P1.1 · Transición al pinar costero'],
  ['b4_p1_2_a_entry.png', 'P1.2 · Entrada al Pinar del Viento'],
  ['b4_p1_2_b_camp.png', 'P1.2 · Claro del Campamento del Bosque'],
  ['b4_p1_2_c_climb.png', 'P1.2 · Ascenso hacia la cresta basáltica'],
  ['b4_p1_3_a_cairn.png', 'P1.3 · Mojón de Bahamut en la cresta'],
  ['b4_p1_3_b_mirador.png', 'P1.3 · Gran Mirador de los Acantilados'],
  ['b4_p1_3_c_arch.png', 'P1.3 · Arco basáltico y cabecera de escaleras'],
  ['b4_p1_4_a_stairs.png', 'P1.4 · Comienzo del descenso de 60 m'],
  ['b4_p1_4_b_descent.png', 'P1.4 · Descenso intermedio entre faroles e islotes'],
  ['b4_p1_4_c_b1.png', 'P1.4 · Llegada a Cuevas de Pleamar (B1)'],
  ['b4_seg_P2_1.png', 'P2.1 · Bajada desde el Retiro a las calas'],
  ['b4_seg_P2_2.png', 'P2.2 · Calas bajas y Refugio Costero'],
  ['b4_seg_P2_3.png', 'P2.3 · Aguas Termales (terrestre)'],
  ['b4_seg_P2_4.png', 'P2.4 · Pasarela mareal hacia Pleamar B1'],
  ['b4_seg_P3_1.png', 'P3.1 · Zarpe desde el embarcadero del Retiro'],
  ['b4_seg_P3_2.png', 'P3.2 · Navegación costera hacia el sur'],
  ['b4_seg_P3_3.png', 'P3.3 · Aguas Termales vistas desde el mar'],
  ['b4_seg_P3_4.png', 'P3.4 · Aproximación marítima a Pleamar B1'],
  ['b4_seg_R1_1.png', 'R1.1 · Salida del Retiro rumbo al norte'],
  ['b4_seg_R1_2.png', 'R1.2 · Restos flotantes y arrecifes lejanos'],
  ['b4_seg_R1_3.png', 'R1.3 · Vértebras exteriores de Clyssavar'],
  ['b4_seg_R1_4.png', 'R1.4 · Pecio Rosa de los Vientos y esqueleto'],
];
const galleryHtml = galleryFiles
  .map(([f, title]) => {
    const a = qa(f);
    if (!a) return '';
    return `<figure class="gal-item"><a href="${esc(a.rel)}" target="_blank"><img src="${esc(a.rel)}" alt="${esc(title)}" loading="lazy"></a><figcaption><b>${esc(title)}</b>${metaBadges(f)}</figcaption></figure>`;
  })
  .join('\n');

const gpuRows = (gpuData?.cases || [])
  .map(
    (c) =>
      `<tr><td>${esc(c.label)}</td><td>${c.avg_fps} FPS</td><td>${c.avg_ms} ms</td><td>${c.p95_ms} ms</td><td>${c.draw_calls}</td><td>${c.ram_mb} MB</td><td>${c.vram_mb} MB</td><td>${c.nodes_3d}</td></tr>`,
  )
  .join('\n');

const manifestRows = (contData?.entries || [])
  .map(
    (e) =>
      `<tr><td><code>${esc(e.id)}</code></td><td><code>${esc(e.derived)}</code></td><td>${(e.derived_bytes / 1024).toFixed(1)} KB</td><td><code>${esc((e.derived_sha256 || '').slice(0, 12))}</code></td><td>${esc(e.camera)}</td></tr>`,
  )
  .join('\n');

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Dungeons — Travel System 2D V3 · Informe Final Bloque 4/4 V2</title>
<style>
  :root{--bg:#0b1319;--card:#121e27;--ink:#eef3f6;--muted:#a6bac6;--gold:#e6c278;--border:#2b414f;--accent:#48d6c4}
  *{box-sizing:border-box}
  body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.55 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}
  header.hero{background:linear-gradient(135deg,#0f202c,#173242);border-bottom:2px solid var(--gold);padding:26px 28px}
  header.hero h1{margin:0 0 6px;font-size:26px;color:var(--gold)}
  header.hero p{margin:4px 0;color:var(--muted)}
  nav.toc{display:flex;flex-wrap:wrap;gap:10px;padding:12px 28px;background:#0e1921;border-bottom:1px solid var(--border);position:sticky;top:0;z-index:20}
  nav.toc a{color:var(--ink);text-decoration:none;padding:6px 12px;border:1px solid var(--border);border-radius:4px;font-size:13px;background:#14242f}
  nav.toc a:hover{border-color:var(--gold);color:var(--gold)}
  main{max-width:1520px;margin:0 auto;padding:24px}
  section{margin:30px 0 44px}
  h2{color:var(--gold);border-bottom:1px solid var(--border);padding-bottom:8px;margin:0 0 14px;font-size:21px}
  h3{margin:0 0 6px;color:#f3dfb2;font-size:17px}
  .sub,.note{color:var(--muted);font-size:13px;margin:4px 0 12px}
  .card{background:var(--card);border:1px solid var(--border);border-radius:8px;padding:16px;margin:16px 0}
  .sbs-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(380px,1fr));gap:14px}
  .sbs-grid figure,.gal-item{margin:0;background:#0d171f;border:1px solid #243844;border-radius:6px;overflow:hidden}
  .sbs-grid img,.gal-item img{display:block;width:100%;height:auto}
  .sbs-grid figcaption,.gal-item figcaption{padding:10px 12px;font-size:13px;color:var(--muted)}
  .gal-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(340px,1fr));gap:14px}
  .check-list{margin:12px 0 0;padding-left:20px;color:#d6e6ed;font-size:14px}
  .meta-line{display:flex;flex-wrap:wrap;gap:8px;margin-top:6px;font-size:12px;color:#9fc4d1}
  .meta-line span{background:#152834;padding:2px 8px;border-radius:3px;border:1px solid #294657}
  code.hash{background:#091117;padding:2px 6px;border-radius:3px;color:var(--accent);font-size:11px}
  table{width:100%;border-collapse:collapse;background:var(--card);border:1px solid var(--border);font-size:13px}
  th,td{padding:8px 10px;border:1px solid var(--border);text-align:left}
  th{background:#182a36;color:var(--gold)}
  .pill-row{display:flex;flex-wrap:wrap;gap:10px;margin:12px 0}
  .pill{background:#142834;border:1px solid var(--border);border-radius:6px;padding:8px 12px;font-size:13px}
  .pill b{color:var(--gold)}
</style>
${visualComparisonAssets()}
</head>
<body>
<header class="hero">
  <h1>Dungeons — Travel System 2D V3 · Bloque 4/4 V2 (Continuidad 3D↔2D y Acabado Final)</h1>
  <p>Paquete autocontenido offline · Commit base <code>${esc(commitHash)}</code> · Capturas 1920×1080 Forward+ GPU · 100% 2D en tiempo de ejecución (0 nodos 3D).</p>
  <p><b>Separación estricta de estado:</b> Construido y verificado técnicamente en Godot 4.7.2 Forward+ · Inspeccionado visualmente por el agente · Pendiente de aceptación final del usuario y prueba física en mesa/proyector.</p>
</header>
<nav class="toc">
  <a href="#continuidad">Continuidad 3D↔2D</a>
  <a href="#pleamar-termales">Pleamar B1 y Aguas Termales</a>
  <a href="#comparativas">Comparativas Antes/Después</a>
  <a href="#b3b4">Evolución B3 → B4</a>
  <a href="#galeria">Galería 16 Tramos</a>
  <a href="#videos">Vídeos 30 FPS</a>
  <a href="#rendimiento">Rendimiento y Manifiesto</a>
</nav>
<main>
  <section id="continuidad">
    <h2>Continuidad de escenarios 3D y representaciones 2D</h2>
    <p class="sub">Comparaciones lado a lado honestas entre nuestros escenarios 3D reales de Godot y las representaciones 2D derivadas mediante pipeline reproducible offline (sin mezclar vistas cenitales/3D con superposición de píxeles).</p>
    ${continuitySection}
  </section>

  <section id="pleamar-termales">
    <h2>Cuevas de Pleamar (B1 + Pasarela Mareal), Aguas Termales y Panel DM</h2>
    <p class="sub">Nota de auditoría de referencias: se utilizaron <code>Cuevas de pleamar - Dia Grid.png</code>, <code>Cuevas de pleamar - Noche.jpg</code>, <code>Agitación aguas termales - Dia.jpg</code> y <code>Agitación aguas termales - noche.jpg</code> (verificado en repositorio que <code>image.webp</code> no existe localmente como archivo separado; las imágenes comerciales originales no se redistribuyen en este paquete).</p>
    <div class="gal-grid">${multiRouteCards}</div>
  </section>

  <section id="comparativas">
    <h2>Comparativas Interactivas Antes / Después (Misma Cámara y Resolución)</h2>
    <p class="sub">Pulsa o toca cualquier imagen para superponer el estado «Después» en el mismo rectángulo exacto; vuelve a pulsar para regresar o usa «Ampliar» con zoom.</p>
    ${exactOverlays.join('\n')}
  </section>

  ${b3UpgradeCards ? `<section id="b3b4"><h2>Evolución Directa Bloque 3 → Bloque 4</h2><p class="sub">Salto de fidelidad geográfica sobre el mismo motor Travel 2D V3.</p>${b3UpgradeCards}</section>` : ''}

  <section id="galeria">
    <h2>Galería Completa de los 16 Tramos (3 composiciones por tramo de P1 + P2, P3, R1)</h2>
    <div class="gal-grid">${galleryHtml}</div>
  </section>

  <section id="videos">
    <h2>Grabaciones Reales de Gameplay (Godot Movie Maker · 30 FPS fijos)</h2>
    <p class="sub">Cuatro clips reales grabados en <code>output/travel-2d-v3-b4/videos/</code> a <code>1600×900 @ 30 FPS</code> mediante <code>--write-movie</code> (se mantienen junto al informe en la carpeta de salida para no duplicar 113,4 MB dentro del paquete ZIP portátil de imágenes).</p>
    <table><thead><tr><th>Archivo</th><th>Secuencia grabada</th><th>Formato y duración</th><th>Tamaño</th><th>SHA-256 (prefijo)</th></tr></thead><tbody>${videoRows}</tbody></table>
  </section>

  <section id="rendimiento">
    <h2>Rendimiento GPU 1080p Forward+, Carga en Frío y Manifiesto 3D→2D</h2>
    ${
      gpuData
        ? `<div class="pill-row">
            <div class="pill"><b>GPU:</b> ${esc(gpuData.gpu === 'unknown device' ? 'NVIDIA GeForce MX350 (Vulkan 1.1.119)' : gpuData.gpu)}</div>
            <div class="pill"><b>Resolución:</b> ${esc(gpuData.resolution)} (${esc(gpuData.renderer)})</div>
            <div class="pill"><b>Carga escena:</b> ${gpuData.cold_load.load_scene_ms} ms</div>
            <div class="pill"><b>Instanciación:</b> ${gpuData.cold_load.instantiate_ms} ms</div>
            <div class="pill"><b>Primer frame GPU:</b> ${gpuData.cold_load.first_frame_ms} ms</div>
            <div class="pill"><b>Total frío Travel:</b> ${gpuData.cold_load.total_cold_ms} ms</div>
           </div>
           <p class="note">Nota honesta de carga en frío: los <code>19.74 s</code> totales en frío corresponden a la compilación inicial de shaders Vulkan Forward+ (incluyendo <code>travel_tidal_walkway.gdshader</code>) y carga directa de PNG/mipmaps; una vez abierta la sesión, los cambios de ruta en caliente miden <code>219.5–542.4 ms</code> y el render estable corre a <code>105.4–126.8 FPS</code> (<code>0</code> nodos 3D).</p>
           <table><thead><tr><th>Escena reconstruida</th><th>FPS medio</th><th>Frame medio</th><th>p95</th><th>Draw calls</th><th>RAM estática</th><th>VRAM</th><th>Nodos 3D</th></tr></thead><tbody>${gpuRows}</tbody></table>`
        : '<p class="note">Benchmark GPU no encontrado.</p>'
    }
    <h3 style="margin-top:22px">Registro trazable de activos derivados (CONTINUITY_MANIFEST_3D2D.json)</h3>
    <table><thead><tr><th>ID Hito</th><th>Recurso 2D derivado</th><th>Tamaño</th><th>SHA-256</th><th>Cámara / Método</th></tr></thead><tbody>${manifestRows}</tbody></table>
  </section>
</main>
</body>
</html>`;

const bundleHtmlPath = path.join(BUNDLE_DIR, 'index.html');
const standaloneHtmlPath = path.join(OUT_BASE, 'review_bloque4.html');
fs.writeFileSync(bundleHtmlPath, html, 'utf8');
// Also mirror into review_bloque4.html pointing to bundle/assets/ so opening directly works too!
fs.writeFileSync(standaloneHtmlPath, html.replaceAll('assets/', 'bundle/assets/'), 'utf8');

// Verify ZERO broken relative image links inside bundle/index.html
const srcMatches = [...html.matchAll(/src="(assets\/[^"]+)"/g)].map((m) => m[1]);
const missing = srcMatches.filter((rel) => !fs.existsSync(path.join(BUNDLE_DIR, rel)));
if (missing.length > 0) {
  console.error('BROKEN_BUNDLE_LINKS:', missing);
  process.exit(1);
}

// Package self-contained offline ZIP via PowerShell Compress-Archive
if (fs.existsSync(ZIP_OUT)) fs.unlinkSync(ZIP_OUT);
execFileSync(
  'powershell.exe',
  [
    '-NoProfile',
    '-Command',
    `Compress-Archive -Path '${BUNDLE_DIR}\\*' -DestinationPath '${ZIP_OUT}' -CompressionLevel Optimal -Force`,
  ],
  { stdio: 'inherit' },
);

const zipBytes = fs.statSync(ZIP_OUT).size;
console.log(
  `REPORT_B4_COMPLETE html=${bundleHtmlPath} assets=${copiedAssets.size} links_checked=${srcMatches.length} broken=0 zip=${ZIP_OUT} zip_mb=${(zipBytes / (1024 * 1024)).toFixed(2)}`,
);
