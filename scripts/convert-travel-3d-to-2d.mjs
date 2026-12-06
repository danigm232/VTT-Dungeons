#!/usr/bin/env node
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(process.cwd());
const GODOT =
  process.env.GODOT_BIN ||
  'C:\\Users\\User\\AppData\\Local\\Microsoft\\WinGet\\Packages\\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\\Godot_v4.7.2-stable_win64_console.exe';

const RAW_DIR = path.join(ROOT, 'output', 'travel-2d-v3-b4', 'raw_3d2d');
const REF_DIR = path.join(ROOT, 'output', 'travel-2d-v3-b4', 'refs-3d');
const OUT_DIR = path.join(ROOT, 'prototypes', 'godot-travel', 'assets', 'art', 'v4_3d2d');
const CAPTURE_SCRIPT = path.join(ROOT, 'scripts', 'travel-3d-to-2d', 'capture_3d_to_2d.gd');
const STYLIZE_SCRIPT = path.join(ROOT, 'scripts', 'travel-3d-to-2d', 'stylize_3d_to_2d.gd');

fs.mkdirSync(RAW_DIR, { recursive: true });
fs.mkdirSync(REF_DIR, { recursive: true });
fs.mkdirSync(OUT_DIR, { recursive: true });

function sha256(filePath) {
  if (!fs.existsSync(filePath)) return null;
  return createHash('sha256').update(fs.readFileSync(filePath)).digest('hex');
}

function runGodot(projectRel, res, scriptAbs, extraArgs) {
  const projPath = path.join(ROOT, projectRel);
  const args = ['--path', projPath, '--resolution', res, '--script', scriptAbs, '--', ...extraArgs];
  console.log(`\n>>> Godot ${projectRel}: ${extraArgs.join(' ')}`);
  execFileSync(GODOT, args, { stdio: 'inherit', timeout: 180000 });
}

const skipRetiro = process.argv.includes('--skip-retiro');
const skipPecio = process.argv.includes('--skip-pecio');

if (!skipRetiro) {
  console.log('=== STAGE A1: CAPTURE REAL 3D RETIRO DEL DRAGON ===');
  runGodot('prototypes/godot-retiro', '1600x900', CAPTURE_SCRIPT, [
    '--target=retiro',
    `--raw-dir=${RAW_DIR}`,
    `--ref-dir=${REF_DIR}`,
  ]);
}

if (!skipPecio) {
  console.log('=== STAGE A2: CAPTURE REAL 3D PECIO ROSA DE LOS VIENTOS + DRAGON BONES ===');
  runGodot('prototypes/godot-pecio', '1800x900', CAPTURE_SCRIPT, [
    '--target=pecio',
    `--raw-dir=${RAW_DIR}`,
    `--ref-dir=${REF_DIR}`,
  ]);
}

console.log('=== STAGE B: HD-2D PAINTERLY / INK STYLIZATION & SHARED-RECT REGISTRATION ===');
execFileSync(
  GODOT,
  [
    '--headless',
    '--path',
    path.join(ROOT, 'prototypes', 'godot-travel'),
    '--script',
    STYLIZE_SCRIPT,
    '--',
    `--raw-dir=${RAW_DIR}`,
    `--out-dir=${OUT_DIR}`,
  ],
  { stdio: 'inherit', timeout: 120000 },
);

const entries = [
  {
    id: 'retiro_land_west',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: ['prototypes/godot-retiro/scripts/retreat_layout_builder.gd', 'prototypes/godot-retiro/scripts/retreat_temple_and_cliffs.gd'],
    camera: 'ORTHO pos=(26,29,196) look=(90,15,74) size=78',
    raw: 'retiro_terrestrial_raw.png',
    derived: 'v4_retiro_terrestrial.png',
    emissive: 'v4_retiro_terrestrial_emissive.png',
    ref_3d: 'retiro_3d_ref_terrestrial.png',
  },
  {
    id: 'retiro_sea_south',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: ['prototypes/godot-retiro/scripts/retreat_layout_builder.gd', 'prototypes/godot-retiro/scripts/retreat_temple_and_cliffs.gd'],
    camera: 'ORTHO pos=(94,23,215) look=(94,14.5,72) size=76',
    raw: 'retiro_maritime_raw.png',
    derived: 'v4_retiro_maritime.png',
    emissive: 'v4_retiro_maritime_emissive.png',
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_pier_3d',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: ['prototypes/godot-retiro/scripts/retreat_layout_builder.gd'],
    camera: 'ORTHO pier-centered South->North',
    raw: 'retiro_pier_3d_raw.png',
    derived: 'v4_retiro_pier_3d.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'pecio_ship_3d',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/hull_builder.gd', 'prototypes/godot-pecio/scripts/rigging_builder.gd', 'prototypes/godot-pecio/scripts/crows_nest_builder.gd'],
    camera: 'ORTHO pos=(-5,12,96) look=(-5,4.5,0) size=52 (shared union crop)',
    raw: 'pecio_ship_raw.png',
    derived: 'v4_pecio_ship.png',
    ghost_derived: 'v4_pecio_ship_ghost.png',
    ref_3d: 'pecio_3d_ref_full.png',
  },
  {
    id: 'pecio_dragon_bones_3d',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/dragon_bones_builder.gd'],
    camera: 'ORTHO pos=(-5,12,96) look=(-5,4.5,0) size=52 (shared union crop)',
    raw: 'pecio_bones_raw.png',
    derived: 'v4_pecio_bones.png',
    ref_3d: 'pecio_3d_ref_bones.png',
  },
  {
    id: 'pecio_reefs_3d',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/reef_builder.gd'],
    camera: 'ORTHO pos=(-5,12,96) look=(-5,4.5,0) size=52 (shared union crop)',
    raw: 'pecio_reefs_raw.png',
    derived: 'v4_pecio_reefs.png',
    ref_3d: 'pecio_3d_ref_full.png',
  },
  {
    id: 'pecio_approach_bones_3d',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/dragon_bones_builder.gd'],
    camera: 'ORTHO pos=(-34,8,74) look=(-34,0.5,8) size=34',
    raw: 'pecio_approach_bones_raw.png',
    derived: 'v4_pecio_approach_bones.png',
    ref_3d: 'pecio_3d_ref_bones.png',
  },
  {
    id: 'pleamar_b1_headland',
    source_scene: 'docs/design/TRAVEL_3D_TO_2D_CONTINUITY_CONTRACT.md',
    source_scripts: ['scripts/travel-3d-to-2d/extract_v4_landmarks.gd'],
    camera: '2D lateral headland exterior faithful to Cuevas de pleamar - Dia Grid.png',
    raw: null,
    derived: 'v4_pleamar_b1_headland.png',
    emissive: 'v4_pleamar_b1_emissive.png',
    ref_3d: null,
  },
  {
    id: 'pleamar_offshore_islet',
    source_scene: 'docs/design/TRAVEL_3D_TO_2D_CONTINUITY_CONTRACT.md',
    source_scripts: ['scripts/travel-3d-to-2d/extract_v4_landmarks.gd'],
    camera: '2D coastal sea islet faithful to Cuevas de pleamar - Dia Grid.png',
    raw: null,
    derived: 'v4_pleamar_islet.png',
    emissive: null,
    ref_3d: null,
  },
  {
    id: 'pleamar_p2_tidal_walkway',
    source_scene: 'docs/design/TRAVEL_3D_TO_2D_CONTINUITY_CONTRACT.md',
    source_scripts: ['scripts/travel-3d-to-2d/extract_v4_landmarks.gd', 'prototypes/godot-travel/shaders/travel_tidal_walkway.gdshader'],
    camera: '2D navigable coastal basalt tidal causeway for P2.4',
    raw: null,
    derived: 'v4_pleamar_tidal_walkway.png',
    emissive: null,
    ref_3d: null,
  },
  {
    id: 'hot_springs_crescent_cove',
    source_scene: 'docs/design/TRAVEL_3D_TO_2D_CONTINUITY_CONTRACT.md',
    source_scripts: ['scripts/travel-3d-to-2d/extract_v4_landmarks.gd'],
    camera: '2.5D lateral crescent cove open to ocean faithful to Agitacion aguas termales - Dia.jpg',
    raw: null,
    derived: 'v4_hot_springs_cove.png',
    emissive: 'v4_hot_springs_emissive.png',
    ref_3d: null,
  },
];

const manifest = {
  generated_at: new Date().toISOString(),
  pipeline_version: '3D-to-2D-V1',
  runtime_3d_dependency: false,
  entries: entries.map((e) => ({
    ...e,
    source_scene_sha256: sha256(path.join(ROOT, e.source_scene)),
    source_script_hashes: Object.fromEntries(e.source_scripts.map((s) => [s, sha256(path.join(ROOT, s))])),
    raw_sha256: e.raw ? sha256(path.join(RAW_DIR, e.raw)) : null,
    derived_sha256: sha256(path.join(OUT_DIR, e.derived)),
    derived_bytes: fs.existsSync(path.join(OUT_DIR, e.derived)) ? fs.statSync(path.join(OUT_DIR, e.derived)).size : 0,
    emissive_sha256: e.emissive ? sha256(path.join(OUT_DIR, e.emissive)) : null,
    ghost_sha256: e.ghost_derived ? sha256(path.join(OUT_DIR, e.ghost_derived)) : null,
  })),
};

const manifestPath = path.join(OUT_DIR, 'CONTINUITY_MANIFEST_3D2D.json');
fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2));
console.log(`\n3D2D_PIPELINE_COMPLETE manifest=${manifestPath} entries=${manifest.entries.length}`);
