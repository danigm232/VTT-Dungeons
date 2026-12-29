#!/usr/bin/env node
/**
 * Reusable 3D-to-2D Expedition Art Pipeline (3D-to-2D-V2 — EXP01-R2 Fase 11)
 * Captures canonical 3D Godot scenes (Retiro, Pecio, Campamento Playa) using perspective
 * depth-holdout passes, stylizes them into pixel-aligned HD-2D sprites, and writes the
 * cryptographic Geographic Continuity Manifest (CONTINUITY_MANIFEST_3D2D.json).
 *
 * Flags:
 *   --skip-capture          Skip 3D Godot capture stages and run stylize + manifest from existing raw_3d2d
 *   --skip-retiro           Skip Retiro 3D capture
 *   --skip-pecio            Skip Pecio 3D capture
 *   --skip-playa            Skip Campamento Playa 3D capture
 *   --raw-dir=<path>        Custom raw capture directory
 *   --ref-dir=<path>        Custom 3D reference capture directory
 *   --driver=<d3d12|vulkan> Rendering driver (default: d3d12 for MX350 safety)
 */
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const GODOT =
  process.env.GODOT_BIN ||
  'C:\\Users\\User\\AppData\\Local\\Microsoft\\WinGet\\Packages\\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\\Godot_v4.7.2-stable_win64_console.exe';

function getArg(prefix, fallback) {
  const hit = process.argv.find((a) => a.startsWith(prefix));
  return hit ? hit.slice(prefix.length) : fallback;
}

const RAW_DIR = path.resolve(ROOT, getArg('--raw-dir=', path.join('output', 'exp01-r2', 'raw_3d2d')));
const REF_DIR = path.resolve(ROOT, getArg('--ref-dir=', path.join('output', 'exp01-r2', 'refs_3d')));
const OUT_DIR = path.join(ROOT, 'prototypes', 'godot-travel', 'assets', 'art', 'v4_3d2d');
const DRIVER = getArg('--driver=', 'd3d12');
const CAPTURE_SCRIPT = path.join(ROOT, 'scripts', 'travel-3d-to-2d', 'capture_3d_to_2d.gd');
const STYLIZE_SCRIPT = path.join(ROOT, 'scripts', 'travel-3d-to-2d', 'stylize_3d_to_2d.gd');

fs.mkdirSync(RAW_DIR, { recursive: true });
fs.mkdirSync(REF_DIR, { recursive: true });
fs.mkdirSync(OUT_DIR, { recursive: true });

function sha256(filePath) {
  if (!filePath || !fs.existsSync(filePath)) return null;
  return createHash('sha256').update(fs.readFileSync(filePath)).digest('hex');
}

function runGodot(projectRel, res, scriptAbs, extraArgs) {
  const projPath = path.join(ROOT, projectRel);
  const args = [
    '--rendering-driver',
    DRIVER,
    '--path',
    projPath,
    '--resolution',
    res,
    '--script',
    scriptAbs,
    '--',
    ...extraArgs,
  ];
  console.log(`\n>>> Godot [${DRIVER}] ${projectRel}: ${extraArgs.join(' ')}`);
  execFileSync(GODOT, args, { stdio: 'inherit', timeout: 240000 });
}

const skipCapture = process.argv.includes('--skip-capture');
const retiroMaritimeOnly = process.argv.includes('--retiro-maritime-only');
const skipRetiro = skipCapture || process.argv.includes('--skip-retiro');
const skipPecio = skipCapture || retiroMaritimeOnly || process.argv.includes('--skip-pecio');
const skipPlaya = skipCapture || retiroMaritimeOnly || process.argv.includes('--skip-playa');

if (!skipRetiro) {
  console.log('=== STAGE A1: CAPTURE REAL 3D RETIRO DEL DRAGON (MARITIME + HINTERLAND + PIER) ===');
  runGodot('prototypes/godot-retiro', '1920x1080', CAPTURE_SCRIPT, [
    '--target=retiro_maritime',
    `--raw-dir=${RAW_DIR}`,
    `--ref-dir=${REF_DIR}`,
  ]);
}

if (!skipPecio) {
  console.log('=== STAGE A2: CAPTURE REAL 3D PECIO ROSA DE LOS VIENTOS (PERSPECTIVE + Z-HOLDOUT) ===');
  runGodot('prototypes/godot-pecio', '1920x1080', CAPTURE_SCRIPT, [
    '--target=pecio',
    `--raw-dir=${RAW_DIR}`,
    `--ref-dir=${REF_DIR}`,
  ]);
}

if (!skipPlaya) {
  console.log('=== STAGE A3: CAPTURE REAL 3D CAMPAMENTO PLAYA (HD COVE LANDMARK FOR R1.2) ===');
  runGodot('prototypes/godot-campamentos', '1920x1080', CAPTURE_SCRIPT, [
    '--target=camp_playa',
    `--raw-dir=${RAW_DIR}`,
    `--ref-dir=${REF_DIR}`,
  ]);
}

console.log('=== STAGE B: HD-2D PAINTERLY / INK STYLIZATION & SHARED-RECT REGISTRATION ===');
const stylizeArgs = [
  '--headless',
  '--path',
  path.join(ROOT, 'prototypes', 'godot-travel'),
  '--script',
  STYLIZE_SCRIPT,
  '--',
  `--raw-dir=${RAW_DIR}`,
  `--out-dir=${OUT_DIR}`,
];
if (retiroMaritimeOnly) stylizeArgs.push('--retiro-maritime-only');
if (skipRetiro) stylizeArgs.push('--skip-retiro');
execFileSync(GODOT, stylizeArgs, { stdio: 'inherit', timeout: 120000 });

const manifestPath = path.join(OUT_DIR, 'CONTINUITY_MANIFEST_3D2D.json');
const prevById = new Map();
if (fs.existsSync(manifestPath)) {
  try {
    const prev = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
    for (const pe of prev.entries || []) prevById.set(pe.id, pe);
  } catch {}
}

const entries = [
  {
    id: 'retiro_land_west',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-retiro/scripts/retreat_layout_builder.gd',
      'prototypes/godot-retiro/scripts/retreat_temple_and_cliffs.gd',
    ],
    camera: 'ORTHO pos=(30,21,216) look=(94,16.5,74) size=98',
    orientation: 'SW->NE terrestrial trail approach',
    raw: 'retiro_terrestrial_raw.png',
    derived: 'v4_retiro_terrestrial.png',
    emissive: 'v4_retiro_terrestrial_emissive.png',
    ref_3d: 'retiro_3d_ref_terrestrial.png',
  },
  {
    id: 'retiro_sea_south_v2',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-retiro/scripts/retreat_layout_builder.gd',
      'prototypes/godot-retiro/scripts/retreat_temple_and_cliffs.gd',
      'prototypes/godot-retiro/scripts/retreat_cove_hydrology.gd',
      'prototypes/godot-retiro/scripts/retreat_aquatic_builder.gd',
    ],
    camera: 'PERSPECTIVE fov=38 far=1120 pos=(62,24.5,428) look=(62,14.5,68) mode=d4_sanctuary_cliffs z>=50m sea_holdout=-0.30m',
    orientation: 'D4 physically unified sanctuary massif (Temple A5, Cloister A1-A4, Winch A2, Stairs, Front Cliffs, Waterfall & Restored Expanded Beach/Lagoon) + linear 3D Z-depth map',
    raw: 'retiro_maritime_raw.png',
    derived: 'v4_retiro_maritime.png',
    depth_map: 'v4_retiro_d4_depth.png',
    emissive: 'v4_retiro_maritime_emissive.png',
    shore_foam: 'v4_retiro_maritime_shore_foam.png',
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_d1_mountains_v3',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: ['prototypes/godot-retiro/scripts/retreat_layout_builder.gd'],
    camera: 'PERSPECTIVE shared camera fov=38 pos=(62,24.5,428) look=(62,14.5,68) mode=d1_mountains',
    orientation: 'D1 interior Stormwreck volcanic mountains & 280 rooted pines (scroll_eff=0.46, real 3D Z-depth map, full hidden backing behind Retiro)',
    raw: 'retiro_d1_mountains_raw.png',
    derived: 'v4_retiro_d1_mountains.png',
    depth_map: 'v4_retiro_d1_depth.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_d2_back_forest_v3',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: ['prototypes/godot-retiro/scripts/retreat_layout_builder.gd'],
    camera: 'PERSPECTIVE shared camera fov=38 pos=(62,24.5,428) look=(62,14.5,68) mode=d2_back_forest z<=60m y>=13.5m',
    orientation: 'D2 back pine forest & high northern ridge (scroll_eff=0.68, real 3D Z-depth map, full hidden forest backing behind Temple A5 & Cloister)',
    raw: 'retiro_d2_back_forest_raw.png',
    derived: 'v4_retiro_d2_back_forest.png',
    depth_map: 'v4_retiro_d2_depth.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_d3_mid_slopes_v3',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-retiro/scripts/retreat_layout_builder.gd',
      'prototypes/godot-retiro/scripts/retreat_cove_hydrology.gd',
    ],
    camera: 'PERSPECTIVE shared camera fov=38 pos=(62,24.5,428) look=(62,14.5,68) mode=d3_mid_slopes z<=74m',
    orientation: 'D3 WestCoast headland + locked West Coastal Trail, EastCoast headland & solid rear cliff backing (scroll_eff=0.88, real 3D Z-depth map) + dedicated surf foam',
    raw: 'retiro_d3_mid_slopes_raw.png',
    derived: 'v4_retiro_d3_mid_slopes.png',
    depth_map: 'v4_retiro_d3_depth.png',
    shore_foam: 'v4_retiro_d3_shore_foam.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_hinterland_v2',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: ['prototypes/godot-retiro/scripts/retreat_layout_builder.gd'],
    camera: 'PERSPECTIVE shared camera fov=38 pos=(62,24.5,428) look=(62,14.5,68) IslandHinterlandContinuity isolated',
    orientation: 'Stormwreck Island continuous volcanic mountain interior for western flank & non-R1 routes',
    raw: 'retiro_hinterland_raw.png',
    derived: 'v4_retiro_hinterland.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_pier_3d',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-retiro/scripts/retreat_layout_builder.gd',
      'prototypes/godot-retiro/scripts/retreat_cove_hydrology.gd',
    ],
    camera: 'PERSPECTIVE shared union with retiro_sea_south_v2 (South->North) mode=d5_beach_pier',
    orientation: 'D5 sunlit oak Z1 RicketyWoodenPier + LagoonOutletFootbridge (scroll_eff=1.00) + dedicated pier foam',
    raw: 'retiro_pier_3d_raw.png',
    derived: 'v4_retiro_pier_3d.png',
    shore_foam: 'v4_retiro_d5_pier_foam.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'retiro_d6_near_rocks_v3',
    source_scene: 'prototypes/godot-retiro/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-retiro/scripts/retreat_layout_builder.gd',
      'prototypes/godot-retiro/scripts/retreat_aquatic_builder.gd',
    ],
    camera: 'PERSPECTIVE shared union with retiro_sea_south_v2 (South->North) mode=d6_near_rocks',
    orientation: 'D6 near coastal breakwater arc (DragonTeethReefPerimeter) + WinchSeaRocks + offshore crags (scroll_eff=1.09) + dedicated surf foam',
    raw: 'retiro_d6_near_rocks_raw.png',
    derived: 'v4_retiro_d6_near_rocks.png',
    shore_foam: 'v4_retiro_d6_rocks_foam.png',
    emissive: null,
    ref_3d: 'retiro_3d_ref_maritime.png',
  },
  {
    id: 'camp_playa_cove_3d',
    source_scene: 'prototypes/godot-campamentos/scenes/camp_wreck_beach.tscn',
    source_scripts: ['prototypes/godot-campamentos/scripts/camp_base_builder.gd'],
    camera: 'PERSPECTIVE fov=35 pos=center+(0,0.22*span,1.15*span) sea_holdout=-0.05m',
    orientation: 'Lateral northern sandy cove landmark for R1.2 coastal leg',
    raw: 'camp_playa_raw.png',
    derived: 'v4_camp_playa_cove.png',
    shore_foam: 'v4_camp_playa_foam.png',
    emissive: null,
    ref_3d: 'camp_playa_3d_ref.png',
  },
  {
    id: 'pecio_ship_3d_v2',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-pecio/scripts/hull_builder.gd',
      'prototypes/godot-pecio/scripts/rigging_builder.gd',
      'prototypes/godot-pecio/scripts/crows_nest_builder.gd',
    ],
    camera: 'PERSPECTIVE fov=33.5 far=480 pos=(-2,8.2,84) look=(-2,2.2,0) sea_holdout=-2.92m reef_holdout=true',
    orientation: 'South(+Z)->North(-Z) starboard broadside perspective matching pecio_3d_ref_full.png 1:1',
    raw: 'pecio_ship_raw.png',
    derived: 'v4_pecio_ship.png',
    ghost_derived: 'v4_pecio_ship_ghost.png',
    water_foam: 'v4_pecio_water_foam.png',
    ref_3d: 'pecio_3d_ref_full.png',
  },
  {
    id: 'pecio_dragon_bones_front_v2',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/dragon_bones_builder.gd'],
    camera: 'PERSPECTIVE fov=33.5 pos=(-2,8.2,84) look=(-2,2.2,0) holdout=[ShipVessel,Reefs,Sea]',
    orientation: 'Z-occluded foreground starboard Clyssavar ribs & skull ONLY (zero port ribs piercing hull)',
    raw: 'pecio_bones_raw.png',
    derived: 'v4_pecio_bones.png',
    ref_3d: 'pecio_3d_ref_bones.png',
  },
  {
    id: 'pecio_dragon_bones_back_v2',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/dragon_bones_builder.gd'],
    camera: 'PERSPECTIVE fov=33.5 pos=(-2,8.2,84) look=(-2,2.2,0) holdout=[Reefs,Sea]',
    orientation: 'Full/back Clyssavar skeleton behind ship & persisting on vanished_forever',
    raw: 'pecio_bones_full_raw.png',
    derived: 'v4_pecio_bones_back.png',
    ref_3d: 'pecio_3d_ref_bones.png',
  },
  {
    id: 'pecio_reefs_3d_v2',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: ['prototypes/godot-pecio/scripts/reef_builder.gd'],
    camera: 'PERSPECTIVE fov=33.5 pos=(-2,8.2,84) look=(-2,2.2,0) sea_holdout=-2.92m',
    orientation: 'Volcanic SternReef & BowReef basalt formations emerging from water',
    raw: 'pecio_reefs_raw.png',
    derived: 'v4_pecio_reefs.png',
    ref_3d: 'pecio_3d_ref_full.png',
  },
  {
    id: 'pecio_approach_bones_3d_v2',
    source_scene: 'prototypes/godot-pecio/scenes/main.tscn',
    source_scripts: [
      'prototypes/godot-pecio/scripts/dragon_bones_builder.gd',
      'prototypes/godot-pecio/scripts/reef_builder.gd',
    ],
    camera: 'PERSPECTIVE fov=32 pos=(-40,5.4,72) look=(-40,0.8,4) max_world_x=-16 (Reefs + DistantSkeletalSpires)',
    orientation: 'R1.3 emergent reef shoals & partial bone spires grounded in surf (no floating full spine)',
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
    source_scripts: [
      'scripts/travel-3d-to-2d/extract_v4_landmarks.gd',
      'prototypes/godot-travel/shaders/travel_tidal_walkway.gdshader',
    ],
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
  pipeline_version: '3D-to-2D-V3',
  expedition_baseline: 'EXP01-R3',
  runtime_3d_dependency: false,
  metric_scale_contract: {
    measured_from: ['prototypes/godot-retiro/scenes/main.tscn', 'prototypes/godot-pecio/scenes/main.tscn', 'prototypes/godot-campamentos/scenes/camp_wreck_beach.tscn'],
    heroes_m: { tall: 1.78, dwarf: 1.32, halfling: 0.96 },
    rowboat_m: { length: 4.60, beam: 1.68, rail_height: 0.60 },
    pecio_m: { hull_length: 61.50, total_length: 71.54, beam: 20.60, main_freeboard: 3.05, crow_height_above_sea: 18.05, mast_total_above_sea: 26.51, ratio_to_rowboat: 13.37 },
    dragon_remains_m: { skull_span: 12.82, skull_height: 10.79, skeleton_span: 89.25 },
    retiro_m: { cloister_width: 151.86, temple_summit_height: 40.02, pier_length: 9.25, hinterland_width: 535.29, hinterland_height: 61.36, river_length: 184.67 },
    camp_playa_m: { cove_width: 129.50, playable_beach_width: 37.50, cliff_height: 13.63, pine_height: 9.60 },
  },
  geographic_contract: {
    pdf_references: ['p.5 Stormwreck Island Map', 'p.10-11 Dragon Rest', 'p.14 & p.17 Island Exploration', 'p.23 Compass Rose Approach', 'p.25 Compass Rose Decks'],
    retiro_axes: { west: '-X (Pleamar/WestCoastContinuity)', east: '+X (A2/Observatory/EastCoastContinuity)', north: '-Z (IslandHinterlandContinuity)', south: '+Z (Harbor Sea/Pier)' },
    pecio_axes: { stern_sw: '-X (C3/C4/C5/C9 breach + Clyssavar skull 3/4 sea profile)', bow_ne: '+X (C2/C6/C7/bowsprit)', starboard_approach: '+Z (South sea approach)', sea_level_y: -3.05 },
    travel_2d_route_r1: { px_per_km: 1440, total_world_px: 5760, continuous_coastal_strip: 'x=-1320..3940 (100% opaque)', origin: 'retiro_pier (km 0.22, x=317px, offshore 88m)', lateral_cove: 'camp_playa (R1.2 km 2.04, x=2938px, sep=2621px, offshore 96m)', cape_and_islets: 'R1.3 cape x=3940px + NW volcanic islet chain', destination: 'pecio_south (R1.4 km 3.74-4.00, x=5386px, offshore 132m)' },
  },
  entries: entries.map((e) => {
    const prev = prevById.get(e.id) || {};
    const rawHash = e.raw ? (sha256(path.join(RAW_DIR, e.raw)) || prev.raw_sha256 || null) : null;
    const refHash = e.ref_3d ? (sha256(path.join(REF_DIR, e.ref_3d)) || prev.ref_3d_sha256 || null) : null;
    return {
      ...e,
      source_scene_sha256: sha256(path.join(ROOT, e.source_scene)),
      source_script_hashes: Object.fromEntries(e.source_scripts.map((s) => [s, sha256(path.join(ROOT, s))])),
      raw_sha256: rawHash,
      derived_sha256: sha256(path.join(OUT_DIR, e.derived)),
      derived_bytes: fs.existsSync(path.join(OUT_DIR, e.derived)) ? fs.statSync(path.join(OUT_DIR, e.derived)).size : 0,
      depth_map_sha256: e.depth_map ? sha256(path.join(OUT_DIR, e.depth_map)) : null,
      emissive_sha256: e.emissive ? sha256(path.join(OUT_DIR, e.emissive)) : null,
      ghost_sha256: e.ghost_derived ? sha256(path.join(OUT_DIR, e.ghost_derived)) : null,
      foam_sha256: (e.shore_foam || e.water_foam) ? sha256(path.join(OUT_DIR, e.shore_foam || e.water_foam)) : null,
      ref_3d_sha256: refHash,
    };
  }),
};

fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2));
console.log(`\n3D2D_PIPELINE_COMPLETE version=3D-to-2D-V3 manifest=${manifestPath} entries=${manifest.entries.length}`);
