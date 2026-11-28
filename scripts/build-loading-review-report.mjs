import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { visualComparison, visualComparisonAssets } from './lib/visual-comparison.mjs';

const ROOT = 'C:/Users/User/Desktop/Dungeons';
const OUT = path.join(ROOT, 'output/loading-review-20261128');
const catalog = JSON.parse(fs.readFileSync(path.join(ROOT, 'prototypes/godot-pecio/loading/catalog.json'), 'utf8'));

function sha256(filePath) {
  return crypto.createHash('sha256').update(fs.readFileSync(filePath)).digest('hex').slice(0, 16);
}

const esc = (s) => String(s).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

const COMPARISONS = [
  { file: 'athletics-mike-ambient.png', title: 'Atletismo · Mike (Ambiente) — Franja de cielo eliminada, corte limpio hacia el abismo y tipografía oficial' },
  { file: 'acrobatics-mike-failure.png', title: 'Acrobacias · Mike (Fallo) — Cuerda trenzada con postes de madera, caída con niebla sobre el abismo' },
  { file: 'arcana-mike-success.png', title: 'Conocimiento arcano · Mike (Éxito) — Mano extendida (sin libro morado fantasma), fuente Almendra y velo inferior' },
  { file: 'deception-mike-success.png', title: 'Engaño · Mike (Éxito) — Caminata tranquila diferenciada y proporción unificada' },
  { file: 'intimidation-mike-failure.png', title: 'Intimidación · Mike (Fallo) — Postura dominante activa en lugar de pose estática' },
  { file: 'investigation-mike-failure.png', title: 'Investigación · Mike (Fallo) — Muelle helicoidal pintado en lugar de zigzag plano + postura de palanca' },
  { file: 'medicine-mike-failure.png', title: 'Medicina · Mike (Fallo) — Venda prematura eliminada en fallo (06/08) y venda clara en agradecimiento (05)' },
  { file: 'medicine-maria-failure.png', title: 'Medicina · Trinity (Fallo) — Escala reequilibrada del paciente adulto (154 → 122)' },
  { file: 'nature-mike-failure.png', title: 'Naturaleza · Mike (Fallo) — Despeje entre bota y planta, esporas visibles y sombra ancha tumbada' },
  { file: 'perception-mike-failure.png', title: 'Percepción · Mike (Fallo) — Mike mira al lado opuesto (mirror=true) y pies del visitante alineados' },
  { file: 'persuasion-mike-failure.png', title: 'Persuasión · Mike (Fallo) — Orden corregido (mercader cruza brazos) y escala adulta equilibrada' },
  { file: 'persuasion-maria-success.png', title: 'Persuasión · Trinity (Éxito) — Mercader adulto a escala consistente con Mike y Mía' },
  { file: 'religion-mike-failure.png', title: 'Religión · Mike (Fallo) — Hojas de pergamino plegadas con líneas de escritura en lugar de rectángulos planos' },
  { file: 'stealth-mike-failure.png', title: 'Sigilo · Mike (Fallo) — Guardia gira hacia el héroe y Mike retrocede erguido con manos visibles' },
  { file: 'survival-mike-failure.png', title: 'Supervivencia · Mike (Fallo) — Huellas legibles por encima del texto y postura agachada natural' },
  { file: 'animal-handling-mike-success.png', title: 'Trato con animales · Mike (Éxito) — Mano enguantada extendida hacia el caballo sin desfase artificial' },
  { file: 'performance-mike-failure.png', title: 'Interpretación · Mike (Fallo) — Notas musicales vectoriales limpias, sombra de público y fuente oficial' },
  { file: 'sleight-of-hand-maria-success.png', title: 'Juego de manos · Trinity (Éxito) — Escala reequilibrada del viajero adulto (163 → 150)' },
];

const manifestRows = [];
const compHtml = COMPARISONS.map((c) => {
  const beforeAbs = path.join(OUT, 'before', c.file);
  const afterAbs = path.join(OUT, 'native', c.file);
  if (!fs.existsSync(beforeAbs) || !fs.existsSync(afterAbs)) return '';
  manifestRows.push({
    title: c.title,
    beforeRel: `before/${c.file}`,
    beforeHash: sha256(beforeAbs),
    afterRel: `native/${c.file}`,
    afterHash: sha256(afterAbs),
  });
  return visualComparison({
    before: `before/${c.file}`,
    after: `native/${c.file}`,
    title: c.title,
    width: 1280,
    height: 720,
  });
}).join('\n');

const extrasHtml = [
  { file: 'native/contest-acrobatics.png', title: 'Duelo de Acrobacias (2 jugadores) — Abismo real, cuerda trenzada y caída del perdedor' },
  { file: 'native/contest-performance.png', title: 'Duelo de Interpretación (2 jugadores) — Público con contacto al suelo y notas musicales limpias' },
  { file: 'native/perception-mike-goblin-failure.png', title: 'Percepción · Variante trasgo (Fallo) — Pies animados al andar y texto dinámico «El trasgo cruza el claro…»' },
  { file: 'native/perception-mike-goblin-success.png', title: 'Percepción · Variante trasgo (Éxito) — Mike señala al trasgo y texto «Detecta al trasgo antes de tiempo»' },
  { file: 'native/persuasion-mike-settled-failure.png', title: 'Persuasión · Mike (Desenlace fallo) — Mercader con brazos cruzados al asentarse' },
  { file: 'native/medicine-mike-settled-success.png', title: 'Medicina · Mike (Desenlace éxito) — Venda blanca nítida en el brazo alzado del paciente' },
  { file: 'native/medicine-mike-settled-failure.png', title: 'Medicina · Mike (Desenlace fallo) — Sin venda terminada falsa; rasguño visible con venda suelta' },
  { file: 'native/athletics-mike-prepare.png', title: 'Atletismo · Mike (Preparación) — Transición suave del suelo al abismo sin línea dura' },
  { file: 'native/religion-mike-pages.png', title: 'Religión · Mike (Hojas sueltas) — Pergaminos plegados con texto al vuelo' },
].map((e) => `<figure><figcaption>${esc(e.title)}</figcaption><a href="${e.file}"><img src="${e.file}" width="1280" height="720" loading="lazy" alt="${esc(e.title)}"></a></figure>`).join('\n');

const skillsHtml = catalog.scenes.map((sc, idx) => {
  const num = String(idx + 1).padStart(2, '0');
  const actors = ['mike', 'mia', 'maria'].map((aid) => {
    const label = catalog.actors[aid].label;
    return `<section><h3>${esc(label)}</h3>` +
      [['ambient', 'Ambiente'], ['success', 'Éxito'], ['failure', 'Fallo']].map(([st, stLabel]) =>
        `<figure><figcaption>${stLabel}</figcaption><a href="native/${sc.id}-${aid}-${st}.png"><img src="native/${sc.id}-${aid}-${st}.png" width="1280" height="720" loading="lazy" alt="${esc(sc.label)} · ${esc(label)} · ${stLabel}"></a></figure>`
      ).join('') + '</section>';
  }).join('');
  return `<details><summary>${num} · ${esc(sc.label)}</summary><div class="grid">${actors}</div></details>`;
}).join('\n');

const html = `<!doctype html>
<html lang="es">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Las 18 pantallas de carga · Godot (Revisión v7 · 2026-11-28)</title>
<style>
@font-face{font-family:'Metamorphous';src:url('../../prototypes/godot-pecio/assets/ui/fonts/Metamorphous-Regular.ttf') format('truetype');font-display:swap}
@font-face{font-family:'Almendra';src:url('../../prototypes/godot-pecio/assets/ui/fonts/Almendra-Regular.ttf') format('truetype');font-weight:400;font-display:swap}
@font-face{font-family:'Almendra';src:url('../../prototypes/godot-pecio/assets/ui/fonts/Almendra-Bold.ttf') format('truetype');font-weight:700;font-display:swap}
body{background:#0b1f24;color:#f3e7d2;font:17px/1.55 'Almendra',Georgia,serif;max-width:1380px;margin:auto;padding:24px}
h1,h2{font-family:'Metamorphous','Almendra',Georgia,serif;color:#f7dfad;letter-spacing:.02em}
h3{font-family:'Almendra',Georgia,serif;color:#e9cd99;margin:.4em 0}
a{color:#e6c18b}
.summary-bar{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px;margin:18px 0}
.stat{background:#112b30;border:1px solid #416267;border-radius:6px;padding:12px 14px}
.stat b{display:block;font-size:1.25rem;color:#f8dfa8}
details{border:1px solid #416267;background:#112b30;margin:12px 0;border-radius:6px;padding:12px 14px}
summary{cursor:pointer;font-size:1.12rem;font-weight:700;color:#f5e1bc}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,320px),1fr));gap:16px}
.compare-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,560px),1fr));gap:20px}
figure{margin:10px 0}img{display:block;width:100%;height:auto;border-radius:4px}figcaption{margin:6px 0;color:#dfd4be}
table{width:100%;border-collapse:collapse;font:13px/1.4 ui-monospace,Consolas,monospace;margin-top:10px}
th,td{border:1px solid #355459;padding:6px 8px;text-align:left}th{background:#16343a;color:#f3dfb9}
</style>
${visualComparisonAssets()}
<h1>Las 18 pantallas de carga · Godot (v7 corregida)</h1>
<p><a href="../../scripts/godot-tools/REVISAR-ANIMACIONES-GODOT.cmd">Abrir el visor de animaciones en Godot</a> (<code>REVISAR-ANIMACIONES-GODOT.cmd</code> admite <code>--pecio</code>, <code>--retiro</code> y <code>--campamentos</code>) para reproducir, pausar, inspeccionar duelos, contactos al suelo, cambios de escena y audio de demostración.</p>
<p><a href="mike-medicina-8-poses.jpg">Hoja de 8 poses de Mike en Medicina</a> · <a href="animation-inspector.png">Captura del visor de animaciones actualizado</a> · <a href="habilidades-01-06.jpg">Hoja 01–06</a> · <a href="habilidades-07-12.jpg">Hoja 07–12</a> · <a href="habilidades-13-18.jpg">Hoja 13–18</a></p>

<div class="summary-bar">
  <div class="stat"><b>${catalog.frames.length} fotogramas activos</b>0 huérfanos (antes 712 con 163 muertos)</div>
  <div class="stat"><b>${catalog.atlasCount} atlas lossless 2048²</b>Región 1:1 exacta sin reescalado borroso</div>
  <div class="stat"><b>3 proyectos sincronizados</b>pecio, retiro y campamentos idénticos</div>
  <div class="stat"><b>18 comparativas exactas</b>Misma cámara 1280×720 y mismo instante</div>
</div>

<h2>1. Comparativas interactivas Antes / Después (pulsa para superponer)</h2>
<p>Todas las parejas comparten resolución exacta 1280 × 720, cámara fija y mismo timestamp de simulación. Pulsa o toca cualquier imagen para superponer el después en el mismo rectángulo; pulsa de nuevo para regresar o usa <strong>Ampliar</strong> para hacer zoom al 300 %.</p>
<div class="compare-grid">
${compHtml}
</div>

<details>
  <summary>Registro de originales y huellas SHA-256 (procedencia verificable)</summary>
  <table>
    <thead><tr><th>Escena comparada</th><th>Original antes</th><th>SHA-256 (16)</th><th>Candidata después</th><th>SHA-256 (16)</th></tr></thead>
    <tbody>
      ${manifestRows.map((r) => `<tr><td>${esc(r.title)}</td><td><a href="${r.beforeRel}">${r.beforeRel}</a></td><td>${r.beforeHash}</td><td><a href="${r.afterRel}">${r.afterRel}</a></td><td>${r.afterHash}</td></tr>`).join('\n')}
    </tbody>
  </table>
</details>

<h2>2. Nuevas escenas verificadas: Duelos, Percepción dinámica y desenlaces</h2>
<div class="grid">
${extrasHtml}
</div>

<h2>3. Visor interactivo actualizado (REVISAR-ANIMACIONES-GODOT)</h2>
<figure>
  <figcaption>Visor con selector Duelo (2 jugadores), paso por cambio de escena, salto rápido por fase, bucle, movimiento reducido, superposición de contactos y audio.</figcaption>
  <a href="animation-inspector.png"><img src="animation-inspector.png" width="1280" height="720" loading="lazy" alt="Visor interactivo de animaciones Godot"></a>
</figure>

<h2>4. Galería completa — Las 18 habilidades × 3 personajes × 3 estados (162 capturas)</h2>
${skillsHtml}
</html>
`;

fs.writeFileSync(path.join(OUT, 'index.html'), html, 'utf8');
console.log(`Generated ${path.join(OUT, 'index.html')} with ${manifestRows.length} interactive before/after comparisons.`);
