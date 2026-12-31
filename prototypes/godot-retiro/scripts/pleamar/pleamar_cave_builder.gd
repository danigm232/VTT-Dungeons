class_name PleamarCaveBuilder
extends Node3D

## Constructor 3D modular de la Fase 1 de Las Cuevas de Pleamar (Cap. 2 · Stormwreck Isle):
## - Respeto exacto del grid 55x41 (1 casilla = 1,5 m)
## - Paredes escalables de columnas hexagonales de basalto gris oscuro (MultiMeshInstance3D)
## - Exterior: acantilado costero monumental, 3 farallones y 2 escaleras naturales (oeste y sureste)
## - B1 (12 m altura): arco colgante de basalto, canal marino y pasarelas hundidas de 1,5 m a ambos lados
## - B2 (15 m altura): 2 niveles (+3 m al norte), escalera oriental de basalto, estanque superior,
##   cascada animada 3D (RiverWaterfallKit) y estanque inferior
## - B3, B4, B5 y B6 (6 m altura) conectadas por túneles de 4,5 m con arcos, desniveles y rocas canónicas.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const BasaltKit = preload("res://scripts/pleamar/pleamar_basalt_kit.gd")
const WaterfallKit = preload("res://water/river_waterfall_kit.gd")
const MapExitScript = preload("res://scripts/map_exit.gd")
const RowboatModel = preload("res://scripts/rowboat_model.gd")

var current_sea_level_y: float = PleamarStruct.ELEV_TIDE_LOW

var mat_basalt_interior: ShaderMaterial
var mat_basalt_exterior: ShaderMaterial
var mat_basalt_cutaway: ShaderMaterial
var mat_floor_stone: StandardMaterial3D
var mat_floor_damp: StandardMaterial3D
var mat_walkway_basalt: ShaderMaterial
var mat_ocean_water: ShaderMaterial
var mat_pond_water: ShaderMaterial
var mat_waterfall_core: ShaderMaterial
var mat_waterfall_veil: ShaderMaterial

var ocean_mesh_node: MeshInstance3D
var b2_upper_pond_mesh: MeshInstance3D
var b2_lower_pond_mesh: MeshInstance3D
var b2_waterfall_root: Node3D
var cutaway_front_mmi: MultiMeshInstance3D
var full_roof_shell: Node3D
var rowboat_node: Node3D

var _hex_unit_mesh: ArrayMesh
var _rng := RandomNumberGenerator.new()

func build_all() -> void:
	_rng.seed = 20261226
	PleamarStruct.ensure_grid()
	_hex_unit_mesh = BasaltKit.create_hex_column_mesh(0.47, 1.0, 0.08, true)
	_init_materials()

	_build_ocean_and_seabed()
	_build_cavern_floors_and_colliders()
	_build_tidal_walkways_and_stairs()
	_build_b2_two_levels_ponds_and_waterfall()
	_build_hex_basalt_walls_and_portals()
	_build_interior_rocks_and_landmarks()
	_build_exterior_sea_stacks_and_spawns()

func _init_materials() -> void:
	mat_basalt_interior = BasaltKit.make_basalt_material(Color("#394048"), 0.85, current_sea_level_y)
	mat_basalt_exterior = BasaltKit.make_basalt_material(Color("#464e58"), 0.84, current_sea_level_y)
	mat_basalt_exterior.set_shader_parameter("allow_coastal_moss", 0.55)
	mat_basalt_cutaway = BasaltKit.make_basalt_material(Color("#384049"), 0.86, current_sea_level_y)
	mat_basalt_cutaway.set_shader_parameter("cutaway_radius", 4.6)
	mat_walkway_basalt = BasaltKit.make_basalt_material(Color("#4c555f"), 0.80, current_sea_level_y)

	mat_floor_stone = _make_pbr_floor_mat("res://assets/textures/basalt-coastal-albedo-v1.webp", Color("#565d66"), 0.88, 0.22)
	mat_floor_damp = _make_pbr_floor_mat("res://assets/textures/coastal-rock.png", Color("#464e54"), 0.72, 0.24)

	mat_ocean_water = _make_tidal_ocean_shader()
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	mat_pond_water = WaterfallKit.create_river_material(nrm, {
		"flow_speed": 0.65,
		"color_shallow": Vector3(0.09, 0.31, 0.33),
		"color_deep": Vector3(0.03, 0.13, 0.19),
		"foam_intensity": 0.58,
	})
	mat_waterfall_core = WaterfallKit.create_waterfall_material(nrm, {
		"is_outer": false,
		"flow_speed": 1.95,
		"foam_intensity": 0.82,
	})
	mat_waterfall_veil = WaterfallKit.create_waterfall_material(nrm, {
		"is_outer": true,
		"flow_speed": 2.35,
		"foam_intensity": 0.90,
	})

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

func _make_tidal_ocean_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform vec3 shallow_col : source_color = vec3(0.08, 0.32, 0.36);
uniform vec3 deep_col : source_color = vec3(0.025, 0.10, 0.16);
uniform vec3 foam_col : source_color = vec3(0.86, 0.93, 0.95);
uniform float wave_amp = 0.09;
uniform float wave_speed = 1.05;
uniform float spore_sheen : hint_range(0.0, 1.0) = 0.12;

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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = mod(TIME * wave_speed, 125.6637);
	float w1 = sin(wp.x * 0.55 + wp.z * 0.72 - t * 2.1) * 0.6;
	float w2 = cos(wp.x * 1.15 - wp.z * 0.88 + t * 2.8) * 0.4;
	// Atenuar oleaje dentro del túnel B1 para lectura limpia de pasarelas hundidas
	float calm_tunnel = smoothstep(4.0, 18.0, wp.z);
	VERTEX.y += (w1 + w2) * wave_amp * mix(0.32, 1.0, calm_tunnel);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = mod(TIME * wave_speed, 128.0);
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 3.0;
	if (depth_raw > 0.0001) {
		vec4 vd = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
		if (abs(vd.w) > 0.0001) {
			vd.xyz /= vd.w;
			water_depth = max(0.0, VERTEX.z - vd.z);
		}
	}
	float depth_t = clamp(water_depth / 3.8, 0.0, 1.0);
	float n1 = vnoise(v_world_pos.xz * 0.85 + vec2(t * 0.35, -t * 0.45));
	float n2 = vnoise(v_world_pos.xz * 2.10 - vec2(t * 0.55, t * 0.30));
	vec3 nxz = normalize(vec3((n1 - 0.5) * 0.38, 1.0, (n2 - 0.5) * 0.38));
	NORMAL = normalize((VIEW_MATRIX * vec4(nxz, 0.0)).xyz);

	float shore_foam = (1.0 - smoothstep(0.0, 0.62, water_depth)) * smoothstep(0.28, 0.72, n1 * 0.55 + n2 * 0.45);
	float crest_foam = smoothstep(0.76, 0.94, n1 * 0.6 + n2 * 0.4) * 0.32;
	float foam = clamp(shore_foam * 0.92 + crest_foam, 0.0, 0.95);

	vec3 col = mix(shallow_col, deep_col, depth_t);
	// Sutil pátina tornasolada base en la estela de entrada de B1 (se enriquecerá en Fase 2)
	float plume_mask = exp(-pow((v_world_pos.x + 2.0) / 11.5, 2.0)) * smoothstep(2.0, 26.0, v_world_pos.z);
	vec3 irid = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + n1 * 5.2 + v_world_pos.x * 0.35 - t * 0.8);
	col = mix(col, mix(col, irid * 0.52, 0.45), plume_mask * spore_sheen);

	ALBEDO = mix(col, foam_col, foam);
	ROUGHNESS = mix(0.16, 0.78, foam);
	SPECULAR = 0.52;
	METALLIC = 0.04;
	ALPHA = clamp(mix(0.72, 0.95, max(depth_t, foam)), 0.0, 0.97);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

func _build_ocean_and_seabed() -> void:
	var sea_root := Node3D.new()
	sea_root.name = "ExteriorAndTidalSea"
	add_child(sea_root)

	# Lecho marino sólido (-4,50 m) bajo la bahía exterior y el canal central de B1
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

	# Lámina de agua mareal (cubre el océano exterior y penetra por B1; excluye las cámaras secas interiores que están a >= +3.25 m)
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

			var h := PleamarStruct.get_floor_height_at_cell(c, r)
			var g := PleamarStruct.cell_to_grid(c, r)
			var x0 := float(g.x) * tile
			var z0 := float(g.y) * tile
			var x1 := x0 + tile
			var z1 := z0 + tile

			var is_wet_basin := kind in [
				PleamarStruct.CellKind.B2_LOWER_POND,
				PleamarStruct.CellKind.B2_UPPER_POND,
				PleamarStruct.CellKind.B2_WATERFALL,
				PleamarStruct.CellKind.B3_FLOOR,
			]
			var st := st_damp if is_wet_basin else st_dry
			_append_slab_prism(st, x0, x1, z0, z1, h, PleamarStruct.ELEV_SEABED_DEEP)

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

	# Usar dos Trimesh consolidados en vez de 600+ BoxShape individuales -> acelera raycasts y física 6x en MX350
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

func _append_slab_prism(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y_top: float, y_bot: float) -> void:
	var p00 := Vector3(x0, y_top, z0)
	var p10 := Vector3(x1, y_top, z0)
	var p11 := Vector3(x1, y_top, z1)
	var p01 := Vector3(x0, y_top, z1)
	var b00 := Vector3(x0, y_bot, z0)
	var b10 := Vector3(x1, y_bot, z0)
	var b11 := Vector3(x1, y_bot, z1)
	var b01 := Vector3(x0, y_bot, z1)

	# Cara superior
	_st_quad(st, p00, p10, p11, p01, Vector3.UP)
	# Faldones verticales para evitar huecos en desniveles (+3 m terraza B2, estanques y B5/B6)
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

	# 1. Pasarelas hundidas de basalto de 1,5 m (formadas por los extremos superiores de columnas hexagonales)
	var walkway_body := StaticBody3D.new()
	walkway_body.name = "TidalBasaltWalkwaysBody"
	walkway_body.set_meta("climbable_basalt", true)
	tidal_root.add_child(walkway_body)

	var hex_xforms: Array[Transform3D] = []
	var hex_cols: Array[Color] = []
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

			# Racimo de 4 prismas hexagonales por casilla de 1,5 m (cabezas planas escalonadas)
			for sub_z: float in [-0.36, 0.36]:
				for sub_x: float in [-0.36, 0.36]:
					var px: float = cx + sub_x + _rng.randf_range(-0.06, 0.06)
					var pz: float = cz + sub_z + _rng.randf_range(-0.06, 0.06)
					var py_top := top_y + _rng.randf_range(-0.03, 0.03)
					var h := py_top - PleamarStruct.ELEV_SEABED_DEEP
					var r_sc := _rng.randf_range(0.92, 1.12)
					var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc))
					hex_xforms.append(Transform3D(basis, Vector3(px, PleamarStruct.ELEV_SEABED_DEEP, pz)))
					var sh := _rng.randf_range(0.86, 1.12)
					hex_cols.append(Color(sh, sh * 1.01, sh * 1.05, 1.0))

	BasaltKit.spawn_hex_multimesh(walkway_body, "MM_TidalWalkwayHexColumns", _hex_unit_mesh, mat_walkway_basalt, hex_xforms, hex_cols, true)

	# 2. Escalera natural exterior OESTE en el acantilado costero (desciende hasta la pasarela mareal)
	BasaltKit.build_basalt_staircase(
		tidal_root,
		"ExteriorWestCliffStaircase",
		[
			PleamarStruct.cell_to_world(2.2, 22.6, 9.8),
			PleamarStruct.cell_to_world(6.5, 25.0, 6.6),
			PleamarStruct.cell_to_world(10.5, 27.8, 3.5),
			PleamarStruct.cell_to_world(14.0, 30.6, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
		],
		2.15,
		_hex_unit_mesh,
		mat_basalt_exterior,
		_rng
	)

	# 3. Escalera natural exterior SURESTE en el acantilado costero (desciende al borde derecho de B1)
	BasaltKit.build_basalt_staircase(
		tidal_root,
		"ExteriorEastCliffStaircase",
		[
			PleamarStruct.cell_to_world(44.6, 39.2, 8.6),
			PleamarStruct.cell_to_world(40.5, 38.2, 5.8),
			PleamarStruct.cell_to_world(36.8, 37.2, 3.0),
			PleamarStruct.cell_to_world(34.5, 36.5, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
		],
		2.15,
		_hex_unit_mesh,
		mat_basalt_exterior,
		_rng
	)

	# 4. Escalera natural interior B1 -> B2 (conecta ambas pasarelas de B1 con el suelo seco +3,25 m de B2)
	BasaltKit.build_basalt_staircase(
		tidal_root,
		"B1ToB2NorthThresholdStair",
		[
			PleamarStruct.cell_to_world(39.4, 29.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
			PleamarStruct.cell_to_world(41.4, 28.0, PleamarStruct.ELEV_CAVE_MAIN),
		],
		2.0,
		_hex_unit_mesh,
		mat_basalt_interior,
		_rng
	)
	BasaltKit.build_basalt_staircase(
		tidal_root,
		"B1ToB2SouthThresholdStair",
		[
			PleamarStruct.cell_to_world(42.6, 30.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
			PleamarStruct.cell_to_world(42.4, 28.2, PleamarStruct.ELEV_CAVE_MAIN),
		],
		2.0,
		_hex_unit_mesh,
		mat_basalt_interior,
		_rng
	)

func _build_b2_two_levels_ponds_and_waterfall() -> void:
	var b2_root := Node3D.new()
	b2_root.name = "B2MushroomFarmTwoLevels"
	add_child(b2_root)

	# 1. Escalera natural oriental de columnas de basalto en B2 (+3,25 m -> +6,25 m = +3,00 m exactos)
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
		_rng
	)

	# 2. Frente acantilado interior de columnas de basalto (+3 m) bajo la terraza norte de B2
	var cliff_xforms: Array[Transform3D] = []
	var cliff_cols: Array[Color] = []
	for i in range(18):
		var c := lerpf(40.4, 49.4, float(i) / 17.0)
		if c >= 44.0 and c <= 47.2:
			continue # Labio abierto de la cascada
		var r := 19.3 + sin(float(i) * 0.6) * 0.25
		var wp := PleamarStruct.cell_to_world(c, r, PleamarStruct.ELEV_CAVE_MAIN - 0.4)
		var h := (PleamarStruct.ELEV_B2_UPPER - wp.y) + _rng.randf_range(-0.18, 0.08)
		var r_sc := _rng.randf_range(0.88, 1.18)
		cliff_xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc)), wp))
		var sh := _rng.randf_range(0.82, 1.10)
		cliff_cols.append(Color(sh, sh, sh * 1.04, 1.0))
	BasaltKit.spawn_hex_multimesh(b2_root, "MM_B2UpperTerraceCliff", _hex_unit_mesh, mat_basalt_interior, cliff_xforms, cliff_cols, true)

	# 3. Estanque Superior (+6,12 m, alimentado por escorrentía norte)
	b2_upper_pond_mesh = _create_elliptical_water_disc(
		"B2UpperPondWater",
		PleamarStruct.cell_to_world(45.4, 16.4, PleamarStruct.ELEV_B2_UPPER_POND_WATER),
		4.35,
		2.85,
		mat_pond_water
	)
	b2_root.add_child(b2_upper_pond_mesh)

	# 4. Estanque Inferior (+3,10 m, recibe la cascada)
	b2_lower_pond_mesh = _create_elliptical_water_disc(
		"B2LowerPondWater",
		PleamarStruct.cell_to_world(45.2, 23.4, PleamarStruct.ELEV_B2_LOWER_POND_WATER),
		4.85,
		4.15,
		mat_pond_water
	)
	b2_root.add_child(b2_lower_pond_mesh)

	# 5. Cascada animada 3D (salto de 3,02 m del Estanque Superior al Estanque Inferior + escorrentía norte)
	b2_waterfall_root = Node3D.new()
	b2_waterfall_root.name = "B2AnimatedWaterfall"
	b2_root.add_child(b2_waterfall_root)

	var lip_pos := PleamarStruct.cell_to_world(45.5, 18.9, PleamarStruct.ELEV_B2_UPPER_POND_WATER)
	var plunge_pos := PleamarStruct.cell_to_world(45.4, 20.6, PleamarStruct.ELEV_B2_LOWER_POND_WATER)
	var wf_core := MeshInstance3D.new()
	wf_core.name = "WaterfallCoreMesh"
	wf_core.mesh = _create_curved_waterfall_mesh(lip_pos, plunge_pos, 3.85, 0.0)
	wf_core.material_override = mat_waterfall_core
	wf_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b2_waterfall_root.add_child(wf_core)

	var wf_veil := MeshInstance3D.new()
	wf_veil.name = "WaterfallOuterVeilMesh"
	wf_veil.mesh = _create_curved_waterfall_mesh(lip_pos + Vector3(0.0, 0.03, 0.10), plunge_pos + Vector3(0.0, 0.0, 0.18), 4.25, 0.12)
	wf_veil.material_override = mat_waterfall_veil
	wf_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b2_waterfall_root.add_child(wf_veil)

	# Chorro de escorrentía superficial en la pared norte del estanque superior
	var runoff_top := PleamarStruct.cell_to_world(45.4, 13.3, PleamarStruct.ELEV_B2_UPPER + 3.4)
	var runoff_bot := PleamarStruct.cell_to_world(45.4, 14.5, PleamarStruct.ELEV_B2_UPPER_POND_WATER)
	var wf_runoff := MeshInstance3D.new()
	wf_runoff.name = "NorthSurfaceRunoffStream"
	wf_runoff.mesh = _create_curved_waterfall_mesh(runoff_top, runoff_bot, 1.15, 0.04)
	wf_runoff.material_override = mat_waterfall_core
	wf_runoff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b2_waterfall_root.add_child(wf_runoff)

	# Domo de espuma de impacto en la base de la cascada
	var foam_ring := MeshInstance3D.new()
	foam_ring.name = "WaterfallPlungeFoamDome"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.65
	cyl.bottom_radius = 2.45
	cyl.height = 0.26
	cyl.radial_segments = 20
	foam_ring.mesh = cyl
	foam_ring.material_override = mat_waterfall_veil
	foam_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam_ring.position = plunge_pos + Vector3(0.0, 0.06, 0.15)
	b2_waterfall_root.add_child(foam_ring)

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
	# Trayectoria parabólica natural bajo gravedad
	var xz := Vector3(top_c.x, 0.0, top_c.z).lerp(Vector3(bot_c.x, 0.0, bot_c.z), pow(v, 0.72))
	var y := lerpf(top_c.y, bot_c.y, v * v * 0.78 + v * 0.22)
	var curve_out := sin(u * PI) * (0.28 + bow) * sin(v * PI)
	return Vector3(xz.x, y, xz.z) + right * lat + fwd * curve_out

func _build_hex_basalt_walls_and_portals() -> void:
	var walls_root := Node3D.new()
	walls_root.name = "HexagonalBasaltWallsAndVaults"
	add_child(walls_root)

	var wall_body := StaticBody3D.new()
	wall_body.name = "ClimbableBasaltWallsBody"
	wall_body.set_meta("climbable_basalt", true)
	walls_root.add_child(wall_body)

	var back_xforms: Array[Transform3D] = []
	var back_cols: Array[Color] = []
	var cliff_xforms: Array[Transform3D] = []
	var cliff_cols: Array[Color] = []
	var front_cutaway_xforms: Array[Transform3D] = []
	var front_cutaway_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []

	var tile := PleamarStruct.TILE_METERS

	for r in range(PleamarStruct.GRID_ROWS):
		for c in range(PleamarStruct.GRID_COLS):
			if PleamarStruct.get_cell_kind(c, r) != PleamarStruct.CellKind.ROCK_WALL:
				continue

			# Comprobar vecinos abiertos (cámaras, túneles o mar exterior)
			var adj_cave := false
			var adj_north_of_cave := false # Hay cámara al sur (r+1 o r+2) -> esta celda es pared NORTE/TRASERA (altura completa)
			var adj_south_of_cave := false # Hay cámara al norte (r-1) y NO al sur -> esta celda es pared SUR/DELANTERA (cutaway 2.5D)
			var adj_sea := false
			var max_neighbor_ceil := 6.0
			var min_neighbor_floor := PleamarStruct.ELEV_CAVE_MAIN

			for dr in range(-2, 3):
				for dc in range(-2, 3):
					if dc == 0 and dr == 0:
						continue
					var nc := c + dc
					var nr := r + dr
					var nk := PleamarStruct.get_cell_kind(nc, nr)
					if nk == PleamarStruct.CellKind.OPEN_SEA:
						if abs(dc) <= 1 and abs(dr) <= 1:
							adj_sea = true
					elif nk != PleamarStruct.CellKind.ROCK_WALL and nk != PleamarStruct.CellKind.SEA_STACK:
						if abs(dc) <= 1 and abs(dr) <= 1:
							adj_cave = true
							max_neighbor_ceil = maxf(max_neighbor_ceil, PleamarStruct.get_ceiling_height_for_cell(nc, nr))
							min_neighbor_floor = minf(min_neighbor_floor, PleamarStruct.get_floor_height_at_cell(nc, nr))
						if dr > 0 and abs(dc) <= 1:
							adj_north_of_cave = true
						if dr < 0 and abs(dc) <= 1:
							adj_south_of_cave = true

			var g := PleamarStruct.cell_to_grid(c, r)
			var cx := (float(g.x) + 0.5) * tile
			var cz := (float(g.y) + 0.5) * tile

			# Añadir colisionador físico escalable en todas las celdas de muro inmediatamente adyacentes a zonas jugables
			if adj_cave or adj_sea:
				var wcol := CollisionShape3D.new()
				wcol.name = "ClimbWall_%d_%d" % [c, r]
				var wbox := BoxShape3D.new()
				var col_top := min_neighbor_floor + maxf(6.0, max_neighbor_ceil)
				var col_h := col_top - PleamarStruct.ELEV_SEABED_DEEP
				wbox.size = Vector3(tile, col_h, tile)
				wcol.shape = wbox
				wcol.position = Vector3(cx, col_top - col_h * 0.5, cz)
				wall_body.add_child(wcol)

			# Acantilado costero exterior monumental (solo al exterior real de las cavernas; nunca tapando B6)
			var is_coastal_cliff_band := (
				(adj_sea and r >= 23)
				or (r >= 23 and c <= 25 and r <= 35 and not _has_cave_to_north(c, r, 4))
				or (r >= 35 and c >= 33 and not _has_cave_to_north(c, r, 3))
			)
			if is_coastal_cliff_band and not adj_cave:
				var cliff_h := 13.0 + clampf((30.0 - float(r)) * 0.95, 0.0, 16.0) + _rng.randf_range(-1.4, 2.0)
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, cliff_h, 2, cliff_xforms, cliff_cols)
				continue

			# Si hay una cámara o túnel inmediatamente al NORTE (r-1..r-3), este muro queda DELANTE en cámara 2.5D:
			# recortarlo en sección transversal limpia (+0.95..+1.55 m sobre el suelo de esa cámara) para visibilidad táctica 100%,
			# guardando su altura completa (6 m / 12 m / 15 m) en OptionalFullWallEnclosure.
			var north_cave_info := _get_north_cave_floor_and_ceil(c, r, 3)
			var is_b1_outer_mouth_pillar := (r >= 33 and c >= 25 and c <= 34)
			if bool(north_cave_info["found"]) and not is_b1_outer_mouth_pillar:
				var n_floor: float = float(north_cave_info["floor_y"])
				var n_ceil: float = float(north_cave_info["ceil_h"])
				var rim_top := n_floor + _rng.randf_range(0.90, 1.55)
				_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, rim_top, 2, front_cutaway_xforms, front_cutaway_cols)
				if adj_cave:
					_emit_cell_hex_cluster(cx, cz, rim_top - 0.15, n_floor + n_ceil, 2, roof_xforms, roof_cols)
				continue

			if not adj_cave:
				# Masa rocosa profunda entre cámaras sin tapar vistas al norte: zócalo de corte limpio estilo diorama HD-2D
				if _is_near_any_chamber(c, r, 3):
					var mass_top := PleamarStruct.ELEV_CAVE_MAIN + 1.85 + _rng.randf_range(-0.25, 0.30)
					_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, mass_top, 1, front_cutaway_xforms, front_cutaway_cols)
				continue

			# Pared Norte / Este / Oeste de fondo de cámara o túnel: sube a su altura canónica completa (12 m B1, 15 m B2, 6 m B3-B6, 4,5 m túneles)
			var target_top := min_neighbor_floor + maxf(PleamarStruct.CEIL_HEIGHT_TUNNEL, max_neighbor_ceil)
			_emit_cell_hex_cluster(cx, cz, PleamarStruct.ELEV_SEABED_DEEP, target_top + _rng.randf_range(-0.45, 0.65), 2, back_xforms, back_cols)

	# Añadir los 7 arcos colgantes de columnas hexagonales (boca de 12 m de B1 + túneles de 4,5 m)
	for arch in PleamarStruct.PORTAL_ARCHES:
		var fc: Vector2 = arch["from_c"]
		var tc: Vector2 = arch["to_c"]
		var fy: float = float(arch["floor_y"])
		var ch: float = float(arch["clear_h"])
		var ct: float = float(arch["crown_thick"])
		var is_ext := str(arch["id"]) == "Arch_B1_Mouth_12m"
		BasaltKit.append_basalt_portal_arch(
			PleamarStruct.cell_to_world(fc.x, fc.y, fy),
			PleamarStruct.cell_to_world(tc.x, tc.y, fy),
			fy,
			ch,
			ct,
			cliff_xforms if is_ext else back_xforms,
			cliff_cols if is_ext else back_cols,
			_rng
		)

	BasaltKit.spawn_hex_multimesh(walls_root, "MM_ExteriorBasaltCliff", _hex_unit_mesh, mat_basalt_exterior, cliff_xforms, cliff_cols, true)
	BasaltKit.spawn_hex_multimesh(walls_root, "MM_CavernHexBasaltWalls", _hex_unit_mesh, mat_basalt_interior, back_xforms, back_cols, true)
	cutaway_front_mmi = BasaltKit.spawn_hex_multimesh(walls_root, "MM_ForegroundCutawayBasaltRim", _hex_unit_mesh, mat_basalt_cutaway, front_cutaway_xforms, front_cutaway_cols, true)

	full_roof_shell = Node3D.new()
	full_roof_shell.name = "OptionalFullWallEnclosure"
	full_roof_shell.visible = false
	walls_root.add_child(full_roof_shell)
	BasaltKit.spawn_hex_multimesh(full_roof_shell, "MM_SouthFullHeightWalls", _hex_unit_mesh, mat_basalt_interior, roof_xforms, roof_cols, true)

func _has_cave_to_north(c: int, r: int, max_rows_north: int) -> bool:
	for dr in range(1, max_rows_north + 1):
		var nk := PleamarStruct.get_cell_kind(c, r - dr)
		if nk not in [PleamarStruct.CellKind.ROCK_WALL, PleamarStruct.CellKind.OPEN_SEA, PleamarStruct.CellKind.SEA_STACK, PleamarStruct.CellKind.CLIFF_STAIR_W, PleamarStruct.CellKind.CLIFF_STAIR_E]:
			return true
	return false

func _get_north_cave_floor_and_ceil(c: int, r: int, max_rows_north: int) -> Dictionary:
	for dr in range(1, max_rows_north + 1):
		for dc in [0, -1, 1]:
			if dr > 2 and dc != 0:
				continue
			var nc: int = c + dc
			var nr: int = r - dr
			var nk := PleamarStruct.get_cell_kind(nc, nr)
			if nk not in [
				PleamarStruct.CellKind.ROCK_WALL,
				PleamarStruct.CellKind.OPEN_SEA,
				PleamarStruct.CellKind.SEA_STACK,
				PleamarStruct.CellKind.CLIFF_STAIR_W,
				PleamarStruct.CellKind.CLIFF_STAIR_E,
			]:
				return {
					"found": true,
					"floor_y": PleamarStruct.get_floor_height_at_cell(nc, nr),
					"ceil_h": maxf(4.5, PleamarStruct.get_ceiling_height_for_cell(nc, nr)),
				}
	return {"found": false, "floor_y": PleamarStruct.ELEV_CAVE_MAIN, "ceil_h": 6.0}

func _is_near_any_chamber(c: int, r: int, radius: int) -> bool:
	for dr in range(-radius, radius + 1):
		for dc in range(-radius, radius + 1):
			var nk := PleamarStruct.get_cell_kind(c + dc, r + dr)
			if nk not in [PleamarStruct.CellKind.ROCK_WALL, PleamarStruct.CellKind.OPEN_SEA, PleamarStruct.CellKind.SEA_STACK]:
				return true
	return false

func _emit_cell_hex_cluster(cx: float, cz: float, y_base: float, y_top: float, subdiv: int, xforms: Array[Transform3D], cols: Array[Color]) -> void:
	if y_top <= y_base + 0.25:
		return
	if subdiv <= 1:
		var h := y_top - y_base
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(1.95, h, 1.95))
		xforms.append(Transform3D(basis, Vector3(cx, y_base, cz)))
		var sh := _rng.randf_range(0.74, 0.96)
		cols.append(Color(sh, sh, sh * 1.04, 1.0))
		return

	for sz: float in [-0.37, 0.37]:
		for sx: float in [-0.37, 0.37]:
			var step_var := _rng.randf_range(-0.65, 0.45)
			var top_i := maxf(y_base + 0.8, y_top + step_var)
			var h := top_i - y_base
			var r_sc := _rng.randf_range(0.94, 1.18)
			var px: float = cx + sx + _rng.randf_range(-0.08, 0.08)
			var pz: float = cz + sz + _rng.randf_range(-0.08, 0.08)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc))
			xforms.append(Transform3D(basis, Vector3(px, y_base, pz)))
			var sh := _rng.randf_range(0.78, 1.12)
			cols.append(Color(sh * 0.96, sh * 0.98, sh * 1.04, 1.0))

func _build_interior_rocks_and_landmarks() -> void:
	var rocks_root := Node3D.new()
	rocks_root.name = "InteriorBasaltRocksAndLandmarks"
	add_child(rocks_root)

	var rock_body := StaticBody3D.new()
	rock_body.name = "InteriorRocksBody"
	rocks_root.add_child(rock_body)

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []

	# 1. Afloramientos rocosos y grieta occidental de B6 (fieles al mapa adjunto)
	for rk in PleamarStruct.B6_ROCK_CLUSTERS:
		var wp := PleamarStruct.cell_to_world(float(rk["col"]), float(rk["row"]), PleamarStruct.ELEV_CAVE_MAIN)
		var rx := float(rk["rx"]) * PleamarStruct.TILE_METERS * 0.55
		var rz := float(rk["rz"]) * PleamarStruct.TILE_METERS * 0.55
		var h := float(rk["h"])

		var col := CollisionShape3D.new()
		col.name = str(rk["id"]) + "_Col"
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(0.55, (rx + rz) * 0.45)
		cyl.height = h
		col.shape = cyl
		col.position = wp + Vector3(0.0, h * 0.5, 0.0)
		rock_body.add_child(col)

		for k in range(7):
			var ang := float(k) / 7.0 * TAU + _rng.randf_range(-0.2, 0.2)
			var dist := 0.0 if k == 0 else _rng.randf_range(0.35, 0.82)
			var px := wp.x + cos(ang) * rx * dist
			var pz := wp.z + sin(ang) * rz * dist
			var kh := h * (1.0 if k == 0 else _rng.randf_range(0.48, 0.88))
			var sc := _rng.randf_range(0.85, 1.25)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, kh + 0.5, sc)), Vector3(px, wp.y - 0.5, pz)))
			var sh := _rng.randf_range(0.80, 1.08)
			cols.append(Color(sh, sh * 0.98, sh * 1.02, 1.0))

	# 2. Los 6 zócalos circulares de B4 (bases para los 6 cúmulos gigantes de hongos de Fase 2)
	for idx in range(PleamarStruct.B4_CIRCLE_ALCOVES.size()):
		var ac := PleamarStruct.B4_CIRCLE_ALCOVES[idx]
		var wp := PleamarStruct.cell_to_world(ac.x, ac.y, PleamarStruct.ELEV_CAVE_MAIN)
		for k in range(4):
			var ang := float(k) * (TAU / 4.0) + float(idx) * 0.5
			var px := wp.x + cos(ang) * 0.45
			var pz := wp.z + sin(ang) * 0.45
			var kh := _rng.randf_range(0.42, 0.78)
			xforms.append(Transform3D(Basis(Vector3.UP, ang).scaled(Vector3(1.05, kh + 0.4, 1.05)), Vector3(px, wp.y - 0.4, pz)))
			cols.append(Color(0.86, 0.94, 0.92, 1.0))

	# 3. Marcadores espaciales discretos de cámaras B1-B6 (útiles para revisión de blockout en Fase 1 y anclas de Fase 2-4)
	var anchors := Node3D.new()
	anchors.name = "ChamberAnchors"
	rocks_root.add_child(anchors)
	var anchor_defs := {
		"Anchor_B1_EntranceTunnel": PleamarStruct.cell_to_world(34.5, 32.5, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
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

	BasaltKit.spawn_hex_multimesh(rocks_root, "MM_InteriorRockClusters", _hex_unit_mesh, mat_basalt_interior, xforms, cols, true)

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
			var ang := float(k) / 18.0 * TAU + _rng.randf_range(-0.15, 0.15)
			var radial := 0.0 if k == 0 else sqrt(float(k) / 18.0)
			var px := wp.x + cos(ang) * rx * radial
			var pz := wp.z + sin(ang) * rz * radial
			var top_y := lerpf(h_peak, 0.35, radial * 0.85) + _rng.randf_range(-0.35, 0.35)
			var col_h := top_y - PleamarStruct.ELEV_SEABED_DEEP
			var r_sc := _rng.randf_range(1.05, 1.45)
			xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, col_h, r_sc)), Vector3(px, PleamarStruct.ELEV_SEABED_DEEP, pz)))
			var sh := _rng.randf_range(0.82, 1.12)
			cols.append(Color(sh, sh * 1.02, sh * 1.04, 1.0))

	BasaltKit.spawn_hex_multimesh(ext_root, "MM_ExteriorSeaStacks", _hex_unit_mesh, mat_basalt_exterior, xforms, cols, true)

	# Bote de remos exterior para acceso marítimo en Pleamar/Bajamar
	rowboat_node = Node3D.new()
	rowboat_node.name = "PleamarApproachRowboat"
	var mat_wood_hull := _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#8a6a4a"), 0.84, 0.45)
	var mat_wood_inner := _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#a27e59"), 0.82, 0.45)
	var mat_wood_trim := _make_pbr_floor_mat("res://assets/textures/oak-v4.webp", Color("#644a32"), 0.86, 0.45)
	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color("#3a4046")
	mat_iron.roughness = 0.52
	mat_iron.metallic = 0.72
	RowboatModel.populate(rowboat_node, mat_wood_hull, mat_wood_inner, mat_wood_trim, mat_iron)
	var boat_pos := PleamarStruct.cell_to_world(24.5, 38.0, current_sea_level_y + 0.08)
	rowboat_node.position = boat_pos
	rowboat_node.rotation.y = deg_to_rad(-28.0)
	ext_root.add_child(rowboat_node)

	# Marcadores de llegada (Spawns) y Salidas bidireccionales compatibles al 100% con test_map_exits.gd y godot-table
	_add_spawn(ext_root, "from_pleamar_low", PleamarStruct.cell_to_world(35.2, 36.6, 1.45), "w")
	_add_spawn(ext_root, "from_pleamar_high", PleamarStruct.cell_to_world(3.2, 23.2, 9.15), "se")
	_add_spawn(ext_root, "from_pleamar_sea", PleamarStruct.cell_to_world(26.2, 34.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.05), "ne")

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
		PleamarStruct.cell_to_world(43.8, 39.0, 8.25)
	)
	_add_return_exit(
		ext_root,
		"Exit_Back_Pleamar_High",
		"back-pleamar-high",
		"Subir por el Acantilado al Retiro",
		"El Retiro — Senda Alta",
		"res://scenes/main.tscn",
		"from_pleamar_high",
		"se",
		"trail",
		PleamarStruct.cell_to_world(2.4, 22.8, 9.65)
	)
	var mt := get_node_or_null("/root/MapTransition")
	if mt and mt.has_method("get_rowboat_location") and str(mt.call("get_rowboat_location")) == "pleamar_b1":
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
	pos: Vector3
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
	ex.position = pos
	parent.add_child(ex)

# ==============================================================================
# INTERFAZ ACUÁTICA Y DE MAREA PARA PLAYERTOKEN Y TIDECONTROLLER
# ==============================================================================

func apply_sea_level_y(new_y: float) -> void:
	current_sea_level_y = new_y
	if is_instance_valid(ocean_mesh_node):
		ocean_mesh_node.position.y = new_y
	if is_instance_valid(rowboat_node):
		rowboat_node.position.y = new_y + 0.08
	for mat in [mat_basalt_interior, mat_basalt_exterior, mat_basalt_cutaway, mat_walkway_basalt]:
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
