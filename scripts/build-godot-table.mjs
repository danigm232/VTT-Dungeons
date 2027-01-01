import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const reviewFolder = process.argv.includes('--retreat-review') ? 'godot-table-retreat-review' :
  process.argv.includes('--dm-review') ? 'godot-table-dm-review' : 'godot-table';
const destination = path.join(root, 'runtime', reviewFolder);
const manifest = path.join(destination, '.table-build.json');
const previous = fs.existsSync(manifest) ? JSON.parse(fs.readFileSync(manifest, 'utf8')) : {};
const legacyFiles = new Set(Array.isArray(previous) ? previous : []);
const maps = [['retiro', ''], ['pecio', 'pecio/'], ['campamentos', 'campamentos/'], ['travel', 'travel/']];
const scriptsOnly = process.argv.includes('--scripts-only');
if (scriptsOnly && !fs.existsSync(manifest)) throw new Error('Prepara primero el proyecto completo');
const md5 = data => createHash('md5').update(data).digest('hex');
const git = (...args) => execFileSync('git', ['-c', `safe.directory=${root.replaceAll('\\', '/').replace(/\/$/, '')}`, ...args], {
  cwd: root, maxBuffer: 32 * 1024 * 1024,
}).toString().split('\0').filter(Boolean);

function write(relative, content) {
  const output = path.join(destination, relative);
  fs.mkdirSync(path.dirname(output), { recursive: true });
  if (!fs.existsSync(output) || !fs.readFileSync(output).equals(content)) fs.writeFileSync(output, content);
}

// GDScript global names are scoped per Godot project. Map sources each had
// their own namespaces. Preserve identifiers inside strings and node paths.
const gdTokens = /"""[\s\S]*?"""|'''[\s\S]*?'''|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|#[^\r\n]*|[$%][A-Za-z_]\w*(?:\/[\w@-]+)*|[A-Za-z_]\w*/g;
const textFiles = /\.(?:gd|tscn|tres|gdshader|gdshaderinc|json|import|material)$/i;
const written = Object.assign(Object.create(null), scriptsOnly && !Array.isArray(previous) ? previous : {});
function emit(relative, content) {
  const bytes = Buffer.isBuffer(content) ? content : Buffer.from(content);
  const fingerprint = createHash('sha256').update(bytes).digest('hex');
  if (previous[relative] !== fingerprint || !fs.existsSync(path.join(destination, relative))) write(relative, bytes);
  written[relative] = fingerprint;
}
function emitBinary(relative, sourcePath) {
  const info = fs.statSync(sourcePath);
  const fingerprint = `binary:${info.size}:${info.mtimeMs}`;
  const target = path.join(destination, relative);
  const existing = fs.statSync(target, { throwIfNoEntry: false });
  const unchanged = existing && (previous[relative] === fingerprint ||
    (legacyFiles.has(relative) && existing.size === info.size && existing.mtimeMs >= info.mtimeMs));
  if (!unchanged) {
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.copyFileSync(sourcePath, target);
  }
  written[relative] = fingerprint;
}
function relocate(data, prefix) {
  return data.replaceAll('../godot-shared/', 'shared/')
    .replace(/res:\/\/(?!\.\.|\.godot\/)/g, `res://${prefix}`);
}

function prepareImport(data, sourceData, file, prefix, base) {
  const asset = file.slice(0, -'.import'.length);
  const assetPath = 'res://' + asset;
  const sourceHash = md5(assetPath);
  const targetHash = md5('res://' + prefix + asset);
  const sourceName = path.posix.basename(asset) + '-' + sourceHash;
  const targetName = path.posix.basename(asset) + '-' + targetHash;
  // Texture, font and audio imports are self-contained. Imported scenes can
  // retain project paths, so only reuse their cache in the unrelocated map.
  if (!prefix || /importer="(?:texture|font_data_dynamic|wav|ogg_vorbis|mp3|image)"/.test(sourceData)) {
    const localCache = path.join(root, base, '.godot/imported');
    const destCache = path.join(destination, '.godot/imported');
    const marker = path.join(localCache, sourceName + '.md5');
    const sourceAsset = path.join(root, base, asset);
    if (fs.existsSync(sourceAsset) && fs.existsSync(marker) && !fs.existsSync(path.join(destCache, targetName + '.md5'))) {
      const markerData = fs.readFileSync(marker, 'utf8');
      const expectedHash = /^source_md5="([^"]+)"/m.exec(markerData)?.[1];
      const files = [...new Set([...sourceData.matchAll(/res:\/\/\.godot\/imported\/([^"]+)"/g)].map(match => match[1]))];
      if (expectedHash && files.length && files.every(name => name.startsWith(sourceName) && fs.existsSync(path.join(localCache, name))) &&
          md5(fs.readFileSync(sourceAsset)) === expectedHash) {
        fs.mkdirSync(destCache, { recursive: true });
        for (const name of files) fs.copyFileSync(path.join(localCache, name), path.join(destCache, name.replace(sourceName, targetName)));
        fs.copyFileSync(marker, path.join(destCache, targetName + '.md5'));
      }
    }
  }
  return data.replaceAll('/' + sourceName + '.', '/' + targetName + '.');
}

// The stage, contact coordinates and packed sprites must advance together.
const loadingFiles = new Set([
  'loading/catalog.json', 'loading/ground_contacts.json', 'loading/die.js', 'loading/mobile.html',
  ...['cloister.png', ...Array.from({ length: 8 }, (_, i) => `cast-v9-${i}.webp`)]
    .flatMap(name => [`loading/art/${name}`, `loading/art/${name}.import`]),
]);
for (const [map, prefix] of maps) {
  const base = `prototypes/godot-${map}/`;
  // The local UI can reference new resources before they are added to Git.
  // Only admit these known runtime paths from the untracked working tree.
  const localUi = git('ls-files', '-z', '--others', '--exclude-standard', '--',
    ...Array.from(loadingFiles, file => base + file),
    base + 'player/player_ui_style.gd', `:(glob)${base}dm_style/icons/*.svg`);
  const localFauna = map === 'travel' ? [] : git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'fauna/gull_model.gd', base + 'fauna/gull_model.gd.uid',
    base + 'fauna/gull_brain.gd', base + 'fauna/gull_brain.gd.uid');
  const localDeckAudio = map === 'pecio' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'assets/audio/pecio/deck-footsteps.ogg',
    base + 'assets/audio/pecio/hull-creaking.ogg',
    base + 'assets/audio/pecio/hull-creak-cue.ogg', base + 'assets/audio/pecio/deck-step-a.ogg',
    base + 'assets/audio/pecio/deck-step-b.ogg') : map === 'retiro' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'assets/audio/sfx/wood-creak.ogg') : [];
  const localPecioShaders = map === 'pecio' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'shaders/pecio_air_pocket.gdshader', base + 'shaders/pecio_air_pocket.gdshader.uid',
    base + 'shaders/pecio_kelp_sway.gdshader', base + 'shaders/pecio_kelp_sway.gdshader.uid',
    base + 'shaders/pecio_portal_glow.gdshader', base + 'shaders/pecio_portal_glow.gdshader.uid') : [];
  const localCombatSfx = ['retiro', 'pecio', 'campamentos'].includes(map) ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'combat/action_sfx.gd', base + 'combat/action_sfx.gd.uid') : [];
  const localPecioDestruction = map === 'pecio' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'scripts/pecio_debris_physics.gd', base + 'scripts/pecio_debris_physics.gd.uid',
    base + 'scripts/pecio_destruction_controller.gd', base + 'scripts/pecio_destruction_controller.gd.uid',
    base + 'scripts/pecio_destruction_hud.gd', base + 'scripts/pecio_destruction_hud.gd.uid') : [];
  const hasRowboat = ['retiro', 'pecio'].includes(map);
  const rowboatScripts = hasRowboat ? ['rowboat_model.gd', 'rowboat_motion.gd'].map(name => base + 'scripts/' + name) : [];
  const rowingArt = !hasRowboat ? [] : git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'characters/scopes/rowboat-sprites.candidate.json',
    `:(glob)${base}characters/imported/sw-*-row-*/*.webp`,
    `:(glob)${base}characters/definitions/animations/sw-*-row-*.json`);
  const runaraTransformation = map !== 'retiro' ? [] : git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'scripts/runara_transformation.gd', base + 'scripts/runara_transformation.gd.uid',
    base + 'characters/scopes/runara-transformation.json', base + 'characters/scopes/runara-takeoff.json',
    base + 'characters/scopes/runara-flight.json',
    base + 'scripts/runara_takeoff.gd', base + 'scripts/runara_takeoff.gd.uid',
    base + 'scripts/takeoff_ground_effect.gd', base + 'scripts/takeoff_ground_effect.gd.uid',
    `:(glob)${base}characters/imported/sw-runara-takeoff/*.png`,
    `:(glob)${base}characters/imported/sw-runara-takeoff/*.png.import`,
    `:(glob)${base}characters/imported/sw-runara-flight/**/*.png`,
    `:(glob)${base}characters/imported/sw-runara-flight/**/*.png.import`,
    `:(glob)${base}characters/imported/sw-runara-transformation/*.png`,
    `:(glob)${base}characters/imported/sw-runara-transformation/*.png.import`);
  const retreatSpriteDetail = map === 'retiro' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'scripts/retreat_zombie_routines.gd', base + 'scripts/retreat_zombie_routines.gd.uid',
    base + 'scripts/retreat_kobold_contour.gd', base + 'scripts/retreat_kobold_contour.gd.uid',
    base + 'characters/scopes/retreat-sprite-detail.candidate.json',
    `:(glob)${base}characters/imported/retreat-sprite-detail/**/*.png`,
    `:(glob)${base}characters/imported/retreat-sprite-detail/**/*.png.import`) : [];
  const localCamp = map === 'campamentos' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'scripts/camp_shipwreck_builder.gd') : [];
  const localTravel = map === 'travel' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    ...['assets/', 'campaigns/', 'core/', 'scenes/', 'shaders/'].map(directory => base + directory)) : [];
  const localPleamar = map === 'retiro' ? git('ls-files', '-z', '--others', '--exclude-standard', '--',
    base + 'scripts/pleamar/pleamar_*.gd') : [];
  const retreatProps = map === 'retiro' ? ['assets/brastos-plank.tres', 'loading/acrobatics-post.res'] : [];
  const files = [...new Set([
    ...localPleamar, ...retreatProps.map(file => base + file),
    ...git('ls-files', '-z', '--', base), ...localUi, ...localFauna, ...localDeckAudio, ...localPecioShaders,
    ...(map === 'travel' ? [] : [base + 'characters/compass_idle.gd']),
    ...(map === 'retiro' ? [base + 'scripts/pleamar/pleamar_fauna_actions.gd', base + 'scripts/pleamar/pleamar_violet_tendril.gd'] : []),
    ...localCombatSfx, ...localPecioDestruction,
    ...rowboatScripts, ...rowingArt, ...runaraTransformation, ...retreatSpriteDetail, ...localCamp, ...localTravel,
  ])]
    .map(file => file.slice(base.length));
  const classes = new Map();
  if (prefix) {
    for (const file of files.filter(name => name.endsWith('.gd'))) {
      const source = fs.readFileSync(path.join(root, base, file), 'utf8');
      const declaration = /^\s*class_name\s+(\w+)/m.exec(source);
      if (declaration) classes.set(declaration[1], `Map_${map}_${declaration[1]}`);
    }
  }
  for (const file of files) {
    if (file === 'project.godot' || file.startsWith('addons/') || file.startsWith('.') ||
        /(^|\/)(?:test_|capture_|audit_|verify_|benchmark_).*\.(?:gd|uid)$/.test(file) ||
        (prefix && file.endsWith('.gd.uid'))) continue;
    const loadingUpdate = loadingFiles.has(file);
    if (scriptsOnly && !loadingUpdate && !file.endsWith('.gd') && !file.endsWith('.gdshader') && !retreatProps.includes(file)) continue;
    // The historical .png alias is the very same JPEG. Godot selects its decoder
    // by extension. Keep the referenced .jpg and leave both source files intact.
    if (map === 'campamentos' && /^assets\/textures\/a1-cliff-rugged-v8\.png(?:\.import)?$/.test(file)) {
      const stem = path.join(root, base, 'assets/textures/a1-cliff-rugged-v8');
      if (fs.readFileSync(stem + '.jpg').equals(fs.readFileSync(stem + '.png'))) continue;
    }
    const sourcePath = path.join(root, base, file);
    if (!textFiles.test(file)) {
      emitBinary(prefix + file, sourcePath);
      continue;
    }
    const sourceData = fs.readFileSync(sourcePath, 'utf8');
    let data = sourceData;
    if (file.endsWith('.gd')) data = data.replace(gdTokens, token => classes.get(token) ?? token);
    // Relocate anchored paths, retaining external tooling paths that leave res://.
    data = relocate(data, prefix);
    if (file.endsWith('.import')) {
      data = prepareImport(data, sourceData, file, prefix, base);
      if (prefix) data = data.replace(/^uid="uid:\/\/[^"]+"\r?\n/gm, '');
    }
    if (prefix && /\.(?:tscn|tres)$/.test(file)) data = data.replace(/ uid="uid:\/\/[^"]+"/g, '');
    emit(prefix + file, data);
  }
  if (['retiro', 'campamentos'].includes(map)) {
    const shared = 'prototypes/godot-shared/retreat_a1/';
    for (const file of git('ls-files', '-z', '--', shared)) {
      const source = fs.readFileSync(path.join(root, file));
      emit(`${prefix}shared/retreat_a1/${path.basename(file)}`, relocate(source.toString('utf8'), prefix));
    }
  }
  if (['retiro', 'pecio', 'campamentos'].includes(map)) {
    const envDir = path.join(root, 'prototypes/godot-shared/tactical_environment');
    if (fs.existsSync(envDir)) {
      for (const name of fs.readdirSync(envDir)) {
        if (!name.endsWith('.gd') && !name.endsWith('.gdshader')) continue;
        const source = fs.readFileSync(path.join(envDir, name), 'utf8');
        emit(`${prefix}shared/tactical_environment/${name}`, relocate(source, prefix));
      }
    }
    const visionDir = path.join(root, 'prototypes/godot-shared/vision');
    if (fs.existsSync(visionDir)) {
      for (const name of fs.readdirSync(visionDir)) {
        if (!name.endsWith('.gd') && !name.endsWith('.gdshader')) continue;
        const source = fs.readFileSync(path.join(visionDir, name), 'utf8');
        emit(`${prefix}shared/vision/${name}`, relocate(source, prefix));
      }
    }
  }
}

if (!scriptsOnly) {
  const source = 'prototypes/godot-pecio/characters/scopes/stormwreck-aquatic.candidate.json';
  const scope = JSON.parse(fs.readFileSync(path.join(root, source), 'utf8'));
  const animations = Object.fromEntries(Object.entries(scope.animations)
    .filter(([, animation]) => ['swim', 'dive'].includes(animation.action)));
  // Both coastal maps read the same installed frames as the Pecio.
  const swimmingScope = relocate(JSON.stringify({ revision: scope.revision, animations }), 'pecio/');
  for (const prefix of ['', 'campamentos/']) {
    emit(`${prefix}characters/scopes/stormwreck-swimming.json`, swimmingScope);
  }
}

for (const cue of ['rise', 'whip', 'impact', 'dive']) {
  const relative = 'assets/audio/pleamar-octopus/' + cue + '.wav';
  emitBinary(relative, path.join(root, 'prototypes/godot-retiro', relative));
}

// Install the reviewed gestures once. All three native maps and the lab share them.
for (const [scope, validFrame] of [
  ['pleamar-octopus', /^characters\/imported\/sw-spore-octopus-pleamar-[a-z]+\/\d{2}-[a-z0-9-]+\.png$/],
  ['pleamar-idles', /^characters\/imported\/sw-[a-z-]+-pleamar-[a-z]+\/\d{2}-[a-z0-9-]+\.png$/],
  ['pleamar-duels', /^characters\/imported\/(?:mia|mike|maria|sw-spore-octopus)-pleamar-(?:brace|stagger|evade|whip|hook)\/\d{2}-\d{2}\.png$/],
  ['pleamar-sweep', /^characters\/imported\/(?:mia|mike|maria|sw-spore-octopus)-pleamar-sweep\/\d{2}-\d{2}\.png$/],
  ['pleamar-rescue', /^characters\/imported\/(?:mia|mike|maria)-pleamar-(?:hold|struggle|haul|recover)\/\d{2}-\d{2}\.png$/],
  ['pleamar-presa', /^characters\/imported\/sw-spore-octopus-pleamar-(?:coil|pulse|squeeze|tow|plunge|wrestle|resist|uncoil|snap)\/\d{2}-\d{2}\.png$/],
  ['pleamar-sever', /^characters\/imported\/sw-spore-octopus-pleamar-sever\/\d{2}-\d{2}\.png$/],
  ['pleamar-scar', /^characters\/imported\/sw-spore-octopus-pleamar-scar[a-z]+\/\d{2}-\d{2}\.png$/],
  ['pleamar-current', /^characters\/imported\/sw-spore-octopus-pleamar-flow[a-z]+\/\d{2}-\d{2}\.webp$/],
  ['pleamar-fauna', /^characters\/imported\/(?:sw-stirge|sw-fume-drake|sw-fire-snake|sw-violet-fungus|maria|mia|mike)-pleamar-[a-z]+\/\d{2}-\d{2}\.webp$/],
  ['pleamar-colony', /^characters\/imported\/(?:sw-sinensa|sw-myconid-adult|sw-myconid-sprout|maria|mia|mike)-pleamar-[a-z]+\/\d{2}-\d{2}\.webp$/],
  ['idle-compass', /^characters\/imported\/sw-compass-(?:mia|mike|maria)-(?:rest|guard)-(?:n|s|e|w|ne|nw|se|sw)\/\d{2}-\d{2}\.webp$/],
  ['pleamar-fall', /^characters\/imported\/sw-spore-octopus-pleamar-fall\/\d{2}-\d{2}\.png$/],
  ['pleamar-grip', /^characters\/imported\/(?:mia|mike|maria|sw-spore-octopus)-pleamar-grip\/\d{2}-\d{2}\.png$/],
  ['trinity-combat', /^characters\/imported\/sw-maria-combat-[a-z]+\/\d+-\d+\.png$/],
  ['idle-hd', /^characters\/imported\/sw-hd-(?:maria-(?:guard|rest)|(?:mia|mike)-(?:guard|rest|spell|hit)|zombie(?:-[234])?)\/\d+-\d+\.webp$/],
]) {
  const relative = 'characters/scopes/' + scope + '.json';
  const packPath = path.join(root, 'prototypes/godot-shared', relative);
  // A scope that only exists as `<scope>.candidate.json` has not been reviewed/promoted yet:
  // keep it out of the table build instead of aborting the whole build.
  if (!fs.existsSync(packPath)) {
    console.warn(`Aviso: ${relative} no existe (solo candidata sin revisar); se omite en la mesa.`);
    continue;
  }
  const pack = fs.readFileSync(packPath);
  const data = JSON.parse(pack);
  if (data.status !== 'reviewed-candidate' || data.revision !== data.review?.revision)
    throw new Error('Pending sprite review for ' + scope);
  emit(relative, pack);
  if (scope === 'idle-compass') {
    // The map scripts are relocated. Keep the texture paths in the shared root.
    for (const prefix of ['pecio/', 'campamentos/']) emit(prefix + relative, pack);
  }
  for (const clip of Object.values(data.animations)) {
    for (const frame of clip.runtimeFrames) {
      const file = frame.file.slice('res://'.length);
      if (!validFrame.test(file)) throw new Error('Invalid gesture frame ' + file);
      emitBinary(file, path.join(root, 'prototypes/godot-shared', file));
    }
  }
}

// Native hero reactions and weapon sequences. Only the requested view is decoded.
const heroSprites = path.join(root, 'prototypes/godot-shared/sprites');
for (const prefix of ['', 'pecio/', 'campamentos/']) {
  emit(prefix + 'sprites/hero_combat.gd', relocate(fs.readFileSync(path.join(heroSprites, 'hero_combat.gd'), 'utf8'), prefix));
  for (const name of fs.readdirSync(path.join(heroSprites, 'hero_combat'))) {
    if (!/\.(?:webp|json)$/.test(name)) continue;
    emitBinary(prefix + 'sprites/hero_combat/' + name, path.join(heroSprites, 'hero_combat', name));
  }
}

const integration = path.join(root, 'godot-table');
for (const file of fs.readdirSync(integration)) {
  emit(`table/${file}`, fs.readFileSync(path.join(integration, file)));
}
const adapters = Object.entries(os.networkInterfaces()).flatMap(([name, addresses]) =>
  (addresses ?? []).filter(ip => ip.family === 'IPv4' && !ip.internal && !ip.address.startsWith('169.254.'))
    .map(ip => ({ name, address: ip.address })));
const address = process.env.DUNGEONS_TABLE_ADDRESS ||
  adapters.find(ip => /wi-?fi|wlan|wireless/i.test(ip.name))?.address ||
  adapters.find(ip => /ethernet/i.test(ip.name) && !/virtual|vethernet/i.test(ip.name))?.address ||
  adapters[0]?.address || '127.0.0.1';
const port = Number(process.env.DUNGEONS_TABLE_PORT || 47930);
if (!Number.isInteger(port) || port < 1024 || port > 65535) throw new Error('Puerto de mesa no válido');
let commit = 'local';
try { commit = git('rev-parse', 'HEAD')[0].trim(); } catch { /* instalación sin .git */ }
emit('table/network.json', JSON.stringify({ address, port, commit }));
try {
  const { default: qr } = await import('qrcode');
  emit('table/join-qr.png', await qr.toBuffer(`http://${address}:${port}`, { width: 230 }));
} catch (error) {
  if (error.code !== 'ERR_MODULE_NOT_FOUND') throw error;
}
const baseProject = fs.readFileSync(path.join(root, 'prototypes/godot-retiro/project.godot'), 'utf8');
emit('project.godot', baseProject
  .replace(/^config\/name=.*$/m, 'config/name="Dungeons · Mesa Stormwreck"')
  .replace(/^run\/main_scene=.*$/m, 'run/main_scene="res://table/boot.tscn"')
  .replace(/^(SkillLoading=.*)$/m, '$1\nStormwreckTable="*res://table/table.gd"')
  .replace(/^\[editor_plugins\][\s\S]*$/m, '[editor]\n\nimport/use_multiple_threads=false\n'));

// Only files previously produced by this builder belong to this manifest.
if (scriptsOnly && Array.isArray(previous)) {
  // Preserve an older full manifest until the next complete assembly.
  console.log(`Scripts actualizados en ${destination}`);
  process.exit(0);
}
if (!scriptsOnly && fs.existsSync(manifest)) {
  for (const file of Array.isArray(previous) ? previous : Object.keys(previous)) {
    const absolute = path.resolve(destination, file);
    if (!Object.hasOwn(written, file) && absolute.startsWith(destination + path.sep) && fs.existsSync(absolute)) fs.unlinkSync(absolute);
  }
}
const buildImportEntries = obj => Object.fromEntries(
  Object.entries(obj)
    .filter(([k]) => !k.endsWith('.gd') && !k.endsWith('.gd.uid') && !k.startsWith('table/') && !k.startsWith('addons/'))
    .sort(([a], [b]) => a.localeCompare(b))
);
const prevImportJson = !Array.isArray(previous) ? JSON.stringify(buildImportEntries(previous)) : '';
const importJson = JSON.stringify(buildImportEntries(written));
fs.writeFileSync(manifest, JSON.stringify(written));
fs.writeFileSync(path.join(destination, '.table-import-manifest.json'), importJson);
const stampPath = path.join(destination, '.godot', 'table-imported.txt');
const classCachePath = path.join(destination, '.godot', 'global_script_class_cache.cfg');
if (prevImportJson && prevImportJson === importJson && fs.existsSync(stampPath) && fs.existsSync(classCachePath)) {
  fs.writeFileSync(stampPath, createHash('sha256').update(importJson).digest('hex') + '\n');
}
console.log(`Mesa Godot preparada en ${destination} (${Object.keys(written).length} archivos)`);
