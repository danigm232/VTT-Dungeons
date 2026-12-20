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
	_reflection_mat: Material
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
	var refl_sh: Shader = env_owner.call("_load_shader", "travel_coastal_strip_reflection.gdshader")
	var tex_basalt: Texture2D = env_owner.call("_load_art_v3", "v3_terrain_basalt.png")
	if sh != null:
		strip_mat = ShaderMaterial.new()
		strip_mat.shader = sh
		strip_mat.set_shader_parameter("is_back_layer", 0.0)
		strip_mat.set_shader_parameter("retiro_x", retiro_x)
		strip_mat.set_shader_parameter("playa_x", playa_x)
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
		back_pine_mat.set_shader_parameter("coastal_haze", 0.80)

	# 1. Continuous Secondary Back Mountain Ridge (z=-27: cleanly behind Retiro D1 (-26), tapering BEFORE cape tip -> ZERO flat grey wedge!)
	back_ridge_mesh = _build_strip_mesh("CoastalBackRidgeMesh", -1480.0, _cape_end_x - 140.0, 18.0, true, back_ridge_mat, -27)
	add_child(back_ridge_mesh)
	back_props_root = Node2D.new()
	back_props_root.name = "CoastalBackRidgePines"
	back_props_root.z_index = -27
	add_child(back_props_root)

	# 2. Rippled Bay Water Reflection Mesh directly under the continuous shoreline (z=-19: behind main strip & D3!)
	shore_refl_mesh = _build_shore_reflection_mesh(-1360.0, _cape_end_x, 22.0, refl_strip_mat, -19)
	add_child(shore_refl_mesh)

	# 3. Main Foreground Continuous Coastal Strip (z=-18: strictly behind Retiro D3 (-13) so D3's capes weld cleanly in front!)
	main_coast_mesh = _build_strip_mesh("CoastalMainStripMesh", -1360.0, _cape_end_x, 18.0, false, strip_mat, -18)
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
	var t_east := smoothstep(_retiro_x + 880.0, _playa_x - 420.0, wx)
	var wl := lerpf(581.5, _base_waterline_y, t_east)
	if is_back:
		return wl - 18.0
	var undul_env := smoothstep(620.0, 760.0, absf(wx - _retiro_x))
	wl += (sin(wx * 0.024 + 0.7) * 1.6 + cos(wx * 0.058 - 1.3) * 1.1) * undul_env
	return wl

func eval_coast_profile(wx: float, is_back_ridge: bool = false) -> Dictionary:
	## Deterministic shared elevation profile of Stormwreck Isle's continuous R1 coastline:
	## - Seamless west continuation behind Retiro D3's West Headland & West Coastal Trail (ZERO moat / ZERO Lego cliff!)
	## - Open pocket strictly across Retiro's central cove/sanctuary (|wx - retiro_x| < 470) so D3 overlaps solidly on BOTH sides
	## - Organic east pine-and-basalt headland matching Retiro D3's East cape -> intermediate coves & basalt arch ->
	##   Campamento Playa concave cove -> northern volcanic cape sloping smoothly into open northern sea!
	var cape_x1 := _cape_end_x + (-140.0 if is_back_ridge else 0.0)
	var cape_x0 := cape_x1 - (480.0 if is_back_ridge else 420.0)
	if wx >= cape_x1:
		return {"height_px": 0.0, "cove_mask": 0.0, "slope": 0.5}

	# Base organic volcanic terrain relief along the peninsula (with fine craggy ridge micro-relief!)
	var n1 := sin(wx * 0.0042 + 0.6) * 22.0 + cos(wx * 0.0096 - 1.1) * 14.0
	var n2 := sin(wx * 0.021 + 2.3) * 8.0 + cos(wx * 0.043 - 0.5) * 4.2 + sin(wx * 0.079 + 1.1) * 2.4
	var base_h := (152.0 if is_back_ridge else 102.0) + n1 + n2

	# West flank continuity (rises organically toward main Stormwreck massif left of Retiro)
	var west_mass := smoothstep(_retiro_x - 420.0, _retiro_x - 1220.0, wx) * (72.0 if is_back_ridge else 36.0)
	base_h += west_mass

	# Gentle height calibration near Retiro's East cape so the hill emerging from D3 matches its slope (~88..106 px)!
	if not is_back_ridge:
		var east_join_w := exp(-pow((wx - (_retiro_x + 760.0)) / 240.0, 2.0))
		base_h = lerpf(base_h, 92.0 + n2 * 0.7, east_join_w * 0.55)
		var west_join_w := exp(-pow((wx - (_retiro_x - 740.0)) / 240.0, 2.0))
		base_h = lerpf(base_h, 112.0 + n2 * 0.7, west_join_w * 0.50)

	# Seamless integration weld behind Retiro del Dragón:
	# D3 opaque West & East headlands reach +-707px at center (and +-650px even under full +-480px parallax pan).
	# Opening ONLY the central bay (|d_ret| < 470, rising smoothly across 470..665) guarantees 150..200px of solid
	# landmass overlap behind BOTH of Retiro's capes -> ZERO water moat and ZERO peeking under Retiro's sandy beach!
	var d_ret := absf(wx - _retiro_x)
	if not is_back_ridge:
		var ret_inner := 1.0 - smoothstep(470.0, 665.0, d_ret)
		base_h *= (1.0 - ret_inner)
	else:
		# Back ridge dips softly across Retiro's center so real 3D D1 peaks own the skyline,
		# while rising seamlessly behind D1's west & east tails to continue the Stormwreck mountain range!
		var ret_back_dip := 1.0 - smoothstep(490.0, 740.0, d_ret)
		base_h *= (1.0 - ret_back_dip)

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

	# Campamento Playa integrated as a NATURAL CONCAVE COASTAL DEPRESSION (unchanged!)
	var d_playa := wx - _playa_x
	var playa_shoulder_w := exp(-pow((d_playa + 325.0) / 145.0, 2.0)) * (48.0 if is_back_ridge else 46.0)
	var playa_shoulder_e := exp(-pow((d_playa - 330.0) / 145.0, 2.0)) * (44.0 if is_back_ridge else 42.0)
	base_h += playa_shoulder_w + playa_shoulder_e
	var playa_mouth := 1.0 - smoothstep(195.0, 295.0, absf(d_playa))
	var playa_bowl := exp(-pow(d_playa / 225.0, 2.0))
	if not is_back_ridge:
		base_h *= (1.0 - playa_mouth)
	else:
		# Raise Stormwreck's continuous misty pine mountain spine cleanly ABOVE Campamento Playa's cove cliffs (ZERO U-hole!)
		var playa_ridge_crown := exp(-pow(d_playa / 360.0, 2.0)) * 66.0
		base_h = maxf(base_h, 152.0 + n2 * 0.5) + playa_ridge_crown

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
	#    NO cartoon v3_flora_boulders.png lumps; all volcanic props share Stormwreck basalt/scrub shader + anchored reflections!
	var rock_specs := [
		# Intermediate coastline between Retiro and Campamento Playa (sea arch & stepped basalt bluff)
		{"tex": "v3_cliff_arch.png",     "x": lerpf(_retiro_x, _playa_x, 0.52), "sc": Vector2(0.50, 0.42), "flip": false, "y_off": 8.0, "z_off": 1},
		{"tex": "v3_cliff_buttress.png", "x": lerpf(_retiro_x, _playa_x, 0.63), "sc": Vector2(0.52, 0.42), "flip": true,  "y_off": 7.0, "z_off": 1},
		# Volcanic shoulders physically embracing Campamento Playa's natural concave depression (z_off=4 -> z=-13, in front of cove wings at z=-14!)
		{"tex": "v3_cliff_buttress.png", "x": _playa_x - 305.0, "sc": Vector2(0.52, 0.43), "flip": false, "y_off": 8.0, "z_off": 4},
		{"tex": "v3_cliff_stepped.png",  "x": _playa_x + 312.0, "sc": Vector2(0.50, 0.41), "flip": true,  "y_off": 8.0, "z_off": 4},
		# Northern tapering volcanic cape sea-stack east of Campamento Playa
		{"tex": "v3_cliff_seastack.png", "x": _playa_x + 640.0, "sc": Vector2(0.42, 0.34), "flip": false, "y_off": 6.0, "z_off": 1},
	]
	for ri in range(rock_specs.size()):
		var rs: Dictionary = rock_specs[ri]
		var tex_name := String(rs["tex"])
		var tex: Texture2D = env_owner.call("_load_art_v3", tex_name)
		if tex == null:
			continue
		var rx := float(rs["x"])
		var ry := eval_waterline_y(rx, false) + float(rs["y_off"])
		var sc: Vector2 = rs["sc"] as Vector2
		var flip := bool(rs["flip"])
		var z_off := int(rs.get("z_off", 1))
		var sp := Sprite2D.new()
		sp.name = "CoastalRockProp_%d" % ri
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.flip_h = flip
		sp.scale = sc
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.44)
		sp.position = Vector2(rx, ry)
		sp.material = rock_prop_mat
		sp.modulate = Color.WHITE if rock_prop_mat != null else Color(0.72, 0.78, 0.82, 1.0)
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
				false,
				rx,
				ry,
				0.06,
				sc,
				z_off - 2,
				flip,
				-1.0,
				0.34,
				Color(0.84, 0.90, 0.94, 0.56),
				36.0,
				0.70
			)

	# 2. Harmonized Stormwreck conical spruce forest along the continuous coast (matching Retiro D3's real 3D spruces!)
	var spruce_tex: Texture2D = env_owner.call("_load_art_v3", "v3_pine_cluster.png")
	var double_tex: Texture2D = env_owner.call("_load_art_v3", "v3_pine_double.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var px := -1280.0
	while px < _cape_end_x - 180.0:
		var d_ret := absf(px - _retiro_x)
		var in_retiro := d_ret < 650.0
		var in_playa := absf(px - _playa_x) < 285.0
		if not in_retiro and not in_playa and spruce_tex != null:
			var prof := eval_coast_profile(px, false)
			var h_px := float(prof["height_px"])
			var cove_m := float(prof["cove_mask"])
			if h_px > 50.0 and cove_m < 0.52:
				# Pure conical Stormwreck spruces anywhere near Retiro; gentle mix only approaching Campamento Playa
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
				sp.z_index = 2
				sp.set_meta("env_motion_class", "flexible_tree")
				sp.set_meta("env_tex_name", tex_name)
				props_root.add_child(sp)
		px += rng.randf_range(36.0, 62.0)

	# 3. Misty distant ridgeline spruces along CoastalBackRidgeMesh (continuous behind Campamento Playa too!)
	if spruce_tex != null and back_props_root != null:
		var bx := -1380.0
		while bx < _cape_end_x - 300.0:
			var d_ret_b := absf(bx - _retiro_x)
			if d_ret_b > 720.0:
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
					bsp.z_index = 0
					bsp.set_meta("env_motion_class", "flexible_tree")
					bsp.set_meta("env_tex_name", "v3_pine_cluster.png")
					back_props_root.add_child(bsp)
			bx += rng.randf_range(44.0, 78.0)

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
	if rock_prop_mat != null:
		rock_prop_mat.set_shader_parameter("horizon_color", horizon_col)
		rock_prop_mat.set_shader_parameter("sun_color", sun_col)
		rock_prop_mat.set_shader_parameter("haze_strength", clampf(0.08 + fog_depth_w * 0.28, 0.06, 0.48))
		rock_prop_mat.set_shader_parameter("rim_strength", lerpf(0.20, 0.14, darkness))
		rock_prop_mat.set_shader_parameter("darkness", darkness)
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
