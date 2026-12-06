extends RefCounted
## The expedition's oak boat. Bow +X, port -Z, starboard +Z.
const ID := "retiro_rowboat_01"
const HALF_LENGTH := 2.30
const HALF_BEAM := 0.84
const RAIL_HEIGHT := 0.60
const SEATS: Array[Vector3] = [
	Vector3(0.0, 0.408, 0.0),
	Vector3(-1.05, 0.408, -0.22),
	Vector3(0.95, 0.408, 0.22),
	Vector3(-1.95, 0.428, 0.0),
]

static func populate(parent: Node3D, mat_hull: Material, mat_inner: Material, mat_trim: Material, mat_iron: Material) -> Array[Node3D]:
	parent.set_meta("rowboat_id", ID)
	var hull_material := mat_hull
	if mat_hull is BaseMaterial3D:
		var tinted := mat_hull.duplicate() as BaseMaterial3D
		tinted.albedo_color = tinted.albedo_color.lightened(0.22)
		tinted.vertex_color_use_as_albedo = true
		tinted.vertex_color_is_srgb = true
		tinted.cull_mode = BaseMaterial3D.CULL_DISABLED
		hull_material = tinted
	var half_len := HALF_LENGTH
	var max_half_beam := HALF_BEAM
	var wall_thick := 0.065
	var n_len := 14
	var n_half_prof := 5

	var outer_rings: Array = []
	var inner_rings: Array = []
	for ix in range(n_len + 1):
		var u := lerpf(-1.0, 1.0, float(ix) / float(n_len)) # -1 = popa, +1 = proa
		var lx := u * half_len
		# Manga redondeada al centro, espejo estrecho en popa (0.34) y proa afilada (0.04)
		var beam_env: float
		if u >= 0.0:
			beam_env = maxf(0.04, pow(cos(u * PI * 0.5), 0.78))
		else:
			beam_env = maxf(0.32, pow(cos(u * PI * 0.38), 0.85))
		var hb := max_half_beam * beam_env
		var sheer_y := 0.56 + 0.14 * pow(maxf(0.0, u), 1.8) + 0.08 * pow(maxf(0.0, -u), 1.8)
		var keel_y := -0.14 + 0.06 * pow(absf(u), 2.4)

		var o_pts: Array[Vector3] = []
		var o_cols: Array[Color] = []
		var i_pts: Array[Vector3] = []
		var i_cols: Array[Color] = []
		for side in range(-n_half_prof, n_half_prof + 1):
			var s_sign := signf(float(side))
			var v := absf(float(side)) / float(n_half_prof) # 0 = quilla, 1 = regala
			var flare := pow(v, 0.62)
			var y_frac := pow(v, 1.38)
			var py := lerpf(keel_y, sheer_y, y_frac)
			var pz := s_sign * hb * flare
			var plank_step := 0.015 if (int(v * 4.0) % 2 == 1 and v > 0.15 and v < 0.96) else 0.0
			var pz_out := pz + s_sign * plank_step
			o_pts.append(Vector3(lx, py, pz_out))
			var c_out := Color("#544335").lerp(Color("#a88b6d"), smoothstep(0.18, 0.88, v))
			o_cols.append(c_out)

			var in_pz := s_sign * maxf(0.0, absf(pz) - wall_thick * (0.45 + 0.55 * v))
			var in_py := py + (wall_thick * 0.85 if v < 0.92 else 0.0)
			i_pts.append(Vector3(clampf(lx, -half_len + wall_thick * 1.4, half_len - wall_thick * 1.6), minf(sheer_y - 0.01, in_py), in_pz))
			var c_in := Color("#624d3b").lerp(Color("#967a5c"), smoothstep(0.2, 0.95, v))
			i_cols.append(c_in)

		outer_rings.append({"pts": o_pts, "cols": o_cols, "x": lx})
		inner_rings.append({"pts": i_pts, "cols": i_cols, "x": lx})

	var st_hull := SurfaceTool.new()
	st_hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_hull.set_smooth_group(-1)
	var prof_cnt := n_half_prof * 2
	for ix in range(n_len):
		var oa: Array = outer_rings[ix]["pts"]
		var ob: Array = outer_rings[ix + 1]["pts"]
		var oca: Array = outer_rings[ix]["cols"]
		var ocb: Array = outer_rings[ix + 1]["cols"]
		var ia: Array = inner_rings[ix]["pts"]
		var ib: Array = inner_rings[ix + 1]["pts"]
		var ica: Array = inner_rings[ix]["cols"]
		var icb: Array = inner_rings[ix + 1]["cols"]
		for j in range(prof_cnt):
			# Casco exterior (babor j=0 -> quilla -> estribor j=prof_cnt) con normales hacia fuera
			_emit_quad_st(
				st_hull,
				oa[j], ob[j], ob[j + 1], oa[j + 1],
				oca[j], ocb[j], ocb[j + 1], oca[j + 1],
				Vector2(float(ix) * 0.25, float(j) * 0.12),
				Vector2(float(ix + 1) * 0.25, float(j) * 0.12),
				Vector2(float(ix + 1) * 0.25, float(j + 1) * 0.12),
				Vector2(float(ix) * 0.25, float(j + 1) * 0.12)
			)
			# Forro interior del casco con normales hacia el hueco del bote
			_emit_quad_st(
				st_hull,
				ia[j], ia[j + 1], ib[j + 1], ib[j],
				ica[j], ica[j + 1], icb[j + 1], icb[j],
				Vector2(float(ix) * 0.25, float(j) * 0.12),
				Vector2(float(ix) * 0.25, float(j + 1) * 0.12),
				Vector2(float(ix + 1) * 0.25, float(j + 1) * 0.12),
				Vector2(float(ix + 1) * 0.25, float(j) * 0.12)
			)
		# Borde superior de regala (babor y estribor) uniendo casco exterior e interior
		_emit_quad_st(
			st_hull,
			oa[0], ia[0], ib[0], ob[0],
			oca[0], ica[0], icb[0], ocb[0],
			Vector2(float(ix) * 0.25, 0.0), Vector2(float(ix) * 0.25, 0.1),
			Vector2(float(ix + 1) * 0.25, 0.1), Vector2(float(ix + 1) * 0.25, 0.0)
		)
		_emit_quad_st(
			st_hull,
			ia[prof_cnt], oa[prof_cnt], ob[prof_cnt], ib[prof_cnt],
			ica[prof_cnt], oca[prof_cnt], ocb[prof_cnt], icb[prof_cnt],
			Vector2(float(ix) * 0.25, 0.0), Vector2(float(ix) * 0.25, 0.1),
			Vector2(float(ix + 1) * 0.25, 0.1), Vector2(float(ix + 1) * 0.25, 0.0)
		)

	# Espejo de popa macizo (ix = 0) cerrando el casco en la parte trasera
	var t_out: Array = outer_rings[0]["pts"]
	var t_in: Array = inner_rings[0]["pts"]
	for j in range(prof_cnt):
		var kc := Color("#6a533f")
		_emit_quad_st(
			st_hull,
			t_out[j], t_out[j + 1], t_in[j + 1], t_in[j],
			kc, kc, kc.lightened(0.08), kc.lightened(0.08),
			Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.2), Vector2(0, 0.2)
		)

	st_hull.generate_normals()
	var hull_inst := MeshInstance3D.new()
	hull_inst.name = "BoatHullMesh"
	hull_inst.mesh = st_hull.commit()
	hull_inst.material_override = hull_material
	hull_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(hull_inst)

	# Quilla exterior, roda de proa y tablazón de fondo interior
	_create_box_prop(parent, "BoatKeelBeam", Vector3(0.0, -0.15, 0.0), Vector3(half_len * 1.94, 0.08, 0.10), mat_trim)
	var stem := _create_box_prop(parent, "BoatBowStempost", Vector3(half_len - 0.02, 0.34, 0.0), Vector3(0.10, 0.72, 0.10), mat_trim)
	stem.rotation.z = -0.26
	for fb_v in [-0.14, 0.0, 0.14]:
		var fb_z := float(fb_v)
		_create_box_prop(parent, "BoatFloorboard_%d" % int((fb_z + 0.2) * 10), Vector3(-0.08, -0.02, fb_z), Vector3(3.15, 0.035, 0.12), mat_inner)

	# Cuadernas transversales interiores
	for r_i in range(6):
		var rx := lerpf(-1.55, 1.45, float(r_i) / 5.0)
		var rib_w := max_half_beam * cos((rx / half_len) * 1.08) * 0.83
		_create_box_prop(parent, "BoatFloorRib_%d" % r_i, Vector3(rx, -0.01, 0.0), Vector3(0.06, 0.045, rib_w), mat_trim)

	# Tres bancadas robustas de boga + banco de popa + triángulo de proa para 4-6 viajeros
	for th_v in [-1.05, 0.0, 0.95]:
		var th_x := float(th_v)
		var th_span := max_half_beam * cos((th_x / half_len) * 1.05) * 1.82
		_create_box_prop(parent, "BoatThwart_%d" % int((th_x + 2.0) * 10), Vector3(th_x, 0.38, 0.0), Vector3(0.32, 0.055, th_span), mat_hull)
	_create_box_prop(parent, "BoatSternSeat", Vector3(-1.95, 0.40, 0.0), Vector3(0.42, 0.055, 0.76), mat_hull)
	_create_box_prop(parent, "BoatBowDeck", Vector3(1.85, 0.44, 0.0), Vector3(0.45, 0.05, 0.54), mat_hull)


	var oars: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var suffix := "Port" if side < 0.0 else "Stbd"
		var pin := Vector3(-0.42, 0.64, side * HALF_BEAM * 0.96)
		_create_cylinder(parent, "Rowlock_" + suffix, pin, 0.027, 0.15, mat_iron)
		var pivot := Node3D.new()
		pivot.name = "OarPivot_" + suffix
		pivot.position = pin
		pivot.rotation.y = PI if side < 0.0 else 0.0
		parent.add_child(pivot)
		var shaft := _create_cylinder(pivot, "OarShaft", Vector3(0, 0, 0.48), 0.024, 2.28, mat_trim)
		shaft.rotation.x = PI * 0.5
		_create_box_prop(pivot, "OarBlade", Vector3(0, 0, 1.57), Vector3(0.17, 0.033, 0.62), mat_trim)
		oars.append(pivot)

	_create_cylinder(parent, "BoatMooringCleatBow", Vector3(2.12, 0.66, 0.0), 0.035, 0.14, mat_iron)
	_create_cylinder(parent, "BoatMooringCleatStern", Vector3(-2.14, 0.60, -0.18), 0.035, 0.14, mat_iron)
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color("#ffc879")
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color("#e98939")
	_create_box_prop(parent, "BowLantern", Vector3(1.84, 0.57, 0.0), Vector3(0.11, 0.18, 0.11), lantern_mat)
	_create_box_prop(parent, "BowLanternCap", Vector3(1.84, 0.68, 0.0), Vector3(0.14, 0.045, 0.14), mat_iron)
	return oars

static func _create_box_prop(parent: Node, prop_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.name = prop_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst

static func _create_cylinder(parent: Node, prop_name: String, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var inst := MeshInstance3D.new()
	inst.name = prop_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst

static func _emit_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c0: Color, c1: Color, c2: Color, c3: Color, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
	st.set_color(c3); st.set_uv(uv3); st.add_vertex(p3)
	st.set_color(c2); st.set_uv(uv2); st.add_vertex(p2)
	st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
	st.set_color(c2); st.set_uv(uv2); st.add_vertex(p2)
	st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)

