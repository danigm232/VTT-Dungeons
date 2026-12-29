// Desde la raíz del proyecto, después de las capturas fijas de bosque.gd.
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { visualComparison, visualComparisonAssets } from '../lib/visual-comparison.mjs';

const root = resolve(process.argv[2] ?? 'output/p1-bosque-revision');
const chapters = [
  ['camino', 'El camino a Pleamar', 'El puente queda atrás. Las lomas cubren el mar hasta que el sendero sube al mirador.', [
    ['day-0030', '0,30 km · La garganta del Retiro'],
    ['day-0120', '1,20 km · La cascada entre los pinos'],
    ['day-0195', '1,95 km · Interior del bosque'],
    ['day-0295', '2,95 km · El claro de la tienda'],
    ['day-0415', '4,15 km · La subida'],
    ['day-0465', '4,65 km · La divisoria'],
    ['day-0515', '5,15 km · El mirador'],
    ['day-0600', '6,00 km · Costa de Pleamar'],
    ['day-0865', '8,65 km · Descenso entre columnas de basalto'],
  ]],
  ['grupo', 'Mike, Mía y Trinity', 'Fíjate en las botas, la separación entre siluetas y la postura de Trinity al caminar. El camino de regreso mantiene los hitos en su lugar.', [
    ['walk-0040', 'En marcha · La salida'],
    ['walk-0220', 'En marcha · El bosque'],
    ['return-0220', 'Regreso · Rumbo al Retiro'],
    ['night-0190', 'Noche · Sin antorcha'],
  ]],
  ['diorama', 'Diorama navegable', 'El grupo atraviesa el mismo paisaje con libertad de movimiento. Las ramas que tapan a alguien dejan ver su figura.', [
    ['diorama-002', 'El punto de partida'],
    ['diorama-076', 'El sendero entre árboles'],
    ['diorama-122', 'El paso de madera y el campamento'],
    ['diorama-190', 'El límite del bosque'],
    ['diorama-263', 'Los pinos en primer plano'],
  ]],
];
const pairs = chapters.flatMap(([, , , rows]) => rows.map(([id]) => id));
const records = {};
const labels = ['antes', 'candidata'];
function register(file) {
  const data = readFileSync(join(root, file));
  const entry = { sha256: createHash('sha256').update(data).digest('hex'), bytes: data.length };
  if (file.endsWith('.png')) {
    if (data.toString('ascii', 1, 4) !== 'PNG' || data.readUInt32BE(16) !== 1600 || data.readUInt32BE(20) !== 900)
      throw Error(`Se requiere PNG de 1600 × 900 en ${file}`);
    Object.assign(entry, { width: 1600, height: 900 });
  }
  records[file] = entry;
}
for (const label of labels) {
  for (const id of [...pairs, 'day-1045']) register(`${label}/${id}.png`);
  register(label + '.log');
}
register('antes/diorama-418.png');
register('candidata/diorama-420.png');
const cameras = labels.map(label => {
  const lines = readFileSync(join(root, label + '.log'), 'utf8').split(/\r?\n/);
  const frames = new Map();
  lines.forEach((line, i) => {
    if (line.startsWith('CAM ')) frames.set(lines[i + 1].split(' ')[0], line);
  });
  return Object.fromEntries(frames);
});
for (const id of pairs.filter(id => !id.startsWith('diorama-'))) {
  if (!cameras[0][id] || cameras[0][id] !== cameras[1][id]) throw Error(`Cambió la cámara de ${id}`);
}
writeFileSync(join(root, 'sha256.json'), JSON.stringify({ pairs, cameras, records }, null, 2) + '\n');

const chaptersHtml = chapters.map(([anchor, title, desc, rows], i) => `
<section id="${anchor}">
  <div class="section"><span>0${i + 1}</span><h2>${title}</h2></div>
  <p>${desc}</p>
  ${rows.map(([id, title], index) => `<details ${index === 0 ? 'open' : ''}>
    <summary>${title}</summary>
    ${visualComparison({ title, before: `antes/${id}.png`, after: `candidata/${id}.png`, width: 1600, height: 900 })}
    </details>`).join('')}
  <a class="top" href="#inicio">Volver arriba ↑</a>
</section>`).join('');

const html = `<!doctype html>
<html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Del Retiro a Pleamar · Viaje P1</title>
<style>
:root{color-scheme:dark;--gold:#e5bc7b;--sage:#b4cabb;--rule:#31443e;background:#0b1413;color:#f6eddb;font:16px/1.6 system-ui,sans-serif}
body{margin:0 auto;width:min(1180px,93%);padding:clamp(22px,5vw,62px) 0}
a{color:var(--gold);text-underline-offset:.25em}
h1,h2{font:400 clamp(34px,6.3vw,78px)/1.07 Georgia,serif;margin:12px 0;letter-spacing:-.03em}
h2{font-size:clamp(26px,4.2vw,45px)}p{max-width:76ch;color:var(--sage);margin:.7rem 0 1.4rem}
.eyebrow,.section span{letter-spacing:.18em;color:var(--gold);font:600 .8rem system-ui,sans-serif;text-transform:uppercase}
nav,.section{display:flex;align-items:center;gap:8px 18px;flex-wrap:wrap}
nav{border-block:1px solid var(--rule);padding:12px 0;margin:20px auto}
nav a,.top{font-size:.92rem}
.preview{width:100%;height:auto;display:block;aspect-ratio:16/9;background:#080e0f;border-radius:4px}
small{display:block;color:var(--sage);margin:10px 0;font-size:.9rem}
section{margin-top:54px;scroll-margin-top:16px}
details{border-top:1px solid var(--rule)}
details[open]{border-color:#83714f}
summary{padding:14px 0;font:500 clamp(16px,2.1vw,20px)/1.5 system-ui;cursor:pointer}
summary::marker{color:var(--gold)}
summary:hover,a:hover{color:#fff3cb}
:focus-visible{outline:2px solid #ffc574;outline-offset:3px}
section figure.vtt-comparison{margin-top:0}section figcaption{display:none}
footer{padding-top:2rem;margin-top:3rem;border-top:1px solid var(--rule);color:var(--sage)}
.top{display:inline-block;margin-top:15px}
@media(max-width:600px){.section{gap:7px}.vtt-comparison-modal header{flex-wrap:wrap}.vtt-comparison-modal h2{font-size:16px}}
</style>
<body id="inicio">
<div class="eyebrow">Dungeons &nbsp; / &nbsp; Viaje P1</div>
<h1>Del Retiro a Pleamar</h1>
<p>Desde la pasarela sobre la cascada, el grupo se interna en el pinar. Al otro lado de la cresta se descubre la costa de las cuevas.</p>
<img class="preview" width="1600" height="900" src="candidata/diorama-420.png" alt="Vista desde el último peldaño de la escalera izquierda, frente al mar y a la gruta.">
<nav aria-label="Escenas">${chapters.map(([a,t]) => `<a href="#${a}">${t}</a>`).join('')}<a href="#cueva">La entrada</a></nav>
<p>Abre un tramo y pulsa la imagen para cambiar entre antes y después. También puedes usar Intro o Espacio. «Ampliar» permite comparar el mismo detalle hasta el 300 %.</p>
${chaptersHtml}
<section id="cueva"><div class="section"><span>04</span><h2>La entrada a las cuevas</h2></div>
<p>Vista del viaje a 10,45 km. La escalera llega al mar. El encuadre sigue el descenso y cambia con respecto al original, por lo que la llegada se muestra por separado.</p>
<img class="preview" width="1600" height="900" loading="lazy" src="candidata/day-1045.png" alt="Mike, Mía y Trinity junto al umbral de Pleamar">
<a class="top" href="#inicio">Volver arriba ↑</a></section>
<footer>Godot 4.7.2 · ${pairs.length} comparativas a 1600 × 900 · <a href="sha256.json">Registro de originales y cámaras</a></footer>
${visualComparisonAssets()}
</body></html>`;
writeFileSync(join(root, 'index.html'), html);
console.log(`${pairs.length} pares verificados. ${Object.keys(records).length} originales registrados en ${root}`);
