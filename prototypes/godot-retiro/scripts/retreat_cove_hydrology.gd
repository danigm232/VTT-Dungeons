class_name RetreatCoveHydrology
extends RefCounted

# ==============================================================================
# EXP01-R3: HIDROLOGÍA COSTERA, RÍO/CASCADA Y SENDA OCCIDENTAL DEL RETIRO
# Resuelve de forma física, topográfica y coherente 3D↔2D:
# 1. Senda de la costa oeste tallada en la cornisa basáltica (anotación roja)
# 2. Río de montaña desde el interior y cascada multi-chorro (anotación azul)
# 3. Evaluación paramétrica de la laguna costera unificada con zonas profundas
#    (anotación naranja) compartida entre malla de playa, colisiones y agua.
# ==============================================================================

const SceneEnhancer = preload("res://scripts/retreat_scene_enhancer.gd")
const TempleAndCliffs = preload("res://scripts/retreat_temple_and_cliffs.gd")
const WaterKit = preload("res://water/river_waterfall_kit.gd")
const RailingKit = preload("res://architecture/railing_builder.gd")

# ------------------------------------------------------------------------------
# 1. CONTRATO PARAMÉTRICO DE LA SENDA COSTERA OESTE (ANOTACIÓN ROJA)
#    Conecta el extremo oeste de la playa/pleamar-low (-21, 84.2) con la cornisa
#    costera de WestCoastContinuity hasta bordear el cabo noroeste (-112, 49).
# ------------------------------------------------------------------------------
static func eval_west_coastal_trail(wx: float) -> Dictionary:
	var t := clampf((-21.0 - wx) / 91.0, 0.0, 1.0)
	# Curva natural pegada a la cornisa marítima del promontorio oeste
	var trail_z := 84.2 - smoothstep(-21.0, -54.0, wx) * 16.5 - smoothstep(-54.0, -112.0, wx) * 20.5 + sin(t * PI * 2.2) * 1.6
	# Sube suavemente desde la playa (0.90m) a una cornisa erosionada (3.2..5.0m) y rodea el cabo bajando a 2.2m
	var rise := smoothstep(0.0, 0.38, t)
	var cape_drop := smoothstep(0.68, 1.0, t)
	var trail_y := lerpf(0.92, 4.85, rise) - cape_drop * 2.45 + sin(t * PI * 3.0) * 0.22
	var half_w := lerpf(2.35, 1.65, smoothstep(0.15, 0.85, t))
	return {
		"t": t,
		"z": trail_z,
		"y": trail_y,
		"half_w": half_w
	}

# ------------------------------------------------------------------------------
# 2. CONTRATO PARAMÉTRICO DEL RÍO DE MONTAÑA (ANOTACIÓN AZUL)
#    Desciende desde la cordillera interior NO (z=-120) por el valle entre el
#    cabo oeste y el pinar del Retiro hasta la cornisa de la cascada (x=19.5, z=55.5)
#    sin invadir los puntos navegables de pleamar-high (x=4.3..11.9, z=40.6..43.3).
# ------------------------------------------------------------------------------
static func eval_river_center_x(wz: float) -> float:
	# Polilínea suave interpolada con curvatura fluvial orgánica
	var pts: Array[Vector2] = [
		Vector2(-128.0, -54.0),
		Vector2(-96.0, -32.0),
		Vector2(-62.0, -14.0),
		Vector2(-26.0, 0.5),
		Vector2(6.0, 11.5),
		Vector2(26.0, 15.8),
		Vector2(42.0, 18.4),
		Vector2(57.5, 19.6)
	]
	if wz <= pts[0].x:
		return pts[0].y
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		if wz <= b.x:
			var u := clampf((wz - a.x) / maxf(0.001, b.x - a.x), 0.0, 1.0)
			var s := u * u * (3.0 - 2.0 * u)
			return lerpf(a.y, b.y, s) + sin(wz * 0.075) * 1.15 * smoothstep(54.0, 20.0, wz)
	return pts[pts.size() - 1].y

static func eval_river_surface_y(wz: float) -> float:
	# Perfil longitudinal continuo desde el valle volcánico interior (z=-114, y=35.6m) hasta el labio de la cascada (z=56.2, y=19.65m),
	# 100 % sincronizado con el terreno esculpido de IslandHinterlandContinuity y con luz limpia bajo el puente (z=44.2, y=21.02m).
	if wz <= 0.0:
		var tu := clampf(-wz / 114.0, 0.0, 1.0)
		return lerpf(26.20, 35.60, pow(tu, 0.88))
	var t := clampf(wz / 56.2, 0.0, 1.0)
	var upper_y := lerpf(26.20, 23.30, smoothstep(0.0, 0.56, t))
	var gorge_y := lerpf(upper_y, 21.02, smoothstep(0.54, 0.78, t))
	var lip_y := lerpf(gorge_y, 19.65, smoothstep(0.78, 1.0, t))
	var bridge_dip := exp(-pow((wz - 44.2) / 3.8, 2.0)) * 0.30
	return lip_y - bridge_dip + sin(wz * 0.22) * 0.04

static func eval_river_channel_factor(wx: float, wz: float) -> Dictionary:
	if wz < -126.0 or wz > 58.0:
		return {"weight": 0.0, "bank": 0.0, "cx": 19.6}
	var cx := eval_river_center_x(wz)
	var dist := absf(wx - cx)
	var half_w := lerpf(3.4, 2.5, smoothstep(-90.0, 48.0, wz))
	var active := smoothstep(-124.0, -104.0, wz) * (1.0 - smoothstep(55.5, 58.0, wz))
	var w := (1.0 - smoothstep(half_w * 0.45, half_w * 1.35, dist)) * active
	var bank := (1.0 - smoothstep(half_w * 0.9, half_w * 2.8, dist)) * active
	return {"weight": w, "bank": bank, "cx": cx}

# ------------------------------------------------------------------------------
# 3. CONTRATO PARAMÉTRICO DE LA LAGUNA COSTERO-INTERIOR UNIFICADA (ANOTACIÓN NARANJA)
#    Une la poza superior bajo la cascada (x=19.5, z=66) con la laguna inferior
#    (x=24.5, z=98) mediante un canal abierto con orillas someras y fosa profunda
#    (-4.2m), respetando el camino seco pleamar-low (x<=12.8 en z=93.5) y la playa
#    de paso hacia el muelle/Z2 (z>=104.8).
# ------------------------------------------------------------------------------
static func eval_unified_lagoon(wx: float, wz: float) -> Dictionary:
	# Tres lóbulos solapados que forman un único lago costero orgánico sin paredes divisorias:
	# A) Poza de caída de la cascada (norte, bajo el escarpe z=60..76)
	var d_north := Vector2((wx - 19.6) / 10.6, (wz - 68.5) / 10.5).length()
	# B) Canal central abierto (donde antes estaba el tapón rocoso naranja, z=74..92)
	var d_mid := Vector2((wx - 21.8) / 8.8, (wz - 83.2) / 11.4).length()
	# C) Ensenada sur de la laguna junto a Z2 y playa (acceso gradual caminable/buceable)
	var d_south := Vector2((wx - 24.4) / 8.2, (wz - 96.4) / 8.4).length()

	var lobe_n := 1.0 - smoothstep(0.42, 1.08, d_north)
	var lobe_m := 1.0 - smoothstep(0.38, 1.06, d_mid)
	var lobe_s := 1.0 - smoothstep(0.40, 1.08, d_south)
	var bowl := clampf(maxf(lobe_n, maxf(lobe_m, lobe_s)), 0.0, 1.0)

	# Zonas profundas claramente diferenciadas y continuas de norte a sur (fosa de la cascada + canal profundo central + ensenada sur)
	var deep_n := 1.0 - smoothstep(0.0, 0.88, Vector2((wx - 19.6) / 7.8, (wz - 70.0) / 10.2).length())
	var deep_m := 1.0 - smoothstep(0.0, 0.88, Vector2((wx - 22.0) / 6.4, (wz - 83.2) / 11.4).length())
	var deep_s := 1.0 - smoothstep(0.0, 0.80, Vector2((wx - 24.8) / 5.8, (wz - 96.4) / 5.8).length())
	var deep_core := clampf(maxf(deep_n, maxf(deep_m, deep_s)), 0.0, 1.0)

	# Guardia estricta del sendero seco pleamar-low (puntos test en (12.1, 93.5), (8.6, 97.2), (5.6, 99.2))
	# y del paso seco playa -> muelle -> escalera Z2 (wz >= 104.2)
	var west_path_guard := smoothstep(12.8, 15.6, wx) if wz > 88.0 else 1.0
	var south_path_guard := 1.0 - smoothstep(103.6, 106.0, wz)
	var guard := west_path_guard * south_path_guard
	return {
		"bowl": bowl * guard,
		"deep_core": deep_core * guard,
		"raw_bowl": bowl
	}

# ------------------------------------------------------------------------------
# 3B. DESAGÜE COSTERA DE LA LAGUNA HACIA EL MAR (EXP01-R3 FASE 1.3)
#     Arroyo mareal natural (1.7m de ancho) que conecta el borde SE de la laguna
#     (27.8, 100.4) con la ensenada turquesa (30.8, 113.0), respetando el muelle
#     (x<=27.55), la playa central (17.5, 104.5), pleamar-low y la escalera Z2.
# ------------------------------------------------------------------------------
static func eval_lagoon_outlet(wx: float, wz: float) -> Dictionary:
	if wz < 99.0 or wz > 114.5 or wx < 24.5 or wx > 35.5:
		return {"weight": 0.0, "bank": 0.0, "cx": 29.8}
	var t := clampf((wz - 100.2) / 12.8, 0.0, 1.0)
	var cx := lerpf(27.8, 30.8, smoothstep(0.0, 1.0, t)) + sin(t * PI * 1.6) * 0.65
	var half_w := lerpf(1.15, 1.45, t)
	var dist := absf(wx - cx)
	var active := smoothstep(99.2, 101.0, wz) * (1.0 - smoothstep(112.4, 114.2, wz))
	var w := (1.0 - smoothstep(half_w * 0.45, half_w * 1.25, dist)) * active
	var bank := (1.0 - smoothstep(half_w * 0.90, half_w * 2.15, dist)) * active
	return {"weight": w, "bank": bank, "cx": cx}

static func build_lagoon_outlet_crossing(builder: Node3D, parent: Node3D, rng: RandomNumberGenerator) -> void:
	var outlet_root := Node3D.new()
	outlet_root.name = "LagoonTidalOutlet"
	parent.add_child(outlet_root)

	var tex_basalt: Texture2D = builder.call("_load_tex", "basalt-coastal-albedo-v1.webp")
	var norm_rock: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	var mat_wet_stone: StandardMaterial3D = builder.call("_make_textured_mat", Color("#566064"), 0.48, 0.03, tex_basalt, 0.25, true, norm_rock, 0.78)
	var mat_wood: Material = builder.get("mat_wood_dark")
	var mat_plunge := WaterKit.create_plunge_foam_material()

	# A) Cantos húmedos y orillas pedregosas encauzando el desagüe natural
	var rock_mesh := SceneEnhancer.make_basalt_outcrop_mesh(613)
	var rock_xf: Array[Transform3D] = []
	var rock_col: Array[Color] = []
	var tones: Array[Color] = [Color("#5a6466"), Color("#4b5558"), Color("#68706e")]
	for ri in range(14):
		var wz := lerpf(101.2, 112.0, float(ri) / 13.0)
		var ov := eval_lagoon_outlet(29.8, wz)
		var cx: float = float(ov["cx"])
		if absf(wz - 108.8) < 1.35:
			continue
		for side_v in [-1.0, 1.0]:
			var side: float = float(side_v)
			var rx := cx + side * rng.randf_range(1.25, 1.75)
			var rsc := Vector3(rng.randf_range(0.55, 1.05), rng.randf_range(0.32, 0.62), rng.randf_range(0.50, 0.95))
			var rbas := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.1, 0.1))).scaled(rsc)
			rock_xf.append(Transform3D(rbas, Vector3(rx, -0.08, wz)))
			rock_col.append(tones[rng.randi() % tones.size()])
	if not rock_xf.is_empty():
		var mm_or: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_LagoonOutletStones", rock_mesh, mat_wet_stone, rock_xf, rock_col)
		mm_or.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		outlet_root.add_child(mm_or)

	# B) Pasarela rústica de madera desgastada y lajas sobre el arroyo en el paso Z2 <-> muelle (z=108.8)
	#    Con colisión física caminable continua para que el tránsito por la playa sea 100% seco y fluido.
	var ov_b := eval_lagoon_outlet(29.8, 108.8)
	var bx: float = float(ov_b["cx"])
	var bridge_node := Node3D.new()
	bridge_node.name = "LagoonOutletFootbridge"
	bridge_node.position = Vector3(bx, 0.42, 108.8)
	outlet_root.add_child(bridge_node)
	for ab_v in [-1.65, 1.65]:
		var ab_x: float = float(ab_v)
		builder.call("_create_box_prop", bridge_node, "OutletBridgeAbutment_%d" % int(ab_x > 0.0), Vector3(ab_x, -0.24, 0.0), Vector3(0.75, 0.65, 2.35), mat_wet_stone)
	for beam_v in [-0.72, 0.0, 0.72]:
		var beam_z: float = float(beam_v)
		builder.call("_create_box_prop", bridge_node, "OutletBridgeStringer_%d" % int((beam_z + 1.0) * 10), Vector3(0.0, -0.05, beam_z), Vector3(3.85, 0.16, 0.22), mat_wood)
	for pli in range(9):
		var px := lerpf(-1.52, 1.52, float(pli) / 8.0)
		var plank: MeshInstance3D = builder.call("_create_box_prop", bridge_node, "OutletBridgePlank_%d" % pli, Vector3(px, 0.08, 0.0), Vector3(0.32, 0.06, 2.15), mat_wood)
		plank.rotation.y = rng.randf_range(-0.025, 0.025)
	var b_sb := StaticBody3D.new()
	b_sb.name = "OutletFootbridgeWalkBody"
	var b_cs := CollisionShape3D.new()
	var b_sh := BoxShape3D.new()
	b_sh.size = Vector3(3.95, 0.22, 2.25)
	b_cs.shape = b_sh
	b_cs.position = Vector3(0.0, 0.02, 0.0)
	b_sb.add_child(b_cs)
	bridge_node.add_child(b_sb)

	# C) Espuma mareal suave donde el desagüe de la laguna desemboca en la cala
	var mouth_foam := MeshInstance3D.new()
	mouth_foam.name = "LagoonOutletMouthFoam"
	var mp := PlaneMesh.new()
	mp.size = Vector2(4.2, 4.8)
	mouth_foam.mesh = mp
	mouth_foam.material_override = mat_plunge
	mouth_foam.position = Vector3(30.8, -0.31, 112.3)
	mouth_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outlet_root.add_child(mouth_foam)

# ------------------------------------------------------------------------------
# 4. CONSTRUCCIÓN DE LA SENDA COSTERA OESTE (ANOTACIÓN ROJA)
# ------------------------------------------------------------------------------
static func build_west_coastal_trail_details(builder: Node3D, parent: Node3D, rng: RandomNumberGenerator) -> void:
	var trail_root := Node3D.new()
	trail_root.name = "WestCoastalTrailContinuity"
	parent.add_child(trail_root)

	var tex_basalt: Texture2D = builder.call("_load_tex", "basalt-coastal-albedo-v1.webp")
	var tex_earth: Texture2D = builder.call("_load_tex", "earth.webp")
	var norm_rock: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")

	var mat_slab: StandardMaterial3D = builder.call("_make_textured_mat", Color("#cbbca0"), 0.88, 0.02, tex_basalt if tex_basalt else tex_earth, 0.28, true, norm_rock, 0.48)
	var mat_curb: StandardMaterial3D = builder.call("_make_textured_mat", Color("#767e82"), 0.86, 0.02, tex_basalt, 0.24, true, norm_rock, 0.72)
	var mat_wood: Material = builder.get("mat_wood_dark")
	var mat_rope: Material = builder.call("_make_mat", Color("#a28864"), 0.92, 0.0)

	# A) Cinta continua de tierra compactada / grava erosionada sobre la cornisa tallada
	var st_path := SurfaceTool.new()
	st_path.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat_tread: StandardMaterial3D = builder.call("_make_textured_mat", Color.WHITE, 0.92, 0.0, tex_earth if tex_earth else tex_basalt, 0.26, true, norm_rock, 0.34)
	mat_tread.vertex_color_use_as_albedo = true
	mat_tread.vertex_color_is_srgb = true
	mat_tread.cull_mode = BaseMaterial3D.CULL_DISABLED

	var steps := 48
	var prev_l := Vector3.ZERO
	var prev_c := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var col_center := Color("#bfa884")
	var col_edge := Color("#796e5c")
	var col_cape := Color("#8a8376")
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var wx := lerpf(-21.5, -108.0, u)
		var tr := eval_west_coastal_trail(wx)
		var wz: float = float(tr["z"])
		var hw: float = float(tr["half_w"]) * 0.82
		# Tangente aproximada para anchura perpendicular a la curva
		var tr2 := eval_west_coastal_trail(wx - 1.5)
		var dir2 := Vector2(-1.5, float(tr2["z"]) - wz).normalized()
		var perp := Vector2(-dir2.y, dir2.x)

		var p_l_xz := Vector2(wx, wz) - perp * hw
		var p_r_xz := Vector2(wx, wz) + perp * hw
		var y_c: float = maxf(float(tr["y"]), float(builder.call("_eval_west_coast_y", wx, wz))) + 0.08
		var y_l: float = maxf(float(tr["y"]) - 0.08, float(builder.call("_eval_west_coast_y", p_l_xz.x, p_l_xz.y))) + 0.02
		var y_r: float = maxf(float(tr["y"]) - 0.12, float(builder.call("_eval_west_coast_y", p_r_xz.x, p_r_xz.y))) + 0.02
		# Al arrancar en la playa (x > -27), coser exactamente con la cota de PleamarCoveBeach
		if wx > -27.5:
			var beach_w := smoothstep(-27.5, -21.5, wx)
			var by: float = float(builder.call("_eval_cove_beach_sample", wx, wz)["wy"]) + 0.06
			y_c = lerpf(y_c, by, beach_w)
			y_l = lerpf(y_l, by - 0.04, beach_w)
			y_r = lerpf(y_r, by - 0.06, beach_w)

		var cur_l := Vector3(p_l_xz.x, y_l, p_l_xz.y)
		var cur_c := Vector3(wx, y_c, wz)
		var cur_r := Vector3(p_r_xz.x, y_r, p_r_xz.y)
		if i > 0:
			var cc := col_center.lerp(col_cape, smoothstep(0.55, 1.0, u))
			var ce := col_edge.lerp(Color("#5b5e5d"), smoothstep(0.55, 1.0, u))
			var uv0 := float(i - 1) * 0.45
			var uv1 := float(i) * 0.45
			builder.call("_emit_quad_up_st", st_path, prev_l, prev_c, cur_c, cur_l, ce, cc, cc, ce, Vector2(0.0, uv0), Vector2(0.5, uv0), Vector2(0.5, uv1), Vector2(0.0, uv1))
			builder.call("_emit_quad_up_st", st_path, prev_c, prev_r, cur_r, cur_c, cc, ce, ce, cc, Vector2(0.5, uv0), Vector2(1.0, uv0), Vector2(1.0, uv1), Vector2(0.5, uv1))
		prev_l = cur_l
		prev_c = cur_c
		prev_r = cur_r

	st_path.generate_normals()
	var tread_mi := MeshInstance3D.new()
	tread_mi.name = "WestCoastalTrailRibbon"
	tread_mi.mesh = st_path.commit()
	tread_mi.material_override = mat_tread
	tread_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail_root.add_child(tread_mi)
	# EXP01-R3 Fase 1.1: Colisión física real y continua en toda la senda costera (tramo jugable y cornisa)
	tread_mi.create_trimesh_collision()

	# B) Lajas planas desgastadas + bordillo rocoso marítimo + postes/cabo en el tramo inicial expuesto
	var slab_xf: Array[Transform3D] = []
	var slab_col: Array[Color] = []
	var curb_xf: Array[Transform3D] = []
	var curb_col: Array[Color] = []
	var slab_tones: Array[Color] = [Color("#d2c4a8"), Color("#bfb298"), Color("#c7baa0"), Color("#aba08c")]
	var curb_tones: Array[Color] = [Color("#7a8286"), Color("#666e72"), Color("#899092")]
	var post_pts: Array[Vector3] = [Vector3(-22.6, 0.90, 83.8)]

	for si in range(36):
		var wx := lerpf(-23.0, -101.0, float(si) / 35.0)
		var tr := eval_west_coastal_trail(wx)
		var wz: float = float(tr["z"])
		var wy: float = maxf(float(tr["y"]), float(builder.call("_eval_west_coast_y", wx, wz))) + 0.08
		if wx > -27.5:
			wy = lerpf(wy, float(builder.call("_eval_cove_beach_sample", wx, wz)["wy"]) + 0.06, smoothstep(-27.5, -21.5, wx))
		var tr2 := eval_west_coastal_trail(wx - 1.5)
		var yaw := atan2(-1.5, float(tr2["z"]) - wz)
		var sbas := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), yaw + rng.randf_range(-0.22, 0.22), rng.randf_range(-0.04, 0.04))).scaled(Vector3(rng.randf_range(0.95, 1.45), 0.14, rng.randf_range(0.75, 1.15)))
		slab_xf.append(Transform3D(sbas, Vector3(wx + rng.randf_range(-0.25, 0.25), wy, wz + rng.randf_range(-0.25, 0.25))))
		slab_col.append(slab_tones[rng.randi() % slab_tones.size()])

		# Piedras bajas de contención en el borde marítimo (+Z) y talud interior (-Z)
		if si % 2 == 0:
			var sea_sc := Vector3(rng.randf_range(0.70, 1.25), rng.randf_range(0.45, 0.78), rng.randf_range(0.65, 1.10))
			var cbas := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.1, 0.1))).scaled(sea_sc)
			curb_xf.append(Transform3D(cbas, Vector3(wx, wy - 0.14, wz + float(tr["half_w"]) * 0.86)))
			curb_col.append(curb_tones[rng.randi() % curb_tones.size()])
		if si % 3 == 1:
			var in_sc := Vector3(rng.randf_range(0.95, 1.65), rng.randf_range(0.70, 1.30), rng.randf_range(0.85, 1.40))
			var ibas := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))).scaled(in_sc)
			curb_xf.append(Transform3D(ibas, Vector3(wx, wy + 0.10, wz - float(tr["half_w"]) * 1.05)))
			curb_col.append(curb_tones[rng.randi() % curb_tones.size()])

		# Postes náuticos con cabo en los primeros 40m de la cornisa expuesta (conectando visualmente con CovePost_7)
		if si >= 1 and si <= 16 and si % 2 == 0:
			post_pts.append(Vector3(wx, wy, wz + float(tr["half_w"]) * 0.76))

	var slab_mesh := BoxMesh.new()
	slab_mesh.size = Vector3(1.0, 1.0, 1.0)
	var mm_slabs: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_WestCoastalTrailSlabs", slab_mesh, mat_slab, slab_xf, slab_col)
	mm_slabs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail_root.add_child(mm_slabs)

	var curb_mesh := SceneEnhancer.make_basalt_outcrop_mesh(409)
	var mm_curb: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_WestCoastalTrailCurbs", curb_mesh, mat_curb, curb_xf, curb_col)
	mm_curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	trail_root.add_child(mm_curb)

	for pi in range(1, post_pts.size()):
		var pp := post_pts[pi]
		builder.call("_create_cylinder", trail_root, "WestTrailPost_%d" % pi, pp + Vector3(0.0, 0.44, 0.0), 0.075, 0.92, mat_wood)
		var prev_p := post_pts[pi - 1]
		var mid_p := (prev_p + pp) * 0.5 + Vector3(0.0, 0.68, 0.0)
		var rope: MeshInstance3D = builder.call("_create_box_prop", trail_root, "WestTrailRope_%d" % pi, mid_p, Vector3(0.045, 0.045, prev_p.distance_to(pp)), mat_rope)
		rope.rotation.y = atan2(pp.x - prev_p.x, pp.z - prev_p.z)
		SceneEnhancer.add_segment_barrier(trail_root, prev_p, pp, 0.22, 1.45)

	# Hito de piedra (cairn) donde la senda pasa de barandilla rústica a vereda salvaje rodeando el cabo
	var cairn_tr := eval_west_coastal_trail(-62.5)
	var cairn_base := Vector3(-62.5, float(cairn_tr["y"]), float(cairn_tr["z"]) - 1.25)
	for ci in range(4):
		var stn := MeshInstance3D.new()
		stn.name = "WestCapeCairn_%d" % ci
		stn.mesh = curb_mesh
		stn.material_override = mat_curb
		var rsc := lerpf(0.56, 0.22, float(ci) / 3.0)
		stn.position = cairn_base + Vector3(0.0, 0.16 + float(ci) * 0.26, 0.0)
		stn.scale = Vector3(rsc, rsc * 0.62, rsc * 0.92)
		stn.rotation.y = float(ci) * 1.15
		trail_root.add_child(stn)
	# Límite natural rocoso al oeste del cairn (-65.5m) para proteger el fin del tramo 3D jugable sin cortar la silueta visual
	var end_tr := eval_west_coastal_trail(-65.5)
	var end_pos := Vector3(-65.5, float(end_tr["y"]), float(end_tr["z"]))
	SceneEnhancer.add_segment_barrier(trail_root, end_pos + Vector3(0.0, 0.0, -2.4), end_pos + Vector3(0.0, 0.0, 2.4), 0.35, 1.8)

# ------------------------------------------------------------------------------
# 5. RÍO DE MONTAÑA + CASCADA MULTI-CHORRO + POZA DE ESPUMA (ANOTACIÓN AZUL)
# ------------------------------------------------------------------------------
static func build_river_and_waterfall(builder: Node3D, parent: Node3D, rng: RandomNumberGenerator) -> void:
	var hydro_root := Node3D.new()
	hydro_root.name = "RetiroRiverAndWaterfall"
	parent.add_child(hydro_root)

	var tex_basalt: Texture2D = builder.call("_load_tex", "basalt-coastal-albedo-v1.webp")
	var tex_limestone: Texture2D = builder.call("_load_tex", "limestone-v3.webp")
	var norm_rock: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	# Familia basáltica húmeda y musgosa equilibrada con la roca del acantilado Babylon (sin bloques oscuros ni reflejos plásticos)
	var mat_wet_cliff: StandardMaterial3D = builder.call("_make_textured_mat", Color("#7c827b"), 0.56, 0.01, tex_basalt, 0.24, true, norm_rock, 0.78)
	var mat_moss_boulder: StandardMaterial3D = builder.call("_make_textured_mat", Color("#768470"), 0.58, 0.01, tex_basalt, 0.26, true, norm_rock, 0.74)
	var mat_gorge_wall: StandardMaterial3D = builder.call("_make_textured_mat", Color.WHITE, 0.80, 0.01, tex_basalt, 0.22, true, norm_rock, 0.76)
	mat_gorge_wall.vertex_color_use_as_albedo = true
	mat_gorge_wall.vertex_color_is_srgb = true
	mat_gorge_wall.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_bridge_stone: StandardMaterial3D = builder.call("_make_textured_mat", Color("#b8ad95"), 0.82, 0.02, tex_limestone if tex_limestone else tex_basalt, 0.34, true, norm_rock, 0.56)
	var mat_bridge_coping: StandardMaterial3D = builder.call("_make_textured_mat", Color("#c6bca6"), 0.78, 0.02, tex_limestone if tex_limestone else tex_basalt, 0.38, true, norm_rock, 0.48)
	var mat_river := WaterKit.create_river_material(norm_rock, {"flow_speed": 1.25, "foam_intensity": 0.88})
	mat_river.set_shader_parameter("spillway_fade", true)
	var mat_waterfall_core := WaterKit.create_waterfall_material(norm_rock, {"flow_speed": 1.85, "foam_intensity": 0.78, "layer_opacity": 0.94, "billow_amp": 0.22, "ledge_v": 0.46, "edge_softness": 0.14, "is_outer": false, "render_priority": 0})
	var mat_waterfall_lip := WaterKit.create_waterfall_material(norm_rock, {"flow_speed": 1.65, "foam_intensity": 0.82, "layer_opacity": 0.90, "billow_amp": 0.10, "ledge_v": 0.46, "edge_softness": 0.16, "is_outer": true, "render_priority": 1})
	var mat_waterfall_veil := WaterKit.create_waterfall_material(norm_rock, {"flow_speed": 2.25, "foam_intensity": 0.82, "layer_opacity": 0.42, "billow_amp": 0.30, "ledge_v": 0.46, "edge_softness": 0.20, "is_outer": true, "render_priority": 2})
	var mat_waterfall_rebound := WaterKit.create_waterfall_material(norm_rock, {"flow_speed": 2.45, "foam_intensity": 0.88, "layer_opacity": 0.56, "billow_amp": 0.24, "ledge_v": 0.12, "edge_softness": 0.24, "is_outer": true, "render_priority": 2})
	var mat_waterfall_side := WaterKit.create_waterfall_material(norm_rock, {"flow_speed": 1.60, "foam_intensity": 0.74, "layer_opacity": 0.66, "billow_amp": 0.14, "ledge_v": 0.48, "edge_softness": 0.22, "is_outer": true, "render_priority": 1})
	var mat_boil_dome := WaterKit.create_plunge_boil_dome_material()
	var mat_plunge := WaterKit.create_plunge_foam_material({"foam_intensity": 0.88})

	# A) Garganta basáltica húmeda y estratificada envolviendo orgánicamente la cascada (cierre continuo sin huecos ni prismas negros)
	var wet_wall := Node3D.new()
	wet_wall.name = "WaterfallWetBasaltSpillway"
	hydro_root.add_child(wet_wall)
	var block_mesh := SceneEnhancer.make_basalt_outcrop_mesh(521)
	var spillway_blocks := [
		# Flancos húmedos escalonados continuos integrados suavemente al acantilado oeste (sin prismas planos ni rendijas negras)
		[Vector3(14.0, 14.2, 55.6), Vector3(4.2, 4.4, 4.4), Vector3(-5.0, 26.0, 6.0)],
		[Vector3(13.2, 9.6, 56.2), Vector3(4.8, 5.2, 4.8), Vector3(4.0, 10.0, -4.0)],
		[Vector3(12.6, 4.2, 56.9), Vector3(5.2, 5.6, 5.0), Vector3(5.0, 18.0, -5.0)],
		[Vector3(11.4, 9.2, 54.8), Vector3(4.2, 7.6, 4.4), Vector3(2.0, 14.0, -3.0)],
		[Vector3(25.2, 14.4, 56.4), Vector3(3.9, 6.4, 3.7), Vector3(6.0, -24.0, -6.0)],
		[Vector3(25.0, 5.8, 57.6), Vector3(4.3, 6.8, 4.0), Vector3(-4.0, -14.0, 5.0)],
		# Fondo rocoso húmedo remetido detrás de la columna volumétrica (sin puntas atravesando la cortina de agua!)
		[Vector3(19.6, 8.2, 53.9), Vector3(9.4, 9.6, 3.2), Vector3(4.0, 6.0, -2.0)],
		[Vector3(19.6, 9.8, 55.6), Vector3(5.2, 2.0, 2.2), Vector3(14.0, -6.0, 3.0)],
		[Vector3(15.6, 5.2, 56.2), Vector3(2.8, 3.4, 2.1), Vector3(8.0, 22.0, -5.0)],
		[Vector3(23.5, 5.6, 56.3), Vector3(2.8, 3.4, 2.1), Vector3(-6.0, -26.0, 4.0)],
		# Hombros musgosos del labio superior acanalado (bajos y redondeados: guían el agua SIN formar barra negra transversal!)
		[Vector3(14.8, 19.2, 54.6), Vector3(3.1, 2.1, 2.9), Vector3(5.0, 18.0, 6.0)],
		[Vector3(24.4, 19.3, 54.8), Vector3(3.1, 2.2, 2.9), Vector3(-4.0, -24.0, -5.0)],
		# Cantos musgosos húmedos enmarcando las márgenes de la poza (canal central despejado para el domo de ebullición)
		[Vector3(13.2, -0.30, 61.6), Vector3(3.4, 2.8, 3.0), Vector3(5.0, 34.0, -4.0)],
		[Vector3(14.4, -0.72, 64.5), Vector3(2.5, 1.7, 2.3), Vector3(-4.0, -16.0, 5.0)],
		[Vector3(25.6, -0.22, 62.2), Vector3(3.3, 3.0, 3.0), Vector3(4.0, -42.0, 3.0)],
		[Vector3(24.4, -0.76, 65.2), Vector3(2.3, 1.6, 2.1), Vector3(-3.0, 18.0, -4.0)],
		# Contrafuertes geológicos naturales bajo los estribos del puente
		[Vector3(14.4, 19.4, 47.4), Vector3(2.4, 2.2, 2.4), Vector3(-5.0, -28.0, 4.0)],
		[Vector3(23.2, 19.6, 47.2), Vector3(2.6, 2.4, 2.5), Vector3(-4.0, 20.0, -4.0)],
	]
	for sbi in range(spillway_blocks.size()):
		var sb: Array = spillway_blocks[sbi]
		var bm := MeshInstance3D.new()
		bm.name = "WaterfallRock_%d" % sbi
		bm.mesh = block_mesh
		bm.material_override = mat_wet_cliff if sbi < 10 else mat_moss_boulder
		bm.position = sb[0]
		bm.scale = sb[1]
		bm.rotation_degrees = sb[2]
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		wet_wall.add_child(bm)

	# B) Curso de río continuo bajando desde las montañas interiores NO (z=-114 -> z=56.2) con lecho rocoso húmedo integrado
	var st_riv := SurfaceTool.new()
	st_riv.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bed := SurfaceTool.new()
	st_bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_steps := 92
	var river_pts: Array[Vector3] = []
	for ri in range(r_steps + 1):
		var wz := lerpf(-114.0, 56.2, float(ri) / float(r_steps))
		var wx := eval_river_center_x(wz)
		var wy := _sample_river_bed_y(builder, wx, wz)
		river_pts.append(Vector3(wx, wy, wz))

	# Suavizar perfil longitudinal manteniendo garganta limpia bajo el puente (z=44.2, y~21.05) y descenso monotónico
	for _pass in range(2):
		for ri in range(1, river_pts.size() - 1):
			var p := river_pts[ri]
			p.y = (river_pts[ri - 1].y + p.y * 2.0 + river_pts[ri + 1].y) * 0.25
			river_pts[ri] = p
	for ri in range(river_pts.size() - 2, -1, -1):
		if river_pts[ri].y < river_pts[ri + 1].y + 0.035:
			river_pts[ri].y = river_pts[ri + 1].y + 0.035

	var boulder_xf: Array[Transform3D] = []
	var boulder_col: Array[Color] = []
	var b_tones: Array[Color] = [Color("#9aa498"), Color("#8d9692"), Color("#a6aca2"), Color("#869882")]
	var v_accum := 0.0
	var prev_c_edge := Color(0.16, 0.0, 0.0, 0.28)
	var prev_c_q := Color(0.0, 0.0, 0.0, 0.72)
	var prev_c_mid := Color(0.0, 0.0, 0.0, 0.94)
	var prev_pl := Vector3.ZERO
	var prev_pr := Vector3.ZERO
	var prev_perp_saved := Vector2.RIGHT
	var prev_hw_saved := 3.4
	for ri in range(river_pts.size()):
		var p := river_pts[ri]
		var next_p := river_pts[mini(river_pts.size() - 1, ri + 1)]
		var prev_p := river_pts[maxi(0, ri - 1)]
		if ri > 0:
			v_accum += p.distance_to(prev_p) * 0.22
		var dir2 := Vector2(next_p.x - prev_p.x, next_p.z - prev_p.z).normalized()
		var perp := Vector2(-dir2.y, dir2.x)
		var half_w := lerpf(3.4, 2.45, smoothstep(-105.0, 44.0, p.z))
		if p.z > 48.0:
			half_w = lerpf(2.45, 3.55, smoothstep(48.0, 56.2, p.z))
		var p_l := Vector3(p.x - perp.x * half_w, p.y - 0.05, p.z - perp.y * half_w)
		var p_r := Vector3(p.x + perp.x * half_w, p.y - 0.05, p.z + perp.y * half_w)

		if ri > 0:
			var prev_perp := prev_perp_saved
			var prev_hw := prev_hw_saved
			var pl0 := prev_pl
			var pr0 := prev_pr
			var v_prev := v_accum - p.distance_to(prev_p) * 0.22
			var slope_foam := clampf((prev_p.y - p.y) / maxf(0.4, p.distance_to(prev_p)) * 2.2, 0.0, 0.85)
			var lip_accel := smoothstep(49.5, 56.2, p.z)
			var mid_rock_w := 0.0
			for rz_m in [14.0, 26.5, 35.5, 49.5, 54.0]:
				mid_rock_w = maxf(mid_rock_w, exp(-pow((p.z - float(rz_m)) * 0.45, 2.0)) * 0.78)
			var c_edge := Color(clampf(slope_foam * 0.65 + 0.16, 0.0, 1.0), lip_accel, 0.0, 0.28)
			var c_q := Color(clampf(slope_foam * 0.85 + mid_rock_w * 0.55, 0.0, 1.0), lip_accel, 0.0, 0.72)
			var c_mid := Color(clampf(slope_foam + mid_rock_w, 0.0, 1.0), lip_accel, 0.0, 0.94)
			# Fundir la lámina con la coronación de la cascada sin una arista transversal.
			c_edge.a *= 1.0 - smoothstep(53.8, 55.65, p.z)
			c_q.a *= 1.0 - smoothstep(54.1, 55.95, p.z)
			c_mid.a *= 1.0 - smoothstep(54.4, 56.2, p.z)
			var pq_l0 := pl0.lerp(prev_p, 0.5) + Vector3(0.0, 0.02, 0.0)
			var pq_r0 := prev_p.lerp(pr0, 0.5) + Vector3(0.0, 0.02, 0.0)
			var pq_l1 := p_l.lerp(p, 0.5) + Vector3(0.0, 0.02, 0.0)
			var pq_r1 := p.lerp(p_r, 0.5) + Vector3(0.0, 0.02, 0.0)
			builder.call("_emit_quad_up_st", st_riv, pl0, pq_l0, pq_l1, p_l, prev_c_edge, prev_c_q, c_q, c_edge, Vector2(0.0, v_prev), Vector2(0.25, v_prev), Vector2(0.25, v_accum), Vector2(0.0, v_accum))
			builder.call("_emit_quad_up_st", st_riv, pq_l0, prev_p, p, pq_l1, prev_c_q, prev_c_mid, c_mid, c_q, Vector2(0.25, v_prev), Vector2(0.5, v_prev), Vector2(0.5, v_accum), Vector2(0.25, v_accum))
			builder.call("_emit_quad_up_st", st_riv, prev_p, pq_r0, pq_r1, p, prev_c_mid, prev_c_q, c_q, c_mid, Vector2(0.5, v_prev), Vector2(0.75, v_prev), Vector2(0.75, v_accum), Vector2(0.5, v_accum))
			builder.call("_emit_quad_up_st", st_riv, pq_r0, pr0, p_r, pq_r1, prev_c_q, prev_c_edge, c_edge, c_q, Vector2(0.75, v_prev), Vector2(1.0, v_prev), Vector2(1.0, v_accum), Vector2(0.75, v_accum))
			prev_c_edge = c_edge
			prev_c_q = c_q
			prev_c_mid = c_mid

			if p.z > -115.0:
				var bed_hw := half_w * 1.54
				var prev_bhw := prev_hw * 1.54
				var b_l0 := Vector3(prev_p.x - prev_perp.x * prev_bhw, prev_p.y - 0.42, prev_p.z - prev_perp.y * prev_bhw)
				var b_r0 := Vector3(prev_p.x + prev_perp.x * prev_bhw, prev_p.y - 0.42, prev_p.z + prev_perp.y * prev_bhw)
				var b_l1 := Vector3(p.x - perp.x * bed_hw, p.y - 0.42, p.z - perp.y * bed_hw)
				var b_r1 := Vector3(p.x + perp.x * bed_hw, p.y - 0.42, p.z + perp.y * bed_hw)
				var b_c0 := Vector3(prev_p.x, prev_p.y - 0.24, prev_p.z)
				var b_c1 := Vector3(p.x, p.y - 0.24, p.z)
				var bc_in := Color("#304142")
				var bc_out := Color("#54645a")
				builder.call("_emit_quad_up_st", st_bed, b_l0, b_c0, b_c1, b_l1, bc_out, bc_in, bc_in, bc_out, Vector2(0.0, v_prev), Vector2(0.5, v_prev), Vector2(0.5, v_accum), Vector2(0.0, v_accum))
				builder.call("_emit_quad_up_st", st_bed, b_c0, b_r0, b_r1, b_c1, bc_in, bc_out, bc_out, bc_in, Vector2(0.5, v_prev), Vector2(1.0, v_prev), Vector2(1.0, v_accum), Vector2(0.5, v_accum))
		prev_pl = p_l
		prev_pr = p_r
		prev_perp_saved = perp
		prev_hw_saved = half_w

		if ri % 2 == 0 and (p.z < 41.2 or p.z > 47.4):
			for side_v in [-1.0, 1.0]:
				var side: float = float(side_v)
				var bx: float = p.x + perp.x * (half_w * side * rng.randf_range(0.95, 1.38))
				var bz: float = p.z + perp.y * (half_w * side * rng.randf_range(0.95, 1.38))
				var bsc := Vector3(rng.randf_range(0.85, 1.85), rng.randf_range(0.55, 1.25), rng.randf_range(0.80, 1.65))
				var bbas := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))).scaled(bsc)
				boulder_xf.append(Transform3D(bbas, Vector3(bx, p.y - 0.22, bz)))
				boulder_col.append(b_tones[rng.randi() % b_tones.size()])

	st_bed.generate_normals()
	var bed_mi := MeshInstance3D.new()
	bed_mi.name = "MountainRiverBed"
	bed_mi.mesh = st_bed.commit()
	var bed_mat: StandardMaterial3D = builder.call("_make_textured_mat", Color.WHITE, 0.65, 0.03, tex_basalt, 0.25, true, norm_rock, 0.78)
	bed_mat.vertex_color_use_as_albedo = true
	bed_mat.vertex_color_is_srgb = true
	bed_mi.material_override = bed_mat
	bed_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hydro_root.add_child(bed_mi)

	st_riv.generate_normals()
	var river_mi := MeshInstance3D.new()
	river_mi.name = "MountainRiverStream"
	river_mi.mesh = st_riv.commit()
	river_mi.material_override = mat_river
	river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river_mi.add_to_group("river_water_fx")
	hydro_root.add_child(river_mi)

	# B2) Cañón rocoso 3D esculpido a cielo abierto a ambos lados del río (z=10..56.2) + talud musgoso tras RusticStair_A5RidgeW
	# Sustituye por completo la antigua lámina fina de piedra heredada y sella cualquier hueco oscuro tras la escalera.
	_build_river_gorge_canyon_walls(builder, hydro_root, river_pts, mat_gorge_wall, rng)

	# Rocas húmedas parcialmente sumergidas en el cauce y en el labio de la cascada rompiendo la corriente en espuma viva
	for in_rz in [14.0, 22.5, 29.5, 36.2, 41.0, 48.8, 52.8, 54.6]:
		var rx_c := eval_river_center_x(float(in_rz)) + rng.randf_range(-0.95, 0.95)
		var ry_c := _sample_river_bed_y(builder, rx_c, float(in_rz))
		var rsc := Vector3(rng.randf_range(0.75, 1.38), rng.randf_range(0.42, 0.82), rng.randf_range(0.72, 1.28))
		boulder_xf.append(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(rsc), Vector3(rx_c, ry_c - 0.16, float(in_rz))))
		boulder_col.append(Color("#7c8c84"))

	if not boulder_xf.is_empty():
		var rb_mat: StandardMaterial3D = builder.call("_make_textured_mat", Color.WHITE, 0.54, 0.01, tex_basalt, 0.25, true, norm_rock, 0.80)
		rb_mat.vertex_color_use_as_albedo = true
		rb_mat.vertex_color_is_srgb = true
		var mm_rb: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_RiverbankWetBoulders", block_mesh, rb_mat, boulder_xf, boulder_col)
		mm_rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hydro_root.add_child(mm_rb)

	# C) Fase 4 (AAA): Cruce arquitectónico unificado Escalera A5RidgeW -> Estribo Este -> Puente de piedra y roble -> Rellano Oeste -> Peldaños -> pleamar-high
	var mat_wood_dark: Material = builder.get("mat_wood_dark")
	var mat_iron: Material = builder.get("mat_iron")
	var mat_rope: Material = builder.call("_make_mat", Color("#d2bc93"), 0.88, 0.0)
	var bridge_root := Node3D.new()
	bridge_root.name = "MountainStreamWoodenBridge"
	hydro_root.add_child(bridge_root)
	var bridge_y := 22.74
	var bridge_p := Vector3(18.85, bridge_y, 44.2)
	var span_x := 6.50
	var deck_w := 2.70

	# 1) Estribos de sillería caliza (coherentes con las escaleras del Retiro, nunca monolitos negros) empotrados bajo el tablero
	for b_side_v in [-3.35, 3.35]:
		var b_side: float = float(b_side_v)
		var is_east := b_side > 0.0
		var abut_x := bridge_p.x + b_side
		# Fundación maciza bajando hasta la garganta rocosa (sin huecos)
		builder.call("_create_box_prop", bridge_root, "StreamBridgeAbutment_%d" % int(is_east), Vector3(abut_x, bridge_y - 2.35, bridge_p.z), Vector3(1.85, 4.40, deck_w + 0.45), mat_bridge_stone)
		# Repisa de apoyo superior al ras del tablero + murete bajo de sillería
		builder.call("_create_box_prop", bridge_root, "StreamBridgeAbutmentCap_%d" % int(is_east), Vector3(abut_x, bridge_y - 0.12, bridge_p.z), Vector3(2.05, 0.24, deck_w + 0.58), mat_bridge_coping)
		# Ménsulas de piedra bajo las vigas maestras
		for cz in [-0.96, 0.96]:
			builder.call("_create_box_prop", bridge_root, "StreamBridgeCorbel_%d_%d" % [int(is_east), int(cz > 0.0)], Vector3(abut_x - signf(b_side) * 0.92, bridge_y - 0.65, bridge_p.z + cz), Vector3(0.55, 0.65, 0.34), mat_bridge_stone)

	# 2) Rellano este de enlace limpio con RusticStair_A5RidgeW (x=22.1..23.3, y=22.74)
	builder.call("_create_box_prop", bridge_root, "StreamBridgeEastLanding", Vector3(22.65, bridge_y - 0.12, bridge_p.z), Vector3(1.45, 0.24, deck_w + 0.20), mat_bridge_coping)
	builder.call("_create_box_prop", bridge_root, "StreamBridgeEastFoundation", Vector3(22.65, bridge_y - 2.25, bridge_p.z), Vector3(1.55, 4.05, deck_w + 0.30), mat_bridge_stone)

	# 3) Rellano oeste (x=14.30..15.65, y=22.74) + 5 peldaños curvos de sillería enlazando con pleamar-high (12.25, 21.28, 43.55)
	builder.call("_create_box_prop", bridge_root, "StreamBridgeWestLanding", Vector3(14.90, bridge_y - 0.12, bridge_p.z), Vector3(1.55, 0.24, deck_w + 0.24), mat_bridge_coping)
	builder.call("_create_box_prop", bridge_root, "StreamBridgeWestFoundation", Vector3(14.90, bridge_y - 2.40, bridge_p.z), Vector3(1.75, 4.40, deck_w + 0.40), mat_bridge_stone)
	var step_start := Vector3(14.30, bridge_y, 44.20)
	var step_end := Vector3(12.25, 21.28, 43.55)
	var w_dir := (step_end - step_start)
	var w_yaw := atan2(w_dir.x, w_dir.z)
	for wsi in range(5):
		var st_t := (float(wsi) + 0.5) / 5.0
		var sp := step_start.lerp(step_end, st_t)
		var step_h := (bridge_y - 21.28) / 5.0 + 0.18
		var step_box: MeshInstance3D = builder.call("_create_box_prop", bridge_root, "StreamBridgeWestStep_%d" % wsi, Vector3(sp.x, sp.y - step_h * 0.5, sp.z), Vector3(deck_w + 0.08, step_h, 0.62), mat_bridge_coping if wsi % 2 == 0 else mat_bridge_stone)
		step_box.rotation.y = w_yaw
		var sub_box: MeshInstance3D = builder.call("_create_box_prop", bridge_root, "StreamBridgeWestStepBase_%d" % wsi, Vector3(sp.x, sp.y - 1.45, sp.z), Vector3(deck_w + 0.20, 2.50, 0.68), mat_bridge_stone)
		sub_box.rotation.y = w_yaw

	# 4) 3 vigas maestras + 4 riostras diagonales + bordillos laterales de roble con herrajes
	for beam_z_v in [-0.96, 0.0, 0.96]:
		var beam_z: float = float(beam_z_v)
		builder.call("_create_box_prop", bridge_root, "StreamBridgeBeam_%d" % int((beam_z + 1.0) * 10), bridge_p + Vector3(0.0, -0.15, beam_z), Vector3(span_x + 0.40, 0.26, 0.24), mat_wood_dark)
	for br_s in [-1.0, 1.0]:
		for br_z in [-0.96, 0.96]:
			var strut: MeshInstance3D = builder.call("_create_box_prop", bridge_root, "StreamBridgeStrut", bridge_p + Vector3(float(br_s) * 2.15, -0.68, float(br_z)), Vector3(1.75, 0.17, 0.17), mat_wood_dark)
			strut.rotation.z = float(br_s) * 0.48
	for curb_s in [-1.0, 1.0]:
		builder.call("_create_box_prop", bridge_root, "StreamBridgeCurb_%d" % int(curb_s > 0.0), bridge_p + Vector3(0.0, 0.08, float(curb_s) * (deck_w * 0.5 - 0.08)), Vector3(span_x, 0.12, 0.16), mat_wood_dark)

	# 5) 16 tablones desgastados de roble con ligera curvatura arqueada (MultiMesh)
	var plank_xfs: Array[Transform3D] = []
	var plank_cols: Array[Color] = []
	var plank_tones: Array[Color] = [Color("#7c6248"), Color("#6d553e"), Color("#856a4f"), Color("#614b37")]
	for pi in range(16):
		var px := lerpf(-3.05, 3.05, float(pi) / 15.0)
		var arch_y := sin(float(pi) / 15.0 * PI) * 0.08
		var p_bas := Basis.from_euler(Vector3(0.0, rng.randf_range(-0.014, 0.014), rng.randf_range(-0.008, 0.008))).scaled(Vector3(0.38, 0.09, deck_w - 0.04))
		plank_xfs.append(Transform3D(p_bas, bridge_p + Vector3(px, 0.01 + arch_y, rng.randf_range(-0.02, 0.02))))
		plank_cols.append(plank_tones[pi % plank_tones.size()])
	var plank_mesh := BoxMesh.new()
	plank_mesh.size = Vector3.ONE
	var plank_mat: StandardMaterial3D = StandardMaterial3D.new()
	plank_mat.vertex_color_use_as_albedo = true
	plank_mat.vertex_color_is_srgb = true
	plank_mat.roughness = 0.88
	var mm_planks: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_StreamBridgePlanks", plank_mesh, plank_mat, plank_xfs, plank_cols)
	mm_planks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	bridge_root.add_child(mm_planks)

	# 6) Barandillas modulares continuas sobre el puente, ambos rellanos y los peldaños oeste (enlazando limpio sin huecos)
	for rz_s in [-1.0, 1.0]:
		var rz := bridge_p.z + float(rz_s) * (deck_w * 0.5 + 0.08)
		var r_pts: Array[Vector3] = [
			Vector3(12.45, 21.38, 43.62 + float(rz_s) * (deck_w * 0.5 + 0.08)),
			Vector3(14.35, bridge_y + 0.02, rz),
			Vector3(15.65, bridge_y + 0.04, rz),
			Vector3(17.75, bridge_y + 0.09, rz),
			Vector3(19.95, bridge_y + 0.09, rz),
			Vector3(22.15, bridge_y + 0.04, rz),
		]
		RailingKit.build_railing_run(bridge_root, "StreamBridgeRail_%s" % ("N" if rz_s < 0.0 else "S"), r_pts, mat_wood_dark, mat_iron, mat_rope, {
			"post_radius": 0.068, "top_height": 0.94, "mid_height": 0.48, "sag": 0.042, "add_collision": true
		})

	# D) Cascada Volumétrica 3D AAA + Rotura Física en Repisa Media + Domo de Ebullición + Vapor Volumétrico FBM
	var lip_y: float = river_pts[river_pts.size() - 1].y
	# Labio de desborde volumétrico grueso con fundido alfa suave (cero línea de corte horizontal)
	var spillway_lip := _build_waterfall_spillway_lip(Vector3(19.6, lip_y + 0.04, 53.6), Vector3(19.6, lip_y - 1.95, 57.0), 6.2, 5.2, mat_waterfall_lip)
	spillway_lip.add_to_group("river_water_fx")
	hydro_root.add_child(spillway_lip)

	# 1. Columna principal volumétrica 3D (sección semicircular con espesor real 1.45->1.95m visible desde -30°..+30°)
	var vol_core := _build_volumetric_waterfall_column(
		"WaterfallStream_Main",
		Vector3(19.6, lip_y - 0.15, 55.65),
		Vector3(19.6, lip_y * 0.50, 58.55),
		Vector3(19.6, -1.55, 61.90),
		5.20, 6.80, 1.45, 1.95, mat_waterfall_core, 0.10
	)
	vol_core.add_to_group("river_water_fx")
	hydro_root.add_child(vol_core)

	# 2. Manto exterior turbulento 3D de agua aireada envolviendo el núcleo con oleadas descendentes
	var vol_veil := _build_volumetric_waterfall_column(
		"WaterfallStream_Veil",
		Vector3(19.6, lip_y - 0.15, 56.10),
		Vector3(19.6, lip_y * 0.50, 59.15),
		Vector3(19.6, -1.55, 62.65),
		5.75, 7.65, 1.70, 2.25, mat_waterfall_veil, 0.18
	)
	vol_veil.add_to_group("river_water_fx")
	hydro_root.add_child(vol_veil)

	# 3. Tres penachos parabólicos 3D de rebote físico donde el torrente golpea la repisa media (y~10.2m) y salta hacia delante
	var rebound_specs := [
		["WaterfallLedgeRebound_C", Vector3(19.6, lip_y * 0.52, 58.65), Vector3(19.6, lip_y * 0.36, 61.35), Vector3(19.6, -1.30, 63.35), 2.85, 4.10, 0.72, 1.05],
		["WaterfallLedgeRebound_W", Vector3(17.5, lip_y * 0.50, 58.50), Vector3(17.1, lip_y * 0.33, 60.95), Vector3(16.9, -1.30, 62.75), 1.65, 2.45, 0.55, 0.82],
		["WaterfallLedgeRebound_E", Vector3(21.7, lip_y * 0.51, 58.55), Vector3(22.1, lip_y * 0.34, 61.05), Vector3(22.3, -1.30, 62.85), 1.60, 2.40, 0.55, 0.82],
	]
	for rb in rebound_specs:
		var rb_mi := _build_volumetric_waterfall_column(str(rb[0]), rb[1], rb[2], rb[3], float(rb[4]), float(rb[5]), float(rb[6]), float(rb[7]), mat_waterfall_rebound, 0.24)
		rb_mi.add_to_group("river_water_fx")
		hydro_root.add_child(rb_mi)

	# 4. Dos cascadas laterales volumétricas abrazando los escalones húmedos de la garganta (no cintas finas separadas)
	var side_specs := [
		["WaterfallStream_West", Vector3(16.3, lip_y - 0.45, 55.85), Vector3(16.05, lip_y * 0.47, 58.65), Vector3(15.90, -1.45, 61.75), 1.85, 2.55, 0.75, 1.05],
		["WaterfallStream_East", Vector3(22.8, lip_y - 0.35, 55.90), Vector3(23.10, lip_y * 0.48, 58.80), Vector3(23.25, -1.45, 61.90), 1.75, 2.45, 0.75, 1.05],
	]
	for sc in side_specs:
		var wf_mi := _build_volumetric_waterfall_column(str(sc[0]), sc[1], sc[2], sc[3], float(sc[4]), float(sc[5]), float(sc[6]), float(sc[7]), mat_waterfall_side, 0.14)
		wf_mi.add_to_group("river_water_fx")
		hydro_root.add_child(wf_mi)

	# E) Domo 3D elevado de ebullición hidráulica + Poza de espuma expansiva + 4 capas VFX físicas (vapor FBM ascendente, bruma alta y chorros balísticos)
	var boil_dome := _build_plunge_boil_dome(Vector3(19.6, -0.14, 62.55), 5.10, 1.32, 3.65, mat_boil_dome)
	boil_dome.add_to_group("tide_foam")
	boil_dome.add_to_group("river_water_fx")
	hydro_root.add_child(boil_dome)

	var plunge_mi := MeshInstance3D.new()
	plunge_mi.name = "WaterfallPlungeFoam"
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.6, 14.2)
	pm.subdivide_width = 12
	pm.subdivide_depth = 12
	plunge_mi.mesh = pm
	plunge_mi.material_override = mat_plunge
	plunge_mi.position = Vector3(19.5, 0.04, 63.1)
	plunge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plunge_mi.add_to_group("tide_foam")
	plunge_mi.add_to_group("river_water_fx")
	hydro_root.add_child(plunge_mi)

	var impact_vfx := WaterKit.create_impact_vfx(hydro_root, Vector3(19.6, 0.14, 62.5), 7.8, {
		"particle_count": 34, "drop_count": 64, "mist_intensity": 0.58, "quality_profile": "medium", "is_plunge": true
	})
	impact_vfx.add_to_group("tide_foam")
	# Explosión secundaria de vapor y finas ráfagas de rocío en la repisa media donde rompe el torrente
	var mid_splash := WaterKit.create_impact_vfx(hydro_root, Vector3(19.6, lip_y * 0.49, 59.3), 5.4, {
		"particle_count": 16, "drop_count": 28, "mist_intensity": 0.48, "quality_profile": "medium", "is_plunge": false
	})
	mid_splash.name = "WaterfallMidLedgeVFX"

	WaterKit.attach_spatial_water_audio(hydro_root, Vector3(18.5, 22.8, 36.0), Vector3(19.6, 10.5, 59.2), Vector3(19.5, 0.2, 62.5))

	# F) Sonido ambiental 3D localizado para la cascada y el arroyo de montaña (EXP01-R3 Fase 1.2)
	var wf_audio := AudioStreamPlayer3D.new()
	wf_audio.name = "WaterfallAmbientAudio3D"
	wf_audio.position = Vector3(19.5, 4.2, 62.0)
	wf_audio.unit_size = 11.0
	wf_audio.max_distance = 62.0
	wf_audio.volume_db = -12.0
	wf_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	wf_audio.set_meta("audio_source_kind", "waterfall_3d")
	var riv_audio := AudioStreamPlayer3D.new()
	riv_audio.name = "MountainRiverAudio3D"
	riv_audio.position = Vector3(16.5, 23.8, 34.0)
	riv_audio.unit_size = 7.0
	riv_audio.max_distance = 40.0
	riv_audio.volume_db = -17.0
	riv_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	riv_audio.set_meta("audio_source_kind", "river_3d")
	if DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy":
		var gen_wf := AudioStreamGenerator.new()
		gen_wf.mix_rate = 22050.0
		gen_wf.buffer_length = 0.25
		wf_audio.stream = gen_wf
		var gen_rv := AudioStreamGenerator.new()
		gen_rv.mix_rate = 22050.0
		gen_rv.buffer_length = 0.25
		riv_audio.stream = gen_rv
	hydro_root.add_child(wf_audio)
	hydro_root.add_child(riv_audio)
	builder.set("_waterfall_audio_3d", wf_audio)
	builder.set("_river_audio_3d", riv_audio)
	if wf_audio.stream != null and wf_audio.is_inside_tree():
		wf_audio.play()
	if riv_audio.stream != null and riv_audio.is_inside_tree():
		riv_audio.play()

static func pump_hydrology_audio(wf_player: AudioStreamPlayer3D, riv_player: AudioStreamPlayer3D, phase_state: Dictionary) -> void:
	var dt := 1.0 / 22050.0
	var p_wf := float(phase_state.get("wf", 0.0))
	var p_rv := float(phase_state.get("rv", 0.0))
	var seed_v := int(phase_state.get("seed", 1337))
	if is_instance_valid(wf_player) and wf_player.playing:
		var pb := wf_player.get_stream_playback() as AudioStreamGeneratorPlayback
		if pb:
			var avail := mini(pb.get_frames_available(), 512)
			var lp := float(phase_state.get("wf_lp", 0.0))
			for _i in range(avail):
				p_wf += dt
				seed_v = int((seed_v * 1103515245 + 12345) & 0x7fffffff)
				var wn := (float(seed_v) / 1073741824.0) - 1.0
				lp = lp * 0.84 + wn * 0.16
				var rumble := sin(p_wf * 92.0 + sin(p_wf * 2.1) * 2.5) * 0.14
				var s := (lp * 0.72 + rumble) * (0.24 + 0.04 * sin(p_wf * 1.3))
				pb.push_frame(Vector2(s, s * 0.96))
			phase_state["wf_lp"] = lp
	if is_instance_valid(riv_player) and riv_player.playing:
		var pb2 := riv_player.get_stream_playback() as AudioStreamGeneratorPlayback
		if pb2:
			var avail2 := mini(pb2.get_frames_available(), 512)
			var lp2 := float(phase_state.get("rv_lp", 0.0))
			for _j in range(avail2):
				p_rv += dt
				seed_v = int((seed_v * 1103515245 + 12345) & 0x7fffffff)
				var wn2 := (float(seed_v) / 1073741824.0) - 1.0
				lp2 = lp2 * 0.72 + wn2 * 0.28
				var babble := sin(p_rv * 480.0 + sin(p_rv * 7.4) * 3.0) * 0.08
				var s2 := (lp2 * 0.55 + babble) * (0.14 + 0.05 * sin(p_rv * 2.7))
				pb2.push_frame(Vector2(s2, s2))
			phase_state["rv_lp"] = lp2
	phase_state["wf"] = p_wf
	phase_state["rv"] = p_rv
	phase_state["seed"] = seed_v

static func _sample_river_bed_y(_builder: Node3D, _wx: float, wz: float) -> float:
	return eval_river_surface_y(wz)

static func _build_waterfall_spillway_lip(p_in: Vector3, p_out: Vector3, w_in: float, w_out: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_u := 14
	var segs_v := 10
	var grid: Array = []
	for iv in range(segs_v + 1):
		var v := float(iv) / float(segs_v)
		# Curva suave horizontal->vertical imitando la aceleración parabólica al rebasar la roca del labio
		var z_here := lerpf(p_in.z, p_out.z, sin(v * PI * 0.5))
		var y_here := lerpf(p_in.y, p_out.y, 1.0 - cos(v * PI * 0.5))
		var x_here := lerpf(p_in.x, p_out.x, v)
		var w_here := lerpf(w_in, w_out, v)
		var row: Array[Vector3] = []
		for iu in range(segs_u + 1):
			var u := float(iu) / float(segs_u)
			var ox := (u - 0.5) * w_here
			var arch := sin(u * PI) * 0.24 * v
			row.append(Vector3(x_here + ox, y_here, z_here + arch))
		grid.append(row)
	for iv in range(segs_v):
		var vf0 := float(iv) / float(segs_v)
		var vf1 := float(iv + 1) / float(segs_v)
		var v0 := vf0 * 0.16
		var v1 := vf1 * 0.16
		var a0 := smoothstep(0.0, 0.22, vf0) * (1.0 - smoothstep(0.48, 1.0, vf0))
		var a1 := smoothstep(0.0, 0.22, vf1) * (1.0 - smoothstep(0.48, 1.0, vf1))
		var ca := Color(0.5, vf0, 0.0, a0)
		var cb := Color(0.5, vf1, 0.0, a1)
		var ra: Array = grid[iv]
		var rb: Array = grid[iv + 1]
		for iu in range(segs_u):
			var u0 := float(iu) / float(segs_u)
			var u1 := float(iu + 1) / float(segs_u)
			st.set_uv(Vector2(u0, v0)); st.set_color(ca); st.add_vertex(ra[iu])
			st.set_uv(Vector2(u1, v0)); st.set_color(ca); st.add_vertex(ra[iu + 1])
			st.set_uv(Vector2(u1, v1)); st.set_color(cb); st.add_vertex(rb[iu + 1])
			st.set_uv(Vector2(u0, v0)); st.set_color(ca); st.add_vertex(ra[iu])
			st.set_uv(Vector2(u1, v1)); st.set_color(cb); st.add_vertex(rb[iu + 1])
			st.set_uv(Vector2(u0, v1)); st.set_color(cb); st.add_vertex(rb[iu])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "WaterfallSpillwayLip"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _build_curved_waterfall_ribbon(builder: Node3D, node_name: String, p_top: Vector3, p_mid: Vector3, p_bot: Vector3, top_w: float, bot_w: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_v := 28
	var segs_u := 14
	var grid: Array = []
	for iv in range(segs_v + 1):
		var v := float(iv) / float(segs_v)
		var center: Vector3
		if v <= 0.48:
			var u := v / 0.48
			var horiz := lerpf(p_top.z, p_mid.z, pow(u, 0.74))
			var vert := lerpf(p_top.y, p_mid.y, u * u)
			center = Vector3(lerpf(p_top.x, p_mid.x, u), vert, horiz)
		else:
			var u := (v - 0.48) / 0.52
			var horiz := lerpf(p_mid.z, p_bot.z, pow(u, 0.72))
			var vert := lerpf(p_mid.y, p_bot.y, u * u * 0.85 + u * 0.15)
			center = Vector3(lerpf(p_mid.x, p_bot.x, u), vert, horiz)
		var w_here := lerpf(top_w, bot_w, pow(v, 0.85))
		var row: Array[Vector3] = []
		for iu in range(segs_u + 1):
			var u := float(iu) / float(segs_u)
			var ox := (u - 0.5) * w_here
			# Relieve convexo orgánico con lóbulos desiguales de caudal para evitar aspecto de cinta plana
			var bulge := sin(u * PI) * 0.55 + sin(u * PI * 3.0 + 0.6) * 0.14 * sin(v * PI) + sin(v * PI * 4.0 + u * 5.0) * 0.08
			row.append(center + Vector3(ox, 0.0, bulge))
		grid.append(row)

	for iv in range(segs_v):
		var v0 := float(iv) / float(segs_v)
		var v1 := float(iv + 1) / float(segs_v)
		var ra: Array = grid[iv]
		var rb: Array = grid[iv + 1]
		for iu in range(segs_u):
			var u0 := float(iu) / float(segs_u)
			var u1 := float(iu + 1) / float(segs_u)
			var p0: Vector3 = ra[iu]
			var p1: Vector3 = ra[iu + 1]
			var p2: Vector3 = rb[iu + 1]
			var p3: Vector3 = rb[iu]
			st.set_uv(Vector2(u0, v0)); st.set_color(Color.WHITE); st.add_vertex(p0)
			st.set_uv(Vector2(u1, v0)); st.set_color(Color.WHITE); st.add_vertex(p1)
			st.set_uv(Vector2(u1, v1)); st.set_color(Color.WHITE); st.add_vertex(p2)
			st.set_uv(Vector2(u0, v0)); st.set_color(Color.WHITE); st.add_vertex(p0)
			st.set_uv(Vector2(u1, v1)); st.set_color(Color.WHITE); st.add_vertex(p2)
			st.set_uv(Vector2(u0, v1)); st.set_color(Color.WHITE); st.add_vertex(p3)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _build_volumetric_waterfall_column(node_name: String, p_top: Vector3, p_mid: Vector3, p_bot: Vector3, top_w: float, bot_w: float, top_depth: float, bot_depth: float, mat: Material, top_fade_end: float = 0.10) -> MeshInstance3D:
	# Columna 3D volumétrica cerrada en flancos (sección semielíptica de 180° curvándose hacia la garganta rocosa)
	# para transmitir masa real y potencia desde cualquier orientación (-30°..+30°).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_v := 20
	var segs_u := 14
	var grid: Array = []
	var col_grid: Array = []
	for iv in range(segs_v + 1):
		var v := float(iv) / float(segs_v)
		var center: Vector3
		if v <= 0.46:
			var u := v / 0.46
			var horiz := lerpf(p_top.z, p_mid.z, pow(u, 0.72))
			var vert := lerpf(p_top.y, p_mid.y, u * u * 0.92 + u * 0.08)
			center = Vector3(lerpf(p_top.x, p_mid.x, u), vert, horiz)
		else:
			var u := (v - 0.46) / 0.54
			var horiz := lerpf(p_mid.z, p_bot.z, pow(u, 0.68))
			var vert := lerpf(p_mid.y, p_bot.y, u * u * 0.82 + u * 0.18)
			center = Vector3(lerpf(p_mid.x, p_bot.x, u), vert, horiz)
		var w_here := lerpf(top_w, bot_w, pow(v, 0.82))
		var d_here := lerpf(top_depth, bot_depth, pow(v, 0.75))
		var row: Array[Vector3] = []
		var c_row: Array[Color] = []
		for iu in range(segs_u + 1):
			var u := float(iu) / float(segs_u)
			# Ángulo de -PI/2 (flanco oeste remetido en roca) pasando por 0 (frente convexo) hasta +PI/2 (flanco este)
			var theta := (u - 0.5) * PI
			var sin_t := sin(theta)
			var cos_t := cos(theta)
			var lobe := 1.0 + 0.14 * sin(theta * 3.0 + 0.4) * sin(v * PI) + 0.08 * cos(theta * 5.0 - v * 9.0)
			var ox := sin_t * (w_here * 0.5)
			var oz := (cos_t * d_here - d_here * 0.32) * lobe
			row.append(center + Vector3(ox, 0.0, oz))
			# COLOR.r modula billow (más fuerte en el frente convexo); COLOR.a atenúa borde trasero y fundido superior suave
			var front_w := clampf(cos_t, 0.15, 1.0)
			var flank_a := smoothstep(0.0, 0.14, u) * smoothstep(1.0, 0.86, u)
			var top_a := smoothstep(0.0, top_fade_end, v)
			c_row.append(Color(front_w, v, 0.0, clampf((0.30 + flank_a * 0.70) * top_a, 0.0, 1.0)))
		grid.append(row)
		col_grid.append(c_row)

	for iv in range(segs_v):
		var v0 := float(iv) / float(segs_v)
		var v1 := float(iv + 1) / float(segs_v)
		var ra: Array = grid[iv]
		var rb: Array = grid[iv + 1]
		var ca: Array = col_grid[iv]
		var cb: Array = col_grid[iv + 1]
		for iu in range(segs_u):
			var u0 := float(iu) / float(segs_u)
			var u1 := float(iu + 1) / float(segs_u)
			st.set_uv(Vector2(u0, v0)); st.set_color(ca[iu]); st.add_vertex(ra[iu])
			st.set_uv(Vector2(u1, v0)); st.set_color(ca[iu + 1]); st.add_vertex(ra[iu + 1])
			st.set_uv(Vector2(u1, v1)); st.set_color(cb[iu + 1]); st.add_vertex(rb[iu + 1])
			st.set_uv(Vector2(u0, v0)); st.set_color(ca[iu]); st.add_vertex(ra[iu])
			st.set_uv(Vector2(u1, v1)); st.set_color(cb[iu + 1]); st.add_vertex(rb[iu + 1])
			st.set_uv(Vector2(u0, v1)); st.set_color(cb[iu]); st.add_vertex(rb[iu])

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _build_plunge_boil_dome(center: Vector3, rx: float, ry: float, rz: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 10
	var segs := 20
	var rows: Array = []
	var cols: Array = []
	var uvs: Array = []
	for ir in range(rings + 1):
		var frac := float(ir) / float(rings)
		var r_p: Array[Vector3] = []
		var r_c: Array[Color] = []
		var r_uv: Array[Vector2] = []
		for iseg in range(segs + 1):
			var ang := (float(iseg) / float(segs)) * TAU
			var warp := 1.0 + 0.14 * sin(ang * 3.0 + 0.7) + 0.08 * cos(ang * 5.0 - 0.4)
			var px := cos(ang) * rx * frac * warp
			var pz := sin(ang) * rz * frac * warp
			var dome_h := pow(maxf(0.0, 1.0 - frac * frac), 0.75) * ry
			r_p.append(Vector3(px, dome_h, pz))
			r_uv.append(Vector2(0.5 + cos(ang) * frac * 0.5, 0.5 + sin(ang) * frac * 0.5))
			var radial_w := 1.0 - smoothstep(0.65, 1.0, frac)
			r_c.append(Color(radial_w, frac, 0.0, 1.0 - smoothstep(0.70, 1.0, frac)))
		rows.append(r_p)
		cols.append(r_c)
		uvs.append(r_uv)

	for ir in range(rings):
		for iseg in range(segs):
			var p0: Vector3 = rows[ir][iseg]
			var p1: Vector3 = rows[ir][iseg + 1]
			var p2: Vector3 = rows[ir + 1][iseg + 1]
			var p3: Vector3 = rows[ir + 1][iseg]
			st.set_uv(uvs[ir][iseg]); st.set_color(cols[ir][iseg]); st.add_vertex(p0)
			st.set_uv(uvs[ir][iseg + 1]); st.set_color(cols[ir][iseg + 1]); st.add_vertex(p1)
			st.set_uv(uvs[ir + 1][iseg + 1]); st.set_color(cols[ir + 1][iseg + 1]); st.add_vertex(p2)
			st.set_uv(uvs[ir][iseg]); st.set_color(cols[ir][iseg]); st.add_vertex(p0)
			st.set_uv(uvs[ir + 1][iseg + 1]); st.set_color(cols[ir + 1][iseg + 1]); st.add_vertex(p2)
			st.set_uv(uvs[ir + 1][iseg]); st.set_color(cols[ir + 1][iseg]); st.add_vertex(p3)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "WaterfallPlungeBoilDome"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _build_river_gorge_canyon_walls(builder: Node3D, parent: Node3D, river_pts: Array[Vector3], mat_gorge: Material, _rng: RandomNumberGenerator) -> void:
	# Orillas rocosas-musgosas orgánicas a ras del cauce (z=-112..56.2), cosidas directamente dentro de las laderas
	# esculpidas del valle volcánico (IslandHinterlandRidgeMesh) sin crear diques ni paredes artificiales desde ningún ángulo.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_wet_toe := Color("#4f6158")
	var col_moss_bank := Color("#667d58")
	var col_basalt_wall := Color("#6b805c")
	var col_outer_skirt := Color("#5d7352")

	var canyon_pts: Array[Vector3] = []
	for p in river_pts:
		if p.z >= -112.0:
			canyon_pts.append(p)
	if canyon_pts.size() < 4:
		return

	# Dos orillas naturales suaves de 4 franjas fundidas directamente en la ladera boscosa del valle (cero aspecto de canal o dique!)
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var rings: Array = []
		var col_rings: Array = []
		for i in range(canyon_pts.size()):
			var p := canyon_pts[i]
			var prev_p := canyon_pts[maxi(0, i - 1)]
			var next_p := canyon_pts[mini(canyon_pts.size() - 1, i + 1)]
			var dir2 := Vector2(next_p.x - prev_p.x, next_p.z - prev_p.z).normalized()
			var perp := Vector2(-dir2.y, dir2.x) * side
			var half_w := lerpf(3.25, 2.45, smoothstep(-108.0, 44.0, p.z))
			if p.z > 47.5:
				half_w = lerpf(2.45, 3.45, smoothstep(47.5, 56.2, p.z))
			var bridge_dip := exp(-pow((p.z - 44.2) / 3.6, 2.0))
			var lip_dip := smoothstep(50.5, 56.2, p.z)
			var n_rock := sin(p.z * 0.31 + side * 1.9) * 0.32 + cos(p.z * 0.67 - side * 2.5) * 0.16
			# dir2 apunta a +Z -> perp=(-dir2.y, dir2.x) apunta a -X (OESTE). side > 0 es OESTE; side < 0 es ESTE.
			var is_west := side > 0.0
			var d0 := half_w * 0.84
			var d1 := half_w * 1.15 + n_rock * 0.15
			var d2 := half_w * 1.58 + n_rock * 0.24
			var d3 := half_w * 2.25 + n_rock * 0.32

			var y0 := p.y - 1.25
			var y1 := p.y + 0.12 + n_rock * 0.06
			var y2: float
			var y3: float

			if is_west:
				# Ribera OESTE enrasada suavemente con el valle esculpido (y3 se oculta limpiamente dentro de la ladera verde!)
				var bank_h := lerpf(0.36, 0.42, smoothstep(-20.0, 44.0, p.z)) * (1.0 - lip_dip * 0.55) * (1.0 - bridge_dip * 0.65)
				y2 = p.y + bank_h + n_rock * 0.14
				y3 = p.y - 0.55
				if p.z >= 37.0 and p.z <= 47.5:
					y2 = minf(y2, 21.02)
					y3 = minf(y3, 19.65)
			else:
				# Ribera ESTE enrasada suavemente con la ladera boscosa del pinar
				var east_h := lerpf(0.68, 1.30, smoothstep(-20.0, 38.0, p.z)) * (1.0 - lip_dip * 0.45) * (1.0 - bridge_dip * 0.65)
				y2 = p.y + east_h + n_rock * 0.18
				y3 = p.y - 0.35
				if bridge_dip > 0.35:
					y2 = minf(y2, 21.80)

			var row_p: Array[Vector3] = [
				Vector3(p.x + perp.x * d0, y0, p.z + perp.y * d0),
				Vector3(p.x + perp.x * d1, y1, p.z + perp.y * d1),
				Vector3(p.x + perp.x * d2, y2, p.z + perp.y * d2),
				Vector3(p.x + perp.x * d3, y3, p.z + perp.y * d3),
			]
			# Enterrar el borde exterior en la ladera para que no se lea
			# como una lámina suspendida en la curva anterior al puente.
			if is_west and p.z >= 23.0 and p.z <= 43.5:
				var falloff := smoothstep(23.0, 29.0, p.z) * (1.0 - smoothstep(38.0, 43.5, p.z))
				var edge := row_p[3]
				var valley := float(builder.call("_eval_hinterland_y", edge.x, edge.z))
				row_p[3].y = lerpf(edge.y, minf(edge.y, valley - 0.72), falloff)
			var row_c: Array[Color] = [col_wet_toe, col_moss_bank, col_basalt_wall, col_outer_skirt]
			rings.append(row_p)
			col_rings.append(row_c)

		for i in range(rings.size() - 1):
			var ra: Array = rings[i]
			var rb: Array = rings[i + 1]
			var ca: Array = col_rings[i]
			var cb: Array = col_rings[i + 1]
			for j in range(3):
				var p0: Vector3 = ra[j]
				var p1: Vector3 = ra[j + 1]
				var p2: Vector3 = rb[j + 1]
				var p3: Vector3 = rb[j]
				if side > 0.0:
					builder.call("_emit_quad_up_st", st, p0, p1, p2, p3, ca[j], ca[j + 1], cb[j + 1], cb[j], Vector2(p0.x * 0.16, p0.z * 0.16), Vector2(p1.x * 0.16, p1.z * 0.16), Vector2(p2.x * 0.16, p2.z * 0.16), Vector2(p3.x * 0.16, p3.z * 0.16))
				else:
					builder.call("_emit_quad_up_st", st, p1, p0, p3, p2, ca[j + 1], ca[j], cb[j], cb[j + 1], Vector2(p1.x * 0.16, p1.z * 0.16), Vector2(p0.x * 0.16, p0.z * 0.16), Vector2(p3.x * 0.16, p3.z * 0.16), Vector2(p2.x * 0.16, p2.z * 0.16))

	# Talud rocoso-musgoso continuo al norte de RusticStair_A5RidgeW (x=22.4..49.2, z=35.0..43.2)
	var emb_nx := 18
	var emb_nz := 6
	var emb_grid: Array = []
	var emb_cols: Array = []
	for iz in range(emb_nz + 1):
		var vz := float(iz) / float(emb_nz)
		var wz := lerpf(35.2, 43.25, vz)
		var erow: Array[Vector3] = []
		var ecol: Array[Color] = []
		for ix in range(emb_nx + 1):
			var ux := float(ix) / float(emb_nx)
			var wx := lerpf(22.6, 49.2, ux)
			var stair_y := lerpf(22.65, 34.70, ux)
			var north_slope_y := lerpf(26.6, 36.4, ux) + sin(wx * 0.28 + wz * 0.35) * 0.42
			var wy := lerpf(north_slope_y, stair_y - 0.35, smoothstep(0.0, 1.0, vz))
			if ux < 0.16:
				var w_edge := smoothstep(0.0, 0.16, ux)
				wy = lerpf(minf(wy, 22.85), wy, w_edge)
			erow.append(Vector3(wx, wy, wz))
			var c_e := col_moss_bank.lerp(col_basalt_wall, smoothstep(0.25, 0.85, vz))
			ecol.append(c_e)
		emb_grid.append(erow)
		emb_cols.append(ecol)

	for iz in range(emb_nz):
		for ix in range(emb_nx):
			var p0: Vector3 = emb_grid[iz][ix]
			var p1: Vector3 = emb_grid[iz][ix + 1]
			var p2: Vector3 = emb_grid[iz + 1][ix + 1]
			var p3: Vector3 = emb_grid[iz + 1][ix]
			builder.call("_emit_quad_up_st", st, p0, p1, p2, p3, emb_cols[iz][ix], emb_cols[iz][ix + 1], emb_cols[iz + 1][ix + 1], emb_cols[iz + 1][ix], Vector2(p0.x * 0.16, p0.z * 0.16), Vector2(p1.x * 0.16, p1.z * 0.16), Vector2(p2.x * 0.16, p2.z * 0.16), Vector2(p3.x * 0.16, p3.z * 0.16))

	st.generate_normals()
	var canyon_mi := MeshInstance3D.new()
	canyon_mi.name = "RiverGorgeCanyonWalls"
	canyon_mi.mesh = st.commit()
	canyon_mi.material_override = mat_gorge
	canyon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(canyon_mi)

	# Contrafuertes basálticos estrictamente BAJO la cota del lecho fluvial (tope <= river_y - 2.2m, considerando factor 1.11 de la malla facetada!)
	# Cimentan la garganta bajo el puente y la cascada sin sobresalir jamás por encima del agua ni del valle.
	var under_root := Node3D.new()
	under_root.name = "RiverUndercliffMassif"
	parent.add_child(under_root)
	var cliff_mat := TempleAndCliffs.create_unified_rock_vcol_material(builder, 0.89, 0.72)
	var cliff_mesh_a := TempleAndCliffs.make_faceted_cliff_block_mesh(202612211, 5)
	var cliff_mesh_b := TempleAndCliffs.make_faceted_cliff_block_mesh(202612212, 4)
	var under_specs := [
		# Cimentación profunda bajo el labio de la cascada y los estribos del puente (tope <= 18.2m < lip_y 19.65m!)
		[Vector3(19.2, 1.5, 51.8), Vector3(13.0, 14.8, 9.6), 0.12, 0],
		[Vector3(13.5, 1.5, 48.5), Vector3(10.5, 14.6, 9.2), -0.25, 1],
		[Vector3(24.2, 1.5, 50.0), Vector3(10.8, 15.2, 9.0), 0.22, 0],
		# Base del acantilado costero bajo el puente y pleamar-high (tope <= 18.4m < river_y 21.0m!)
		[Vector3(17.8, 2.5, 42.5), Vector3(11.5, 14.2, 10.5), 0.15, 0],
		[Vector3(11.0, 2.5, 45.2), Vector3(11.5, 14.0, 9.5), -0.18, 1],
	]
	for ui in range(under_specs.size()):
		var usp: Array = under_specs[ui]
		var umi := MeshInstance3D.new()
		umi.name = "RiverUndercliffButtress_%d" % ui
		umi.mesh = cliff_mesh_a if int(usp[3]) == 0 else cliff_mesh_b
		umi.material_override = cliff_mat
		umi.position = usp[0]
		umi.scale = usp[1]
		umi.rotation.y = float(usp[2])
		umi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		under_root.add_child(umi)
