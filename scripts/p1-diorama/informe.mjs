import {readFileSync as read, writeFileSync as write, readdirSync as ls, existsSync as has} from 'node:fs'
import {join,resolve} from 'node:path'
import {createHash} from 'node:crypto'
import {visualComparisonAssets,visualComparison} from '../lib/visual-comparison.mjs'
const out=resolve(process.argv[2]), travel=resolve(import.meta.dirname,'../../prototypes/godot-travel')
const json=f=>JSON.parse(read(f,'utf8'))
const plan=json(join(travel,'campaigns/stormwreck/p1/plano.json'))
const art=(folder,name)=>'data:image/png;base64,'+read(join(travel,'assets/art',folder,name+'.png')).toString('base64')
const hash=f=>createHash('sha256').update(read(f)).digest('hex')
const files=dir=>ls(join(out,dir)).filter(x=>/\.(png|mp4)$/.test(x)).map(x=>dir+'/'+x)
const register=dir=>write(join(out,dir+'-sha256.txt'),files(dir).map(f=>hash(join(out,f))+'  '+f).join('\n')+'\n')
const pic=(f,t)=>`<figure><a href="${f}" target="_blank"><img src="${f}" alt="${t}"></a><figcaption>${t}</figcaption></figure>`
const cards=s=>'<div class="grid">'+s+'</div>'
const page=(n,title,sub,body)=>`<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>${title} · P1</title><style>
*{box-sizing:border-box}body{margin:0;background:#101d20;color:#d4ded8;font:17px/1.55 system-ui}main,header{max-width:1280px;padding:3vw 5vw;margin:auto}header{background:linear-gradient(90deg,#0d1b20ed,#0d1b2070),url(originales/p1-0600.png) center 46%/cover;border-bottom:1px solid #c4ae7444}h1,h2,h3{font:normal clamp(30px,4.7vw,68px)/1.07 Georgia;color:#fbefd2;text-wrap:balance;margin:.4em 0}h2{font-size:clamp(25px,3vw,40px);margin-top:1.55em;border-top:1px solid #53747065;padding-top:.7em}h3{font-size:25px}b,a,summary{color:#f4c888}a{ text-underline-offset:4px}small{color:#86d3cb;font-weight:650;letter-spacing:.13em}header p{max-width:700px;font-size:20px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,385px),1fr));gap:22px}figure{margin:0}img,svg,video{width:100%;display:block;border-radius:6px}figcaption{font-size:14px;color:#c5d5c9;margin:6px 0 12px}article,aside,details{background:#193034;padding:18px;border-radius:8px;margin:12px 0}aside{border-left:3px solid #efb683}summary{cursor:pointer}td,th{padding:10px 12px;text-align:left;vertical-align:top;border-bottom:1px solid #385055}table{width:100%;border-collapse:collapse;font-size:15px}th{color:#94dbce}section{overflow:auto}button{cursor:pointer}code{color:#a5dbcf;overflow-wrap:anywhere}nav{display:flex;gap:22px;flex-wrap:wrap;font-size:15px}.sheet{min-width:800px}header b{font-size:14px}footer{margin-top:30px;color:#8fb6ab;font-size:14px}</style>
<header><small>ISLA DE LAS TEMPESTADES　 /　 P1　 ·　 FASE 0${n}</small><h1>${title}</h1><p>${sub}</p><b>10,5 KM　 /　 140 MIN　 /　 4 TRAMOS　 /　 IDA Y VUELTA</b></header><main>${body}<footer>Dungeons　 ·　 Revisión local del 13 de diciembre de 2026　 ·　 Godot 4.7.2 Forward+　 ·　 Sin aceptación artística ni ensayo físico.</footer></main></html>`
const {main,branches,heights,forest}=plan
const path=(a,color,w)=>`<polyline points="${a.map(([x,z])=>x+','+z).join(' ')}" fill="none" stroke="${color}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`
const roads=[main,...branches]
const diagram=`<svg xmlns="http://www.w3.org/2000/svg" class="sheet" viewBox="0 0 1150 400" style="background:#172d32;font:15px system-ui" fill="#ecd7ad">
${[0,60,180,300,420].map((x,i)=>`<path d="M${50+2.5*x} 42v320" stroke="#648c88" stroke-dasharray="3 7"/><text x="${50+2.5*x}" y="385" text-anchor="middle">${[0,'1,5','4,5','7,5','10,5'][i]} km</text>`).join('')}
${['01　Retiro','02　Bosque y arroyo','03　Cresta y mirador','04　Descenso a Pleamar'].map((t,i)=>`<text x="${[50,210,510,810][i]}" y="28">${t}</text>`).join('')}
<g transform="translate(50 146) scale(2.5 3.2)">
${roads.map((a,i)=>a.map(([x,y,r])=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${i?'#286b61':'#876d48'}"/>`).join('')+path(a,i?'#286b61':'#876d48',4.6)).join('')}
${path(forest.river.map(([x,z])=>[121.6+(x-z-2)*Math.SQRT1_2,(x+z-34)*Math.SQRT1_2]),'#619dae',2)}
${roads.map((a,i)=>path(a,i?'#89f3ce':'#ffdf95',1)).join('')}</g>
<g fill="#9aeaca"><text x="85" y="78">D1 · Pinar</text><text x="297" y="228">D2 · Umbría</text><text x="539" y="219">D3 · Balcón</text></g>
<text x="240" y="54">Puente → claro → norte</text><text x="679" y="114">Era</text><text x="963" y="112">Collado</text>
<text x="50" y="265" fill="#9dbfb4">ALTURA DE DISEÑO · M</text>
<g transform="translate(50 357) scale(2.5 -1.32)">${path(heights,'#efb476',1.45)}</g>
<text x="53" y="316">20,95</text><text x="335" y="305">27</text><text x="763" y="267">60</text><text x="1045" y="330">7,72</text></svg>`
write(join(out,'croquis.svg'),diagram)
const pngs=new Map()
function proposal(high){
 const sprite=(name,x,y,w,h,opacity=1)=>{
  if(!pngs.has(name))pngs.set(name,art('v3','v3_'+name))
  return `<image href="${pngs.get(name)}" x="${x}" y="${y}" width="${w}" height="${h}" opacity="${opacity}"/>`}
 const k=high?1:.56
 return `<svg viewBox="0 0 640 355" style="background:#acd1c8"><rect y="92" width="640" height="270" fill="#657542"/>${sprite('far_bluff',0,10,640,130,.75)}
 ${[0,1,2,3,4,5,6].map(i=>sprite(i%2?'pine_double':'pine_cluster',i*105-65,-36,172,190,.93)).join('')}
 <g transform="translate(0 ${204-204*k}) scale(1 ${k})"><path d="M0 235Q146 180 333 212Q477 225 512 40M345 208L259 430" stroke="#c99856" fill="none" stroke-width="47"/><ellipse cx="355" cy="210" rx="102" ry="78" fill="#bc9355"/><path d="M310 -20Q165 123 187 220T102 410" fill="none" stroke="#374f40" stroke-width="66"/><path d="M310 -20Q165 123 187 220T102 410" fill="none" stroke="#4e9c9b" stroke-width="46"/>
 ${Array.from({length:13},(_,i)=>`<rect x="${143+i*7}" y="182" width="6.6" height="44" fill="#795335" stroke="#c49564"/>`).join('')}</g>
 ${sprite('pine_sweeping',-42,high?-19:-45,205,221)}${sprite('pine_ancient',435,high?-38:-80,236,295)}${sprite('camp_pleamar',262,high?85:106,147,108)}
 ${sprite('flora_fern',-27,225,172,159)}${sprite('pine_windbent',high?468:373,high?178:86,high?218:332,high?225:310)}${sprite('flora_boulders',high?351:257,high?280:266,142,107)}
 </svg>`}
const names={retiro0:'Retiro · senda alta y garganta',retiro1:'Retiro · orientación de conjunto',retiro2:'Retiro · planta sobre la salida',camp0:'Bosque 02 · cruce de caminos',camp1:'Arroyo · tablero y estribos',camp2:'Salida norte · guardia y arboleda',b10:'Pleamar · aproximación alta',b11:'Pleamar · cuenca exterior provisional',b12:'Pleamar · planta sobre el punto de llegada'}
const originals=files('originales').sort()
const gallery=a=>cards(a.map(f=>pic(f,names[f.slice(11,-4)]||'Viajes V3.1 · km '+(Number(f.slice(-8,-4))/100).toFixed(2).replace('.',','))).join(''))
const rows=a=>'<section><table>'+a.map(row=>'<tr>'+row.map((v,i)=>i?'<td>'+v+'</td>':'<th>'+v+'</th>').join('')+'</tr>').join('')+'</table></section>'
const logs=['retiro','b1'].map(id=>read(join(out,'originales',id+'.log'),'utf8').split(/\r?\n/).filter(l=>l.startsWith('ANCHOR')).map(l=>l.split(') ')[0]+') → '+(l.match(/SURFACE (\([^)]+\))/)?.[1]||'sin lectura')).join('<br>')).join('<br>')
register('originales')
const inventory=['v3','v4_3d2d'].flatMap(dir=>ls(join(travel,'assets/art',dir)).filter(f=>f.endsWith('.png')).map(f=>[dir+'/'+f,hash(join(travel,'assets/art',dir,f))]))
write(join(out,'inventario.txt'),inventory.map(([f,h])=>h+'  assets/art/'+f).join('\n')+'\n')
const phase1=page(1,'Por la senda alta','Del Retiro del Dragón a las Cuevas de Pleamar. El puente permite leer el rumbo, el claro deja elegir y la cresta anuncia el descenso.',`
<nav><a href="#plano">Plano</a><a href="#ideas">Composiciones</a><a href="#anclas">Anclas</a><a href="#originales">Capturas</a><a href="#audit">Diagnóstico</a></nav>
<h2 id="plano">Una senda, tres decisiones</h2>
<section>${diagram}</section>
<figcaption>Ocre · paso principal　 Verde · alternativas　 Azul · cauce. Arriba es fondo de escena. Abajo es primer plano. El eje horizontal representa distancia narrativa, no longitud geodésica. <a href="croquis.svg">Abrir plano</a></figcaption>
${rows([['Zona','Recorrido y libertad de movimiento','Transición'],['P1.1 · 20 min','D1 sube al pinar desde el km 0,33 y vuelve al 1,13. Claro de 9,2 m de diámetro.','Basalto, farol y madera del Retiro → pinos bajos → sotobosque.'],['P1.2 · 40 min','Puente oeste → explanada central de 14,6 m → senda norte. D2 sigue la senda sur a una umbría y vuelve al mismo claro.','La ribera y el abrigo establecen la escala. Se cruza sin descansar.'],['P1.3 · 40 min','D3 rodea el espolón por delante del camino del km 4,75 al 6,13. Balcón y era de 14,4 m.','Se abren las copas. El basalto y el horizonte marino dominan el perfil.'],['P1.4 · 40 min','Descenso sinuoso con descansillos, aproximación al acceso superior.','Lajas oscuras → humedad → costa turquesa. El interior queda fuera.']])}
<p>Escala de prueba de 40 m jugables por kilómetro narrativo. El trazado reserva fondos hasta −23,55 m y primer plano hasta +16,76 m entre ejes. La altura es independiente. Las cotas intermedias son propuestas, con una meseta a 27 m para no inclinar la planta local del bosque.</p>
<h2>Continuidad y enlaces</h2>
<section><svg class="sheet" viewBox="0 0 1110 210" style="background:#172d32;font:16px system-ui" text-anchor="middle" fill="#ecdfc3">
<path d="M92 75H1015" stroke="#eebe74" stroke-width="3"/><path d="M92 75H245M862 75H1015M477 76V141" stroke="#172d32" stroke-width="5"/><path d="M92 75H245M862 75H1015M477 76V141" stroke="#7ab6ac" stroke-width="2.5" stroke-dasharray="6 6"/>
${['Retiro 3D','Pinar','Puente','Claro','Senda norte','Cresta','Descenso','Pleamar 3D'].map((t,i)=>`<circle cx="${[92,245,352,477,611,742,862,1015][i]}" cy="75" r="7" fill="${!i||i===7?'#79cbb8':'#eebe74'}"/><text x="${[92,245,352,477,611,742,862,1015][i]}" y="49">${t}</text>`).join('')}
<rect x="354" y="130" width="246" height="51" rx="8" fill="#254749"/><text x="477" y="152">Bosque 02 · descanso</text><text x="477" y="172" font-size="13" fill="#a5d9c9">3D opcional · regreso al claro</text><text x="159" y="111" fill="#9ad1c3">pleamar-high</text><text x="942" y="111" fill="#9ad1c3">from_pleamar_high</text>
<text x="848" y="170" fill="#9ad1c3" font-size="14">Línea discontinua · enlace reservado para F4</text></svg></section>
<p>Todo el paso peatonal se recorre en ambos sentidos. La línea continua es el viaje 2D. Durante una futura transición al descanso se conservarán las posiciones en la planta local y se volverá al mismo lugar. No se cargan dos escenas a la vez en esta prueba.</p>
<details><summary>Secciones de profundidad · distancia desde el eje del camino</summary>${rows([['Lugar','Fondo o primer plano','Altura lógica de diseño'],['Pinar · X 29','Z −13 m en D1, frente a Z +5,75 m del camino','Entre 18 y 23 m'],['Tablero · X 111,58','Z −8,60 m, ancho local 1,72 m con margen de personaje de 0,30 m por lado','27,16 m'],['Claro · X 121,60','Z 0 m, radio 7,30 m. D2 alcanza Z +16,76 m.','27 m'],['Balcón · X 211','Z +13 m en D3, frente a Z −5,75 m del camino','Entre 52 y 58 m'],['Acceso · X 420','Z 0 m, unión prevista con la senda alta','7,72 m en el marcador. Primer impacto a 7,285 m.']])}</details>
<h2 id="ideas">Dos lecturas del mismo claro</h2>
${cards(`<article>${proposal(true)}<h3>A · Vista elevada</h3>El cauce cruza la diagonal, deja el tablero completo a la vista y separa tres planos. Recomendada para seguir a tres personas. La cámara comprime menos la profundidad.</article><article>${proposal(false)}<h3>B · A ras del arbolado</h3>El horizonte gana altura en el encuadre y una gran copa recorta el acceso. El claro queda más íntimo, con mayor riesgo de tapar a quien sigue hacia el fondo.</article>`)}
<figcaption>Estudios de composición con recortes V3 y formas esquemáticas. Misma topología, sin valor de captura ni de aprobación. Se prima la lectura de Triangle Strategy, los planos de Octopath II, el agua de Sea of Stars, las masas de Witchbrook y la composición de Pillars II.</figcaption>
<h2 id="anclas">Del mapa a las escenas</h2>
<p>Libro local, pp. 5 y 11. Pleamar queda al suroeste del Retiro. Cada hexágono equivale a 750 m. El claustro aterrazado tiene A1 a +9 m y A5 a +27 m. La salida NO y el trazado del bosque son adaptaciones locales. El avance hacia la derecha expresa progreso y mantiene la misma orientación a la vuelta.</p>
<p>Capítulo 2, pp. 16–18. El trayecto costero a pie dura 140 min en 10,5 km. El borde cae 60 m. Hay dos escaleras naturales y una franja intermareal inferior de 1,5 m. P1 sigue la conexión alta de la mesa. El segundo acceso y la marea de la ruta baja no se convierten en atajos inventados. La topografía 3D de llegada es provisional.</p>
${rows([['Ancla','Posición local X · Y · Z en metros','Propietario y continuidad'],['pleamar-high','4,30 · 20,95 · 40,65 / NO','retreat_layout_builder.gd · radio 1,95 y ancho base 2,45. Regreso SE en 9,8 · 21,25 · 42.'],['StreamFootbridge','4,8361 · 0,06 · 17 / O → E','camp_outdoor_builder.gd · tablero físico 4,231 × 1,72 a +0,16. Río muestreado en la escena.'],['camp-bosque','Centro 18 · 0 · 16. Fuego 18,75 · 0 · 17,25','camp-forest-pleamar · camps-layout.json. Acceso oeste, salida norte por 19,6 · 4,5 en planta. La transformación gira 45° y conserva escala.'],['from_pleamar_high','18 · 7,72 · −14,2 / SO','route_destination_controller.gd · regreso SE en 24,5 · 8,52 · −18. El camino enlaza con 4,5 · 0,66 · −5,8 y el hito B1 en −11,2 · 0,60 · 1,6.']])}
<aside>La cota 7,72 pertenece a la escena de llegada. El prototipo termina en ese enlace. Queda por ajustar el paso al relieve local antes de conectar la mesa. No se repiten los 60 m en 3D.</aside>
<details><summary>Comprobación de superficies físicas</summary>Primer impacto vertical en la capa 1. Puede ser una cubierta u obstáculo, no demuestra por sí solo suelo transitable.<p><code>${logs}</code></p></details>
<h2 id="originales">Evidencia de origen</h2><p>${originals.length} capturas nuevas a 1600 × 900. Pulsa una imagen para verla completa. Cámaras distintas, sin superposición. <a href="originales-sha256.txt">Huellas SHA-256</a></p>
${gallery(originals.filter(f=>!f.includes('p1-')).sort((a,b)=>'rcb'.indexOf(a[11])-'rcb'.indexOf(b[11])))}
<details open><summary>Entradas y salidas de Viajes V3.1</summary>${gallery(originals.filter(f=>f.includes('p1-')))}</details>
<h2 id="audit">Qué se conserva y qué falta</h2>
${rows([['P1 · navegación','TravelController aplica lane_y a sample_ground_y(x). Admite −22…+24 px o −12…+14 en pendiente. No distingue dos senderos separados en el mismo X. El nuevo plano requiere superficies con huecos y obstáculos.'],['P1 · campamento','La ilustración v3_camp_pleamar está a 3,04 km. El controlador permite camp_detour en todo P1.2. Pasar por el claro debe ser normal y descansar allí debe ser voluntario. El enlace real de sesión pertenece a F4.'],['P2 · cámara y oclusión','La cámara original sigue al grupo sobre una curva. TravelParty ordena por lane_y. Mantener el paralaje en el fondo, la geometría pegada al suelo y las copas translúcidas al interponerse. VA-07/09/10/13/14.'],['P2 · persistencia','TravelPersistence v3 y TravelProgress conservan progreso y participantes. Para F4 faltan coordenadas de superficie, conversión al marco del bosque, regreso, reloj y pruebas de reconexión.'],['P2 · fuentes','El adjunto recibido solo contiene texto. No apareció un croquis independiente identificable. Este plano se deduce del PDF, los caminos y los anclajes locales.'],['P3 · arte','VA-01/03/08/11/15/17. Mantener continuidad entre sectores. Ni la tienda pintada ni el hito exterior equivalen al acabado final.']])}
<h2>Inventario de reutilización</h2><p><a href="inventario.txt">${inventory.length} PNG con ruta y SHA-256</a> en assets/art. V3 aporta pinos, suelo, basalto, flores, troncos, nubes y señales. V4 3D→2D aporta v4_retiro_terrestrial y v4_pleamar_b1_headland, islotes y máscaras. Las variantes marítimas se excluyen del paso a pie. El campamento se deriva de la escena, sin trasladar la tienda como geografía.</p>
<p>Fondo y clima de referencia en TravelEnvironment. Marco de ruta en StormwreckRoutes, TravelFormation y TravelProgress. Atlas originales de Mía, Mike y Trinity en sprites/baked y frames.json mediante TravelSpriteAdapter. Sin redistribución del libro ni de notas del director.</p>
<aside>Diseño propuesto para revisión. La orden de ejecutar ambas fases permite probar A, con aprobación artística pendiente.</aside>`)
write(join(out,'fase-1.html'),phase1)
console.log('F1',originals.length,inventory.length)
const metrics=join(out,'pruebas/rendimiento.json')
if(has(metrics)){
 const bench=json(metrics)
 const log=id=>read(join(out,id+'.log'),'utf8')
 const suites=['test_p1_surface','test_p1_controls','test_travel_core','test_travel_suite','test_travel_v3_1','test_travel_bloque4_continuity','test_travel_integration_v3']
 const proof=[...suites,'recorrido','video','capturas','mx1080','lanzador']
 if(bench.size!=='(1920, 1080)' || bench.runs.length!==4 || !log('video').includes('FIN video errores=0') || !log('recorrido').includes('FIN recorrido errores=0')) throw Error('Evidencias incompletas')
 const results=proof.map(n=>'['+n+']\n'+log(n).split(/\r?\n/).filter(l=>/^(Godot Engine|D3D12|P1_READY|TRAVEL_|CONTROLES|SUPERFICIE|CONTROL |RECORRIDO|FIN |CLIP |PROFUNDIDAD|RESOLUCION|MEDICION|\[FAIL\]|ERROR|SCRIPT ERROR)/.test(l)).join('\n')).join('\n\n')
 if(/\[FAIL\]|SCRIPT ERROR|^ERROR/m.test(results))throw Error('Examinar las pruebas')
 write(join(out,'validacion.txt'),results+'\n')
 register('pruebas')
 const fmt=(n,d=1)=>n.toFixed(d).replace('.',',')
 const movie=(id,title,sub,poster)=>`<figure><video controls preload="metadata" playsinline poster="pruebas/${poster}.png" src="pruebas/${id}.mp4" aria-label="${title}"></video><h3>${title}</h3><figcaption>${sub}　<a href="pruebas/${id}.mp4">Abrir vídeo</a></figcaption></figure>`
 const compare=(id,title)=>visualComparison({title,before:'pruebas/'+id+'.png',after:'pruebas/'+id+'-limites.png',width:1600,height:900})
 const sectors=['Retiro del Dragón','Bosque y arroyo','Cresta basáltica','Bajada a Pleamar']
 const body=`<nav><a href="fase-1.html">← Fase 1 · plano y referencias</a><a href="#prueba">Controles</a><a href="#video">Vídeos</a><a href="#limites">Colisiones</a><a href="#fps">Rendimiento</a></nav>
 <h2 id="prueba">Empieza por el claro</h2>
 ${pic('pruebas/sector2.png','F6 · Claro del bosque. La entrada del puente queda al fondo a la izquierda. La senda norte continúa arriba a la derecha y el ramal sur baja hacia la umbría.')}
 <p>Ejecuta <code>PROBAR-DIORAMA-P1.cmd</code> en el worktree de la candidata. Pulsa <b>F6</b> para ir al bosque o empieza a caminar desde el Retiro. Puedes rodear los asientos, atravesar el puente y seguir el camino sin acampar. Usa la rueda para acercar la cámara.</p>
 ${rows([['WASD · clic · Mayús','Mover libremente, buscar un camino al punto pulsado o acelerar. Se puede desandar la ruta.'],['1 / 2 / 3 · G','Seleccionar a Mía, Mike o Trinity. G alterna el grupo y el movimiento individual.'],['Flechas · IJKL','Los dos acompañantes se controlan en el orden siguiente al personaje elegido. Con Mía seleccionada, las flechas mueven a Mike e IJKL a Trinity.'],['E · H · F3','Observar el entorno, ocultar los rótulos o ver las colisiones. Esc cierra.'],['Inicio · F5 a F10','Volver al Retiro. F5 pinar, F6 claro, F7 balcón, F8 era, F9 descenso, F10 llegada. Son accesos de revisión.']])}
 <h2 id="video">Movimiento en Godot</h2><p>Cuatro vídeos reales del prototipo a 1280 × 720 y 24 fps, sin audio. Se grabó la salida de Godot con entradas reproducibles. La demostración del grupo usa tres controles locales independientes. La prueba con personas, teléfonos y proyector sigue pendiente.</p>
 ${cards(movie('fondo','01　Fondo y primer plano','Mía rodea el pino y cruza de Z +4,00 a −4,65 m. Al volver, la copa recupera su opacidad.','pino')+movie('desvios','02　Los tres desvíos','Tres tomas. Pinar desde 0 s, umbría a los 9,83 s y balcón a los 18,75 s. El grupo camina entre cada bifurcación y su destino.','sector1')+movie('claro','03　Exploración del claro','Recorrido individual entre obstáculos por objetivos pulsables. Se mantiene la posición de los acompañantes.','sector2')+movie('equipo','04　Tres movimientos simultáneos','Tres entradas distintas para tres personajes, con adelantamientos y cambio de sentido en la era.','sector4'))}
 <h2>Continuidad del recorrido</h2>
 ${cards([0,1,3,4,5,6].map((n,i)=>pic('pruebas/sector'+n+'.png',['Senda alta · Retiro','D1 · desvío de los pinos','D3 · bifurcación del balcón','Explanada de la cresta','Descansillo del descenso','Pleamar · referencia exterior provisional'][i])).join(''))}
 <h2 id="limites">Por dónde se puede pasar</h2>
 <p>Pulsa la imagen para activar o retirar el diagnóstico F3. Verde marca el paso, rojo los límites y la huella de obstáculos. El agua requiere cruzar por las tablas. Los pares mantienen postura, encuadre y resolución. El agua del fondo puede variar entre fotogramas.</p>
 ${cards(compare('puente','Tablero · 1,72 m de ancho')+compare('roca','Roca · contorno de colisión')+compare('pino','Pino · oclusión por profundidad')+compare('tronco','Tronco · espacio para rodearlo'))}
 <details><summary>Comprobar el primer plano</summary>${pic('pruebas/delante.png','La misma zona desde otra posición. Al pasar por delante las copas vuelven a ser opacas.')}</details>
 <h2>Decisiones y pruebas</h2>
 ${rows([['Superficies','Se eligió la vista A de la fase 1. Los caminos se unen con anchos variables, huecos y obstáculos. El paso manual se resuelve en subpasos de hasta 12 cm. La malla de 32 cm de AStarGrid2D sirve para clic y seguidores. No hay recorrido prefijado para el teclado.'],['Proyección','X y Z son posición en planta. La altura se calcula aparte con pendientes suavizadas. La cámara ajusta el zoom al grupo y prioriza al personaje activo cuando el grupo se dispersa. El fondo lejano se desplaza más despacio.'],['Bosque 02','Se reproyectan las anclas de la escena, el río y el tablero. El suelo usa path.jpg, moss.jpg, stream.jpg y basalt-coastal-albedo-v1.webp. La lona y la luz son referencias temporales.'],['Actores','TravelSpriteAdapter reutiliza cleric-walk, wizard-walk y rogue-run. Se mantienen los ocho rumbos y ocho fotogramas por rumbo. Se comprueba la última fila con alfa y se ancla la sombra al suelo. El contacto anatómico de cada pie requiere revisión artística.'],['Navegación','3.799 comprobaciones de superficies y 253 de controles y animación. Se verificaron los tres desvíos, el puente, el paso en ambos sentidos, los obstáculos y los tres juegos de teclas. La simulación de grupo terminó a menos de 5 cm de cada extremo.'],['Regresión','81 controles de Viajes superados en cinco suites. Núcleo 9, T01–T40 40, V3.1 12, continuidad 14 e integración V3 6. El primer intento de T01–T40 carecía de las dependencias de audio y mesa. Se repitió con ambas disponibles.']])}
 <h2 id="fps">Primera medición a 1080p</h2>
 <p>${bench.gpu} · D3D12 Forward+ · sincronización vertical desactivada. Resolución comprobada en el fotograma leído de la GPU. Se descartó la estimación anterior del tamaño de la textura. Se midieron 210 intervalos tras 60 de calentamiento por tramo. El montaje de la escena tardó ${fmt(bench.build_ms/1000,3)} s en esta ejecución.</p>
 ${rows([['Muestra','FPS medios','P95 ms','> 33,33 ms','Dibujos/fotograma','VRAM MiB','Nodos 3D'],...bench.runs.map((r,i)=>[sectors[i],fmt(r.fps),fmt(r.p95_ms,2),r.over33,fmt(r.draws),fmt(r.vram_mib),r.nodes3d])])}
 <p>El P95 es el tiempo que no superó el 95 % de los intervalos observados. Cuatro muestras cortas no garantizan estabilidad durante una partida. La memoria corresponde al monitor de Godot.</p>
 <p><a href="pruebas/rendimiento.json">Datos de rendimiento</a>　<a href="validacion.txt">Registro de pruebas</a>　<a href="pruebas-sha256.txt">Huellas de vídeos y capturas</a></p>
 <aside><b>P1 · Integración pendiente.</b> El arranque es local. No cambia de escena ni modifica partidas. El descanso, la transferencia a 3D, la persistencia, la LAN y los eventos del director quedan fuera de esta prueba. En Pleamar el marcador alto está 0,435 m por encima de la primera superficie física medida. Hace falta resolver el apoyo antes de activar la transferencia.</aside>
 <aside><b>P2 · Presentación provisional.</b> Faltan el croquis externo, el acabado de los límites naturales, la transición final de los extremos y el ajuste de oclusiones con proyector. Los 140 minutos se conservan en la ruta como referencia. No se adelanta el reloj de una campaña al explorar.</aside>
 <h3>Pendiente de aprobación</h3><p>Revisar el diseño de la fase 1 y la jugabilidad de la fase 2. La producción artística final queda detenida.</p>${visualComparisonAssets()}`
 write(join(out,'index.html'),page(2,'De la costa al bosque','Prototipo jugable del Retiro a Pleamar. Tres desvíos, un puente y un claro que se atraviesa por el camino principal.',body).replaceAll('main,header{','main,body>header{').replaceAll('}header{','}body>header{'))
 write(join(out,'fase-1.html'),phase1.replace('<nav>','<nav><a href="index.html">Fase 2 · jugar y revisar →</a>'))
 console.log('F2',files('pruebas').length,bench.size)
}
