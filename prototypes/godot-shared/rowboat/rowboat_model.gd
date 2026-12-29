extends RefCounted
## The expedition's clinker-built oak boat (shared across El Retiro, Pecio del Rosa de los Vientos and Pleamar).
## Bow +X, port -Z, starboard +Z. Preserves exact SEATS, OarPivot_Port/Stbd, BoatHullMesh and BowLantern contracts.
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
		tinted.albedo_color = tinted.albedo_color.lightened(0.26)
		tinted.vertex_color_use_as_albedo = true
		tinted.vertex_color_is_srgb = true
		tinted.roughness = clampf(tinted.roughness, 0.58, 0.80)
		tinted.cull_mode = BaseMaterial3D.CULL_DISABLED
		hull_material = tinted

	var trim_material := mat_trim
	if mat_trim is BaseMaterial3D:
		var t_dup := mat_trim.duplicate() as BaseMaterial3D
		t_dup.albedo_color = t_dup.albedo_color.lerp(Color("#4c331e"), 0.25)
		t_dup.roughness = 0.62
		trim_material = t_dup

	var inner_material := mat_inner
	if mat_inner is BaseMaterial3D:
		var i_dup := mat_inner.duplicate() as BaseMaterial3D
		i_dup.albedo_color = i_dup.albedo_color.lightened(0.12)
		i_dup.roughness = 0.72
		inner_material = i_dup

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color("#b89048")
	brass_mat.metallic = 0.78
	brass_mat.roughness = 0.34

	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color("#bfa274")
	rope_mat.roughness = 0.94

	var canvas_mat := StandardMaterial3D.new()
	canvas_mat.albedo_color = Color("#9b8c72")
	canvas_mat.roughness = 0.92

	var leather_mat := StandardMaterial3D.new()
	leather_mat.albedo_color = Color("#5a351e")
	leather_mat.roughness = 0.76

	var half_len := HALF_LENGTH
	var max_half_beam := HALF_BEAM
	var wall_thick := 0.068
	var n_len := 22
	var n_half_prof := 8

	var outer_rings: Array = []
	var inner_rings: Array = []
	var port_gunwale: Array[Vector3] = []
	var stbd_gunwale: Array[Vector3] = []

	for ix in range(n_len + 1):
		var u := lerpf(-1.0, 1.0, float(ix) / float(n_len)) # -1 = popa, +1 = proa
		var lx := u * half_len
		# Manga armoniosa con proa estilizada y espejo de popa firme
		var beam_env: float
		if u >= 0.0:
			beam_env = maxf(0.035, pow(cos(u * PI * 0.5), 0.74))
		else:
			beam_env = maxf(0.36, pow(cos(u * PI * 0.36), 0.82))
		var hb := max_half_beam * beam_env
		var sheer_y := 0.55 + 0.19 * pow(maxf(0.0, u), 1.85) + 0.10 * pow(maxf(0.0, -u), 1.85)
		var keel_y := -0.15 + 0.075 * pow(absf(u), 2.3)

		var o_pts: Array[Vector3] = []
		var o_cols: Array[Color] = []
		var i_pts: Array[Vector3] = []
		var i_cols: Array[Color] = []
		for side in range(-n_half_prof, n_half_prof + 1):
			var s_sign := signf(float(side))
			var v := absf(float(side)) / float(n_half_prof) # 0 = quilla, 1 = regala
			var flare := pow(v, 0.58)
			var y_frac := pow(v, 1.34)
			var py := lerpf(keel_y, sheer_y, y_frac)
			var pz := s_sign * hb * flare
			# Tingladillo (clinker strakes): solapes nítidos en 5 tracas con ligera veta de madera
			var strake_idx := int(floor(v * 5.0))
			var plank_step := (0.017 if (strake_idx % 2 == 1) else 0.004) * smoothstep(0.12, 0.28, v) * (1.0 - smoothstep(0.92, 1.0, v))
			var pz_out := pz + s_sign * plank_step
			o_pts.append(Vector3(lx, py, pz_out))
			# Gradiente realista: obra viva alquitranada y húmeda -> roble miel cálido -> franja ribeteada en regala
			var hull_dark := Color("#392a1e")
			var hull_mid := Color("#7d5b3d")
			var hull_warm := Color("#ba9468")
			var c_out := hull_dark.lerp(hull_mid, smoothstep(0.08, 0.45, v)).lerp(hull_warm, smoothstep(0.45, 0.90, v))
			if strake_idx % 2 == 1 and v > 0.14 and v < 0.95:
				c_out = c_out.darkened(0.08)
			if v >= 0.88:
				c_out = c_out.lerp(Color("#4c3624"), 0.45) # Franja decorativa bajo regala
			# Ligero desgaste salino hacia la proa
			c_out = c_out.lerp(Color("#a89378"), 0.10 * maxf(0.0, u))
			o_cols.append(c_out)

			var in_pz := s_sign * maxf(0.0, absf(pz) - wall_thick * (0.42 + 0.58 * v))
			var in_py := py + (wall_thick * 0.82 if v < 0.94 else 0.0)
			i_pts.append(Vector3(clampf(lx, -half_len + wall_thick * 1.35, half_len - wall_thick * 1.55), minf(sheer_y - 0.008, in_py), in_pz))
			var c_in := Color("#543f2d").lerp(Color("#a4845e"), smoothstep(0.18, 0.95, v))
			if strake_idx % 2 == 1:
				c_in = c_in.darkened(0.06)
			i_cols.append(c_in)

		outer_rings.append({"pts": o_pts, "cols": o_cols, "x": lx, "hb": hb, "sheer": sheer_y, "keel": keel_y})
		inner_rings.append({"pts": i_pts, "cols": i_cols, "x": lx})
		port_gunwale.append(o_pts[0])
		stbd_gunwale.append(o_pts[n_half_prof * 2])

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
			_emit_quad_st(
				st_hull,
				oa[j], ob[j], ob[j + 1], oa[j + 1],
				oca[j], ocb[j], ocb[j + 1], oca[j + 1],
				Vector2(float(ix) * 0.22, float(j) * 0.14),
				Vector2(float(ix + 1) * 0.22, float(j) * 0.14),
				Vector2(float(ix + 1) * 0.22, float(j + 1) * 0.14),
				Vector2(float(ix) * 0.22, float(j + 1) * 0.14)
			)
			_emit_quad_st(
				st_hull,
				ia[j], ia[j + 1], ib[j + 1], ib[j],
				ica[j], ica[j + 1], icb[j + 1], icb[j],
				Vector2(float(ix) * 0.22, float(j) * 0.14),
				Vector2(float(ix) * 0.22, float(j + 1) * 0.14),
				Vector2(float(ix + 1) * 0.22, float(j + 1) * 0.14),
				Vector2(float(ix + 1) * 0.22, float(j) * 0.14)
			)
		# Borde superior de regala uniendo forro exterior e interior
		_emit_quad_st(
			st_hull,
			oa[0], ia[0], ib[0], ob[0],
			oca[0], ica[0], icb[0], ocb[0],
			Vector2(float(ix) * 0.22, 0.0), Vector2(float(ix) * 0.22, 0.1),
			Vector2(float(ix + 1) * 0.22, 0.1), Vector2(float(ix + 1) * 0.22, 0.0)
		)
		_emit_quad_st(
			st_hull,
			ia[prof_cnt], oa[prof_cnt], ob[prof_cnt], ib[prof_cnt],
			ica[prof_cnt], oca[prof_cnt], ocb[prof_cnt], icb[prof_cnt],
			Vector2(float(ix) * 0.22, 0.0), Vector2(float(ix) * 0.22, 0.1),
			Vector2(float(ix + 1) * 0.22, 0.1), Vector2(float(ix + 1) * 0.22, 0.0)
		)

	# Espejo de popa reforzado (ix = 0)
	var t_out: Array = outer_rings[0]["pts"]
	var t_in: Array = inner_rings[0]["pts"]
	for j in range(prof_cnt):
		var kc := Color("#664d36") if (j % 2 == 0) else Color("#795d43")
		_emit_quad_st(
			st_hull,
			t_out[j], t_out[j + 1], t_in[j + 1], t_in[j],
			kc, kc, kc.lightened(0.10), kc.lightened(0.10),
			Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.2), Vector2(0, 0.2)
		)

	st_hull.generate_normals()
	var hull_inst := MeshInstance3D.new()
	hull_inst.name = "BoatHullMesh"
	hull_inst.mesh = st_hull.commit()
	hull_inst.material_override = hull_material
	hull_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(hull_inst)

	# Cintones / regalas curvas moldeadas en madera oscura barnizada a lo largo de babor y estribor
	var gunwale_mesh := _build_curved_rail_mesh(port_gunwale, stbd_gunwale, 0.044, 0.052)
	var gunwale_inst := MeshInstance3D.new()
	gunwale_inst.name = "BoatGunwaleTrimMesh"
	gunwale_inst.mesh = gunwale_mesh
	gunwale_inst.material_override = trim_material
	gunwale_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(gunwale_inst)

	# Quilla robusta, roda curva de proa y tajamar de hierro forjado
	_create_box_prop(parent, "BoatKeelBeam", Vector3(0.0, -0.16, 0.0), Vector3(half_len * 1.94, 0.09, 0.11), trim_material)
	var stem := _create_box_prop(parent, "BoatBowStempost", Vector3(half_len - 0.03, 0.36, 0.0), Vector3(0.11, 0.80, 0.11), trim_material)
	stem.rotation.z = -0.25
	var iron_cutwater := _create_box_prop(parent, "BoatBowIronBand", Vector3(half_len + 0.035, 0.36, 0.0), Vector3(0.032, 0.78, 0.065), mat_iron)
	iron_cutwater.rotation.z = -0.25
	# Herrajes de timón en espejo de popa (hembras de hierro)
	_create_box_prop(parent, "BoatSternPintleTop", Vector3(-half_len - 0.02, 0.44, 0.0), Vector3(0.06, 0.055, 0.09), mat_iron)
	_create_box_prop(parent, "BoatSternPintleBot", Vector3(-half_len - 0.02, 0.14, 0.0), Vector3(0.06, 0.055, 0.09), mat_iron)

	# Panas / tablazón de fondo interior en listones separados (duckboard bilge grating)
	for fb_z: float in [-0.26, -0.13, 0.0, 0.13, 0.26]:
		var plank_len := 3.18 if absf(fb_z) < 0.18 else 2.55
		_create_box_prop(parent, "BoatFloorboard_%d" % int((fb_z + 0.3) * 20), Vector3(-0.08, -0.025, fb_z), Vector3(plank_len, 0.032, 0.098), inner_material)

	# 8 Cuadernas curvas interiores siguiendo la silueta del casco + ligazones laterales
	for r_i in range(8):
		var ring_idx := clampi(2 + r_i * 2, 1, n_len - 1)
		var ring: Dictionary = inner_rings[ring_idx]
		var pts: Array = ring["pts"]
		var rx: float = float(ring["x"])
		var rib_w := float(outer_rings[ring_idx]["hb"]) * 0.86
		_create_box_prop(parent, "BoatFloorRib_%d" % r_i, Vector3(rx, -0.005, 0.0), Vector3(0.055, 0.044, rib_w * 1.15), trim_material)
		# Brazos laterales de cuaderna pegados a babor y estribor
		for s_idx in [1, prof_cnt - 1]:
			var p_low: Vector3 = pts[clampi(s_idx + (2 if s_idx == 1 else -2), 0, prof_cnt)]
			var p_hi: Vector3 = pts[s_idx]
			var mid := p_low.lerp(p_hi, 0.5)
			var seg_v := p_hi - p_low
			var side_rib := _create_box_prop(parent, "BoatSideRib_%d_%d" % [r_i, s_idx], mid, Vector3(0.048, seg_v.length(), 0.042), trim_material)
			side_rib.rotation.x = atan2(seg_v.z, maxf(0.01, seg_v.y))

	# Tres bancadas robustas biseladas con cartelas/escuadras de hierro forjado + popa + cubierta de proa
	for th_x: float in [-1.05, 0.0, 0.95]:
		var th_span := max_half_beam * cos((th_x / half_len) * 1.05) * 1.80
		_create_box_prop(parent, "BoatThwart_%d" % int((th_x + 2.0) * 10), Vector3(th_x, 0.382, 0.0), Vector3(0.31, 0.052, th_span), inner_material)
		_create_box_prop(parent, "BoatThwartLip_%d" % int((th_x + 2.0) * 10), Vector3(th_x, 0.352, 0.0), Vector3(0.24, 0.028, th_span * 0.96), trim_material)
		for ks: float in [-1.0, 1.0]:
			_create_box_prop(parent, "BoatThwartKnee_%d_%d" % [int((th_x + 2.0) * 10), int(ks + 2)], Vector3(th_x, 0.39, ks * (th_span * 0.46)), Vector3(0.20, 0.048, 0.055), mat_iron)
	_create_box_prop(parent, "BoatSternSeat", Vector3(-1.95, 0.402, 0.0), Vector3(0.42, 0.052, 0.78), inner_material)
	_create_box_prop(parent, "BoatBowDeck", Vector3(1.85, 0.445, 0.0), Vector3(0.48, 0.048, 0.56), inner_material)
	_create_box_prop(parent, "BoatBowDeckTrim", Vector3(1.61, 0.452, 0.0), Vector3(0.055, 0.065, 0.64), trim_material)

	# Remos esculpidos con empuñadura, collarín de cuero y pala afilada + toletes de latón/hierro
	var oars: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var suffix := "Port" if side < 0.0 else "Stbd"
		var pin := Vector3(-0.42, 0.64, side * HALF_BEAM * 0.96)
		_create_cylinder(parent, "Rowlock_" + suffix, pin, 0.028, 0.16, brass_mat)
		_create_box_prop(parent, "RowlockPlate_" + suffix, pin + Vector3(0.0, -0.05, 0.0), Vector3(0.16, 0.022, 0.062), mat_iron)
		var pivot := Node3D.new()
		pivot.name = "OarPivot_" + suffix
		pivot.position = pin
		pivot.rotation.y = PI if side < 0.0 else 0.0
		parent.add_child(pivot)
		var shaft := _create_cylinder(pivot, "OarShaft", Vector3(0, 0, 0.48), 0.024, 2.28, trim_material)
		shaft.rotation.x = PI * 0.5
		var collar := _create_cylinder(pivot, "OarLeatherCollar", Vector3(0, 0, 0.02), 0.032, 0.18, leather_mat)
		collar.rotation.x = PI * 0.5
		var grip := _create_cylinder(pivot, "OarHandleGrip", Vector3(0, 0, -0.56), 0.018, 0.24, inner_material)
		grip.rotation.x = PI * 0.5
		_create_box_prop(pivot, "OarBlade", Vector3(0, 0, 1.57), Vector3(0.185, 0.028, 0.64), inner_material)
		_create_box_prop(pivot, "OarBladeSpine", Vector3(0, 0, 1.46), Vector3(0.044, 0.038, 0.46), trim_material)
		oars.append(pivot)

	# Cornamusas de amarre en proa y popa + cabo de cáñamo enrollado
	_create_cylinder(parent, "BoatMooringCleatBow", Vector3(2.12, 0.67, 0.0), 0.036, 0.14, mat_iron)
	_create_box_prop(parent, "BoatMooringCleatBowHorns", Vector3(2.12, 0.72, 0.0), Vector3(0.22, 0.032, 0.042), mat_iron)
	_create_cylinder(parent, "BoatMooringCleatStern", Vector3(-2.14, 0.61, -0.18), 0.035, 0.14, mat_iron)
	_create_box_prop(parent, "BoatMooringCleatSternHorns", Vector3(-2.14, 0.66, -0.18), Vector3(0.042, 0.032, 0.18), mat_iron)

	# Rollos de cabo de amarre en la cubierta de proa (sin invadir ningún asiento SEATS)
	for c_i in range(3):
		var coil := MeshInstance3D.new()
		coil.name = "BowRopeCoil_%d" % c_i
		var tm := TorusMesh.new()
		tm.inner_radius = 0.07 + float(c_i) * 0.028
		tm.outer_radius = 0.105 + float(c_i) * 0.028
		tm.rings = 16
		tm.ring_segments = 8
		coil.mesh = tm
		coil.material_override = rope_mat
		coil.position = Vector3(1.88, 0.488 + float(c_i) * 0.016, 0.16)
		parent.add_child(coil)

	# Petate de lona enrollado bajo la cubierta de proa + barrilito de agua en popa estribor (libres de SEATS)
	var pack := _create_cylinder(parent, "BowCanvasBedroll", Vector3(1.66, 0.24, -0.05), 0.12, 0.46, canvas_mat)
	pack.rotation.x = PI * 0.5
	pack.rotation.y = 0.14
	for strap_z: float in [-0.14, 0.14]:
		var stp := _create_cylinder(parent, "BowPackStrap_%d" % int((strap_z + 0.2) * 10), Vector3(1.66, 0.24, -0.05 + strap_z), 0.125, 0.035, leather_mat)
		stp.rotation.x = PI * 0.5
	var cask := _create_cylinder(parent, "SternWaterCask", Vector3(-1.58, 0.17, 0.27), 0.13, 0.30, trim_material)
	cask.rotation.z = 0.08
	_create_cylinder(parent, "SternCaskHoopTop", Vector3(-1.58, 0.25, 0.27), 0.134, 0.026, mat_iron)
	_create_cylinder(parent, "SternCaskHoopBot", Vector3(-1.58, 0.09, 0.27), 0.134, 0.026, mat_iron)

	# Farol marítimo de proa forjado con jaula de hierro, vidrio ámbar luminoso y reflejo cálido
	var lantern_post := _create_cylinder(parent, "BowLanternPost", Vector3(1.94, 0.56, -0.14), 0.018, 0.36, mat_iron)
	lantern_post.rotation.z = -0.12
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color("#ffd996")
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color("#ff9838")
	lantern_mat.emission_energy_multiplier = 2.1
	lantern_mat.roughness = 0.25
	_create_box_prop(parent, "BowLantern", Vector3(1.84, 0.58, 0.0), Vector3(0.115, 0.19, 0.115), lantern_mat)
	_create_box_prop(parent, "BowLanternBase", Vector3(1.84, 0.48, 0.0), Vector3(0.145, 0.038, 0.145), mat_iron)
	_create_box_prop(parent, "BowLanternCap", Vector3(1.84, 0.695, 0.0), Vector3(0.155, 0.048, 0.155), mat_iron)
	_create_cylinder(parent, "BowLanternChimney", Vector3(1.84, 0.745, 0.0), 0.035, 0.065, brass_mat)
	for cx: float in [-0.056, 0.056]:
		for cz: float in [-0.056, 0.056]:
			_create_box_prop(parent, "BowLanternBar_%d_%d" % [int(cx * 100), int(cz * 100)], Vector3(1.84 + cx, 0.58, cz), Vector3(0.014, 0.20, 0.014), mat_iron)

	var lantern_light := OmniLight3D.new()
	lantern_light.name = "BowLanternGlowLight"
	lantern_light.light_color = Color("#ffaa4c")
	lantern_light.omni_range = 3.8
	lantern_light.omni_attenuation = 1.4
	lantern_light.light_energy = 0.75
	lantern_light.shadow_enabled = false
	lantern_light.position = Vector3(1.84, 0.64, 0.0)
	parent.add_child(lantern_light)

	return oars

static func _build_curved_rail_mesh(port_pts: Array[Vector3], stbd_pts: Array[Vector3], half_w: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side_pts in [port_pts, stbd_pts]:
		var pts: Array[Vector3] = side_pts
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var sgn := -1.0 if (a.z + b.z) < 0.0 else 1.0
			var out_v := Vector3(0.0, 0.0, sgn * half_w)
			var up_v := Vector3(0.0, height, 0.0)
			var a_in := a - out_v * 0.4
			var a_out := a + out_v
			var b_in := b - out_v * 0.4
			var b_out := b + out_v
			# Cara superior de regala
			_emit_quad_st(st, a_in + up_v, b_in + up_v, b_out + up_v, a_out + up_v, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			# Cara exterior del cintón
			_emit_quad_st(st, a_out, b_out, b_out + up_v, a_out + up_v, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			# Cara interior del cintón
			_emit_quad_st(st, b_in, a_in, a_in + up_v, b_in + up_v, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	st.generate_normals()
	return st.commit()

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
