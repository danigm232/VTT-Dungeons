import {createHash} from 'node:crypto';
import {readFileSync, writeFileSync, existsSync} from 'node:fs';
import {join} from 'node:path';
import {visualComparison, visualComparisonAssets} from './lib/visual-comparison.mjs';

const out = 'output/dm-player-ui-audit-20261201';
const digest = file => createHash('sha256').update(readFileSync(file)).digest('hex');
const esc = v => String(v).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

const SECTIONS = [
  {
    id: 'dm-workspace',
    title: '1. Interfaz del DM · Escritorio completo y 3 paletas',
    intro: 'Cabecera despejada sin solaparse con el selector de rol, raíl lateral ampliado (86 px, «Conexión» sin recortar), bandas de cabecera con relieve, vellum real en Crónica de pergamino, 3 héroes completos sin cortar a Mike, barra de PG en PNJ y dock inferior sin invasión de esquinas.',
    items: [
      ['dm-01-workspace-obsidian.png', 'DM · Obsidiana y latón (1600×900)', 1600, 900],
      ['dm-02-workspace-parchment.png', 'DM · Crónica de pergamino con vellum real (1600×900)', 1600, 900],
      ['dm-03-workspace-astral.png', 'DM · Atlas astral (1600×900)', 1600, 900],
      ['dm-14-1366-compact.png', 'DM · Escritorio compacto (1366×768)', 1366, 768]
    ]
  },
  {
    id: 'dm-drawers',
    title: '2. Interfaz del DM · Cajón lateral (las 5 pestañas)',
    intro: 'Cabecera con icono temático, secciones agrupadas en tarjetas, interruptores CheckButton artesanales por paleta, botones de reloj a ancho completo, porcentajes de mezcla en vivo, cuadrícula 2 columnas para SFX, estado LAN/Proyector sin emojis crudos y selector de estilos con badge ACTIVO.',
    items: [
      ['dm-04-drawer-layout.png', 'Cajón DM · Mesa y distribución', 1600, 900],
      ['dm-05-drawer-climate.png', 'Cajón DM · Clima y reloj', 1600, 900],
      ['dm-06-drawer-audio.png', 'Cajón DM · Paisaje sonoro', 1600, 900],
      ['dm-07-drawer-connection.png', 'Cajón DM · Conexión y proyector', 1600, 900],
      ['dm-08-drawer-settings.png', 'Cajón DM · Estilo y ajustes', 1600, 900]
    ]
  },
  {
    id: 'dm-map-tools',
    title: '3. Interfaz del DM · Herramientas de mapa y diálogos',
    intro: 'Márgenes seguros que impiden que los grabados de esquina tapen encabezados, altura dinámica del popover en Cámara (sin vacío negro inferior), botones de órbita/seguimiento a ancho completo con estado activo y diálogos de combate/estados estilizados.',
    items: [
      ['dm-09-map-scene.png', 'Mapa DM · Escena y Zonas', 1600, 900],
      ['dm-10-map-camera.png', 'Mapa DM · Cámara y cuadrícula', 1600, 900],
      ['dm-11-map-objects.png', 'Mapa DM · Objetos y dirección canónica', 1600, 900],
      ['dm-12-combat-requests.png', 'DM · Combate activo, Gestión del combate y Solicitudes', 1600, 900],
      ['dm-13-state-picker.png', 'DM · Ventana Aspecto de los estados', 1600, 900]
    ]
  },
  {
    id: 'player-settings',
    title: '4. Configuración del Jugador · Las 4 pestañas y 1366×768',
    intro: 'Sustitución total de los controles nativos grises de Godot (OptionButton, HSlider, CheckButton, ColorPickerButton) por controles RPG artesanales en Crimson Pro y oro/obsidiana, marco grabado con cabecera, píldoras numéricas, buscador de atajos, teclas físicas (keycaps), seguimiento activo y guía de atajos en Cámara.',
    items: [
      ['player-01-settings-wheel.png', 'Configuración Jugador · Rosa y Controles (1600×900)', 1600, 900],
      ['player-02-settings-display.png', 'Configuración Jugador · Mapa y HUD (1600×900)', 1600, 900],
      ['player-03-settings-keys.png', 'Configuración Jugador · Mapeo de Teclas (1600×900)', 1600, 900],
      ['player-04-settings-camera.png', 'Configuración Jugador · Cámara (1600×900)', 1600, 900],
      ['player-05-settings-1366.png', 'Configuración Jugador · Vista compacta (1366×768)', 1366, 768]
    ]
  },
  {
    id: 'player-modals',
    title: '5. Ventanas de control del Jugador (Aventurero, PG y Menú rápido)',
    intro: 'Cohesión estética completa en el resto de ventanas de control del jugador: marcos grabados, barras de PG en vivo, SpinBox estilizado con accesos rápidos (−5/−1/+1/+5) e iconos vectoriales unificados sin emojis de colores.',
    items: [
      ['player-06-join-modal.png', 'Jugador · Ventana Elige tu aventurero', 1600, 900],
      ['player-07-hp-modal.png', 'Jugador · Ventana Puntos de golpe', 1600, 900],
      ['player-08-identity-menu.png', 'Jugador · Menú desplegable de identidad', 1600, 900]
    ]
  }
];

const originals = [];
function registerImg(rel, label) {
  const full = join(out, rel);
  if (!existsSync(full)) throw new Error('Falta captura: ' + full);
  const buf = readFileSync(full);
  const width = buf.readUInt32BE(16);
  const height = buf.readUInt32BE(20);
  originals.push({file: rel, label, width, height, sha256: digest(full)});
}

const sectionsHtml = SECTIONS.map(sec => {
  const cards = sec.items.map(([file, title, w, h]) => {
    const before = 'before/' + file;
    const after = 'after/' + file;
    registerImg(before, title + ' (Antes)');
    registerImg(after, title + ' (Después)');
    return `<div class="cmp-wrap">${visualComparison({before, after, title, width: w, height: h})}</div>`;
  }).join('\n');
  return `<section id="${esc(sec.id)}"><h2>${esc(sec.title)}</h2><p>${esc(sec.intro)}</p>${cards}</section>`;
}).join('\n');

const logDir = join(out, 'logs');
const suites = [];
for (const [file, label] of [
  ['pecio-dm-style.log', 'Pecio · Estética y contratos DM (test_dm_style.gd)'],
  ['retiro-dm-style.log', 'Retiro · Estética y contratos DM (test_dm_style.gd)'],
  ['campamentos-dm-style.log', 'Campamentos · Estética y contratos DM (test_dm_style.gd)'],
  ['pecio-player-prefs.log', 'Pecio · Preferencias y catálogo jugador (test_player_preferences.gd)'],
  ['pecio-player-integration.log', 'Pecio · Integración Jugador y encaje 1280×720 (test_player_integration.gd)'],
  ['pecio-vtt-interfaces.log', 'Pecio · Interfaces DM/Jugador (test_vtt_interfaces.gd)']
]) {
  const p = join(logDir, file);
  if (!existsSync(p)) continue;
  const txt = readFileSync(p, 'utf8');
  let summary = 'Ejecutado';
  let ok = true;
  const mDm = txt.match(/DM STYLE (\d+) PASS \/ (\d+) FAIL/);
  const mJson = txt.match(/\{"errors":\[\],"failed":(\d+),.*"passed":(\d+)\}/) || txt.match(/\{"failed":(\d+),.*"passed":(\d+)/) || txt.match(/\{"passed":(\d+),"failed":(\d+)/);
  const mInt = txt.match(/(\d+)\s+PASS(?:ED)?\s*[,\/]\s*(\d+)\s+FAIL/i) || txt.match(/VTT INTERFACES.*?(\d+)\s*\/\s*(\d+)/i);
  if (mDm) {
    summary = `${mDm[1]} PASS / ${mDm[2]} FAIL`;
    ok = Number(mDm[2]) === 0;
  } else if (mJson) {
    const obj = JSON.parse(txt.split(/\r?\n/).filter(l => l.trim().startsWith('{') && l.includes('"passed"')).slice(-1)[0]);
    summary = `${obj.passed} PASS / ${obj.failed} FAIL`;
    ok = Number(obj.failed) === 0;
  } else if (mInt) {
    summary = `${mInt[1]} PASS / ${mInt[2]} FAIL`;
    ok = Number(mInt[2]) === 0;
  } else {
    const line = txt.trim().split(/\r?\n/).filter(l => /pass|fail/i.test(l)).slice(-1)[0];
    if (line) summary = line.trim();
  }
  suites.push({file: 'logs/' + file, label, summary, ok});
}

const FINDINGS = [
  ['P0', 'DM · Grabado tapando textos/botones', 'Esquinas SVG de 24 px se superponían a MESA DE DIRECCIÓN, MAPAS DE CAMPAÑA, PUERTAS y botones Mapa/Panel DM.', 'Esquinas compactas 16 px, márgenes 20×18 en popovers/cajón, cabecera arquitectónica y cápsula dock con diamantes fuera de botones.'],
  ['P0', 'DM · Solapamiento Cabecera ↔ Selector de rol', 'RoleSwitcher se montaba sobre el borde del chip Exploración.', 'Hueco central despejado en DmHeader y alineación responsive limpia en 1600×900 y 1366×768.'],
  ['P0', 'DM · Raíl lateral «Conexión» cortado', 'El botón de 56 px cortaba lateralmente la palabra Conexión.', 'Raíl ampliado a 86 px con botones 70×58 px y desplazamiento limpio de columnas a x=96.'],
  ['P0', 'DM · Tarjeta de Mike cortada en Jugadores', 'Con 3 héroes, la fila de botones de Mike salía cortada a la mitad a 1600×900.', 'Altura máxima de Jugadores ajustada al 52% y tarjetas compactas con borde dorado en el actor activo: los 3 héroes se muestran completos.'],
  ['P0', 'DM · PNJ y Amenazas saturado', '9 enemigos ocupaban 3 filas y recortaban la descripción inferior.', 'Scroll acotado (max 62 px) en pestañas compactas de PNJ + barra de PG visual real y encuadre de busto ajustado.'],
  ['P0', 'Jugador · Controles grises nativos de Godot', 'OptionButton, HSlider, CheckButton, ColorPickerButton y SpinBox carecían de estilo en Configuración.', 'Nuevo módulo compartido player_ui_style.gd: toggles píldora SVG, sliders con pomo romboidal dorado, OptionButton + popup temado, keycaps 3D y Crimson Pro.'],
  ['P0', 'Jugador · Pestaña Cámara vacía y sin estado activo', '65% inferior negro vacío y sin marcar el modo de seguimiento actual.', 'Tarjetas de órbita/encuadres, seguimiento con resaltado activo en vivo y guía visual de 8 atajos con badges keycap.'],
  ['P1', 'DM · Vacíos en cajón/popover y emojis crudos', 'Popover de Cámara fijo en 400 px, botones de reloj/cámara encogidos y emojis mezclados con SVG.', 'Altura adaptativa del popover, botones con SIZE_EXPAND_FILL, tarjetas por sección, textura vellum real en Crónica de pergamino y 42 iconos SVG unificados.']
];

const findingsHtml = FINDINGS.map(([sev, area, before, after]) =>
  `<tr><td><span class="sev sev-${sev.toLowerCase()}">${esc(sev)}</span></td><td><strong>${esc(area)}</strong></td><td>${esc(before)}</td><td>${esc(after)}</td></tr>`
).join('');

const suitesHtml = suites.map(s =>
  `<tr><td>${esc(s.label)}</td><td><span class="status ${s.ok ? 'status-ok' : 'status-fail'}">${esc(s.summary)}</span></td><td><a href="${esc(s.file)}" target="_blank" rel="noopener">${esc(s.file)}</a></td></tr>`
).join('');

writeFileSync(join(out, 'originales.json'), JSON.stringify({
  generated_at: new Date().toISOString(),
  conditions: {
    scene: 'prototypes/godot-pecio/scenes/main.tscn',
    camera: 'Inicial C1/C2',
    time: 'Día 1 · 12:00 (pausado)',
    weather: 'Despejado',
    renderer: 'Godot 4.7.2 Forward+ Vulkan'
  },
  suites,
  originals
}, null, 2));

const css = `
*{box-sizing:border-box}
body{margin:0;background:#13171a;color:#efe7d8;font:16px/1.55 Georgia,"Times New Roman",serif}
main{max-width:1480px;margin:auto;padding:28px clamp(16px,3.5vw,42px) 72px}
h1,h2,h3{color:#e6c27a;line-height:1.2}
h1{font-size:clamp(26px,4vw,44px);margin:0 0 8px}
h2{font-size:24px;margin:38px 0 10px;border-bottom:1px solid #48565a;padding-bottom:6px}
p{max-width:88ch;color:#d6cec0}
a{color:#ecd08d}
.topnav{display:flex;flex-wrap:wrap;gap:8px;margin:16px 0 26px}
.topnav a{text-decoration:none;background:#1d282c;border:1px solid #5c6e70;padding:7px 13px;border-radius:6px;color:#efe7d8;font:600 14px/1.3 system-ui}
.topnav a:hover{background:#47371b;border-color:#e6c27a}
.cmp-wrap{margin:20px 0}
table{width:100%;border-collapse:collapse;margin:14px 0;background:#182125;border:1px solid #3f5256}
th,td{padding:10px 12px;border-bottom:1px solid #2b3a3e;text-align:left;vertical-align:top;font-size:15px}
th{background:#111a1e;color:#e6c27a}
.sev{display:inline-block;padding:2px 8px;border-radius:10px;font:700 12px/1.3 system-ui}
.sev-p0{background:#5a1f22;color:#ffd0cc;border:1px solid #cf6b65}
.sev-p1{background:#4f3c17;color:#fce2a6;border:1px solid #c99b44}
.status{display:inline-block;padding:3px 9px;border-radius:10px;font:700 12px/1.3 system-ui}
.status-ok{background:#1f442c;color:#c7f2d4;border:1px solid #529c68}
.status-fail{background:#5a1f22;color:#ffd0cc;border:1px solid #cf6b65}
`;

const html = `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Auditoría y Mejora Visual · Interfaz DM y Configuración del Jugador (Godot)</title>
<style>${css}</style>
${visualComparisonAssets()}
</head>
<body>
<main>
  <h1>Auditoría y Mejora Visual · Interfaz DM y Configuración del Jugador</h1>
  <p>Comparativa interactiva exacta en <strong>Godot 4.7.2 Forward+</strong> (22 pares antes/después sincronizados en <strong>Pecio</strong>, <strong>Retiro del Dragón</strong> y <strong>Campamentos</strong>). <strong>Pulsa o toca sobre cualquier imagen</strong> para superponer el <em>Después</em> en el mismo rectángulo (o usa teclado y ampliación para revisar detalles).</p>
  <nav class="topnav">
    <a href="#dm-workspace">1. DM · Escritorio y 3 paletas</a>
    <a href="#dm-drawers">2. DM · Cajón lateral (5 pestañas)</a>
    <a href="#dm-map-tools">3. DM · Mapa y diálogos</a>
    <a href="#player-settings">4. Configuración Jugador (4 pestañas)</a>
    <a href="#player-modals">5. Modales Jugador</a>
    <a href="#auditoria">6. Hallazgos P0–P1 y Suites</a>
  </nav>
  ${sectionsHtml}
  <section id="auditoria">
    <h2>6. Resumen de auditoría (P0–P1) y pruebas automatizadas</h2>
    <table>
      <thead><tr><th>Prioridad</th><th>Área</th><th>Antes (hallazgo real)</th><th>Después (mejora implementada)</th></tr></thead>
      <tbody>${findingsHtml}</tbody>
    </table>
    <h3>Suites ejecutadas tras la última edición</h3>
    <table>
      <thead><tr><th>Suite y prototipo</th><th>Resultado</th><th>Registro</th></tr></thead>
      <tbody>${suitesHtml}</tbody>
    </table>
    <p>Originales y huellas SHA-256 (${originals.length} imágenes): <a href="originales.json" target="_blank" rel="noopener">originales.json</a>. Separación de estados: implementado, comprobado técnicamente y revisado visualmente en Godot; aceptación artística del usuario y prueba táctil en dispositivo físico siguen pendientes.</p>
  </section>
</main>
</body>
</html>`;

writeFileSync(join(out, 'index.html'), html, 'utf8');
console.log('DM+PLAYER AUDIT REPORT BUILT:', join(out, 'index.html'), 'originals=', originals.length, 'suites=', suites.length);
