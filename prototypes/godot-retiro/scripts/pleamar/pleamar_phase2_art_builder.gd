class_name PleamarPhase2ArtBuilder
extends Node3D

## Dirección de Arte Técnica AAA HD-2D / Underdark (Baldur's Gate 3 + Octopath Traveler)
## para Las Cuevas de Pleamar (FASE 2.5 · Godot 4.7.2 Forward+ · GeForce MX350):
## - B1: Hongos bioluminiscentes pequeños creciendo directamente en ambas paredes laterales del túnel + luces de bajo radio
##       que tiñen el basalto húmedo + bruma húmeda azul-verdosa.
## - B2: Bosque fúngico con jerarquía extrema de escalas (filamentos hasta setas tamaño árbol de ~4 m), tallos fibrosos,
##       sombreros oscuros orgánicos con láminas SSS brillantes, hongos marchitos con manchas negras entremezclados,
##       hongos rojizos de sombrero de corazón y bruma húmeda en cascada y estanques.
## - B3: Suelo poblado con montículos húmedos de compost, troncos fúngicos podridos y restos orgánicos; Nido de Estirges
##       bulboso, gelatinoso, translúcido y húmedo (ámbar sucio/carnoso/verdoso, CERO lava) adherido al muro SW y subiendo al techo.
## - B4: 6 cúmulos gigantes verde/cian dispuestos en círculo completo visible, humedad/charcos centrales, hongos secundarios,
##       esporas flotantes y ligera neblina sulfúrica en el túnel oeste anticipando B6.
## - B5: Cristales incrustados físicamente en zócalos/geodas de basalto con facetas especulares y luz rasante; Colmenilla Rubí
##       tamaño barril con pliegues cerebrales humanos proyectando luz roja cálida hacia el centro del santuario.
## - B6: CERO hongos. Humo sulfúrico orgánico FBM en capas (sin círculos planos), gran cristal naranja incrustado taponando
##       la grieta de la pared oeste con luz naranja titilante y SOMBRAS LARGAS dinámicas (Dual-Paraboloid), más manchas y
##       rastros de hollín en paredes y suelo conectando los cristales morados con la grieta oeste.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const ArtKit = preload("res://scripts/pleamar/pleamar_art_kit.gd")
const BasaltKit = preload("res://scripts/pleamar/pleamar_basalt_kit.gd")

var room_art_groups: Dictionary = {}   # room_id -> Node3D
var room_light_groups: Dictionary = {} # room_id -> Node3D

var b6_sulfur_smoke_group: Node3D
var b6_orange_crystal_node: Node3D
var b6_orange_light: OmniLight3D
var b6_orange_crystal_mat: ShaderMaterial
var b5_ruby_morel_node: Node3D
var b3_stirge_nest_node: Node3D
var b4_circle_cluster_nodes: Array[Node3D] = []

var _mesh_mush_broad: ArrayMesh
var _mesh_mush_bell: ArrayMesh
var _mesh_mush_shelf: ArrayMesh
var _mesh_mush_bulb: ArrayMesh
var _mesh_mush_morel: ArrayMesh
var _mesh_mush_heart: ArrayMesh
var _mesh_crystal: ArrayMesh
var _mesh_rock_socket: ArrayMesh
var _mesh_compost_mound: ArrayMesh
var _mesh_nest: ArrayMesh

var _mat_mush_glow: ShaderMaterial
var _mat_mush_withered: ShaderMaterial
var _mat_mush_morel: ShaderMaterial
var _mat_crystal_b5: ShaderMaterial
var _mat_crystal_purple: ShaderMaterial
var _mat_rock_socket: ShaderMaterial
var _mat_compost_mound: Material
var _mat_nest: ShaderMaterial
var _mat_soot: ShaderMaterial

var _rng := RandomNumberGenerator.new()
var _flicker_time: float = 0.0

func build_all() -> void:
	_rng.seed = 202612275
	PleamarStruct.ensure_grid()

	_mesh_mush_broad = ArtKit.create_mushroom_mesh("broad")
	_mesh_mush_bell = ArtKit.create_mushroom_mesh("tall_bell")
	_mesh_mush_shelf = ArtKit.create_mushroom_mesh("wall_shelf")
	_mesh_mush_bulb = ArtKit.create_mushroom_mesh("cluster_bulb")
	_mesh_mush_morel = ArtKit.create_cerebral_ruby_morel_mesh()
	_mesh_mush_heart = ArtKit.create_mushroom_mesh("heartcap")
	_mesh_crystal = ArtKit.create_crystal_prism_mesh()
	_mesh_rock_socket = ArtKit.create_crystal_rock_socket_mesh()
	_mesh_compost_mound = ArtKit.create_compost_mound_mesh()
	_mesh_nest = ArtKit.create_wall_climbing_stirge_nest_mesh()

	# Emisión calibrada (0.84) para conservar cutícula superior oscura aterciopelada y láminas SSS brillantes sin aspecto neón (AAA-02 / AAA-06)
	_mat_mush_glow = ArtKit.make_glowing_mushroom_material(0.84, false)
	_mat_mush_withered = ArtKit.make_withered_mushroom_material()
	_mat_mush_morel = ArtKit.make_cerebral_ruby_morel_material(1.24)
	_mat_crystal_b5 = ArtKit.make_crystal_material(1.22, 0.0)
	_mat_crystal_purple = ArtKit.make_crystal_material(1.12, 0.42)
	# Emisión calibrada para preservar facetas naranja-fuego intensas bajo ACES Filmic sin quemar a amarillo plano
	b6_orange_crystal_mat = ArtKit.make_crystal_material(1.28, 2.6)
	_mat_rock_socket = BasaltKit.make_basalt_material(Color("#3b4654"), 0.78, 0.0, false, false)
	# Compost orgánico terroso húmedo con shader mundial (100 % inmune a tangentes invertidas -> elimina manchas #000 en B3 y base Rubí B5 · AAA-04)
	var compost_sh := Shader.new()
	compost_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
uniform sampler2D earth_tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_wp;
varying vec3 v_wn;
varying vec4 v_col;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (v_wn.y < -0.15) {
		NORMAL = -NORMAL;
		v_wn = -v_wn;
	}
	v_col = COLOR;
}
void fragment() {
	vec3 tex = texture(earth_tex, v_wp.xz * 0.65 + vec2(v_wp.y * 0.35, -v_wp.y * 0.25)).rgb;
	float lum = dot(tex, vec3(0.30, 0.59, 0.11));
	vec3 base = mix(vec3(0.16, 0.13, 0.08), vec3(0.24, 0.26, 0.13), smoothstep(0.25, 0.85, v_wn.y));
	ALBEDO = base * v_col.rgb * mix(0.65, 1.45, lum);
	ROUGHNESS = 0.86;
	SPECULAR = 0.22;
}
"""
	var compost_mat := ShaderMaterial.new()
	compost_mat.shader = compost_sh
	var c_alb := load("res://assets/textures/earth.webp") as Texture2D
	if not c_alb:
		c_alb = load("res://assets/textures/a1-cliff-rugged-v8.jpg") as Texture2D
	if c_alb:
		compost_mat.set_shader_parameter("earth_tex", c_alb)
	_mat_compost_mound = compost_mat
	_mat_nest = ArtKit.make_stirge_nest_material()
	_mat_soot = ArtKit.make_soot_trail_material()

	for rid: String in PleamarStruct.ROOM_IDS:
		var ag := Node3D.new()
		ag.name = "Phase2Art_" + rid.to_upper()
		add_child(ag)
		room_art_groups[rid] = ag

		var lg := Node3D.new()
		lg.name = "Phase2Lights_" + rid.to_upper()
		add_child(lg)
		room_light_groups[rid] = lg

	_build_b1_iridescent_entrance_art()
	_build_b2_fungal_forest_and_mist()
	_build_b3_rotting_larder_and_stirge_nest()
	_build_b4_bioluminescent_circle()
	_build_b5_sanctuary_crystals_and_ruby_morel()
	_build_b6_sulfur_crystals_soot_and_flicker()

func _process(delta: float) -> void:
	_flicker_time += delta
	# Titileo vivo de brasas volcánicas en el gran cristal naranja de B6 (proyecta sombras largas dinámicas!)
	if is_instance_valid(b6_orange_light):
		var flick := 1.0 + 0.24 * sin(_flicker_time * 6.2) + 0.15 * sin(_flicker_time * 14.1 + 0.9) + 0.09 * cos(_flicker_time * 23.5)
		b6_orange_light.light_energy = 4.35 * flick
		b6_orange_light.omni_range = 23.5 + 1.6 * sin(_flicker_time * 4.3)
		b6_orange_light.position.y = PleamarStruct.ELEV_B6_WEST_VENT + 1.85 + 0.07 * sin(_flicker_time * 7.5)

func apply_revealed_rooms(revealed_rooms: Array[String]) -> void:
	var show_b1 := revealed_rooms.is_empty() or revealed_rooms.has("b1") or revealed_rooms.has("b2")
	for rid: String in PleamarStruct.ROOM_IDS:
		var is_open := revealed_rooms.has(rid)
		var vis := show_b1 if rid == "b1" else is_open
		var lg := room_light_groups.get(rid, null) as Node3D
		if is_instance_valid(lg):
			lg.visible = vis
		var ag := room_art_groups.get(rid, null) as Node3D
		if is_instance_valid(ag):
			ag.visible = vis
			ag.process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED

# ==============================================================================
# B1 · HONGOS EN PAREDES LATERALES + BRUMA AZUL-VERDOSA + LUZ RASANTE EN BASALTO
# ==============================================================================

var b1_shelf_centers := PackedVector3Array()

func _build_b1_iridescent_entrance_art() -> void:
	var art_root: Node3D = room_art_groups["b1"]
	var light_root: Node3D = room_light_groups["b1"]

	# Luces puntuales de bajo/medio radio que tiñen el basalto húmedo de ambas paredes del túnel B1
	_add_omni(light_root, "B1_Light_CyanWall", PleamarStruct.cell_to_world(31.2, 32.8, 2.8), 11.5, 2.25, Color(0.14, 0.90, 0.88))
	_add_omni(light_root, "B1_Light_VioletWall", PleamarStruct.cell_to_world(36.4, 34.4, 2.9), 11.5, 2.15, Color(0.64, 0.32, 0.98))
	_add_omni(light_root, "B1_Light_MagentaDeep", PleamarStruct.cell_to_world(40.2, 30.2, 3.4), 12.0, 2.05, Color(0.90, 0.28, 0.72))
	_add_omni(light_root, "B1_Light_MouthEmerald", PleamarStruct.cell_to_world(28.8, 34.4, 2.4), 10.5, 1.75, Color(0.18, 0.92, 0.68))

	var b1_palette: Array[Color] = [
		Color(0.16, 0.94, 0.90),
		Color(0.68, 0.34, 1.00),
		Color(0.94, 0.32, 0.74),
		Color(0.24, 0.96, 0.66),
	]

	# 1. Ramilletes de pequeños hongos bioluminiscentes en bordes húmedos de pasarelas
	var xf: Array[Transform3D] = []
	var col: Array[Color] = []
	var b1_walk_spots: Array[Vector2] = [
		Vector2(27.8, 34.2), Vector2(29.8, 33.1), Vector2(31.8, 31.9), Vector2(33.8, 30.8),
		Vector2(35.8, 29.6), Vector2(37.8, 28.5), Vector2(39.4, 27.8),
		Vector2(35.4, 36.6), Vector2(37.4, 35.4), Vector2(39.6, 33.9), Vector2(41.8, 32.4),
		Vector2(43.4, 30.8),
	]
	for sp in b1_walk_spots:
		var base_p := PleamarStruct.cell_to_world(sp.x, sp.y, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.03)
		var c_base: Color = b1_palette[_rng.randi() % b1_palette.size()]
		for _k in range(5):
			var off := Vector3(_rng.randf_range(-0.48, 0.48), _rng.randf_range(0.0, 0.22), _rng.randf_range(-0.48, 0.48))
			var sc := _rng.randf_range(0.22, 0.58)
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.14, 0.14)).scaled(Vector3(sc, sc * _rng.randf_range(0.95, 1.35), sc))
			xf.append(Transform3D(b, base_p + off))
			col.append(c_base)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B1_CoastalGlowMushrooms", _mesh_mush_bell, _mat_mush_glow, xf, col, false)

	# 2. Hongos de repisa y campana creciendo DIRECTAMENTE anclados en las paredes laterales de basalto del túnel B1 (cero setas flotantes · AAA-05)
	var wall_xf: Array[Transform3D] = []
	var wall_col: Array[Color] = []
	# Pared noroeste (ceñida firmemente a la roca en altura controlada -> cero setas flotantes y conserva respuesta a ondas del pulpo · AAA-05)
	var nw_wall_line: Array[Vector2] = [
		Vector2(27.3, 33.2), Vector2(29.0, 32.1), Vector2(30.8, 31.0), Vector2(32.6, 29.9),
		Vector2(34.4, 28.8), Vector2(36.2, 27.7), Vector2(37.9, 26.8),
	]
	for wp2 in nw_wall_line:
		var anchor := PleamarStruct.cell_to_world(wp2.x, wp2.y, 0.0)
		var c_w: Color = b1_palette[_rng.randi() % b1_palette.size()]
		for _m in range(6):
			var max_h := 2.45 if wp2.x < 28.0 else 3.85
			var h_y := _rng.randf_range(1.05, max_h)
			var jitter := Vector3(_rng.randf_range(-0.10, 0.10), h_y, _rng.randf_range(-0.10, 0.10))
			var sc := _rng.randf_range(0.32, 0.72)
			var yaw := deg_to_rad(-32.0 + _rng.randf_range(-16.0, 16.0))
			var b := Basis(Vector3.UP, yaw).rotated(Vector3.FORWARD, _rng.randf_range(-0.12, 0.08)).scaled(Vector3(sc, sc, sc))
			wall_xf.append(Transform3D(b, anchor + jitter))
			wall_col.append(c_w)

	var se_wall_line: Array[Vector2] = [
		Vector2(35.6, 37.3), Vector2(37.4, 36.1), Vector2(39.2, 34.8),
		Vector2(41.0, 33.5), Vector2(42.8, 32.1), Vector2(44.3, 30.6),
	]
	for wp2 in se_wall_line:
		var anchor := PleamarStruct.cell_to_world(wp2.x, wp2.y, 0.0)
		var c_e: Color = b1_palette[_rng.randi() % b1_palette.size()]
		for _m in range(5):
			var h_y := _rng.randf_range(1.05, 3.85)
			var jitter := Vector3(_rng.randf_range(-0.10, 0.10), h_y, _rng.randf_range(-0.10, 0.10))
			var sc := _rng.randf_range(0.30, 0.68)
			var yaw := deg_to_rad(148.0 + _rng.randf_range(-18.0, 18.0))
			var b := Basis(Vector3.UP, yaw).rotated(Vector3.FORWARD, _rng.randf_range(-0.12, 0.08)).scaled(Vector3(sc, sc, sc))
			wall_xf.append(Transform3D(b, anchor + jitter))
			wall_col.append(c_e)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B1_LateralWallShelfMushrooms", _mesh_mush_shelf, _mat_mush_glow, wall_xf, wall_col, false)
	# Conservar posiciones de simulación para las ondas, sin releer el búfer de GPU.
	b1_shelf_centers.clear()
	for pose in wall_xf:
		b1_shelf_centers.append(art_root.to_global(pose.origin))

	# Bruma húmeda azul-verdosa baja sobre el canal B1 + esporas suaves
	_add_mist_sheet(
		art_root,
		"B1HumidMistSheet",
		PleamarStruct.cell_to_world(35.5, 32.8, 1.35),
		Vector2(18.0, 12.0),
		Color(0.14, 0.48, 0.54, 1.0),
		Color(0.06, 0.22, 0.30, 1.0),
		0.18,
		0.22,
		deg_to_rad(-31.0)
	)

	var p_b1 := _create_particles(
		"B1SporeDriftParticles",
		PleamarStruct.cell_to_world(34.5, 33.2, 2.6),
		Vector3(8.5, 2.4, 5.5),
		26,
		5.4,
		0.11,
		0.22,
		Vector3(-0.32, 0.14, 0.20),
		Color(0.36, 0.96, 0.92, 0.82),
		Color(0.72, 0.34, 0.96, 0.35),
		true,
		0.68
	)
	art_root.add_child(p_b1)

# ==============================================================================
# B2 · BOSQUE FÚNGICO MULTIESCALA, MARCHITOS ENTREMEZCLADOS Y BRUMA DE CASCADA
# ==============================================================================

func _build_b2_fungal_forest_and_mist() -> void:
	var art_root: Node3D = room_art_groups["b2"]
	var light_root: Node3D = room_light_groups["b2"]

	# Luces consolidadas (5 fuentes estratégicas con alto contraste HD-2D y menor solape de pixel-shader en MX350 · AAA-08)
	_add_omni(light_root, "B2_Light_LowerPondCyan", PleamarStruct.cell_to_world(45.0, 22.8, 5.2), 16.0, 2.05, Color(0.16, 0.86, 0.94))
	_add_omni(light_root, "B2_Light_UpperTerraceGlow", PleamarStruct.cell_to_world(45.4, 15.8, 8.4), 15.5, 2.00, Color(0.28, 0.76, 0.96))
	_add_omni(light_root, "B2_Light_WestGroveBounce", PleamarStruct.cell_to_world(41.4, 22.8, 4.4), 9.2, 2.20, Color(0.70, 0.30, 0.98))
	_add_omni(light_root, "B2_Light_EastAmberBounce", PleamarStruct.cell_to_world(48.4, 24.0, 4.5), 9.2, 2.15, Color(0.98, 0.50, 0.22))
	_add_omni(light_root, "B2_Light_UpperWestBounce", PleamarStruct.cell_to_world(42.4, 15.2, 7.4), 8.6, 2.00, Color(0.92, 0.34, 0.70))

	var healthy_broad_xf: Array[Transform3D] = []
	var healthy_broad_col: Array[Color] = []
	var healthy_bell_xf: Array[Transform3D] = []
	var healthy_bell_col: Array[Color] = []
	var withered_xf: Array[Transform3D] = []
	var withered_col: Array[Color] = []

	var healthy_palette: Array[Color] = [
		Color(0.14, 0.92, 0.86), # Turquesa profundo
		Color(0.22, 0.94, 0.58), # Esmeralda
		Color(0.74, 0.30, 0.98), # Amatista
		Color(0.98, 0.48, 0.20), # Ámbar-coral
		Color(0.94, 0.30, 0.68), # Magenta fúngico
		Color(0.28, 0.64, 1.00), # Zafiro
	]

	# Focos de plaga suavizados con radio gradual para ENTREMEZCLAR orgánicamente hongos marchitos entre los sanos
	var blight_foci: Array[Vector2] = [
		Vector2(40.4, 24.2),
		Vector2(42.4, 26.0),
		Vector2(42.6, 17.4),
		Vector2(48.0, 15.2),
		Vector2(47.8, 24.6),
	]

	var placed_giants: Array[Vector2] = []
	for r in range(12, 29):
		for c in range(38, 53):
			var kind := PleamarStruct.get_cell_kind(c, r)
			if kind not in [PleamarStruct.CellKind.B2_LOWER_FLOOR, PleamarStruct.CellKind.B2_UPPER_FLOOR]:
				continue
			var near_tunnel_b3 := (c <= 40 and r >= 24 and r <= 26)
			var near_b1_landing := (r >= 27 and c >= 40 and c <= 44)
			var near_east_stair := (c >= 49 and r >= 18 and r <= 26)
			if near_tunnel_b3 or near_b1_landing or near_east_stair:
				continue

			var floor_y := PleamarStruct.get_floor_height_at_cell(c, r)
			var cell_p := Vector2(float(c) + 0.5, float(r) + 0.5)

			var blight_prob := 0.08
			for bf in blight_foci:
				var d_bf := cell_p.distance_to(bf)
				if d_bf < 3.2:
					blight_prob = maxf(blight_prob, lerpf(0.76, 0.14, d_bf / 3.2))

			var near_wall := false
			var near_pond := false
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					var nk := PleamarStruct.get_cell_kind(c + dc, r + dr)
					if nk == PleamarStruct.CellKind.ROCK_WALL:
						near_wall = true
					elif nk in [PleamarStruct.CellKind.B2_LOWER_POND, PleamarStruct.CellKind.B2_UPPER_POND]:
						near_pond = true

			var near_edge := near_wall or near_pond
			var wp := PleamarStruct.cell_to_world(float(c), float(r), floor_y)

			# Setas gigantes esparcidas con holgura espacial (>= 1,85 m en planta baja, >= 2,35 m en terraza norte · d3b0895b)
			var is_upper_b2 := (r <= 18)
			var min_giant_gap := 2.35 if is_upper_b2 else 1.85
			if near_edge and _rng.randf() < (0.56 if is_upper_b2 else 0.64):
				var off := Vector3(_rng.randf_range(-0.46, 0.46), 0.0, _rng.randf_range(-0.46, 0.46))
				var cand_xz := Vector2(wp.x + off.x, wp.z + off.z)
				var too_close := false
				for pg in placed_giants:
					if pg.distance_to(cand_xz) < min_giant_gap:
						too_close = true
						break
				if not too_close:
					placed_giants.append(cand_xz)
					var spawn_withered_main := _rng.randf() < (blight_prob * 0.68)
					if spawn_withered_main:
						var sc_w := _rng.randf_range(0.72, 1.45)
						var rot_w := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.20, 0.20))
						withered_xf.append(Transform3D(rot_w.scaled(Vector3(sc_w, sc_w * _rng.randf_range(0.82, 1.15), sc_w)), wp + off))
						withered_col.append(Color(0.74, 0.68, 0.56))
					else:
						var hcol: Color = healthy_palette[_rng.randi() % healthy_palette.size()]
						var is_south_rim := (r >= 25)
						var sc_g := _rng.randf_range(0.72, 1.22) if is_south_rim else (_rng.randf_range(1.10, 1.82) if is_upper_b2 else (_rng.randf_range(1.25, 2.25) if near_wall else _rng.randf_range(0.85, 1.50)))
						var h_mult := _rng.randf_range(0.85, 1.12) if is_south_rim else _rng.randf_range(1.00, 1.32)
						var tilt := _rng.randf_range(-0.14, 0.14)
						var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, tilt).scaled(Vector3(sc_g, sc_g * h_mult, sc_g))
						healthy_broad_xf.append(Transform3D(b, wp + off))
						healthy_broad_col.append(hcol)

			# Sotobosque más aireado y esparcido (menos acumulación, mejor legibilidad de B2 · d3b0895b)
			var sub_count := (2 if _rng.randf() < 0.45 else 1) if near_edge else (1 if _rng.randf() < 0.30 else 0)
			for _m in range(sub_count):
				var off2 := Vector3(_rng.randf_range(-0.72, 0.72), 0.0, _rng.randf_range(-0.72, 0.72))
				if _rng.randf() < blight_prob:
					var sc_wm := _rng.randf_range(0.32, 0.85)
					var b_wm := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.22, 0.22)).scaled(Vector3(sc_wm, sc_wm * _rng.randf_range(0.78, 1.10), sc_wm))
					withered_xf.append(Transform3D(b_wm, wp + off2))
					withered_col.append(Color(0.70, 0.65, 0.52))
				else:
					var hcol2: Color = healthy_palette[_rng.randi() % healthy_palette.size()]
					var sc_s := _rng.randf_range(0.18, 0.42) if (_m % 2 == 0) else _rng.randf_range(0.42, 0.80)
					var b2 := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.FORWARD, _rng.randf_range(-0.14, 0.14)).scaled(Vector3(sc_s, sc_s * _rng.randf_range(1.0, 1.52), sc_s))
					healthy_bell_xf.append(Transform3D(b2, wp + off2))
					healthy_bell_col.append(hcol2)

	BasaltKit.spawn_hex_multimesh(art_root, "MM_B2_HealthyGiantMushrooms", _mesh_mush_broad, _mat_mush_glow, healthy_broad_xf, healthy_broad_col, false)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B2_HealthyFilaments", _mesh_mush_bell, _mat_mush_glow, healthy_bell_xf, healthy_bell_col, false)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B2_WitheredSpottedMushrooms", _mesh_mush_broad, _mat_mush_withered, withered_xf, withered_col, false)

	# 3 Hongos rojizos con sombrero de corazón + brotes secundarios rojizos sutiles (canon B2 -> Fase 3)
	var heart_spots: Array[Dictionary] = [
		{"name": "Prop_B2_Heartcap_1", "c": 42.4, "r": 21.6, "y": PleamarStruct.ELEV_CAVE_MAIN},
		{"name": "Prop_B2_Heartcap_2", "c": 48.2, "r": 25.4, "y": PleamarStruct.ELEV_CAVE_MAIN},
		{"name": "Prop_B2_Heartcap_3", "c": 42.8, "r": 14.8, "y": PleamarStruct.ELEV_B2_UPPER},
	]
	for hs in heart_spots:
		_spawn_named_mushroom_cluster(
			art_root,
			str(hs["name"]),
			PleamarStruct.cell_to_world(float(hs["c"]), float(hs["r"]), float(hs["y"])),
			_mesh_mush_heart,
			_mat_mush_glow,
			Color(0.96, 0.18, 0.26),
			0.96,
			5
		)

	# 3 Hongos violetas: anclas con pequeños brotes laterales de camuflaje; el sprite canónico animado `sw-violet-fungus` (1,40 m) ocupa el centro sin solapamiento
	var violet_spots: Array[Dictionary] = [
		{"name": "Prop_B2_VioletFungus_1", "c": 40.6, "r": 20.6, "y": PleamarStruct.ELEV_CAVE_MAIN},
		{"name": "Prop_B2_VioletFungus_2", "c": 47.8, "r": 21.4, "y": PleamarStruct.ELEV_CAVE_MAIN},
		{"name": "Prop_B2_VioletFungus_3", "c": 47.6, "r": 14.2, "y": PleamarStruct.ELEV_B2_UPPER},
	]
	for vs in violet_spots:
		var v_anchor := Node3D.new()
		v_anchor.name = str(vs["name"])
		v_anchor.position = PleamarStruct.cell_to_world(float(vs["c"]), float(vs["r"]), float(vs["y"]))
		v_anchor.set_meta("pleamar_interactable_slot", true)
		art_root.add_child(v_anchor)
		var base_bud_xf: Array[Transform3D] = []
		var base_bud_col: Array[Color] = []
		for side in [-1.0, 1.0]:
			var off_b := Vector3(side * 0.46, 0.0, 0.22 * -side)
			var sc_b := 0.28 + (0.06 if side > 0.0 else 0.0)
			base_bud_xf.append(Transform3D(Basis(Vector3.UP, side * 1.1).scaled(Vector3(sc_b, sc_b * 1.15, sc_b)), off_b))
			base_bud_col.append(Color(0.56, 0.22, 0.94))
		BasaltKit.spawn_hex_multimesh(v_anchor, "VioletFungusSideBuds", _mesh_mush_bell, _mat_mush_glow, base_bud_xf, base_bud_col, false)

	# Bruma húmeda azul-verdosa sobre estanques + partículas orgánicas de vapor de cascada + esporas suaves
	_add_mist_sheet(
		art_root,
		"B2HumidMistSheet",
		PleamarStruct.cell_to_world(45.2, 22.6, PleamarStruct.ELEV_CAVE_MAIN + 0.55),
		Vector2(16.5, 13.5),
		Color(0.16, 0.54, 0.62, 1.0),
		Color(0.06, 0.22, 0.30, 1.0),
		0.19,
		0.24
	)

	var mist := _create_organic_smoke_particles(
		"B2WaterfallMistParticles",
		PleamarStruct.cell_to_world(45.4, 20.5, PleamarStruct.ELEV_B2_LOWER_POND_WATER + 0.55),
		Vector3(2.4, 0.85, 1.3),
		34,
		2.6,
		1.15,
		2.25,
		Vector3(0.0, 0.58, 0.46),
		Color(0.76, 0.96, 1.0, 0.46),
		Color(0.28, 0.68, 0.82, 0.14),
		0.38
	)
	art_root.add_child(mist)

	var b2_spores := _create_particles(
		"B2BioluminescentSpores",
		PleamarStruct.cell_to_world(44.8, 20.8, PleamarStruct.ELEV_CAVE_MAIN + 2.8),
		Vector3(8.2, 3.6, 8.6),
		32,
		6.2,
		0.10,
		0.22,
		Vector3(0.06, 0.20, -0.04),
		Color(0.32, 0.98, 0.86, 0.85),
		Color(0.74, 0.40, 0.98, 0.35),
		true,
		0.68
	)
	art_root.add_child(b2_spores)

# ==============================================================================
# B3 · DESPENSA POBLADA DE COMPOST/RESTOS Y NIDO DE ESTIRGES TRANSLÚCIDO EN PARED
# ==============================================================================

func _build_b3_rotting_larder_and_stirge_nest() -> void:
	var art_root: Node3D = room_art_groups["b3"]
	var light_root: Node3D = room_light_groups["b3"]

	# Iluminación cenagosa húmeda con rebote ambiental suave (levanta sombras negras #000 conservando atmósfera sombría · AAA-04)
	_add_omni(light_root, "B3_Light_DimLarder", PleamarStruct.cell_to_world(28.4, 23.8, 5.6), 15.5, 1.48, Color(0.56, 0.65, 0.52))
	_add_omni(light_root, "B3_Light_NorthTunnelSeep", PleamarStruct.cell_to_world(29.2, 19.6, 4.6), 9.2, 1.15, Color(0.24, 0.72, 0.66))
	_add_omni(light_root, "B3_Light_CompostBounce", PleamarStruct.cell_to_world(27.8, 26.6, 5.3), 10.8, 0.78, Color(0.46, 0.52, 0.38))

	# 1. Montículos húmedos de abono/compost distribuidos por toda la cámara B3 (elimina el vacío central · 06_b3)
	var mound_xf: Array[Transform3D] = []
	var mound_col: Array[Color] = []
	var mound_spots: Array[Vector2] = [
		Vector2(24.6, 22.8), Vector2(26.2, 21.0), Vector2(28.0, 20.6), Vector2(30.8, 21.2),
		Vector2(32.2, 23.0), Vector2(32.0, 26.4), Vector2(29.8, 27.4), Vector2(27.0, 27.4),
		Vector2(26.4, 24.8), Vector2(30.4, 24.4), Vector2(25.2, 25.6),
	]
	for ms in mound_spots:
		var wp := PleamarStruct.cell_to_world(ms.x, ms.y, PleamarStruct.ELEV_CAVE_MAIN - 0.03)
		var sc_x := _rng.randf_range(0.85, 1.65)
		var sc_z := _rng.randf_range(0.80, 1.55)
		var sc_y := _rng.randf_range(0.65, 1.35)
		var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc_x, sc_y, sc_z))
		mound_xf.append(Transform3D(b, wp))
		var sh := _rng.randf_range(0.75, 1.15)
		mound_col.append(Color(sh, sh * 1.04, sh * 0.88, 1.0))
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B3_CompostMounds", _mesh_compost_mound, _mat_compost_mound, mound_xf, mound_col, false)

	# 2. Vegetación podrida densa, troncos fúngicos caídos y sombreros descompuestos sobre los montículos
	var rot_xf: Array[Transform3D] = []
	var rot_col: Array[Color] = []
	for ms in mound_spots:
		var wp := PleamarStruct.cell_to_world(ms.x, ms.y, PleamarStruct.ELEV_CAVE_MAIN + 0.02)
		for k in range(4):
			var off := Vector3(_rng.randf_range(-0.85, 0.85), _rng.randf_range(-0.04, 0.08), _rng.randf_range(-0.85, 0.85))
			var sc := _rng.randf_range(0.36, 0.92)
			# Algunos troncos fúngicos tumbados horizontalmente como restos orgánicos talados para abono micónido
			var pitch_fall := _rng.randf_range(1.15, 1.48) if (k == 0) else _rng.randf_range(-0.35, 0.35)
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, pitch_fall).scaled(Vector3(sc * 1.15, sc * _rng.randf_range(0.65, 1.15), sc))
			rot_xf.append(Transform3D(b, wp + off))
			rot_col.append(Color(_rng.randf_range(0.46, 0.66), _rng.randf_range(0.44, 0.60), _rng.randf_range(0.30, 0.44)))
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B3_RottingVegetation", _mesh_mush_broad, _mat_mush_withered, rot_xf, rot_col, false)

	# 3. Nido de Estirges en el muro Norte NW junto al paso B3->B4 (8ea868b8): masa bulbosa gelatinosa adherida al basalto
	var nest_pos := PleamarStruct.cell_to_world(24.95, 20.55, PleamarStruct.ELEV_CAVE_MAIN)
	b3_stirge_nest_node = Node3D.new()
	b3_stirge_nest_node.name = "Prop_B3_StirgeNest"
	b3_stirge_nest_node.position = nest_pos
	art_root.add_child(b3_stirge_nest_node)

	var nest_mi := MeshInstance3D.new()
	nest_mi.name = "StirgeNestGelatinousMesh"
	nest_mi.mesh = _mesh_nest
	nest_mi.material_override = _mat_nest
	nest_mi.scale = Vector3(0.86, 0.86, 0.86)
	b3_stirge_nest_node.add_child(nest_mi)

	# 3b. Zona de muros Norte (flancos NW y NE visibles desde B3 junto al paso B3->B4 · 8ea868b8)
	var roost_zone := Node3D.new()
	roost_zone.name = "B3_StirgeWallRoostZone"
	roost_zone.set_meta("stirge_roost_zone", true)
	art_root.add_child(roost_zone)

	var roost_rock_mesh := BasaltKit.create_sea_worn_mesh()
	var roost_rock_mat := BasaltKit.make_basalt_material(Color("#54606a"), 0.88, PleamarStruct.ELEV_TIDE_LOW, false, false)
	var ledge_xf: Array[Transform3D] = []
	var ledge_col: Array[Color] = []
	var ledge_defs: Array[Dictionary] = [
		# Salientes macizos de basalto emergiendo directamente del muro norte NW (izquierda del paso a B4 · VA-07)
		{"c": 25.15, "r": 19.35, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.18, "sc": Vector3(1.55, 1.48, 1.65), "ry": 0.22},
		{"c": 26.45, "r": 18.95, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.52, "sc": Vector3(1.62, 1.54, 1.68), "ry": -0.10},
		# Salientes macizos de basalto emergiendo del muro norte NE (derecha del paso a B4)
		{"c": 31.30, "r": 19.35, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.38, "sc": Vector3(1.58, 1.52, 1.65), "ry": 0.14},
		{"c": 32.65, "r": 20.45, "y": PleamarStruct.ELEV_CAVE_MAIN + 1.98, "sc": Vector3(1.52, 1.45, 1.60), "ry": -0.28},
	]
	for ld in ledge_defs:
		var lp := PleamarStruct.cell_to_world(float(ld["c"]), float(ld["r"]), float(ld["y"]))
		var lb := Basis(Vector3.UP, float(ld["ry"])).scaled(ld["sc"] as Vector3)
		ledge_xf.append(Transform3D(lb, lp))
		ledge_col.append(Color(0.72, 0.76, 0.76, 1.0))
	BasaltKit.spawn_hex_multimesh(roost_zone, "MM_B3_StirgeRoostLedges", roost_rock_mesh, roost_rock_mat, ledge_xf, ledge_col, false)

	# Suavizar el corte recto del umbral norte entre el suelo podrido de B3 y el pasillo hacia B4 (VA-04 / VA-07)
	var thresh_xf: Array[Transform3D] = []
	var thresh_col: Array[Color] = []
	for ti in range(10):
		var tc := lerpf(27.4, 31.0, float(ti) / 9.0) + _rng.randf_range(-0.18, 0.18)
		var tr := 19.85 + _rng.randf_range(-0.35, 0.45)
		var twp := PleamarStruct.cell_to_world(tc, tr, PleamarStruct.ELEV_CAVE_MAIN - 0.04)
		var tsc := Vector3(_rng.randf_range(0.45, 0.88), _rng.randf_range(0.08, 0.18), _rng.randf_range(0.42, 0.82))
		thresh_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(tsc), twp))
		var tsh := _rng.randf_range(0.68, 0.92)
		thresh_col.append(Color(tsh * 0.94, tsh * 0.98, tsh * 0.78, 1.0))
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B3_ThresholdDebris", _mesh_compost_mound, _mat_compost_mound, thresh_xf, thresh_col, false)

	# Filamentos y lóbulos viscosos colgando de ambos flancos norte visibles junto al túnel a B4
	var web_xf: Array[Transform3D] = []
	var web_col: Array[Color] = []
	var web_spots: Array[Dictionary] = [
		{"c": 25.45, "r": 20.65, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.35, "sc": Vector3(0.30, 0.42, 0.30)},
		{"c": 26.50, "r": 20.18, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.70, "sc": Vector3(0.32, 0.44, 0.32)},
		{"c": 31.15, "r": 20.72, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.55, "sc": Vector3(0.32, 0.44, 0.32)},
		{"c": 32.25, "r": 21.70, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.08, "sc": Vector3(0.30, 0.40, 0.30)},
	]
	for ws in web_spots:
		var wp_s := PleamarStruct.cell_to_world(float(ws["c"]), float(ws["r"]), float(ws["y"]))
		var wb := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, PI).scaled(ws["sc"] as Vector3)
		web_xf.append(Transform3D(wb, wp_s))
		web_col.append(Color(0.72, 0.74, 0.54, 1.0))
	BasaltKit.spawn_hex_multimesh(roost_zone, "MM_B3_StirgeRoostSacs", _mesh_nest, _mat_nest, web_xf, web_col, false)

	# 6 marcadores exactos de posadero en los muros norte de B3 (3 NW + 3 NE siempre visibles desde B3!)
	var roost_anchors: Array[Dictionary] = [
		{"c": 25.45, "r": 20.75, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.62, "mode": "hanging"},
		{"c": 26.55, "r": 20.22, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.98, "mode": "hanging"},
		{"c": 31.15, "r": 20.80, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.86, "mode": "hanging"},
		{"c": 26.00, "r": 20.52, "y": PleamarStruct.ELEV_CAVE_MAIN + 1.82, "mode": "wall_cling"},
		{"c": 32.10, "r": 21.65, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.38, "mode": "wall_cling"},
		{"c": 32.55, "r": 22.30, "y": PleamarStruct.ELEV_CAVE_MAIN + 1.78, "mode": "wall_cling"},
	]
	for idx_ra in range(roost_anchors.size()):
		var ra := roost_anchors[idx_ra]
		var mk := Marker3D.new()
		mk.name = "StirgeRoostAnchor_%d" % (idx_ra + 1)
		mk.position = PleamarStruct.cell_to_world(float(ra["c"]), float(ra["r"]), float(ra["y"]))
		mk.set_meta("roost_mode", str(ra["mode"]))
		roost_zone.add_child(mk)

	# Luz rasante húmeda pálida verdosa-ámbar perfilando ambos flancos norte y las 6 estirges ocultas
	_add_omni(light_root, "B3_Light_StirgeNestGlow", nest_pos + Vector3(1.05, 2.35, 1.45), 8.2, 1.45, Color(0.72, 0.78, 0.58))
	_add_omni(light_root, "B3_Light_RoostCreviceRim", PleamarStruct.cell_to_world(30.6, 22.6, PleamarStruct.ELEV_CAVE_MAIN + 2.85), 8.5, 1.65, Color(0.74, 0.82, 0.66))

	_add_mist_sheet(
		art_root,
		"B3BogMistSheet",
		PleamarStruct.cell_to_world(28.2, 24.4, PleamarStruct.ELEV_CAVE_MAIN + 0.35),
		Vector2(12.5, 10.5),
		Color(0.20, 0.28, 0.18, 1.0),
		Color(0.08, 0.12, 0.09, 1.0),
		0.18,
		0.16
	)

	var nest_miasma := _create_organic_smoke_particles(
		"B3StirgeNestVapor",
		nest_pos + Vector3(0.0, 1.4, 0.0),
		Vector3(1.0, 1.2, 1.0),
		14,
		3.8,
		0.75,
		1.45,
		Vector3(0.08, 0.22, -0.06),
		Color(0.46, 0.50, 0.30, 0.32),
		Color(0.18, 0.22, 0.14, 0.10),
		0.26
	)
	art_root.add_child(nest_miasma)

# ==============================================================================
# B4 · 6 CÚMULOS GIGANTES EN CÍRCULO COMPLETO + NEBLINA SULFÚRICA ANTICIPANDO B6
# ==============================================================================

func _build_b4_bioluminescent_circle() -> void:
	var art_root: Node3D = room_art_groups["b4"]
	var light_root: Node3D = room_light_groups["b4"]
	b4_circle_cluster_nodes.clear()

	# Luz central cálida de esporas a baja altura para reflejarse nítidamente en los charcos húmedos del centro
	_add_omni(light_root, "B4_Light_CenterWarmSpore", PleamarStruct.cell_to_world(29.2, 11.5, PleamarStruct.ELEV_CAVE_MAIN + 1.85), 10.5, 1.85, Color(0.94, 0.38, 0.22))

	var b4_greens: Array[Color] = [
		Color(0.10, 0.96, 0.78),
		Color(0.14, 0.92, 0.94),
		Color(0.20, 0.96, 0.56),
		Color(0.12, 0.96, 0.72),
		Color(0.16, 0.90, 0.96),
		Color(0.18, 0.96, 0.62),
	]

	var sec_xf: Array[Transform3D] = []
	var sec_col: Array[Color] = []

	for idx in range(PleamarStruct.B4_CIRCLE_ALCOVES.size()):
		var ac := PleamarStruct.B4_CIRCLE_ALCOVES[idx]
		var wp := PleamarStruct.cell_to_world(ac.x, ac.y, PleamarStruct.ELEV_CAVE_MAIN + 0.14)
		var c_node := Node3D.new()
		c_node.name = "Prop_B4_CircleCluster_%d" % (idx + 1)
		c_node.position = wp
		art_root.add_child(c_node)
		b4_circle_cluster_nodes.append(c_node)

		var xf: Array[Transform3D] = []
		var cols: Array[Color] = []
		var main_col: Color = b4_greens[idx % b4_greens.size()]
		# 7 hongos gigantes escalonados por cúmulo con tallos fibrosos y sombreros orgánicos oscuros arriba / láminas brillantes abajo
		for k in range(7):
			var ang := float(k) / 6.0 * TAU + float(idx) * 0.65
			var rad := 0.0 if k == 0 else _rng.randf_range(0.58, 1.18)
			var sc := 1.78 if k == 0 else _rng.randf_range(0.82, 1.34)
			var h_sc := sc * (1.42 if k == 0 else _rng.randf_range(0.95, 1.28))
			var pos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			var b := Basis(Vector3.UP, ang).rotated(Vector3.RIGHT, 0.0 if k == 0 else 0.16).scaled(Vector3(sc, h_sc, sc))
			xf.append(Transform3D(b, pos))
			cols.append(main_col.lerp(Color(0.08, 0.84, 0.76), _rng.randf_range(0.0, 0.42)))

		BasaltKit.spawn_hex_multimesh(c_node, "MM_B4_ClusterCaps_%d" % (idx + 1), _mesh_mush_broad, _mat_mush_glow, xf, cols, false)

		# Luz puntual en cada uno de los 6 cúmulos tiñendo el basalto húmedo periférico y los charcos centrales (AAA-06)
		_add_omni(light_root, "B4_Light_Ring_%d" % (idx + 1), wp + Vector3(0.0, 1.85, 0.0), 10.2, 1.72, main_col)

		# Pequeños hongos secundarios brotando hacia el anillo húmedo del suelo para romper el vacío
		for _s in range(6):
			var s_ang := _rng.randf_range(0.0, TAU)
			var s_rad := _rng.randf_range(1.25, 2.55)
			var s_pos := Vector3(wp.x + cos(s_ang) * s_rad, PleamarStruct.ELEV_CAVE_MAIN, wp.z + sin(s_ang) * s_rad)
			var s_sc := _rng.randf_range(0.18, 0.46)
			var sb := Basis(Vector3.UP, s_ang).rotated(Vector3.RIGHT, _rng.randf_range(-0.12, 0.16)).scaled(Vector3(s_sc, s_sc * _rng.randf_range(1.0, 1.5), s_sc))
			sec_xf.append(Transform3D(sb, s_pos))
			sec_col.append(main_col)

	# Brotes secundarios sutiles en grietas húmedas del suelo de B4 (sin bloquear el paso táctico)
	var floor_scatter: Array[Vector2] = [
		Vector2(27.8, 10.2), Vector2(30.6, 10.0), Vector2(31.4, 12.6),
		Vector2(29.0, 13.6), Vector2(27.2, 12.8), Vector2(28.8, 9.4),
	]
	for fs in floor_scatter:
		var fwp := PleamarStruct.cell_to_world(fs.x, fs.y, PleamarStruct.ELEV_CAVE_MAIN)
		for _k in range(3):
			var off := Vector3(_rng.randf_range(-0.5, 0.5), 0.0, _rng.randf_range(-0.5, 0.5))
			var sc := _rng.randf_range(0.14, 0.32)
			sec_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * 1.25, sc)), fwp + off))
			sec_col.append(Color(0.20, 0.94, 0.80))
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B4_SecondaryFloorMushrooms", _mesh_mush_bell, _mat_mush_glow, sec_xf, sec_col, false)

	# Bruma húmeda azul-verdosa en la base del círculo + ligera neblina sulfúrica filtrándose desde el túnel oeste (anticipa B6!)
	_add_mist_sheet(
		art_root,
		"B4HumidCircleMist",
		PleamarStruct.cell_to_world(29.2, 11.6, PleamarStruct.ELEV_CAVE_MAIN + 0.32),
		Vector2(13.5, 11.0),
		Color(0.12, 0.52, 0.50, 1.0),
		Color(0.05, 0.22, 0.26, 1.0),
		0.17,
		0.20
	)
	_add_mist_sheet(
		art_root,
		"B4WestSulfurForeshadowMist",
		PleamarStruct.cell_to_world(23.6, 10.6, PleamarStruct.ELEV_CAVE_MAIN + 0.52),
		Vector2(7.5, 5.4),
		Color(0.56, 0.44, 0.20, 1.0),
		Color(0.24, 0.19, 0.10, 1.0),
		0.26,
		0.30
	)
	var b4_sulfur_wisp := _create_organic_smoke_particles(
		"B4WestSulfurWispParticles",
		PleamarStruct.cell_to_world(23.2, 10.6, PleamarStruct.ELEV_CAVE_MAIN + 0.85),
		Vector3(2.4, 0.65, 1.8),
		14,
		5.2,
		1.4,
		2.6,
		Vector3(0.26, 0.05, 0.04),
		Color(0.58, 0.46, 0.20, 0.28),
		Color(0.24, 0.20, 0.12, 0.08),
		0.24
	)
	art_root.add_child(b4_sulfur_wisp)

	var b4_spores := _create_particles(
		"B4SporeRingParticles",
		PleamarStruct.cell_to_world(29.2, 11.6, PleamarStruct.ELEV_CAVE_MAIN + 2.0),
		Vector3(6.5, 2.0, 5.2),
		28,
		5.4,
		0.10,
		0.20,
		Vector3(0.0, 0.22, 0.0),
		Color(0.22, 0.98, 0.82, 0.88),
		Color(0.92, 0.42, 0.24, 0.34),
		true,
		0.70
	)
	art_root.add_child(b4_spores)

# ==============================================================================
# B5 · CRISTALES INCRUSTADOS EN ZÓCALOS ROCOSOS Y COLMENILLA RUBÍ CEREBRAL
# ==============================================================================

func _build_b5_sanctuary_crystals_and_ruby_morel() -> void:
	var art_root: Node3D = room_art_groups["b5"]
	var light_root: Node3D = room_light_groups["b5"]

	# 1. Hongos bioluminiscentes del santuario (con corona oscura y láminas brillantes)
	var m_xf: Array[Transform3D] = []
	var m_col: Array[Color] = []
	var b5_m_palette: Array[Color] = [
		Color(0.72, 0.28, 0.98),
		Color(0.28, 0.62, 1.00),
		Color(0.18, 0.92, 0.86),
		Color(0.92, 0.30, 0.76),
	]
	var b5_m_spots: Array[Vector2] = [
		Vector2(35.8, 3.4), Vector2(37.4, 2.8), Vector2(39.2, 2.6),
		Vector2(41.6, 3.1), Vector2(42.3, 5.3), Vector2(39.6, 6.1),
		Vector2(36.8, 6.0), Vector2(35.2, 4.7),
	]
	for sp in b5_m_spots:
		var wp := PleamarStruct.cell_to_world(sp.x, sp.y, PleamarStruct.ELEV_B5_SANCTUARY)
		var mc: Color = b5_m_palette[_rng.randi() % b5_m_palette.size()]
		for _k in range(4):
			var off := Vector3(_rng.randf_range(-0.52, 0.52), 0.0, _rng.randf_range(-0.52, 0.52))
			var sc := _rng.randf_range(0.32, 0.96)
			var b := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, _rng.randf_range(-0.14, 0.14)).scaled(Vector3(sc, sc * _rng.randf_range(1.0, 1.35), sc))
			m_xf.append(Transform3D(b, wp + off))
			m_col.append(mc)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B5_SanctuaryMushrooms", _mesh_mush_bell, _mat_mush_glow, m_xf, m_col, false)

	# 2. Cristales de las paredes INCRUSTADOS firmemente en contrafuertes continuos desde el suelo (cero sensación de flotar · d6c442a4)
	var c_xf: Array[Transform3D] = []
	var c_col: Array[Color] = []
	var sock_xf: Array[Transform3D] = []
	var sock_col: Array[Color] = []
	var buttress_xf: Array[Transform3D] = []
	var buttress_col: Array[Color] = []
	var b5_c_palette: Array[Color] = [
		Color(0.86, 0.22, 0.98), # Amatista
		Color(0.20, 0.86, 0.98), # Cian glaciar
		Color(0.42, 0.44, 1.00), # Zafiro
		Color(0.96, 0.36, 0.72), # Cuarzo rosa
		Color(0.26, 0.94, 0.72), # Aguamarina
	]
	# Coordenadas retrasadas hacia el muro de basalto y con alturas escalonadas ancladas físicamente en vetas rocosas continuas hasta el suelo
	var b5_wall_anchors: Array[Dictionary] = [
		{"c": 34.45, "r": 3.05, "h": 0.92, "dir": Vector3(0.68, 0.18, 0.70)},
		{"c": 35.95, "r": 2.05, "h": 1.38, "dir": Vector3(0.28, 0.16, 0.94)},
		{"c": 37.90, "r": 1.78, "h": 1.12, "dir": Vector3(0.02, 0.18, 0.98)},
		{"c": 40.05, "r": 1.88, "h": 1.56, "dir": Vector3(-0.18, 0.15, 0.96)},
		{"c": 42.35, "r": 2.55, "h": 1.24, "dir": Vector3(-0.62, 0.16, 0.76)},
		{"c": 43.30, "r": 4.05, "h": 1.42, "dir": Vector3(-0.92, 0.16, 0.18)},
		{"c": 42.85, "r": 5.55, "h": 0.86, "dir": Vector3(-0.86, 0.20, -0.26)},
	]
	var buttress_mesh := BasaltKit.create_hex_column_mesh(0.48, 1.0, 0.08, true)
	for idx_w in range(b5_wall_anchors.size()):
		var wa := b5_wall_anchors[idx_w]
		var h_m: float = float(wa["h"])
		var out_dir: Vector3 = (wa["dir"] as Vector3).normalized()
		var floor_p := PleamarStruct.cell_to_world(float(wa["c"]), float(wa["r"]), PleamarStruct.ELEV_B5_SANCTUARY - 0.12)
		var base_p := floor_p + Vector3(0.0, h_m + 0.12, 0.0)
		var cc: Color = b5_c_palette[idx_w % b5_c_palette.size()]

		# Contrafuerte rocoso continuo desde el suelo hasta por encima del encastre (elimina 100 % el hueco/efecto flotante · d6c442a4)
		var back_p := Vector3(floor_p.x - out_dir.x * 0.26, floor_p.y, floor_p.z - out_dir.z * 0.26)
		var total_col_h := h_m + 1.25
		buttress_xf.append(Transform3D(Basis(Vector3.UP, float(idx_w) * 1.15).scaled(Vector3(1.55, total_col_h, 1.55)), back_p))
		buttress_col.append(Color(0.84, 0.88, 0.96, 1.0))
		# Saliente escalonado secundario abrazando la base del cristal desde el suelo
		var step_p := Vector3(floor_p.x - out_dir.x * 0.04, floor_p.y, floor_p.z - out_dir.z * 0.04)
		buttress_xf.append(Transform3D(Basis(Vector3.UP, float(idx_w) * 2.1 + 0.5).scaled(Vector3(1.18, h_m + 0.32, 1.18)), step_p))
		buttress_col.append(Color(0.78, 0.84, 0.92, 1.0))

		# Geoda / corona rocosa de basalto envolviendo firmemente las raíces del cristal contra el contrafuerte (AAA-07)
		var sy_ax := out_dir
		var sx_ax := sy_ax.cross(Vector3.UP)
		if sx_ax.length_squared() < 0.01:
			sx_ax = sy_ax.cross(Vector3.RIGHT)
		sx_ax = sx_ax.normalized()
		var sz_ax := sx_ax.cross(sy_ax).normalized()
		var sock_basis := Basis(sx_ax, sy_ax, sz_ax).scaled(Vector3(1.32, 1.05, 1.32))
		sock_xf.append(Transform3D(sock_basis, base_p - out_dir * 0.22))
		sock_col.append(Color(0.88, 0.92, 0.98, 1.0))

		for k in range(7):
			var spread := 0.08 if k == 0 else 0.44
			var j_dir := (out_dir + Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(-0.10, 0.46), _rng.randf_range(-spread, spread))).normalized()
			var y_ax := j_dir
			var x_ax := y_ax.cross(Vector3.UP)
			if x_ax.length_squared() < 0.01:
				x_ax = y_ax.cross(Vector3.RIGHT)
			x_ax = x_ax.normalized()
			var z_ax := x_ax.cross(y_ax).normalized()
			var sc := _rng.randf_range(0.86, 1.28) if k < 2 else _rng.randf_range(0.46, 0.86)
			var b := Basis(x_ax, y_ax, z_ax).scaled(Vector3(sc * 0.62, sc * 1.48, sc * 0.62))
			var root_off := sx_ax * _rng.randf_range(-0.28, 0.28) + sz_ax * _rng.randf_range(-0.28, 0.28) - out_dir * 0.12
			c_xf.append(Transform3D(b, base_p + root_off))
			c_col.append(cc)

		# Pequeña veta cristalina brotando directamente del pie de la roca en el suelo para cohesión natural
		for gk in range(2):
			var g_dir := (out_dir * 0.45 + Vector3(_rng.randf_range(-0.3, 0.3), 0.92, _rng.randf_range(-0.3, 0.3))).normalized()
			var gx := g_dir.cross(Vector3.RIGHT).normalized()
			if gx.length_squared() < 0.01:
				gx = Vector3.FORWARD
			var gz := gx.cross(g_dir).normalized()
			var gsc := _rng.randf_range(0.32, 0.56)
			c_xf.append(Transform3D(Basis(gx, g_dir, gz).scaled(Vector3(gsc * 0.65, gsc * 1.35, gsc * 0.65)), floor_p + out_dir * (0.28 + float(gk) * 0.22) + Vector3(0.0, 0.06, 0.0)))
			c_col.append(cc)

		# Luces puntuales de bajo radio junto a los zócalos de la pared para iluminar el encastre de basalto húmedo
		if idx_w % 2 == 0:
			_add_omni(light_root, "B5_Light_WallSocket_%d" % idx_w, base_p + out_dir * 0.85, 6.2, 1.35, cc)

	BasaltKit.spawn_hex_multimesh(art_root, "MM_B5_CrystalWallButtresses", buttress_mesh, _mat_rock_socket, buttress_xf, buttress_col, true)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B5_CrystalRockSockets", _mesh_rock_socket, _mat_rock_socket, sock_xf, sock_col, true)
	BasaltKit.spawn_hex_multimesh(art_root, "MM_B5_WallCrystals", _mesh_crystal, _mat_crystal_b5, c_xf, c_col, false)

	_add_omni(light_root, "B5_Light_SanctuaryViolet", PleamarStruct.cell_to_world(37.4, 4.3, PleamarStruct.ELEV_B5_SANCTUARY + 2.6), 11.5, 1.45, Color(0.56, 0.34, 0.94))
	# Luz suave frontal-sur para evitar siluetas negras en Auranta, Sinensa y los héroes al mirar desde el sur
	_add_omni(light_root, "B5_Light_SanctuaryFill", PleamarStruct.cell_to_world(37.6, 6.2, PleamarStruct.ELEV_B5_SANCTUARY + 2.3), 10.5, 0.95, Color(0.76, 0.78, 0.94))

	# 3. COLMENILLA RUBÍ: tamaño barril (~1,4 m alto x ~1,06 m ancho) con pliegues cerebrales, proyectando luz roja cálida hacia el centro
	var ruby_pos := PleamarStruct.cell_to_world(40.7, 4.6, PleamarStruct.ELEV_B5_SANCTUARY)
	b5_ruby_morel_node = Node3D.new()
	b5_ruby_morel_node.name = "Prop_B5_RubyMorel"
	b5_ruby_morel_node.position = ruby_pos
	art_root.add_child(b5_ruby_morel_node)

	var ruby_mm := MultiMesh.new()
	ruby_mm.transform_format = MultiMesh.TRANSFORM_3D
	ruby_mm.use_colors = true
	ruby_mm.mesh = _mesh_mush_morel
	ruby_mm.instance_count = 1
	ruby_mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(-25.0)).scaled(Vector3(1.04, 1.02, 1.04)), Vector3.ZERO))
	ruby_mm.set_instance_color(0, Color(1.0, 0.14, 0.16))
	var ruby_mmi := MultiMeshInstance3D.new()
	ruby_mmi.name = "RubyMorelGlowingCap"
	ruby_mmi.multimesh = ruby_mm
	ruby_mmi.material_override = _mat_mush_morel
	b5_ruby_morel_node.add_child(ruby_mmi)

	# Zócalo micelial orgánico abrazando el tallo plegado de la Colmenilla Rubí (AAA-07)
	var mycel_mi := MeshInstance3D.new()
	mycel_mi.name = "RubyMorelMycelialBase"
	mycel_mi.mesh = _mesh_compost_mound
	mycel_mi.material_override = _mat_compost_mound
	mycel_mi.position = Vector3(0.0, -0.04, 0.0)
	mycel_mi.scale = Vector3(0.68, 0.42, 0.66)
	b5_ruby_morel_node.add_child(mycel_mi)

	# Foco cálido rubí desplazado hacia el centro del santuario para bañar el suelo húmedo central SIN quemar los pliegues oscuros superiores!
	_add_omni(light_root, "B5_Light_RubyMorel", ruby_pos + Vector3(-0.95, 0.85, 0.0), 8.6, 1.95, Color(1.0, 0.18, 0.16))
	_add_omni(light_root, "B5_Light_RubyCenterWash", ruby_pos + Vector3(-2.65, 0.95, 0.0), 7.8, 1.30, Color(0.98, 0.24, 0.18))

	_add_mist_sheet(
		art_root,
		"B5SanctuaryMistSheet",
		PleamarStruct.cell_to_world(38.8, 4.5, PleamarStruct.ELEV_B5_SANCTUARY + 0.30),
		Vector2(11.0, 6.2),
		Color(0.38, 0.18, 0.36, 1.0),
		Color(0.10, 0.20, 0.30, 1.0),
		0.17,
		0.18
	)

	var ruby_spores := _create_particles(
		"B5RubyMorelSpores",
		ruby_pos + Vector3(-0.25, 1.05, 0.0),
		Vector3(1.5, 0.75, 1.5),
		24,
		4.0,
		0.09,
		0.18,
		Vector3(-0.18, 0.28, 0.0),
		Color(1.0, 0.28, 0.26, 0.90),
		Color(0.92, 0.12, 0.34, 0.32),
		true,
		0.76
	)
	art_root.add_child(ruby_spores)

# ==============================================================================
# B6 · CERO HONGOS · HUMO FBM EN CAPAS + GRIETA OESTE + SOMBRAS LARGAS + HOLLÍN
# ==============================================================================

func _build_b6_sulfur_crystals_soot_and_flicker() -> void:
	var art_root: Node3D = room_art_groups["b6"]
	var light_root: Node3D = room_light_groups["b6"]

	# 1. Cúmulo de cristales morados (norte/derecha: col 15.0, row 9.0) incrustados en su zócalo rocoso
	var purple_pos := PleamarStruct.cell_to_world(15.0, 9.0, PleamarStruct.ELEV_CAVE_MAIN + 0.35)
	var purple_root := Node3D.new()
	purple_root.name = "Prop_B6_PurpleCrystals"
	purple_root.position = purple_pos
	art_root.add_child(purple_root)

	var p_sock_xf: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(2.8, 1.55, 2.2)), Vector3(0.0, -0.18, 0.0)),
		Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(1.85, 1.15, 1.65)), Vector3(-0.95, -0.22, 0.62)),
		Transform3D(Basis(Vector3.UP, -0.6).scaled(Vector3(1.75, 1.05, 1.55)), Vector3(1.05, -0.22, 0.48)),
	]
	var p_sock_col: Array[Color] = [
		Color(0.66, 0.62, 0.76, 1.0),
		Color(0.58, 0.56, 0.68, 1.0),
		Color(0.62, 0.58, 0.72, 1.0),
	]
	BasaltKit.spawn_hex_multimesh(purple_root, "MM_B6_PurpleCrystalSockets", _mesh_rock_socket, _mat_rock_socket, p_sock_xf, p_sock_col, true)

	var p_xf: Array[Transform3D] = []
	var p_col: Array[Color] = []
	for k in range(20):
		var ang := float(k) / 20.0 * TAU + _rng.randf_range(-0.18, 0.18)
		var rad := 0.0 if k < 3 else _rng.randf_range(0.50, 2.05)
		var tilt := _rng.randf_range(0.08, 0.50)
		var sc_w := _rng.randf_range(0.80, 1.55)
		var sc_h := _rng.randf_range(2.2, 4.3) if k < 6 else _rng.randf_range(1.1, 2.5)
		var b := Basis(Vector3.UP, ang).rotated(Vector3.RIGHT, tilt).scaled(Vector3(sc_w, sc_h, sc_w))
		p_xf.append(Transform3D(b, Vector3(cos(ang) * rad, -0.22, sin(ang) * rad)))
		p_col.append(Color(0.82, 0.14, 0.96).lerp(Color(0.56, 0.18, 0.98), _rng.randf()))
	BasaltKit.spawn_hex_multimesh(purple_root, "MM_B6_PurpleCrystalSpikes", _mesh_crystal, _mat_crystal_purple, p_xf, p_col, false)

	_add_omni(light_root, "B6_Light_PurpleCrystals", purple_pos + Vector3(0.0, 2.4, 0.8), 13.5, 2.45, Color(0.82, 0.18, 0.96))

	# 2. Manchas y rastros de HOLLÍN en SUELO Y PAREDES conectando los cristales morados (col 15, row 9) con la grieta oeste (col 4.6, row 15.2)
	var soot_root := Node3D.new()
	soot_root.name = "B6SootTrailDecals"
	art_root.add_child(soot_root)

	# Rastro denso solapado sobre el suelo rocoso húmedo (desde los cristales morados hasta la base de la grieta oeste)
	var soot_floor_pts: Array[Vector2] = [
		Vector2(14.8, 9.8), Vector2(13.9, 10.5), Vector2(12.9, 11.2), Vector2(11.8, 12.0),
		Vector2(10.7, 12.7), Vector2(9.5, 13.4), Vector2(8.3, 14.0), Vector2(7.0, 14.5),
		Vector2(5.8, 14.9), Vector2(4.9, 15.2),
	]
	for i in range(soot_floor_pts.size()):
		var sp := soot_floor_pts[i]
		var fy := PleamarStruct.get_floor_height_at_cell(roundi(sp.x), roundi(sp.y))
		var smi := MeshInstance3D.new()
		smi.name = "SootPatch_%d" % i
		var pm := PlaneMesh.new()
		pm.size = Vector2(_rng.randf_range(3.8, 5.2), _rng.randf_range(2.9, 4.1))
		smi.mesh = pm
		smi.material_override = _mat_soot
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.position = PleamarStruct.cell_to_world(sp.x, sp.y, fy + 0.045)
		smi.rotation.y = deg_to_rad(-28.0 + _rng.randf_range(-12.0, 12.0))
		soot_root.add_child(smi)

	# Manchas continuas de hollín pegadas exactamente a la cara interior de los muros norte y oeste de B6
	var soot_wall_anchors: Array[Dictionary] = [
		{"c": 13.6, "r": 7.9,  "h": 1.6, "yaw": 5.0,   "w": 4.4, "ht": 3.4},
		{"c": 11.2, "r": 7.8,  "h": 1.8, "yaw": 12.0,  "w": 4.6, "ht": 3.6},
		{"c": 8.8,  "r": 8.4,  "h": 1.9, "yaw": 26.0,  "w": 4.6, "ht": 3.8},
		{"c": 6.6,  "r": 9.8,  "h": 2.0, "yaw": 44.0,  "w": 4.8, "ht": 4.0},
		{"c": 4.8,  "r": 11.8, "h": 2.2, "yaw": 68.0,  "w": 4.8, "ht": 4.4},
		{"c": 3.6,  "r": 13.6, "h": 2.4, "yaw": 84.0,  "w": 4.8, "ht": 4.8},
		{"c": 3.5,  "r": 15.2, "h": 2.6, "yaw": 90.0,  "w": 5.2, "ht": 5.2},
	]
	for wi in range(soot_wall_anchors.size()):
		var sw := soot_wall_anchors[wi]
		var wmi := MeshInstance3D.new()
		wmi.name = "SootWallScorch_%d" % wi
		var qm := QuadMesh.new()
		qm.size = Vector2(float(sw["w"]), float(sw["ht"]))
		wmi.mesh = qm
		wmi.material_override = _mat_soot
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fy_w := PleamarStruct.ELEV_CAVE_MAIN + float(sw["h"])
		wmi.position = PleamarStruct.cell_to_world(float(sw["c"]), float(sw["r"]), fy_w)
		wmi.rotation = Vector3(0.0, deg_to_rad(float(sw["yaw"])), deg_to_rad(_rng.randf_range(-6.0, 6.0)))
		soot_root.add_child(wmi)

	# 3. GRAN CRISTAL NARANJA (Ooteca) incrustado directamente TAPONANDO una grieta limpia en la pared del fondo (oeste · col 4.85, row 15.2)
	var cleft_pos := PleamarStruct.cell_to_world(4.85, 15.2, PleamarStruct.ELEV_B6_WEST_VENT)
	var hex_col_mesh := BasaltKit.create_hex_column_mesh(0.48, 1.0, 0.08, true)

	var fissure_node := Node3D.new()
	fissure_node.name = "B6_WestWallFissureSocket"
	fissure_node.position = cleft_pos
	art_root.add_child(fissure_node)

	var cleft_xf: Array[Transform3D] = []
	var cleft_col: Array[Color] = []
	# Arco volcánico escalonado y dentado enmarcando la grieta oeste (rompe el bloque cuadrado oscuro · AAA-01)
	var flank_defs: Array[Dictionary] = [
		{"p": Vector3(-0.20, -0.35, -2.35), "h": 2.6, "r": 1.15, "tz": 0.14},
		{"p": Vector3(-0.55, -0.35, -1.78), "h": 4.2, "r": 1.28, "tz": 0.08},
		{"p": Vector3(-0.32, -0.35, -1.36), "h": 5.1, "r": 1.12, "tz": -0.06},
		{"p": Vector3(-0.20, -0.35,  2.35), "h": 2.7, "r": 1.18, "tz": -0.14},
		{"p": Vector3(-0.55, -0.35,  1.78), "h": 4.3, "r": 1.30, "tz": -0.08},
		{"p": Vector3(-0.32, -0.35,  1.36), "h": 5.0, "r": 1.12, "tz": 0.06},
		{"p": Vector3(-1.18, -0.35, -0.72), "h": 5.7, "r": 1.35, "tz": 0.04},
		{"p": Vector3(-1.30, -0.35,  0.00), "h": 6.1, "r": 1.42, "tz": 0.00},
		{"p": Vector3(-1.18, -0.35,  0.72), "h": 5.6, "r": 1.35, "tz": -0.04},
		# Colmillos/dintel volcánico irregular coronando la parte superior de la grieta
		{"p": Vector3(-0.52,  3.65, -0.75), "h": 2.2, "r": 1.15, "tz": -0.32},
		{"p": Vector3(-0.52,  3.65,  0.75), "h": 2.2, "r": 1.15, "tz": 0.32},
	]
	for pi in range(flank_defs.size()):
		var fd := flank_defs[pi]
		var fp: Vector3 = fd["p"]
		var h_p: float = float(fd["h"])
		var r_p: float = float(fd["r"])
		var tz: float = float(fd["tz"])
		var b_cleft := Basis(Vector3.UP, float(pi) * 0.72).rotated(Vector3.RIGHT, tz).scaled(Vector3(r_p, h_p, r_p * 0.94))
		cleft_xf.append(Transform3D(b_cleft, fp))
		cleft_col.append(Color(0.38, 0.31, 0.29, 1.0))
	BasaltKit.spawn_hex_multimesh(fissure_node, "MM_B6_WestCleftRockFrame", hex_col_mesh, _mat_rock_socket, cleft_xf, cleft_col, true)

	b6_orange_crystal_node = Node3D.new()
	b6_orange_crystal_node.name = "Prop_B6_OrangeCrystal"
	b6_orange_crystal_node.position = cleft_pos + Vector3(-0.15, 0.25, 0.0)
	art_root.add_child(b6_orange_crystal_node)

	var o_xf: Array[Transform3D] = []
	var o_col: Array[Color] = []
	# Gran cristal naranja monolítico emergiendo directamente de la grieta oeste (+X) y sellándola por completo
	o_xf.append(Transform3D(
		Basis(Vector3.UP, deg_to_rad(8.0)).rotated(Vector3.FORWARD, deg_to_rad(-42.0)).scaled(Vector3(2.95, 4.45, 2.65)),
		Vector3(-0.55, 0.15, 0.0)
	))
	o_col.append(Color(1.0, 0.34, 0.04))
	# Puntas secundarias brotando de la misma grieta alrededor del núcleo naranja
	var shard_defs: Array[Dictionary] = [
		{"pos": Vector3(-0.45, 0.05, -0.85), "pitch": -34.0, "yaw":  18.0, "sw": 1.45, "sh": 2.95},
		{"pos": Vector3(-0.45, 0.05,  0.85), "pitch": -36.0, "yaw": -18.0, "sw": 1.50, "sh": 3.05},
		{"pos": Vector3(-0.60, 1.35, -0.65), "pitch": -56.0, "yaw":  14.0, "sw": 1.25, "sh": 2.65},
		{"pos": Vector3(-0.60, 1.35,  0.65), "pitch": -54.0, "yaw": -14.0, "sw": 1.30, "sh": 2.75},
		{"pos": Vector3(-0.65, 2.15,  0.00), "pitch": -66.0, "yaw":   4.0, "sw": 1.40, "sh": 2.85},
		{"pos": Vector3(-0.10, -0.10, -0.45),"pitch": -22.0, "yaw":  10.0, "sw": 1.15, "sh": 2.10},
		{"pos": Vector3(-0.10, -0.10,  0.45),"pitch": -24.0, "yaw": -10.0, "sw": 1.15, "sh": 2.15},
	]
	for sd in shard_defs:
		var sb := Basis(Vector3.UP, deg_to_rad(float(sd["yaw"]))).rotated(Vector3.FORWARD, deg_to_rad(float(sd["pitch"]))).scaled(Vector3(float(sd["sw"]), float(sd["sh"]), float(sd["sw"])))
		o_xf.append(Transform3D(sb, sd["pos"]))
		o_col.append(Color(0.95, 0.25, 0.03).lerp(Color(1.0, 0.46, 0.07), _rng.randf()))
	BasaltKit.spawn_hex_multimesh(b6_orange_crystal_node, "MM_B6_OrangeOothecaCrystal", _mesh_crystal, b6_orange_crystal_mat, o_xf, o_col, false)

	# Luz naranja TITILANTE frente a la grieta taponada con SOMBRAS DINÁMICAS DUAL-PARABOLOID (sombras largas dramáticas!)
	b6_orange_light = _add_omni(
		light_root,
		"B6_Light_OrangeCrystalFlicker",
		cleft_pos + Vector3(1.85, 1.95, 0.0),
		24.0,
		4.45,
		Color(1.0, 0.38, 0.07)
	)
	b6_orange_light.shadow_enabled = true
	b6_orange_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	b6_orange_light.shadow_bias = 0.045
	b6_orange_light.shadow_normal_bias = 0.45
	b6_orange_light.shadow_blur = 1.35
	b6_orange_light.shadow_opacity = 0.92

	# 4. Humo sulfúrico orgánico FBM en CAPAS (sustituye por completo los círculos amarillos planos · agrupado en B6SulfurSmokeGroup para Fase 3)
	b6_sulfur_smoke_group = Node3D.new()
	b6_sulfur_smoke_group.name = "B6SulfurSmokeGroup"
	art_root.add_child(b6_sulfur_smoke_group)

	# 3 mantos FBM estratificados de niebla sulfúrica (ras de suelo, media altura y penacho superior)
	_add_mist_sheet(
		b6_sulfur_smoke_group,
		"B6SulfurMistLayer_Low",
		PleamarStruct.cell_to_world(11.4, 14.0, PleamarStruct.ELEV_CAVE_MAIN + 0.42),
		Vector2(21.0, 15.5),
		Color(0.54, 0.41, 0.17, 1.0),
		Color(0.22, 0.17, 0.09, 1.0),
		0.32,
		0.24
	)
	_add_mist_sheet(
		b6_sulfur_smoke_group,
		"B6SulfurMistLayer_Mid",
		PleamarStruct.cell_to_world(10.8, 13.6, PleamarStruct.ELEV_CAVE_MAIN + 1.15),
		Vector2(19.5, 14.0),
		Color(0.60, 0.45, 0.19, 1.0),
		Color(0.26, 0.20, 0.11, 1.0),
		0.26,
		0.32,
		deg_to_rad(14.0)
	)
	_add_mist_sheet(
		b6_sulfur_smoke_group,
		"B6SulfurMistLayer_High",
		PleamarStruct.cell_to_world(12.0, 12.8, PleamarStruct.ELEV_CAVE_MAIN + 2.05),
		Vector2(17.0, 12.5),
		Color(0.48, 0.36, 0.18, 1.0),
		Color(0.20, 0.15, 0.12, 1.0),
		0.20,
		0.38,
		deg_to_rad(-18.0)
	)

	var smoke_p := _create_organic_smoke_particles(
		"B6SulfurSmokeParticles",
		PleamarStruct.cell_to_world(11.2, 13.8, PleamarStruct.ELEV_CAVE_MAIN + 1.35),
		Vector3(8.5, 0.95, 5.8),
		26,
		6.8,
		4.2,
		6.8,
		Vector3(-0.22, 0.08, 0.06),
		Color(0.56, 0.44, 0.20, 0.38),
		Color(0.22, 0.17, 0.10, 0.12),
		0.30
	)
	b6_sulfur_smoke_group.add_child(smoke_p)

	var purple_gas := _create_organic_smoke_particles(
		"B6PurpleToxicGasParticles",
		purple_pos + Vector3(-0.6, 1.35, 0.6),
		Vector3(2.4, 0.75, 1.8),
		18,
		4.8,
		1.6,
		3.0,
		Vector3(-0.42, 0.14, 0.24),
		Color(0.72, 0.20, 0.90, 0.42),
		Color(0.32, 0.10, 0.46, 0.14),
		0.36
	)
	b6_sulfur_smoke_group.add_child(purple_gas)

	# 5. Ambientación de batalla volcánica en B6 (806712a6): fisuras de magma ramificadas FBM sobre basalto enfriado (cero hexágonos naranjas planos · AAA-01)
	var vent_spots: Array[Vector2] = [Vector2(8.6, 14.8), Vector2(12.2, 12.6), Vector2(13.8, 16.0)]
	var vent_mat := ArtKit.make_magma_fissure_material()
	for vi in range(vent_spots.size()):
		var vs := vent_spots[vi]
		var fy_v := PleamarStruct.get_floor_height_at_cell(roundi(vs.x), roundi(vs.y))
		var vpos := PleamarStruct.cell_to_world(vs.x, vs.y, fy_v + 0.035)
		var v_mesh := MeshInstance3D.new()
		v_mesh.name = "B6VolcanicFloorCrack_%d" % (vi + 1)
		var pm_v := PlaneMesh.new()
		pm_v.size = Vector2(3.4, 2.05)
		v_mesh.mesh = pm_v
		v_mesh.material_override = vent_mat
		v_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v_mesh.position = vpos
		v_mesh.rotation.y = deg_to_rad(-22.0 + float(vi) * 38.0)
		art_root.add_child(v_mesh)
		_add_omni(light_root, "B6_Light_FloorVent_%d" % (vi + 1), vpos + Vector3(0.0, 0.55, 0.0), 5.6, 1.35, Color(1.0, 0.42, 0.10))

	var b6_embers := _create_particles(
		"B6VolcanicBattleEmbers",
		PleamarStruct.cell_to_world(11.0, 14.0, PleamarStruct.ELEV_CAVE_MAIN + 0.65),
		Vector3(7.5, 1.2, 5.2),
		36,
		3.8,
		0.07,
		0.16,
		Vector3(0.18, 0.85, -0.08),
		Color(1.0, 0.62, 0.14, 0.92),
		Color(0.95, 0.22, 0.04, 0.35),
		true,
		0.85
	)
	art_root.add_child(b6_embers)

# ==============================================================================
# HELPERS MODULARES
# ==============================================================================

func _add_omni(parent: Node3D, node_name: String, pos: Vector3, light_range: float, energy: float, color: Color) -> OmniLight3D:
	var omni := OmniLight3D.new()
	omni.name = node_name
	omni.position = pos
	omni.omni_range = light_range
	omni.omni_attenuation = 1.35
	omni.light_energy = energy
	omni.light_color = color
	omni.shadow_enabled = false
	omni.distance_fade_enabled = true
	omni.distance_fade_begin = 34.0
	omni.distance_fade_length = 14.0
	parent.add_child(omni)
	return omni

func _add_mist_sheet(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size_xz: Vector2,
	col_a: Color,
	col_b: Color,
	opacity_val: float,
	speed_val: float,
	yaw_rad: float = 0.0
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = size_xz
	mi.mesh = pm
	mi.material_override = ArtKit.make_layered_mist_sheet_material(col_a, col_b, opacity_val, speed_val)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation.y = yaw_rad
	parent.add_child(mi)
	return mi

func _spawn_named_mushroom_cluster(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mesh: Mesh,
	mat: Material,
	tint: Color,
	base_scale: float,
	count: int
) -> Node3D:
	var root_n := Node3D.new()
	root_n.name = node_name
	root_n.position = pos
	parent.add_child(root_n)
	var xf: Array[Transform3D] = []
	var col: Array[Color] = []
	for k in range(count):
		var ang := float(k) / float(maxi(1, count)) * TAU + 0.4
		var rad := 0.0 if k == 0 else _rng.randf_range(0.32, 0.58)
		var sc := base_scale * (1.0 if k == 0 else _rng.randf_range(0.42, 0.78))
		var tilt := 0.0 if k == 0 else _rng.randf_range(0.08, 0.20)
		var b := Basis(Vector3.UP, ang).rotated(Vector3.RIGHT, tilt).scaled(Vector3(sc, sc * _rng.randf_range(1.0, 1.22), sc))
		xf.append(Transform3D(b, Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)))
		col.append(tint)
	BasaltKit.spawn_hex_multimesh(root_n, node_name + "_Mesh", mesh, mat, xf, col, false)
	return root_n

func _create_organic_smoke_particles(
	node_name: String,
	pos: Vector3,
	box_extents: Vector3,
	amount: int,
	lifetime_s: float,
	min_sc: float,
	max_sc: float,
	drift_vel: Vector3,
	core_col: Color,
	edge_col: Color,
	alpha_scale: float
) -> GPUParticles3D:
	var gp := _create_particles(node_name, pos, box_extents, amount, lifetime_s, min_sc, max_sc, drift_vel, core_col, edge_col, false, alpha_scale)
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	qm.material = ArtKit.make_organic_smoke_particle_material(core_col, edge_col, alpha_scale)
	gp.draw_pass_1 = qm
	return gp

func _create_particles(
	node_name: String,
	pos: Vector3,
	box_extents: Vector3,
	amount: int,
	lifetime_s: float,
	min_sc: float,
	max_sc: float,
	drift_vel: Vector3,
	core_col: Color,
	edge_col: Color,
	additive: bool,
	alpha_scale: float
) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = node_name
	gp.position = pos
	gp.amount = amount
	gp.lifetime = lifetime_s
	gp.preprocess = lifetime_s * 0.65
	gp.visibility_aabb = AABB(-box_extents * 2.5, box_extents * 5.0)
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box_extents
	pm.direction = drift_vel.normalized() if drift_vel.length_squared() > 0.0001 else Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = drift_vel.length() * 0.65
	pm.initial_velocity_max = drift_vel.length() * 1.35
	pm.gravity = Vector3(0.0, 0.02, 0.0)
	pm.scale_min = min_sc
	pm.scale_max = max_sc
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.85),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	qm.material = ArtKit.make_soft_particle_material(core_col, edge_col, additive, alpha_scale)
	gp.draw_pass_1 = qm
	return gp
