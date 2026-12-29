// Uso: node plano.mjs <repositorio con Campamentos> <directorio del informe>
import {readFileSync as read, writeFileSync as write, mkdirSync} from 'node:fs'
import {resolve,join} from 'node:path'
import {createHash} from 'node:crypto'
import {fileURLToPath} from 'node:url'
const [repo, out]=process.argv.slice(2)
const root=fileURLToPath(new URL('../../prototypes/godot-travel/campaigns/stormwreck/p1/',import.meta.url))
const src=resolve(repo,'prototypes/godot-campamentos')
const json=f=>JSON.parse(read(f,'utf8'))
const forest=json(join(out,'originales/forest.json'))
const layout=join(src,'assets/data/camps-layout.json'), builder=join(src,'scripts/camp_outdoor_builder.gd')
const camp=json(layout).scenes.find(s=>s.id===forest.id)
const paths=read(builder,'utf8').split('func _forest_trail_dist')[1].split('return d')[0]
const points=[...paths.matchAll(/Vector2\(([-.\d]+), ([-.\d]+)\)/g)].map(([,x,z])=>[+x,+z])
if (points.length!==26 || camp.tileMeters!==1.5) throw Error('Revisar el contrato del bosque antes de regenerar')
const [bx,,bz]=forest.bridge
const origin=[121.6,0], center=[18,16]
const project=([x,z],r)=>[origin[0]+(x-18-z+16)*Math.SQRT1_2,(x-18+z-16)*Math.SQRT1_2,r]
const site=o=>[(o.col+.5)*camp.tileMeters,(o.row+.5)*camp.tileMeters]
const obstacles=camp.obstacles.map(o=>({id:o.id,local:site(o)}))
const tent=camp.interactionPoints.find(o=>o.id==='forest-tent-mia')
obstacles.push({id:tent.id,local:site({col:tent.objectCol,row:tent.objectRow})})
const main=[
 [0,0,2.1],[5,0,2.8],[13,3,3.8],[20,3,3.1],[28,6,4.2],[36,4,3.4],[45,0,3.4],[53,-3,4.7],[62,-2,4.2],
 [71,3,3.5],[78,3,4.7],[86,-2,4],[91,-9,3.8],project(points[1],3.2),project(points[3],2.7),
 project([bx-3,bz],1.2),project([bx,bz],.86),project([bx+3,bz],1.2),project(points[7],3.4),[121.6,0,7.3],
 project(points[9],2.5),project(points[11],2.5),[145,-9,3],[152,-3,4.2],[160,3,4],[171,4,4.6],[180,0,3.3],
 [190,-4,4.3],[204,-4,3.6],[216,-7,4.2],[229,-8,4],[240,-3,4.5],[252,0,4.7],[263,2,7.2],
 [275,0,4.2],[287,-4,3.6],[300,-4,3.5],[311,0,2.8],[322,5,2.2],[332,5,3.6],[344,-1,2.2],
 [356,-6,2.3],[367,-6,3.9],[381,1,2.2],[394,0,2.6],[405,-1.7,3.1],[410,-2.1,2.2],
 // Las huellas del tramo inferior se proyectan sobre la escalinata izquierda de Pleamar.
 [414.5333,-3.211,1.8],[415.7333,-2.8351,0.99],[416.2267,-1.938,0.99],[416.6667,-1.2821,0.99],[417.28,-0.524,1.04],[418.0533,-0.1803,1.04],[418.76,-0.1568,1.04],[419.4533,-0.1711,1.04],[420,0,1.04]]
const branches=[
 [[13,3,2.8],[17,-3,2.6],[22,-10,2.6],[29,-13,4.6],[36,-11,2.8],[41,-5,2.7],[45,0,3]],
 [[121.6,0,4],project(points[18],2.7),project(points[19],2.8),project([21.7,36],4.4)],
 [[190,-4,3],[195,2,2.9],[201,9,3.3],[211,13,4.8],[220,11,3.3],[229,6,2.5],[238,4,2.6],[245,-1.7,3]]]
const heights=[[0,20.95],[22,18],[60,23],[88,28],[98,27],[142,27],[180,44],[205,52],[237,58],[264,61],[300,60],[331,48],[356,35],[369,33],[397,24],[410,19],[415.7,14],[420,.65]]
const sha=f=>createHash('sha256').update(read(f)).digest('hex')
const data={unitsPerKm:40,main,branches,heights,forest:{...forest,center,origin,obstacles,sha256:{layout:sha(layout),builder:sha(builder)}}}
mkdirSync(root,{recursive:true})
write(join(root,'plano.json'),JSON.stringify(data,(k,v)=>typeof v==='number'?+v.toFixed(5):v,2).replace(/\[\s+([-\d.]+),\s+([-\d.]+)(?:,\s+([-\d.]+))?\s+\]/g,(_,x,z,r)=>'['+[x,z,r].filter(Boolean).join(', ')+']')+'\n')
console.log('Anclas',points.length,forest.bridge,branches[1],main.slice(13,23))
