import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {mkdir, readFile, writeFile} from 'node:fs/promises';
import {basename, extname, resolve} from 'node:path';

const args = process.argv.slice(2);
const option = key => args.includes(key) ? args[args.indexOf(key) + 1] : undefined;
const root = resolve(option('--repo') ?? resolve(import.meta.dirname, '../..'));
const output = resolve(option('--out') ?? 'inventario-trinity.json');
const source = 'prototypes/godot-shared/characters/definitions/animations';
const json = async path => JSON.parse(await readFile(resolve(root, path), 'utf8'));
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const directions = ['n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw'];
const paths = execFileSync('git', ['ls-files', '-z'], {cwd: root, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024})
  .split('\0').filter(path => /\.(png|webp|jpe?g|svg)$/i.test(path) && /trinity|maria|(?:^|[/_-])rogue(?:[/_.-]|$)/i.test(path));
const definitions = execFileSync('git', ['ls-files', '-z', source], {cwd: root, encoding: 'utf8'})
  .split('\0').filter(path => /(?:^|[/_-])maria(?:[_.-]|$)/.test(path));

function dimensions(bytes) {
  if (bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
    return [bytes.readUInt32BE(16), bytes.readUInt32BE(20)];
  }
  if (bytes.toString('ascii', 8, 12) === 'WEBP') {
    const tag = bytes.toString('ascii', 12, 16);
    if (tag === 'VP8X') return [1 + bytes.readUIntLE(24, 3), 1 + bytes.readUIntLE(27, 3)];
    if (tag === 'VP8L') return [1 + (bytes.readUInt16LE(21) & 0x3fff), 1 + ((bytes.readUIntLE(22, 3) >> 6) & 0x3fff)];
    if (tag === 'VP8 ') return [bytes.readUInt16LE(26) & 0x3fff, bytes.readUInt16LE(28) & 0x3fff];
  }
  return null;
}

const sequences = [];
const byFrame = new Map();
for (const path of definitions) {
  const definition = await json(path);
  const frames = definition.frames ?? [];
  sequences.push({id: definition.id, path, action: definition.action, direction: definition.direction,
    perspective: definition.direction === 'w' ? 'perfil izquierdo' : undefined,
    count: frames.length, referenceHeight: definition.referenceHeight ?? null, original: definition.production?.original ?? null});
  for (const [index, frame] of frames.entries()) {
    const key = typeof frame === 'string' ? frame : frame.file;
    const records = byFrame.get(key) ?? [];
    records.push({action: definition.action, direction: definition.direction, frame: index + 1, definition: definition.id});
    byFrame.set(key, records);
  }
}
const atlases = Object.entries((await json('prototypes/godot-shared/sprites/frames.json')).atlases)
  .filter(([id]) => id.startsWith('rogue-')).map(([id, atlas]) => ({id, path: 'prototypes/godot-shared/sprites/' + atlas.file,
    action: id.slice(6), referenceHeight: atlas.reference_height, count: atlas.frames.length,
    frames: atlas.frames.map((frame, i) => ({...frame, direction: id === 'rogue-actions' ? null : directions[Math.floor(i / 8)], number: i % 8 + 1}))}));

const inventory = [];
const missing = [];
const pattern = /(?:^|[-_])(?:walk|run|idle|seat(?:ed)?|row(?:ing)?|open-door|dive|swim|attack|dagger|torch|stow|read|fish|drink|wave|correr|caminar)(?:[-_.]|$)/i;
for (const path of new Set([...paths, ...byFrame.keys(), ...atlases.map(atlas => atlas.path)])) {
  let bytes;
  try {
    bytes = await readFile(resolve(root, path));
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    missing.push(path);
    continue;
  }
  const walk = basename(path).match(/^trinity-(n|ne|nw|s|se|sw|w)-walk-v2\.png$/i);
  const atlas = atlases.find(item => item.path === path);
  const registered = byFrame.get(path);
  const action = registered?.[0]?.action ?? (walk ? 'walk' : atlas?.action ?? basename(path).match(pattern)?.[0].replace(/^[-_]|[-_.]$/g, '') ?? null);
  const direction = registered?.[0]?.direction ?? walk?.[1] ?? null;
  inventory.push({path, bytes: bytes.length, format: extname(path).slice(1), resolution: dimensions(bytes), sha256: hash(bytes),
    action, direction, perspective: direction === 'w' ? 'perfil izquierdo' : direction ? 'vista direccional registrada' : null,
    frames: registered ?? (walk ? Array.from({length: 8}, (_, i) => ({frame: i + 1, direction: walk[1], action: 'walk'})) : null),
    quality: walk?.[1] === 'w' ? 'Inspección de ocho poses A/B/C' : 'Pendiente de inspección individual',
    anatomy: walk?.[1] === 'w' ? 'Silueta coherente de perfil. Extremidades y faldones se ocluyen entre sí' : 'Pendiente de evaluación por pose',
    reuse: walk?.[1] === 'w' ? 'Ocho poses completas; pose 5 y mano de pose 6 para máscaras' : registered ? 'Referencia del catálogo, revisar registro antes de usar' : 'Candidata localizada por alias o atlas'});
}
const duplicates = new Map();
for (const record of inventory) {
  const list = duplicates.get(record.sha256) ?? [];
  list.push(record.path);
  duplicates.set(record.sha256, list);
}
const groups = [...duplicates].filter(([, files]) => files.length > 1).map(([sha256, files]) => ({sha256, files}));
const profile = JSON.parse(await readFile(resolve(import.meta.dirname, 'data/trinity-w.json'), 'utf8'));
const counts = {images: inventory.length, distinctHashes: duplicates.size, duplicateGroups: groups.length,
  missing: missing.length, definitions: sequences.length, namedAtlases: atlases.length,
  handMarkedWalkFrames: profile.walkCells.length, separableParts: profile.pieces.length};
const report = {scope: 'Archivos versionados detectados por los alias Trinity, María y rogue más referencias de atlas y definiciones. Las direcciones y acciones con información insuficiente quedan abiertas.',
  counts, groups, atlases, sequences, missing, profile: {name: profile.name, direction: profile.direction,
    frames: profile.walkCells.map((cell, index) => ({frame: index + 1, rect: cell.slice(0, 4), anchorX: cell[4],
      use: index === profile.rigFrame ? 'recortes del cuerpo y pose original' : index === 5 ? 'pose original y variante de mano' : 'pose original'})),
    pending: profile.pending}, inventory};
await mkdir(resolve(output, '..'), {recursive: true});
await writeFile(output, JSON.stringify(report, null, 2) + '\n');
console.log(JSON.stringify(counts));
