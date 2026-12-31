class_name PleamarCaveBuilder
extends Node3D

## Constructor 3D modular de Las Cuevas de Pleamar (Cap. 2 · Stormwreck Isle).
## Revisión Fase 1.3 + Base Fase 2 (27/12/2026):
## - Arquitectura de revelado progresivo SALA POR SALA (RoomShell_b1..RoomShell_b6 · 60b44b5e):
##   * Solo se recorta el borde frontal SUR inmediato de la sala activa; muros norte, oeste y este
##     permanecen siempre a altura completa (ef406039).
##   * Las salas no visitadas/no activas permanecen cubiertas bajo techumbre de basalto volcánico.
## - Continuaciones escénicas costeras más allá de ambas salidas (izquierda/oeste y derecha/este · ff1451b0)
##   + macizo volcánico trasero detrás de B4/B5/B6 (sin océano asomando tras los muros traseros).
## - Escaleras exteriores Oeste y Sureste ensanchadas (2,65 m) y totalmente despejadas (c3313b40).
## - Pasarela costera NW continua sin charcos/muescas contra el acantilado (439ddcc5).
## - Agua B1 con shader HD-2D de remolinos de esporas tornasoladas/arcoíris (Fase 2).

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const BasaltKit = preload("res://scripts/pleamar/pleamar_basalt_kit.gd")
const WaterfallKit = preload("res://water/river_waterfall_kit.gd")
const MapExitScript = preload("res://scripts/map_exit.gd")
const RowboatModel = preload("res://scripts/rowboat_model.gd")

var current_sea_level_y: float = PleamarStruct.ELEV_TIDE_LOW

var mat_basalt_interior: ShaderMaterial
var mat_basalt_exterior: ShaderMaterial
var mat_basalt_stair_worn: ShaderMaterial
var mat_basalt_section_cut: ShaderMaterial
var mat_basalt_vault: ShaderMaterial
var mat_walkway_basalt: ShaderMaterial
var mat_coastal_moss_tuft: ShaderMaterial
var mat_floor_stone: ShaderMaterial
var mat_floor_damp: ShaderMaterial
var mat_floor_b3_rot: ShaderMaterial
var mat_ocean_water: ShaderMaterial
var mat_pond_water_upper: ShaderMaterial
var mat_pond_water_lower: ShaderMaterial
var mat_pond_water: ShaderMaterial
var mat_waterfall_core: ShaderMaterial
var mat_waterfall_veil: ShaderMaterial
var mat_waterfall_splash: ShaderMaterial

var ocean_mesh_node: MeshInstance3D
var b2_upper_pond_mesh: MeshInstance3D
var b2_lower_pond_mesh: MeshInstance3D
var b2_waterfall_root: Node3D
var cutaway_front_mmi: MultiMeshInstance3D
var exterior_vault_shell: Node3D
var exterior_coast_overhang_shell: Node3D
var interior_upper_walls_shell: Node3D
var room_shells: Dictionary = {} # room_id ("b1".."b6") -> Node3D (techo + frente sur superior de ESA sala)
var scenic_continuations_root: Node3D
var rowboat_node: Node3D
var rowboat_present: bool = false
var _b1_stone_faces := {}

# Proyección de las caras superiores visibles. Las cajas de navegación cubren
# casillas enteras y no describen las muescas ni el vuelo de cada cornisa.
func _index_b1_stones(surface: MeshInstance3D) -> void:
	_b1_stone_faces.clear()
	var faces := surface.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var tri := PackedVector2Array()
		var top := INF
		for j in 3:
			var v := surface.global_transform*faces[i+j]
			top = minf(top,v.y)
			tri.append(Vector2(v.x,v.z))
		if top < PleamarStruct.ELEV_WALKWAY_SUBMERGED-0.11: continue
		var bounds := Rect2(tri[0],Vector2.ZERO).expand(tri[1]).expand(tri[2])
		for x in range(floori(bounds.position.x),floori(bounds.end.x)+1):
			for y in range(floori(bounds.position.y),floori(bounds.end.y)+1):
				var key := Vector2i(x,y)
				if not _b1_stone_faces.has(key): _b1_stone_faces[key]=[]
				_b1_stone_faces[key].append(tri)

func has_b1_stone(point: Vector3) -> bool:
	var p := Vector2(point.x,point.z)
	for tri in _b1_stone_faces.get(Vector2i(p.floor()),[]):
		if Geometry2D.is_point_in_polygon(p,tri): return true
	return false
var _waterfall_sfx_player: AudioStreamPlayer3D = null

var _hex_unit_mesh: ArrayMesh
var _rock_meshes: Array[ArrayMesh] = []
var _coast_mesh: ArrayMesh
var _moss_clump_mesh: ArrayMesh
var _mat_weathered_oak: StandardMaterial3D
var _mat_weathered_iron: StandardMaterial3D
var _rng := RandomNumberGenerator.new()

func build_all() -> void:
	_rng.seed = 20261227
	PleamarStruct.clear_grid_cache()
	PleamarStruct.ensure_grid()
	_hex_unit_mesh = BasaltKit.create_hex_column_mesh(0.47, 1.0, 0.08, true)
	_coast_mesh = BasaltKit.create_sea_worn_mesh()
	_rock_meshes = [
		BasaltKit.create_sculpted_volcanic_rock_mesh(0),
		BasaltKit.create_sculpted_volcanic_rock_mesh(1),
		BasaltKit.create_sculpted_volcanic_rock_mesh(2),
	]
	_moss_clump_mesh = _create_draping_moss_clump_mesh()
	_init_materials()

	_build_ocean_and_seabed()
	_build_cavern_floors_and_colliders()
	_build_tidal_walkways_and_stairs()
	_build_b2_two_levels_ponds_and_waterfall()
	_build_hex_basalt_walls_and_room_shells()
	_build_interior_rocks_and_landmarks()
	_build_exterior_sea_stacks_and_spawns()
	_build_scenic_coastal_continuations()
	_build_sculpted_rocks_and_pebbles()

func _init_materials() -> void:
	# Basalto volcánico PBR con variación por columna, humedad cavernosa y línea oscura de marea
	mat_basalt_interior = BasaltKit.make_basalt_material(Color("#4c5866"), 0.84, current_sea_level_y, false, false)
	mat_basalt_exterior = BasaltKit.make_basalt_material(Color("#5d6a78"), 0.82, current_sea_level_y, false, false, true)
	mat_basalt_exterior.set_shader_parameter("allow_coastal_moss", 0.92)

	# Peldaños naturales desgastados sin musgo verde plano (01 y 03)
	mat_basalt_stair_worn = BasaltKit.make_basalt_material(Color("#616e7c"), 0.80, current_sea_level_y, false, true, true)
	mat_basalt_stair_worn.set_shader_parameter("allow_coastal_moss", 0.0)

	mat_basalt_vault = BasaltKit.make_basalt_material(Color("#262f3a"), 0.92, current_sea_level_y, false, false)
	mat_basalt_vault.set_shader_parameter("allow_coastal_moss", 0.0)

	mat_basalt_section_cut = BasaltKit.make_basalt_material(Color("#465260"), 0.86, current_sea_level_y, true, false)
	mat_walkway_basalt = BasaltKit.make_basalt_material(Color("#5c6876"), 0.78, current_sea_level_y, false, false)
	mat_coastal_moss_tuft = _make_coastal_moss_drape_material()
	_mat_weathered_oak = _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#85715c"), 0.86, 0.65)
	var wood_nrm := load("res://assets/textures/wood-normal-v1.png") as Texture2D
	if wood_nrm:
		_mat_weathered_oak.normal_texture = wood_nrm
		_mat_weathered_oak.normal_scale = 0.65
	_mat_weathered_iron = StandardMaterial3D.new()
	_mat_weathered_iron.albedo_color = Color("#283037")
	_mat_weathered_iron.metallic = 0.58
	_mat_weathered_iron.roughness = 0.62

	# Suelos cavernosos PBR con relieve de basalto y charcos especulares (ROUGHNESS ~0.075) que reflejan hongos y cristales
	mat_floor_stone = BasaltKit.make_wet_cavern_floor_material(Color("#526070"), Color("#1a2530"), 0.54)
	mat_floor_damp = BasaltKit.make_wet_cavern_floor_material(Color("#3e4d5c"), Color("#121d27"), 0.78)
	mat_floor_b3_rot = _make_b3_rotting_floor_material()

	mat_ocean_water = _make_tidal_ocean_shader()
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	mat_pond_water_upper = _make_b2_pond_ripple_shader(
		PleamarStruct.cell_to_world(45.4, 15.0, PleamarStruct.ELEV_B2_UPPER_POND_WATER),
		0.42
	)
	mat_pond_water_lower = _make_b2_pond_ripple_shader(
		PleamarStruct.cell_to_world(45.4, 20.8, PleamarStruct.ELEV_B2_LOWER_POND_WATER),
		0.88
	)
	mat_pond_water = mat_pond_water_lower
	mat_waterfall_core = WaterfallKit.create_waterfall_material(nrm, {
		"is_outer": false,
		"flow_speed": 1.95,
		"foam_intensity": 0.84,
	})
	mat_waterfall_veil = WaterfallKit.create_waterfall_material(nrm, {
		"is_outer": true,
		"flow_speed": 2.35,
		"foam_intensity": 0.92,
	})
	mat_waterfall_splash = _make_waterfall_splash_material()

func _make_pbr_floor_mat(tex_path: String, tint: Color, rough: float, uv_sc: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var alb := load(tex_path) as Texture2D
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if alb:
		m.albedo_texture = alb
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.02
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.85
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(uv_sc, uv_sc, uv_sc)
	return m

## Material orgánico sombrío de vegetación podrida, humus fibroso y charcos cenagosos especulares para B3 (Despensa)
func _make_b3_rotting_floor_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	return 0.55 * vnoise(p) + 0.30 * vnoise(p * 2.3 + vec2(4.1, -1.9)) + 0.15 * vnoise(p * 5.1);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_tex = texture(albedo_tex, v_wp.xz * 0.34).rgb;
	vec3 earth_tex = texture(macro_tex, v_wp.xz * 0.52 + vec2(1.7, -2.3)).rgb;
	float n_macro = fbm(v_wp.xz * 0.48);
	float n_patch = fbm(v_wp.xz * 1.15 + vec2(-3.2, 2.4));
	float n_fibers = vnoise(vec2(v_wp.x * 4.2 + sin(v_wp.z * 2.5), v_wp.z * 3.8));
	float rot_mask = smoothstep(0.28, 0.72, n_macro * 0.65 + n_patch * 0.35);
	float dark_peat = smoothstep(0.45, 0.78, fbm(v_wp.xz * 0.72 + vec2(5.1, -3.4)));
	float slime_puddle = smoothstep(0.54, 0.72, fbm(v_wp.xz * 0.38 + vec2(-2.7, 3.3)));

	vec3 compost_brown = vec3(0.15, 0.11, 0.075);
	vec3 rot_olive = vec3(0.14, 0.18, 0.09);
	vec3 dark_humus = vec3(0.065, 0.055, 0.042);
	vec3 decaying_mulch = vec3(0.23, 0.16, 0.10);
	vec3 bog_slime = vec3(0.06, 0.10, 0.075);

	float lum = dot(base_tex * 0.48 + earth_tex * 0.52, vec3(0.333));
	vec3 col = mix(compost_brown, rot_olive, rot_mask) * mix(0.62, 1.48, lum);
	col = mix(col, dark_humus, dark_peat * 0.58);
	col = mix(col, decaying_mulch, smoothstep(0.58, 0.86, n_fibers) * 0.52);
	col = mix(col, bog_slime, slime_puddle * 0.82);

	vec3 rock_n = texture(normal_tex, v_wp.xz * 0.72).rgb * 2.0 - 1.0;
	vec3 detail_n = texture(normal_tex, v_wp.xz * 1.85 + vec2(0.5, -0.7)).rgb * 2.0 - 1.0;
	vec3 organic_n = normalize(mix(rock_n, detail_n, 0.45));
	vec3 flat_n = vec3(0.0, 0.0, 1.0);
	NORMAL_MAP = normalize(mix(organic_n, flat_n, slime_puddle * 0.90)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.75, 0.25, slime_puddle);
	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.09, slime_puddle);
	SPECULAR = mix(0.22, 0.88, slime_puddle);
	METALLIC = 0.03;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var alb := load("res://assets/textures/coastal-rock.png") as Texture2D
	var mac := load("res://assets/textures/earth.webp") as Texture2D
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if alb:
		sm.set_shader_parameter("albedo_tex", alb)
	if mac:
		sm.set_shader_parameter("macro_tex", mac)
	if nrm:
		sm.set_shader_parameter("normal_tex", nrm)
	return sm

## Material orgánico oscuro de almohadillas de musgo costero atlántico (integrado con el basalto húmedo en 01 y 03)
func _make_coastal_moss_drape_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_wp;
varying vec4 v_col;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
}

void fragment() {
	float n1 = vnoise(v_wp.xz * 2.8 + vec2(v_wp.y * 2.1));
	float n2 = vnoise(v_wp.xz * 7.5 - vec2(v_wp.y * 3.4));
	float tuft = n1 * 0.65 + n2 * 0.35;
	vec3 dark_peat = vec3(0.055, 0.095, 0.045);
	vec3 mid_moss = vec3(0.115, 0.205, 0.085);
	vec3 heather_tip = vec3(0.175, 0.265, 0.115);
	vec3 col = mix(dark_peat, mix(mid_moss, heather_tip, smoothstep(0.32, 0.84, tuft)), smoothstep(0.10, 0.85, UV.y));
	ALBEDO = col * v_col.rgb;
	NORMAL_MAP = texture(normal_tex, v_wp.xz * 1.4 + vec2(v_wp.y * 0.8)).rgb;
	NORMAL_MAP_DEPTH = 1.25;
	ROUGHNESS = 0.91;
	SPECULAR = 0.12;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if nrm:
		sm.set_shader_parameter("normal_tex", nrm)
	return sm

## Shader de agua cristalina con ondas concéntricas y espuma turbulenta para los dos estanques de B2
func _make_b2_pond_ripple_shader(ripple_origin_world: Vector3, splash_strength: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform vec3 ripple_origin = vec3(28.0, 3.1, 1.2);
uniform float splash_power = 0.85;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = mod(TIME * 1.45, 62.8318);
	float radial_uv = clamp((0.5 - UV.x) / 0.48, 0.0, 1.0);
	float dist_plunge = length(v_wp.xz - ripple_origin.xz);

	float n1 = vnoise(v_wp.xz * 2.2 + vec2(t * 0.35, -t * 0.45));
	float n2 = vnoise(v_wp.xz * 4.8 - vec2(t * 0.55, t * 0.25));
	float noise_lace = n1 * 0.6 + n2 * 0.4;

	// Ondas concéntricas que se expanden desde la caída de la cascada hasta las orillas
	float wave_ring = sin(dist_plunge * 4.6 - t * 3.4 + noise_lace * 1.8);
	float ring_crest = pow(max(0.0, wave_ring), 5.0) * exp(-dist_plunge * 0.22) * splash_power;

	// Espuma calada orgánica (no un disco blanco plano) en la zona de impacto y borde rocoso
	float plunge_lace = (1.0 - smoothstep(0.4, 2.35, dist_plunge)) * smoothstep(0.36, 0.78, noise_lace + wave_ring * 0.25) * splash_power;
	float edge_foam = smoothstep(0.84, 0.99, radial_uv) * smoothstep(0.42, 0.76, noise_lace) * 0.65;
	float foam = clamp(plunge_lace * 0.88 + ring_crest * 0.52 + edge_foam, 0.0, 0.92);

	vec2 dir_p = normalize(v_wp.xz - ripple_origin.xz + vec2(0.001));
	vec3 nxz = normalize(vec3(
		dir_p.x * wave_ring * 0.22 * exp(-dist_plunge * 0.18) + (n1 - 0.5) * 0.18,
		1.0,
		dir_p.y * wave_ring * 0.22 * exp(-dist_plunge * 0.18) + (n2 - 0.5) * 0.18
	));
	NORMAL = normalize((VIEW_MATRIX * vec4(nxz, 0.0)).xyz);

	vec3 deep_water = vec3(0.018, 0.088, 0.145);
	vec3 mid_teal = vec3(0.048, 0.22, 0.28);
	vec3 foam_tint = vec3(0.78, 0.94, 0.97);
	vec3 base_w = mix(deep_water, mid_teal, smoothstep(0.25, 0.95, radial_uv) * 0.7 + ring_crest * 0.3);

	ALBEDO = mix(base_w, foam_tint, foam);
	EMISSION = vec3(0.06, 0.24, 0.30) * (ring_crest * 0.45 + plunge_lace * 0.28);
	ROUGHNESS = mix(0.08, 0.62, foam);
	SPECULAR = 0.82;
	METALLIC = 0.05;
	ALPHA = clamp(mix(0.86, 0.96, foam), 0.0, 0.97);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("ripple_origin", ripple_origin_world)
	sm.set_shader_parameter("splash_power", splash_strength)
	return sm

func _make_waterfall_splash_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float t = mod(TIME * 2.2, 62.8318);
	float lace = vnoise(p * 4.4 + vec2(0.0, -t * 0.65)) * 0.6 + vnoise(p * 9.2 - vec2(t * 0.38, 0.0)) * 0.4;
	float r_warped = r + (lace - 0.5) * 0.36;
	float rings = pow(max(0.0, sin(r * 14.0 - t * 2.6 + sin(ang * 5.0) * 0.7)), 3.2);
	float mask = (1.0 - smoothstep(0.10, 0.88, r_warped)) * smoothstep(0.36, 0.80, lace + rings * 0.38);
	ALBEDO = mix(vec3(0.24, 0.72, 0.82), vec3(0.78, 0.93, 0.97), smoothstep(0.34, 0.84, lace + rings * 0.28));
	ALPHA = clamp(mask * 0.64 * (1.0 - smoothstep(0.52, 0.92, r_warped)), 0.0, 0.66);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

## Shader AAA del mar exterior y canal profundo de B1:
## - Agua marina oscura y profunda (sin zonas negras aplastadas ni mancha opaca verde-amarilla).
## - Remolinos filamentosos finos de esporas bioluminiscentes (cian, turquesa, violeta y magenta) en superficie.
## - Espuma marina animada rompiendo en la base de acantilados/farallones y ondas/espuma alrededor del bote.
func _make_tidal_ocean_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform vec3 shallow_col : source_color = vec3(0.045, 0.185, 0.245);
uniform vec3 deep_col : source_color = vec3(0.015, 0.068, 0.118);
uniform vec3 foam_col : source_color = vec3(0.86, 0.93, 0.97);
uniform vec3 boat_world_pos = vec3(2.85, 0.08, 27.45);
// B1: centro XZ, segundos desde el contacto e intensidad. Cero en acecho.
uniform vec4 b1_impact = vec4(0.0);
uniform vec4 b1_mantle = vec4(0.0);
uniform vec4 b1_ichor = vec4(0.0);
uniform vec4 b1_arms[8];
uniform float wave_amp = 0.085;
uniform float wave_speed = 1.05;
uniform float spore_sheen : hint_range(0.0, 1.0) = 0.92;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.04 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = mod(TIME * wave_speed, 125.6637);
	float w1 = sin(wp.x * 0.55 + wp.z * 0.72 - t * 2.1) * 0.6;
	float w2 = cos(wp.x * 1.15 - wp.z * 0.88 + t * 2.8) * 0.4;
	float calm_tunnel = smoothstep(6.0, 22.0, wp.z);
	VERTEX.y += (w1 + w2) * wave_amp * mix(0.28, 1.0, calm_tunnel);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = mod(TIME * wave_speed, 128.0);
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 3.2;
	if (depth_raw > 0.0001) {
		vec4 vd = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
		if (abs(vd.w) > 0.0001) {
			vd.xyz /= vd.w;
			water_depth = max(0.0, VERTEX.z - vd.z);
		}
	}
	float depth_t = clamp(water_depth / 3.6, 0.0, 1.0);
	float n1 = vnoise(v_world_pos.xz * 0.90 + vec2(t * 0.35, -t * 0.45));
	float n2 = vnoise(v_world_pos.xz * 2.35 - vec2(t * 0.55, t * 0.30));
	float n3 = vnoise(v_world_pos.xz * 5.20 + vec2(t * 0.25, t * 0.40));

	// Espuma marina animada en la base de acantilados, escollos y pasarelas
	float surf_pulse = 0.5 + 0.5 * sin(water_depth * 7.5 - t * 2.6 + n1 * 2.4);
	float cliff_surf = (1.0 - smoothstep(0.0, 0.95, water_depth))
		* smoothstep(0.30, 0.76, n1 * 0.45 + n2 * 0.35 + surf_pulse * 0.42);
	float inner_splash = (1.0 - smoothstep(0.0, 0.32, water_depth)) * smoothstep(0.24, 0.68, n2 * 0.6 + n3 * 0.4);
	float crest_foam = smoothstep(0.80, 0.95, n1 * 0.55 + n2 * 0.45) * 0.20;

	// Espuma y ondas elípticas alrededor del casco del bote de aproximación
	vec2 boat_rel = v_world_pos.xz - boat_world_pos.xz;
	float ca = cos(0.541);
	float sa = -sin(0.541);
	vec2 boat_loc = vec2(boat_rel.x * ca - boat_rel.y * sa, boat_rel.x * sa + boat_rel.y * ca);
	float boat_hull_d = length(boat_loc / vec2(2.35, 0.98));
	float boat_ring_wave = sin(boat_hull_d * 9.5 - t * 2.8 + n2 * 1.4);
	float boat_foam = smoothstep(0.82, 1.04, boat_hull_d) * (1.0 - smoothstep(1.06, 1.62, boat_hull_d))
		* smoothstep(0.22, 0.78, n2 * 0.55 + (boat_ring_wave * 0.5 + 0.5) * 0.55);
	float boat_ripples = pow(max(0.0, boat_ring_wave), 4.0) * smoothstep(0.95, 1.2, boat_hull_d) * (1.0 - smoothstep(1.4, 2.9, boat_hull_d));

	vec3 nxz = normalize(vec3(
		(n1 - 0.5) * 0.34 + boat_rel.x * boat_ring_wave * 0.08 * (1.0 - smoothstep(1.0, 2.8, boat_hull_d)),
		1.0,
		(n2 - 0.5) * 0.34 + boat_rel.y * boat_ring_wave * 0.08 * (1.0 - smoothstep(1.0, 2.8, boat_hull_d))
	));
	NORMAL = normalize((VIEW_MATRIX * vec4(nxz, 0.0)).xyz);

	float foam = clamp(cliff_surf * 0.72 + inner_splash * 0.48 + crest_foam + boat_foam * 0.46 + boat_ripples * 0.22, 0.0, 0.94);
	float wake = 0.0;
	if (b1_impact.w > 0.0) {
		vec2 delta = v_world_pos.xz - b1_impact.xy;
		float radius = length(delta);
		float front = radius - b1_impact.z * 3.8 + 0.18 * (n3 - 0.5);
		float strength = b1_impact.w * (1.0 - smoothstep(0.1, 1.48, b1_impact.z));
		float band = strength * (1.0 - smoothstep(0.1, 0.82, abs(front)));
		float crest = 0.5 + 0.5 * cos(front * 18.0 + n2);
		wake = band * crest;
		// El frente rompe con más fuerza en poca profundidad, junto a la roca.
		foam = clamp(foam + wake * (0.44 + n3 * 0.46 + (1.0 - depth_t) * 0.55), 0.0, 1.0);
		nxz.xz += delta / max(0.01, radius) * band * sin(front * 14.0) * 0.68;
		NORMAL = normalize((VIEW_MATRIX * vec4(nxz, 0.0)).xyz);
	}

	// Agua marina profunda con sutil dispersión abisal azul-petróleo (nunca negra plana #000 en interior B1)
	vec3 col = mix(shallow_col, deep_col, depth_t);
	float caustic_hint = smoothstep(0.54, 0.86, n2 * 0.6 + n3 * 0.4) * (1.0 - depth_t * 0.65);
	col += vec3(0.012, 0.048, 0.068) * (0.45 + caustic_hint);

	// Remolinos FINOS filamentosos concentrados en la boca B1 y degradados suavemente hacia la bahía (AAA-03 / AAA-05)
	vec2 mouth_rel = v_world_pos.xz - vec2(8.0, 22.0);
	float along = mouth_rel.x * 0.857 - mouth_rel.y * 0.515;
	float across = abs(mouth_rel.x * 0.515 + mouth_rel.y * 0.857);
	float channel_ribbon = exp(-pow(across / mix(3.9, 7.2, smoothstep(10.0, -14.0, along)), 2.0));
	float stream_fade = smoothstep(-21.0, -1.5, along) * (1.0 - smoothstep(15.0, 25.0, along));
	float outer_taper = mix(0.42, 1.0, smoothstep(-14.0, 3.0, along));
	float plume_mask = channel_ribbon * stream_fade * outer_taper;

	vec2 warp_uv = v_world_pos.xz * 0.24 + vec2(-t * 0.065, t * 0.042);
	float w_a = fbm(warp_uv);
	float w_b = fbm(warp_uv * 1.45 + vec2(w_a * 2.6, -w_a * 2.1) + vec2(t * 0.05, -t * 0.035));

	// Hebras finas mediante crestas agudas de fase (filamentos delicados sobre el agua oscura)
	float ribbon_1 = pow(max(0.0, 1.0 - abs(sin(w_b * 10.5 + w_a * 3.8 + across * 0.35 - t * 0.42))), 7.0);
	float ribbon_2 = pow(max(0.0, 1.0 - abs(cos(w_b * 16.5 - w_a * 5.2 - t * 0.32))), 10.0) * 0.72;
	float micro_spores = smoothstep(0.83, 0.96, n3 * 0.65 + n2 * 0.35) * smoothstep(0.35, 0.75, w_b) * 0.65;
	float swirl_band = clamp(ribbon_1 + ribbon_2 + micro_spores, 0.0, 1.0);

	// Paleta bioluminiscente fría/mágica: cian, turquesa, violeta y magenta (evitando verde-amarillo lechoso)
	float hue_t = fract(w_b * 1.85 + w_a * 0.9 - t * 0.06);
	vec3 c_cyan = vec3(0.12, 0.92, 0.96);
	vec3 c_violet = vec3(0.62, 0.28, 0.98);
	vec3 c_magenta = vec3(0.94, 0.26, 0.74);
	vec3 c_turq = vec3(0.16, 0.96, 0.72);
	vec3 spore_col = mix(
		mix(c_cyan, c_violet, smoothstep(0.0, 0.45, hue_t)),
		mix(c_magenta, c_turq, smoothstep(0.55, 1.0, hue_t)),
		smoothstep(0.35, 0.70, hue_t)
	);

	float irid_strength = plume_mask * swirl_band * spore_sheen * (1.0 - foam * 0.75);
	// La profundidad apaga las vetas luminosas. Las puntas rompen la superficie.
	vec2 local_b1 = v_world_pos.xz - b1_mantle.xy;
	float depth_shadow = 0.0;
	float bow_wave = 0.0;
	if (b1_mantle.w > 0.0 && dot(local_b1,local_b1) < 25.0) {
		vec2 p = local_b1 + (vec2(n1,n2)-0.5)*0.33;
		float r = length(p*vec2(0.79,1.02));
		float shade = 1.0 - smoothstep(0.86,1.67,r);
		float ripples = 0.0;
		for (int k=0; k<8; k++) {
			vec4 arm = b1_arms[k];
			if (dot(arm.xy,arm.xy) < 0.0001) { continue; }
			float u = clamp(dot(p,arm.xy)/max(0.01,dot(arm.xy,arm.xy)),0.0,1.0);
			vec2 bend = vec2(-arm.y,arm.x)*arm.z*u*(1.0-u);
			float d = length(p-arm.xy*u-bend);
			shade = max(shade,1.0-smoothstep(0.13,0.71-0.43*u,d));
			float ring = length(p-arm.xy);
			float crest = max(0.0,cos(ring*23.0-b1_mantle.z*7.0));
			ripples += arm.w*crest*crest*crest*(1.0-smoothstep(0.04,0.93,ring));
		}
		bow_wave = 4.0*shade*(1.0-shade)*b1_mantle.w;
		depth_shadow = shade*b1_mantle.w;
		shade = depth_shadow;
		float swell = cos(r*9.0-b1_mantle.z*3.1+n2);
		// Pequeños anillos de aire que nacen sobre el lomo y se disipan.
		vec2 cell = (local_b1+vec2(n1,n2)*0.10)*3.2;
		float seed = fract(dot(floor(cell),vec2(0.618,0.379)));
		float age = fract(b1_mantle.z*0.68+seed);
		float bubble = length(fract(cell)-0.5)-age*0.24;
		ripples += (1.0-smoothstep(0.018,0.066,abs(bubble)))*depth_shadow
			*smoothstep(0.60,0.98,seed)*sin(age*3.14159);
		nxz.xz += p/max(r,0.15)*bow_wave*swell*0.32;
		NORMAL = normalize((VIEW_MATRIX * vec4(nxz,0.0)).xyz);
		irid_strength *= 1.0-0.94*shade;
		col *= 1.0-0.85*shade;
		foam = clamp(foam*(1.0-shade*0.8)+ripples*0.74,0.0,1.0);
		wake += ripples*0.34;
	}
	float hull_shadow = 1.0-smoothstep(0.63,1.18,boat_hull_d);
	irid_strength *= 0.48*(1.0-hull_shadow);
	col = mix(col, spore_col * 0.42, irid_strength * 0.52) * (1.0-0.64*hull_shadow);

	ALBEDO = mix(col, foam_col, foam);
	EMISSION = vec3(0.008, 0.030, 0.046)*(1.0-depth_shadow) + spore_col * irid_strength * 0.56 + vec3(0.24, 0.83, 0.90) * wake;
	EMISSION += vec3(0.018,0.23,0.25)*bow_wave*(0.35+n3);
	// La mancha pertenece al agua y sigue su cota aunque se oculte el guardián.
	vec2 ichor_delta = v_world_pos.xz - b1_ichor.xy;
	if (b1_ichor.z > 0.0 && dot(ichor_delta,ichor_delta) < 20.25) {
		vec2 eddy = (vec2(n1,n2)-0.5)*0.55;
		float radius = length((ichor_delta + eddy)*vec2(0.84,1.08));
		float edge = radius/max(b1_ichor.z,0.01) + (n2-0.5)*0.29 + (n3-0.5)*0.12;
		float density = (1.0-smoothstep(0.52,1.17,edge))*b1_ichor.w;
		float lace = 1.0-smoothstep(0.01,0.11,abs(edge-0.84));
		float flecks = smoothstep(0.72,0.90,n3);
		ALBEDO = mix(ALBEDO,vec3(0.028,0.32,0.024),density*0.86);
		EMISSION = EMISSION*(1.0-0.86*density) + vec3(0.26,1.0,0.045)*density*(0.27+n1*0.53+lace*0.75+flecks*1.6);
	}
	ROUGHNESS = mix(0.10, 0.72, foam);
	SPECULAR = 0.74*(1.0-depth_shadow);
	METALLIC = 0.06;
	ALPHA = clamp(mix(0.87, 0.97, max(depth_t, foam)), 0.0, 0.98);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

func _build_ocean_and_seabed() -> void:
	var sea_root := Node3D.new()
	sea_root.name = "ExteriorAndTidalSea"
	add_child(sea_root)

	var seabed_body := StaticBody3D.new()
	seabed_body.name = "SeabedBody"
	sea_root.add_child(seabed_body)

	var seabed_mesh := MeshInstance3D.new()
	seabed_mesh.name = "SeabedPlane"
	var sb_pm := PlaneMesh.new()
	sb_pm.size = Vector2(540.0, 540.0)
	seabed_mesh.mesh = sb_pm
	seabed_mesh.material_override = mat_floor_damp
	seabed_mesh.position = Vector3(0.0, PleamarStruct.ELEV_SEABED_DEEP, 0.0)
	seabed_body.add_child(seabed_mesh)

	var sb_col := CollisionShape3D.new()
	var sb_box := BoxShape3D.new()
	sb_box.size = Vector3(540.0, 1.0, 540.0)
	sb_col.shape = sb_box
	sb_col.position = Vector3(0.0, PleamarStruct.ELEV_SEABED_DEEP - 0.5, 0.0)
	seabed_body.add_child(sb_col)

	ocean_mesh_node = MeshInstance3D.new()
	ocean_mesh_node.name = "OceanAndB1Water"
	var om := PlaneMesh.new()
	om.size = Vector2(540.0, 540.0)
	om.subdivide_width = 96
	om.subdivide_depth = 96
	ocean_mesh_node.mesh = om
	ocean_mesh_node.material_override = mat_ocean_water
	ocean_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean_mesh_node.position = Vector3(0.0, current_sea_level_y, 0.0)
	sea_root.add_child(ocean_mesh_node)

func _build_cavern_floors_and_colliders() -> void:
	var floors_root := StaticBody3D.new()
	floors_root.name = "CavernFloorsBody"
	add_child(floors_root)

	var st_dry := SurfaceTool.new()
	st_dry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_damp := SurfaceTool.new()
	st_damp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_b3 := SurfaceTool.new()
	st_b3.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tile := PleamarStruct.TILE_METERS
	for r in range(PleamarStruct.GRID_ROWS):
		for c in range(PleamarStruct.GRID_COLS):
			var kind := PleamarStruct.get_cell_kind(c, r)
			if kind in [
				PleamarStruct.CellKind.ROCK_WALL,
				PleamarStruct.CellKind.OPEN_SEA,
				PleamarStruct.CellKind.SEA_STACK,
				PleamarStruct.CellKind.B1_CHANNEL,
				PleamarStruct.CellKind.TIDAL_WALKWAY,
				PleamarStruct.CellKind.CLIFF_STAIR_W,
				PleamarStruct.CellKind.CLIFF_STAIR_E,
				PleamarStruct.CellKind.B1_TO_B2_STAIR,
				PleamarStruct.CellKind.B2_EAST_STAIR,
			]:
				continue

			var h := PleamarStruct.ELEV_CAVE_MAIN if kind == PleamarStruct.CellKind.B6_BOULDER else PleamarStruct.get_floor_height_at_cell(c, r)
			var g := PleamarStruct.cell_to_grid(c, r)
			var x0 := float(g.x) * tile
			var z0 := float(g.y) * tile
			var x1 := x0 + tile
			var z1 := z0 + tile

			if kind == PleamarStruct.CellKind.B3_FLOOR:
				_append_slab_prism(st_b3, x0, x1, z0, z1, h, PleamarStruct.ELEV_SEABED_DEEP)
			elif kind in [PleamarStruct.CellKind.B2_LOWER_POND, PleamarStruct.CellKind.B2_UPPER_POND, PleamarStruct.CellKind.B2_WATERFALL]:
				_append_slab_prism(st_damp, x0, x1, z0, z1, h, PleamarStruct.ELEV_SEABED_DEEP)
			else:
				_append_slab_prism(st_dry, x0, x1, z0, z1, h, PleamarStruct.ELEV_SEABED_DEEP)

	var dry_mesh := st_dry.commit()
	var dry_mi := MeshInstance3D.new()
	dry_mi.name = "CavernDryFloorMesh"
	dry_mi.mesh = dry_mesh
	dry_mi.material_override = mat_floor_stone
	dry_mi.set_meta("grid_surface", true)
	floors_root.add_child(dry_mi)

	var damp_mesh := st_damp.commit()
	var damp_mi := MeshInstance3D.new()
	damp_mi.name = "CavernDampBasinMesh"
	damp_mi.mesh = damp_mesh
	damp_mi.material_override = mat_floor_damp
	damp_mi.set_meta("grid_surface", true)
	floors_root.add_child(damp_mi)

	var b3_mesh := st_b3.commit()
	var b3_mi := MeshInstance3D.new()
	b3_mi.name = "CavernB3RottingFloorMesh"
	b3_mi.mesh = b3_mesh
	b3_mi.material_override = mat_floor_b3_rot
	b3_mi.set_meta("grid_surface", true)
	floors_root.add_child(b3_mi)

	if dry_mesh and dry_mesh.get_surface_count() > 0:
		var dc := CollisionShape3D.new()
		dc.name = "CavernDryFloorTrimesh"
		dc.shape = dry_mesh.create_trimesh_shape()
		floors_root.add_child(dc)
	if damp_mesh and damp_mesh.get_surface_count() > 0:
		var wc := CollisionShape3D.new()
		wc.name = "CavernDampFloorTrimesh"
		wc.shape = damp_mesh.create_trimesh_shape()
		floors_root.add_child(wc)
	if b3_mesh and b3_mesh.get_surface_count() > 0:
		var bc := CollisionShape3D.new()
		bc.name = "CavernB3RottingFloorTrimesh"
		bc.shape = b3_mesh.create_trimesh_shape()
		floors_root.add_child(bc)

func _append_slab_prism(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y_top: float, y_bot: float) -> void:
	var p00 := Vector3(x0, y_top, z0)
	var p10 := Vector3(x1, y_top, z0)
	var p11 := Vector3(x1, y_top, z1)
	var p01 := Vector3(x0, y_top, z1)
	var b00 := Vector3(x0, y_bot, z0)
	var b10 := Vector3(x1, y_bot, z0)
	var b11 := Vector3(x1, y_bot, z1)
	var b01 := Vector3(x0, y_bot, z1)

	_st_quad(st, p00, p10, p11, p01, Vector3.UP)
	_st_quad(st, p01, p11, b11, b01, Vector3.BACK)
	_st_quad(st, p10, p00, b00, b10, Vector3.FORWARD)
	_st_quad(st, p11, p10, b10, b11, Vector3.RIGHT)
	_st_quad(st, p00, p01, b01, b00, Vector3.LEFT)

func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_normal(n)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 1)); st.add_vertex(d)

func _build_tidal_walkways_and_stairs() -> void:
	var tidal_root := Node3D.new()
	tidal_root.name = "B1AndExteriorTidalArchitecture"
	add_child(tidal_root)

	var walkway_body := StaticBody3D.new()
	walkway_body.name = "TidalBasaltWalkwaysBody"
	walkway_body.set_meta("climbable_basalt", true)
	tidal_root.add_child(walkway_body)

	var hex_xforms: Array[Transform3D] = []
	var hex_cols: Array[Color] = []
	var shore_xforms: Array[Transform3D] = []
	var shore_cols: Array[Color] = []
	var shore_rng := RandomNumberGenerator.new()
	shore_rng.seed = 246
	var ledges := SurfaceTool.new()
	ledges.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b1_ledges := SurfaceTool.new()
	b1_ledges.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cracks := RandomNumberGenerator.new()
	cracks.seed = 1132
	var tile := PleamarStruct.TILE_METERS

	for r in range(PleamarStruct.GRID_ROWS):
		for c in range(PleamarStruct.GRID_COLS):
			if PleamarStruct.get_cell_kind(c, r) != PleamarStruct.CellKind.TIDAL_WALKWAY:
				continue
			var g := PleamarStruct.cell_to_grid(c, r)
			var cx := (float(g.x) + 0.5) * tile
			var cz := (float(g.y) + 0.5) * tile
			var top_y := PleamarStruct.ELEV_WALKWAY_SUBMERGED

			var col := CollisionShape3D.new()
			col.name = "Safe_Landing_TidalWalkway_%d_%d" % [c, r]
			var box := BoxShape3D.new()
			var h_col := top_y - PleamarStruct.ELEV_SEABED_DEEP
			box.size = Vector3(tile, h_col, tile)
			col.shape = box
			col.position = Vector3(cx, top_y - h_col * 0.5, cz)
			walkway_body.add_child(col)
			var outside := PleamarStruct.get_room_id_for_cell(c, r) == "exterior"
			var stones := shore_xforms if outside else hex_xforms
			var shades := shore_cols if outside else hex_cols
			var sea_south := outside and PleamarStruct.get_cell_kind(c, r + 1) == PleamarStruct.CellKind.OPEN_SEA
			var channel_adj := (not outside) and (
				PleamarStruct.get_cell_kind(c, r + 1) == PleamarStruct.CellKind.B1_CHANNEL
				or PleamarStruct.get_cell_kind(c + 1, r) == PleamarStruct.CellKind.B1_CHANNEL
				or PleamarStruct.get_cell_kind(c - 1, r) == PleamarStruct.CellKind.B1_CHANNEL
			)
			# Romper la regularidad de rejilla TANTO en el exterior como en la boca/interior de B1 (c8e84d4d):
			var jx := cracks.randf_range(-0.26, 0.26)
			var jz := cracks.randf_range(-0.22, 0.14 if (sea_south or channel_adj) else 0.22)
			var jy := cracks.randf_range(-0.036, 0.038)
			var yaw := cracks.randf_range(-0.58, 0.58)
			var frame := Transform3D(Basis(Vector3.UP, yaw), Vector3(cx + jx, top_y + jy, cz + jz))
			var slab_w := tile * cracks.randf_range(1.04, 1.42)
			var slab_d := tile * (cracks.randf_range(0.84, 1.12) if (sea_south or channel_adj) else cracks.randf_range(0.98, 1.28))
			if outside:
				BasaltKit.append_coastal_tread(ledges, frame, slab_w, slab_d, cracks, 2 if sea_south else -1)
			else:
				BasaltKit.append_coastal_tread(b1_ledges, frame, slab_w, slab_d, cracks, 2 if channel_adj else -1)

			for sub_z: float in [-0.36, 0.36]:
				for sub_x: float in [-0.36, 0.36]:
					var px: float = cx + sub_x + _rng.randf_range(-0.12, 0.12)
					var pz: float = cz + sub_z + _rng.randf_range(-0.12, 0.12)
					var py_top := top_y + _rng.randf_range(-0.075, 0.015)
					var h := py_top - PleamarStruct.ELEV_SEABED_DEEP
					var r_sc := _rng.randf_range(0.86, 1.28)
					var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc))
					if outside:
						var stretch := shore_rng.randf_range(1.0, 1.65)
						basis = basis.scaled(Vector3(stretch, (h - 0.15) / h, shore_rng.randf_range(0.97, 1.18)))
					else:
						basis = basis.scaled(Vector3(_rng.randf_range(0.92, 1.42), (h - 0.12) / h, _rng.randf_range(0.90, 1.32)))
					stones.append(Transform3D(basis, Vector3(px, PleamarStruct.ELEV_SEABED_DEEP, pz)))
					var sh := _rng.randf_range(0.76, 1.10)
					shades.append(Color(sh, sh * 1.01, sh * 1.04, 1.0))
			if (outside and sea_south) or channel_adj:
				var lip := Vector3(cx + shore_rng.randf_range(-0.54, 0.54), -0.26, cz + tile * 0.46)
				for k in shore_rng.randi_range(1, 4):
					var offset := Vector3(shore_rng.randf_range(-0.46, 0.46), 0.0, shore_rng.randf_range(-0.08, 0.40))
					var size := shore_rng.randf_range(0.32, 0.84)
					var pebble := Basis(Vector3.UP, shore_rng.randf_range(0.0, TAU)).scaled(Vector3(size, size * 0.72, size * 0.80))
					shore_xforms.append(Transform3D(pebble, lip + offset))
					shore_cols.append(Color(0.84, 0.90, 0.95) if outside else Color(0.68, 0.78, 0.84))

	BasaltKit.spawn_hex_multimesh(walkway_body, "MM_TidalWalkwayHexColumns", _coast_mesh, mat_walkway_basalt, hex_xforms, hex_cols, true)
	BasaltKit.spawn_hex_multimesh(walkway_body, "MM_ShorePath", BasaltKit.create_sea_worn_mesh(true), mat_basalt_exterior, shore_xforms, shore_cols, true)
	BasaltKit.add_coastal_treads(walkway_body, "ShoreLedges", ledges, mat_basalt_stair_worn)
	BasaltKit.add_coastal_treads(walkway_body, "B1MouthIrregularLedges", b1_ledges, mat_basalt_stair_worn)
	_index_b1_stones(walkway_body.get_node("B1MouthIrregularLedges"))

	# Escaleras exteriores OESTE y SURESTE ensanchadas a 2,65 m con peldaños desgastados (cero musgo plano · 01 y 03)
	BasaltKit.build_basalt_staircase(
		tidal_root,
		"ExteriorWestCliffStaircase",
		[
			PleamarStruct.cell_to_world(2.0, 22.6, 9.8),
			PleamarStruct.cell_to_world(5.8, 25.0, 6.8),
			PleamarStruct.cell_to_world(9.6, 27.6, 3.7),
			PleamarStruct.cell_to_world(13.2, 30.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
		],
		2.65,
		_coast_mesh,
		mat_basalt_stair_worn,
		_rng,
		true,
		mat_basalt_exterior
	)

	BasaltKit.build_basalt_staircase(
		tidal_root,
		"ExteriorEastCliffStaircase",
		[
			PleamarStruct.cell_to_world(46.2, 39.2, 8.6),
			PleamarStruct.cell_to_world(42.4, 38.6, 5.8),
			PleamarStruct.cell_to_world(38.8, 37.8, 3.0),
			PleamarStruct.cell_to_world(35.2, 36.8, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
		],
		2.75,
		_coast_mesh,
		mat_basalt_stair_worn,
		_rng,
		true,
		mat_basalt_exterior
	)

	# Rampa rocosa volcánica natural con salto B1 -> B2 (cd3723ea · conserva nombre contenedor para tests)
	var landing_root := Node3D.new()
	landing_root.name = "B1ToB2LandingStaircase"
	landing_root.set_meta("is_jump_ramp", true)
	tidal_root.add_child(landing_root)
	_build_b1_to_b2_jump_ramp(landing_root)

	# Continuación física y caminable del sendero superior oeste hacia el camino 2D del bosque P1 (d4916aee)
	_build_west_cliff_trail_extension(tidal_root)
	# Continuación orgánica del sendero superior este curvando tras el cabo costero hacia El Retiro (17eaa0d9)
	_build_east_cliff_trail_extension(tidal_root)

func _build_b1_to_b2_jump_ramp(parent: Node3D) -> void:
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "B1ToB2RockyJumpRamp"
	ramp_body.set_meta("climbable_basalt", true)
	ramp_body.set_meta("is_jump_ramp", true)
	parent.add_child(ramp_body)

	# Rampa volcánica escalonada con base maciza anclada al lecho marino (elimina aspecto de losa flotante 'antigravity' · d750bd00)
	var p_base_l := PleamarStruct.cell_to_world(40.1, 30.05, PleamarStruct.ELEV_WALKWAY_SUBMERGED)
	var p_base_r := PleamarStruct.cell_to_world(44.0, 30.05, PleamarStruct.ELEV_WALKWAY_SUBMERGED)
	var p_lip_l := PleamarStruct.cell_to_world(40.5, 27.78, PleamarStruct.B1_RAMP_LIP_Y)
	var p_lip_r := PleamarStruct.cell_to_world(43.6, 27.78, PleamarStruct.B1_RAMP_LIP_Y)
	var y_bot := PleamarStruct.ELEV_SEABED_DEEP

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_x := 10
	var segs_z := 10
	for iz in range(segs_z):
		var v0 := float(iz) / float(segs_z)
		var v1 := float(iz + 1) / float(segs_z)
		for ix in range(segs_x):
			var u0 := float(ix) / float(segs_x)
			var u1 := float(ix + 1) / float(segs_x)
			var pt00 := _b1_ramp_surf_pt(p_base_l, p_base_r, p_lip_l, p_lip_r, u0, v0)
			var pt10 := _b1_ramp_surf_pt(p_base_l, p_base_r, p_lip_l, p_lip_r, u1, v0)
			var pt11 := _b1_ramp_surf_pt(p_base_l, p_base_r, p_lip_l, p_lip_r, u1, v1)
			var pt01 := _b1_ramp_surf_pt(p_base_l, p_base_r, p_lip_l, p_lip_r, u0, v1)
			var n := (pt11 - pt01).cross(pt00 - pt01).normalized()
			if n.y < 0.0:
				n = -n
			st.set_normal(n)
			st.set_uv(Vector2(u0 * 2.2, v1 * 2.2)); st.add_vertex(pt01)
			st.set_uv(Vector2(u1 * 2.2, v1 * 2.2)); st.add_vertex(pt11)
			st.set_uv(Vector2(u1 * 2.2, v0 * 2.2)); st.add_vertex(pt10)
			st.set_normal(n)
			st.set_uv(Vector2(u0 * 2.2, v1 * 2.2)); st.add_vertex(pt01)
			st.set_uv(Vector2(u1 * 2.2, v0 * 2.2)); st.add_vertex(pt10)
			st.set_uv(Vector2(u0 * 2.2, v0 * 2.2)); st.add_vertex(pt00)

	# Talud ensanchado hacia abajo hasta el fondo marino para lectura de roca volcánica enraizada y pesada
	var spread_bot := 0.85
	_st_quad(st, p_lip_r, p_lip_l, Vector3(p_lip_l.x - spread_bot, y_bot, p_lip_l.z - 0.35), Vector3(p_lip_r.x + spread_bot, y_bot, p_lip_r.z - 0.35), Vector3.FORWARD)
	_st_quad(st, p_base_l, p_base_r, Vector3(p_base_r.x + spread_bot, y_bot, p_base_r.z + 0.55), Vector3(p_base_l.x - spread_bot, y_bot, p_base_l.z + 0.55), Vector3.BACK)
	_st_quad(st, p_lip_l, p_base_l, Vector3(p_base_l.x - spread_bot, y_bot, p_base_l.z + 0.55), Vector3(p_lip_l.x - spread_bot, y_bot, p_lip_l.z - 0.35), Vector3.LEFT)
	_st_quad(st, p_base_r, p_lip_r, Vector3(p_lip_r.x + spread_bot, y_bot, p_lip_r.z - 0.35), Vector3(p_base_r.x + spread_bot, y_bot, p_base_r.z + 0.55), Vector3.RIGHT)
	st.generate_normals()

	var ramp_mesh := st.commit()
	var ramp_mi := MeshInstance3D.new()
	ramp_mi.name = "B1ToB2RampSurfaceMesh"
	ramp_mi.mesh = ramp_mesh
	ramp_mi.material_override = mat_basalt_interior
	ramp_mi.set_meta("grid_surface", true)
	ramp_body.add_child(ramp_mi)

	var ramp_col := CollisionShape3D.new()
	ramp_col.name = "B1ToB2RampTrimeshCol"
	var ramp_shape := ramp_mesh.create_trimesh_shape()
	if ramp_shape is ConcavePolygonShape3D:
		(ramp_shape as ConcavePolygonShape3D).backface_collision = true
	ramp_col.shape = ramp_shape
	ramp_body.add_child(ramp_col)

	var crag_xf: Array[Transform3D] = []
	var crag_col: Array[Color] = []
	var rock_xf: Array[Transform3D] = []
	var rock_col: Array[Color] = []

	for row_i in range(6):
		var v := lerpf(0.06, 0.94, float(row_i) / 5.0)
		for side_u: float in [-0.04, 1.04]:
			var ep := _b1_ramp_surf_pt(p_base_l, p_base_r, p_lip_l, p_lip_r, clampf(side_u, 0.0, 1.0), v)
			var push_x := -0.45 if side_u < 0.5 else 0.45
			var col_top := ep.y + _rng.randf_range(0.08, 0.34)
			var h_c := maxf(1.0, col_top - y_bot)
			var sc_x := _rng.randf_range(1.15, 1.65)
			var cb := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc_x, h_c, sc_x * _rng.randf_range(0.88, 1.18)))
			crag_xf.append(Transform3D(cb, Vector3(ep.x + push_x, y_bot, ep.z + _rng.randf_range(-0.18, 0.18))))
			var sh_c := _rng.randf_range(0.68, 0.90)
			crag_col.append(Color(sh_c * 0.92, sh_c * 0.98, sh_c * 1.05, 1.0))

	for bx in range(7):
		var u := float(bx) / 6.0
		var bp := p_base_l.lerp(p_base_r, u) + Vector3(0.0, 0.0, 0.42 + 0.18 * sin(float(bx) * 1.7))
		var top_b := PleamarStruct.ELEV_WALKWAY_SUBMERGED - _rng.randf_range(0.08, 0.38)
		var hb := maxf(0.8, top_b - y_bot)
		var sb := _rng.randf_range(0.95, 1.45)
		crag_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sb, hb, sb)), Vector3(bp.x, y_bot, bp.z)))
		crag_col.append(Color(0.64, 0.72, 0.78, 1.0))

	var ramp_treads := SurfaceTool.new()
	ramp_treads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rt_rng := RandomNumberGenerator.new()
	rt_rng.seed = 7742
	for tier_i in range(7):
		var v_t := lerpf(0.08, 0.92, float(tier_i) / 6.0)
		for seg_i in range(4):
			var u_t := lerpf(0.14, 0.86, float(seg_i) / 3.0) + rt_rng.randf_range(-0.05, 0.05)
			var tp := _b1_ramp_surf_pt(p_base_l, p_base_r, p_lip_l, p_lip_r, u_t, v_t)
			var tf := Transform3D(Basis(Vector3.UP, rt_rng.randf_range(-0.26, 0.26)).rotated(Vector3.RIGHT, 0.34), tp + Vector3(0.0, 0.03, 0.0))
			BasaltKit.append_coastal_tread(ramp_treads, tf, rt_rng.randf_range(1.05, 1.48), rt_rng.randf_range(0.54, 0.78), rt_rng, -1)
	BasaltKit.add_coastal_treads(parent, "B1ToB2NaturalStoneTreads", ramp_treads, mat_walkway_basalt)

	for gx in range(6):
		var u := float(gx) / 5.0
		var gap_p := PleamarStruct.cell_to_world(lerpf(40.5, 43.6, u), 27.32 + 0.14 * sin(float(gx) * 2.1), y_bot)
		var g_top := _rng.randf_range(0.35, 0.92)
		var sg := _rng.randf_range(0.82, 1.24)
		crag_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sg, g_top - y_bot, sg)), gap_p))
		crag_col.append(Color(0.56, 0.64, 0.70, 1.0))

	var wall_face_xf: Array[Transform3D] = []
	var wall_face_col: Array[Color] = []
	for wx_i in range(11):
		var u := float(wx_i) / 10.0
		var wp_f := PleamarStruct.cell_to_world(lerpf(39.4, 44.6, u), 26.86 + 0.14 * sin(float(wx_i) * 1.9), y_bot)
		var wh := (PleamarStruct.ELEV_CAVE_MAIN + 0.06 + _rng.randf_range(-0.22, 0.04)) - y_bot
		var wr := _rng.randf_range(0.92, 1.42)
		var wb := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(wr, wh, wr * 0.92))
		wall_face_xf.append(Transform3D(wb, wp_f))
		var wsh := _rng.randf_range(0.64, 0.88)
		wall_face_col.append(Color(wsh * 0.92, wsh * 0.98, wsh * 1.06, 1.0))
		if wx_i % 2 == 0:
			var mid_h := (PleamarStruct.ELEV_CAVE_MAIN - _rng.randf_range(0.85, 1.45)) - y_bot
			var mr := _rng.randf_range(0.85, 1.25)
			wall_face_xf.append(Transform3D(Basis(Vector3.UP, float(wx_i)).scaled(Vector3(mr, mid_h, mr)), wp_f + Vector3(0.0, 0.0, 0.48)))
			wall_face_col.append(Color(wsh * 0.86, wsh * 0.94, wsh * 1.02, 1.0))

	for lx in range(6):
		var u := float(lx) / 5.0
		var lp := PleamarStruct.cell_to_world(lerpf(40.4, 43.6, u), 26.74 + 0.08 * sin(float(lx) * 2.1), PleamarStruct.ELEV_CAVE_MAIN - 0.14)
		var sc_l := Vector3(_rng.randf_range(0.76, 1.08), _rng.randf_range(0.24, 0.34), _rng.randf_range(0.62, 0.86))
		rock_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)).scaled(sc_l), lp))
		rock_col.append(Color(0.68, 0.74, 0.78, 1.0))

	BasaltKit.spawn_hex_multimesh(parent, "MM_B1ToB2RampFlankCrags", _coast_mesh, mat_basalt_interior, crag_xf, crag_col, true)
	BasaltKit.spawn_hex_multimesh(parent, "MM_B2SouthDropCliffFace", _coast_mesh, mat_basalt_interior, wall_face_xf, wall_face_col, true)
	BasaltKit.spawn_hex_multimesh(parent, "MM_B1ToB2JumpRampRocks", _rock_meshes[0], mat_basalt_interior, rock_xf, rock_col, true)

func _west_trail_center(wx: float) -> Vector3:
	# Curva única continua del sendero superior oeste desde el remate de la escalera (-36.5) hasta el bosque (-78.0)
	var d := maxf(0.0, -36.5 - wx)
	var t := clampf(d / 41.5, 0.0, 1.0)
	var wz := 4.65 - d * 0.095 - sin(t * PI * 1.35) * 1.45
	var wy := 9.78 + d * 0.052 + sin(t * PI * 1.1) * 0.24
	return Vector3(wx, wy, wz)

func _b1_ramp_surf_pt(bl: Vector3, br: Vector3, ll: Vector3, lr: Vector3, u: float, v: float) -> Vector3:
	var p_bot := bl.lerp(br, u)
	var p_top := ll.lerp(lr, u)
	var p := p_bot.lerp(p_top, v)
	# Perfil orgánico quebrado de lomo volcánico (bordes X sinuosos y microrelieve natural en Y)
	var side_bend := sin(v * PI * 1.45 + (0.0 if u < 0.5 else 1.1)) * 0.22 * (1.0 - absf(u - 0.5) * 0.4)
	p.x += side_bend
	var lip_jag := sin(u * PI * 3.0) * 0.14 * v
	p.z += lip_jag
	var ridge := sin(u * PI) * sin(v * PI) * 0.11 + sin(u * 9.5 + v * 6.2) * 0.035
	p.y += ridge
	return p

func _build_west_cliff_trail_extension(parent: Node3D) -> void:
	var trail_root := Node3D.new()
	trail_root.name = "ExteriorWestTrailContinuation"
	parent.add_child(trail_root)

	var trail_body := StaticBody3D.new()
	trail_body.name = "WestTrailWalkwayBody"
	trail_body.set_meta("climbable_basalt", true)
	trail_root.add_child(trail_body)

	# Calzada única continua (-36.5 -> -78.0) sin costura de color ni ángulo brusco (d4916aee · VA-04 / VA-07)
	var segs_total := 22
	var half_w := 1.88
	var st_vis := SurfaceTool.new()
	st_vis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(segs_total):
		var wx0 := lerpf(-36.5, -78.0, float(i) / float(segs_total))
		var wx1 := lerpf(-36.5, -78.0, float(i + 1) / float(segs_total))
		var a := _west_trail_center(wx0)
		var b := _west_trail_center(wx1)
		var hw0 := half_w + sin(float(i) * 0.85) * 0.16
		var hw1 := half_w + sin(float(i + 1) * 0.85) * 0.16
		var al := a + Vector3(0.0, 0.0, -hw0)
		var ar := a + Vector3(0.0, 0.0, hw0)
		var bl := b + Vector3(0.0, 0.0, -hw1)
		var br := b + Vector3(0.0, 0.0, hw1)
		_st_quad(st_vis, bl, al, ar, br, Vector3.UP)
		_st_quad(st_vis, ar, br, Vector3(br.x, br.y - 0.42, br.z), Vector3(ar.x, ar.y - 0.42, ar.z), Vector3.BACK)
		_st_quad(st_vis, bl, al, Vector3(al.x, al.y - 0.42, al.z), Vector3(bl.x, bl.y - 0.42, bl.z), Vector3.FORWARD)
		if wx0 >= -50.2:
			_st_quad(st_col, bl, al, ar, br, Vector3.UP)
	st_vis.generate_normals()
	st_col.generate_normals()
	var tmesh := st_vis.commit()
	var tmi := MeshInstance3D.new()
	tmi.name = "WestTrailPathMesh"
	tmi.mesh = tmesh
	tmi.material_override = mat_basalt_stair_worn
	tmi.set_meta("grid_surface", true)
	trail_body.add_child(tmi)

	var cmesh := st_col.commit()
	var tcol := CollisionShape3D.new()
	tcol.name = "WestTrailWalkwayTrimesh"
	var tc_shape := cmesh.create_trimesh_shape()
	if tc_shape is ConcavePolygonShape3D:
		(tc_shape as ConcavePolygonShape3D).backface_collision = true
	tcol.shape = tc_shape
	trail_body.add_child(tcol)

	# Barandilla natural invisible norte/sur siguiendo la curva exacta del tramo jugable
	var mid_p := _west_trail_center(-43.2)
	for side_cfg in [
		{"name": "NorthCliffWall", "z_off": -half_w - 0.65, "h": 14.0},
		{"name": "SouthCliffEdgeGuard", "z_off": half_w + 0.65, "h": 8.0},
	]:
		var guard := CollisionShape3D.new()
		guard.name = "WestTrail_" + str(side_cfg["name"])
		var gb := BoxShape3D.new()
		gb.size = Vector3(14.0, float(side_cfg["h"]), 1.0)
		guard.shape = gb
		guard.position = Vector3(mid_p.x, mid_p.y + float(side_cfg["h"]) * 0.4, mid_p.z + float(side_cfg["z_off"]))
		guard.rotation.y = deg_to_rad(8.5)
		trail_body.add_child(guard)

	# Agrupaciones irregulares y naturales de cantos desgastados (sin hileras simétricas tipo cremallera · VA-04)
	var curb_xf: Array[Transform3D] = []
	var curb_col: Array[Color] = []
	var stone_spots: Array[Array] = [
		[-38.2, 1.0, 0.72, 0.34], [-41.4, -1.0, 1.25, 0.95], [-43.8, 1.0, 0.85, 0.42],
		[-46.2, -1.0, 1.10, 0.82], [-48.5, 1.0, 0.68, 0.30], [-52.6, -1.0, 1.32, 1.05],
		[-56.4, 1.0, 0.82, 0.38], [-61.8, -1.0, 1.22, 0.92], [-67.2, 1.0, 0.78, 0.36],
	]
	for ss in stone_spots:
		var cp := _west_trail_center(float(ss[0]))
		var side := float(ss[1])
		var sz := float(ss[2])
		var sh_y := float(ss[3])
		var sb := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.14, 0.14)).scaled(Vector3(sz, sh_y, sz * _rng.randf_range(0.78, 1.18)))
		curb_xf.append(Transform3D(sb, Vector3(cp.x, cp.y + sh_y * 0.18, cp.z + side * (half_w + 0.12 + (0.35 if side < 0.0 else 0.0)))))
		var shade := _rng.randf_range(0.74, 0.92)
		curb_col.append(Color(shade * 0.95, shade * 0.99, shade * 1.03, 1.0))
	BasaltKit.spawn_hex_multimesh(trail_root, "MM_WestTrailCurbStones", _rock_meshes[1], mat_basalt_exterior, curb_xf, curb_col, true)

func _east_trail_center(t: float) -> Vector3:
	# Curva continua hacia el NE tras la cima de la escalera este (col 46.2, row 39.2, y=8.6) rodeando el cabo (17eaa0d9)
	var start_p := PleamarStruct.cell_to_world(46.2, 39.2, 8.62)
	var dx := t * 26.0 + sin(t * PI) * 4.5
	var dz := -pow(t, 1.45) * 21.5 + sin(t * PI * 0.8) * 1.6
	var dy := t * 5.2 + sin(t * PI) * 0.45
	return start_p + Vector3(dx, dy, dz)

func _build_east_cliff_trail_extension(parent: Node3D) -> void:
	var trail_root := Node3D.new()
	trail_root.name = "ExteriorEastTrailContinuation"
	parent.add_child(trail_root)

	var trail_body := StaticBody3D.new()
	trail_body.name = "EastTrailWalkwayBody"
	trail_body.set_meta("climbable_basalt", true)
	trail_root.add_child(trail_body)

	var segs := 22
	var half_w := 1.62
	var st_vis := SurfaceTool.new()
	st_vis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_treads := SurfaceTool.new()
	st_treads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var et_rng := RandomNumberGenerator.new()
	et_rng.seed = 179049

	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a := _east_trail_center(t0)
		var b := _east_trail_center(t1)
		var tangent := (b - a)
		var pitch_ang := atan2(tangent.y, maxf(0.1, Vector2(tangent.x, tangent.z).length()))
		var yaw_ang := atan2(tangent.x, tangent.z)
		tangent.y = 0.0
		var right := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		if right.length_squared() < 0.01:
			right = Vector3.BACK
		var hw0 := half_w + sin(float(i) * 0.9) * 0.14
		var hw1 := half_w + sin(float(i + 1) * 0.9) * 0.14
		var al := a - right * hw0 - Vector3(0.0, 0.09, 0.0)
		var ar := a + right * hw0 - Vector3(0.0, 0.09, 0.0)
		var bl := b - right * hw1 - Vector3(0.0, 0.09, 0.0)
		var br := b + right * hw1 - Vector3(0.0, 0.09, 0.0)
		_st_quad(st_vis, al, bl, br, ar, Vector3.UP)
		_st_quad(st_vis, ar, br, Vector3(br.x, br.y - 0.65, br.z), Vector3(ar.x, ar.y - 0.65, ar.z), right)
		_st_quad(st_vis, bl, al, Vector3(al.x, al.y - 0.65, al.z), Vector3(bl.x, bl.y - 0.65, bl.z), -right)
		if t0 <= 0.35:
			_st_quad(st_col, al + Vector3(0, 0.10, 0), bl + Vector3(0, 0.10, 0), br + Vector3(0, 0.10, 0), ar + Vector3(0, 0.10, 0), Vector3.UP)
		# Lajas irregulares de basalto costero (misma estética natural que la escalera SE, sin aspecto de losa gris artificial · 17eaa0d9)
		for sub_s in range(2):
			var tm := lerpf(t0, t1, 0.25 + float(sub_s) * 0.5)
			var mp := _east_trail_center(tm)
			for lat_i: float in [-0.72, 0.0, 0.72]:
				var sp: Vector3 = mp + right * (lat_i + et_rng.randf_range(-0.18, 0.18)) + Vector3(0.0, et_rng.randf_range(-0.02, 0.03), 0.0)
				var tf := Transform3D(Basis(Vector3.UP, yaw_ang + et_rng.randf_range(-0.24, 0.24)).rotated(right, -pitch_ang * 0.65), sp)
				BasaltKit.append_coastal_tread(st_treads, tf, et_rng.randf_range(0.92, 1.38), et_rng.randf_range(0.75, 1.12), et_rng, -1)
	st_vis.generate_normals()
	st_col.generate_normals()

	var tmi := MeshInstance3D.new()
	tmi.name = "EastTrailPathMesh"
	tmi.mesh = st_vis.commit()
	tmi.material_override = mat_basalt_exterior
	tmi.set_meta("grid_surface", true)
	trail_body.add_child(tmi)
	BasaltKit.add_coastal_treads(trail_root, "EastTrailCoastalFlagstones", st_treads, mat_walkway_basalt)

	var cmesh := st_col.commit()
	if cmesh and cmesh.get_surface_count() > 0:
		var tcol := CollisionShape3D.new()
		tcol.name = "EastTrailWalkwayTrimesh"
		var sh := cmesh.create_trimesh_shape()
		if sh is ConcavePolygonShape3D:
			(sh as ConcavePolygonShape3D).backface_collision = true
		tcol.shape = sh
		trail_body.add_child(tcol)

	var base_xf: Array[Transform3D] = []
	var base_col: Array[Color] = []
	var curb_xf: Array[Transform3D] = []
	var curb_col: Array[Color] = []
	for i in range(1, segs):
		var t := float(i) / float(segs)
		var cp := _east_trail_center(t)
		var next_p := _east_trail_center(minf(1.0, t + 0.05))
		var tang := Vector3(next_p.x - cp.x, 0.0, next_p.z - cp.z).normalized()
		var right := Vector3(-tang.z, 0.0, tang.x)
		var h_base := (cp.y - 0.16) - PleamarStruct.ELEV_SEABED_DEEP
		var sc_b := _rng.randf_range(2.2, 3.1)
		base_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc_b, h_base, sc_b)), Vector3(cp.x, PleamarStruct.ELEV_SEABED_DEEP, cp.z)))
		base_col.append(Color(0.84, 0.88, 0.90, 1.0))
		if i % 2 == 0:
			var side_s := -1.0 if (i % 4 == 0) else 1.0
			var cpos := cp + right * side_s * (half_w + 0.35) + Vector3(0.0, 0.12, 0.0)
			var rsc := _rng.randf_range(0.55, 1.05)
			curb_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(rsc, rsc * 0.62, rsc * 0.88)), cpos))
			curb_col.append(Color(0.82, 0.86, 0.88, 1.0))
	BasaltKit.spawn_hex_multimesh(trail_root, "MM_EastTrailUnderRock", _coast_mesh, mat_basalt_exterior, base_xf, base_col, false)
	BasaltKit.spawn_hex_multimesh(trail_root, "MM_EastTrailCurbStones", _rock_meshes[1], mat_basalt_exterior, curb_xf, curb_col, true)

func _build_b2_two_levels_ponds_and_waterfall() -> void:
	var b2_root := Node3D.new()
	b2_root.name = "B2MushroomFarmTwoLevels"
	add_child(b2_root)

	BasaltKit.build_basalt_staircase(
		b2_root,
		"B2EasternBasaltStaircase",
		[
			PleamarStruct.cell_to_world(49.6, 25.4, PleamarStruct.ELEV_CAVE_MAIN),
			PleamarStruct.cell_to_world(50.6, 22.8, PleamarStruct.ELEV_CAVE_MAIN + 1.05),
			PleamarStruct.cell_to_world(50.4, 20.2, PleamarStruct.ELEV_CAVE_MAIN + 2.10),
			PleamarStruct.cell_to_world(49.2, 18.0, PleamarStruct.ELEV_B2_UPPER),
		],
		2.35,
		_hex_unit_mesh,
		mat_basalt_interior,
		_rng,
		false
	)

	var cliff_xforms: Array[Transform3D] = []
	var cliff_cols: Array[Color] = []
	for i in range(18):
		var c := lerpf(40.4, 49.4, float(i) / 17.0)
		if c >= 44.0 and c <= 47.2:
			continue
		var r := 19.3 + sin(float(i) * 0.6) * 0.25
		var wp := PleamarStruct.cell_to_world(c, r, PleamarStruct.ELEV_CAVE_MAIN - 0.4)
		var h := (PleamarStruct.ELEV_B2_UPPER - wp.y) + _rng.randf_range(-0.18, 0.08)
		var r_sc := _rng.randf_range(0.88, 1.18)
		cliff_xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc)), wp))
		var sh := _rng.randf_range(0.80, 1.08)
		cliff_cols.append(Color(sh, sh, sh * 1.04, 1.0))
	BasaltKit.spawn_hex_multimesh(b2_root, "MM_B2UpperTerraceCliff", _hex_unit_mesh, mat_basalt_interior, cliff_xforms, cliff_cols, true)

	b2_upper_pond_mesh = _create_elliptical_water_disc(
		"B2UpperPondWater",
		PleamarStruct.cell_to_world(45.4, 16.4, PleamarStruct.ELEV_B2_UPPER_POND_WATER),
		4.35,
		2.85,
		mat_pond_water_upper
	)
	b2_root.add_child(b2_upper_pond_mesh)

	b2_lower_pond_mesh = _create_elliptical_water_disc(
		"B2LowerPondWater",
		PleamarStruct.cell_to_world(44.95, 23.35, PleamarStruct.ELEV_B2_LOWER_POND_WATER),
		4.18,
		3.82,
		mat_pond_water_lower
	)
	b2_root.add_child(b2_lower_pond_mesh)

	# Zócalo sólido de basalto bajo la escalera este de B2 para sellar cualquier rendija hacia el plano oceánico (AAA-02)
	var stair_skirt := MeshInstance3D.new()
	stair_skirt.name = "B2EastStairOceanSeal"
	var sk_box := BoxMesh.new()
	sk_box.size = Vector3(5.6, 4.6, 13.5)
	stair_skirt.mesh = sk_box
	stair_skirt.material_override = mat_basalt_interior
	stair_skirt.position = PleamarStruct.cell_to_world(49.5, 22.6, PleamarStruct.ELEV_CAVE_MAIN - 2.35)
	b2_root.add_child(stair_skirt)

	b2_waterfall_root = Node3D.new()
	b2_waterfall_root.name = "B2AnimatedWaterfall"
	b2_root.add_child(b2_waterfall_root)

	# Cascada rediseñada multicapa con cortinas densas de espuma viva, salientes rocosos intermedios, hervor y SFX (97dabb81)
	var lip_pos := PleamarStruct.cell_to_world(45.5, 18.85, PleamarStruct.ELEV_B2_UPPER_POND_WATER + 0.05)
	var plunge_pos := PleamarStruct.cell_to_world(45.4, 20.65, PleamarStruct.ELEV_B2_LOWER_POND_WATER - 0.04)
	var rich_wf_core := _make_rich_waterfall_shader(false)
	var rich_wf_veil := _make_rich_waterfall_shader(true)

	var wf_core := MeshInstance3D.new()
	wf_core.name = "WaterfallCoreMesh"
	wf_core.mesh = _create_curved_waterfall_mesh(lip_pos, plunge_pos, 4.15, 0.16)
	wf_core.material_override = rich_wf_core
	wf_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b2_waterfall_root.add_child(wf_core)

	var wf_veil := MeshInstance3D.new()
	wf_veil.name = "WaterfallOuterVeilMesh"
	wf_veil.mesh = _create_curved_waterfall_mesh(lip_pos + Vector3(0.0, 0.04, 0.14), plunge_pos + Vector3(0.0, 0.02, 0.28), 4.55, 0.30)
	wf_veil.material_override = rich_wf_veil
	wf_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b2_waterfall_root.add_child(wf_veil)

	for side_x: float in [-1.18, 1.24]:
		var chute := MeshInstance3D.new()
		chute.name = "WaterfallChute_%d" % (1 if side_x < 0.0 else 2)
		chute.mesh = _create_curved_waterfall_mesh(
			lip_pos + Vector3(side_x, 0.02, 0.12),
			plunge_pos + Vector3(side_x * 1.12, 0.0, 0.24),
			1.45,
			0.36
		)
		chute.material_override = rich_wf_veil
		chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b2_waterfall_root.add_child(chute)

	var wf_rock_xf: Array[Transform3D] = []
	var wf_rock_col: Array[Color] = []
	var wf_rock_defs: Array[Array] = [
		[Vector3(-2.35, -0.35, 0.32), Vector3(1.15, 1.65, 1.05)],
		[Vector3( 2.38, -0.38, 0.30), Vector3(1.18, 1.72, 1.08)],
		[Vector3(-2.05, -1.65, 0.88), Vector3(1.05, 1.35, 1.10)],
		[Vector3( 2.12, -1.68, 0.85), Vector3(1.08, 1.32, 1.05)],
		[Vector3(-0.32, -1.18, 0.72), Vector3(0.76, 0.42, 0.68)],
		[Vector3( 0.82, -1.55, 0.92), Vector3(0.68, 0.38, 0.62)],
	]
	for rd in wf_rock_defs:
		var r_off: Vector3 = rd[0]
		var r_sc: Vector3 = rd[1]
		wf_rock_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(r_sc), lip_pos + r_off))
		wf_rock_col.append(Color(0.46, 0.56, 0.62, 1.0))
	BasaltKit.spawn_hex_multimesh(b2_waterfall_root, "MM_B2WaterfallFramingRocks", _rock_meshes[1], mat_basalt_interior, wf_rock_xf, wf_rock_col, true)

	var runoff_top := PleamarStruct.cell_to_world(45.4, 13.3, PleamarStruct.ELEV_B2_UPPER + 3.4)
	var runoff_bot := PleamarStruct.cell_to_world(45.4, 14.5, PleamarStruct.ELEV_B2_UPPER_POND_WATER)
	var wf_runoff := MeshInstance3D.new()
	wf_runoff.name = "NorthSurfaceRunoffStream"
	wf_runoff.mesh = _create_curved_waterfall_mesh(runoff_top, runoff_bot, 1.25, 0.08)
	wf_runoff.material_override = rich_wf_core
	wf_runoff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b2_waterfall_root.add_child(wf_runoff)

	var foam_disc := MeshInstance3D.new()
	foam_disc.name = "WaterfallPlungeFoamDome"
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.4, 4.4)
	foam_disc.mesh = pm
	foam_disc.material_override = mat_waterfall_splash
	foam_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam_disc.position = plunge_pos + Vector3(0.0, 0.06, 0.38)
	b2_waterfall_root.add_child(foam_disc)

	var spray := CPUParticles3D.new()
	spray.name = "B2WaterfallSplashDroplets"
	spray.position = plunge_pos + Vector3(0.0, 0.14, 0.25)
	spray.amount = 48
	spray.lifetime = 0.85
	spray.preprocess = 0.5
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(2.1, 0.15, 0.55)
	spray.direction = Vector3(0.0, 0.85, 0.45)
	spray.spread = 42.0
	spray.gravity = Vector3(0.0, -7.8, 0.0)
	spray.initial_velocity_min = 1.6
	spray.initial_velocity_max = 3.4
	spray.scale_amount_min = 0.45
	spray.scale_amount_max = 1.15
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop_m := SphereMesh.new()
	drop_m.radius = 0.055
	drop_m.height = 0.11
	drop_m.radial_segments = 6
	drop_m.rings = 3
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.84, 0.97, 1.0, 0.86)
	drop_m.material = drop_mat
	spray.mesh = drop_m
	b2_waterfall_root.add_child(spray)

	_attach_b2_waterfall_audio(plunge_pos + Vector3(0.0, 1.2, 0.0))

func _make_rich_waterfall_shader(is_outer: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float speed_mult = 1.65;
uniform float foam_bias = 0.45;
uniform float opacity_boost = 0.88;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.54 * vnoise(p);
	v += 0.30 * vnoise(p * 2.18 + vec2(3.1, -1.7));
	v += 0.16 * vnoise(p * 4.45 - vec2(1.2, 4.3));
	return v;
}

void fragment() {
	float t = mod(TIME * speed_mult, 62.8318);
	float edge_x = smoothstep(0.0, 0.18, UV.x) * (1.0 - smoothstep(0.82, 1.0, UV.x));
	float top_fade = smoothstep(0.0, 0.10, UV.y);
	float lip_foam = (1.0 - smoothstep(0.0, 0.18, UV.y)) * 0.65;
	float plunge_foam = smoothstep(0.66, 0.92, UV.y) * 0.60;

	vec2 uv_fast = vec2(UV.x * 7.8, UV.y * 2.9 - t * 1.45);
	vec2 uv_fine = vec2(UV.x * 16.5, UV.y * 5.4 - t * 2.35);
	float s1 = fbm(uv_fast);
	float s2 = fbm(uv_fine + vec2(s1 * 0.65, 0.0));
	// Borde inferior orgánico difuminado por ruido de caída (elimina el corte recto blanco · AAA-02)
	float bot_fade = 1.0 - smoothstep(0.72, 0.98, UV.y + (s2 - 0.5) * 0.18);
	float streaks = smoothstep(0.32, 0.84, s1 * 0.56 + s2 * 0.44);
	float foam = clamp(streaks * 0.72 + lip_foam * 0.46 + plunge_foam * 0.52 + foam_bias * 0.18, 0.0, 0.94);

	// Agua translúcida aguamarina-turquesa calibrada para ACES (sin quemarse a blanco plano · AAA-02)
	vec3 deep_aqua = vec3(0.04, 0.24, 0.36);
	vec3 mid_cyan = vec3(0.18, 0.56, 0.72);
	vec3 whitewater = vec3(0.66, 0.88, 0.95);
	vec3 col = mix(deep_aqua, mid_cyan, smoothstep(0.18, 0.62, foam));
	col = mix(col, whitewater, smoothstep(0.58, 0.94, foam));

	float alpha_body = edge_x * top_fade * bot_fade * clamp(mix(0.28, 0.82, foam) * opacity_boost, 0.0, 0.84);
	ALBEDO = col;
	ALPHA = alpha_body;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("speed_mult", 2.05 if is_outer else 1.55)
	sm.set_shader_parameter("foam_bias", 0.22 if is_outer else 0.14)
	sm.set_shader_parameter("opacity_boost", 0.48 if is_outer else 0.78)
	return sm

func _attach_b2_waterfall_audio(pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_waterfall_sfx_player = AudioStreamPlayer3D.new()
	_waterfall_sfx_player.name = "B2WaterfallRushAudio"
	_waterfall_sfx_player.position = pos
	_waterfall_sfx_player.unit_size = 6.5
	_waterfall_sfx_player.max_distance = 24.0
	_waterfall_sfx_player.volume_db = -14.0
	if AudioServer.get_bus_index("SFX") >= 0:
		_waterfall_sfx_player.bus = "SFX"
	var sr := 16000
	var n := sr * 2
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var lp := 0.0
	var lp2 := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 9781
	for i in range(n):
		var wn := r.randf_range(-1.0, 1.0)
		lp = lerpf(lp, wn, 0.14)
		lp2 = lerpf(lp2, lp, 0.22)
		var swell := 0.82 + 0.18 * sin(TAU * float(i) / float(n) * 2.0)
		var s := clampf((lp2 * 0.72 + lp * 0.28) * swell * 0.55, -0.85, 0.85)
		var iv := int(s * 32767.0)
		pcm[i * 2] = iv & 0xFF
		pcm[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	_waterfall_sfx_player.stream = wav
	b2_waterfall_root.add_child(_waterfall_sfx_player)
	_waterfall_sfx_player.play()

func _create_elliptical_water_disc(node_name: String, center: Vector3, rx: float, rz: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 8
	var segs := 28
	for ri in range(rings):
		var r0 := float(ri) / float(rings)
		var r1 := float(ri + 1) / float(rings)
		for si in range(segs):
			var a0 := float(si) / float(segs) * TAU
			var a1 := float(si + 1) / float(segs) * TAU
			var p00 := Vector3(cos(a0) * rx * r0, 0.0, sin(a0) * rz * r0)
			var p10 := Vector3(cos(a1) * rx * r0, 0.0, sin(a1) * rz * r0)
			var p11 := Vector3(cos(a1) * rx * r1, 0.0, sin(a1) * rz * r1)
			var p01 := Vector3(cos(a0) * rx * r1, 0.0, sin(a0) * rz * r1)
			var uv00 := Vector2(0.5 - r0 * 0.48, float(si) / float(segs))
			var uv10 := Vector2(0.5 - r0 * 0.48, float(si + 1) / float(segs))
			var uv11 := Vector2(0.5 - r1 * 0.48, float(si + 1) / float(segs))
			var uv01 := Vector2(0.5 - r1 * 0.48, float(si) / float(segs))
			st.set_normal(Vector3.UP); st.set_color(Color(0.2, 0.2, 0.0, 1.0))
			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = center
	return mi

func _create_curved_waterfall_mesh(top_center: Vector3, bot_center: Vector3, width: float, arch_bow: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 16
	var rows := 18
	var span_dir := (bot_center - top_center)
	var forward := Vector3(span_dir.x, 0.0, span_dir.z).normalized()
	if forward.length_squared() < 0.01:
		forward = Vector3.BACK
	var right := Vector3(-forward.z, 0.0, forward.x)

	for r in range(rows):
		var v0 := float(r) / float(rows)
		var v1 := float(r + 1) / float(rows)
		for c in range(cols):
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var p00 := _wf_point(top_center, bot_center, right, forward, u0, v0, width, arch_bow)
			var p10 := _wf_point(top_center, bot_center, right, forward, u1, v0, width, arch_bow)
			var p11 := _wf_point(top_center, bot_center, right, forward, u1, v1, width, arch_bow)
			var p01 := _wf_point(top_center, bot_center, right, forward, u0, v1, width, arch_bow)
			var n := (p01 - p00).cross(p10 - p00).normalized()
			if n.dot(forward) < 0.0:
				n = -n
			var col_w0 := Color(sin(u0 * PI), v0, 0.0, 1.0)
			var col_w1 := Color(sin(u1 * PI), v1, 0.0, 1.0)
			st.set_normal(n)
			st.set_color(col_w0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(col_w1); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_color(col_w1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_color(col_w0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(col_w1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_color(col_w0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	return st.commit()

func _wf_point(top_c: Vector3, bot_c: Vector3, right: Vector3, fwd: Vector3, u: float, v: float, w: float, bow: float) -> Vector3:
	var lat := (u - 0.5) * w * (1.0 + v * 0.14)
	var xz := Vector3(top_c.x, 0.0, top_c.z).lerp(Vector3(bot_c.x, 0.0, bot_c.z), pow(v, 0.72))
	var y := lerpf(top_c.y, bot_c.y, v * v * 0.78 + v * 0.22)
	var curve_out := sin(u * PI) * (0.28 + bow) * sin(v * PI)
	return Vector3(xz.x, y, xz.z) + right * lat + fwd * curve_out

## Construcción modular con revelado SALA POR SALA (RoomShell_b1..RoomShell_b6) y corte selectivo:
## - Muros norte, oeste y este de cada cámara SIEMPRE a altura completa (sin recortes laterales innecesarios · ef406039).
## - Solo la franja frontal SUR inmediatamente delante de cada sala (dr = -1..-2 en la misma columna) baja al entrar en ESA sala.
## - Cada sala posee su propia techumbre + frente sur superior en RoomShell_<room_id> para revelarse una por una (60b44b5e).
func _build_hex_basalt_walls_and_room_shells() -> void:
	var walls_root := Node3D.new()
	walls_root.name = "HexagonalBasaltWallsAndVaults"
	add_child(walls_root)

	var wall_body := StaticBody3D.new()
	wall_body.name = "ClimbableBasaltWallsBody"
	wall_body.set_meta("climbable_basalt", true)
	walls_root.add_child(wall_body)

	var back_xforms: Array[Transform3D] = []
	var back_cols: Array[Color] = []
	var section_base_xforms: Array[Transform3D] = []
	var section_base_cols: Array[Color] = []
	var coast_base: Array[Transform3D] = []
	var coast_colors: Array[Color] = []
	var ext_cliff_xforms: Array[Transform3D] = []
	var ext_cliff_cols: Array[Color] = []
	var b1_vault_xforms: Array[Transform3D] = []
	var b1_vault_cols: Array[Color] = []

	# Cubos por sala: cada sala almacena su propia techumbre + alzado superior de su borde frontal sur
	var room_upper_xforms: Dictionary = {}
	var room_upper_cols: Dictionary = {}
	var room_roof_xforms: Dictionary = {}
	var room_roof_cols: Dictionary = {}
	for rid: String in PleamarStruct.ROOM_IDS:
		room_upper_xforms[rid] = [] as Array[Transform3D]
		room_upper_cols[rid] = [] as Array[Color]
		room_roof_xforms[rid] = [] as Array[Transform3D]
		room_roof_cols[rid] = [] as Array[Color]

	var tile := PleamarStruct.TILE_METERS
	var rim_h := PleamarStruct.CUTAWAY_RIM_HEIGHT_ABOVE_FLOOR

	for r in range(PleamarStruct.GRID_ROWS):
		for c in range(PleamarStruct.GRID_COLS):
			var kind := PleamarStruct.get_cell_kind(c, r)
			var g := PleamarStruct.cell_to_grid(c, r)
			var cx := (float(g.x) + 0.5) * tile
			var cz := (float(g.y) + 0.5) * tile

			# A. Techo volcánico hermético por sala cerrada (B2..B6): cubre completamente suelo y bordes bajos (sin rendijas a B3 desde B1 · VA-14)
			if kind != PleamarStruct.CellKind.ROCK_WALL:
				var cell_room := PleamarStruct.get_room_id_for_cell(c, r)
				if cell_room in ["b2", "b3", "b4", "b5", "b6"]:
					var f_y := PleamarStruct.get_floor_height_at_cell(c, r)
					var c_h := maxf(PleamarStruct.CEIL_HEIGHT_TUNNEL, PleamarStruct.get_ceiling_height_for_cell(c, r))
					var roof_base := f_y + (2.35 if cell_room == "b3" else (c_h - 0.65))
					var roof_h := (c_h - 1.15 if cell_room == "b3" else 2.25) + _rng.randf_range(0.0, 0.65)
					var rad_r := 2.48 if cell_room == "b3" else 2.18
					var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(rad_r, roof_h, rad_r))
					(room_roof_xforms[cell_room] as Array[Transform3D]).append(Transform3D(basis, Vector3(cx, roof_base, cz)))
					var rsh := _rng.randf_range(0.68, 0.88)
					(room_roof_cols[cell_room] as Array[Color]).append(Color(rsh * 0.95, rsh * 0.98, rsh * 1.03, 1.0))
				continue

			# B. Celdas ROCK_WALL: clasificar adyacencia real y evitar estrangular escaleras exteriores
			var adj_cave := false
			var adj_sea := false
			var adj_stair_e := false
			var max_neighbor_ceil := 6.0
			var min_neighbor_floor := PleamarStruct.ELEV_CAVE_MAIN

			for dr in range(-1, 2):
				for dc in range(-1, 2):
					if dc == 0 and dr == 0:
						continue
					var nc := c + dc
					var nr := r + dr
					var nk := PleamarStruct.get_cell_kind(nc, nr)
					if nk == PleamarStruct.CellKind.OPEN_SEA:
						adj_sea = true
					elif nk == PleamarStruct.CellKind.CLIFF_STAIR_E:
						adj_stair_e = true
					elif nk != PleamarStruct.CellKind.ROCK_WALL and nk != PleamarStruct.CellKind.SEA_STACK:
						adj_cave = true
						max_neighbor_ceil = maxf(max_neighbor_ceil, PleamarStruct.get_ceiling_height_for_cell(nc, nr))
						min_neighbor_floor = minf(min_neighbor_floor, PleamarStruct.get_floor_height_at_cell(nc, nr))

			var is_south_of_east_stair := (c >= 35 and r >= 38 and _has_east_stair_north(c, r, 3))
			var is_west_trail_mouth := (c <= 2 and r >= 21 and r <= 24)
			var is_east_trail_mouth := (c >= 44 and c <= 52 and r >= 36 and r <= 41)
			var is_east_stair_foot_open := (c >= 34 and c <= 36 and r >= 36 and r <= 38)
			var need_solid_col := (not is_south_of_east_stair) and (not is_west_trail_mouth) and (not is_east_trail_mouth) and (not is_east_stair_foot_open)
			if need_solid_col:
				var wcol := CollisionShape3D.new()
				wcol.name = "ClimbWall_%d_%d" % [c, r]
				var wbox := BoxShape3D.new()
				var col_top := maxf(26.0, min_neighbor_floor + maxf(10.0, max_neighbor_ceil))
				var col_h := col_top - PleamarStruct.ELEV_SEABED_DEEP
				wbox.size = Vector3(tile, col_h, tile)
				wcol.shape = wbox
				wcol.position = Vector3(cx, col_top - col_h * 0.5, cz)
				wall_body.add_child(wcol)

			# Despejar las columnas altas justo en la desembocadura superior oeste (d4916aee) y este (17eaa0d9)
			if is_west_trail_mouth:
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, 9.65, 2, coast_base, coast_colors, true)
				continue
			if is_east_trail_mouth:
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, 8.35, 2, coast_base, coast_colors, true)
				continue

			# Escollo marítimo al sur de la escalera sureste: visual bajo peldaños + colisionador sólido (ce2ce442)
			if is_south_of_east_stair:
				var stair_h := PleamarStruct.get_floor_height_at_cell(c, r - 1)
				var low_top := clampf(stair_h - 0.85, 1.35, 5.4)
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, low_top, 2, coast_base, coast_colors, true)
				var scol := CollisionShape3D.new()
				scol.name = "EastHeadlandRockCol_%d_%d" % [c, r]
				var sbox := BoxShape3D.new()
				var sh_col := maxf(0.4, (low_top - 0.12) - PleamarStruct.ELEV_SEABED_DEEP)
				sbox.size = Vector3(tile * 0.88, sh_col, tile * 0.88)
				scol.shape = sbox
				scol.position = Vector3(cx, (low_top - 0.12) - sh_col * 0.5, cz)
				wall_body.add_child(scol)
				continue

			# Apertura generosa al pie de la escalera sureste (f466b5dd)
			if c >= 33 and c < 36 and r >= 36:
				var low_flank_top := lerpf(1.4, 2.2, clampf((float(c) - 33.0) / 3.0, 0.0, 1.0))
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, low_flank_top, 2, coast_base, coast_colors, true)
				if c == 33 and r == 36 and not adj_stair_e:
					_emit_cell_hex_cluster(cx, cz, low_flank_top - 0.15, 11.4, 2, b1_vault_xforms, b1_vault_cols, false)
				continue

			# Columna divisoria al sur de B5 / oeste de B2 que tapaba la cámara en B5 (54bcda4c) -> bajarla al ver B5 o General
			if c >= 35 and c <= 45 and r >= 6 and r <= 17:
				var b5_rim := PleamarStruct.ELEV_B5_SANCTUARY + 0.65
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, b5_rim, 2, section_base_xforms, section_base_cols, true)
				var b5_top := PleamarStruct.ELEV_CAVE_MAIN + maxf(PleamarStruct.CEIL_HEIGHT_CHAMBER, max_neighbor_ceil) + 1.2
				_emit_cell_hex_cluster(cx, cz, b5_rim - 0.12, b5_top, 2, room_upper_xforms["b5"], room_upper_cols["b5"], false, true)
				continue

			# Corte SELECTIVO estrictamente frontal SUR (ampliado a 7 filas en partición norte B3/B4/B5 para despejar B4 · c97fe222):
			# Los muros Oeste, Este y Norte de cada sala NO se recortan jamás (ef406039 y 60b44b5e).
			var north_scan := 7 if r <= 21 else 5
			var direct_north := _get_direct_north_interior_room(c, r, north_scan)
			var is_west_coastal_face := (r >= 20 and c <= 29 and r <= 36)
			var is_se_headland := ((c >= 36 and r >= 34) or (c >= 45 and r >= 28)) and not adj_stair_e

			if bool(direct_north["found"]):
				var owner_room: String = str(direct_north["room_id"])
				var n_floor: float = float(direct_north["floor_y"])
				var n_ceil: float = float(direct_north["ceil_h"])
				var local_rim := 0.42 if owner_room == "b4" else (0.72 if owner_room in ["b3", "b5", "b6"] else rim_h)
				var clean_rim_top := n_floor + local_rim
				var sub_b := 2 if adj_cave else 1
				var coastal := is_west_coastal_face or owner_room == "b1"
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, clean_rim_top, sub_b,
					coast_base if coastal else section_base_xforms, coast_colors if coastal else section_base_cols, true)

				var upper_top := n_floor + n_ceil + 1.0
				if is_west_coastal_face:
					var t_d := clampf((35.5 - float(r)) / 12.0, 0.0, 1.0)
					upper_top = maxf(upper_top, lerpf(8.5, 22.0, t_d))
					_emit_cell_hex_cluster(cx, cz, clean_rim_top - 0.12, upper_top, 1, ext_cliff_xforms, ext_cliff_cols, false)
				elif owner_room == "b1":
					_emit_cell_hex_cluster(cx, cz, clean_rim_top - 0.12, upper_top, sub_b, b1_vault_xforms, b1_vault_cols, false, true)
				elif room_upper_xforms.has(owner_room):
					_emit_cell_hex_cluster(cx, cz, clean_rim_top - 0.12, upper_top, sub_b, room_upper_xforms[owner_room], room_upper_cols[owner_room], false, true)
				continue

			# Acantilado costero exterior escalonado (100% sólido en Exterior; porción alta > 4,5 m en ExteriorCoastOverhangShell
			# para no tapar jamás la cámara interior 45° de B6/B3/B2 ni la Vista General!)
			if is_west_coastal_face or is_se_headland:
				var cliff_peak := 14.0
				if is_se_headland:
					cliff_peak = 7.5 + clampf((float(c) - 36.0) * 0.95, 0.0, 10.5) + _rng.randf_range(-0.8, 1.0)
				else:
					var terrace_depth := clampf((35.5 - float(r)) / 12.0, 0.0, 1.0)
					var stepped_tier := floorf(terrace_depth * 3.8) / 3.8
					cliff_peak = lerpf(4.8, 22.5, lerpf(terrace_depth, stepped_tier, 0.55)) + _rng.randf_range(-0.9, 1.3)
				var base_coast := 4.4 if not adj_sea else 2.8
				var sub_n := 2 if (adj_sea or adj_cave) else 1
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, base_coast, sub_n, coast_base, coast_colors, true)
				_emit_cell_hex_cluster(cx, cz, base_coast - 0.15, cliff_peak, 1, ext_cliff_xforms, ext_cliff_cols, false)
				continue

			# Paredes Norte, Oeste, Este y divisores laterales de cámara: SIEMPRE a altura completa y con relieve volcánico orgánico (40f640f6)
			if adj_cave:
				var target_top := min_neighbor_floor + maxf(PleamarStruct.CEIL_HEIGHT_TUNNEL, max_neighbor_ceil) + 1.2
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, target_top + _rng.randf_range(-0.45, 0.55), 2, back_xforms, back_cols, false, true)
				continue

			# Macizo volcánico interior al norte/flancos (altura plena para enmarcar la montaña sin tapar B3/B4/B6)
			if _is_near_any_chamber(c, r, 4):
				var mass_top := PleamarStruct.ELEV_CAVE_MAIN + 6.4 + _rng.randf_range(-0.6, 0.9)
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, mass_top, 1, back_xforms, back_cols, false, true)

	# Arcos colgantes de basalto:
	# - Anillos de B1 -> RoomShell_b1 (ExteriorCliffAndMouthVault)
	# - Túneles interiores -> RoomShell de la sala norte destino para no obstruir B3->B4 ni B4 (dca3c1ee, c97fe222)
	for arch in PleamarStruct.PORTAL_ARCHES:
		var fc: Vector2 = arch["from_c"]
		var tc: Vector2 = arch["to_c"]
		var fy: float = float(arch["floor_y"])
		var ch: float = float(arch["clear_h"])
		var ct: float = float(arch["crown_thick"])
		var dr: int = int(arch.get("depth_rows", 3))
		var is_ext_vault := bool(arch.get("exterior_vault", false))
		var arch_owner := str(arch.get("owner_room", ""))
		var target_xf: Array[Transform3D] = back_xforms
		var target_col: Array[Color] = back_cols
		if is_ext_vault:
			target_xf = b1_vault_xforms
			target_col = b1_vault_cols
		elif room_upper_xforms.has(arch_owner):
			target_xf = room_upper_xforms[arch_owner]
			target_col = room_upper_cols[arch_owner]
		BasaltKit.append_basalt_portal_arch(
			PleamarStruct.cell_to_world(fc.x, fc.y, fy),
			PleamarStruct.cell_to_world(tc.x, tc.y, fy),
			fy,
			ch,
			ct,
			target_xf,
			target_col,
			_rng,
			dr
		)

	# Dosel / bóveda oscura de B1 (dentro de RoomShell_b1 / ExteriorCliffAndMouthVault)
	for r_c in range(28, 38):
		for c_c in range(28, 44):
			var ck := PleamarStruct.get_cell_kind(c_c, r_c)
			if ck not in [PleamarStruct.CellKind.B1_CHANNEL, PleamarStruct.CellKind.TIDAL_WALKWAY, PleamarStruct.CellKind.B1_TO_B2_STAIR]:
				continue
			var mouth_side := (float(c_c) - 27.5) * 0.82 - (float(r_c) - 33.4) * 0.92
			if mouth_side < 0.2:
				continue
			var wp := PleamarStruct.cell_to_world(float(c_c), float(r_c), 0.0)
			var ceil_y := PleamarStruct.ELEV_WALKWAY_SUBMERGED + PleamarStruct.CEIL_HEIGHT_B1 + _rng.randf_range(-0.35, 0.45)
			var roof_thick := 4.8 + _rng.randf_range(0.0, 2.2)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(1.95, roof_thick, 1.95))
			b1_vault_xforms.append(Transform3D(basis, Vector3(wp.x, ceil_y, wp.z)))
			var sh := _rng.randf_range(0.68, 0.92)
			b1_vault_cols.append(Color(sh * 0.94, sh * 0.97, sh * 1.03, 1.0))

	# Las repisas pertenecen a la misma capa de corte que la roca que las sostiene.
	_break_coastal_face(ext_cliff_xforms, ext_cliff_cols)
	_break_coastal_face(b1_vault_xforms, b1_vault_cols)
	_break_coastal_face(coast_base, coast_colors)
	# Fractura y sellado de la jamba marina derecha desplazada hacia NW para abrir el acceso al pie de la escalera este (f466b5dd)
	var jamb := PleamarStruct.cell_to_world(34.2, 37.8)
	for block in [
		[Vector3(-0.35, -0.75, 0.72), Vector3(2.8, 4.3, 2.45), -0.13],
		[Vector3(0.25, -0.6, 1.65), Vector3(2.2, 1.9, 1.65), 0.22],
		[Vector3(0.55, 1.6, 0.42), Vector3(2.2, 6.2, 1.95), 0.19],
		[Vector3(-0.25, 7.2, 0.65), Vector3(3.1, 1.9, 2.35), 0.14],
	]:
		var basis := Basis.from_scale(block[1]).rotated(Vector3.BACK, block[2])
		b1_vault_xforms.append(Transform3D(basis, jamb + block[0]))
		b1_vault_cols.append(Color(0.84, 0.88, 0.92))

	_build_jagged_cavern_wall_strata(walls_root)

	# Paredes completas con roca volcánica orgánica (_coast_mesh), pero sección frontal recortada limpia y oscura (_hex_unit_mesh · VA-03 / VA-14)
	BasaltKit.spawn_hex_multimesh(walls_root, "MM_CavernHexBasaltWalls", _coast_mesh, mat_basalt_interior, back_xforms, back_cols, true)
	cutaway_front_mmi = BasaltKit.spawn_hex_multimesh(walls_root, "MM_ForegroundCutawayBasaltRim", _hex_unit_mesh, mat_basalt_section_cut, section_base_xforms, section_base_cols, false)

	# Alzado superior del acantilado costero exterior: 100% sólido en Exterior, disuelto automáticamente al entrar en cueva/overview
	exterior_coast_overhang_shell = Node3D.new()
	exterior_coast_overhang_shell.name = "ExteriorCoastOverhangShell"
	walls_root.add_child(exterior_coast_overhang_shell)
	BasaltKit.spawn_hex_multimesh(walls_root, "MM_ShoreFoot", _coast_mesh, mat_basalt_exterior, coast_base, coast_colors, false)
	BasaltKit.spawn_hex_multimesh(exterior_coast_overhang_shell, "MM_ExteriorBasaltCliff", _coast_mesh, mat_basalt_exterior, ext_cliff_xforms, ext_cliff_cols, true)

	# Contenedor por sala (RoomShell_b1 .. RoomShell_b6) para revelado progresivo sala a sala (60b44b5e)
	room_shells.clear()

	exterior_vault_shell = Node3D.new()
	exterior_vault_shell.name = "ExteriorCliffAndMouthVault" # Alias compatible con tests para RoomShell_b1
	walls_root.add_child(exterior_vault_shell)
	BasaltKit.spawn_hex_multimesh(exterior_vault_shell, "MM_B1MouthOverhangArch", _coast_mesh, mat_basalt_exterior, b1_vault_xforms, b1_vault_cols, true)
	room_shells["b1"] = exterior_vault_shell

	interior_upper_walls_shell = Node3D.new()
	interior_upper_walls_shell.name = "InteriorUpperWallsShell"
	walls_root.add_child(interior_upper_walls_shell)

	for rid: String in ["b2", "b3", "b4", "b5", "b6"]:
		var rshell := Node3D.new()
		rshell.name = "RoomShell_" + rid
		interior_upper_walls_shell.add_child(rshell)
		var ux: Array[Transform3D] = room_upper_xforms[rid]
		var uc: Array[Color] = room_upper_cols[rid]
		var rx: Array[Transform3D] = room_roof_xforms[rid]
		var rc: Array[Color] = room_roof_cols[rid]
		if not ux.is_empty():
			BasaltKit.spawn_hex_multimesh(rshell, "MM_FrontUpper_" + rid, _coast_mesh, mat_basalt_interior, ux, uc, false)
		if not rx.is_empty():
			BasaltKit.spawn_hex_multimesh(rshell, "MM_RoofCanopy_" + rid, _coast_mesh, mat_basalt_vault, rx, rc, false)
		room_shells[rid] = rshell

func _is_point_over_walkable_cell(wx: float, wz: float, check_y: float) -> bool:
	var cell := PleamarStruct.world_to_cell(Vector3(wx, 0.0, wz))
	var k := PleamarStruct.get_cell_kind(cell.x, cell.y)
	if k in [PleamarStruct.CellKind.ROCK_WALL, PleamarStruct.CellKind.OPEN_SEA, PleamarStruct.CellKind.SEA_STACK]:
		return false
	var fy := PleamarStruct.get_floor_height_at_cell(cell.x, cell.y)
	return check_y <= fy + 3.4

## Contrafuertes, nichos y cornisas irregulares que rompen la fachada costera regular sin invadir pasarelas (9c107069).
func _break_coastal_face(blocks: Array[Transform3D], colors: Array[Color]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6091 + blocks.size()
	var original_count := blocks.size()
	for i in original_count:
		var rock := blocks[i]
		var p := rock.origin
		var h := rock.basis.y.length()
		var width := rock.basis.x.length()
		var peak := p.y + h
		var near_walk := _is_point_over_walkable_cell(p.x, p.z + width * 0.72, maxf(p.y, 0.5)) or _is_point_over_walkable_cell(p.x + width * 0.72, p.z, maxf(p.y, 0.5)) or _is_point_over_walkable_cell(p.x - width * 0.72, p.z, maxf(p.y, 0.5))
		var mass := rng.randf_range(0.76, 1.32) if near_walk else rng.randf_range(0.80, 1.38)
		var depth_recess := rng.randf_range(-0.48, 0.04) if near_walk else rng.randf_range(-0.36, 0.36)
		var tilt_col := rng.randf_range(-0.11, 0.11)
		blocks[i].origin.z += depth_recess
		blocks[i].basis = rock.basis.rotated(Vector3.BACK, tilt_col).scaled(Vector3(mass, 1.0, mass * rng.randf_range(0.82, 1.24)))
		if peak < 1.3 or rng.randf() > 0.52:
			continue
		var foot := maxf(p.y, 2.75 if near_walk else -0.3)
		if foot >= peak - 0.5:
			continue
		var y := lerpf(foot, peak, rng.randf_range(0.0, 0.66))
		var reach := minf(peak - y, rng.randf_range(1.6, 4.9))
		# Contrafuertes verticales más esbeltos y angulosos (evita lóbulos acolchados redondos · AAA-03)
		var breadth := minf(width * rng.randf_range(1.02, 1.46), 2.30)
		var tilt := rng.randf_range(-0.14, 0.14)
		for k in rng.randi_range(1, 2):
			var anchor := Vector3(p.x + rng.randf_range(-0.22, 0.22), y, p.z + width * 0.16)
			var probe_r := breadth * 0.42
			if y < 2.65 and (_is_point_over_walkable_cell(anchor.x, anchor.z + probe_r, y) \
			or _is_point_over_walkable_cell(anchor.x + probe_r, anchor.z, y) \
			or _is_point_over_walkable_cell(anchor.x - probe_r, anchor.z, y) \
			or _is_point_over_walkable_cell(anchor.x, anchor.z, y)):
				break
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(breadth, reach, width * 1.10))
			blocks.append(Transform3D(b.rotated(Vector3.BACK, tilt), anchor))
			colors.append(Color(colors[i] * rng.randf_range(0.76, 1.16), 1.0))
			y += reach * 0.58
			reach *= 0.56
			breadth *= 0.78

## Estratos volcánicos fracturados, aristas afiladas y estalactitas altas en muros de B3/B6/interior (0685727c & 806712a6)
func _build_jagged_cavern_wall_strata(walls_root: Node3D) -> void:
	var crag_xf: Array[Transform3D] = []
	var crag_col: Array[Color] = []
	var spire_xf: Array[Transform3D] = []
	var spire_col: Array[Color] = []
	var crng := RandomNumberGenerator.new()
	crng.seed = 685727
	for r in range(2, PleamarStruct.GRID_ROWS - 4):
		for c in range(2, PleamarStruct.GRID_COLS - 2):
			if PleamarStruct.get_cell_kind(c, r) != PleamarStruct.CellKind.ROCK_WALL:
				continue
			var south_room := PleamarStruct.get_room_id_for_cell(c, r + 1)
			var east_room := PleamarStruct.get_room_id_for_cell(c + 1, r)
			var west_room := PleamarStruct.get_room_id_for_cell(c - 1, r)
			var adj_r := south_room if south_room != "exterior" else (east_room if east_room != "exterior" else west_room)
			if adj_r not in ["b3", "b6", "b4", "b5", "b2"]:
				continue
			if crng.randf() > (0.68 if adj_r in ["b3", "b6"] else 0.42):
				continue
			var fy := PleamarStruct.ELEV_B5_SANCTUARY if adj_r == "b5" else PleamarStruct.ELEV_CAVE_MAIN
			var wp := PleamarStruct.cell_to_world(float(c), float(r), fy)
			var dir_in := Vector3(0.0, 0.0, 1.0) if south_room != "exterior" else (Vector3(1.0, 0.0, 0.0) if east_room != "exterior" else Vector3(-1.0, 0.0, 0.0))
			var ledge_h := crng.randf_range(0.65, 3.65)
			var l_sc := Vector3(crng.randf_range(0.85, 1.75), crng.randf_range(0.65, 1.65), crng.randf_range(0.75, 1.45))
			var lb := Basis(Vector3.UP, crng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, crng.randf_range(-0.35, 0.35)).rotated(Vector3.FORWARD, crng.randf_range(-0.35, 0.35)).scaled(l_sc)
			crag_xf.append(Transform3D(lb, wp + dir_in * crng.randf_range(0.18, 0.52) + Vector3(0.0, ledge_h, 0.0)))
			var sh := crng.randf_range(0.56, 0.92)
			var tint_c := Color(sh * 0.96, sh * 0.92, sh * 0.86, 1.0) if adj_r == "b6" else Color(sh * 0.88, sh * 0.95, sh * 0.98, 1.0)
			crag_col.append(tint_c)
			if crng.randf() < (0.58 if adj_r in ["b3", "b6"] else 0.30):
				var fang_y := fy + crng.randf_range(3.85, 5.45)
				var f_len := crng.randf_range(1.15, 2.35)
				var f_rad := crng.randf_range(0.28, 0.55)
				var fb := Basis(Vector3.UP, crng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, PI + crng.randf_range(-0.22, 0.22)).scaled(Vector3(f_rad, f_len, f_rad))
				spire_xf.append(Transform3D(fb, Vector3(wp.x, fang_y, wp.z) + dir_in * crng.randf_range(0.35, 0.78)))
				spire_col.append(tint_c.darkened(0.08))
	if not crag_xf.is_empty():
		BasaltKit.spawn_hex_multimesh(walls_root, "MM_JaggedCavernWallCrags", _rock_meshes[0], mat_basalt_interior, crag_xf, crag_col, true)
	if not spire_xf.is_empty():
		BasaltKit.spawn_hex_multimesh(walls_root, "MM_JaggedCavernStalactiteFangs", _coast_mesh, mat_basalt_interior, spire_xf, spire_col, false)

func _has_east_stair_north(c: int, r: int, max_d: int) -> bool:
	for dr in range(1, max_d + 1):
		if PleamarStruct.get_cell_kind(c, r - dr) == PleamarStruct.CellKind.CLIFF_STAIR_E:
			return true
	return false

## Solo devuelve true si hay suelo interior de cámara DIRECTAMENTE AL NORTE (dc == 0, dr = 1..max_rows_north).
## Nunca clasifica muros laterales (Oeste/Este) como recortables (ef406039).
func _get_direct_north_interior_room(c: int, r: int, max_rows_north: int) -> Dictionary:
	for dr in range(1, max_rows_north + 1):
		var nr: int = r - dr
		var room_id := PleamarStruct.get_room_id_for_cell(c, nr)
		if room_id != "exterior":
			return {
				"found": true,
				"room_id": room_id,
				"floor_y": PleamarStruct.get_floor_height_at_cell(c, nr),
				"ceil_h": maxf(4.5, PleamarStruct.get_ceiling_height_for_cell(c, nr)),
			}
	return {"found": false, "room_id": "exterior", "floor_y": PleamarStruct.ELEV_CAVE_MAIN, "ceil_h": 6.0}

func _is_near_any_chamber(c: int, r: int, radius: int) -> bool:
	for dr in range(-radius, radius + 1):
		for dc in range(-radius, radius + 1):
			var nk := PleamarStruct.get_cell_kind(c + dc, r + dr)
			if nk not in [PleamarStruct.CellKind.ROCK_WALL, PleamarStruct.CellKind.OPEN_SEA, PleamarStruct.CellKind.SEA_STACK]:
				return true
	return false

func _emit_cell_hex_cluster(
	cx: float,
	cz: float,
	y_base: float,
	y_top: float,
	subdiv: int,
	xforms: Array[Transform3D],
	cols: Array[Color],
	flat_section_rim: bool = false,
	organic_cave: bool = false
) -> void:
	if y_top <= y_base + 0.25:
		return
	if subdiv <= 1:
		var h := y_top - y_base
		var w_sc := _rng.randf_range(1.85, 2.18) if organic_cave else 1.95
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		if organic_cave:
			basis = basis.rotated(Vector3.RIGHT, _rng.randf_range(-0.06, 0.06)).rotated(Vector3.FORWARD, _rng.randf_range(-0.06, 0.06))
		basis = basis.scaled(Vector3(w_sc, h, w_sc * (_rng.randf_range(0.88, 1.12) if organic_cave else 1.0)))
		xforms.append(Transform3D(basis, Vector3(cx, y_base, cz)))
		var sh := _rng.randf_range(0.74, 0.98)
		cols.append(Color(sh, sh, sh * 1.04, 1.0))
		return

	for sz: float in [-0.37, 0.37]:
		for sx: float in [-0.37, 0.37]:
			var step_var := _rng.randf_range(-0.08, 0.08) if flat_section_rim else (_rng.randf_range(-1.85, 1.45) if organic_cave else _rng.randf_range(-0.85, 0.68))
			var top_i := maxf(y_base + 0.6, y_top + step_var)
			var h := top_i - y_base
			var r_sc := _rng.randf_range(0.72, 1.48) if organic_cave else _rng.randf_range(0.88, 1.26)
			var rz_sc := r_sc * (_rng.randf_range(0.76, 1.28) if organic_cave else 1.0)
			var jit := 0.28 if organic_cave else 0.11
			var px: float = cx + sx + _rng.randf_range(-jit, jit)
			var pz: float = cz + sz + _rng.randf_range(-jit, jit)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
			if organic_cave and not flat_section_rim:
				basis = basis.rotated(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15)).rotated(Vector3.FORWARD, _rng.randf_range(-0.15, 0.15))
			basis = basis.scaled(Vector3(r_sc, h, rz_sc))
			xforms.append(Transform3D(basis, Vector3(px, y_base, pz)))
			var sh := _rng.randf_range(0.68, 1.16)
			var warm_shift := _rng.randf_range(0.92, 1.06) if organic_cave else 0.96
			cols.append(Color(sh * warm_shift, sh * 0.98, sh * 1.04, 1.0))

func _build_interior_rocks_and_landmarks() -> void:
	var rocks_root := Node3D.new()
	rocks_root.name = "InteriorBasaltRocksAndLandmarks"
	add_child(rocks_root)

	var rock_body := StaticBody3D.new()
	rock_body.name = "InteriorRocksBody"
	rocks_root.add_child(rock_body)

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []

	# Afloramientos rocosos naturales de B6 con silueta completa estilizada en aguja escalonada (ef406039)
	for rk in PleamarStruct.B6_ROCK_CLUSTERS:
		var wp := PleamarStruct.cell_to_world(float(rk["col"]), float(rk["row"]), PleamarStruct.ELEV_CAVE_MAIN)
		var rx := float(rk["rx"]) * PleamarStruct.TILE_METERS * 0.52
		var rz := float(rk["rz"]) * PleamarStruct.TILE_METERS * 0.52
		var h := float(rk["h"])

		var col := CollisionShape3D.new()
		col.name = str(rk["id"]) + "_Col"
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(0.50, (rx + rz) * 0.42)
		cyl.height = h
		col.shape = cyl
		col.position = wp + Vector3(0.0, h * 0.5, 0.0)
		rock_body.add_child(col)

		# Afloramientos rocosos volcánicos estratificados en bloques superpuestos (sin estiramiento vertical ni aspecto de torreón)
		var base_rad := maxf(0.92, (rx + rz) * 0.48)
		# Nivel inferior (base ancha de 4 bloques volcánicos imbricados)
		for k in range(5):
			var ang := float(k) / 5.0 * TAU + _rng.randf_range(-0.25, 0.25)
			var dist := 0.0 if k == 0 else _rng.randf_range(0.32, 0.78)
			var px := wp.x + cos(ang) * rx * dist
			var pz := wp.z + sin(ang) * rz * dist
			var sx := base_rad * (1.35 if k == 0 else _rng.randf_range(0.88, 1.24))
			var sy := sx * _rng.randf_range(0.95, 1.32)
			var sz := sx * _rng.randf_range(0.86, 1.16)
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.16, 0.16)).rotated(Vector3.FORWARD, _rng.randf_range(-0.16, 0.16)).scaled(Vector3(sx, sy, sz))
			xforms.append(Transform3D(b, Vector3(px, wp.y - 0.12, pz)))
			var sh := _rng.randf_range(0.88, 1.14)
			cols.append(Color(sh, sh * 0.98, sh * 0.98, 1.0))
		# Nivel superior (1-2 rocas volcánicas asentadas directamente sobre los bloques inferiores -> cero flotación AAA-01)
		for top_i in range(2):
			var tang := float(top_i) * 2.6 + _rng.randf_range(-0.4, 0.4)
			var tdist := 0.10 if top_i == 0 else 0.36
			var tsx := base_rad * (0.94 if top_i == 0 else 0.70)
			var tsy := minf(h * 0.56, tsx * _rng.randf_range(0.95, 1.24))
			var ty := wp.y + base_rad * (0.44 if top_i == 0 else 0.26)
			var tb := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.16, 0.16)).scaled(Vector3(tsx, tsy, tsx * 0.92))
			xforms.append(Transform3D(tb, Vector3(wp.x + cos(tang) * rx * tdist, ty, wp.z + sin(tang) * rz * tdist)))
			var sh2 := _rng.randf_range(0.90, 1.16)
			cols.append(Color(sh2, sh2 * 0.98, sh2 * 0.96, 1.0))

	# Los 6 zócalos rocosos orgánicos de B4 (bases naturales bajo los 6 cúmulos gigantes de hongos de Fase 2)
	for idx in range(PleamarStruct.B4_CIRCLE_ALCOVES.size()):
		var ac := PleamarStruct.B4_CIRCLE_ALCOVES[idx]
		var wp := PleamarStruct.cell_to_world(ac.x, ac.y, PleamarStruct.ELEV_CAVE_MAIN)
		for k in range(4):
			var ang := float(k) * (TAU / 4.0) + float(idx) * 0.5
			var px := wp.x + cos(ang) * 0.46
			var pz := wp.z + sin(ang) * 0.46
			var kh := _rng.randf_range(0.42, 0.78)
			var b := Basis(Vector3.UP, ang).rotated(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12)).scaled(Vector3(0.92, kh, 0.88))
			xforms.append(Transform3D(b, Vector3(px, wp.y - 0.08, pz)))
			cols.append(Color(0.76, 0.90, 0.88, 1.0))

	var anchors := Node3D.new()
	anchors.name = "ChamberAnchors"
	rocks_root.add_child(anchors)
	var anchor_defs := {
		"Anchor_B1_EntranceTunnel": PleamarStruct.cell_to_world(35.8, 33.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
		"Anchor_B1_OctopusBasin": PleamarStruct.cell_to_world(37.6, 32.0, PleamarStruct.ELEV_TIDE_LOW),
		"Anchor_B2_LowerMushroomFarm": PleamarStruct.cell_to_world(41.2, 24.0, PleamarStruct.ELEV_CAVE_MAIN),
		"Anchor_B2_UpperTerrace": PleamarStruct.cell_to_world(43.0, 14.5, PleamarStruct.ELEV_B2_UPPER),
		"Anchor_B3_Larder": PleamarStruct.cell_to_world(28.2, 24.2, PleamarStruct.ELEV_CAVE_MAIN),
		"Anchor_B3_StirgeNestCorner": PleamarStruct.cell_to_world(24.6, 26.8, PleamarStruct.ELEV_CAVE_MAIN),
		"Anchor_B4_CircleCenter": PleamarStruct.cell_to_world(29.2, 11.8, PleamarStruct.ELEV_CAVE_MAIN),
		"Anchor_B5_SinensaSanctuary": PleamarStruct.cell_to_world(38.6, 4.5, PleamarStruct.ELEV_B5_SANCTUARY),
		"Anchor_B5_RubyMorelSpot": PleamarStruct.cell_to_world(40.8, 4.6, PleamarStruct.ELEV_B5_SANCTUARY),
		"Anchor_B6_CrystalCave": PleamarStruct.cell_to_world(12.0, 14.0, PleamarStruct.ELEV_CAVE_MAIN),
		"Anchor_B6_OrangeCrystalVent": PleamarStruct.cell_to_world(5.2, 15.2, PleamarStruct.ELEV_B6_WEST_VENT),
		"Anchor_B6_PurpleCrystalsNorth": PleamarStruct.cell_to_world(15.0, 9.0, PleamarStruct.ELEV_CAVE_MAIN),
	}
	for a_name in anchor_defs.keys():
		var m := Marker3D.new()
		m.name = a_name
		m.position = anchor_defs[a_name]
		anchors.add_child(m)

	BasaltKit.spawn_hex_multimesh(rocks_root, "MM_InteriorRockClusters", _rock_meshes[2], mat_basalt_interior, xforms, cols, true)

func _build_exterior_sea_stacks_and_spawns() -> void:
	var ext_root := Node3D.new()
	ext_root.name = "ExteriorSeaStacksAndTransitions"
	add_child(ext_root)

	var stack_body := StaticBody3D.new()
	stack_body.name = "SeaStacksBody"
	ext_root.add_child(stack_body)

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []

	for st in PleamarStruct.EXTERIOR_SEA_STACKS:
		var wp := PleamarStruct.cell_to_world(float(st["col"]), float(st["row"]), 0.0)
		var rx := float(st["rx"]) * PleamarStruct.TILE_METERS * 0.72
		var rz := float(st["rz"]) * PleamarStruct.TILE_METERS * 0.72
		var h_peak := float(st["h"])

		var col := CollisionShape3D.new()
		col.name = str(st["id"]) + "_Col"
		var cyl := CylinderShape3D.new()
		cyl.radius = (rx + rz) * 0.45
		cyl.height = h_peak - PleamarStruct.ELEV_SEABED_DEEP
		col.shape = cyl
		col.position = Vector3(wp.x, (h_peak + PleamarStruct.ELEV_SEABED_DEEP) * 0.5, wp.z)
		stack_body.add_child(col)

		for k in range(18):
			# Ángulo áureo para separar las piedras de alturas similares.
			var ang := float(k) * 2.399963 + wp.x + _rng.randf_range(-0.15, 0.15)
			var radial := sqrt(float(k) / 18.0)
			var px := wp.x + cos(ang) * rx * radial
			var pz := wp.z + sin(ang) * rz * radial
			var top_y := lerpf(h_peak, 0.35, radial * 0.85) + _rng.randf_range(-0.35, 0.35)
			top_y *= 1.0 - 0.38 * radial * (0.5 + 0.5 * sin(ang * 3.0))
			# Núcleo ancho y bloques desprendidos, hundidos bajo la bajamar.
			var foot := -0.85
			var r_sc := _rng.randf_range(1.12, 1.48) * lerpf(1.95, 0.69, radial)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, top_y - foot, r_sc))
			xforms.append(Transform3D(basis, Vector3(px, foot, pz)))
			var sh := _rng.randf_range(0.80, 1.08)
			cols.append(Color(sh, sh * 1.01, sh * 1.04, 1.0))

	BasaltKit.spawn_hex_multimesh(ext_root, "MM_ExteriorSeaStacks", _coast_mesh, mat_basalt_exterior, xforms, cols, true)

	rowboat_node = Node3D.new()
	rowboat_node.name = "PleamarApproachRowboat"
	var mat_wood_hull := _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#8a6a4a"), 0.84, 0.45)
	var mat_wood_inner := _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#a27e59"), 0.82, 0.45)
	var mat_wood_trim := _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#644a32"), 0.86, 0.45)
	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color("#3a4046")
	mat_iron.roughness = 0.52
	mat_iron.metallic = 0.72
	for wood in [mat_wood_hull, mat_wood_inner, mat_wood_trim]:
		wood.normal_enabled = false
		wood.uv1_world_triplanar = false
		wood.uv1_scale = Vector3(0.44,2.4,1.3)
		wood.albedo_color = wood.albedo_color.lightened(0.35)
	mat_wood_hull.albedo_color = Color.WHITE
	RowboatModel.populate(rowboat_node, mat_wood_hull, mat_wood_inner, mat_wood_trim, mat_iron)
	var lantern := OmniLight3D.new()
	lantern.name = "BowLanternBounce"
	lantern.position = Vector3(1.44,0.96,0)
	lantern.light_color = Color("#ffc884")
	lantern.light_energy = 1.6
	lantern.omni_range = 3.2
	rowboat_node.add_child(lantern)
	var boat_pos := PleamarStruct.cell_to_world(28.4, 37.8, current_sea_level_y + 0.08)
	rowboat_node.position = boat_pos
	rowboat_node.rotation.y = deg_to_rad(-31.0)
	ext_root.add_child(rowboat_node)

	# El bote SOLO es visible en Pleamar si el grupo vino en barco (80a5967d)
	var mt := get_node_or_null("/root/MapTransition")
	var arrived_by_boat := false
	if mt:
		if mt.has_method("get_rowboat_location") and str(mt.call("get_rowboat_location")) == "pleamar_b1":
			arrived_by_boat = true
		if str(mt.get("pending_spawn_id")) == "from_pleamar_sea":
			arrived_by_boat = true
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg == "--with-boat":
			arrived_by_boat = true
	set_rowboat_present(arrived_by_boat)

	_add_spawn(ext_root, "from_pleamar_low", PleamarStruct.cell_to_world(36.2, 37.0, 1.45), "w")
	_add_spawn(ext_root, "from_pleamar_high", _west_trail_center(-39.6) + Vector3(0.0, 0.04, 0.0), "se")
	_add_spawn(ext_root, "from_pleamar_sea", PleamarStruct.cell_to_world(24.8, 35.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.05), "ne")

	_add_return_exit(
		ext_root,
		"Exit_Back_Pleamar_Low",
		"back-pleamar-low",
		"Regresar por la Costa al Retiro",
		"El Retiro — Costa Baja",
		"res://scenes/main.tscn",
		"from_pleamar_low",
		"ne",
		"trail",
		PleamarStruct.cell_to_world(45.2, 39.0, 8.25),
		Vector3(0.15, 0.0, -1.05),
		16.0
	)
	_add_return_exit(
		ext_root,
		"Exit_Back_Pleamar_High",
		"back-pleamar-high",
		"Camino del Bosque hacia El Retiro (Ruta 2D P1)",
		"Viaje 2D · Bosque hacia El Retiro (P1)",
		"res://scenes/main.tscn",
		"from_pleamar_high",
		"se",
		"trail",
		_west_trail_center(-42.6),
		Vector3(-0.20, 0.0, -1.35),
		-14.0,
		"Bosque · El Retiro"
	)
	if arrived_by_boat:
		_add_return_exit(
			ext_root,
			"Exit_Return_Retreat_Sea",
			"back-pleamar-sea",
			"Bote de regreso al Retiro",
			"El Retiro · Embarcadero",
			"res://scenes/main.tscn",
			"from_retreat_boat",
			"n",
			"boat",
			boat_pos + Vector3(0.0, 0.45, 0.0)
		)

## Continuaciones escénicas cohesionadas del acantilado costero (01, 03, 10):
## - Agrupa las laderas marítimas en racimos solapados escalonados (elimina "dientes" sueltos en 03 y saltos bruscos en 01).
## - Añade matas y cortinas 3D de vegetación costera/musgo colgando irregularmente por los bordes de las terrazas.
## - Rompe la repetición del macizo trasero en la Vista General (10).
func _build_scenic_coastal_continuations() -> void:
	scenic_continuations_root = Node3D.new()
	scenic_continuations_root.name = "ScenicCoastalContinuations"
	add_child(scenic_continuations_root)

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	var moss_xforms: Array[Transform3D] = []
	var moss_cols: Array[Color] = []

	# 1. Continuación escénica OESTE: talud irregular sin filas paralelas + vegetación HD-2D real del atlas foliage-atlas-v5 (d4916aee · VA-05 / VA-09)
	var foliage_tree_xf: Array[Transform3D] = []
	var foliage_tree_col: Array[Color] = []
	var foliage_fern_xf: Array[Transform3D] = []
	var foliage_fern_col: Array[Color] = []
	var foliage_heather_xf: Array[Transform3D] = []
	var foliage_heather_col: Array[Color] = []

	for step_x in range(0, 18):
		var wx := -38.8 - float(step_x) * 2.25
		var tc := _west_trail_center(wx)
		var trail_z := tc.z
		var trail_y := tc.y

		# Basamento macizo irregular BAJO el sendero (enrasado justo bajo la losa para abrazar la calzada sin tubo gris)
		for dz_i: float in [-1.5, -0.4, 0.6, 1.65]:
			var pz := trail_z + dz_i * 1.15 + _rng.randf_range(-0.28, 0.28)
			var top_y := trail_y - _rng.randf_range(0.05, 0.16)
			var sc := _rng.randf_range(2.35, 3.25)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, top_y - PleamarStruct.ELEV_SEABED_DEEP, sc * _rng.randf_range(0.85, 1.18))), Vector3(wx + _rng.randf_range(-0.65, 0.65), PleamarStruct.ELEV_SEABED_DEEP, pz)))
			var sh := _rng.randf_range(0.76, 1.02)
			cols.append(Color(sh * 0.96, sh, sh * 1.04, 1.0))

		# Ladera marítima orgánica en racimos irregulares (rompe completamente las 4 filas paralelas repetitivas!)
		for sea_i in range(1, 5):
			var frac := float(sea_i) / 4.2 + _rng.randf_range(-0.14, 0.14)
			var pz := trail_z + 1.85 + float(sea_i) * 1.95 + _rng.randf_range(-0.95, 0.95)
			var cliff_y := lerpf(trail_y - 0.85, 0.85, clampf(pow(maxf(0.05, frac), 0.82), 0.0, 1.0)) + _rng.randf_range(-1.35, 1.25)
			var sc := _rng.randf_range(2.20, 3.85)
			var rx_j := wx + _rng.randf_range(-1.15, 1.15)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, maxf(1.2, cliff_y) - PleamarStruct.ELEV_SEABED_DEEP, sc * _rng.randf_range(0.82, 1.22))), Vector3(rx_j, PleamarStruct.ELEV_SEABED_DEEP, pz)))
			var sh_s := _rng.randf_range(0.72, 1.02)
			cols.append(Color(sh_s * 0.95, sh_s * 0.99, sh_s * 1.05, 1.0))
			if sea_i == 1 and step_x % 2 == 0:
				var f_sc := _rng.randf_range(1.15, 1.85)
				foliage_heather_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(f_sc, f_sc * 0.92, f_sc)), Vector3(rx_j, trail_y - 0.25, trail_z + 2.05)))
				foliage_heather_col.append(Color(0.82, 0.90, 0.80, 1.0))

		# Talud norte retirado tras el sendero + masas de arbolado y sotobosque pictórico HD-2D (foliage-atlas-v5)
		for land_i in range(1, 4):
			var pz := trail_z - 5.2 - float(land_i - 1) * 3.5 + _rng.randf_range(-0.95, 0.95)
			var ridge_y := trail_y + 1.6 + float(land_i) * 2.1 + _rng.randf_range(-1.1, 1.2)
			var sc := _rng.randf_range(2.55, 3.85)
			var lx_j := wx + _rng.randf_range(-1.10, 1.10)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, ridge_y - PleamarStruct.ELEV_SEABED_DEEP, sc * _rng.randf_range(0.85, 1.18))), Vector3(lx_j, PleamarStruct.ELEV_SEABED_DEEP, pz)))
			var sh_l := _rng.randf_range(0.72, 0.96)
			cols.append(Color(sh_l * 0.94, sh_l * 0.98, sh_l * 1.04, 1.0))
			if land_i <= 2 and (step_x + land_i) % 2 == 0:
				var t_sc := _rng.randf_range(3.2, 5.1)
				foliage_tree_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(t_sc, t_sc * _rng.randf_range(0.95, 1.22), t_sc)), Vector3(lx_j, ridge_y - 0.35, pz + 0.55)))
				var g_t := _rng.randf_range(0.72, 0.98)
				foliage_tree_col.append(Color(g_t * 0.86, g_t * 0.96, g_t * 0.84, 1.0))
		# Helechos costeros al pie del talud norte del camino
		if step_x % 2 == 1:
			var fn_sc := _rng.randf_range(1.25, 1.95)
			foliage_fern_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(fn_sc, fn_sc * 0.95, fn_sc)), Vector3(wx + _rng.randf_range(-0.5, 0.5), trail_y - 0.08, trail_z - 2.15)))
			foliage_fern_col.append(Color(0.84, 0.92, 0.80, 1.0))

	_spawn_atlas_foliage_layer(scenic_continuations_root, "MM_WestTrailForestCanopies", Rect2(0.0, 0.0, 0.5, 0.5), foliage_tree_xf, foliage_tree_col)
	_spawn_atlas_foliage_layer(scenic_continuations_root, "MM_WestTrailCoastalFerns", Rect2(0.5, 0.0, 0.5, 0.5), foliage_fern_xf, foliage_fern_col)
	_spawn_atlas_foliage_layer(scenic_continuations_root, "MM_WestTrailHeatherShrubs", Rect2(0.5, 0.5, 0.5, 0.5), foliage_heather_xf, foliage_heather_col)

	# 2. Continuación escénica ESTE / SURESTE: ladera 100 % maciza y solapada sin huecos entre columnas en el mar (03)
	for step_e in range(0, 24):
		var t_e := float(step_e) / 23.0
		var wx := 29.6 + float(step_e) * 1.62 + _rng.randf_range(-0.18, 0.18)
		var trail_z := 29.5 + sin(t_e * 3.4) * 2.5 - float(step_e) * 0.22
		var trail_y := 8.5 + float(step_e) * 0.12 + sin(t_e * 3.6) * 0.70
		for dz_i: float in [-1.1, 0.0, 1.1]:
			var pz := trail_z + dz_i * 1.12 + _rng.randf_range(-0.18, 0.18)
			var top_y := trail_y + _rng.randf_range(-0.28, 0.24)
			var sc := _rng.randf_range(1.95, 2.55)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, top_y - PleamarStruct.ELEV_SEABED_DEEP, sc)), Vector3(wx, PleamarStruct.ELEV_SEABED_DEEP, pz)))
			var sh := _rng.randf_range(0.80, 1.05)
			cols.append(Color(sh * 0.96, sh, sh * 1.03, 1.0))

		# Talud marítimo compacto y solapado (columnas anchas entrelazadas bajando en terraza continua hasta el mar)
		for sea_i in range(1, 6):
			var frac := float(sea_i) / 5.2
			var pz := trail_z + 1.15 + float(sea_i) * 1.38 + _rng.randf_range(-0.22, 0.22)
			var cliff_y := lerpf(trail_y - 0.95, 0.75, pow(frac, 0.85)) + _rng.randf_range(-0.35, 0.35)
			var sc := _rng.randf_range(2.45, 3.15)
			var sub_wx := wx + (0.42 if (sea_i % 2 == 0) else -0.42) + _rng.randf_range(-0.20, 0.20)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, cliff_y - PleamarStruct.ELEV_SEABED_DEEP, sc)), Vector3(sub_wx, PleamarStruct.ELEV_SEABED_DEEP, pz)))
			var sh_s := _rng.randf_range(0.75, 1.00)
			cols.append(Color(sh_s * 0.95, sh_s * 0.99, sh_s * 1.05, 1.0))
			if cliff_y > 3.8 and (step_e + sea_i) % 3 == 0:
				_append_moss_drape_tuft(Vector3(sub_wx, cliff_y, pz + sc * 0.18), sc * 0.42, moss_xforms, moss_cols)

		if wx >= 41.0:
			for land_i in range(1, 4):
				var pz := trail_z - 2.1 - float(land_i) * 2.9 + _rng.randf_range(-0.40, 0.40)
				var ridge_y := trail_y + 2.8 + float(land_i) * 2.8 + _rng.randf_range(-0.7, 0.8)
				var sc := _rng.randf_range(2.45, 3.40)
				xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, ridge_y - PleamarStruct.ELEV_SEABED_DEEP, sc)), Vector3(wx + _rng.randf_range(-0.4, 0.4), PleamarStruct.ELEV_SEABED_DEEP, pz)))
				var sh_l := _rng.randf_range(0.74, 0.98)
				cols.append(Color(sh_l * 0.95, sh_l * 0.98, sh_l * 1.04, 1.0))
				if (step_e + land_i) % 3 == 0:
					_append_moss_drape_tuft(Vector3(wx, ridge_y, pz + sc * 0.20), sc * 0.45, moss_xforms, moss_cols)

	# Matas de vegetación costera colgante sobre las cornisas del acantilado principal y sobre la boca B1 (01, 02 y 03)
	var cliff_brow_spots: Array[Vector3] = [
		PleamarStruct.cell_to_world(7.5, 23.2, 12.6),
		PleamarStruct.cell_to_world(11.4, 25.4, 13.4),
		PleamarStruct.cell_to_world(15.6, 28.0, 12.8),
		PleamarStruct.cell_to_world(19.8, 30.6, 11.8),
		PleamarStruct.cell_to_world(23.6, 32.0, 11.4),
		PleamarStruct.cell_to_world(27.2, 32.2, 14.2),
		PleamarStruct.cell_to_world(30.4, 34.0, 15.6),
		PleamarStruct.cell_to_world(33.8, 35.8, 13.8),
		PleamarStruct.cell_to_world(38.5, 35.4, 10.6),
		PleamarStruct.cell_to_world(42.2, 34.4, 12.2),
	]
	for cb in cliff_brow_spots:
		for _m in range(3):
			var off := Vector3(_rng.randf_range(-1.8, 1.8), _rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.8, 0.8))
			_append_moss_drape_tuft(cb + off, _rng.randf_range(1.05, 1.75), moss_xforms, moss_cols)

	# 3. Macizo volcánico trasero irregular (variedad orgánica de agujas y crestas para la Vista General · 10)
	for rx_i in range(-12, 14):
		var base_wx := float(rx_i) * 4.6 + _rng.randf_range(-1.4, 1.4)
		for rz_i in range(0, 3):
			var base_wz := -31.2 - float(rz_i) * 4.8 + _rng.randf_range(-1.3, 1.3)
			var peak := 13.8 + float(rz_i) * 3.2 + sin(float(rx_i) * 0.65) * 2.8 + _rng.randf_range(-1.4, 1.8)
			for sub_k in range(2):
				var sc := _rng.randf_range(2.6, 4.1) if sub_k == 0 else _rng.randf_range(1.8, 2.8)
				var h_k := peak if sub_k == 0 else (peak - _rng.randf_range(1.4, 3.6))
				var ox := 0.0 if sub_k == 0 else _rng.randf_range(-1.9, 1.9)
				var oz := 0.0 if sub_k == 0 else _rng.randf_range(-1.7, 1.7)
				xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, h_k - PleamarStruct.ELEV_SEABED_DEEP, sc)), Vector3(base_wx + ox, PleamarStruct.ELEV_SEABED_DEEP, base_wz + oz)))
				var sh_m := _rng.randf_range(0.68, 0.96)
				cols.append(Color(sh_m * 0.94, sh_m * 0.98, sh_m * 1.05, 1.0))

	# Macizo trasero oeste estrictamente al NORTE del nuevo sendero oeste (wz <= -6.0 -> jamás bloquea d4916aee!)
	for wz_i in range(-6, -1):
		var wz := float(wz_i) * 4.8 + _rng.randf_range(-1.0, 1.0)
		for wx_i in range(0, 3):
			var wx := -42.2 - float(wx_i) * 4.6 + _rng.randf_range(-1.0, 1.0)
			var peak := 13.8 + float(wx_i) * 3.0 + _rng.randf_range(-1.3, 1.5)
			var sc := _rng.randf_range(2.8, 4.2)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, peak - PleamarStruct.ELEV_SEABED_DEEP, sc)), Vector3(wx, PleamarStruct.ELEV_SEABED_DEEP, wz)))
			var sh_w := _rng.randf_range(0.70, 0.94)
			cols.append(Color(sh_w * 0.94, sh_w * 0.98, sh_w * 1.04, 1.0))

	for wz_i in range(-6, 3):
		var wz := float(wz_i) * 4.8 + _rng.randf_range(-1.2, 1.2)
		for wx_i in range(0, 3):
			var wx := 44.5 + float(wx_i) * 4.6 + _rng.randf_range(-1.1, 1.1)
			var peak := 15.2 + float(wx_i) * 3.0 + _rng.randf_range(-1.2, 1.6)
			var sc := _rng.randf_range(2.8, 4.2)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, peak - PleamarStruct.ELEV_SEABED_DEEP, sc)), Vector3(wx, PleamarStruct.ELEV_SEABED_DEEP, wz)))
			var sh_e := _rng.randf_range(0.70, 0.95)
			cols.append(Color(sh_e * 0.95, sh_e * 0.98, sh_e * 1.04, 1.0))

	BasaltKit.spawn_hex_multimesh(scenic_continuations_root, "MM_ScenicCoastalContinuations", _coast_mesh, mat_basalt_exterior, xforms, cols, false)
	if not moss_xforms.is_empty():
		var moss_host := exterior_coast_overhang_shell if is_instance_valid(exterior_coast_overhang_shell) else scenic_continuations_root
		# Apoyar las matas que sobresalen de la pared en labios de roca inclinados.
		# Se retiran con el musgo al pasar a la vista interior.
		var shelves: Array[Transform3D] = []
		var shelf_colors: Array[Color] = []
		var ledge_rng := RandomNumberGenerator.new()
		ledge_rng.seed = 925
		for tuft in moss_xforms:
			var radius := tuft.basis.x.length()
			# Empotrar firmemente las repisas de musgo dentro de la pared del acantilado (cero balcones flotantes · VA-07)
			var depth := ledge_rng.randf_range(1.05, 1.75) * radius
			var height := ledge_rng.randf_range(0.85, 2.05) * radius
			var span := ledge_rng.randf_range(1.5, 2.9) * radius
			var slope := ledge_rng.randf_range(-0.28, 0.28)
			var ledge := Basis.from_scale(Vector3(span, height, depth)).rotated(Vector3.BACK, slope)
			var top := tuft.origin - Vector3(0, 0.24 * radius, 0.72 * depth)
			shelves.append(Transform3D(ledge, top - ledge.y))
			shelf_colors.append(Color(0.76, 0.82, 0.84))
		BasaltKit.spawn_hex_multimesh(moss_host, "MM_MossLedges", _coast_mesh, mat_basalt_exterior, shelves, shelf_colors, false)
		BasaltKit.spawn_hex_multimesh(moss_host, "MM_CoastalVegetationDrapes", _moss_clump_mesh, mat_coastal_moss_tuft, moss_xforms, moss_cols, false)

	# Colisionador sólido hermético para todo el promontorio rocoso costero sureste (impide atravesar las rocas desde el agua/costa · ce2ce442)
	var headland_body := StaticBody3D.new()
	headland_body.name = "EastHeadlandRockColliderBody"
	scenic_continuations_root.add_child(headland_body)
	var headland_boxes: Array[Array] = [
		[Vector3(20.6, 1.0, 31.8), Vector3(6.6, 8.2, 4.2), 0.14],
		[Vector3(27.0, 2.0, 33.6), Vector3(8.6, 10.5, 6.2), 0.14],
		[Vector3(34.8, 3.0, 35.0), Vector3(11.0, 12.5, 8.8), 0.08],
		[Vector3(44.8, 3.8, 34.5), Vector3(13.0, 14.5, 10.0), -0.05],
		[Vector3(56.0, 4.5, 32.5), Vector3(14.0, 16.0, 11.5), -0.15],
	]
	for hb_i in range(headland_boxes.size()):
		var hbd := headland_boxes[hb_i]
		var hc := CollisionShape3D.new()
		hc.name = "EastHeadlandShoreCol_%d" % hb_i
		var hbox := BoxShape3D.new()
		hbox.size = hbd[1] as Vector3
		hc.shape = hbox
		hc.position = hbd[0] as Vector3
		hc.rotation.y = float(hbd[2])
		headland_body.add_child(hc)

	# Tope invisible suave tras cada cartel de salida para mantener al jugador dentro de la zona jugable
	var bounds_body := StaticBody3D.new()
	bounds_body.name = "ScenicExitBoundaryStoppers"
	scenic_continuations_root.add_child(bounds_body)
	var stop_w := CollisionShape3D.new()
	var sw_box := BoxShape3D.new()
	sw_box.size = Vector3(1.5, 16.0, 12.0)
	stop_w.shape = sw_box
	stop_w.position = Vector3(-49.2, 10.6, 3.4)
	bounds_body.add_child(stop_w)

	var stop_e := CollisionShape3D.new()
	var se_box := BoxShape3D.new()
	se_box.size = Vector3(1.5, 16.0, 12.0)
	stop_e.shape = se_box
	stop_e.position = PleamarStruct.cell_to_world(47.4, 39.2, 10.0)
	bounds_body.add_child(stop_e)

func _add_spawn(parent: Node3D, spawn_id: String, pos: Vector3, facing: String) -> void:
	var sp := Marker3D.new()
	sp.name = "Spawn_" + spawn_id
	sp.position = pos
	sp.set_meta("facing", facing)
	parent.add_child(sp)

func _add_return_exit(
	parent: Node3D,
	node_name: String,
	exit_id_val: String,
	label_val: String,
	dest_title: String,
	target_scene: String,
	target_spawn: String,
	facing_val: String,
	transport: String,
	pos: Vector3,
	custom_sign_offset: Vector3 = Vector3.ZERO,
	custom_sign_yaw: float = INF,
	custom_short_title: String = ""
) -> void:
	var ex := MapExitScript.new()
	ex.name = node_name
	ex.exit_id = exit_id_val
	ex.display_name = label_val
	ex.destination_label = dest_title
	ex.target_scene_path = target_scene
	ex.target_spawn_id = target_spawn
	ex.entry_facing = facing_val
	ex.transition_mode = transport
	ex.trigger_radius = 2.1
	ex.auto_trigger = false
	ex.prompt_before_travel = true
	ex.show_signpost_3d = (transport != "boat")
	if transport != "boat":
		ex.signpost_style = "dragon_post"
		ex.sign_short_title = custom_short_title if not custom_short_title.is_empty() else dest_title.replace("El Retiro — ", "El Retiro · ")
		ex.sign_offset = custom_sign_offset
		ex.sign_yaw_deg = custom_sign_yaw
	ex.position = pos
	parent.add_child(ex)
	if transport != "boat":
		call_deferred("_integrate_pleamar_signpost", ex)

## Integra el cartel de madera de salida en el acantilado costero de basalto:
## - Madera curtida por el salitre (roble grisáceo húmedo) y hierro oscuro oxidado.
## - Mojón/hito de piedras volcánicas de basalto encajando la estaca + almohadilla de musgo costero en la base.
func _integrate_pleamar_signpost(ex: Node3D) -> void:
	if not is_instance_valid(ex):
		return
	var signpost := ex.get_node_or_null("SignpostProp") as Node3D
	if not is_instance_valid(signpost):
		return
	for ch in signpost.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			var nm := mi.name.to_lower()
			if nm.contains("soilmound"):
				mi.visible = false
			elif nm.contains("iron") or nm.contains("strap") or nm.contains("rivet") or nm.contains("trim"):
				mi.material_override = _mat_weathered_iron
			elif not nm.contains("contactshadow"):
				mi.material_override = _mat_weathered_oak
		elif ch is Sprite3D:
			var spr := ch as Sprite3D
			spr.modulate = Color(0.86, 0.88, 0.86, 1.0)
	if signpost.get_node_or_null("BasaltCairnSocket") != null:
		return
	var cairn := Node3D.new()
	cairn.name = "BasaltCairnSocket"
	signpost.add_child(cairn)
	var c_xf: Array[Transform3D] = []
	var c_col: Array[Color] = []
	var ring_angles := [0.0, 0.85, 1.72, 2.58, 3.45, 4.35, 5.25]
	for i in range(ring_angles.size()):
		var ang: float = float(ring_angles[i])
		var rad := 0.24 if i < 5 else 0.16
		var y_off := -0.04 if i < 5 else 0.12
		var sc := Vector3(0.32 + 0.08 * sin(float(i) * 1.9), 0.28 + 0.06 * cos(float(i)), 0.30)
		var b := Basis(Vector3.UP, ang + 0.4).rotated(Vector3.RIGHT, 0.14 * sin(float(i))).scaled(sc)
		c_xf.append(Transform3D(b, Vector3(cos(ang) * rad, y_off, sin(ang) * rad)))
		var sh := 0.78 + 0.14 * float(i % 3) * 0.5
		c_col.append(Color(sh * 0.94, sh * 0.98, sh * 1.04, 1.0))
	BasaltKit.spawn_hex_multimesh(cairn, "MM_SignpostBasaltCairn", _rock_meshes[0], mat_basalt_exterior, c_xf, c_col, true)
	# Sutil almohadilla de musgo costero en el lado norte del mojón de piedras
	var m_xf: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3(0.32, 0.22, 0.30)), Vector3(-0.14, 0.18, -0.18)),
		Transform3D(Basis(Vector3.UP, 2.4).scaled(Vector3(0.24, 0.18, 0.24)), Vector3(0.18, 0.14, -0.10)),
	]
	BasaltKit.spawn_hex_multimesh(cairn, "MM_SignpostBaseMoss", _moss_clump_mesh, mat_coastal_moss_tuft, m_xf, [Color(0.92, 1.0, 0.88), Color(0.86, 0.96, 0.84)], false)

## Pobla con rocas volcánicas esculpidas, bloques de derrubio y piedras húmedas naturales
## tanto el litoral exterior y escaleras como el perímetro de estanques y cámaras interiores B1–B6.
func _build_sculpted_rocks_and_pebbles() -> void:
	var dressing := Node3D.new()
	dressing.name = "SculptedBasaltRocksAndPebbles"
	add_child(dressing)

	var ext_xf: Array = [[], [], []]
	var ext_col: Array = [[], [], []]
	var int_xf: Array = [[], [], []]
	var int_col: Array = [[], [], []]

	# 1. Rocas angulosas y cantos costeros en acantilados, farallones, boca B1 y bases de escaleras exteriores
	var ext_clusters: Array[Dictionary] = [
		{"c": 3.5,  "r": 33.5, "y": 0.4,  "n": 8, "rad": 2.9, "sc_min": 0.75, "sc_max": 1.65},
		{"c": 14.2, "r": 38.6, "y": 0.2,  "n": 7, "rad": 2.4, "sc_min": 0.65, "sc_max": 1.45},
		{"c": 19.6, "r": 39.2, "y": 0.1,  "n": 6, "rad": 1.9, "sc_min": 0.55, "sc_max": 1.25},
		{"c": 12.6, "r": 29.8, "y": 0.65, "n": 5, "rad": 1.8, "sc_min": 0.32, "sc_max": 0.74},
		{"c": 3.2,  "r": 21.8, "y": 9.30, "n": 5, "rad": 1.6, "sc_min": 0.35, "sc_max": 0.78},
		{"c": 17.8, "r": 32.0, "y": 0.58, "n": 5, "rad": 1.6, "sc_min": 0.28, "sc_max": 0.66},
		{"c": 22.8, "r": 34.4, "y": 0.58, "n": 5, "rad": 1.5, "sc_min": 0.26, "sc_max": 0.62},
		{"c": 26.4, "r": 33.4, "y": 0.62, "n": 6, "rad": 1.7, "sc_min": 0.38, "sc_max": 0.95},
		{"c": 35.8, "r": 37.8, "y": 0.65, "n": 6, "rad": 1.9, "sc_min": 0.36, "sc_max": 0.88},
		{"c": 45.4, "r": 37.2, "y": 8.05, "n": 5, "rad": 1.6, "sc_min": 0.34, "sc_max": 0.76},
	]
	for cl in ext_clusters:
		var cen := PleamarStruct.cell_to_world(float(cl["c"]), float(cl["r"]), float(cl["y"]))
		for _i in range(int(cl["n"])):
			var v := _rng.randi() % 3
			var ang := _rng.randf_range(0.0, TAU)
			var dist := _rng.randf_range(0.45, float(cl["rad"]))
			var r_pos := cen + Vector3(cos(ang) * dist, -0.05, sin(ang) * dist)
			var r_cell := PleamarStruct.world_to_cell(r_pos)
			var r_kind := PleamarStruct.get_cell_kind(r_cell.x, r_cell.y)
			if r_kind in [PleamarStruct.CellKind.CLIFF_STAIR_W, PleamarStruct.CellKind.CLIFF_STAIR_E, PleamarStruct.CellKind.TIDAL_WALKWAY]:
				continue
			var sc_base := _rng.randf_range(float(cl["sc_min"]), float(cl["sc_max"]))
			var sc := Vector3(sc_base * _rng.randf_range(0.85, 1.35), sc_base * _rng.randf_range(0.55, 1.05), sc_base * _rng.randf_range(0.85, 1.35))
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.18, 0.18)).scaled(sc)
			(ext_xf[v] as Array).append(Transform3D(b, r_pos))
			var sh := _rng.randf_range(0.82, 1.12)
			(ext_col[v] as Array).append(Color(sh * 0.96, sh * 1.00, sh * 1.05, 1.0))

	# 2. Orillas pedregosas húmedas en estanques de B2 (borde superior e inferior + pie de cascada)
	for pond_def in [
		{"c": 45.4, "r": 16.4, "y": PleamarStruct.ELEV_B2_UPPER, "rx": 4.4, "rz": 2.9, "n": 18},
		{"c": 45.2, "r": 23.4, "y": PleamarStruct.ELEV_CAVE_MAIN, "rx": 4.9, "rz": 4.2, "n": 22},
	]:
		var pcen := PleamarStruct.cell_to_world(float(pond_def["c"]), float(pond_def["r"]), float(pond_def["y"]))
		for i in range(int(pond_def["n"])):
			var ang := float(i) / float(pond_def["n"]) * TAU + _rng.randf_range(-0.12, 0.12)
			# Dejar despejado el labio exacto de la cascada
			if absf(cos(ang)) < 0.35 and sin(ang) > 0.65 and float(pond_def["y"]) > 5.0:
				continue
			var v := i % 3
			var px := pcen.x + cos(ang) * float(pond_def["rx"]) * _rng.randf_range(0.92, 1.08)
			var pz := pcen.z + sin(ang) * float(pond_def["rz"]) * _rng.randf_range(0.92, 1.08)
			var sc_b := _rng.randf_range(0.28, 0.72)
			var sc := Vector3(sc_b * _rng.randf_range(0.9, 1.4), sc_b * _rng.randf_range(0.45, 0.85), sc_b * _rng.randf_range(0.85, 1.3))
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.FORWARD, _rng.randf_range(-0.15, 0.15)).scaled(sc)
			(int_xf[v] as Array).append(Transform3D(b, Vector3(px, float(pond_def["y"]) - 0.06, pz)))
			var sh := _rng.randf_range(0.72, 1.04)
			(int_col[v] as Array).append(Color(sh * 0.90, sh * 1.00, sh * 1.06, 1.0))

	# 3. Piedras y bloques de basalto en bases de las agujas de B6 (proyectan sombras dinámicas largas!) y perímetros de B3/B4/B5
	for rk in PleamarStruct.B6_ROCK_CLUSTERS:
		var rwp := PleamarStruct.cell_to_world(float(rk["col"]), float(rk["row"]), PleamarStruct.ELEV_CAVE_MAIN)
		for k in range(6):
			var v := k % 3
			var ang := float(k) / 6.0 * TAU + _rng.randf_range(-0.25, 0.25)
			var rad := _rng.randf_range(0.65, 1.55)
			var sc_b := _rng.randf_range(0.42, 1.08)
			var sc := Vector3(sc_b * _rng.randf_range(0.9, 1.35), sc_b * _rng.randf_range(0.58, 1.15), sc_b * _rng.randf_range(0.85, 1.3))
			var b := Basis(Vector3.UP, ang).rotated(Vector3.RIGHT, _rng.randf_range(-0.20, 0.20)).scaled(sc)
			(int_xf[v] as Array).append(Transform3D(b, rwp + Vector3(cos(ang) * rad, -0.05, sin(ang) * rad)))
			var sh := _rng.randf_range(0.74, 1.04)
			(int_col[v] as Array).append(Color(sh, sh * 0.97, sh * 0.96, 1.0))

	var interior_scree_spots: Array[Dictionary] = [
		# Contrafuertes volcánicos enraizados contra la pared norte de B1 (retraídos al muro sin invadir la pasarela · VA-07)
		{"c": 29.3, "r": 31.4, "y": PleamarStruct.ELEV_WALKWAY_SUBMERGED - 0.12, "n": 3, "tall_buttress": true},
		{"c": 31.3, "r": 30.1, "y": PleamarStruct.ELEV_WALKWAY_SUBMERGED - 0.12, "n": 3, "tall_buttress": true},
		{"c": 33.3, "r": 28.8, "y": PleamarStruct.ELEV_WALKWAY_SUBMERGED - 0.12, "n": 3, "tall_buttress": true},
		{"c": 35.3, "r": 27.6, "y": PleamarStruct.ELEV_WALKWAY_SUBMERGED - 0.12, "n": 3, "tall_buttress": true},
		{"c": 24.4, "r": 23.0, "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 5},
		{"c": 32.0, "r": 22.0, "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 5},
		{"c": 27.6, "r": 27.4, "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 4},
		{"c": 24.8, "r": 8.4,  "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 5},
		{"c": 33.8, "r": 8.8,  "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 5},
		{"c": 35.8, "r": 3.2,  "y": PleamarStruct.ELEV_B5_SANCTUARY, "n": 5},
		{"c": 42.2, "r": 3.4,  "y": PleamarStruct.ELEV_B5_SANCTUARY, "n": 5},
		{"c": 8.4,  "r": 10.6, "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 6},
		{"c": 7.6,  "r": 16.8, "y": PleamarStruct.ELEV_CAVE_MAIN, "n": 6},
	]
	for sp in interior_scree_spots:
		var wp := PleamarStruct.cell_to_world(float(sp["c"]), float(sp["r"]), float(sp["y"]))
		var is_buttress := bool(sp.get("tall_buttress", false))
		for _i in range(int(sp["n"])):
			var v := _rng.randi() % 3
			var ang := _rng.randf_range(0.0, TAU)
			var rad := _rng.randf_range(0.15, 0.52) if is_buttress else _rng.randf_range(0.35, 1.45)
			var rock_pos := wp + Vector3(cos(ang) * rad, -0.04, sin(ang) * rad)
			if is_buttress:
				var rc := PleamarStruct.world_to_cell(rock_pos)
				var rk_k := PleamarStruct.get_cell_kind(rc.x, rc.y)
				if rk_k in [PleamarStruct.CellKind.TIDAL_WALKWAY, PleamarStruct.CellKind.B1_CHANNEL, PleamarStruct.CellKind.B1_TO_B2_STAIR]:
					continue
			var sc_b := _rng.randf_range(0.55, 0.92) if is_buttress else _rng.randf_range(0.20, 0.56)
			var sy := sc_b * (_rng.randf_range(1.6, 2.8) if is_buttress else _rng.randf_range(0.45, 0.85))
			var sc := Vector3(sc_b * _rng.randf_range(0.85, 1.25), sy, sc_b * _rng.randf_range(0.85, 1.25))
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.10, 0.10)).scaled(sc)
			(int_xf[v] as Array).append(Transform3D(b, rock_pos))
			var sh := _rng.randf_range(0.66, 0.94)
			(int_col[v] as Array).append(Color(sh * 0.94, sh * 0.98, sh * 1.04, 1.0))

	for v in range(3):
		var ex_list: Array[Transform3D] = []
		ex_list.assign(ext_xf[v])
		var ex_cols: Array[Color] = []
		ex_cols.assign(ext_col[v])
		if not ex_list.is_empty():
			BasaltKit.spawn_hex_multimesh(dressing, "MM_ExteriorSculptedRocks_%d" % v, _rock_meshes[v], mat_basalt_exterior, ex_list, ex_cols, true)

		var in_list: Array[Transform3D] = []
		in_list.assign(int_xf[v])
		var in_cols: Array[Color] = []
		in_cols.assign(int_col[v])
		if not in_list.is_empty():
			BasaltKit.spawn_hex_multimesh(dressing, "MM_InteriorSculptedRocks_%d" % v, _rock_meshes[v], mat_basalt_interior, in_list, in_cols, false)

# ==============================================================================
# INTERFAZ ACUÁTICA Y DE MAREA PARA PLAYERTOKEN Y TIDECONTROLLER
# ==============================================================================

func _append_moss_drape_tuft(pos: Vector3, sc: float, xf: Array[Transform3D], cols: Array[Color]) -> void:
	var eff_sc := clampf(sc * 0.58, 0.45, 0.95)
	var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(eff_sc * 1.15, eff_sc * _rng.randf_range(0.65, 0.95), eff_sc * 1.15))
	xf.append(Transform3D(b, pos))
	var g := _rng.randf_range(0.78, 1.12)
	cols.append(Color(g * _rng.randf_range(0.90, 1.05), g, g * 0.86, 1.0))

func _spawn_atlas_foliage_layer(parent: Node3D, node_name: String, uv_rect: Rect2, xforms: Array[Transform3D], cols: Array[Color]) -> void:
	if xforms.is_empty():
		return
	var tex := load("res://assets/textures/foliage-atlas-v5.png") as Texture2D
	if not tex:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u0 := uv_rect.position.x + 0.015
	var v0 := uv_rect.position.y + 0.015
	var u1 := uv_rect.end.x - 0.015
	var v1 := uv_rect.end.y - 0.015
	# Tres planos cruzados en estrella (0°, 60°, 120°) con normal inclinada hacia arriba para sombreado suave HD-2D
	for ang_deg in [0.0, 60.0, 120.0]:
		var a := deg_to_rad(ang_deg)
		var dx := cos(a) * 0.55
		var dz := sin(a) * 0.55
		var p_bl := Vector3(-dx, 0.0, -dz)
		var p_br := Vector3(dx, 0.0, dz)
		var p_tr := Vector3(dx, 1.0, dz)
		var p_tl := Vector3(-dx, 1.0, -dz)
		var n_up := Vector3(0.0, 0.85, 0.52).normalized()
		st.set_color(Color.WHITE); st.set_normal(n_up)
		st.set_uv(Vector2(u0, v1)); st.add_vertex(p_bl)
		st.set_uv(Vector2(u1, v1)); st.add_vertex(p_br)
		st.set_uv(Vector2(u1, v0)); st.add_vertex(p_tr)
		st.set_color(Color.WHITE); st.set_normal(n_up)
		st.set_uv(Vector2(u0, v1)); st.add_vertex(p_bl)
		st.set_uv(Vector2(u1, v0)); st.add_vertex(p_tr)
		st.set_uv(Vector2(u0, v0)); st.add_vertex(p_tl)
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;

varying vec4 v_col;
varying float v_h;

void vertex() {
	v_col = COLOR;
	v_h = clamp(VERTEX.y, 0.0, 1.0);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.42) {
		discard;
	}
	// Normal uniforme ascendente en espacio de vista: elimina el corte luz/sombra en cartas cruzadas HD-2D
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.88, 0.47, 0.0)).xyz);
	float ao = mix(0.68, 1.04, v_h);
	ALBEDO = tex.rgb * v_col.rgb * ao;
	ROUGHNESS = 0.94;
	SPECULAR = 0.04;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("albedo_tex", tex)
	BasaltKit.spawn_hex_multimesh(parent, node_name, mesh, mat, xforms, cols, true)

func _create_draping_moss_clump_mesh() -> ArrayMesh:
	# Almohadilla orgánica 3D redondeada e irregular de musgo/vegetación costera que abraza y rebosa el borde de la columna
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes := [
		{"c": Vector3(0.0, 0.06, -0.08), "r": Vector3(0.68, 0.24, 0.62)},
		{"c": Vector3(-0.34, -0.06, 0.28), "r": Vector3(0.42, 0.28, 0.36)},
		{"c": Vector3(0.28, -0.10, 0.32), "r": Vector3(0.44, 0.32, 0.38)},
		{"c": Vector3(0.02, -0.22, 0.44), "r": Vector3(0.36, 0.36, 0.28)},
	]
	var stacks := 5
	var slices := 9
	for lb in lobes:
		var cen: Vector3 = lb["c"]
		var rad: Vector3 = lb["r"]
		for i in range(stacks):
			var p0 := float(i) / float(stacks) * PI
			var p1 := float(i + 1) / float(stacks) * PI
			for j in range(slices):
				var a0 := float(j) / float(slices) * TAU
				var a1 := float(j + 1) / float(slices) * TAU
				var v00 := _moss_lobe_pt(cen, rad, p0, a0)
				var v10 := _moss_lobe_pt(cen, rad, p0, a1)
				var v11 := _moss_lobe_pt(cen, rad, p1, a1)
				var v01 := _moss_lobe_pt(cen, rad, p1, a0)
				# Winding horario exterior garantizado en Godot 4 (elimina 100 % los cráteres oscuros invertidos en columnas musgosas · AAA-03)
				var u0 := float(j) / float(slices)
				var u1 := float(j + 1) / float(slices)
				var v_top := 1.0 - float(i) / float(stacks)
				var v_bot := 1.0 - float(i + 1) / float(stacks)
				st.set_color(Color.WHITE)
				st.set_uv(Vector2(u0, v_top)); st.add_vertex(v00)
				st.set_uv(Vector2(u1, v_bot)); st.add_vertex(v11)
				st.set_uv(Vector2(u1, v_top)); st.add_vertex(v10)
				st.set_uv(Vector2(u0, v_top)); st.add_vertex(v00)
				st.set_uv(Vector2(u0, v_bot)); st.add_vertex(v01)
				st.set_uv(Vector2(u1, v_bot)); st.add_vertex(v11)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

func _moss_lobe_pt(cen: Vector3, rad: Vector3, phi: float, th: float) -> Vector3:
	var bump := 1.0 + 0.14 * sin(th * 3.0 + phi * 2.0)
	return Vector3(
		cen.x + sin(phi) * cos(th) * rad.x * bump,
		cen.y + cos(phi) * rad.y * bump,
		cen.z + sin(phi) * sin(th) * rad.z * bump
	)

func set_rowboat_present(present: bool) -> void:
	rowboat_present = present
	if is_instance_valid(rowboat_node):
		rowboat_node.visible = present
	if mat_ocean_water:
		mat_ocean_water.set_shader_parameter("boat_world_pos", rowboat_node.position if (present and is_instance_valid(rowboat_node)) else Vector3(9999.0, 0.0, 9999.0))

func apply_sea_level_y(new_y: float) -> void:
	current_sea_level_y = new_y
	if is_instance_valid(ocean_mesh_node):
		ocean_mesh_node.position.y = new_y
	if is_instance_valid(rowboat_node):
		rowboat_node.position.y = new_y + 0.08
		if mat_ocean_water:
			mat_ocean_water.set_shader_parameter("boat_world_pos", rowboat_node.position if rowboat_present else Vector3(9999.0, 0.0, 9999.0))
	for mat in [mat_basalt_interior, mat_basalt_exterior, mat_basalt_stair_worn, mat_basalt_section_cut, mat_basalt_vault, mat_walkway_basalt]:
		if mat:
			mat.set_shader_parameter("sea_level_y", new_y)

func get_sea_level_y() -> float:
	return current_sea_level_y

func sample_aquatic_floor_height(wx: float, wz: float) -> float:
	var cell := PleamarStruct.world_to_cell(Vector3(wx, 0.0, wz))
	return PleamarStruct.get_floor_height_at_cell(cell.x, cell.y)

func is_in_interior_lagoon(wx: float, wz: float) -> bool:
	var cell := PleamarStruct.world_to_cell(Vector3(wx, 0.0, wz))
	var kind := PleamarStruct.get_cell_kind(cell.x, cell.y)
	return kind in [
		PleamarStruct.CellKind.B1_CHANNEL,
		PleamarStruct.CellKind.TIDAL_WALKWAY,
		PleamarStruct.CellKind.B2_LOWER_POND,
		PleamarStruct.CellKind.B2_UPPER_POND,
	]
