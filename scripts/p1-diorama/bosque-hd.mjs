// Godot con bosque.gd, opción hd. Solo pares del mismo lugar y encuadre.
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { visualComparison, visualComparisonAssets } from '../lib/visual-comparison.mjs';

const root = resolve(process.argv[2] ?? 'output/pleamar-forest-hd');
const tour = [
  ['diorama-112', 'El puente y la corriente'],
  ['diorama-122', 'El claro de Mía'],
  ['diorama-076', 'Luz entre los árboles'],
  ['marcha', 'El grupo en marcha'],
  ['diorama-002', 'La salida del Retiro'],
  ['diorama-013', 'La bifurcación'],
  ['diorama-029', 'El hito del bosque'],
  ['diorama-053', 'La roca del sendero'],
  ['diorama-091', 'La bajada hacia el cauce'],
  ['diorama-145', 'La vuelta del camino'],
  ['diorama-171', 'Últimos árboles'],
  ['diorama-190', 'El collado'],
];
const side = [
  ['day-0030','El Retiro a la espalda'], ['day-0120','La cascada'],
  ['day-0195','El pinar'], ['walk-0220','El paso entre helechos'],
  ['day-0295','La hoguera'], ['day-0415','Subida al mirador'],
  ['day-0465','La divisoria'], ['night-0190','Luz de luna'],
];
const records = {};
const pairs = [...tour, ...side].map(([id]) => id);
function read(file) {
  const data = readFileSync(join(root,file));
  const sha256 = createHash('sha256').update(data).digest('hex');
  records[file] = { sha256, bytes: data.length };
  if (file.endsWith('.png')) {
    if (data.toString('ascii', 1, 4) !== 'PNG' || data.readUInt32BE(16) !== 1600 || data.readUInt32BE(20) !== 900)
      throw Error(`Dimensiones incompatibles en ${file}`);
    Object.assign(records[file],{ width:1600, height:900 });
  }
  return data;
}
const cameras = ['antes','despues'].map(folder => {
  const lines = read(folder+'.log').toString('utf8').split(/\r?\n/);
  const frames = {};
  lines.forEach((line,i) => {
    if (/^CAM(_D)? /.test(line)) frames[lines[i+1].split(' ')[0]] = line;
  });
  for (const id of [...pairs,'idle-a','idle-b']) read(`${folder}/${id}.png`);
  return frames;
});
for (const id of pairs)
  if (!cameras[0][id] || cameras[0][id] !== cameras[1][id]) throw Error(`Cambió la cámara de ${id}`);
writeFileSync(join(root,'sha256.json'),JSON.stringify({pairs,cameras,records},null,2)+'\n');
const group = rows => rows.map(([id,title],i)=>`
<details ${i===0?'open':''}><summary>${title}</summary>
${visualComparison({title,before:`antes/${id}.png`,after:`despues/${id}.png`,width:1600,height:900})}</details>`).join('');
writeFileSync(join(root,'index.html'),`<!doctype html>
<html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Bosque de Pleamar · Revisión del mapa</title>
<style>
:root{color-scheme:dark;background:#0b1718;color:#f6eddc;font:16px/1.5 system-ui}
body{width:min(1120px,93%);margin:2rem auto 6rem}
h1,h2{font:normal clamp(2.2rem,5vw,4.2rem)/1.08 Georgia,serif;margin:.5em 0}
h2{font-size:clamp(1.6rem,3vw,2.4rem);margin-top:1.75em}
a{color:#f9d998}p{color:#c3d6c9;max-width:76ch}nav{display:flex;flex-wrap:wrap;gap:1.3rem}
details{border-top:1px solid #37504b}summary{cursor:pointer;padding:1rem .1rem;font-weight:600}
summary:hover,summary:focus-visible{color:#ffda8b}img{max-width:100%;height:auto}
</style>
<main><nav><a href="#diorama">Diorama</a><a href="#viaje">Viaje lateral</a><a href="#reposo">En reposo</a><a href="sha256.json">Originales y hashes</a></nav>
<h1>Bosque de Pleamar</h1>
<p>Desde la garganta del Retiro hasta la cresta. Pulsa cada imagen para alternar las dos versiones sin perder el encuadre. También puedes usar Intro o Espacio y ampliar los detalles.</p>
<a href="despues/diorama-112.png"><img alt="El grupo en la pasarela del bosque" src="despues/diorama-112.png" width="1600" height="900"></a>
<h2 id="diorama">Diorama navegable</h2>${group(tour)}
<h2 id="viaje">Viaje lateral</h2>${group(side)}
<h2 id="reposo">El bosque en reposo</h2>
<p>Dos instantes con la cámara y el grupo quietos. Observa el movimiento de las copas, el polen y los claros de luz.</p>
<nav><a href="despues/idle-a.png">Primer instante</a><a href="despues/idle-b.png">Segundo instante</a></nav>
<p>Godot 4.7.2 · Forward+ · 1600 × 900. Las fases de movimiento de la vegetación y los personajes pueden variar entre versiones.</p></main>
${visualComparisonAssets()}</html>`);
console.log(`${pairs.length} pares verificados en ${root}`);
