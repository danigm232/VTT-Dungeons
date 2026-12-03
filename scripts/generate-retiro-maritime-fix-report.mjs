#!/usr/bin/env node
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const OUT_BASE = path.join(REPO_ROOT, 'output', 'retiro-maritime-fix');
const PHASES_DIR = path.join(OUT_BASE, 'phases');
const REFS_DIR = path.join(OUT_BASE, 'refs');
const REPORT_DIR = path.join(OUT_BASE, 'report');
const IMG_DIR = path.join(REPORT_DIR, 'images');

// Mandatory reference originals from Bloque 4 QA (worktree sibling travel-2d-v2)
const B4_BASE = path.resolve(REPO_ROOT, '..', 'travel-2d-v2', 'output', 'travel-2d-v3-b4');
const IMG_A_PATH = path.join(B4_BASE, 'qa', 'b4_retiro_sea_day_nohud.png');
const IMG_NIGHT_BEFORE_PATH = path.join(B4_BASE, 'qa', 'b4_retiro_sea_night_nohud.png');
const IMG_B_PATH = path.join(B4_BASE, 'refs-3d', 'retiro_3d_ref_maritime.png');

fs.rmSync(REPORT_DIR, { recursive: true, force: true });
fs.mkdirSync(IMG_DIR, { recursive: true });

const esc = (s) =>
  String(s ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

const sha256 = (fp) => createHash('sha256').update(fs.readFileSync(fp)).digest('hex');

function pngSize(fp) {
  const b = fs.readFileSync(fp);
  return { width: b.readUInt32BE(16), height: b.readUInt32BE(20) };
}

const registry = [];
function registerImage(srcPath, destName, role, notes) {
  if (!fs.existsSync(srcPath)) {
    throw new Error(`Missing required report image: ${srcPath}`);
  }
  const destPath = path.join(IMG_DIR, destName);
  fs.copyFileSync(srcPath, destPath);
  const { width, height } = pngSize(destPath);
  const info = {
    destName,
    rel: `images/${destName}`,
    role,
    notes,
    width,
    height,
    bytes: fs.statSync(destPath).size,
    sha256: sha256(destPath),
    sourcePath: path.relative(path.resolve(REPO_ROOT, '..'), srcPath).replaceAll('\\', '/'),
  };
  registry.push(info);
  return info;
}

const imgA = registerImage(
  IMG_A_PATH,
  'antes_2d_dia_a435980cad.png',
  'Original Antes 2D (Imagen A)',
  'Bloque 4 P3.1 outbound 0.32 km · 13:00 · Despejado · sin HUD'
);
const imgNightBefore = registerImage(
  IMG_NIGHT_BEFORE_PATH,
  'antes_2d_noche_ba0a9c9d5d.png',
  'Original Antes 2D Noche',
  'Bloque 4 P3.1 return 0.25 km · 22:30 · Despejado · sin HUD'
);
const imgB = registerImage(
  IMG_B_PATH,
  'ref_3d_original_e834296e8d.png',
  'Referencia 3D Original (Imagen B)',
  'Escenario 3D real en Godot (prototypes/godot-retiro/scenes/main.tscn, vista Sur -> Norte)'
);
const img3dExact = registerImage(
  path.join(REFS_DIR, 'retiro_3d_ref_maritime.png'),
  'ref_3d_perspectiva_exacta.png',
  'Referencia 3D Perspectiva Exacta',
  'Captura PERSPECTIVE fov=33.5 pos=(80,21.6,266) look=(80,14.2,74) sin recortes ni falsos marcos'
);

const f1 = registerImage(
  path.join(PHASES_DIR, 'fase1_structure_day.png'),
  'fase1_structure_day.png',
  'Candidata FASE 1 (Estructura)',
  'Perspectiva real 3D->2D sin portal falso, sin rampa gris, sin marcos laterales inventados'
);
const f2 = registerImage(
  path.join(PHASES_DIR, 'fase2_pier_coast_day.png'),
  'fase2_pier_coast_day.png',
  'Candidata FASE 2 (Embarcadero y costa)',
  'Embarcadero Z1 alineado a 0.0 px (misma cámara) + espuma costera y cala turquesa + mar abierto derecha'
);
const f34d = registerImage(
  path.join(PHASES_DIR, 'fase3_4_boat_water_day.png'),
  'fase3_4_boat_water_day.png',
  'Candidata FASE 3/4 (Barca y océano día)',
  'Océano logarítmico horizontal sin franjas verticales + barca asentada en primer plano + contacto quilla'
);
const f34n = registerImage(
  path.join(PHASES_DIR, 'fase3_4_boat_water_night.png'),
  'fase3_4_boat_water_night.png',
  'Candidata FASE 3/4 (Barca y océano noche)',
  'Revisión nocturna intermedia antes de pulido de terrazas, emisivos y encuadre izquierdo'
);
const f56d = registerImage(
  path.join(PHASES_DIR, 'fase5_6_polished_day.png'),
  'fase5_6_polished_day.png',
  'Candidata FASE 5/6 (Terrazas, pinar y cielo día)',
  'Pinar variado con densidad orgánica + lectura limpia A5/A1/A3/A4/A2 + nubes integradas'
);
const f56n = registerImage(
  path.join(PHASES_DIR, 'fase5_6_polished_night.png'),
  'fase5_6_polished_night.png',
  'Candidata FASE 5/6 (Terrazas, pinar y cielo noche)',
  'Revisión nocturna que reveló 4 defectos de auditoría (borde izq. return, emisivos verdosos, halo playa)'
);
const f7d = registerImage(
  path.join(PHASES_DIR, 'fase7_final_day.png'),
  'fase7_final_day.png',
  'Final FASE 7 (Día)',
  'Versión final corregida tras auditoría de 16 puntos · P3.1 outbound 0.32 km · 13:00 · Despejado'
);
const f7n = registerImage(
  path.join(PHASES_DIR, 'fase7_final_night.png'),
  'fase7_final_night.png',
  'Final FASE 7 (Noche)',
  'Versión final corregida tras auditoría de 16 puntos · P3.1 return 0.25 km · 22:30 · Despejado'
);

const contPath = path.join(REPO_ROOT, 'prototypes', 'godot-travel', 'assets', 'art', 'v4_3d2d', 'CONTINUITY_MANIFEST_3D2D.json');
const contMan = JSON.parse(fs.readFileSync(contPath, 'utf8'));
const seaEntry = contMan.entries.find((e) => e.id === 'retiro_sea_south');
const pierEntry = contMan.entries.find((e) => e.id === 'retiro_pier_3d');

let gitHead = 'unknown';
try {
  gitHead = execFileSync('git', ['rev-parse', '--short', 'HEAD'], { cwd: REPO_ROOT, encoding: 'utf8' }).trim();
} catch {}

function overlayCard(title, before, after, caption) {
  return `
  <article class="card">
    ${visualComparison({ before: before.rel, after: after.rel, title, width: before.width, height: before.height })}
    <p class="meta">
      ${esc(caption)} ·
      Antes <code>${before.sha256.slice(0, 10)}</code> (${before.width}×${before.height}) ↔
      Después <code>${after.sha256.slice(0, 10)}</code> (${after.width}×${after.height})
    </p>
  </article>`;
}

function sideBySideCard(title, subtitle, left, leftCap, right, rightCap, checks) {
  return `
  <article class="card">
    <h3>${esc(title)}</h3>
    <p class="sub">${esc(subtitle)}</p>
    <div class="sbs">
      <figure>
        <a href="${esc(left.rel)}" target="_blank" rel="noopener"><img src="${esc(left.rel)}" alt="${esc(leftCap)}" loading="lazy"></a>
        <figcaption>${esc(leftCap)} · <code>${left.sha256.slice(0, 10)}</code> (${left.width}×${left.height})</figcaption>
      </figure>
      <figure>
        <a href="${esc(right.rel)}" target="_blank" rel="noopener"><img src="${esc(right.rel)}" alt="${esc(rightCap)}" loading="lazy"></a>
        <figcaption>${esc(rightCap)} · <code>${right.sha256.slice(0, 10)}</code> (${right.width}×${right.height})</figcaption>
      </figure>
    </div>
    <ul class="checks">${checks.map((c) => `<li>${esc(c)}</li>`).join('')}</ul>
  </article>`;
}

const changeRows = [
  ['retiro_sea_south (cámara 3D→2D)', 'scripts/travel-3d-to-2d/capture_3d_to_2d.gd', 'ORTHO far=212 ocultando z<10 (generaba portal en Γ y rampa gris)', 'PERSPECTIVE fov=33.5 far=700 pos=(80,21.6,266) look=(80,14.2,74), conservando ladera SAL3__ y ocultando meseta oeste SAL4__', 'P0.1 / P0.3 · Silueta real 1:1 con Imagen B sin artefactos inventados'],
  ['v4_retiro_maritime.png (estilizado)', 'scripts/travel-3d-to-2d/stylize_3d_to_2d.gd', 'Recorte ortográfico con pinos planos verde menta y terrazas confusas', 'Pipeline HD-2D dedicado (_stylize_retiro_maritime_hd2d) con variación orgánica de copas, claridad piedra arenisca A5/A1/A3/A4/A2 y borde izquierdo suavizado', 'P0.1 / P1.1 / P1.2 · Lectura nítida HD-2D fiel al 3D'],
  ['v4_retiro_pier_3d.png (muelle Z1)', 'scripts/travel-3d-to-2d/capture_3d_to_2d.gd + stylize_3d_to_2d.gd + travel_environment.gd', 'Captura ortográfica independiente en paralaje 0.72x que se desplazaba respecto al acantilado', 'Pasada aislada desde la MISMA cámara perspectiva y unión 1560×483 en plano 1.0x (props_container separado de trail_backdrop_container: B4-04 PASS, deriva 0.0 px)', 'P0.1 / P0.4 · Muelle anclado físicamente al pie de escaleras Z2'],
  ['v4_retiro_maritime_shore_foam.png + travel_shore_foam.gdshader', 'prototypes/godot-travel/shaders/travel_shore_foam.gdshader', 'Sin contacto real acantilado-agua; transición seca', 'Bajada turquesa de la cala SW, sombra/reflejo roto en base rocosa y espuma blanca animada abrazando acantilado, rocas WinchSeaRocks y pilotes Z1', 'P0.4 / P1.3 · Integración mar-acantilado creíble y dinámica'],
  ['Marcos laterales y rocas clonadas P3.1', 'prototypes/godot-travel/core/travel_environment.gd', '2× v3_cliff_buttress + 2× pinos inclinados laterales + 3× v3_flora_boulders + pico lejano falso + acantilado P3.2 pegado a A2', 'Eliminados los 4 marcos laterales inventados, las rocas clonadas y el pico trasero; acantilado P3.2 desplazado a start_off=1040 para abrir mar real a la derecha de A2', 'P0.2 / P1.4 · Encuadre abierto fiel al promontorio insular'],
  ['Océano 2D (perspectiva y olas)', 'prototypes/godot-travel/shaders/travel_ocean_2d.gdshader', 'z_depth=1/(y*2.8+0.14) producía franjas verticales cian neón en primer plano', 'Perspectiva logarítmica row_y=log(1+y*28)*5.8 con crestas horizontales anisotrópicas, manchas de profundidad y reflejos horizontales rotos', 'P1.3 · Cero bandas verticales; oleaje natural en capas'],
  ['Barca y contacto con el agua', 'prototypes/godot-travel/core/travel_vehicle.gd + travel_environment.gd', 'BOAT_BASE_Y=650 (alta/flotante), escala 0.90 sin sombra de contacto bajo quilla', 'BOAT_BASE_Y=688, VESSEL_SCALE=0.86, sombra oscura KeelWaterContact y collar de espuma de flotación + 2 escollos bajos discretos en esquinas inferiores', 'P0.4 / P1.4 · Profundidad marina en 4 planos sin alterar el diseño del bote'],
  ['Cielo marítimo y atmósfera nocturna', 'prototypes/godot-travel/core/travel_environment.gd + stylize_3d_to_2d.gd', 'Nube cirro estilizada sobre el templo + emisivos nocturnos grandes/verdosos + foco de muelle iluminando toda la playa', 'Nube cirro oculta en bahía P3.1, nubes integradas con el horizonte, bloom ámbar cálido de 2 etapas (3.15, 1.32, 0.28) y luces nocturnas localizadas en muelle y hoguera', 'P1.5 / FASE 7 · Armonía cromática día/noche y lectura nocturna realista'],
];

const audit16 = [
  ['1. Silueta general', 'CUMPLE', 'Promontorio escalonado y colina boscosa SAL3__ coinciden con Imagen B sin recortes.'],
  ['2. Posición del templo (A5)', 'CUMPLE', 'Izquierda-arriba, orientación, cubierta a dos aguas y entrada exactamente donde en 3D.'],
  ['3. Posición del edificio derecho (A2)', 'CUMPLE', 'Casa del torno en el acantilado derecho descendiendo a mar abierto + WinchSeaRocks.'],
  ['4. Posición de escaleras y terrazas (A1/A3/A4/Z2)', 'CUMPLE', 'Niveles intermedios, escalinatas de piedra arenisca y sendero a A5 legibles y conectados.'],
  ['5. Relación isla-embarcadero (Z1)', 'CUMPLE', 'Embarcadero 3D en la cala suroeste al pie exacto de Z2 (desfase 0.0 px, B4-04 PASS).'],
  ['6. Ausencia de marcos laterales inventados', 'CUMPLE', 'Eliminados ambos v3_cliff_buttress y pinos enmarcadores; vista abierta al mar.'],
  ['7. Ausencia de construcciones extrañas', 'CUMPLE', 'Eliminados por completo el portal ocre en Γ (RusticStair_ObsCrown flotante) y la rampa gris derecha.'],
  ['8. Naturalidad del bosque', 'CUMPLE', 'Variación orgánica de escala/tono en pinos (sin masa plana repetitiva ni verdes menta lavados).'],
  ['9. Integración mar-acantilado', 'CUMPLE', 'Cala turquesa somera, reflejo oscuro en base basáltica y espuma costera animada.'],
  ['10. Calidad del agua', 'CUMPLE', 'Oleaje horizontal logarítmico con profundidad y destellos; 0 bandas verticales cian.'],
  ['11. Escala y posición de la barca', 'CUMPLE', 'Escala 0.86 asentada a Y=688 en aguas de primer plano con sombra de quilla y collar de espuma.'],
  ['12. Profundidad general', 'CUMPLE', '4 planos legibles (escollos bajos → barca → cala/muelle/isla escalonada → cielo/horizonte).'],
  ['13. Armonía cielo-isla-mar', 'CUMPLE', 'Paleta costera diurna y nocturna cohesionada; sin cirro estilizado compitiendo sobre A5.'],
  ['14. Coherencia HD-2D / pixel art', 'CUMPLE', 'Conversión HD-2D nítida sobre renders reales del escenario 3D (0 nodos 3D en runtime).'],
  ['15. Fidelidad respecto al 3D real', 'CUMPLE', 'Reconocible al instante como el mismo Retiro del Dragón de prototypes/godot-retiro.'],
  ['16. Nivel visual final', 'CUMPLE', 'Salto cualitativo frente a Imagen A en fidelidad geográfica, agua, costa, luz y composición.'],
];

const regRows = registry
  .map(
    (r) => `<tr>
      <td><code>${esc(r.destName)}</code></td>
      <td>${esc(r.role)}</td>
      <td>${r.width}×${r.height}</td>
      <td>${(r.bytes / 1024).toFixed(0)} KB</td>
      <td><code>${esc(r.sha256.slice(0, 16))}</code></td>
      <td>${esc(r.notes)}</td>
    </tr>`
  )
  .join('\n');

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Dungeons — Corrección Vista Marítima Retiro del Dragón (P3.1 / R1.1)</title>
${visualComparisonAssets()}
<style>
  :root { color-scheme: dark; }
  body { margin: 0; font: 15px/1.55 system-ui, -apple-system, Segoe UI, Roboto, sans-serif; background: #0c171d; color: #e9efe9; }
  main { max-width: 1460px; margin: 0 auto; padding: 28px 22px 64px; }
  header.hero { background: linear-gradient(135deg, #132833, #0e1d26); border: 1px solid #2e4c57; border-radius: 10px; padding: 22px 26px; margin-bottom: 24px; }
  h1 { margin: 0 0 8px; font-size: 26px; color: #f4dfba; }
  h2 { margin: 34px 0 14px; font-size: 21px; color: #e8cfa0; border-bottom: 1px solid #2a4550; padding-bottom: 6px; }
  h3 { margin: 0 0 6px; font-size: 17px; color: #f2e5cb; }
  .lead { margin: 0 0 14px; color: #c7d9d8; }
  .badges { display: flex; flex-wrap: wrap; gap: 8px; }
  .badge { font-size: 12px; font-weight: 600; padding: 4px 10px; border-radius: 999px; border: 1px solid #456873; background: #162e38; color: #dcebe8; }
  .badge.ok { border-color: #4f9473; background: #163628; color: #b7f0cf; }
  .badge.pending { border-color: #a18349; background: #332914; color: #f4d898; }
  .card { background: #12222b; border: 1px solid #2c4650; border-radius: 8px; padding: 18px 20px; margin: 16px 0; }
  .sub { margin: 0 0 14px; color: #b3c8c6; font-size: 14px; }
  .meta { font-size: 13px; color: #b6cbc8; margin: 8px 0 0; }
  .sbs { display: grid; grid-template-columns: repeat(auto-fit, minmax(460px, 1fr)); gap: 16px; }
  .sbs figure { margin: 0; background: #0c171d; border: 1px solid #304952; border-radius: 6px; overflow: hidden; }
  .sbs img { display: block; width: 100%; height: auto; }
  .sbs figcaption { padding: 8px 12px; font-size: 13px; color: #c9dad6; }
  .checks { margin: 14px 0 0; padding-left: 20px; color: #d4e3df; }
  .checks li { margin: 4px 0; }
  table { width: 100%; border-collapse: collapse; margin: 12px 0; font-size: 13.5px; background: #112028; border: 1px solid #2d4752; }
  th, td { padding: 9px 11px; border-bottom: 1px solid #243b44; text-align: left; vertical-align: top; }
  th { background: #18303b; color: #f0dab2; font-weight: 600; }
  code { font-family: ui-monospace, SFMono-Regular, Consolas, monospace; background: #0b1419; padding: 1px 5px; border-radius: 3px; color: #c7ebdf; font-size: 12.5px; }
  a { color: #8ad3e6; }
  .status-ok { color: #8be5b3; font-weight: 700; }
  .note-box { background: #182924; border-left: 4px solid #63b58c; padding: 12px 16px; border-radius: 4px; margin: 14px 0; font-size: 14px; color: #d8ece1; }
</style>
</head>
<body>
<main>
  <header class="hero">
    <h1>Dungeons — Corrección Focalizada: Retiro del Dragón (Vista Marítima P3.1 / R1.1)</h1>
    <p class="lead">Traducción 2D fiel en estética HD-2D a partir del escenario 3D real en Godot (<code>prototypes/godot-retiro/scenes/main.tscn</code>), conservando el runtime 100 % 2D (<code>0</code> nodos <code>Node3D</code>) y sin tocar ninguna otra localización ni ruta.</p>
    <div class="badges">
      <span class="badge ok">Construido e integrado en Godot Travel 2D</span>
      <span class="badge ok">Verificado técnicamente (suites + GPU)</span>
      <span class="badge ok">Inspeccionado visualmente (FASE 1→7)</span>
      <span class="badge pending">Pendiente: Aceptación del usuario</span>
      <span class="badge pending">Pendiente: Prueba física en mesa/proyector</span>
      <span class="badge">Rama feat/travel-2d-v3-1 · base ${esc(gitHead)}</span>
    </div>
  </header>

  <div class="note-box">
    <strong>Instrucciones de comparativa interactiva (regla V5):</strong> En todas las comparativas exactas de misma cámara (<code>1920×1080</code>), pulsa o toca la imagen <strong>ANTES</strong> para superponer <strong>DESPUÉS</strong> en el mismo rectángulo; vuelve a pulsar para regresar. Usa <strong>Ampliar</strong> para hacer zoom (100 %–300 %) y revisar detalles de arquitectura, costa, agua y luces.
  </div>

  <h2>1. Comparativa Principal — Antes 2D (Imagen A) ↔ Después 2D Corregida (FASE 7)</h2>
  ${overlayCard(
    'Retiro del Dragón Vista Marítima (Día · P3.1 outbound · 0.32 km · 13:00 · Despejado)',
    imgA,
    f7d,
    'Misma cámara exacta, misma ruta P3, mismo km y misma hora (1920×1080 sin HUD)'
  )}
  ${overlayCard(
    'Retiro del Dragón Vista Marítima (Noche · P3.1 return · 0.25 km · 22:30 · Despejado)',
    imgNightBefore,
    f7n,
    'Misma cámara nocturna exacta en vuelta R1/P3 (1920×1080 sin HUD): emisivos ámbar cálidos, luz localizada y borde izquierdo limpio'
  )}

  <h2>2. Fidelidad Estructural — 3D Original (Imagen B) ↔ 2D Corregida (FASE 7)</h2>
  <p class="sub">Siguiendo la regla V5 de honestidad visual, las comparativas entre el escenario 3D original y la escena jugable 2D se presentan lado a lado con acceso al original completo (no como falsa superposición de cámara idéntica, dado que Imagen B es 1600×900 3D y la vista jugable 2D es 1920×1080 con mar navegable y barca).</p>
  ${sideBySideCard(
    '2A. Escenario 3D Real (Imagen B e834296e8d) ↔ Vista Marítima 2D Corregida (FASE 7)',
    'Comparación directa de silueta, volúmenes, terrazas, edificios, embarcadero, pinar y encuadre abierto sin marcos laterales inventados.',
    imgB,
    'Imagen B — Escenario 3D real en Godot (Sur → Norte)',
    f7d,
    'FASE 7 — Traducción HD-2D integrada en Travel System 2D (P3.1)',
    [
      'Templo A5 a la izquierda-arriba con cubierta a dos aguas, entrada visible y misma posición relativa respecto al acantilado.',
      'Ladera montañosa boscosa (SAL3__) intacta en el centro-fondo: desaparecen el portal ocre inventado (Γ) y la rampa gris derecha.',
      'Terrazas escalonadas A1, A3 y A4 + escalinatas Z2 legibles y continuas con la roca del promontorio.',
      'Edificio del torno A2 en el extremo derecho descendiendo a mar abierto y rocas WinchSeaRocks.',
      'Embarcadero Z1 anclado físicamente en la cala suroeste al pie exacto de las escaleras Z2.',
      'Cero acantilados laterales falsos ni árboles enmarcadores inventados; vista marítima abierta.',
    ]
  )}
  ${sideBySideCard(
    '2B. Captura 3D Perspectiva Exacta (1920×1080) ↔ Vista Marítima 2D Corregida (FASE 7)',
    'Cámara PERSPECTIVE fov=33.5 pos=(80,21.6,266) look=(80,14.2,74) usada como fuente de la conversión 3D→2D.',
    img3dExact,
    'Fuente 3D exacta en perspectiva (prototypes/godot-retiro)',
    f7d,
    'Resultado integrado 2D HD-2D con océano logarítmico, espuma costera y barca',
    [
      'Correspondencia 1:1 de todos los edificios, rocas costeras, escalinatas y masas de pinar.',
      'Arte 2D derivado guardado en v4_retiro_maritime.png (SHA ' + (seaEntry?.derived_sha256?.slice(0, 10) || '-') + '), v4_retiro_pier_3d.png (' + (pierEntry?.derived_sha256?.slice(0, 10) || '-') + ') y v4_retiro_maritime_shore_foam.png (' + (seaEntry?.shore_foam_sha256?.slice(0, 10) || '-') + ').',
    ]
  )}

  <h2>3. Progresión Fase a Fase (FASE 1 → FASE 7 · Misma Cámara 1920×1080)</h2>
  ${overlayCard('Paso 1 → 2 · Estructura base (FASE 1) ↔ Embarcadero alineado, espuma costera y mar abierto (FASE 2)', f1, f2, 'Alineación a 0.0 px del muelle Z1 + cala turquesa + surf costero + acantilado P3.2 desplazado')}
  ${overlayCard('Paso 2 → 3/4 · Costa (FASE 2) ↔ Nuevo océano horizontal y barca asentada en primer plano (FASE 3/4)', f2, f34d, 'Eliminación de bandas verticales cian en agua + barca a Y=688 con contacto de quilla y escollos bajos')}
  ${overlayCard('Paso 3/4 → 5/6 · Agua y barca (FASE 3/4) ↔ Pulido de pinar, terrazas y cielo integrado (FASE 5/6)', f34d, f56d, 'Variación orgánica del bosque, claridad de arenisca en terrazas y armonía cielo-horizonte')}
  ${overlayCard('Paso 5/6 → 7 (Noche) · Antes de correcciones de auditoría (FASE 5/6) ↔ Final tras auditoría (FASE 7)', f56n, f7n, 'Resolución de los 4 hallazgos de auditoría FASE 7: borde izquierdo return, bloom ámbar cálido, foco muelle contenido y contacto del escollo')}

  <h2>4. Auditoría Final de 16 Puntos (FASE 7)</h2>
  <table>
    <thead><tr><th>Criterio de auditoría</th><th>Estado</th><th>Verificación visual y técnica</th></tr></thead>
    <tbody>
      ${audit16.map(([k, s, d]) => `<tr><td><strong>${esc(k)}</strong></td><td class="status-ok">${esc(s)}</td><td>${esc(d)}</td></tr>`).join('\n')}
    </tbody>
  </table>

  <h2>5. Registro de Cambios por Objeto/Material (Regla V5)</h2>
  <table>
    <thead><tr><th>Objeto / Material</th><th>Archivo propietario</th><th>Valor / Estado anterior</th><th>Valor / Derivado candidato</th><th>VA / Criterio de aceptación</th></tr></thead>
    <tbody>
      ${changeRows.map((r) => `<tr><td><strong>${esc(r[0])}</strong></td><td><code>${esc(r[1])}</code></td><td>${esc(r[2])}</td><td>${esc(r[3])}</td><td>${esc(r[4])}</td></tr>`).join('\n')}
    </tbody>
  </table>

  <h2>6. Registro de Originales y Derivados (SHA-256)</h2>
  <table>
    <thead><tr><th>Archivo en informe</th><th>Rol</th><th>Resolución</th><th>Tamaño</th><th>SHA-256 (16 hex)</th><th>Estado / Condiciones</th></tr></thead>
    <tbody>${regRows}</tbody>
  </table>
</main>
</body>
</html>
`;

const indexOut = path.join(REPORT_DIR, 'index.html');
fs.writeFileSync(indexOut, html, 'utf8');

// Verify zero broken relative links
const refs = [...html.matchAll(/(?:src|href)="(images\/[^"]+)"/g)].map((m) => m[1]);
const missing = refs.filter((r) => !fs.existsSync(path.join(REPORT_DIR, r)));
if (missing.length > 0) {
  throw new Error(`Broken relative links in report: ${missing.join(', ')}`);
}
console.log(`REPORT_OK: ${indexOut} (${registry.length} images verified, ${refs.length} relative links checked, 0 broken)`);
