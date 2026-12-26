class_name DragonBonesBuilder
extends Node3D

const PbrMaterialKit = preload("res://scripts/pbr_material_kit.gd")
const Geometry = preload("res://scripts/ship_geometry.gd")
const WreckStructure = preload("res://scripts/wreck_structure.gd")

# Reconstrucción Anatómica y Canónica de los Huesos de Clyssavar (Dragón de Oro Antiguo)
# Basado en engine/client/wreck-dragon-bones.ts y D&D 5e Cap. 3 pp. 22-27

var mat_bone_gold: Material
var mat_bone_dark: Material
var mat_bone_fang: Material
var mat_bone_horn: Material
var mat_socket: StandardMaterial3D

var _skull_root: Node3D
var _rib_curves_for_breach: Array[Dictionary] = []

var _prebuilt: bool = false

func _ready() -> void:
	prebuild()

func prebuild() -> void:
	if _prebuilt:
		return
	_prebuilt = true
	_rib_curves_for_breach.clear()
	setup_materials()
	build_dragon_skull()
	build_titanic_ribs()
	build_spine_vertebrae()
	build_bow_dragon_remains()
	build_bone_hull_breach_splinters()
	build_distant_skeletal_spires()

func setup_materials() -> void:
	# Paleta PBR equilibrada (sin quemado blanco): marfil fósil cálido, hueso basal oscuro,
	# colmillos en esmalte marfil pulido y cuernos en queratina fósil marrón-bronce!
	mat_bone_gold = PbrMaterialKit.create_dragon_bone_shader_material("#bfa47a", "#4a3b28")
	mat_bone_dark = PbrMaterialKit.create_dragon_bone_shader_material("#8f7856", "#30261b")
	mat_bone_fang = PbrMaterialKit.create_dragon_bone_shader_material("#d8caa8", "#5e4f3a")
	mat_bone_horn = PbrMaterialKit.create_dragon_bone_shader_material("#745e42", "#2c2217")
	if mat_bone_horn is ShaderMaterial:
		(mat_bone_horn as ShaderMaterial).set_shader_parameter("striation_scale", 1.85)
	if mat_bone_fang is ShaderMaterial:
		(mat_bone_fang as ShaderMaterial).set_shader_parameter("striation_scale", 2.2)

	mat_socket = StandardMaterial3D.new()
	mat_socket.albedo_color = Color("#0c1114")
	mat_socket.roughness = 0.96
	mat_socket.cull_mode = BaseMaterial3D.CULL_DISABLED

func build_dragon_skull() -> void:
	# EXP01-R3 Fase 7: Cráneo mastodóntico del Dragón de Oro Clyssavar orientado en perfil 3/4 marítimo
	# sobre el arrecife suroeste para que hocico alargado, fauces abiertas con colmillos, cuencas oculares
	# y cuernos arqueados se lean inequívocamente tanto desde las cámaras 3D como desde la aproximación 2D.
	_skull_root = Node3D.new()
	_skull_root.name = "GoldDragonSkull"
	_skull_root.position = Vector3(-23.0, 4.35, 15.6)
	_skull_root.rotation_degrees = Vector3(-6.0, -24.0, 10.0)
	add_child(_skull_root)

	var skull_inst := MeshInstance3D.new()
	skull_inst.name = "GoldDragonSkullMesh"
	skull_inst.material_override = mat_bone_gold
	_skull_root.add_child(skull_inst)

	_refine_skull_visual(skull_inst)
	skull_inst.create_trimesh_collision()

func _refine_skull_visual(instance: MeshInstance3D) -> void:
	var shell := Geometry.begin(mat_bone_gold)
	var fangs_st := Geometry.begin(mat_bone_fang)
	var horns_st := Geometry.begin(mat_bone_horn)
	var recess := Geometry.begin(mat_socket)

	# Bóveda craneal esculpida de alta resolución desde occipucio (x=-4.15) hasta hocico dracónico (x=+4.65)
	var sections: Array[Vector4] = [
		Vector4(-4.15, 0.34, 0.24, 0.28),
		Vector4(-3.70, 0.44, 0.60, 0.76),
		Vector4(-3.05, 0.62, 0.96, 1.28),
		Vector4(-2.25, 1.06, 1.32, 1.72),
		Vector4(-1.05, 1.16, 1.52, 1.68),
		Vector4(0.18, 0.88, 1.10, 1.68),
		Vector4(1.32, 0.50, 0.78, 1.34),
		Vector4(2.75, 0.26, 0.56, 0.94),
		Vector4(4.65, -0.04, 0.36, 0.46),
	]
	const RING_SIDES := 20
	var rings: Array = []
	for s_idx in range(sections.size()):
		var section := sections[s_idx]
		var ring: Array[Vector3] = []
		for k in range(RING_SIDES):
			var angle := TAU * float(k) / float(RING_SIDES)
			# Cresta nasal/sagitoparietal dorsal marcada (+Y) y arco cigomático esculpido
			var dorsal_ridge := maxf(0.0, sin(angle))
			var ridge_boost := pow(dorsal_ridge, 4.0) * (0.34 if s_idx in [2, 3, 4] else 0.16)
			var zygomatic := pow(absf(cos(angle)), 3.0) * (0.30 if s_idx in [4, 5] else 0.0)
			var y := section.y + sin(angle) * (section.z + ridge_boost)
			var z := cos(angle) * (section.w + zygomatic)
			ring.append(Vector3(section.x, y, z))
		rings.append(ring)

	# Paredes externas del cráneo con normales CW hacia el exterior
	for i in range(rings.size() - 1):
		for k in range(RING_SIDES):
			var kn := (k + 1) % RING_SIDES
			if i in [4, 5] and k in [19, 0, 9, 10]:
				continue # Aberturas orbitales reales
			_emit_quad_outward(shell, rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k], float(i) * 0.2, float(k) / float(RING_SIDES))

	# Tapas cerradas con normales estrictamente salientes (-X en el occipucio, +X en el hocico)
	var occ_center := Vector3(sections[0].x - 0.24, sections[0].y, 0.0)
	var snout_center := Vector3(sections[sections.size() - 1].x + 0.34, sections[sections.size() - 1].y - 0.04, 0.0)
	var first_ring: Array[Vector3] = rings[0]
	var last_ring: Array[Vector3] = rings[rings.size() - 1]
	for k in range(RING_SIDES):
		var kn := (k + 1) % RING_SIDES
		# Verificar orientación saliente explícita (evita tapa negra invertida en la punta del hocico!)
		var n_occ: Vector3 = (first_ring[kn] - occ_center).cross(first_ring[k] - occ_center)
		if n_occ.x < 0.0:
			_emit_tri_uv(shell, occ_center, first_ring[k], first_ring[kn], Vector2(0.1, 0.1))
		else:
			_emit_tri_uv(shell, occ_center, first_ring[kn], first_ring[k], Vector2(0.1, 0.1))
		var n_snout: Vector3 = (last_ring[k] - snout_center).cross(last_ring[kn] - snout_center)
		if n_snout.x > 0.0:
			_emit_tri_uv(shell, snout_center, last_ring[kn], last_ring[k], Vector2(0.9, 0.9))
		else:
			_emit_tri_uv(shell, snout_center, last_ring[k], last_ring[kn], Vector2(0.9, 0.9))

	# Bóveda palatina oscura recogida estrictamente DENTRO del maxilar superior (CERO rectángulo flotante en la garganta!)
	_emit_quad_outward(recess, Vector3(-1.2, 0.06, -0.68), Vector3(3.2, -0.18, -0.28), Vector3(3.2, -0.18, 0.28), Vector3(-1.2, 0.06, 0.68), 0.2, 0.2)

	# Crestas supraorbitales y pómulos acorazados + cuernos suaves Catmull-Rom / colmillos en marfil esmaltado
	for side in [1.0, -1.0]:
		var k := 0 if side > 0 else 10
		var lo := (k + RING_SIDES - 1) % RING_SIDES
		var hi := (k + 1) % RING_SIDES
		var edge: Array[Vector3] = [
			rings[4][lo], rings[5][lo], rings[6][lo], rings[6][k],
			rings[6][hi], rings[5][hi], rings[4][hi], rings[4][k],
		]
		var orbit_center := Vector3(0.18, 0.82, side * 0.76)
		for n in range(edge.size()):
			var a := edge[n]
			var b := edge[(n + 1) % edge.size()]
			var inner_a := orbit_center + (a - orbit_center) * 0.42
			var inner_b := orbit_center + (b - orbit_center) * 0.42
			_emit_quad_outward(shell, a, b, inner_b, inner_a, float(n) * 0.15, 0.5)
			_emit_tri_uv(recess, inner_a, inner_b, orbit_center, Vector2(0.5, 0.5))

		# Arco cigomático y cresta orbital protuberante (suavizado Catmull-Rom)
		var brow_pts := _sample_catmull([
			Vector3(-2.40, 1.74, side * 1.12),
			Vector3(-0.72, 2.04, side * 1.54),
			Vector3(0.68, 1.46, side * 1.66),
			Vector3(1.62, 0.86, side * 1.26),
		], 10)
		add_flanged_bone_tube(shell, brow_pts, 0.27, 0.22, 0.15, 0.13, 10, false, true, 0.22)

		# Mandíbula inferior maciza desencajada en rugido (suavizado Catmull-Rom)
		var jaw_pts := _sample_catmull([
			Vector3(-2.50, -0.60, side * 1.94),
			Vector3(-0.95, -1.80, side * 1.64),
			Vector3(1.25, -2.44, side * 1.08),
			Vector3(4.10, -2.70, side * 0.30),
		], 12)
		add_flanged_bone_tube(shell, jaw_pts, 0.34, 0.40, 0.22, 0.26, 10, true, true, 0.18)

		# Colmillos superiores curvados en marfil brillante (distinto al cráneo)
		for tooth_x in [4.15, 3.24, 2.28, 1.32, 0.42, -0.35]:
			for section_i in range(sections.size() - 1):
				if tooth_x >= sections[section_i].x and tooth_x <= sections[section_i + 1].x:
					var t: float = (tooth_x - sections[section_i].x) / (sections[section_i + 1].x - sections[section_i].x)
					var section := sections[section_i].lerp(sections[section_i + 1], t)
					var base := Vector3(tooth_x, section.y - section.z * 0.66, side * section.w * 0.74)
					var fang_len := 1.32 if tooth_x > 3.0 else (1.02 if tooth_x > 1.5 else 0.78)
					var mid := base + Vector3(-0.12, -fang_len * 0.52, -side * 0.04)
					var tip := base + Vector3(-0.28, -fang_len, -side * 0.06)
					add_flanged_bone_tube(fangs_st, _sample_catmull([base, mid, tip], 5), 0.24, 0.20, 0.025, 0.025, 9, false, true, 0.12)
					break

		# Dientes inferiores en arco (marfil brillante)
		for tooth_x in [0.45, 1.32, 2.18, 3.02, 3.86]:
			var t: float = clampf((tooth_x - 1.25) / 2.85, 0.0, 1.0)
			var z: float = lerpf(1.08, 0.30, t) if tooth_x >= 1.25 else lerpf(1.64, 1.08, (tooth_x + 0.95) / 2.2)
			var y: float = lerpf(-2.44, -2.70, t)
			var b := Vector3(tooth_x, y + 0.12, side * z)
			var lf_h := 0.94 if tooth_x > 2.8 else 0.72
			var lmid := b + Vector3(0.08, lf_h * 0.55, -side * 0.02)
			var ltip := b + Vector3(0.18, lf_h, -side * 0.04)
			add_flanged_bone_tube(fangs_st, _sample_catmull([b, lmid, ltip], 4), 0.16, 0.14, 0.025, 0.025, 8, false, true, 0.10)

		# Barbillones óseos del mentón suavizados (Gold Dragon Chin Barbels)
		var barbel_pts := _sample_catmull([
			Vector3(3.68, -2.74, side * 0.44),
			Vector3(3.42, -3.48, side * 0.62),
			Vector3(3.04, -4.18, side * 0.78),
		], 8)
		add_flanged_bone_tube(horns_st, barbel_pts, 0.22, 0.20, 0.035, 0.035, 9, true, true, 0.18)

		# Cuernos Mayores majestuosamente curvados con anillos orgánicos (Catmull-Rom 18 segmentos — CERO quiebros rectos!)
		var main_horn_pts := _sample_catmull([
			Vector3(-1.50, 2.08, side * 0.88),
			Vector3(-3.55, 3.86, side * 1.48),
			Vector3(-6.75, 4.02, side * 2.25),
			Vector3(-9.95, 2.74, side * 2.68),
		], 18)
		_add_ringed_dragon_horn(horns_st, main_horn_pts, 0.72, 0.62, 0.07, 0.07, 12)

		# Cuernos secundarios de la corona (Catmull-Rom 12 segmentos con anillos orgánicos)
		var crown_horn_pts := _sample_catmull([
			Vector3(-2.25, 2.30, side * 0.52),
			Vector3(-4.25, 4.18, side * 0.90),
			Vector3(-6.55, 4.02, side * 1.16),
		], 12)
		_add_ringed_dragon_horn(horns_st, crown_horn_pts, 0.44, 0.38, 0.05, 0.05, 10)

	# Sínfisis del mentón uniendo ambas ramas mandibulares
	add_flanged_bone_tube(shell, _sample_catmull([
		Vector3(4.08, -2.70, -0.32),
		Vector3(4.38, -2.76, 0.0),
		Vector3(4.08, -2.70, 0.32),
	], 6), 0.24, 0.28, 0.24, 0.28, 9, false, false)

	# Cresta nasal serrada dorsal y espolones de corona
	for cr_cfg in [
		[Vector3(2.90, 0.36, 0.0), Vector3(2.45, 0.94, 0.0), 0.15],
		[Vector3(1.58, 0.82, 0.0), Vector3(1.05, 1.54, 0.0), 0.19],
		[Vector3(-0.35, 1.46, 0.0), Vector3(-1.08, 2.32, 0.0), 0.24],
		[Vector3(-1.85, 1.66, 0.0), Vector3(-2.68, 2.56, 0.0), 0.26],
	]:
		add_flanged_bone_tube(horns_st, [cr_cfg[0], cr_cfg[1]], cr_cfg[2], cr_cfg[2] * 0.72, 0.035, 0.035, 8, false, true, 0.28)

	# Fosas nasales talladas en la punta del hocico
	for n_side in [-1.0, 1.0]:
		var nc := Vector3(3.42, 0.10, n_side * 0.36)
		_emit_tri_uv(recess, nc + Vector3(0.28, -0.05, 0.0), nc + Vector3(-0.22, 0.16, n_side * 0.08), nc + Vector3(-0.20, -0.11, n_side * 0.10), Vector2(0.5, 0.5))

	shell.index()
	shell.generate_normals()
	shell.generate_tangents()
	instance.mesh = shell.commit()
	instance.set_meta("refined_anatomy", true)

	fangs_st.index(); fangs_st.generate_normals(); fangs_st.generate_tangents()
	Geometry.commit(instance, "DragonFangs", fangs_st)

	horns_st.index(); horns_st.generate_normals(); horns_st.generate_tangents()
	Geometry.commit(instance, "DragonHorns", horns_st)

	recess.index()
	recess.generate_normals()
	Geometry.commit(instance, "OrbitalCavities", recess)

	# Percebes y algas colgantes en la mandíbula y bases del cráneo de Clyssavar
	PbrMaterialKit.add_barnacle_cluster(_skull_root, Vector3(0.4, -1.9, 1.35), Vector3(0.2, -0.2, 1.0), 7, 0.12, 701)
	PbrMaterialKit.add_barnacle_cluster(_skull_root, Vector3(-1.4, -1.3, -1.65), Vector3(-0.2, -0.2, -1.0), 6, 0.11, 702)
	PbrMaterialKit.add_kelp_strand(_skull_root, Vector3(1.1, -1.95, 1.15), Vector3(0.0, -1.0, 0.18), 1.45, 0.22, 711)
	PbrMaterialKit.add_kelp_strand(_skull_root, Vector3(-2.2, -0.65, 1.95), Vector3(0.0, -1.0, 0.15), 1.65, 0.24, 712)

func build_titanic_ribs() -> void:
	# Costillas titánicas que acunan, sostienen y atraviesan el casco desde el arrecife de estribor
	var ribs_node := Node3D.new()
	ribs_node.name = "TitanicRibs"
	add_child(ribs_node)

	var st := Geometry.begin(mat_bone_gold)
	var st_dark := Geometry.begin(mat_bone_dark)

	# 10 costillas monumentales de estribor (popa y cintura):
	# - Las 4 de popa (x <= -20) emergen firmemente del arrecife SternReef y perforan la obra muerta bajo C3/C5 (bajo la borda).
	# - Las de cintura (x = -16.8..-7.8) acunan y muerden el pantoque inferior BAJO la borda de C1 (y <= 0.85) sin flotar en el aire ni invadir cubierta o bote.
	var rib_cradle_configs := [
		{"root": Vector3(-29.2, -5.6, 15.8), "mid": Vector3(-28.4, 2.75, 12.2), "tip": Vector3(-27.2, -0.85, 6.2), "r_base": 0.86, "r_tip": 0.22},
		{"root": Vector3(-26.2, -5.6, 16.5), "mid": Vector3(-25.4, 3.15, 12.5), "tip": Vector3(-24.2, -0.65, 6.1), "r_base": 0.90, "r_tip": 0.22},
		{"root": Vector3(-23.2, -5.6, 16.6), "mid": Vector3(-22.5, 3.30, 12.6), "tip": Vector3(-21.2, -0.55, 6.5), "r_base": 0.88, "r_tip": 0.22},
		{"root": Vector3(-20.0, -5.6, 16.2), "mid": Vector3(-19.5, 2.95, 12.4), "tip": Vector3(-18.6, -0.50, 7.6), "r_base": 0.84, "r_tip": 0.20},
		{"root": Vector3(-16.8, -5.6, 15.6), "mid": Vector3(-16.2, 2.05, 12.1), "tip": Vector3(-15.5, -0.45, 8.2), "r_base": 0.80, "r_tip": 0.19},
		{"root": Vector3(-13.8, -5.6, 15.0), "mid": Vector3(-13.6, 0.95, 11.7), "tip": Vector3(-13.4, -1.15, 8.5), "r_base": 0.74, "r_tip": 0.18},
		{"root": Vector3(-10.8, -5.7, 14.4), "mid": Vector3(-10.5, 0.15, 11.5), "tip": Vector3(-10.2, -1.55, 8.7), "r_base": 0.68, "r_tip": 0.17},
		{"root": Vector3(-7.8,  -5.8, 13.8), "mid": Vector3(-7.6, -0.35, 11.3), "tip": Vector3(-7.4, -1.85, 8.9), "r_base": 0.62, "r_tip": 0.16},
		# Contracostillas rotas mordiendo el forro exterior de babor-popa sin invadir suelo C4
		{"root": Vector3(-32.5, -5.6, -11.4), "mid": Vector3(-31.2, 1.55, -9.6), "tip": Vector3(-29.8, -0.55, -7.2), "r_base": 0.74, "r_tip": 0.18},
		{"root": Vector3(-28.5, -5.6, -11.2), "mid": Vector3(-27.6, 1.25, -10.1), "tip": Vector3(-26.8, -0.75, -8.8), "r_base": 0.66, "r_tip": 0.16},
	]
	for rib_i in range(rib_cradle_configs.size()):
		var cfg: Dictionary = rib_cradle_configs[rib_i]
		add_sculpted_rib_arch(st, cfg["root"], cfg["mid"], cfg["tip"], cfg["r_base"], cfg["r_tip"], 14, 10)
		_rib_curves_for_breach.append(cfg)
		# Percebes y algas en la zona mareal de cada costilla para anclaje marino real
		var p_sea := _eval_rib_quad(cfg["root"], cfg["mid"], cfg["tip"], 0.24)
		var out_dir := Vector3(0.0, 0.15, 1.0 if p_sea.z >= 0.0 else -1.0).normalized()
		PbrMaterialKit.add_barnacle_cluster(ribs_node, Vector3(p_sea.x, WreckStructure.SEA_HEIGHT + 0.22, p_sea.z) + out_dir * (float(cfg["r_base"]) * 0.45), out_dir, 5, 0.11, 820 + rib_i * 7)
		if rib_i % 2 == 0:
			PbrMaterialKit.add_kelp_strand(ribs_node, Vector3(p_sea.x, WreckStructure.SEA_HEIGHT + 0.08, p_sea.z) + out_dir * (float(cfg["r_base"]) * 0.42), Vector3(0.0, -1.0, out_dir.z * 0.2), 1.15, 0.20, 890 + rib_i)

	# Fragmentos de esternón / placa ósea encallados en el arrecife de estribor bajo las costillas
	for sx in [-26.0, -21.0, -15.5]:
		add_flanged_bone_tube(st_dark, [
			Vector3(sx - 1.8, -2.8, 13.8),
			Vector3(sx, -2.0, 13.1),
			Vector3(sx + 1.8, -2.6, 12.6),
		], 0.62, 0.34, 0.42, 0.24, 8, true, true)

	_commit_bone_mesh(ribs_node, "TitanicRibsMesh", st)
	_commit_bone_mesh(ribs_node, "SternumPlatesMesh", st_dark)

func build_spine_vertebrae() -> void:
	# Cuello cervical conectado al occipucio del cráneo y columna vertebral ondulante por todo el arrecife de popa
	var spine_node := Node3D.new()
	spine_node.name = "VertebraeSpine"
	add_child(spine_node)

	var st_gold := Geometry.begin(mat_bone_gold)
	var st_dark := Geometry.begin(mat_bone_dark)

	# Punto anatómico exacto del cóndilo occipital en espacio mundo para soldar el cuello al cráneo (perfil 3/4 marítimo)
	var neck_anchor := _skull_root.transform * Vector3(-3.65, 0.36, 0.0)
	var spine_curve := _sample_catmull([
		neck_anchor,
		neck_anchor + Vector3(-1.45, -1.15, 0.65),
		Vector3(-29.6, 0.45, 15.6),
		Vector3(-33.4, -0.85, 14.6),
		Vector3(-37.8, 0.75, 12.6),
		Vector3(-42.2, -1.25, 10.2),
		Vector3(-46.4, 0.25, 7.8),
		Vector3(-50.4, -3.20, 5.2),
	], 24)

	# Núcleo espinal articulado que se estrecha hacia la cola y se sumerge en las olas
	add_flanged_bone_tube(st_dark, spine_curve, 0.86, 0.78, 0.30, 0.28, 10, true, true, 0.08)

	for i in range(spine_curve.size() - 1):
		var pos := spine_curve[i]
		var fwd := (spine_curve[mini(i + 1, spine_curve.size() - 1)] - spine_curve[maxi(0, i - 1)]).normalized()
		var t := float(i) / float(spine_curve.size() - 1)
		var v_size := lerpf(2.25, 1.15, t)
		add_vertebra_segment(st_gold, pos, fwd, v_size)

	_commit_bone_mesh(spine_node, "CervicalNeckAndSpine", st_gold)
	_commit_bone_mesh(spine_node, "SpineCentrumCore", st_dark)

func build_bow_dragon_remains() -> void:
	# Segundo foco óseo mastodóntico en proa (arrecife norte bajo el trinquete/bauprés y costado estribor de proa)
	var bow_node := Node3D.new()
	bow_node.name = "BowDragonRemains"
	add_child(bow_node)

	var st_gold := Geometry.begin(mat_bone_gold)
	var st_dark := Geometry.begin(mat_bone_dark)

	# 5 enormes costillas pectorales ancladas profundamente en el arrecife norte (BowReef) mordiendo la obra muerta de babor
	for idx in range(5):
		var rx := 18.5 + float(idx) * 3.4
		var b_at := WreckStructure.get_beam_at(clampf(rx - 1.2, WreckStructure.STERN_X, WreckStructure.BOW_X))
		var root := Vector3(rx, -5.6, -14.8 - sin(float(idx) * 0.7) * 1.1)
		var mid := Vector3(rx - 0.5, 1.85 + (0.45 if idx == 2 else 0.0), -(b_at + 1.8))
		var tip := Vector3(rx - 1.1, -0.75, -maxf(2.4, b_at - 1.4))
		var r_base := 0.78 - float(idx) * 0.05
		add_sculpted_rib_arch(st_gold, root, mid, tip, r_base, 0.18, 12, 10)
		_rib_curves_for_breach.append({"root": root, "mid": mid, "tip": tip, "r_base": r_base, "r_tip": 0.18})

	# 3 grandes costillas de estribor en proa emergiendo del arrecife StbdBowCrag y mordiendo el casco bajo la amura de C7 (sin flotar)
	for s_idx in range(3):
		var sx := 17.6 + float(s_idx) * 3.5
		var outer_beam := WreckStructure.get_beam_at(sx)
		var s_root := Vector3(sx, -5.7, outer_beam + 3.4)
		var s_mid := Vector3(sx - 0.3, 0.75 - float(s_idx) * 0.10, outer_beam + 1.05)
		var s_tip := Vector3(sx - 0.6, -1.15, outer_beam - 0.95)
		add_sculpted_rib_arch(st_gold, s_root, s_mid, s_tip, 0.68, 0.16, 12, 10)
		_rib_curves_for_breach.append({"root": s_root, "mid": s_mid, "tip": s_tip, "r_base": 0.68, "r_tip": 0.16})

	# Esqueleto de ala colosal de dragón apoyado sobre BowReef (hombro hundido en la roca, dedos arqueándose hasta clavarse en el arrecife/agua)
	var shoulder := Vector3(25.8, -3.2, -13.2)
	var elbow := Vector3(29.2, 1.15, -12.6)
	var wrist := Vector3(31.8, 2.35, -10.4)
	add_flanged_bone_tube(st_dark, [shoulder, elbow, wrist], 0.82, 0.68, 0.56, 0.48, 10, true, true)
	# Cóndilo grueso de la muñeca alar
	add_flanged_bone_tube(st_gold, [wrist - Vector3(0.45, 0.15, 0.25), wrist + Vector3(0.45, 0.15, -0.25)], 0.76, 0.66, 0.66, 0.56, 10, true, true)

	var finger_tips: Array[Vector3] = [
		Vector3(36.8, -2.6, -6.2),
		Vector3(36.2, -2.9, -11.4),
		Vector3(34.2, -3.1, -15.6),
		Vector3(29.8, -3.2, -17.2),
	]
	for f_i in range(finger_tips.size()):
		var f_tip: Vector3 = finger_tips[f_i]
		var f_p1 := wrist.lerp(f_tip, 0.30) + Vector3(0.0, 1.45, 0.0)
		var f_p2 := wrist.lerp(f_tip, 0.66) + Vector3(0.0, 0.85, 0.0)
		var spar_pts := _sample_catmull([wrist, f_p1, f_p2, f_tip], 10)
		add_flanged_bone_tube(st_gold, spar_pts, 0.34 - float(f_i) * 0.03, 0.25, 0.07, 0.06, 8, true, true, 0.20)

	_commit_bone_mesh(bow_node, "BowRibsAndWingMesh", st_gold)
	_commit_bone_mesh(bow_node, "BowWingJointMesh", st_dark)

func _eval_rib_quad(root: Vector3, mid: Vector3, tip: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return (u * u) * root + (2.0 * u * t) * mid + (t * t) * tip

func _append_plank_breach(st_oak: SurfaceTool, st_dark: SurfaceTool, hit_x: float, deck_y: float, side: float, rib_r: float, seed_idx: int) -> void:
	# Altura real del forro en cada estación (HullBuilder: C1 termina en y=0.85, castillos C2/C3 en ~3.75)
	var hull_top := 3.55 if absf(hit_x) >= 13.8 else 0.66
	if deck_y > hull_top or deck_y < -3.0:
		return
	var fullness := 1.0 if deck_y >= -0.05 else lerpf(0.90, 1.0, clampf((deck_y + 3.05) / 3.0, 0.0, 1.0))
	var beam_here := WreckStructure.get_beam_at(hit_x) * fullness
	var z_skin := side * (beam_here + 0.02)
	var skin_pos := WreckStructure.get_world_pos(hit_x, deck_y, z_skin)
	var d_beam := (WreckStructure.get_beam_at(clampf(hit_x + 0.5, WreckStructure.STERN_X + 0.2, WreckStructure.BOW_X - 0.2)) - WreckStructure.get_beam_at(clampf(hit_x - 0.5, WreckStructure.STERN_X + 0.2, WreckStructure.BOW_X - 0.2)))
	var tan_x := Vector3(1.0, 0.0, side * d_beam).normalized()
	var outward := Vector3(-side * d_beam, 0.06, side).normalized()
	var up_v := Vector3(0.0, 1.0, 0.0)

	var hole_w := clampf(rib_r * 1.25, 0.34, 0.68)
	var hole_h := clampf(rib_r * 0.95, 0.24, 0.52)
	var max_dy_up := maxf(0.06, hull_top - deck_y)

	# 1. Grietas longitudinales pegadas al forro real (CERO marcos rectangulares tipo H flotando)
	for cr_sign: float in [-1.0, 1.0]:
		var y_off := clampf(cr_sign * 0.14, -hole_h, max_dy_up * 0.7)
		var cr0 := skin_pos + tan_x * (cr_sign * hole_w * 0.75) + up_v * y_off + outward * 0.015
		var cr1 := skin_pos + tan_x * (cr_sign * (hole_w * 2.10)) + up_v * (y_off * 1.15) + outward * 0.008
		Geometry.beam(st_dark, cr0, cr1, 0.065, 0.032, 0.28)
		var cr2 := skin_pos + tan_x * (cr_sign * hole_w * 0.65) - up_v * (hole_h * 0.55) + outward * 0.015
		var cr3 := skin_pos + tan_x * (cr_sign * (hole_w * 1.75)) - up_v * (hole_h * 0.72) + outward * 0.008
		Geometry.beam(st_dark, cr2, cr3, 0.055, 0.028, 0.24)

	# 2. Astillas y tracas de roble astilladas radialmente pegadas al casco (nunca sobrepasando la borda!)
	var plank_configs := [
		{"dx": -1.0, "dy":  0.52, "len": 0.92, "tilt":  0.14, "peel":  0.22, "w": 0.13},
		{"dx":  1.0, "dy":  0.40, "len": 0.86, "tilt": -0.16, "peel":  0.19, "w": 0.12},
		{"dx": -1.0, "dy": -0.40, "len": 0.96, "tilt": -0.16, "peel":  0.24, "w": 0.14},
		{"dx":  1.0, "dy": -0.52, "len": 0.84, "tilt":  0.18, "peel":  0.20, "w": 0.13},
		{"dx": -0.82, "dy":  0.15, "len": 0.74, "tilt":  0.10, "peel": -0.26, "w": 0.11},
		{"dx":  0.82, "dy": -0.22, "len": 0.72, "tilt": -0.12, "peel": -0.24, "w": 0.11},
	]
	for p_i in range(plank_configs.size()):
		var pc: Dictionary = plank_configs[p_i]
		var dx := float(pc["dx"])
		var dy := float(pc["dy"])
		var plen := float(pc["len"])
		var tilt := float(pc["tilt"])
		var peel := float(pc["peel"])
		var jitter := sin(float(seed_idx * 5 + p_i * 3)) * 0.06
		var y_base := clampf(dy * hole_h + jitter, -hole_h * 1.15, max_dy_up * 0.85)
		var y_tip := clampf(y_base + tilt * 0.28, -hole_h * 1.25, max_dy_up * 0.95)
		var pk0: Vector3 = skin_pos + tan_x * (dx * hole_w * 1.38) + up_v * y_base - outward * 0.01
		var pk1: Vector3 = skin_pos + tan_x * (dx * (hole_w * 0.34 - plen * 0.22)) + up_v * y_tip + outward * (peel + signf(peel) * absf(jitter))
		Geometry.beam(st_oak, pk0, pk1, float(pc["w"]), 0.040, 0.18)

func build_bone_hull_breach_splinters() -> void:
	# Impacto físico real de los huesos perforando el casco: tablones de roble astillados
	# anclados estrictamente sobre el forro existente (nunca en el aire por encima de la borda).
	var breach_node := Node3D.new()
	breach_node.name = "BoneHullBreachSplinters"
	add_child(breach_node)

	var mat_splinter: StandardMaterial3D = PbrMaterialKit.create_oak_furniture_pbr("#6d5235")
	mat_splinter.roughness = 0.92
	var mat_fracture: StandardMaterial3D = PbrMaterialKit.create_weathered_hull_pbr("#1d130c")
	mat_fracture.roughness = 0.98

	var zones := {
		"Hull": {
			"oak": Geometry.begin(mat_splinter),
			"dark": Geometry.begin(mat_fracture),
			"node_name": "BreachSplinters_Hull",
			"count": 0,
		},
		"AftFront": {
			"oak": Geometry.begin(mat_splinter),
			"dark": Geometry.begin(mat_fracture),
			"node_name": "BreachSplinters_AftFront",
			"count": 0,
		},
		"ForeFront": {
			"oak": Geometry.begin(mat_splinter),
			"dark": Geometry.begin(mat_fracture),
			"node_name": "BreachSplinters_ForeFront",
			"count": 0,
		},
	}

	for rib_idx in range(_rib_curves_for_breach.size()):
		var cfg: Dictionary = _rib_curves_for_breach[rib_idx]
		var r0: Vector3 = cfg["root"]
		var r1: Vector3 = cfg["mid"]
		var r2: Vector3 = cfg["tip"]
		var rb: float = float(cfg["r_base"])
		var rt: float = float(cfg["r_tip"])

		var prev_p := _eval_rib_quad(r0, r1, r2, 0.0)
		var prev_margin := absf(prev_p.z) - WreckStructure.get_beam_at(clampf(prev_p.x, WreckStructure.STERN_X, WreckStructure.BOW_X))
		for s in range(1, 33):
			var t := float(s) / 32.0
			var cur_p := _eval_rib_quad(r0, r1, r2, t)
			var cur_beam := WreckStructure.get_beam_at(cur_p.x)
			var cur_margin := absf(cur_p.z) - cur_beam
			if prev_margin > 0.0 and cur_margin <= 0.0 and cur_beam > 1.5:
				var alpha := prev_margin / maxf(0.0001, prev_margin - cur_margin)
				var t_hit := lerpf(float(s - 1) / 32.0, t, alpha)
				var hit_p := _eval_rib_quad(r0, r1, r2, t_hit)
				var side := 1.0 if hit_p.z >= 0.0 else -1.0
				var deck_y := hit_p.y - WreckStructure.get_list_height(hit_p.z)
				var wall_top := 3.55 if absf(hit_p.x) >= 13.8 else 0.66
				if deck_y >= -2.95 and deck_y <= wall_top:
					var rib_r := lerpf(rb, rt, t_hit)
					var zone_key := "Hull"
					if side > 0.0 and deck_y > 0.05:
						if hit_p.x >= -26.5 and hit_p.x <= -13.8:
							zone_key = "AftFront"
						elif hit_p.x >= 13.8:
							zone_key = "ForeFront"
					var zd: Dictionary = zones[zone_key]
					_append_plank_breach(zd["oak"], zd["dark"], hit_p.x, clampf(deck_y, -2.85, wall_top - 0.08), side, rib_r, rib_idx)
					zd["count"] = int(zd["count"]) + 1
				break
			prev_p = cur_p
			prev_margin = cur_margin

	for zk: String in zones.keys():
		var zd: Dictionary = zones[zk]
		if int(zd["count"]) == 0:
			continue
		var znode := Node3D.new()
		znode.name = zd["node_name"]
		breach_node.add_child(znode)
		var mi_splinters := _commit_bone_mesh(znode, zd["node_name"] + "_Oak", zd["oak"])
		mi_splinters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mi_bruise := _commit_bone_mesh(znode, zd["node_name"] + "_Bruise", zd["dark"])
		mi_bruise.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func build_distant_skeletal_spires() -> void:
	# Restos distantes del esqueleto descomunal emergiendo de escollos exteriores
	var distant_node := Node3D.new()
	distant_node.name = "DistantSkeletalSpires"
	add_child(distant_node)

	var st := Geometry.begin(mat_bone_dark)

	# Escollo noroeste (babor-popa lejano): arco caudal emergiendo en cresta y hundiéndose bajo las olas
	var nw_spine := _sample_catmull([
		Vector3(-37.5, -4.2, -15.5),
		Vector3(-32.8, 0.2, -17.0),
		Vector3(-27.2, 1.9, -16.0),
		Vector3(-23.0, -3.8, -14.6),
	], 12)
	add_flanged_bone_tube(st, nw_spine, 0.64, 0.54, 0.20, 0.18, 10, true, true, 0.08)
	for i in range(2, nw_spine.size() - 2, 2):
		var fwd := (nw_spine[i + 1] - nw_spine[i - 1]).normalized()
		add_vertebra_segment(st, nw_spine[i], fwd, 1.55)

	# Escollo sureste (estribor-proa lejano, muy lejos de la ruta del bote)
	var se_configs := [
		[Vector3(24.5, -4.6, 19.8), Vector3(26.2, 2.4, 18.4), Vector3(28.5, -1.2, 16.6)],
		[Vector3(28.5, -4.6, 20.6), Vector3(30.4, 2.0, 19.2), Vector3(32.5, -1.5, 17.4)],
	]
	for tri in se_configs:
		add_sculpted_rib_arch(st, tri[0], tri[1], tri[2], 0.68, 0.16, 10, 8)

	_commit_bone_mesh(distant_node, "DistantSpiresMesh", st)

static func _add_ringed_dragon_horn(st: SurfaceTool, points: Array[Vector3], rx_base: float, ry_base: float, rx_tip: float, ry_tip: float, sides: int = 12) -> void:
	## Esculpe cuernos dracónicos suaves con estrías anulares orgánicas y acanaladura dorsal (sin quiebros poligonales)
	if points.size() < 2:
		return
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in range(points.size()):
		var t := float(i) / float(points.size() - 1)
		var dir: Vector3
		if i == 0:
			dir = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			dir = (points[i] - points[i - 1]).normalized()
		else:
			dir = (points[i + 1] - points[i - 1]).normalized()
		if dir.length_squared() < 0.0001:
			dir = Vector3.RIGHT
		var side: Vector3
		if prev_side.length_squared() > 0.1:
			side = (prev_side - dir * prev_side.dot(dir)).normalized()
		if side.length_squared() < 0.01:
			var ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
			side = dir.cross(ref).normalized()
		prev_side = side
		var up := side.cross(dir).normalized()
		# Anillos de crecimiento queratínico pronunciados en base/zona media, afinados hacia la punta
		var taper := pow(1.0 - t, 0.82)
		var ring_ridge := 1.0 + 0.095 * sin(t * TAU * 8.5) * (1.0 - t * 0.65)
		var rx := lerpf(rx_tip, rx_base, taper) * ring_ridge
		var ry := lerpf(ry_tip, ry_base, taper) * ring_ridge
		var ring: Array[Vector3] = []
		for k in range(sides):
			var angle := TAU * float(k) / float(sides)
			var flute := 1.0 + 0.06 * cos(angle * 4.0 + t * 5.0) + 0.18 * maxf(0.0, sin(angle) - 0.45)
			ring.append(points[i] + side * (cos(angle) * rx * flute) + up * (sin(angle) * ry * flute))
		rings.append(ring)
	for i in range(rings.size() - 1):
		for k in range(sides):
			var kn := (k + 1) % sides
			_emit_quad_outward(st, rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k], float(i) / float(rings.size() - 1), float(k) / float(sides))
	var clast := points[points.size() - 1]
	var rlast: Array[Vector3] = rings[rings.size() - 1]
	for k in range(sides):
		_emit_tri_uv(st, clast, rlast[(k + 1) % sides], rlast[k], Vector2(1.0, float(k) / float(sides)))

static func add_sculpted_rib_arch(st: SurfaceTool, root: Vector3, mid: Vector3, tip: Vector3, r_base: float, r_tip: float, steps: int = 16, sides: int = 12) -> void:
	var pts: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var u := 1.0 - t
		pts.append(root * (u * u) + mid * (2.0 * u * t) + tip * (t * t))
	add_flanged_bone_tube(st, pts, r_base, r_base * 0.68, r_tip, r_tip * 0.74, sides, true, true, 0.24)

static func add_flanged_bone_tube(st: SurfaceTool, points: Array[Vector3], rx_base: float, ry_base: float, rx_tip: float, ry_tip: float, sides: int = 10, cap_start: bool = true, cap_end: bool = true, ridge_boost: float = 0.14) -> void:
	if points.size() < 2:
		return
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in range(points.size()):
		var t := float(i) / float(points.size() - 1)
		var dir: Vector3
		if i == 0:
			dir = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			dir = (points[i] - points[i - 1]).normalized()
		else:
			dir = (points[i + 1] - points[i - 1]).normalized()
		if dir.length_squared() < 0.0001:
			dir = Vector3.RIGHT

		var side: Vector3
		if prev_side.length_squared() > 0.1:
			side = (prev_side - dir * prev_side.dot(dir)).normalized()
		if side.length_squared() < 0.01:
			var ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
			side = dir.cross(ref).normalized()
		prev_side = side
		var up := side.cross(dir).normalized()

		var rx := lerpf(rx_base, rx_tip, t)
		var ry := lerpf(ry_base, ry_tip, t)
		var ring: Array[Vector3] = []
		for k in range(sides):
			var angle := TAU * float(k) / float(sides)
			# Perfil óseo ligeramente aquillado en dorsal/ventral para silueta orgánica
			var keel := 1.0 + ridge_boost * maxf(0.0, absf(sin(angle)) - 0.5)
			ring.append(points[i] + side * (cos(angle) * rx) + up * (sin(angle) * ry * keel))
		rings.append(ring)

	for i in range(rings.size() - 1):
		for k in range(sides):
			var kn := (k + 1) % sides
			_emit_quad_outward(st, rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k], float(i) / float(rings.size() - 1), float(k) / float(sides))

	if cap_start:
		var c0 := points[0]
		for k in range(sides):
			_emit_tri_uv(st, c0, rings[0][k], rings[0][(k + 1) % sides], Vector2(0.0, float(k) / float(sides)))
	if cap_end:
		var clast := points[points.size() - 1]
		var rlast: Array[Vector3] = rings[rings.size() - 1]
		for k in range(sides):
			_emit_tri_uv(st, clast, rlast[(k + 1) % sides], rlast[k], Vector2(1.0, float(k) / float(sides)))

static func add_vertebra_segment(st: SurfaceTool, pos: Vector3, forward: Vector3, size: float) -> void:
	var fwd := forward.normalized() if forward.length_squared() > 0.001 else Vector3.RIGHT
	var side := fwd.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.FORWARD
	var up := side.cross(fwd).normalized()

	# Anillo articular vertebral en reloj de arena (epífisis ensanchadas)
	add_flanged_bone_tube(st, [
		pos - fwd * (size * 0.26),
		pos,
		pos + fwd * (size * 0.26),
	], size * 0.44, size * 0.40, size * 0.42, size * 0.38, 10, true, true, 0.12)

	# Proceso espinoso dorsal ancho y curvado hacia atrás como vela fósil
	add_flanged_bone_tube(st, [
		pos + up * (size * 0.22),
		pos + up * (size * 0.92) - fwd * (size * 0.24),
		pos + up * (size * 1.48) - fwd * (size * 0.62),
	], size * 0.24, size * 0.12, size * 0.04, 0.04, 7, false, true, 0.28)

	# Procesos transversos arqueados hacia abajo como raíces costales
	for s in [-1.0, 1.0]:
		add_flanged_bone_tube(st, [
			pos,
			pos + side * (s * size * 0.42) - up * (size * 0.10),
			pos + side * (s * size * 0.68) - up * (size * 0.46) - fwd * (size * 0.14),
		], size * 0.16, size * 0.12, size * 0.04, 0.04, 6, false, true)

static func _emit_quad_outward(st: SurfaceTool, c00: Vector3, c01: Vector3, c11: Vector3, c10: Vector3, u0: float, v0: float) -> void:
	_emit_tri_uv(st, c00, c01, c11, Vector2(u0, v0))
	_emit_tri_uv(st, c00, c11, c10, Vector2(u0 + 0.1, v0 + 0.1))

static func _emit_tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uv_base: Vector2) -> void:
	st.set_uv(uv_base)
	st.add_vertex(a)
	st.set_uv(uv_base + Vector2(0.15, 0.0))
	st.add_vertex(b)
	st.set_uv(uv_base + Vector2(0.15, 0.15))
	st.add_vertex(c)

static func _sample_catmull(pts: Array[Vector3], total_samples: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if pts.size() < 2:
		return pts
	for s in range(total_samples + 1):
		var u := float(s) / float(total_samples) * float(pts.size() - 1)
		var i := clampi(int(floor(u)), 0, pts.size() - 2)
		var t := u - float(i)
		var p0 := pts[maxi(0, i - 1)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(pts.size() - 1, i + 2)]
		var t2 := t * t
		var t3 := t2 * t
		var p := 0.5 * (
			(2.0 * p1)
			+ (-p0 + p2) * t
			+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
			+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
		)
		out.append(p)
	return out

static func _commit_bone_mesh(parent: Node3D, node_name: String, st: SurfaceTool) -> MeshInstance3D:
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	parent.add_child(mi)
	mi.create_trimesh_collision()
	return mi
