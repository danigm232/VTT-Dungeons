class_name TravelCoastalStrip
extends Node2D
## EXP01-R3 Continuous Maritime Coastal Strip Architecture (100% 2D, 0 Node3D, 100% OPAQUE).
##
## Replaces isolated rectangular landmark cutouts floating over empty sea with a single
## continuous volcanic Stormwreck Isle coastline built in shared world coordinates:
##   - Continuous west coast -> Retiro del Dragon integrated seamlessly into the strip ->
##     extended intermediate coastline (basalt cliffs, coastal pine forests, rocky slopes,
##     small natural coves, basalt arches/buttresses) -> Campamento Playa carved as a
##     natural concave depression in the same coastline -> northern volcanic cape tapering
##     organically into the sea -> volcanic islet chain toward the Compass Rose Wreck!
##
## ZERO gradient/alpha/fog hacks to hide seams: every mesh & landform is physically opaque.

var strip_mat: ShaderMaterial = null
var back_ridge_mat: ShaderMaterial = null
var back_ridge_mesh: MeshInstance2D = null
var main_coast_mesh: MeshInstance2D = null
var shore_refl_mesh: MeshInstance2D = null
var props_root: Node2D = null

var _retiro_x: float = 317.0
var _playa_x: float = 2938.0
var _cape_end_x: float = 3940.0
var _base_waterline_y: float = 608.0
var _px_per_km: float = 1440.0
var _base_origin: Vector2 = Vector2.ZERO

func build_r1_continuous_coast(
	px_per_km: float,
	retiro_x: float,
	playa_x: float,
	waterline_y: float,
	env_owner: Node,
	foliage_mat: Material,
	reflection_mat: Material
) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	_px_per_km = px_per_km
	_retiro_x = retiro_x
	_playa_x = playa_x
	_cape_end_x = playa_x + 980.0
	_base_waterline_y = waterline_y
	_base_origin = Vector2.ZERO
	position = Vector2.ZERO
	scale = Vector2.ONE

	var sh: Shader = env_owner.call("_load_shader", "travel_coastal_strip_2d.gdshader")
	var tex_basalt: Texture2D = env_owner.call("_load_art_v3", "v3_terrain_basalt.png")
	if sh != null:
		strip_mat = ShaderMaterial.new()
		strip_mat.shader = sh
		strip_mat.set_shader_parameter("ridge_tint_mix", 0.0)
		if tex_basalt != null:
			strip_mat.set_shader_parameter("tex_basalt", tex_basalt)
		back_ridge_mat = ShaderMaterial.new()
		back_ridge_mat.shader = sh
		back_ridge_mat.set_shader_parameter("ridge_tint_mix", 0.32)
		if tex_basalt != null:
			back_ridge_mat.set_shader_parameter("tex_basalt", tex_basalt)

	# 1. Secondary Back Volcanic Ridge (gives real inland thickness behind the continuous coastal cliffs, 100% OPAQUE!)
	back_ridge_mesh = _build_strip_mesh("CoastalBackRidgeMesh", -1380.0, _cape_end_x + 120.0, 24.0, true, back_ridge_mat, -20)
	add_child(back_ridge_mesh)

	# 2. Main Foreground Continuous Coastal Strip (exact 1.0x shared world coordinates, 100% OPAQUE!)
	main_coast_mesh = _build_strip_mesh("CoastalMainStripMesh", -1320.0, _cape_end_x, 18.0, false, strip_mat, -18)
	add_child(main_coast_mesh)

	# 3. Seamless water contact is rendered directly by travel_coastal_strip_2d.gdshader (no segmented vertical quad bands!)
	shore_refl_mesh = null

	# 4. Intermediate terrain details in the SAME 1.0x coordinate space:
	#    basalt cliff buttresses, sea arch, coastal pine forests & rocky cove boulders!
	props_root = Node2D.new()
	props_root.name = "CoastalStripProps"
	props_root.z_index = -17
	add_child(props_root)
	_populate_intermediate_coastal_features(env_owner, foliage_mat)

func eval_coast_profile(wx: float, is_back_ridge: bool = false) -> Dictionary:
	## Deterministic shared elevation profile of Stormwreck Isle's continuous R1 coastline:
	## - West continuous cliffs (-1320 .. retiro_x - 360)
	## - Seamless join into Retiro del Dragon's west & east capes (around retiro_x)
	## - Rich intermediate coastline (~1700px): basalt bluffs, pine forest hills, 2 small natural coves, sea-arch headland
	## - Natural concave depression hosting Campamento Playa (around playa_x) flanked by two dark volcanic headlands
	## - Northern cape sloping organically down to sea level at _cape_end_x (ZERO vertical cutoffs!)
	var cape_x0 := _cape_end_x - 420.0
	var cape_x1 := _cape_end_x + (120.0 if is_back_ridge else 0.0)
	if wx >= cape_x1:
		return {"height_px": 0.0, "cove_mask": 0.0, "slope": 0.5}

	# Base organic volcanic terrain relief along the peninsula
	var n1 := sin(wx * 0.0042 + 0.6) * 28.0 + cos(wx * 0.0096 - 1.1) * 16.0
	var n2 := sin(wx * 0.021 + 2.3) * 8.5 + cos(wx * 0.043 - 0.5) * 4.0
	var base_h := (152.0 if is_back_ridge else 112.0) + n1 + n2

	# West flank continuity (rises slightly toward main Stormwreck massif left of Retiro)
	var west_mass := smoothstep(_retiro_x - 340.0, _retiro_x - 1150.0, wx) * (76.0 if is_back_ridge else 46.0)
	base_h += west_mass

	# Seamless integration pocket around Retiro del Dragon (retiro_x):
	# Retiro's 6 real 3D->2D depth planes (D1..D6) span +-720px with full opaque mountain & headland backing!
	# Dip BOTH main coastal strip AND back ridge cleanly to 0 across Retiro's bay (|wx - retiro_x| < 580)
	# so ZERO pale procedural shoreline bar ever pokes below Retiro's basalt cliffs, beach, lagoon or pier!
	var d_ret := absf(wx - _retiro_x)
	var ret_inner := 1.0 - smoothstep(575.0, 745.0, d_ret)
	if not is_back_ridge:
		base_h *= (1.0 - ret_inner)
	else:
		var ret_east_open := smoothstep(_retiro_x - 160.0, _retiro_x + 340.0, wx) * (1.0 - smoothstep(_retiro_x + 760.0, _retiro_x + 1280.0, wx))
		base_h -= ret_east_open * 58.0
		base_h *= (1.0 - ret_inner)

	# Intermediate coastal headland & forested hill between Retiro and Campamento Playa
	var mid_x := lerpf(_retiro_x, _playa_x, 0.56)
	var mid_headland := exp(-pow((wx - mid_x) / 310.0, 2.0)) * (62.0 if is_back_ridge else 52.0)
	base_h += mid_headland

	# Small natural intermediate cove #1 (~36% from Retiro to Playa)
	var cove1_x := lerpf(_retiro_x, _playa_x, 0.37)
	var cove1_m := exp(-pow((wx - cove1_x) / 115.0, 2.0))
	if not is_back_ridge:
		base_h = lerpf(base_h, 36.0 + n2 * 0.3, cove1_m * 0.78)

	# Small natural intermediate cove #2 (~73% from Retiro to Playa, small sheltered boulder inlet)
	var cove2_x := lerpf(_retiro_x, _playa_x, 0.73)
	var cove2_m := exp(-pow((wx - cove2_x) / 96.0, 2.0))
	if not is_back_ridge:
		base_h = lerpf(base_h, 42.0 + n2 * 0.3, cove2_m * 0.68)

	# Campamento Playa integrated as a NATURAL CONCAVE COASTAL DEPRESSION (Point 6):
	# Framed by a dark volcanic headland on the west (playa_x - 340) and east (playa_x + 340),
	# opening cleanly at the cove mouth (|d_playa| < 215) so the 3D->2D sandy beach & dark basalt headlands
	# sit directly on the real ocean waterline without any green strip peeking under the sand!
	var d_playa := wx - _playa_x
	var playa_shoulder_w := exp(-pow((d_playa + 325.0) / 145.0, 2.0)) * (48.0 if is_back_ridge else 46.0)
	var playa_shoulder_e := exp(-pow((d_playa - 330.0) / 145.0, 2.0)) * (44.0 if is_back_ridge else 42.0)
	base_h += playa_shoulder_w + playa_shoulder_e
	var playa_mouth := 1.0 - smoothstep(195.0, 295.0, absf(d_playa))
	var playa_bowl := exp(-pow(d_playa / 225.0, 2.0))
	if not is_back_ridge:
		base_h *= (1.0 - playa_mouth)
	else:
		base_h = lerpf(base_h, 96.0 + n2 * 0.4, playa_bowl * 0.55)
		base_h *= (1.0 - (1.0 - smoothstep(140.0, 240.0, absf(d_playa))) * 0.88)

	# Natural northern volcanic cape taper descending smoothly to sea level at _cape_end_x (ZERO vertical cut!)
	var cape_taper := 1.0 - smoothstep(cape_x0, cape_x1, wx)
	base_h *= pow(clampf(cape_taper, 0.0, 1.0), 0.88)

	var cove_mask := clampf(maxf(cove1_m * 0.92, maxf(cove2_m * 0.75, playa_bowl * 0.95)), 0.0, 1.0) * (1.0 - smoothstep(cape_x0 + 80.0, cape_x1, wx))
	return {
		"height_px": maxf(0.0, base_h),
		"cove_mask": cove_mask,
	}

func _build_strip_mesh(node_name: String, x0: float, x1: float, step_px: float, is_back: bool, mat: Material, z_idx: int) -> MeshInstance2D:
	var count := maxi(4, int(ceil((x1 - x0) / step_px)) + 1)
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	var heights: Array[float] = []
	var coves: Array[float] = []
	var xs: Array[float] = []
	for i in range(count):
		var wx := minf(x1, x0 + float(i) * step_px)
		var prof := eval_coast_profile(wx, is_back)
		xs.append(wx)
		heights.append(float(prof["height_px"]))
		coves.append(float(prof["cove_mask"]))

	# Subdivide vertically (6 bands) so shoreline, basalt cliff wall, and upper moss cap interpolate cleanly
	var v_bands := 6
	var back_flag := 1.0 if is_back else 0.0
	var y_base := _base_waterline_y + (2.0 if not is_back else -2.0)

	for i in range(count - 1):
		var xa := xs[i]
		var xb := xs[i + 1]
		var ha := heights[i]
		var hb := heights[i + 1]
		if ha <= 0.15 and hb <= 0.15:
			continue
		var ca := coves[i]
		var cb := coves[i + 1]
		var slope_a := clampf(0.52 + (hb - ha) / maxf(1.0, xb - xa) * 0.65, 0.12, 0.95)
		var slope_b := slope_a
		if i + 2 < count:
			slope_b = clampf(0.52 + (heights[i + 2] - hb) / maxf(1.0, xs[i + 2] - xb) * 0.65, 0.12, 0.95)

		for vb in range(v_bands):
			var v0 := float(vb) / float(v_bands)
			var v1 := float(vb + 1) / float(v_bands)
			var ya0 := y_base - ha * v0
			var ya1 := y_base - ha * v1
			var yb0 := y_base - hb * v0
			var yb1 := y_base - hb * v1
			var col_a := Color(slope_a, ca, back_flag, 1.0)
			var col_b := Color(slope_b, cb, back_flag, 1.0)

			verts.append_array([
				Vector2(xa, ya0), Vector2(xb, yb0), Vector2(xb, yb1),
				Vector2(xa, ya0), Vector2(xb, yb1), Vector2(xa, ya1),
			])
			uvs.append_array([
				Vector2(xa, v0), Vector2(xb, v0), Vector2(xb, v1),
				Vector2(xa, v0), Vector2(xb, v1), Vector2(xa, v1),
			])
			cols.append_array([col_a, col_b, col_b, col_a, col_b, col_a])

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	var amesh := ArrayMesh.new()
	if not verts.is_empty():
		amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	var mi := MeshInstance2D.new()
	mi.name = node_name
	mi.mesh = amesh
	mi.material = mat
	mi.z_index = z_idx
	return mi

func _build_shore_reflection_mesh(x0: float, x1: float, step_px: float, refl_mat: Material, z_idx: int) -> MeshInstance2D:
	var count := maxi(4, int(ceil((x1 - x0) / step_px)) + 1)
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var y_top := _base_waterline_y - 1.0
	for i in range(count - 1):
		var xa := minf(x1, x0 + float(i) * step_px)
		var xb := minf(x1, x0 + float(i + 1) * step_px)
		var ha := float(eval_coast_profile(xa, false)["height_px"])
		var hb := float(eval_coast_profile(xb, false)["height_px"])
		if ha <= 1.0 and hb <= 1.0:
			continue
		var da := clampf(ha * 0.28, 8.0, 44.0)
		var db := clampf(hb * 0.28, 8.0, 44.0)
		var c_top := Color(0.06, 0.14, 0.18, 0.34)
		var c_bot := Color(0.06, 0.14, 0.18, 0.0)
		verts.append_array([
			Vector2(xa, y_top), Vector2(xb, y_top), Vector2(xb, y_top + db),
			Vector2(xa, y_top), Vector2(xb, y_top + db), Vector2(xa, y_top + da),
		])
		cols.append_array([c_top, c_top, c_bot, c_top, c_bot, c_top])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	var amesh := ArrayMesh.new()
	if not verts.is_empty():
		amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance2D.new()
	mi.name = "CoastalShoreReflectionMesh"
	mi.mesh = amesh
	mi.z_index = z_idx
	return mi

func _populate_intermediate_coastal_features(env_owner: Node, foliage_mat: Material) -> void:
	# 1. Basalt cliff buttresses, sea arch & rocky formations integrated along intermediate coast & headlands
	var basalt_tint := Color(0.72, 0.78, 0.80, 1.0)
	var rock_specs := [
		# West/East flank continuity outside Retiro's real 3D->2D capes (keeps full West Coastal Trail & East Headland uncovered!)
		{"tex": "v3_cliff_buttress.png", "x": _retiro_x - 940.0, "sc": Vector2(0.56, 0.46), "flip": false, "y_off": 8.0, "z_off": -1},
		{"tex": "v3_cliff_stepped.png",  "x": _retiro_x - 775.0, "sc": Vector2(0.48, 0.40), "flip": true,  "y_off": 8.0, "z_off": -1},
		{"tex": "v3_flora_boulders.png", "x": _retiro_x + 745.0, "sc": Vector2(0.38, 0.28), "flip": false, "y_off": 6.0, "z_off": -1},
		# Intermediate coastline between Retiro and Campamento Playa (acantilados, arco basalto, escollos!)
		{"tex": "v3_cliff_stepped.png",  "x": lerpf(_retiro_x, _playa_x, 0.28), "sc": Vector2(0.46, 0.38), "flip": false, "y_off": 6.0, "z_off": 1},
		{"tex": "v3_flora_boulders.png", "x": lerpf(_retiro_x, _playa_x, 0.35), "sc": Vector2(0.42, 0.34), "flip": false, "y_off": 4.0, "z_off": 1},
		{"tex": "v3_flora_boulders.png", "x": lerpf(_retiro_x, _playa_x, 0.40), "sc": Vector2(0.36, 0.28), "flip": true,  "y_off": 6.0, "z_off": 1},
		{"tex": "v3_cliff_arch.png",     "x": lerpf(_retiro_x, _playa_x, 0.52), "sc": Vector2(0.52, 0.44), "flip": false, "y_off": 10.0, "z_off": 1},
		{"tex": "v3_cliff_buttress.png", "x": lerpf(_retiro_x, _playa_x, 0.62), "sc": Vector2(0.54, 0.44), "flip": true,  "y_off": 8.0, "z_off": 1},
		{"tex": "v3_flora_boulders.png", "x": lerpf(_retiro_x, _playa_x, 0.72), "sc": Vector2(0.38, 0.30), "flip": false, "y_off": 5.0, "z_off": 1},
		# Volcanic shoulders physically embracing Campamento Playa's natural concave depression (z_off=4 -> z=-13, in front of cove wings at z=-14!)
		{"tex": "v3_cliff_buttress.png", "x": _playa_x - 305.0, "sc": Vector2(0.52, 0.43), "flip": false, "y_off": 8.0, "z_off": 4},
		{"tex": "v3_cliff_stepped.png",  "x": _playa_x + 312.0, "sc": Vector2(0.50, 0.41), "flip": true,  "y_off": 8.0, "z_off": 4},
		# Northern tapering volcanic cape east of Campamento Playa
		{"tex": "v3_cliff_seastack.png", "x": _playa_x + 640.0, "sc": Vector2(0.42, 0.34), "flip": false, "y_off": 6.0, "z_off": 1},
		{"tex": "v3_flora_boulders.png", "x": _playa_x + 840.0, "sc": Vector2(0.44, 0.30), "flip": true,  "y_off": 6.0, "z_off": 1},
	]
	for rs in rock_specs:
		var tex: Texture2D = env_owner.call("_load_art_v3", String(rs["tex"]))
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.flip_h = bool(rs["flip"])
		sp.scale = rs["sc"] as Vector2
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.44)
		sp.position = Vector2(float(rs["x"]), _base_waterline_y + float(rs["y_off"]))
		sp.modulate = basalt_tint
		sp.z_index = int(rs.get("z_off", 1))
		sp.set_meta("env_motion_class", "rigid")
		sp.set_meta("env_tex_name", String(rs["tex"]))
		props_root.add_child(sp)

	# 2. Coastal pine forests rooted naturally along the ridge & slopes — harmonized cool Stormwreck pine palette!
	var pine_texs := [
		"v3_pine_cluster.png",
		"v3_pine_double.png",
		"v3_pine_ancient.png",
		"v3_pine_cluster.png",
		"v3_pine_double.png",
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var px := -1160.0
	while px < _cape_end_x - 200.0:
		# Skip directly over the Retiro 3D->2D core & Campamento Playa 3D->2D sandy bay (they have their own 3D trees!)
		var in_retiro := absf(px - _retiro_x) < 620.0
		var in_playa := absf(px - _playa_x) < 285.0
		if not in_retiro and not in_playa:
			var prof := eval_coast_profile(px, false)
			var h_px := float(prof["height_px"])
			var cove_m := float(prof["cove_mask"])
			if h_px > 58.0 and cove_m < 0.40:
				var tex_name: String = pine_texs[rng.randi() % pine_texs.size()]
				var tex: Texture2D = env_owner.call("_load_art_v3", tex_name)
				if tex != null:
					var sp := Sprite2D.new()
					sp.texture = tex
					sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					sp.material = foliage_mat
					sp.flip_h = rng.randf() > 0.5
					var sc := rng.randf_range(0.14, 0.21) * clampf(h_px / 118.0, 0.72, 1.12)
					sp.scale = Vector2(sc, sc)
					sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.45)
					var slope_drop := rng.randf_range(0.06, 0.22) * h_px
					sp.position = Vector2(px, _base_waterline_y - h_px + slope_drop + 8.0)
					# Cool deep spruce-green tint matching Retiro 3D & Campamento Playa 3D coastal pines
					sp.modulate = Color(rng.randf_range(0.74, 0.84), rng.randf_range(0.88, 0.96), rng.randf_range(0.76, 0.86), 1.0)
					sp.z_index = 2
					sp.set_meta("env_motion_class", "flexible_tree")
					sp.set_meta("env_tex_name", tex_name)
					props_root.add_child(sp)
		px += rng.randf_range(58.0, 92.0)

func apply_depth_transform(pivot_world_x: float, scale_factor: float, target_waterline_y: float) -> void:
	## Transforms the ENTIRE continuous coastline coherently around the approached destination's pivot
	## so Retiro & Campamento Playa NEVER detach from their surrounding cliffs during 90-deg depth approach!
	var sc := clampf(scale_factor, 0.50, 1.65)
	scale = Vector2(sc, sc)
	position = Vector2(
		pivot_world_x - pivot_world_x * sc,
		target_waterline_y - _base_waterline_y * sc
	)
