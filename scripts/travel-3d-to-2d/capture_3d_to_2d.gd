extends SceneTree
## Reusable 3D-to-2D Orthographic & Directional Capture Tool for Dungeons Travel System 2D V3.
## Boots real 3D Godot scenes (godot-retiro / godot-pecio) offline, closes all exterior roofs,
## hides UI/tokens/wildlife/underwater seabed, captures full 3D comparison references (with sky/ocean)
## AND transparent-background front-lit orthographic layers + pixel-aligned night emissive masks.

var _fill_light: DirectionalLight3D = null

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var target := "retiro"
	var raw_dir := ""
	var ref_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--target="):
			target = arg.trim_prefix("--target=").to_lower()
		elif arg.begins_with("--raw-dir="):
			raw_dir = arg.trim_prefix("--raw-dir=")
		elif arg.begins_with("--out-dir="):
			raw_dir = arg.trim_prefix("--out-dir=")
		elif arg.begins_with("--ref-dir="):
			ref_dir = arg.trim_prefix("--ref-dir=")

	if raw_dir.is_empty():
		raw_dir = ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b4/raw_3d2d")
	if ref_dir.is_empty():
		ref_dir = ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b4/refs-3d")
	DirAccess.make_dir_recursive_absolute(raw_dir)
	DirAccess.make_dir_recursive_absolute(ref_dir)

	# CRITICAL: disable FSR 3D scaling (godot-retiro uses mode=1 which blocks alpha transparency!)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1.0
	root.size = Vector2i(1920, 1080) if target in ["retiro_maritime", "pecio"] else Vector2i(1600, 900)

	print("CAPTURE_3D2D_START target=", target)
	var scene_path := "res://scenes/camp_wreck_beach.tscn" if target == "camp_playa" else "res://scenes/main.tscn"
	var packed := load(scene_path) as PackedScene
	var main := packed.instantiate() as Node3D
	var tcam := main.find_child("TacticalCamera", true, false)
	if tcam:
		if "persist_preferences" in tcam:
			tcam.set("persist_preferences", false)
		tcam.set_process(false)
		tcam.set_physics_process(false)
	root.add_child(main)
	current_scene = main
	for tok_body in main.find_children("*", "CharacterBody3D", true, false):
		tok_body.set_physics_process(false)
		tok_body.set_process(false)
	for _i in range(4):
		await process_frame
	print("CAPTURE_3D2D_FRAMES_READY")

	# Hide ALL UI, overlays, tokens, NPCs, gulls, pickups & tactical grids globally
	for n in main.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	for n in main.find_children("*", "Control", true, false):
		n.visible = false
	for pat in ["*Token*", "*Zombie*", "*Harpy*", "*RetreatResidents*", "*TacticalGrid*", "*SoaringSeagull*", "*Pickup*", "Vfx"]:
		for tn in main.find_children(pat, "Node3D", true, false):
			(tn as Node3D).visible = false

	# Force exterior roofs CLOSED so architecture is 100% solid and whole
	var cutout := main.find_child("RoofCutout", true, false)
	if cutout and cutout.has_method("set_interior_mode"):
		cutout.call("set_interior_mode", "exterior", true)
	for roof_name in ["A1_RoofCutawayGroup", "A2_RoofCutawayGroup", "A3_RoofCutawayGroup", "A4_RoofCutawayGroup", "TempleRoofCutawayGroup"]:
		var rn := main.find_child(roof_name, true, false)
		if rn and rn is Node3D:
			(rn as Node3D).visible = true

	var cam := Camera3D.new()
	cam.name = "Capture3D2DCam"
	cam.far = 800.0
	cam.near = 0.5
	main.add_child(cam)
	cam.make_current()

	var we := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var dlight := main.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if dlight == null:
		dlight = main.find_child("SunLight", true, false) as DirectionalLight3D

	if target == "retiro":
		await _capture_retiro(main, cam, we, dlight, raw_dir, ref_dir)
	elif target == "retiro_maritime":
		await _capture_retiro_maritime_faithful(main, cam, we, dlight, raw_dir, ref_dir)
	elif target == "pecio":
		await _capture_pecio(main, cam, we, dlight, raw_dir, ref_dir)
	elif target == "camp_playa":
		await _capture_camp_playa(main, cam, we, dlight, raw_dir, ref_dir)

	print("CAPTURE_3D2D_DONE target=", target)
	quit(0)

func _snap(path: String) -> void:
	for _f in range(3):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(path)
	print("SAVED_3D2D=", path, " size=", img.get_size())

func _enter_transparent_neutral_mode(main: Node3D, we: WorldEnvironment, dlight: DirectionalLight3D) -> void:
	for env_name in ["ShipEnvironment", "RetreatEnvironment", "DayNightCycle", "WeatherController", "RetreatWeatherSystem"]:
		var en := main.find_child(env_name, true, false)
		if en:
			en.set_process(false)
			en.set_physics_process(false)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1.0
	root.transparent_bg = true
	RenderingServer.set_default_clear_color(Color(0.0, 0.0, 0.0, 0.0))
	if we and we.environment:
		we.environment.background_mode = Environment.BG_CLEAR_COLOR
		we.environment.fog_enabled = false
		we.environment.volumetric_fog_enabled = false
		we.environment.ssao_enabled = false
		we.environment.glow_enabled = false
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color("#e4edf6")
		we.environment.ambient_light_energy = 1.05
		we.environment.tonemap_exposure = 1.12
	if dlight:
		# Front-facing South-Southwest sunlight so camera-facing hull, stonework & reefs read richly!
		dlight.light_color = Color("#fff6e8")
		dlight.light_energy = 1.28
		dlight.shadow_opacity = 0.34
		dlight.rotation_degrees = Vector3(-30.0, 152.0, 0.0)
	if _fill_light == null:
		_fill_light = DirectionalLight3D.new()
		_fill_light.name = "Capture3D2DFillLight"
		_fill_light.light_color = Color("#cde0f5")
		_fill_light.light_energy = 0.54
		_fill_light.shadow_enabled = false
		_fill_light.rotation_degrees = Vector3(-16.0, -148.0, 0.0)
		main.add_child(_fill_light)

func _collect_visuals(root_node: Node3D) -> Array[Node3D]:
	# CRITICAL: Collect ONLY GeometryInstance3D (NEVER VisualInstance3D which includes Light3D / DirectionalLight3D!)
	var out: Array[Node3D] = []
	for m in root_node.find_children("*", "GeometryInstance3D", true, false):
		if m is Node3D:
			out.append(m as Node3D)
	return out

func _node_chain(v: Node, main: Node3D) -> String:
	var chain := ""
	var cur: Node = v
	while cur != null and cur != main:
		chain = cur.name + "/" + chain
		cur = cur.get_parent()
	return chain

func _mesh_world_aabb(v: Node3D) -> AABB:
	if v is MeshInstance3D:
		return (v as MeshInstance3D).global_transform * (v as MeshInstance3D).get_aabb()
	return AABB(v.global_position, Vector3.ZERO)

func _set_retiro_visibility(main: Node3D, visuals: Array[Node3D], mode: String) -> void:
	var pier_keywords := ["RicketyWoodenPier", "PierMooring", "PierDrapedNet", "PierLantern", "JettyLantern"]
	var boat_exclude := ["RowboatModel", "RowboatRoot", "RowboatHull", "BoatHull", "BoatSeat", "Oar", "TacticalRowboat", "DockedRowboat", "CoastalRowboat", "BoatBobPivot", "BoatWaterContactAO"]
	var exclude_common := [
		"Ocean", "Water", "Seabed", "Foam", "CurrentStreaks", "Sky",
		"Token", "Zombie", "RetreatResidents", "TacticalGrid", "Rain", "Cloud",
		"Gull", "Canary", "Butterfly", "Fish", "Coral", "Kelp", "PleamarCove",
		"PleamarSeaArch", "ExitMarker", "MapExit", "PierWestSleeper",
	]
	for v in visuals:
		var chain := _node_chain(v, main)
		var is_boat := false
		for bkw in boat_exclude:
			if chain.contains(bkw):
				is_boat = true
				break
		if is_boat:
			v.visible = false
			continue

		# Check pier BEFORE common excludes so RicketyWoodenPier (child of Z1_Rowboat_Pier) is preserved!
		var is_pier := false
		for pkw in pier_keywords:
			if chain.contains(pkw):
				is_pier = true
				break
		if mode == "pier_only":
			v.visible = is_pier and not chain.contains("Sign") and not chain.contains("Label") and not chain.contains("Wear")
			continue

		var excluded := false
		for kw in exclude_common:
			if chain.contains(kw):
				excluded = true
				break
		if excluded:
			v.visible = false
			continue

		# Clip purely submerged seafloor/underwater rock geometry below waterline Y=0.05m
		if v is MeshInstance3D:
			var wb := _mesh_world_aabb(v)
			if wb.end.y < 0.05:
				v.visible = false
				continue
			# Exclude distant smooth north backdrop dome (reaches above Y=45m or sits behind Z=25)
			if (wb.end.y > 46.5 or wb.position.z < 10.0) and not chain.contains("LushMountainForest") and not chain.contains("Tree") and not chain.contains("Pine") and not chain.contains("Temple"):
				v.visible = false
				continue

		if mode == "no_pier":
			v.visible = not is_pier
		else:
			v.visible = true

func _spawn_emissive_beacons(parent: Node3D, spots: Array) -> Node3D:
	var grp := Node3D.new()
	grp.name = "EmissiveMaskBeacons"
	parent.add_child(grp)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffd478")
	mat.emission_enabled = true
	mat.emission = Color("#ffbc48")
	mat.emission_energy_multiplier = 2.6
	for sp in spots:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = float(sp[1])
		sm.height = float(sp[1]) * 2.0
		mi.mesh = sm
		mi.material_override = mat
		mi.position = sp[0] as Vector3
		grp.add_child(mi)
	return grp

func _capture_retiro(main: Node3D, cam: Camera3D, we: WorldEnvironment, dlight: DirectionalLight3D, raw_dir: String, ref_dir: String) -> void:
	# 1. FULL 3D REFERENCE CAPTURES (with sky + ocean for side-by-side 3D<->2D continuity proof!)
	root.transparent_bg = false
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 34.0
	cam.position = Vector3(95.0, 24.0, 230.0)
	cam.look_at(Vector3(95.0, 15.5, 74.0), Vector3.UP)
	await _snap(ref_dir.path_join("retiro_3d_ref_maritime.png"))

	cam.position = Vector3(14.0, 32.0, 188.0)
	cam.look_at(Vector3(90.0, 16.0, 76.0), Vector3.UP)
	await _snap(ref_dir.path_join("retiro_3d_ref_terrestrial.png"))

	# 2. TRANSPARENT ORTHOGRAPHIC 3D->2D LAYER CAPTURES
	_enter_transparent_neutral_mode(main, we, dlight)
	var visuals := _collect_visuals(main)

	# 2a. Retiro Maritime Whole Cliff & Cloister (far=208 clips distant north terrain dome cleanly behind pine crest!)
	_set_retiro_visibility(main, visuals, "no_pier")
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 212.0
	cam.size = 94.0
	cam.position = Vector3(96.0, 19.5, 232.0)
	cam.look_at(Vector3(96.0, 16.5, 72.0), Vector3.UP)
	await _snap(raw_dir.path_join("retiro_maritime_raw.png"))

	# 2b. Retiro Terrestrial Departure/Homecoming Profile (SW coastal trail looking E-NE toward A5 + bridge + cloister + A2)
	cam.far = 225.0
	cam.size = 98.0
	cam.position = Vector3(30.0, 21.0, 216.0)
	cam.look_at(Vector3(94.0, 16.5, 74.0), Vector3.UP)
	await _snap(raw_dir.path_join("retiro_terrestrial_raw.png"))

	# 2c. Retiro Pier Isolated (real RicketyWoodenPier + pilings + ropes + draped net, ZERO floating sleepers!)
	cam.far = 400.0
	_set_retiro_visibility(main, visuals, "pier_only")
	var pier_aabb := AABB()
	var has_p := false
	for v in visuals:
		if v.visible and v is MeshInstance3D:
			var b := _mesh_world_aabb(v)
			if b.size.length() > 0.1 and b.size.length() < 80.0:
				if not has_p: pier_aabb = b; has_p = true
				else: pier_aabb = pier_aabb.merge(b)
	var pc := pier_aabb.get_center() if has_p else Vector3(34.0, 1.4, 114.0)
	var pspan := maxf(pier_aabb.size.x, pier_aabb.size.z) if has_p else 18.0
	print("RETIRO_PIER_AABB center=", pc, " size=", pier_aabb.size)
	cam.size = maxf(10.0, pspan * 0.78)
	cam.position = pc + Vector3(8.0, 4.5, 34.0)
	cam.look_at(pc + Vector3(0.0, 0.4, 0.0), Vector3.UP)
	await _snap(raw_dir.path_join("retiro_pier_3d_raw.png"))

	# 2d. Pixel-aligned Night Emissive Glow Masks (warm windows, A1 campfire, lanterns, A5 braziers!)
	var dark_mat := StandardMaterial3D.new()
	dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_set_retiro_visibility(main, visuals, "no_pier")
	if we and we.environment:
		we.environment.ambient_light_energy = 0.0
	if dlight:
		dlight.light_energy = 0.0
	if _fill_light:
		_fill_light.light_energy = 0.0
	for v in visuals:
		if v.visible and v is MeshInstance3D:
			(v as MeshInstance3D).material_override = dark_mat

	var beacons := _spawn_emissive_beacons(main, [
		# A5 Temple braziers (4 corners at Y=27.8)
		[Vector3(35.8, 28.2, 65.5), 1.6],
		[Vector3(45.8, 28.2, 65.5), 1.6],
		[Vector3(35.8, 28.2, 75.5), 1.6],
		[Vector3(45.8, 28.2, 75.5), 1.6],
		# A1 Plaza campfire + East/West lanterns + 6 cell doorways
		[Vector3(97.6, 10.6, 92.2), 2.5],
		[Vector3(85.0, 11.6, 97.2), 1.5],
		[Vector3(114.0, 11.6, 97.2), 1.5],
		[Vector3(83.0, 11.0, 87.5), 1.4],
		[Vector3(93.0, 11.0, 87.5), 1.4],
		[Vector3(105.0, 11.0, 87.5), 1.4],
		[Vector3(117.0, 11.0, 87.5), 1.4],
		[Vector3(127.0, 11.0, 87.5), 1.4],
		# A4 Library & A3 Dining warm cavern glows
		[Vector3(98.0, 19.8, 65.0), 2.0],
		[Vector3(122.0, 19.8, 65.0), 2.1],
		# A2 Winch House lantern & window
		[Vector3(160.5, 17.5, 71.0), 1.9],
		# Z2 Cliff stair amber lanterns
		[Vector3(64.0, 4.4, 99.5), 1.4],
		[Vector3(69.5, 7.8, 95.0), 1.4],
	])
	cam.size = 94.0
	cam.position = Vector3(96.0, 19.5, 232.0)
	cam.look_at(Vector3(96.0, 16.5, 72.0), Vector3.UP)
	await _snap(raw_dir.path_join("retiro_maritime_emissive_raw.png"))

	cam.size = 98.0
	cam.position = Vector3(30.0, 21.0, 216.0)
	cam.look_at(Vector3(94.0, 16.5, 74.0), Vector3.UP)
	await _snap(raw_dir.path_join("retiro_terrestrial_emissive_raw.png"))
	beacons.queue_free()

var _mm_orig_cache: Dictionary = {}

func _cache_retiro_multimeshes(main: Node3D) -> void:
	## Caches original world-ready transforms for every MultiMeshInstance3D (including MM_TrailTrunks/Crown*,
	## LushMountainForest, VibrantMeadowsAndPlanters, MM_CoastalPine*, MM_TrailRocks/Bushes) with subtle
	## deterministic pine variation so each depth pass can slice instances cleanly by REAL 3D Z-depth
	## with ZERO floating trees and ZERO duplicates!
	_mm_orig_cache.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	for mm_node in main.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm_node as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null:
			continue
		var chain := _node_chain(mmi, main)
		if chain.contains("Gull") or chain.contains("Canary") or chain.contains("Bird") or chain.contains("Butterfly") or chain.contains("Fish") or chain.contains("Foam") or chain.contains("Kelp") or chain.contains("Submerged"):
			mmi.visible = false
			continue
		var mm := mmi.multimesh
		var is_tree_mm := chain.contains("Forest") or chain.contains("Pine") or chain.contains("Tree") or chain.contains("Foliage") or chain.contains("Canopy") or chain.contains("TrailTrunk") or chain.contains("TrailCrown")
		var is_rock_mm := chain.contains("Rock") or chain.contains("Boulder") or chain.contains("Stone") or chain.contains("Cliff")
		var count := mm.instance_count
		var saved: Array[Transform3D] = []
		var wpos_arr: Array[Vector3] = []
		saved.resize(count)
		wpos_arr.resize(count)
		for idx in range(count):
			var xf := mm.get_instance_transform(idx)
			var wpos := mmi.global_transform * xf.origin
			if is_tree_mm and wpos.y > 16.0:
				var h_j := rng.randf_range(0.87, 1.15)
				var w_j := rng.randf_range(0.89, 1.13)
				xf = Transform3D(xf.basis.scaled(Vector3(w_j, h_j, w_j)), xf.origin)
			saved[idx] = xf
			wpos_arr[idx] = wpos
		_mm_orig_cache[mmi.get_instance_id()] = {
			"node": mmi,
			"chain": chain,
			"is_tree": is_tree_mm,
			"is_rock": is_rock_mm,
			"xfs": saved,
			"wpos": wpos_arr,
		}

func _apply_retiro_multimesh_depth_filter(mode: String) -> void:
	## Slices MultiMesh instances strictly by real 3D world Z so every tree stays rooted on its
	## visible terrain layer (ZERO floating aerial trees!) and foreground rocks only appear on D6!
	var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -999, 0))
	for mid in _mm_orig_cache.keys():
		var info: Dictionary = _mm_orig_cache[mid]
		var mmi: MultiMeshInstance3D = info["node"]
		if not is_instance_valid(mmi) or mmi.multimesh == null:
			continue
		var chain: String = String(info["chain"])
		var is_tree: bool = bool(info["is_tree"])
		var is_rock: bool = bool(info["is_rock"])
		var saved: Array = info["xfs"]
		var wpos_arr: Array = info["wpos"]
		var mm := mmi.multimesh
		var is_trail_shared := chain.contains("MapTransitionPaths/")
		var is_cove_node := chain.contains("PleamarCoastalCove/")
		var is_sanctuary_mm := chain.contains("A1_") or chain.contains("A2_") or chain.contains("A3_") or chain.contains("A4_") or chain.contains("A5_") or chain.contains("Artisan") or chain.contains("Staircases") or chain.contains("Z7_") or chain.contains("LushPlanters")
		var is_forest_node := chain.contains("LushMountainForest") or chain.contains("VibrantMeadowsAndPlanters")

		for idx in range(saved.size()):
			var wpos: Vector3 = wpos_arr[idx]
			var keep := false
			# Always hide stray PleamarHigh shelf instances
			if wpos.x < 19.5 and wpos.x > -24.0 and wpos.y > 10.5 and wpos.z < 52.0:
				keep = false
			elif mode == "d1_mountains":
				# ONLY pines & bushes genuinely rooted on IslandHinterlandContinuity (Z <= 14m, Y >= 9m)
				keep = is_trail_shared and is_tree and wpos.z <= 14.0 and wpos.y >= 9.0 and wpos.x >= -170.0 and wpos.x <= 285.0
			elif mode == "d2_back_forest":
				# ONLY LushMountainForest & VibrantMeadowsAndPlanters behind the monastery & temple (ZERO floating West/East coast trees!)
				if is_forest_node:
					keep = wpos.z <= 58.5 and wpos.y >= 11.5
			elif mode == "d3_mid_slopes":
				# Mid-distance lateral hillside pines/bushes/rocks on WestCoast & EastCoast flanks (Z = 0..86m), ZERO central cloister forest tips!
				if is_trail_shared and not is_cove_node:
					var on_west_flank := wpos.x >= -124.0 and wpos.x <= -10.0 and wpos.z >= 0.0 and wpos.z <= 86.0
					var on_east_flank := wpos.x >= 164.0 and wpos.x <= 248.0 and wpos.z >= 0.0 and wpos.z <= 76.0
					keep = (on_west_flank or on_east_flank) and ((not is_rock) or wpos.z <= 86.0)
			elif mode == "d4_sanctuary_cliffs":
				# Sanctuary architecture/garden/cove details ONLY (D2 owns LushMountainForest & D3 owns West/East flank trees!)
				if is_sanctuary_mm:
					keep = true
				elif is_forest_node:
					keep = false
				elif is_cove_node:
					keep = (not is_rock) or (wpos.z <= 110.2)
				elif is_trail_shared:
					if is_tree:
						# Keep ONLY low cove pines physically rooted beside the cove/beach (X = -16..18, Z >= 64m)
						keep = wpos.x >= -16.0 and wpos.x <= 24.0 and wpos.z >= 64.0 and wpos.y < 14.0
					elif is_rock:
						keep = wpos.x >= -26.0 and wpos.x <= 172.0 and wpos.z >= 52.0 and wpos.z <= 110.2
					else:
						keep = wpos.x >= -26.0 and wpos.x <= 172.0 and wpos.z >= 52.0
				else:
					keep = wpos.z >= 56.0
			elif mode == "d5_beach_pier":
				keep = false
			elif mode == "d6_near_rocks":
				# Foreground coastal shore/breakwater rocks sitting strictly in front of the beach (Z > 110.2m)
				keep = is_rock and (is_trail_shared or is_cove_node) and wpos.z > 110.2 and wpos.y > -1.4
			mm.set_instance_transform(idx, saved[idx] if keep else zero_xf)

func _make_holdout_mat() -> StandardMaterial3D:
	# Pure magenta chroma-depth holdout material (color impossible in wood/stone/bone/foliage):
	# Writes exact 3D depth to Z-buffer while letting stylize_3d_to_2d.gd key out occluded pixels cleanly!
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.0, 1.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m

func _make_depth_z_mat(z_far: float, z_near: float) -> ShaderMaterial:
	## Spatial shader outputting exact linear 3D world-Z depth [0=far inland .. 1=near sea]
	## for pixel-aligned 2.5D continuous relief parallax without breaking stairs/temple foundations!
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float z_far = 48.0;
uniform float z_near = 114.0;
varying float world_z;
void vertex() {
	world_z = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	float zn = clamp((world_z - z_far) / max(1.0, z_near - z_far), 0.02, 1.0);
	ALBEDO = vec3(zn, zn, zn);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("z_far", z_far)
	sm.set_shader_parameter("z_near", z_near)
	return sm

func _create_sea_holdout_plane(parent: Node3D, sea_y: float, span: float = 950.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Capture3D2DSeaHoldout"
	var pm := PlaneMesh.new()
	pm.size = Vector2(span, span)
	mi.mesh = pm
	mi.position = Vector3(0.0, sea_y, 0.0)
	mi.material_override = _make_holdout_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _set_retiro_maritime_visibility(main: Node3D, visuals: Array[Node3D], mode: String) -> void:
	## CORRECCIÓN 03: Clean 6-plane physical 3D separation of the Retiro maritime vista:
	##  - d1_mountains:        IslandHinterlandContinuity + its rooted pines (Z <= 14m)
	##  - d2_back_forest:      Back pine forest & high northern mountain ridge (Z = -18..54m, foreground hidden -> full hidden backing!)
	##  - d3_mid_slopes:       West/East coastal mid-slopes, upper mountain river & rear cliff mass (Z = 36..78m -> full rock backing!)
	##  - d4_sanctuary_cliffs: Physically unified Temple A5, Cloister A1-A4, Winch A2, Stairs, Front Cliffs, Coastal Trail,
	##                         Waterfall & Restored Expanded Beach/Lagoon (EXCLUDING D1/D2 hinterland, D5 Pier/Bridge & D6 Near Reefs!)
	##  - d5_beach_pier:       RicketyWoodenPier + pilings + ropes + nets + LagoonOutletFootbridge
	##  - d6_near_rocks:       DragonTeethReefPerimeter (expanded breakwater arc) + WinchSeaRocks + front offshore basalt crags
	var pier_kw := ["RicketyWoodenPier", "PierMooring", "PierDrapedNet", "PierLantern", "JettyLantern", "PierAccess", "PierShore", "PierAged", "PierWear", "LagoonOutletFootbridge"]
	var near_rock_kw := ["DragonTeethReefPerimeter", "WinchSeaRocks", "WestCoastBasaltCrag_8", "WestCoastBasaltCrag_9", "WestCoastBasaltCrag_10", "EastCoastBasaltCrag_10", "EastCoastBasaltCrag_11", "EastCoastBasaltCrag_12"]
	var boat_kw := ["RowboatModel", "RowboatRoot", "RowboatHull", "BoatHull", "BoatSeat", "Oar", "TacticalRowboat", "DockedRowboat", "CoastalRowboat", "BoatBobPivot", "BoatWaterContactAO"]
	var sanctuary_fg_kw := ["A5_Temple", "A1_Cells", "A1_ExcavatedCliffMass", "A1_PlazaDetails", "A1_NightLightingRig", "A2_WinchAssembly", "A3_DiningHall", "A4_Library", "Staircases", "BabylonArchitecture", "ArtisanFurniture", "Z7_TerracedSanctuaryGardens", "LushPlanters", "Landmarks", "PleamarCoveBeach", "LagoonTidalOutlet", "LagoonRimRock", "LagoonQuayStone", "LagoonSunkenColumn", "PleamarWayfinder", "MonasticLandingSupplies", "CoastalHerbPlots"]
	var excl_kw := [
		"Ocean", "Water", "Seabed", "Foam", "CurrentStreaks", "CloisterHarborBuoys", "Sky",
		"Token", "Zombie", "RetreatResidents", "TacticalGrid", "Rain", "Cloud",
		"Gull", "Canary", "Butterfly", "Bird", "Flock", "Fish", "Coral", "Kelp",
		"PleamarSeaArch", "ExitMarker", "MapExit", "PierWestSleeper",
		"Surface_IslandPleamarHigh", "Surface_IslandPleamarLow", "Surface_PleamarTrail",
		"Shoulder_PleamarHigh", "PleamarNorthCliffBluff",
		"NorthRidgeBackdrop", "Submerged",
		"CoastalSunbeams", "Exit_Pleamar", "TrailMesh_pleamar-high",
		"CliffPost_pleamar-high", "CliffRope_pleamar-high", "Capture3D2DSeaHoldout",
		"CoveSunPatchLight", "CoveSunSpot",
	]
	_apply_retiro_multimesh_depth_filter(mode)

	for v in visuals:
		var chain := _node_chain(v, main)
		if v is Sprite3D or v is GPUParticles3D or v is CPUParticles3D or v is Label3D:
			v.visible = false
			continue
		var is_boat := false
		for bkw in boat_kw:
			if chain.contains(bkw):
				is_boat = true; break
		if is_boat:
			v.visible = false
			continue

		var is_hinter := chain.contains("IslandHinterlandContinuity") or chain.contains("Hinterland")
		var is_pier := false
		for pkw in pier_kw:
			if chain.contains(pkw):
				is_pier = true; break
		var is_near_rock := false
		for rkw in near_rock_kw:
			if chain.contains(rkw):
				is_near_rock = true; break
		var is_waterfall := chain.contains("RetiroRiverAndWaterfall") and not chain.contains("Mist") and not chain.contains("Spray") and not chain.contains("MountainRiver")
		var is_upper_river := chain.contains("RetiroRiverAndWaterfall") and chain.contains("MountainRiver")
		var is_beach := chain.contains("PleamarCoveBeach")
		var is_forest_mm := (v is MultiMeshInstance3D) and _mm_orig_cache.has(v.get_instance_id())

		if mode == "d1_mountains" or mode == "hinterland_only":
			v.visible = is_hinter or (is_forest_mm and chain.contains("MapTransitionPaths/"))
			continue

		if mode == "d5_beach_pier" or mode == "pier_only":
			v.visible = is_pier and not chain.contains("Sign") and not chain.contains("Label")
			continue

		if mode == "d6_near_rocks":
			v.visible = is_near_rock or (is_forest_mm and (chain.contains("Rock") or chain.contains("Stone")))
			continue

		if is_pier or is_near_rock or is_hinter:
			v.visible = false
			continue

		if is_waterfall:
			v.visible = (mode == "d4_sanctuary_cliffs" or mode == "no_pier")
			continue
		if is_upper_river:
			# Keep upper river lip strictly fused onto D4 waterfall crest so panning never detaches river from waterfall!
			v.visible = (mode == "d4_sanctuary_cliffs" or mode == "no_pier")
			continue

		var excl := false
		for kw in excl_kw:
			if chain.contains(kw):
				excl = true; break
		if excl and not is_beach:
			v.visible = false
			continue

		var wb := _mesh_world_aabb(v) if (v is MeshInstance3D) else AABB()
		if v is MeshInstance3D:
			var is_coast_cont := chain.contains("WestCoastContinuity") or chain.contains("EastCoastContinuity")
			if wb.end.y < -0.15 and not is_beach:
				v.visible = false
				continue
			if not is_coast_cont and not is_beach and wb.end.x < 10.0 and wb.position.y > 10.0:
				v.visible = false
				continue
			if not is_coast_cont and not is_beach and wb.position.x < 18.0 and wb.end.x < 24.0 and wb.position.y > 14.0 and not chain.contains("Temple") and not chain.contains("WestCliff"):
				v.visible = false
				continue

		var is_sanctuary_fg := false
		for skw in sanctuary_fg_kw:
			if chain.contains(skw):
				is_sanctuary_fg = true; break

		if mode == "d2_back_forest":
			# Upper rear forest canopy + north high terrain ridge behind Temple & Cloister (full hidden backing!)
			if is_sanctuary_fg or chain.contains("WestCoastContinuity") or chain.contains("EastCoastContinuity"):
				v.visible = false
			elif is_forest_mm:
				v.visible = true
			elif chain.contains("LushMountainForest") or chain.contains("VibrantMeadowsAndPlanters"):
				v.visible = true
			elif (chain.contains("BabylonGeography") or chain.contains("Surfaces") or chain.contains("BabylonLandscapeR3")) and v is MeshInstance3D:
				v.visible = wb.position.z < 54.0 and wb.end.y > 14.0
			else:
				v.visible = false
		elif mode == "d3_mid_slopes":
			# Mid-distance lateral hillsides (WestCoast + WestCoastalTrailContinuity & EastCoast), upper river & rear cliff backing behind D4!
			if is_sanctuary_fg:
				v.visible = false
			elif chain.contains("WestCoastContinuity") or chain.contains("EastCoastContinuity"):
				v.visible = true
			elif chain.contains("A3_PermanentMountainShell") or chain.contains("A4_PermanentMountainShell") or chain.contains("ExcavatedCaveRoofs") or chain.contains("UpperMountainGeology"):
				v.visible = true
			elif is_forest_mm:
				v.visible = true
			elif (chain.contains("BabylonGeography") or chain.contains("Surfaces") or chain.contains("BabylonLandscapeR3")) and v is MeshInstance3D:
				v.visible = wb.position.z < 76.0 and wb.end.y > 7.5
			else:
				v.visible = false
		else:
			# mode == "d4_sanctuary_cliffs" (canonical Retiro massif: Temple, Terraces, Stairs, Front Cliffs, Waterfall & Expanded Beach!)
			# Explicitly exclude WestCoastContinuity & EastCoastContinuity (live in D3 so real depth parallax separates them cleanly!)
			if chain.contains("WestCoastContinuity") or chain.contains("EastCoastContinuity"):
				v.visible = false
			elif (chain.contains("BabylonGeography") or chain.contains("BabylonLandscapeR3")) and v is MeshInstance3D and wb.end.z < 52.0:
				v.visible = false
			else:
				v.visible = true

func _slice_terrain_mesh_by_world_band(mi: MeshInstance3D, z_min: float, z_max: float, y_min: float, orig_meshes: Dictionary) -> void:
	## Non-destructive triangle-level 3D world-Z/Y band slice for monolithic BabylonGeography/Surfaces meshes
	## so D2 (back forest hill), D3 (mid-slope backing) and D4 (front sanctuary cliffs) separate cleanly in true 3D
	## while keeping 100% original PBR materials, normals, UVs, and generous physical overlap!
	if mi == null or not is_instance_valid(mi) or mi.mesh == null or not (mi.mesh is ArrayMesh):
		return
	var wb := _mesh_world_aabb(mi)
	if wb.end.z < z_min or wb.position.z > z_max or wb.end.y < y_min:
		mi.visible = false
		return
	if wb.position.z >= z_min and wb.end.z <= z_max and wb.position.y >= y_min:
		return
	var mid := mi.get_instance_id()
	if not orig_meshes.has(mid):
		orig_meshes[mid] = mi.mesh
	var src_mesh: ArrayMesh = orig_meshes[mid] as ArrayMesh
	if src_mesh == null:
		return
	var xf := mi.global_transform
	var new_mesh := ArrayMesh.new()
	var any_surface := false
	for s in range(src_mesh.get_surface_count()):
		var arrays := src_mesh.surface_get_arrays(s)
		if arrays.is_empty():
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var indices = arrays[Mesh.ARRAY_INDEX]
		var mat: Material = src_mesh.surface_get_material(s)
		if indices != null and indices.size() >= 3:
			var kept := PackedInt32Array()
			var tri_n := int(indices.size() / 3)
			for ti in range(tri_n):
				var i0 := int(indices[ti * 3])
				var i1 := int(indices[ti * 3 + 1])
				var i2 := int(indices[ti * 3 + 2])
				var c := (xf * verts[i0] + xf * verts[i1] + xf * verts[i2]) / 3.0
				if c.z >= z_min and c.z <= z_max and c.y >= y_min:
					kept.append(i0); kept.append(i1); kept.append(i2)
			if kept.size() >= 3:
				arrays[Mesh.ARRAY_INDEX] = kept
				new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				if mat != null:
					new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, mat)
				any_surface = true
	if any_surface:
		mi.mesh = new_mesh
	else:
		mi.visible = false

func _restore_sliced_meshes(visuals: Array[Node3D], orig_meshes: Dictionary) -> void:
	for v in visuals:
		if v is MeshInstance3D:
			var mid := v.get_instance_id()
			if orig_meshes.has(mid):
				(v as MeshInstance3D).mesh = orig_meshes[mid]

func _capture_plane_depth_z(visuals: Array[Node3D], orig_mats: Dictionary, sea_holdout: MeshInstance3D, we: WorldEnvironment, z_far: float, z_near: float, out_path: String) -> void:
	var prev_tm: Environment.ToneMapper = Environment.TONE_MAPPER_FILMIC
	var prev_exp: float = 1.07
	if we and we.environment:
		prev_tm = we.environment.tonemap_mode
		prev_exp = we.environment.tonemap_exposure
		we.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		we.environment.tonemap_exposure = 1.0
	var depth_z_mat: ShaderMaterial = _make_depth_z_mat(z_far, z_near)
	var prev_sea_mat: Material = sea_holdout.material_override
	for v in visuals:
		if v.visible and v is GeometryInstance3D:
			(v as GeometryInstance3D).material_override = depth_z_mat
	sea_holdout.material_override = _make_holdout_mat()
	sea_holdout.visible = true
	await _snap(out_path)
	if we and we.environment:
		we.environment.tonemap_mode = prev_tm
		we.environment.tonemap_exposure = prev_exp
	for v in visuals:
		if v is GeometryInstance3D and orig_mats.has(v.get_instance_id()):
			(v as GeometryInstance3D).material_override = orig_mats[v.get_instance_id()]
	sea_holdout.material_override = prev_sea_mat

func _capture_retiro_maritime_faithful(main: Node3D, cam: Camera3D, we: WorldEnvironment, dlight: DirectionalLight3D, raw_dir: String, ref_dir: String) -> void:
	# CORRECCIÓN 03: True 6-Depth-Plane 3D->2D Maritime Retiro Capture + Real Linear 3D Z-Depth Map!
	# Uses ONE shared South->North perspective camera framing the entire peninsula with clean sea margins on both sides.
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 38.0
	cam.far = 1120.0
	cam.position = Vector3(62.0, 24.5, 428.0)
	cam.look_at(Vector3(62.0, 14.5, 68.0), Vector3.UP)

	root.transparent_bg = false
	await _snap(ref_dir.path_join("retiro_3d_ref_maritime.png"))

	_enter_transparent_neutral_mode(main, we, dlight)
	if we and we.environment:
		we.environment.ambient_light_color = Color("#c8dbf0")
		we.environment.ambient_light_energy = 0.78
		we.environment.tonemap_exposure = 1.07
	if dlight:
		dlight.visible = true
		dlight.light_color = Color("#fff3dd")
		dlight.light_energy = 1.56
		dlight.shadow_enabled = true
		dlight.shadow_opacity = 0.40
		dlight.rotation_degrees = Vector3(-34.0, -34.0, 0.0)
	if _fill_light:
		_fill_light.visible = true
		_fill_light.light_color = Color("#9cc0e8")
		_fill_light.light_energy = 0.44
		_fill_light.rotation_degrees = Vector3(-20.0, 48.0, 0.0)

	_cache_retiro_multimeshes(main)
	var visuals := _collect_visuals(main)
	var orig_mats: Dictionary = {}
	var orig_meshes: Dictionary = {}
	for v in visuals:
		if v is GeometryInstance3D:
			orig_mats[v.get_instance_id()] = (v as GeometryInstance3D).material_override

	var sea_holdout := _create_sea_holdout_plane(main, -0.30, 1600.0)
	sea_holdout.position = Vector3(62.0, -0.30, 40.0)

	# D1: Interior Mountains (IslandHinterlandContinuity + its 280 rooted pines, full sunlit hidden backing!)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d1_mountains")
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_d1_mountains_raw.png"))
	await _capture_plane_depth_z(visuals, orig_mats, sea_holdout, we, -260.0, 60.0, raw_dir.path_join("retiro_d1_depth_raw.png"))
	var d1_dup := Image.load_from_file(raw_dir.path_join("retiro_d1_mountains_raw.png"))
	if d1_dup != null:
		d1_dup.save_png(raw_dir.path_join("retiro_hinterland_raw.png"))

	# D2: Back Forest & High Northern Mountain Ridge (Z <= 60m, Y >= 13.5m -> full hidden forest & ridge behind Temple A5 & Cloister, ZERO front sea cliff!)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d2_back_forest")
	for v in visuals:
		if v.visible and v is MeshInstance3D:
			var ch := _node_chain(v, main)
			if ch.contains("BabylonGeography") or ch.contains("BabylonLandscapeR3") or ch.contains("Surfaces"):
				_slice_terrain_mesh_by_world_band(v as MeshInstance3D, -80.0, 60.0, 13.5, orig_meshes)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_d2_back_forest_raw.png"))
	await _capture_plane_depth_z(visuals, orig_mats, sea_holdout, we, -80.0, 62.0, raw_dir.path_join("retiro_d2_depth_raw.png"))

	# D3: Mid Slopes, West Coastal Trail, East Headland, Upper River Valley & Rear Rock Backing (Z <= 74m -> solid backing behind waterfall & A2, ZERO A1 front cells!)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d3_mid_slopes")
	for v in visuals:
		if v.visible and v is MeshInstance3D:
			var ch := _node_chain(v, main)
			if ch.contains("BabylonGeography") or ch.contains("BabylonLandscapeR3") or ch.contains("Surfaces"):
				_slice_terrain_mesh_by_world_band(v as MeshInstance3D, -40.0, 74.0, -2.0, orig_meshes)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_d3_mid_slopes_raw.png"))
	await _capture_plane_depth_z(visuals, orig_mats, sea_holdout, we, -25.0, 114.0, raw_dir.path_join("retiro_d3_depth_raw.png"))

	# D4: Physically Unified Sanctuary Massif (Temple A5, Terraces A1-A4, Winch A2, Stairs, Front Cliffs,
	#     Waterfall & Restored Expanded Beach/Lagoon — excluding D1/D2 back hill Z<50m, D3 West/East flanks, D5 Pier & D6 Near Reefs!)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d4_sanctuary_cliffs")
	for v in visuals:
		if v.visible and v is MeshInstance3D:
			var ch := _node_chain(v, main)
			if (ch.contains("BabylonGeography") or ch.contains("BabylonLandscapeR3")) and not ch.contains("A5_Temple") and not ch.contains("Staircases"):
				_slice_terrain_mesh_by_world_band(v as MeshInstance3D, 50.0, 140.0, -4.0, orig_meshes)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_maritime_raw.png"))

	# D4-DEPTH: Exact Pixel-Aligned 3D World-Z Depth Map of D4 [Z=48..114m -> 0..1] for continuous 2.5D shader relief!
	var prev_tm := Environment.TONE_MAPPER_FILMIC
	var prev_exp := 1.07
	if we and we.environment:
		prev_tm = we.environment.tonemap_mode
		prev_exp = we.environment.tonemap_exposure
		we.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		we.environment.tonemap_exposure = 1.0
	var depth_z_mat := _make_depth_z_mat(48.0, 114.0)
	for v in visuals:
		if v.visible and v is GeometryInstance3D:
			(v as GeometryInstance3D).material_override = depth_z_mat
	sea_holdout.material_override = _make_holdout_mat()
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_d4_depth_raw.png"))
	# Restore tonemap & original materials cleanly for D5 & D6
	if we and we.environment:
		we.environment.tonemap_mode = prev_tm
		we.environment.tonemap_exposure = prev_exp
	for v in visuals:
		if v is GeometryInstance3D and orig_mats.has(v.get_instance_id()):
			(v as GeometryInstance3D).material_override = orig_mats[v.get_instance_id()]

	# D5: Wooden Pier Z1 + Lagoon Outlet Footbridge (exact shared perspective & sunlit oak lighting!)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d5_beach_pier")
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_pier_3d_raw.png"))

	# D6: Near Coastal Rocks & Expanded Breakwater Arc "Dragon Teeth" + WinchSeaRocks (exact shared perspective & sunlit basalt!)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d6_near_rocks")
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_d6_near_rocks_raw.png"))

	# D4-EMISSIVE: Pixel-Aligned Night Emissive Mask matching D4 Temple braziers, A1 plaza/cells, A3/A4, A2 winch & Z2 stairs!
	sea_holdout.visible = false
	var dark_mat := StandardMaterial3D.new()
	dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_restore_sliced_meshes(visuals, orig_meshes)
	_set_retiro_maritime_visibility(main, visuals, "d4_sanctuary_cliffs")
	for v in visuals:
		if v.visible and v is MeshInstance3D:
			var ch := _node_chain(v, main)
			if (ch.contains("BabylonGeography") or ch.contains("BabylonLandscapeR3")) and not ch.contains("A5_Temple") and not ch.contains("Staircases"):
				_slice_terrain_mesh_by_world_band(v as MeshInstance3D, 50.0, 140.0, -4.0, orig_meshes)
	if we and we.environment:
		we.environment.ambient_light_energy = 0.0
	if dlight:
		dlight.light_energy = 0.0
	if _fill_light:
		_fill_light.light_energy = 0.0
	for v in visuals:
		if v.visible and v is GeometryInstance3D:
			(v as GeometryInstance3D).material_override = dark_mat

	var beacons := _spawn_emissive_beacons(main, [
		[Vector3(35.8, 28.0, 65.5), 0.62],
		[Vector3(45.8, 28.0, 65.5), 0.62],
		[Vector3(35.8, 28.0, 75.5), 0.62],
		[Vector3(45.8, 28.0, 75.5), 0.62],
		[Vector3(97.6, 10.6, 92.2), 0.96],
		[Vector3(85.0, 11.4, 97.2), 0.56],
		[Vector3(114.0, 11.4, 97.2), 0.56],
		[Vector3(83.0, 10.9, 87.5), 0.58],
		[Vector3(93.0, 10.9, 87.5), 0.58],
		[Vector3(105.0, 10.9, 87.5), 0.58],
		[Vector3(117.0, 10.9, 87.5), 0.58],
		[Vector3(127.0, 10.9, 87.5), 0.58],
		[Vector3(98.0, 19.6, 65.0), 0.80],
		[Vector3(122.0, 19.6, 65.0), 0.82],
		[Vector3(160.5, 17.4, 71.0), 0.76],
		[Vector3(64.0, 4.4, 99.5), 0.54],
		[Vector3(69.5, 7.8, 95.0), 0.54],
	])
	await _snap(raw_dir.path_join("retiro_maritime_emissive_raw.png"))
	beacons.queue_free()
	sea_holdout.queue_free()
	_restore_sliced_meshes(visuals, orig_meshes)

func _set_pecio_visibility(main: Node3D, visuals: Array[Node3D], keep_root_names: Array, holdout_root_names: Array = [], orig_mats: Dictionary = {}, holdout_mat: Material = null, exclude_extra: Array = [], max_world_x: float = 9999.0) -> void:
	var bad_tokens := [
		"Token", "Zombie", "Harpy", "SoaringSeagull", "Gull", "Bird",
		"SeabedTerrain", "Seabed", "Coral", "Kelp", "Fish", "Shark",
		"TacticalGrid", "Vfx", "Pickup", "Water", "Ocean", "Foam",
		"Caustics", "Rowboat", "Oar", "LadderBoardShip", "Trans_", "Exit_Back_Retiro",
		"Capture3D2DSeaHoldout", "InteriorShadowBlockers",
		"MooringPainter", "Ring", "Selection", "Hover", "Marker", "Decal", "Cursor",
		"ActiveIndicator", "PathPreview", "PathLine",
	]
	for v in visuals:
		var chain := _node_chain(v, main)
		if v is GeometryInstance3D and orig_mats.has(v.get_instance_id()):
			(v as GeometryInstance3D).material_override = orig_mats[v.get_instance_id()]
		if v is Sprite3D or v is GPUParticles3D or v is CPUParticles3D:
			v.visible = false
			continue
		var in_keep := false
		for kn in keep_root_names:
			if chain.contains(String(kn) + "/"):
				in_keep = true
				break
		var in_hold := false
		if not in_keep:
			for hn in holdout_root_names:
				if chain.contains(String(hn) + "/"):
					in_hold = true
					break
		var keep := in_keep or in_hold
		if keep:
			for bkw in bad_tokens:
				if chain.contains(bkw):
					keep = false
					break
			for ekw in exclude_extra:
				if chain.contains(String(ekw)):
					keep = false
					break
		if keep and v is MeshInstance3D:
			var wb := _mesh_world_aabb(v)
			if wb.end.y < -3.05 or wb.position.x > max_world_x:
				keep = false
		v.visible = keep
		if keep and in_hold and holdout_mat != null and v is GeometryInstance3D:
			(v as GeometryInstance3D).material_override = holdout_mat

func _capture_pecio(main: Node3D, cam: Camera3D, we: WorldEnvironment, dlight: DirectionalLight3D, raw_dir: String, ref_dir: String) -> void:
	# EXP01-R2 Fases 3 & 4: True Maritime Starboard Perspective matching the player rowboat approach!
	# Exact sea-level holdout at Y=-2.92m + Z-accurate ship/bone/reef occlusion (ZERO floating bones, ZERO ribs piercing through hull!)
	for bad_pat in ["Rowboat", "*Rowboat*", "*Token*", "*SoaringSeagull*", "*Pickup*", "TacticalGrid"]:
		for bn in main.find_children(bad_pat, "Node3D", true, false):
			(bn as Node3D).visible = false

	# 1. FULL 3D REFERENCE CAPTURES (SAME EXACT PERSPECTIVE CAMERA AS 2D LAYERS FOR DIRECT OVERLAY COMPARISON!)
	root.transparent_bg = false
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 33.5
	cam.far = 480.0
	cam.position = Vector3(-2.0, 8.2, 84.0)
	cam.look_at(Vector3(-2.0, 2.2, 0.0), Vector3.UP)
	await _snap(ref_dir.path_join("pecio_3d_ref_full.png"))

	cam.position = Vector3(-22.0, 10.5, 42.0)
	cam.look_at(Vector3(-24.0, 1.5, 8.0), Vector3.UP)
	await _snap(ref_dir.path_join("pecio_3d_ref_bones.png"))

	cam.position = Vector3(-44.0, 6.8, 12.0)
	cam.look_at(Vector3(-26.0, -0.8, 0.0), Vector3.UP)
	await _snap(ref_dir.path_join("pecio_3d_ref_stern_c9.png"))

	# 2. TRANSPARENT PERSPECTIVE LAYER CAPTURES WITH REAL SEA-LEVEL & 3D Z-OCCLUSION HOLDOUT!
	_enter_transparent_neutral_mode(main, we, dlight)
	if we and we.environment:
		we.environment.ambient_light_color = Color("#7ea2c2")
		we.environment.ambient_light_energy = 0.38
		we.environment.tonemap_exposure = 0.96
	if dlight:
		dlight.light_color = Color("#ffefd2")
		dlight.light_energy = 1.48
		dlight.shadow_enabled = true
		dlight.shadow_opacity = 0.74
		# Dramatic raking front-3/4 sunlight carving dragon skull orbits, horn rings, ribs & dark basalt crags (ZERO white blowout!)
		dlight.rotation_degrees = Vector3(-32.0, -46.0, 0.0)
	if _fill_light:
		_fill_light.light_color = Color("#6a94bc")
		_fill_light.light_energy = 0.28
		_fill_light.rotation_degrees = Vector3(-18.0, 128.0, 0.0)

	var visuals := _collect_visuals(main)
	var orig_mats: Dictionary = {}
	for v in visuals:
		if v is GeometryInstance3D:
			orig_mats[v.get_instance_id()] = (v as GeometryInstance3D).material_override
	var holdout_mat := _make_holdout_mat()
	var sea_holdout := _create_sea_holdout_plane(main, -2.92, 600.0)
	sea_holdout.position = Vector3(0.0, -2.92, 0.0)

	# EXACT SAME PERSPECTIVE CAMERA AS pecio_3d_ref_full.png!
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 33.5
	cam.far = 480.0
	cam.position = Vector3(-2.0, 8.2, 84.0)
	cam.look_at(Vector3(-2.0, 2.2, 0.0), Vector3.UP)

	# 2a. Volcanic Basalt Reefs emerged above sea level (waterline clipped cleanly)
	_set_pecio_visibility(main, visuals, ["Reefs"], [], orig_mats, holdout_mat)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("pecio_reefs_raw.png"))

	# 2b. Full Clyssavar Skeleton emerged above sea & integrated behind/between reefs (for vanished_forever + back ribs!)
	_set_pecio_visibility(main, visuals, ["DragonBones"], ["Reefs"], orig_mats, holdout_mat)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("pecio_bones_full_raw.png"))

	# 2c. The Compass Rose 3D Ship (occluded accurately by sea level & foreground reefs!)
	_set_pecio_visibility(main, visuals, ["ShipVessel"], ["Reefs"], orig_mats, holdout_mat)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("pecio_ship_raw.png"))

	# 2d. Foreground Starboard Dragon Bones ONLY (ShipVessel + Reefs + Sea in Z-holdout -> ZERO port ribs piercing the hull!)
	# Exclude tiny rigging/lantern metal frames from ShipVessel holdout so no dark hairline specks bleed onto rib tips!
	_set_pecio_visibility(main, visuals, ["DragonBones"], ["ShipVessel", "Reefs"], orig_mats, holdout_mat, ["Lantern", "Rigging", "Zone_C10_CrowsNest"])
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("pecio_bones_raw.png"))

	# 2e. R1.3 Outer Clyssavar Dragon Bone Spires emerging from the northern sea (clean skeletal silhouettes, NO boxy dark tower blocks!)
	cam.fov = 30.0
	cam.position = Vector3(-40.0, 4.8, 66.0)
	cam.look_at(Vector3(-40.0, 1.4, 4.0), Vector3.UP)
	_set_pecio_visibility(main, visuals, ["DistantSkeletalSpires"], [], orig_mats, holdout_mat, ["VertebraeSpine", "DragonSkull"], -16.0)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("pecio_approach_bones_raw.png"))

	# 2f. EXP01-R3 Fase 7: Dedicated 3D Close-up Reference of the Reoriented Dragon Skull & Stern Ribs
	sea_holdout.visible = false
	root.transparent_bg = false
	_set_pecio_visibility(main, visuals, ["ShipVessel", "DragonBones", "Reefs"], [], orig_mats, holdout_mat)
	for v in visuals:
		if _node_chain(v, main).contains("Ocean") or _node_chain(v, main).contains("Water") or _node_chain(v, main).contains("Sky"):
			v.visible = true
	cam.fov = 34.0
	cam.position = Vector3(-20.0, 7.2, 34.0)
	cam.look_at(Vector3(-23.0, 3.6, 15.0), Vector3.UP)
	await _snap(ref_dir.path_join("pecio_3d_ref_dragon_skull.png"))

	# 2g. AAA 3D Sculpted Stormwreck R1.3 Volcanic Sea-Stack Islets (same basalt shader, sun & cast shadows!)
	var reef_node := main.get_node_or_null("Reefs")
	if reef_node != null and reef_node.has_method("create_faceted_rock"):
		var mat_b: Material = reef_node.get("mat_basalt")
		for v in visuals:
			v.visible = false
		root.transparent_bg = true
		if we and we.environment:
			we.environment.background_mode = Environment.BG_CLEAR_COLOR
		var studio := Node3D.new()
		studio.name = "R1VolcanicIsletStudio"
		main.add_child(studio)
		var sea_y := -2.92
		# Hide EVERY child of main except camera, lights, environment, sea_holdout & our isolated islet studio (kills TacticalGrid 100%!)
		for v in visuals:
			v.visible = false
		for ch in main.get_children():
			if ch is Node3D and ch != cam and ch != dlight and ch != sea_holdout and ch != studio:
				(ch as Node3D).visible = false
		sea_holdout.position = Vector3(0.0, sea_y, 0.0)
		sea_holdout.visible = true

		var islet_configs := [
			{
				"file": "r1_islet_a_raw.png",
				"cam_pos": Vector3(0.0, 4.6, 34.0),
				"cam_look": Vector3(0.0, 1.4, 0.0),
				"crags": [
					[Vector3(-1.2, sea_y + 3.4, 0.0), Vector3(11.5, 9.6, 8.8), Vector3(0.05, 0.35, -0.10), 101.3],
					[Vector3(4.8, sea_y + 2.1, 1.2),  Vector3(8.2, 6.4, 7.0),  Vector3(-0.08, -0.65, 0.14), 213.7],
					[Vector3(-6.4, sea_y + 1.5, 1.8), Vector3(7.4, 4.8, 6.2),  Vector3(0.10, 1.25, -0.12), 319.1],
					[Vector3(1.8, sea_y + 1.1, 3.6),  Vector3(6.0, 3.2, 5.2),  Vector3(-0.06, 0.82, 0.08), 427.5],
					[Vector3(-3.8, sea_y + 4.4, -0.6),Vector3(5.8, 5.6, 5.0),  Vector3(0.04, -1.10, -0.16), 533.9],
				],
			},
			{
				"file": "r1_islet_b_raw.png",
				"cam_pos": Vector3(0.0, 5.0, 32.0),
				"cam_look": Vector3(0.0, 1.8, 0.0),
				"crags": [
					[Vector3(-1.8, sea_y + 4.2, -0.4), Vector3(7.6, 11.4, 7.2), Vector3(-0.06, 0.55, 0.15), 641.2],
					[Vector3(3.6, sea_y + 2.8, 0.8),   Vector3(6.4, 7.6, 6.0),  Vector3(0.08, -0.45, -0.18), 753.6],
					[Vector3(-5.8, sea_y + 1.4, 1.4),  Vector3(6.2, 4.4, 5.4),  Vector3(0.12, 1.05, -0.10), 867.4],
					[Vector3(0.8, sea_y + 1.2, 3.2),   Vector3(6.8, 3.6, 5.0),  Vector3(-0.08, 0.25, 0.12), 979.8],
				],
			},
			{
				"file": "r1_islet_c_raw.png",
				"cam_pos": Vector3(0.0, 3.6, 30.0),
				"cam_look": Vector3(0.0, 0.4, 0.0),
				"crags": [
					[Vector3(0.0, sea_y + 1.8, 0.0),   Vector3(14.0, 5.2, 8.6), Vector3(0.06, 0.18, -0.08), 1103.5],
					[Vector3(-5.6, sea_y + 1.4, 1.0),  Vector3(8.4, 4.0, 6.4),  Vector3(-0.08, 0.92, 0.14), 1217.9],
					[Vector3(5.8, sea_y + 1.6, 0.6),   Vector3(8.8, 4.4, 6.6),  Vector3(0.10, -0.74, -0.12), 1331.3],
					[Vector3(-1.4, sea_y + 0.9, 3.4),  Vector3(7.2, 2.8, 5.2),  Vector3(0.05, 1.54, 0.06), 1447.7],
				],
			},
		]
		cam.fov = 32.0
		for icfg in islet_configs:
			for ch in studio.get_children():
				studio.remove_child(ch)
				ch.queue_free()
			for cr in icfg["crags"]:
				var mi := MeshInstance3D.new()
				mi.mesh = reef_node.call("create_faceted_rock", cr[1], float(cr[3]))
				mi.material_override = mat_b
				mi.position = cr[0]
				mi.rotation = cr[2]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				studio.add_child(mi)
			cam.position = icfg["cam_pos"]
			cam.look_at(icfg["cam_look"], Vector3.UP)
			await _snap(raw_dir.path_join(String(icfg["file"])))
		studio.queue_free()

	sea_holdout.queue_free()

func _capture_camp_playa(main: Node3D, cam: Camera3D, we: WorldEnvironment, dlight: DirectionalLight3D, raw_dir: String, ref_dir: String) -> void:
	# EXP01-R2 Fase 8 & 11: Real 3D->2D capture of Campamento Playa (camp_wreck_beach.tscn) for R1.2 lateral cove!
	for bad_pat in ["*Token*", "*Rowboat*", "*Boat*", "*TacticalGrid*", "*Gull*", "*Bird*"]:
		for bn in main.find_children(bad_pat, "Node3D", true, false):
			(bn as Node3D).visible = false
	var aabb := AABB()
	var first := true
	var visuals := _collect_visuals(main)
	for v in visuals:
		var ch := _node_chain(v, main)
		if ch.contains("Ocean") or ch.contains("Water") or ch.contains("Seabed") or ch.contains("Sky"):
			continue
		if v is MeshInstance3D and (v as MeshInstance3D).mesh != null:
			var b := _mesh_world_aabb(v)
			if b.size.length() > 0.2 and b.size.length() < 160.0 and b.end.y > -0.2:
				if first: aabb = b; first = false
				else: aabb = aabb.merge(b)
	var center := aabb.get_center() if not first else Vector3(0.0, 2.0, 0.0)
	var span := maxf(24.0, maxf(aabb.size.x, aabb.size.z))
	print("CAMP_PLAYA_AABB center=", center, " size=", aabb.size)

	root.borderless = true
	root.size = Vector2i(1920, 1080)
	root.transparent_bg = false
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 30.5
	cam.far = 480.0
	# Review 7fa0616a + b56c1c18: Crisp Full-HD framing filling frame width for maximum beach, shipwreck, pine & hillside pixel density!
	cam.position = Vector3(18.5, 10.6, 76.0)
	cam.look_at(Vector3(18.5, 3.6, 6.0), Vector3.UP)
	await _snap(ref_dir.path_join("camp_playa_3d_ref.png"))

	# Dedicated 3D close-up reference of the rebuilt AAA OffshoreShipwreck in Campamento Playa!
	cam.fov = 36.0
	cam.position = Vector3(26.5, 5.4, 42.5)
	cam.look_at(Vector3(34.6, 2.2, 28.0), Vector3.UP)
	await _snap(ref_dir.path_join("camp_playa_3d_wreck_closeup.png"))

	cam.fov = 30.5
	cam.position = Vector3(18.5, 10.6, 76.0)
	cam.look_at(Vector3(18.5, 3.6, 6.0), Vector3.UP)

	_enter_transparent_neutral_mode(main, we, dlight)
	if we and we.environment:
		we.environment.ambient_light_color = Color("#b8d2ea")
		we.environment.ambient_light_energy = 0.68
		we.environment.tonemap_exposure = 1.04
	if dlight:
		dlight.light_color = Color("#fff4df")
		dlight.light_energy = 1.56
		dlight.shadow_enabled = true
		dlight.shadow_opacity = 0.58
		dlight.rotation_degrees = Vector3(-34.0, -36.0, 0.0)
	var sea_holdout := _create_sea_holdout_plane(main, -0.14, 700.0)
	sea_holdout.position = Vector3(center.x, -0.14, center.z)
	for v in visuals:
		var ch := _node_chain(v, main)
		if v is Sprite3D or ch.contains("Ocean") or ch.contains("Water") or ch.contains("Seabed") or ch.contains("Foam") or ch.contains("Sky") or ch.contains("Rowboat") or ch.contains("Token") or ch.contains("Sign") or ch.contains("Rope") or ch.contains("Buoy") or ch.contains("Stake") or ch.contains("Exit") or ch.contains("OuterReef") or ch.contains("ReefPerimeter"):
			v.visible = false
	await _snap(raw_dir.path_join("camp_playa_raw.png"))
	sea_holdout.queue_free()
