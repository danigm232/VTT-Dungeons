class_name TravelCoastalStrip
extends Node2D
## EXP01-R3 / CORRECCIÓN 03 (Pass 4 — Island Continuity) Continuous Maritime Coastal Strip Architecture.
## 100% 2D, 0 Node3D, 100% OPAQUE landmass uniting Retiro del Dragón seamlessly with the rest of Stormwreck Isle:
##   - Continuous west Stormwreck cliffs & coastal-trail continuation -> smoothly tucked behind Retiro D3 West cape ->
##     Retiro del Dragón's 6 real 3D->2D depth planes -> smoothly tucked behind Retiro D3 East cape ->
##     continuous basalt & pine peninsula with natural coves & sea-arch -> Campamento Playa natural concave depression ->
##     northern volcanic cape sloping organically into open sea!
##   - Exact waterline continuity (`y = 581.5` matching Retiro D3's shoreline, gliding smoothly to `608.0` at Camp Playa).
##   - Rippled bay water reflections matching Retiro's reflection shader, and live day/dusk/night/fog atmospheric grading!

var strip_mat: ShaderMaterial = null
var back_ridge_mat: ShaderMaterial = null
var refl_strip_mat: ShaderMaterial = null
var rock_prop_mat: ShaderMaterial = null
var _shoulder_rock_mats: Array[ShaderMaterial] = []
var flank_pine_mat: ShaderMaterial = null
var back_pine_mat: ShaderMaterial = null
var _source_foliage_mat: ShaderMaterial = null
var back_ridge_mesh: MeshInstance2D = null
var main_coast_mesh: MeshInstance2D = null
var shore_refl_mesh: MeshInstance2D = null
var back_props_root: Node2D = null
var props_root: Node2D = null

var _retiro_x: float = 317.0
var _playa_x: float = 2938.0
var _coast_dir: float = 1.0
var _cape_end_x: float = 3940.0
var _base_waterline_y: float = 608.0
var _px_per_km: float = 1440.0
var _base_origin: Vector2 = Vector2.ZERO

var _pleamar_end := 0.0

func build_continuous_coast(
	px_per_km: float,
	retiro_x: float,
	playa_x: float,
	waterline_y: float,
	env_owner: Node,
	foliage_mat: Material,
	pleamar_end: float = 0.0
) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_shoulder_rock_mats.clear()

	_px_per_km = px_per_km
	_retiro_x = retiro_x
	_playa_x = playa_x
	_coast_dir = -1.0 if playa_x < retiro_x else 1.0
	_pleamar_end = pleamar_end
	_cape_end_x = pleamar_end + 180.0 if pleamar_end > 0.0 else playa_x + 980.0 * _coast_dir
	_base_waterline_y = waterline_y
	_base_origin = Vector2.ZERO
	position = Vector2.ZERO
	scale = Vector2.ONE

	var sh: Shader = env_owner.call("_load_shader", "travel_coastal_strip_2d.gdshader")
	var refl_sh: Shader = env_owner.call("_load_shader", "travel_coastal_strip_reflection.gdshader")
	var tex_basalt: Texture2D = env_owner.call("_load_art_v3", "v3_terrain_basalt.png")
	if sh != null:
		strip_mat = ShaderMaterial.new()
		strip_mat.shader = sh
		strip_mat.set_shader_parameter("is_back_layer", 0.0)
		strip_mat.set_shader_parameter("pleamar", pleamar_end > 0.0)
		strip_mat.set_shader_parameter("retiro_x", retiro_x)
		strip_mat.set_shader_parameter("playa_x", playa_x)
		strip_mat.set_shader_parameter("coast_dir", _coast_dir)
		strip_mat.set_shader_parameter("ridge_tint_mix", 0.0)
		strip_mat.set_shader_parameter("haze_strength", 0.06)
		strip_mat.set_shader_parameter("rim_strength", 0.16)
		if tex_basalt != null:
			strip_mat.set_shader_parameter("tex_basalt", tex_basalt)
		back_ridge_mat = ShaderMaterial.new()
		back_ridge_mat.shader = sh
		back_ridge_mat.set_shader_parameter("is_back_layer", 1.0)
		back_ridge_mat.set_shader_parameter("retiro_x", retiro_x)
		back_ridge_mat.set_shader_parameter("playa_x", playa_x)
		back_ridge_mat.set_shader_parameter("coast_dir", _coast_dir)
		back_ridge_mat.set_shader_parameter("ridge_tint_mix", 0.18)
		back_ridge_mat.set_shader_parameter("haze_strength", 0.14)
		back_ridge_mat.set_shader_parameter("rim_strength", 0.22)
		if tex_basalt != null:
			back_ridge_mat.set_shader_parameter("tex_basalt", tex_basalt)
	if refl_sh != null:
		refl_strip_mat = ShaderMaterial.new()
		refl_strip_mat.shader = refl_sh
		refl_strip_mat.set_shader_parameter("retiro_x", retiro_x)
		refl_strip_mat.set_shader_parameter("playa_x", playa_x)

	var rock_sh: Shader = env_owner.call("_load_shader", "travel_coastal_rock_prop.gdshader")
	rock_prop_mat = null
	if rock_sh != null:
		rock_prop_mat = ShaderMaterial.new()
		rock_prop_mat.shader = rock_sh
		rock_prop_mat.set_shader_parameter("haze_strength", 0.09)
		rock_prop_mat.set_shader_parameter("rim_strength", 0.20)
		rock_prop_mat.set_shader_parameter("surf_foam_strength", 0.52)

	# Dedicated ShaderMaterial copies of foliage_mat for harmonized Retiro-matching spruces & misty D1 ridge spruces
	flank_pine_mat = null
	back_pine_mat = null
	_source_foliage_mat = foliage_mat as ShaderMaterial
	if _source_foliage_mat != null:
		flank_pine_mat = _source_foliage_mat.duplicate() as ShaderMaterial
		flank_pine_mat.set_shader_parameter("shadow_lift", 0.38)
		flank_pine_mat.set_shader_parameter("coastal_haze", 0.12)
		back_pine_mat = _source_foliage_mat.duplicate() as ShaderMaterial
		back_pine_mat.set_shader_parameter("shadow_lift", 0.25)
		back_pine_mat.set_shader_parameter("coastal_haze", 0.58 if _pleamar_end > 0.0 else 0.80)

	var main_far_x := _retiro_x - 1680.0 * _coast_dir
	var back_far_x := _retiro_x - 1800.0 * _coast_dir
	var back_tip_x := _cape_end_x - 140.0 * _coast_dir
	var main_x0 := minf(main_far_x, _cape_end_x)
	var main_x1 := maxf(main_far_x, _cape_end_x)
	var back_x0 := minf(back_far_x, back_tip_x)
	var back_x1 := maxf(back_far_x, back_tip_x)

	# 1. Continuous Secondary Back Mountain Ridge (z=-27: cleanly behind Retiro D1 (-26), tapering BEFORE cape tip -> ZERO flat grey wedge!)
	back_ridge_mesh = _build_strip_mesh("CoastalBackRidgeMesh", back_x0, back_x1, 18.0, true, back_ridge_mat, -27)
	add_child(back_ridge_mesh)
	back_props_root = Node2D.new()
	back_props_root.name = "CoastalBackRidgePines"
	back_props_root.z_index = -27
	add_child(back_props_root)

	# 2. Rippled Bay Water Reflection Mesh directly under the continuous shoreline (z=-19: behind main strip & D3!)
	shore_refl_mesh = _build_shore_reflection_mesh(main_x0, main_x1, 22.0, refl_strip_mat, -19)
	add_child(shore_refl_mesh)

	# 3. Main Foreground Continuous Coastal Strip (z=-18: strictly behind Retiro D3 (-13) so D3's capes weld cleanly in front!)
	main_coast_mesh = _build_strip_mesh("CoastalMainStripMesh", main_x0, main_x1, 18.0, false, strip_mat, -18)
	add_child(main_coast_mesh)

	# 4. Harmonized coastal boulders, mid-peninsula sea-arch & Stormwreck pine forest rooted seamlessly along the flanks
	props_root = Node2D.new()
	props_root.name = "CoastalStripProps"
	props_root.z_index = -17
	add_child(props_root)
	_populate_intermediate_coastal_features(env_owner, foliage_mat)

func eval_waterline_y(wx: float, is_back: bool = false) -> float:
	## Continuous shoreline Y matching Retiro D3's exact sea contact (`581.5 px`) on West & East flanks,
	## gliding organically forward to `_base_waterline_y` (`608.0 px`) approaching Campamento Playa,
	## with subtle rocky shoreline undulation outside Retiro's weld so the waterline never looks ruler-flat!
	var s := (wx - _retiro_x) * _coast_dir
	var s_playa := (_playa_x - _retiro_x) * _coast_dir
	var t_pen := smoothstep(880.0, s_playa - 420.0, s)
	var wl := lerpf(581.5, _base_waterline_y, t_pen)
	if _pleamar_end > 0.0:
		wl -= smoothstep(770.0, 1640.0, s) * (22.0 + 14.0 * sin(s * 0.0043) + 7.0 * cos(s * 0.012))
	if is_back:
		return wl - 18.0
	var undul_env := smoothstep(620.0, 760.0, absf(wx - _retiro_x))
	wl += (sin(wx * 0.024 + 0.7) * 1.6 + cos(wx * 0.058 - 1.3) * 1.1) * undul_env
	return wl

func eval_coast_profile(wx: float, is_back_ridge: bool = false) -> Dictionary:
	## Deterministic shared elevation profile of Stormwreck Isle's continuous R1 coastline (works in both directions!):
	var s := (wx - _retiro_x) * _coast_dir
	var s_playa := (_playa_x - _retiro_x) * _coast_dir
	var s_cape_1 := (s_playa + 980.0) + (-140.0 if is_back_ridge else 0.0)
	var s_cape_0 := s_cape_1 - (480.0 if is_back_ridge else 420.0)
	if _pleamar_end <= 0.0 and s >= s_cape_1:
		return {"height_px": 0.0, "cove_mask": 0.0, "slope": 0.5}

	# Base organic volcanic terrain relief along the peninsula (with fine craggy ridge micro-relief!)
	var n1 := sin(wx * 0.0042 + 0.6) * 22.0 + cos(wx * 0.0096 - 1.1) * 14.0
	var n2 := sin(wx * 0.021 + 2.3) * 8.0 + cos(wx * 0.043 - 0.5) * 4.2 + sin(wx * 0.079 + 1.1) * 2.4
	var base_h := (152.0 if is_back_ridge else 102.0) + n1 + n2

	# Inland flank continuity (rises organically toward main Stormwreck massif on the inland side of Retiro)
	var inland_mass := smoothstep(-420.0, -1220.0, s) * (72.0 if is_back_ridge else 36.0)
	base_h += inland_mass

	# Gentle height calibration near Retiro's twin capes so the hills emerging from D3 match its exact slopes!
	if not is_back_ridge:
		var pen_join_w := exp(-pow((s - 760.0) / 240.0, 2.0))
		base_h = lerpf(base_h, 92.0 + n2 * 0.7, pen_join_w * 0.55)
		var back_join_w := exp(-pow((s + 740.0) / 240.0, 2.0))
		base_h = lerpf(base_h, 112.0 + n2 * 0.7, back_join_w * 0.50)

	# Seamless integration weld behind Retiro del Dragón (150..200px solid landmass overlap behind BOTH capes!)
	# For the back mountain ridge (z=-27, strictly behind Retiro D1=-26), KEEP a continuous volcanic hinterland crest
	# behind the left/western Temple A5 flank & interior so open sea NEVER cuts behind Retiro del Dragón!
	var d_ret := absf(wx - _retiro_x)
	if not is_back_ridge:
		var ret_inner := 1.0 - smoothstep(470.0, 665.0, d_ret)
		base_h *= (1.0 - ret_inner)
	else:
		var ret_west_ridge := exp(-pow((s + 360.0) / 420.0, 2.0)) * 56.0
		var ret_center_ridge := exp(-pow(d_ret / 540.0, 2.0)) * 34.0
		base_h = maxf(base_h, 152.0 + n1 * 0.55 + n2 * 0.65) + ret_west_ridge + ret_center_ridge

	if _pleamar_end > 0.0:
		var thermal_bay := exp(-pow((wx - _playa_x) / 315.0, 2.0))
		var promontory := smoothstep(700.0, 1700.0, s) * (73.0 + 42.0 * sin(s * 0.005) + 29.0 * cos(s * 0.013))
		var headland := smoothstep(_pleamar_end - 1920.0, _pleamar_end - 620.0, wx)
		var relief := (base_h + promontory + headland * (235.0 if is_back_ridge else 126.0)) * (1.0 - 0.55 * thermal_bay)
		return {"height_px": relief, "cove_mask": thermal_bay, "slope": 0.5}

	# Intermediate coastal headland & forested hill between Retiro and Campamento Playa
	var mid_x := lerpf(_retiro_x, _playa_x, 0.56)
	var mid_headland := exp(-pow((wx - mid_x) / 310.0, 2.0)) * (58.0 if is_back_ridge else 48.0)
	base_h += mid_headland

	# Small natural intermediate cove #1 (~37% from Retiro to Playa)
	var cove1_x := lerpf(_retiro_x, _playa_x, 0.37)
	var cove1_m := exp(-pow((wx - cove1_x) / 115.0, 2.0))
	if not is_back_ridge:
		base_h = lerpf(base_h, 38.0 + n2 * 0.3, cove1_m * 0.72)

	# Small natural intermediate cove #2 (~73% from Retiro to Playa, small sheltered boulder inlet)
	var cove2_x := lerpf(_retiro_x, _playa_x, 0.73)
	var cove2_m := exp(-pow((wx - cove2_x) / 96.0, 2.0))
	if not is_back_ridge:
		base_h = lerpf(base_h, 42.0 + n2 * 0.3, cove2_m * 0.68)

	# Campamento Playa integrated as a NATURAL CONCAVE COASTAL DEPRESSION
	var d_playa := (wx - _playa_x) * _coast_dir
	var playa_shoulder_w := exp(-pow((d_playa + 325.0) / 145.0, 2.0)) * (48.0 if is_back_ridge else 46.0)
	var playa_shoulder_e := exp(-pow((d_playa - 330.0) / 145.0, 2.0)) * (44.0 if is_back_ridge else 42.0)
	base_h += playa_shoulder_w + playa_shoulder_e
	var playa_mouth := 1.0 - smoothstep(195.0, 295.0, absf(d_playa))
	var playa_bowl := exp(-pow(d_playa / 225.0, 2.0))
	if not is_back_ridge:
		base_h *= (1.0 - playa_mouth)
	else:
		var playa_ridge_crown := exp(-pow(d_playa / 360.0, 2.0)) * 66.0
		base_h = maxf(base_h, 152.0 + n2 * 0.5) + playa_ridge_crown

	# Natural northern volcanic cape taper descending smoothly to sea level at _cape_end_x (ZERO vertical cut!)
	var cape_taper := 1.0 - smoothstep(s_cape_0, s_cape_1, s)
	base_h *= pow(clampf(cape_taper, 0.0, 1.0), 0.88)

	var cove_mask := clampf(maxf(cove1_m * 0.92, maxf(cove2_m * 0.75, playa_bowl * 0.95)), 0.0, 1.0) * (1.0 - smoothstep(s_cape_0 + 80.0, s_cape_1, s))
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
	var xs: Array[float] = []
	var y_bases: Array[float] = []
	for i in range(count):
		var wx := minf(x1, x0 + float(i) * step_px)
		var prof := eval_coast_profile(wx, is_back)
		xs.append(wx)
		heights.append(float(prof["height_px"]))
		y_bases.append(eval_waterline_y(wx, is_back))

	# Subdivide vertically (6 bands) so shoreline, basalt cliff wall, and upper moss cap interpolate cleanly
	var v_bands := 6
	for i in range(count - 1):
		var xa := xs[i]
		var xb := xs[i + 1]
		var ha := heights[i]
		var hb := heights[i + 1]
		if ha <= 0.15 and hb <= 0.15:
			continue
		var yba := y_bases[i]
		var ybb := y_bases[i + 1]

		for vb in range(v_bands):
			var v0 := float(vb) / float(v_bands)
			var v1 := float(vb + 1) / float(v_bands)
			var ya0 := yba - ha * v0
			var ya1 := yba - ha * v1
			var yb0 := ybb - hb * v0
			var yb1 := ybb - hb * v1

			verts.append_array([
				Vector2(xa, ya0), Vector2(xb, yb0), Vector2(xb, yb1),
				Vector2(xa, ya0), Vector2(xb, yb1), Vector2(xa, ya1),
			])
			uvs.append_array([
				Vector2(xa, v0), Vector2(xb, v0), Vector2(xb, v1),
				Vector2(xa, v0), Vector2(xb, v1), Vector2(xa, v1),
			])
			cols.append_array([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])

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
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(count - 1):
		var xa := minf(x1, x0 + float(i) * step_px)
		var xb := minf(x1, x0 + float(i + 1) * step_px)
		var pa := eval_coast_profile(xa, false)
		var pb := eval_coast_profile(xb, false)
		var ha := float(pa["height_px"])
		var hb := float(pb["height_px"])
		if ha <= 1.0 and hb <= 1.0:
			continue
		var ya := eval_waterline_y(xa, false) - 1.5
		var yb := eval_waterline_y(xb, false) - 1.5
		var da := clampf(ha * 0.44, 14.0, 56.0)
		var db := clampf(hb * 0.44, 14.0, 56.0)
		verts.append_array([
			Vector2(xa, ya), Vector2(xb, yb), Vector2(xb, yb + db),
			Vector2(xa, ya), Vector2(xb, yb + db), Vector2(xa, ya + da),
		])
		uvs.append_array([
			Vector2(xa, 0.0), Vector2(xb, 0.0), Vector2(xb, 1.0),
			Vector2(xa, 0.0), Vector2(xb, 1.0), Vector2(xa, 1.0),
		])
		cols.append_array([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	var amesh := ArrayMesh.new()
	if not verts.is_empty():
		amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance2D.new()
	mi.name = "CoastalShoreReflectionMesh"
	mi.mesh = amesh
	mi.material = refl_mat
	mi.z_index = z_idx
	return mi

func _populate_intermediate_coastal_features(env_owner: Node, foliage_mat: Material) -> void:
	# 1. Harmonized mid-peninsula sea arch, basalt bluffs, Campamento Playa volcanic shoulders & northern cape sea-stack.
	#    NOTE (07fab9f9): Both shoulders flanking Campamento Playa + mid-peninsula buttress use organic fractured basalt-strata
	#    edge shaders (`edge_fracture_left`) + sculpted 3D volcanic outcrops so ZERO straight vertical cutout edges appear!
	var rock_specs := [
		# Intermediate coastline between Retiro and Campamento Playa (sea arch & organically fractured basalt bluff)
		{"tex": "v3_cliff_arch.png",     "v4": false, "x": lerpf(_retiro_x, _playa_x, 0.52), "sc": Vector2(0.50, 0.42), "flip": false, "y_off": 8.0,  "z_off": 1, "frac_l": 0.0,  "frac_r": 0.0},
		{"tex": "v3_cliff_buttress.png", "v4": false, "x": lerpf(_retiro_x, _playa_x, 0.63), "sc": Vector2(0.52, 0.42), "flip": _coast_dir > 0.0, "y_off": 8.0, "z_off": 1, "frac_l": 0.30, "frac_r": 0.32},
		# Sculpted 3D volcanic basalt outcrops seamlessly welding Campamento Playa's outer hillside transitions (strictly behind cove z=-12!)
		{"tex": "v4_r1_islet_c.png",     "v4": true,  "x": _playa_x - 365.0, "sc": Vector2(0.285, 0.295), "flip": false, "y_off": 12.0, "z_off": 1, "frac_l": 0.0, "frac_r": 0.0},
		{"tex": "v4_r1_islet_c.png",     "v4": true,  "x": _playa_x + 382.0, "sc": Vector2(0.268, 0.280), "flip": true,  "y_off": 12.0, "z_off": 1, "frac_l": 0.0, "frac_r": 0.0},
		# Stepped volcanic shoulders embracing BOTH sides of Campamento Playa's cove cleanly BEHIND the cove & stranded wreck (ZERO clipping!)
		{"tex": "v3_cliff_stepped.png",  "v4": false, "x": _playa_x - 306.0, "sc": Vector2(0.45, 0.35), "flip": false, "y_off": 12.0, "z_off": 2, "frac_l": 0.34, "frac_r": 0.24},
		{"tex": "v3_cliff_stepped.png",  "v4": false, "x": _playa_x + 338.0, "sc": Vector2(0.44, 0.35), "flip": true,  "y_off": 12.0, "z_off": 2, "frac_l": 0.34, "frac_r": 0.22},
		# Northern tapering volcanic cape sea-stack past Campamento Playa (HD 840px sculpted 3D volcanic stack!)
		{"tex": "v4_r1_islet_b.png",     "v4": true,  "x": _playa_x + 640.0 * _coast_dir, "sc": Vector2(0.240, 0.213), "flip": _coast_dir < 0.0, "y_off": 7.0, "z_off": 1, "frac_l": 0.0, "frac_r": 0.0},
	]
	if _pleamar_end > 0.0:
		rock_specs.resize(6)
		rock_specs[0].x = lerpf(_retiro_x, _playa_x, 0.39)
		rock_specs[0].y_off = 14.0
		rock_specs[1].x = lerpf(_retiro_x, _playa_x, 0.72)
		rock_specs[2].x = _pleamar_end - 1630.0
		rock_specs[3].x = _retiro_x + 973.0
	for ri in range(rock_specs.size()):
		var rs: Dictionary = rock_specs[ri]
		var tex_name := String(rs["tex"])
		var is_v4 := bool(rs.get("v4", false))
		var tex: Texture2D = env_owner.call("_load_art_v4", tex_name) if is_v4 else env_owner.call("_load_art_v3", tex_name)
		if tex == null:
			continue
		var rx := float(rs["x"])
		var ry := eval_waterline_y(rx, false) + float(rs["y_off"])
		var sc: Vector2 = rs["sc"] as Vector2
		var flip := bool(rs["flip"])
		var z_off := int(rs.get("z_off", 1))
		var frac_l := float(rs.get("frac_l", 0.0))
		var frac_r := float(rs.get("frac_r", 0.0))
		var use_mat: Material = rock_prop_mat
		if rock_prop_mat != null and (frac_l > 0.001 or frac_r > 0.001):
			var sh_mat := rock_prop_mat.duplicate() as ShaderMaterial
			sh_mat.set_shader_parameter("edge_fracture_left", frac_l)
			sh_mat.set_shader_parameter("edge_fracture_right", frac_r)
			sh_mat.set_shader_parameter("edge_slope_bias", 0.38)
			_shoulder_rock_mats.append(sh_mat)
			use_mat = sh_mat
		var sp := Sprite2D.new()
		sp.name = "CoastalRockProp_%d" % ri
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.flip_h = flip
		sp.scale = sc
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.44)
		sp.position = Vector2(rx, ry)
		sp.material = use_mat
		sp.modulate = Color.WHITE if use_mat != null else Color(0.72, 0.78, 0.82, 1.0)
		sp.z_index = z_off
		sp.set_meta("env_motion_class", "rigid")
		sp.set_meta("env_tex_name", tex_name)
		props_root.add_child(sp)
		if env_owner.has_method("spawn_anchored_water_reflection"):
			env_owner.call(
				"spawn_anchored_water_reflection",
				props_root,
				"CoastalRockPropRefl_%d" % ri,
				tex_name,
				is_v4,
				rx,
				ry,
				0.06,
				sc,
				z_off - 2,
				flip,
				-1.0,
				0.28,
				Color(0.84, 0.90, 0.94, 0.38),
				42.0,
				0.76
			)

	# 2. Harmonized Stormwreck conical spruce forest along the continuous coast (including seamless coverage over Playa shoulders!)
	var spruce_tex: Texture2D = env_owner.call("_load_art_v3", "v3_pine_cluster.png")
	var double_tex: Texture2D = env_owner.call("_load_art_v3", "v3_pine_double.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var p_far := _retiro_x - 1600.0 * _coast_dir
	var p_tip := _cape_end_x - 180.0 * _coast_dir
	var px := minf(p_far, p_tip)
	var px_end := maxf(p_far, p_tip)
	while px < px_end:
		var d_ret := absf(px - _retiro_x)
		var in_retiro := d_ret < 650.0
		var in_playa := absf(px - _playa_x) < 252.0
		if not in_retiro and not in_playa and spruce_tex != null:
			var prof := eval_coast_profile(px, false)
			var h_px := float(prof["height_px"])
			var cove_m := float(prof["cove_mask"])
			if h_px > 50.0 and cove_m < 0.52:
				var use_double := (d_ret > 1580.0 and double_tex != null and rng.randf() < 0.25)
				var tex: Texture2D = double_tex if use_double else spruce_tex
				var tex_name := "v3_pine_double.png" if use_double else "v3_pine_cluster.png"
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				sp.material = flank_pine_mat if flank_pine_mat != null else foliage_mat
				sp.flip_h = rng.randf() > 0.5
				var near_ret := 1.0 - smoothstep(650.0, 1550.0, d_ret)
				var sc_lo := lerpf(0.095, 0.068, near_ret)
				var sc_hi := lerpf(0.145, 0.105, near_ret)
				var sc := rng.randf_range(sc_lo, sc_hi) * clampf(h_px / 106.0, 0.72, 1.10)
				sp.scale = Vector2(sc, sc)
				sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.45)
				var slope_drop := rng.randf_range(0.06, 0.30) * h_px
				sp.position = Vector2(px, eval_waterline_y(px, false) - h_px + slope_drop + 7.0)
				sp.modulate = Color(rng.randf_range(0.94, 1.04), rng.randf_range(0.98, 1.08), rng.randf_range(0.88, 0.96), 1.0)
				sp.z_index = 5 if absf(px - _playa_x) < 420.0 else 2
				sp.set_meta("env_motion_class", "flexible_tree")
				sp.set_meta("env_tex_name", tex_name)
				props_root.add_child(sp)
		px += rng.randf_range(36.0, 62.0)

	# 3. Misty distant ridgeline spruces along CoastalBackRidgeMesh (continuous behind Campamento Playa too!)
	if spruce_tex != null and back_props_root != null:
		var b_far := _retiro_x - 1700.0 * _coast_dir
		var b_tip := _cape_end_x - 300.0 * _coast_dir
		var bx := minf(b_far, b_tip)
		var bx_end := maxf(b_far, b_tip)
		while bx < bx_end:
			var d_ret_b := absf(bx - _retiro_x)
			var s_b := (bx - _retiro_x) * _coast_dir
			# Allow continuous misty ridgeline pines behind Retiro's western/left volcanic slope while keeping central D1 clean
			if d_ret_b > 560.0 or (s_b < -180.0 and d_ret_b > 220.0):
				var bprof := eval_coast_profile(bx, true)
				var bh := float(bprof["height_px"])
				if bh > 76.0:
					var bsp := Sprite2D.new()
					bsp.texture = spruce_tex
					bsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					bsp.material = back_pine_mat if back_pine_mat != null else foliage_mat
					bsp.flip_h = rng.randf() > 0.5
					var bsc := rng.randf_range(0.062, 0.094) * clampf(bh / 145.0, 0.72, 1.12)
					bsp.scale = Vector2(bsc, bsc)
					bsp.offset = Vector2(0.0, -float(spruce_tex.get_height()) * 0.42)
					var bdrop := rng.randf_range(0.06, 0.28) * bh
					bsp.position = Vector2(bx, eval_waterline_y(bx, true) - bh + bdrop + 8.0)
					bsp.modulate = Color(0.92, 0.97, 1.0, 1.0)
					# Ocultar las raíces tras el perfil lejano, sin árboles claros sobre la pared.
					if _pleamar_end > 0.0:
						bsp.position.y = eval_waterline_y(bx, true) - bh + clampf(bdrop * 0.38, 6.0, 20.0)
						bsp.z_index = -1
					bsp.set_meta("env_motion_class", "flexible_tree")
					bsp.set_meta("env_tex_name", "v3_pine_cluster.png")
					back_props_root.add_child(bsp)
			bx += rng.randf_range(44.0, 78.0) * (0.54 if _pleamar_end > 0.0 else 1.0)

func update_atmosphere(horizon_col: Color, sun_col: Color, water_mid: Color, darkness: float, fog_depth_w: float, choppiness: float) -> void:
	## Synchronizes Stormwreck's continuous coastal strip, back mountain ridge & shore reflections
	## with Retiro's exact live sky horizon haze, sunlight rim, nocturnal lighting, and sea choppiness!
	if strip_mat != null:
		strip_mat.set_shader_parameter("horizon_color", horizon_col)
		strip_mat.set_shader_parameter("sun_color", sun_col)
		strip_mat.set_shader_parameter("haze_strength", clampf(0.05 + fog_depth_w * 0.28, 0.04, 0.45))
		strip_mat.set_shader_parameter("rim_strength", lerpf(0.16, 0.22, darkness))
		strip_mat.set_shader_parameter("darkness", darkness)
	if back_ridge_mat != null:
		back_ridge_mat.set_shader_parameter("horizon_color", horizon_col)
		back_ridge_mat.set_shader_parameter("sun_color", sun_col)
		back_ridge_mat.set_shader_parameter("haze_strength", clampf(0.14 + fog_depth_w * 0.34, 0.10, 0.58))
		back_ridge_mat.set_shader_parameter("rim_strength", lerpf(0.22, 0.16, darkness))
		back_ridge_mat.set_shader_parameter("darkness", darkness)
	if refl_strip_mat != null:
		refl_strip_mat.set_shader_parameter("water_tint", Color(water_mid.r, water_mid.g, water_mid.b, lerpf(0.76, 0.44, darkness)))
		refl_strip_mat.set_shader_parameter("wave_amp", 0.0065 + choppiness * 0.009)
		refl_strip_mat.set_shader_parameter("darkness", darkness)
	var all_rock_mats: Array[ShaderMaterial] = []
	if rock_prop_mat != null:
		all_rock_mats.append(rock_prop_mat)
	all_rock_mats.append_array(_shoulder_rock_mats)
	for rmat_p in all_rock_mats:
		if rmat_p == null:
			continue
		rmat_p.set_shader_parameter("horizon_color", horizon_col)
		rmat_p.set_shader_parameter("sun_color", sun_col)
		rmat_p.set_shader_parameter("haze_strength", clampf(0.08 + fog_depth_w * 0.28, 0.06, 0.48))
		rmat_p.set_shader_parameter("rim_strength", lerpf(0.20, 0.14, darkness))
		rmat_p.set_shader_parameter("darkness", darkness)
	if _source_foliage_mat != null:
		for pmat in [flank_pine_mat, back_pine_mat]:
			if pmat == null:
				continue
			pmat.set_shader_parameter("wind_strength", _source_foliage_mat.get_shader_parameter("wind_strength"))
			pmat.set_shader_parameter("gust_strength", _source_foliage_mat.get_shader_parameter("gust_strength"))
			pmat.set_shader_parameter("wind_dir", _source_foliage_mat.get_shader_parameter("wind_dir"))
			pmat.set_shader_parameter("darkness", _source_foliage_mat.get_shader_parameter("darkness"))
			pmat.set_shader_parameter("rim_strength", _source_foliage_mat.get_shader_parameter("rim_strength"))
			pmat.set_shader_parameter("rim_color", _source_foliage_mat.get_shader_parameter("rim_color"))
			pmat.set_shader_parameter("light_dir_x", _source_foliage_mat.get_shader_parameter("light_dir_x"))
			pmat.set_shader_parameter("storm_flash", _source_foliage_mat.get_shader_parameter("storm_flash"))
			pmat.set_shader_parameter("coastal_haze_color", horizon_col)
		if flank_pine_mat != null:
			flank_pine_mat.set_shader_parameter("coastal_haze", clampf(0.12 + fog_depth_w * 0.24, 0.10, 0.46))
		if back_pine_mat != null:
			back_pine_mat.set_shader_parameter("coastal_haze", clampf(0.80 + fog_depth_w * 0.10, 0.74, 0.90))

func apply_depth_transform(pivot_world_x: float, scale_factor: float, target_waterline_y: float) -> void:
	## Transforms the ENTIRE continuous coastline coherently around the approached destination's pivot
	## so Retiro & Campamento Playa NEVER detach from their surrounding cliffs during 90-deg depth approach!
	var sc := clampf(scale_factor, 0.50, 1.65)
	scale = Vector2(sc, sc)
	position = Vector2(
		pivot_world_x - pivot_world_x * sc,
		target_waterline_y - _base_waterline_y * sc
	)
