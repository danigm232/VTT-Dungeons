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
	var mat_plunge := _make_plunge_foam_material()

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
	var norm_rock: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	# Familia basáltica húmeda coherente con el acantilado del Templo (satinado húmedo natural, sin bloque negro artificial)
	var mat_wet_cliff: StandardMaterial3D = builder.call("_make_textured_mat", Color("#586062"), 0.44, 0.04, tex_basalt, 0.24, true, norm_rock, 0.86)
	var mat_moss_boulder: StandardMaterial3D = builder.call("_make_textured_mat", Color("#525e52"), 0.56, 0.03, tex_basalt, 0.26, true, norm_rock, 0.82)
	var mat_river := _make_river_water_material(norm_rock)
	var mat_waterfall := _make_waterfall_material(norm_rock)
	var mat_plunge := _make_plunge_foam_material()

	# A) Garganta basáltica húmeda y escalonada de la cascada (remetida en el risco, jamás tapa ni corta los chorros)
	var wet_wall := Node3D.new()
	wet_wall.name = "WaterfallWetBasaltSpillway"
	hydro_root.add_child(wet_wall)
	var block_mesh := SceneEnhancer.make_basalt_outcrop_mesh(521)
	var spillway_blocks := [
		# Paredes laterales húmedas enmarcando la garganta de caída (fundidas con la roca del acantilado)
		[Vector3(14.0, 8.2, 56.6), Vector3(4.2, 11.4, 3.8), Vector3(-4.0, 26.0, 6.0)],
		[Vector3(24.8, 9.0, 56.8), Vector3(4.4, 12.0, 4.0), Vector3(5.0, -18.0, -5.0)],
		# Fondo rocoso remetido detrás de los chorros (z=54.6..55.4) y escalón húmedo bajo el agua (z=56.5)
		[Vector3(19.6, 10.6, 54.4), Vector3(7.4, 12.4, 3.0), Vector3(5.0, 6.0, -2.0)],
		[Vector3(19.5, 8.8, 56.4), Vector3(5.6, 2.4, 2.2), Vector3(12.0, -8.0, 3.0)],
		[Vector3(15.6, 5.2, 58.0), Vector3(3.4, 3.6, 2.4), Vector3(8.0, 22.0, -5.0)],
		[Vector3(23.2, 5.8, 58.2), Vector3(3.5, 3.8, 2.5), Vector3(-6.0, -28.0, 4.0)],
		# Jambas del labio superior acanalado (y=19.2m, z=54.8) guiando el río hacia los tres saltos
		[Vector3(15.2, 18.8, 54.6), Vector3(3.2, 2.4, 2.8), Vector3(4.0, 14.0, 6.0)],
		[Vector3(23.8, 19.0, 54.8), Vector3(3.2, 2.6, 2.8), Vector3(-3.0, -22.0, -5.0)],
		# Bloques húmedos musgosos rodeando la poza de caída (y=-0.34 es el nivel real del mar/laguna)
		[Vector3(13.6, -0.35, 61.2), Vector3(3.4, 3.0, 3.0), Vector3(5.0, 34.0, -4.0)],
		[Vector3(14.8, -0.75, 63.8), Vector3(2.4, 1.8, 2.2), Vector3(-4.0, -16.0, 5.0)],
		[Vector3(24.8, -0.25, 62.0), Vector3(3.2, 3.2, 2.9), Vector3(4.0, -42.0, 3.0)],
		[Vector3(23.8, -0.80, 64.6), Vector3(2.2, 1.6, 2.0), Vector3(-3.0, 18.0, -4.0)],
		[Vector3(19.5, -1.05, 61.2), Vector3(2.6, 1.4, 1.8), Vector3(8.0, 12.0, 2.0)],
	]
	for sbi in range(spillway_blocks.size()):
		var sb: Array = spillway_blocks[sbi]
		var bm := MeshInstance3D.new()
		bm.name = "WaterfallRock_%d" % sbi
		bm.mesh = block_mesh
		bm.material_override = mat_wet_cliff if sbi < 8 else mat_moss_boulder
		bm.position = sb[0]
		bm.scale = sb[1]
		bm.rotation_degrees = sb[2]
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		wet_wall.add_child(bm)

	# B) Curso de río continuo bajando desde las montañas interiores NO (z=-114 -> z=56.0) con lecho rocoso húmedo integrado
	var st_riv := SurfaceTool.new()
	st_riv.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bed := SurfaceTool.new()
	st_bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_steps := 86
	var river_pts: Array[Vector3] = []
	for ri in range(r_steps + 1):
		var wz := lerpf(-114.0, 56.0, float(ri) / float(r_steps))
		var wx := eval_river_center_x(wz)
		var wy := _sample_river_bed_y(builder, wx, wz)
		river_pts.append(Vector3(wx, wy, wz))

	# Suavizar perfil longitudinal para garantizar descenso monotónico natural sin enterrarse bajo el bosque (z=0..56)
	for _pass in range(3):
		for ri in range(1, river_pts.size() - 1):
			var p := river_pts[ri]
			p.y = (river_pts[ri - 1].y + p.y * 2.0 + river_pts[ri + 1].y) * 0.25
			river_pts[ri] = p
	for ri in range(river_pts.size() - 2, -1, -1):
		if river_pts[ri].y < river_pts[ri + 1].y + 0.05:
			river_pts[ri].y = river_pts[ri + 1].y + 0.05

	var boulder_xf: Array[Transform3D] = []
	var boulder_col: Array[Color] = []
	var b_tones: Array[Color] = [Color("#4b5850"), Color("#5c6564"), Color("#3e4849"), Color("#56664c")]
	var v_accum := 0.0
	for ri in range(river_pts.size()):
		var p := river_pts[ri]
		var next_p := river_pts[mini(river_pts.size() - 1, ri + 1)]
		var prev_p := river_pts[maxi(0, ri - 1)]
		if ri > 0:
			v_accum += p.distance_to(prev_p) * 0.22
		var dir2 := Vector2(next_p.x - prev_p.x, next_p.z - prev_p.z).normalized()
		var perp := Vector2(-dir2.y, dir2.x)
		var half_w := lerpf(3.4, 2.55, smoothstep(-105.0, 48.0, p.z))
		if p.z > 48.0:
			half_w = lerpf(2.55, 3.65, smoothstep(48.0, 56.0, p.z))
		var p_l := Vector3(p.x - perp.x * half_w, p.y - 0.05, p.z - perp.y * half_w)
		var p_r := Vector3(p.x + perp.x * half_w, p.y - 0.05, p.z + perp.y * half_w)

		if ri > 0:
			var prev_dir := Vector2(p.x - prev_p.x, p.z - prev_p.z).normalized()
			var prev_perp := Vector2(-prev_dir.y, prev_dir.x)
			var prev_hw := lerpf(3.4, 2.55, smoothstep(-105.0, 48.0, prev_p.z))
			if prev_p.z > 48.0:
				prev_hw = lerpf(2.55, 3.65, smoothstep(48.0, 56.0, prev_p.z))
			var pl0 := Vector3(prev_p.x - prev_perp.x * prev_hw, prev_p.y - 0.05, prev_p.z - prev_perp.y * prev_hw)
			var pr0 := Vector3(prev_p.x + prev_perp.x * prev_hw, prev_p.y - 0.05, prev_p.z + prev_perp.y * prev_hw)
			var v_prev := v_accum - p.distance_to(prev_p) * 0.22
			var slope_foam := clampf((prev_p.y - p.y) / maxf(0.4, p.distance_to(prev_p)) * 1.8, 0.0, 0.75)
			var c_edge := Color(0.10, 0.36, 0.42, 0.14)
			var c_mid := Color(0.08 + slope_foam * 0.34, 0.44 + slope_foam * 0.26, 0.50 + slope_foam * 0.24, 0.94)
			builder.call("_emit_quad_up_st", st_riv, pl0, prev_p, p, p_l, c_edge, c_mid, c_mid, c_edge, Vector2(0.0, v_prev), Vector2(0.5, v_prev), Vector2(0.5, v_accum), Vector2(0.0, v_accum))
			builder.call("_emit_quad_up_st", st_riv, prev_p, pr0, p_r, p, c_mid, c_edge, c_edge, c_mid, Vector2(0.5, v_prev), Vector2(1.0, v_prev), Vector2(1.0, v_accum), Vector2(0.5, v_accum))

			# Lecho basáltico oscuro bajo el tramo boscoso (z>-4) para encajar físicamente el cauce sobre el terreno
			if p.z > -8.0:
				var bed_hw := half_w * 1.48
				var prev_bhw := prev_hw * 1.48
				var b_l0 := Vector3(prev_p.x - prev_perp.x * prev_bhw, prev_p.y - 0.45, prev_p.z - prev_perp.y * prev_bhw)
				var b_r0 := Vector3(prev_p.x + prev_perp.x * prev_bhw, prev_p.y - 0.45, prev_p.z + prev_perp.y * prev_bhw)
				var b_l1 := Vector3(p.x - perp.x * bed_hw, p.y - 0.45, p.z - perp.y * bed_hw)
				var b_r1 := Vector3(p.x + perp.x * bed_hw, p.y - 0.45, p.z + perp.y * bed_hw)
				var b_c0 := Vector3(prev_p.x, prev_p.y - 0.22, prev_p.z)
				var b_c1 := Vector3(p.x, p.y - 0.22, p.z)
				var bc_in := Color("#2a3536")
				var bc_out := Color("#464e48")
				builder.call("_emit_quad_up_st", st_bed, b_l0, b_c0, b_c1, b_l1, bc_out, bc_in, bc_in, bc_out, Vector2(0.0, v_prev), Vector2(0.5, v_prev), Vector2(0.5, v_accum), Vector2(0.0, v_accum))
				builder.call("_emit_quad_up_st", st_bed, b_c0, b_r0, b_r1, b_c1, bc_in, bc_out, bc_out, bc_in, Vector2(0.5, v_prev), Vector2(1.0, v_prev), Vector2(1.0, v_accum), Vector2(0.5, v_accum))

		# Cantos húmedos y rocas musgosas en ambas márgenes del río (evitando el cruce peatonal de pleamar-high z=42..49)
		if ri % 2 == 0 and (p.z < 41.0 or p.z > 49.5):
			for side_v in [-1.0, 1.0]:
				var side: float = float(side_v)
				var bx: float = p.x + perp.x * (half_w * side * rng.randf_range(0.95, 1.35))
				var bz: float = p.z + perp.y * (half_w * side * rng.randf_range(0.95, 1.35))
				var bsc := Vector3(rng.randf_range(0.85, 1.85), rng.randf_range(0.55, 1.25), rng.randf_range(0.80, 1.65))
				var bbas := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))).scaled(bsc)
				boulder_xf.append(Transform3D(bbas, Vector3(bx, p.y - 0.20, bz)))
				boulder_col.append(b_tones[rng.randi() % b_tones.size()])

	st_bed.generate_normals()
	var bed_mi := MeshInstance3D.new()
	bed_mi.name = "MountainRiverBed"
	bed_mi.mesh = st_bed.commit()
	var bed_mat: StandardMaterial3D = builder.call("_make_textured_mat", Color.WHITE, 0.72, 0.02, tex_basalt, 0.25, true, norm_rock, 0.72)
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
	hydro_root.add_child(river_mi)

	if not boulder_xf.is_empty():
		var rb_mat: StandardMaterial3D = builder.call("_make_textured_mat", Color.WHITE, 0.54, 0.04, tex_basalt, 0.25, true, norm_rock, 0.80)
		rb_mat.vertex_color_use_as_albedo = true
		rb_mat.vertex_color_is_srgb = true
		var mm_rb: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_RiverbankWetBoulders", block_mesh, rb_mat, boulder_xf, boulder_col)
		mm_rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hydro_root.add_child(mm_rb)

	# C) Puente/alcantarilla rústico de piedra y troncos sobre el cauce junto a pleamar-high (z=45.8, x=18.7)
	var mat_wood: Material = builder.get("mat_wood_dark")
	var bridge_y := 23.85
	var bridge_p := Vector3(18.7, bridge_y, 45.8)
	for b_side_v in [-2.4, 2.4]:
		var b_side: float = float(b_side_v)
		builder.call("_create_box_prop", hydro_root, "StreamCulvertAbutment_%d" % int(b_side > 0.0), bridge_p + Vector3(b_side, -0.75, 0.0), Vector3(1.25, 2.2, 3.0), mat_moss_boulder)
	for beam_z_v in [-0.85, 0.0, 0.85]:
		var beam_z: float = float(beam_z_v)
		builder.call("_create_box_prop", hydro_root, "StreamBridgeBeam_%d" % int((beam_z + 1.0) * 10), bridge_p + Vector3(0.0, -0.05, beam_z), Vector3(5.6, 0.26, 0.36), mat_wood)

	# D) 3 Chorros 3D orgánicos, continuos y trenzados de la cascada (sin cortes ni huecos, sumergidos hasta y=-0.65 bajo ELEV_SEA=-0.34)
	var lip_y: float = river_pts[river_pts.size() - 1].y
	var streams := [
		# [nombre, top_pos, mid_ledge_pos, bottom_plunge_pos, top_w, bot_w]
		["WaterfallStream_Main", Vector3(19.6, lip_y + 0.04, 55.9), Vector3(19.6, lip_y * 0.50, 58.9), Vector3(19.6, -0.65, 62.1), 2.85, 3.85],
		["WaterfallStream_West", Vector3(17.1, lip_y - 0.15, 56.1), Vector3(16.6, lip_y * 0.46, 59.1), Vector3(16.3, -0.65, 62.0), 1.65, 2.25],
		["WaterfallStream_East", Vector3(22.1, lip_y - 0.10, 56.2), Vector3(22.4, lip_y * 0.48, 59.2), Vector3(22.5, -0.65, 62.3), 1.55, 2.10],
	]
	for sc in streams:
		var wf_mi := _build_curved_waterfall_ribbon(builder, str(sc[0]), sc[1], sc[2], sc[3], float(sc[4]), float(sc[5]), mat_waterfall)
		hydro_root.add_child(wf_mi)

	# E) Poza de espuma orgánica a cota REAL del agua (ELEV_SEA + 0.03 = -0.31) + bruma ascendente
	var plunge_mi := MeshInstance3D.new()
	plunge_mi.name = "WaterfallPlungeFoam"
	var pm := PlaneMesh.new()
	pm.size = Vector2(14.5, 11.0)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	plunge_mi.mesh = pm
	plunge_mi.material_override = mat_plunge
	plunge_mi.position = Vector3(19.5, -0.305, 62.8)
	plunge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hydro_root.add_child(plunge_mi)

	# Neblina/spray ascendente en la base y repisa media de la cascada
	_create_waterfall_spray(hydro_root, "WaterfallBaseMist", Vector3(19.5, 0.95, 62.2), Vector3(4.2, 1.2, 2.0), 28)
	_create_waterfall_spray(hydro_root, "WaterfallLedgeSpray", Vector3(19.5, lip_y * 0.48, 58.9), Vector3(3.4, 0.8, 1.1), 16)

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

static func _sample_river_bed_y(builder: Node3D, wx: float, wz: float) -> float:
	if wz <= 0.0:
		var hy: float = float(builder.call("_eval_hinterland_y", wx, wz))
		return maxf(26.6, hy + 0.16)
	# Perfil descendente monotónico ajustado por encima de la loma boscosa real (retreat-terrain-v2: 20..24.6m)
	# bajando de 26.6m (z=0) -> 25.4m (z=24) -> 24.4m (z=38) -> 22.8m (z=46) -> 19.65m (labio cascada z=56)
	var t := clampf(wz / 56.0, 0.0, 1.0)
	var ridge_y: float = lerpf(26.6, 24.5, smoothstep(0.0, 0.65, t))
	var drop_y: float = lerpf(ridge_y, 19.65, smoothstep(0.62, 1.0, t))
	return drop_y + sin(wz * 0.22) * 0.08

static func _build_curved_waterfall_ribbon(builder: Node3D, node_name: String, p_top: Vector3, p_mid: Vector3, p_bot: Vector3, top_w: float, bot_w: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_v := 22
	var segs_u := 6
	var grid: Array = []
	for iv in range(segs_v + 1):
		var v := float(iv) / float(segs_v)
		# Curva en dos saltos parabólicos (salto superior sobre repisa + salto inferior a la laguna)
		var center: Vector3
		if v <= 0.5:
			var u := v * 2.0
			var horiz := lerpf(p_top.z, p_mid.z, pow(u, 0.78))
			var vert := lerpf(p_top.y, p_mid.y, u * u)
			center = Vector3(lerpf(p_top.x, p_mid.x, u), vert, horiz)
		else:
			var u := (v - 0.5) * 2.0
			var horiz := lerpf(p_mid.z, p_bot.z, pow(u, 0.76))
			var vert := lerpf(p_mid.y, p_bot.y, u * u * 0.88 + u * 0.12)
			center = Vector3(lerpf(p_mid.x, p_bot.x, u), vert, horiz)
		var w_here := lerpf(top_w, bot_w, v)
		var row: Array[Vector3] = []
		for iu in range(segs_u + 1):
			var u := float(iu) / float(segs_u)
			var ox := (u - 0.5) * w_here
			# Ligera curvatura convexa hacia el espectador (+Z) para dar volumen real 3D
			var bulge := sin(u * PI) * 0.42 + sin(v * PI * 3.0 + u * 4.0) * 0.10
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
			# Emitir cara mirando hacia +Z (mar/observador)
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

static func _make_river_water_material(norm_tex: Texture2D) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
void fragment() {
	float edge_fade = smoothstep(0.0, 0.20, UV.x) * smoothstep(1.0, 0.80, UV.x);
	vec2 uv1 = vec2(UV.x * 2.4, UV.y * 1.5 - TIME * 1.15);
	vec2 uv2 = vec2(UV.x * 4.2 + 0.35, UV.y * 2.5 - TIME * 1.75);
	vec3 n1 = texture(normal_tex, uv1).xyz * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, uv2).xyz * 2.0 - 1.0;
	NORMAL_MAP = vec3((n1.xy * 0.55 + n2.xy * 0.45) * 0.42 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.68;
	float streak = smoothstep(0.42, 0.86, 0.5 + 0.5 * sin(UV.x * 18.0 + n1.x * 3.4) * cos(UV.y * 5.2 - TIME * 4.0 + n2.y * 2.6));
	float bank_foam = (1.0 - smoothstep(0.06, 0.24, min(UV.x, 1.0 - UV.x))) * smoothstep(0.32, 0.78, 0.5 + n1.y * 0.6);
	float rapids = clamp(COLOR.r * 0.48 + streak * 0.34 + bank_foam * 0.38, 0.0, 1.0);
	vec3 deep_teal = vec3(0.045, 0.24, 0.30);
	vec3 mid_aqua = vec3(0.11, 0.40, 0.45);
	vec3 water_col = mix(deep_teal, mid_aqua, smoothstep(0.15, 0.85, edge_fade));
	vec3 foam_col = vec3(0.78, 0.88, 0.91);
	ALBEDO = mix(water_col, foam_col, rapids * 0.52);
	ROUGHNESS = mix(0.16, 0.58, rapids);
	SPECULAR = mix(0.42, 0.16, rapids);
	ALPHA = clamp(edge_fade * (0.82 + rapids * 0.14), 0.0, 0.94);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if norm_tex:
		sm.set_shader_parameter("normal_tex", norm_tex)
	return sm

static func _make_waterfall_material(norm_tex: Texture2D) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 uv_a = vec2(UV.x * 2.8, UV.y * 3.2 - TIME * 2.15);
	vec2 uv_b = vec2(UV.x * 5.2 + 0.31, UV.y * 5.4 - TIME * 3.10);
	vec3 na = texture(normal_tex, uv_a).xyz * 2.0 - 1.0;
	vec3 nb = texture(normal_tex, uv_b).xyz * 2.0 - 1.0;
	float edge_warp = (na.x * 0.10 + nb.y * 0.07);
	float ux = clamp(UV.x + edge_warp, 0.0, 1.0);
	float edge_x = smoothstep(0.02, 0.28, ux) * smoothstep(0.98, 0.72, ux);
	float edge_y = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.93, UV.y);
	// Filamentos de agua aireada y espuma orgánica (jamás franjas rígidas ni bloque opaco)
	float stream_tex = 0.5 + 0.28 * sin(ux * 22.0 + na.x * 3.8 + UV.y * 7.0) + 0.24 * cos(ux * 37.0 - TIME * 4.2 + nb.y * 3.2);
	float ribbons = smoothstep(0.28, 0.84, stream_tex);
	float ledge_burst = exp(-pow((UV.y - 0.50) * 6.8, 2.0)) * 0.58 + smoothstep(0.76, 0.96, UV.y) * 0.72 + (1.0 - smoothstep(0.0, 0.12, UV.y)) * 0.34;
	float foam = clamp(ribbons * 0.64 + ledge_burst * 0.56 + (na.y + nb.x) * 0.18, 0.0, 1.0);
	vec3 aqua_core = vec3(0.14, 0.46, 0.55);
	vec3 mist_foam = vec3(0.84, 0.92, 0.95);
	ALBEDO = mix(aqua_core, mist_foam, smoothstep(0.26, 0.84, foam));
	ROUGHNESS = mix(0.18, 0.68, foam);
	SPECULAR = 0.26;
	float alpha_lace = edge_x * edge_y * clamp(0.32 + foam * 0.58, 0.0, 0.88);
	ALPHA = alpha_lace;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if norm_tex:
		sm.set_shader_parameter("normal_tex", norm_tex)
	return sm

static func _make_plunge_foam_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	if (r > 1.0) discard;
	float ang = atan(d.y, d.x);
	float rings = sin(r * 18.0 - TIME * 3.6 + sin(ang * 5.0 + TIME * 1.4) * 1.6) * 0.5 + 0.5;
	float turb = sin(ang * 11.0 + r * 10.0 - TIME * 2.4) * 0.5 + 0.5;
	float core = 1.0 - smoothstep(0.08, 0.56, r);
	float outer_ring = (1.0 - smoothstep(0.28, 0.96, r)) * smoothstep(0.42, 0.86, rings * 0.58 + turb * 0.42);
	float foam = clamp(core * 0.78 + outer_ring * 0.58, 0.0, 1.0);
	ALBEDO = mix(vec3(0.32, 0.66, 0.72), vec3(0.86, 0.93, 0.96), smoothstep(0.22, 0.84, foam));
	ALPHA = foam * (1.0 - smoothstep(0.68, 1.0, r)) * 0.64;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

static func _create_waterfall_spray(parent: Node3D, node_name: String, pos: Vector3, extents: Vector3, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.amount = amount
	p.lifetime = 3.2
	p.preprocess = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.0, 0.65, 0.75)
	pm.spread = 42.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.15
	pm.gravity = Vector3(0.0, -0.06, 0.0)
	pm.scale_min = 1.4
	pm.scale_max = 3.1
	pm.color = Color(0.88, 0.95, 0.98, 0.24)
	p.process_material = pm
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.92, 0.97, 0.99, 0.28), Color(0.86, 0.94, 0.97, 0.10), Color(0.84, 0.93, 0.97, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(0.5, 0.0)
	rtex.width = 64
	rtex.height = 64
	var qm := QuadMesh.new()
	qm.size = Vector2(2.4, 2.4)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = rtex
	m.albedo_color = Color(0.90, 0.96, 0.99, 0.44)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = m
	p.draw_pass_1 = qm
	parent.add_child(p)
