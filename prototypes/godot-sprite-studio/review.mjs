import {readdir, readFile, writeFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';

const args = process.argv.slice(2);
const option = key => args.includes(key) ? args[args.indexOf(key) + 1] : undefined;
if (!option('--demo')) throw Error('Indica la carpeta de la demostración con --demo.');
const demo = resolve(option('--demo'));
const root = resolve(option('--repo') ?? resolve(import.meta.dirname, '../..'));
const {visualComparison, visualComparisonAssets} = await import(pathToFileURL(resolve(root, 'scripts/lib/visual-comparison.mjs')));
const getJson = async path => JSON.parse(await readFile(resolve(demo, path), 'utf8'));
const checks = await getJson('validacion.json');
const audit = await getJson('inventario-trinity.json');
const labels = {walk:'Caminar', idle:'Reposo', run:'Correr', wave:'Saludar', sit:'Sentarse', rise:'Levantarse',
  seated_idle:'Reposo sentado', row:'Remar', fish:'Pescar', read:'Leer sentado', eat:'Comer sentado',
  drink:'Beber sentado', pickup:'Recoger objeto', door:'Abrir puerta', dagger:'Ataque con daga'};
const dirs = await readdir(demo, {withFileTypes: true});
const sequences = [];
for (const item of dirs) {
  if (!item.isDirectory() || !/^maria-w-[a-z_]+-(original|esqueleto|hibrido)-\d+$/.test(item.name)) continue;
  const manifest = await getJson(`${item.name}/manifest.json`);
  sequences.push({...manifest, directory: item.name, images: manifest.frames.map(f => `${item.name}/${f.file}`)});
}
const order = ['original', 'esqueleto', 'hibrido'];
const walking = order.map(method => sequences.find(sequence => sequence.animation === 'walk' && sequence.method === method));
if (walking.some(sequence => !sequence)) throw Error('Falta una de las tres marchas de comparación.');
const titles = ['A · Original', 'B · Esqueleto', 'C · Híbrido'];
const pairs = [1, 7].flatMap(index => [1, 2].map(method => visualComparison({before: walking[0].images[index],
  after: walking[method].images[index], title: `${titles[method]} · fotograma ${index + 1}`, width: 332, height: 474})));
const cards = walking.map((walk, i) => `<figure><figcaption>${titles[i]}</figcaption><img class="walk" src="${walk.images[0]}" alt="${titles[i]} de Trinity" width="332" height="474"></figure>`);
const rows = Object.entries(labels).map(([id, name]) => {
  const clip = sequences.find(sequence => sequence.animation === id && sequence.method === 'hibrido');
  return `<tr><td>${name}</td><td>${clip.frames.length}</td><td><a href="${clip.directory}/${clip.sheet}">Lámina PNG</a></td><td><a href="${clip.directory}/manifest.json">Manifiesto</a></td></tr>`;
});
const phaseData = JSON.stringify(walking.map(sequence => sequence.images));
const timing = walking[0].duration * 1000 / walking[0].frames.length;
const page = `<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Trinity · Dungeons Sprite Studio</title><style>
:root{color-scheme:dark;font:16px/1.5 system-ui,sans-serif;background:#101820;color:#e8eef2}body{max-width:1160px;margin:auto;padding:28px}h1{font-size:clamp(2rem,4vw,3rem);margin:.1em 0}h2{margin:2em 0 .4em}p{max-width:78ch}.accent,a{color:#91dfd0}.eyebrow{font-size:.8rem;letter-spacing:.08em}.grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:16px}.overlay{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px}figure{margin:0;padding:12px;border:1px solid #344856;border-radius:8px;background:#17232d}figcaption{font-weight:600;margin-bottom:8px}img{max-width:100%;height:auto}.walk,.vtt-comparison-stage img{width:100%;display:block;background:repeating-conic-gradient(#2c3b48 0 25%,#24333e 0 50%) 0 0/24px 24px}.toolbar{display:flex;align-items:center;gap:12px;flex-wrap:wrap;margin:15px 0}.toolbar input{flex:1;min-width:100px}button{padding:9px 14px;border:1px solid #588382;border-radius:5px;background:#20313a;color:inherit;font:inherit;cursor:pointer}button:focus-visible,input:focus-visible,a:focus-visible{outline:2px solid #f3ce91;outline-offset:3px}table{border-collapse:collapse;min-width:min(100%,520px)}td,th{padding:.5rem .85rem;text-align:left;border-bottom:1px solid #304652}li{margin:.4em 0}@media(max-width:850px){.overlay{grid-template-columns:repeat(2,minmax(0,1fr))}}@media(max-width:540px){body{padding:12px}.grid,.overlay{grid-template-columns:1fr}}
</style>${visualComparisonAssets()}
<header><div class="accent eyebrow">DUNGEONS SPRITE STUDIO</div><h1>Trinity de perfil izquierdo</h1><p>Compara los 16 fotogramas de la marcha en el mismo lienzo y con el mismo pivote.</p></header>
<div class="toolbar"><button type="button" id="play">Reproducir</button><button type="button" id="prev" aria-label="Fotograma anterior">◀</button><button type="button" id="next" aria-label="Fotograma siguiente">▶</button><input id="frame" type="range" min="1" max="16" value="1" aria-label="Fotograma de marcha"><output id="count" for="frame">01 / 16</output></div><div class="grid">${cards.join('')}</div>
<h2>Comparación superpuesta</h2><p>Las fases 2 y 8 muestran poses calculadas. Activa cada imagen para alternar con la pose original que le corresponde.</p><div class="overlay">${pairs.join('')}</div>
<h2>Revisión</h2><ul><li><b>A.</b> Conserva mejor la silueta, las sombras de las uniones y el acabado de la ropa. Sigue siendo la marcha de referencia.</li><li><b>B.</b> Conserva la longitud de los huesos y permite controlar el apoyo. Se ven cortes en las zonas donde la ropa y los miembros se solapan.</li><li><b>C.</b> Usa cuatro poses originales con sus píxeles intactos e interpola las demás con huesos, piezas y faldón deformable. Persisten saltos perceptibles al pasar de un método al otro.</li></ul>
<p>Fase de producción. Quedan pendientes la aprobación artística y la comprobación en una escena jugable.</p>
<h2>Exportaciones</h2><p>${checks.exports.frames} celdas, ${checks.exports.individualPng} PNG individuales y ${checks.exports.sheets} láminas. El lienzo de marcha mide 332 × 474 px, con pivote de suelo en (166, 474) y altura de referencia de 466 px.</p><table><thead><tr><th>Animación</th><th>Fotogramas</th><th colspan="2">Híbrido</th></tr></thead><tbody>${rows.join('')}</tbody></table>
<h2>Fuentes y pruebas</h2><ul><li>${audit.counts.images} rutas inventariadas, ${audit.counts.distinctHashes} contenidos distintos por SHA-256 y ${audit.counts.duplicateGroups} grupos de duplicados.</li><li>${checks.checks} comprobaciones técnicas ejecutadas en Godot ${checks.godot}.</li></ul>
<p><a href="studio.png">Captura del estudio</a> · <a href="inventario-trinity.json">Inventario de fuentes</a> · <a href="validacion.json">Informe técnico</a> · <a href="biblioteca-trinity-w/biblioteca.json">Biblioteca corporal</a></p>
<script>
const sequences=${phaseData};const images=[...document.querySelectorAll('.walk')];
const slider=document.querySelector('#frame'),count=document.querySelector('#count'),play=document.querySelector('#play');let index=0,timer=null;
for(const sequence of sequences)for(const path of sequence){const image=new Image();image.src=path;}
function show(next){index=(next+16)%16;slider.value=index+1;count.value=String(index+1).padStart(2,'0')+' / 16';images.forEach((image,i)=>image.src=sequences[i][index]);}
function stop(){if(timer!==null)clearInterval(timer);timer=null;play.textContent='Reproducir';}
slider.addEventListener('input',()=>{stop();show(Number(slider.value)-1);});
document.querySelector('#prev').onclick=()=>{stop();show(index-1);};document.querySelector('#next').onclick=()=>{stop();show(index+1);};
play.onclick=()=>{if(timer!==null){stop();return;}play.textContent='Pausar';timer=setInterval(()=>show(index+1),${timing});};
</script></html>`;
await writeFile(resolve(demo, 'index.html'), page);
