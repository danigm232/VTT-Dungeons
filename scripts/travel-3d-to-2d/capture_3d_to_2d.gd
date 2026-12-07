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
	for env_name in ["ShipEnvironment", "RetreatEnvironment", "DayNightCycle", "WeatherController"]:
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
	var out: Array[Node3D] = []
	for m in root_node.find_children("*", "VisualInstance3D", true, false):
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

func _filter_west_plateau_multimeshes(main: Node3D) -> void:
	# Hide ONLY far-west plateau MultiMesh trees/rocks sitting on hidden PleamarHigh shelf (X < 18.5 & Y > 11.0)
	# and introduce subtle natural height/scale jitter across mountain pines to break visual monotony without altering geography!
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	for mm_node in main.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm_node as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null:
			continue
		var chain := _node_chain(mmi, main)
		if chain.contains("Gull") or chain.contains("Canary") or chain.contains("Bird") or chain.contains("Butterfly") or chain.contains("Fish") or chain.contains("Foam"):
			mmi.visible = false
			continue
		var mm := mmi.multimesh
		var is_forest := chain.contains("Forest") or chain.contains("Pine") or chain.contains("Tree") or chain.contains("Foliage") or chain.contains("Canopy")
		for idx in range(mm.instance_count):
			var xf := mm.get_instance_transform(idx)
			var wpos := mmi.global_transform * xf.origin
			if wpos.x < 19.5 and wpos.x > -24.0 and wpos.y > 10.5 and wpos.z < 52.0:
				mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -999, 0)))
				continue
			if is_forest and wpos.y > 18.0:
				# Organic subtle silhouette variation (height 0.86..1.16, lean +-3 deg) so forest crest feels natural, not tiled!
				var h_j := rng.randf_range(0.86, 1.16)
				var w_j := rng.randf_range(0.88, 1.14)
				var b := xf.basis.scaled(Vector3(w_j, h_j, w_j))
				mm.set_instance_transform(idx, Transform3D(b, xf.origin))

func _make_holdout_mat() -> StandardMaterial3D:
	# Pure magenta chroma-depth holdout material (color impossible in wood/stone/bone/foliage):
	# Writes exact 3D depth to Z-buffer while letting stylize_3d_to_2d.gd key out occluded pixels cleanly!
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.0, 1.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m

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
	var pier_kw := ["RicketyWoodenPier", "PierMooring", "PierDrapedNet", "PierLantern", "JettyLantern", "PierAccess", "PierShore", "PierAged", "PierWear"]
	var boat_kw := ["RowboatModel", "RowboatRoot", "RowboatHull", "BoatHull", "BoatSeat", "Oar", "TacticalRowboat", "DockedRowboat", "CoastalRowboat", "BoatBobPivot", "BoatWaterContactAO"]
	var excl_kw := [
		"Ocean", "Water", "Seabed", "Foam", "CurrentStreaks", "CloisterHarborBuoys", "Sky",
		"Token", "Zombie", "RetreatResidents", "TacticalGrid", "Rain", "Cloud",
		"Gull", "Canary", "Butterfly", "Bird", "Flock", "Fish", "Coral", "Kelp",
		"PleamarCove", "PleamarSeaArch", "ExitMarker", "MapExit", "PierWestSleeper",
		"Surface_IslandPleamarHigh", "Surface_IslandPleamarLow", "Surface_PleamarTrail",
		"Shoulder_PleamarHigh", "PleamarNorthCliffBluff",
		"NorthRidgeBackdrop",
		"CoastalSunbeams", "Exit_Pleamar", "TrailMesh_pleamar-high",
		"CliffPost_pleamar-high", "CliffRope_pleamar-high", "Capture3D2DSeaHoldout",
	]
	for v in visuals:
		var chain := _node_chain(v, main)
		var is_hinter := chain.contains("IslandHinterlandContinuity")
		var is_hydro := chain.contains("RetiroRiverAndWaterfall") and not chain.contains("Mist") and not chain.contains("Spray")
		if mode == "hinterland_only":
			v.visible = is_hinter
			continue
		var is_boat := false
		for bkw in boat_kw:
			if chain.contains(bkw):
				is_boat = true; break
		if is_boat:
			v.visible = false
			continue
		var is_pier := false
		for pkw in pier_kw:
			if chain.contains(pkw):
				is_pier = true; break
		if mode == "pier_only":
			v.visible = is_pier and not chain.contains("Sign") and not chain.contains("Label")
			continue
		if is_hydro:
			v.visible = (mode != "pier_only")
			continue
		var excl := false
		for kw in excl_kw:
			if chain.contains(kw):
				excl = true; break
		if excl:
			v.visible = false
			continue
		if v is MeshInstance3D:
			var wb := _mesh_world_aabb(v)
			var is_coast_cont := chain.contains("WestCoastContinuity") or chain.contains("EastCoastContinuity") or is_hinter
			if wb.end.y < -0.15:
				v.visible = false
				continue
			if not is_coast_cont and wb.end.x < 10.0 and wb.position.y > 10.0:
				v.visible = false
				continue
			if not is_coast_cont and wb.position.x < 18.0 and wb.end.x < 24.0 and wb.position.y > 14.0 and not chain.contains("Temple") and not chain.contains("WestCliff"):
				v.visible = false
				continue
		if mode == "no_pier":
			v.visible = (not is_pier) and (not is_hinter)
		elif mode == "with_hinterland":
			v.visible = not is_pier
		else:
			v.visible = true

func _capture_retiro_maritime_faithful(main: Node3D, cam: Camera3D, we: WorldEnvironment, dlight: DirectionalLight3D, raw_dir: String, ref_dir: String) -> void:
	# EXP01-R2 Fase 2: Faithful South -> North perspective camera encompassing WestCoastContinuity (left),
	# SW Z1 Pier, A5 Temple, A1/A3/A4 Terraces + unbroken forested ridge, A2 Winch House,
	# EastCoastContinuity (right), and IslandHinterlandContinuity (Stormwreck Island interior behind cloister)!
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 38.0
	cam.far = 960.0
	cam.position = Vector3(84.0, 21.5, 298.0)
	cam.look_at(Vector3(84.0, 15.5, 68.0), Vector3.UP)

	root.transparent_bg = false
	await _snap(ref_dir.path_join("retiro_3d_ref_maritime.png"))

	_enter_transparent_neutral_mode(main, we, dlight)
	if we and we.environment:
		we.environment.ambient_light_color = Color("#c8dbf0")
		we.environment.ambient_light_energy = 0.78
		we.environment.tonemap_exposure = 1.07
	if dlight:
		dlight.light_color = Color("#fff3dd")
		dlight.light_energy = 1.56
		dlight.shadow_enabled = true
		dlight.shadow_opacity = 0.44
		# Front-3/4 sunlit angle from S-SW onto N-facing cliffs & hinterland mountains (never backlit!)
		dlight.rotation_degrees = Vector3(-34.0, -34.0, 0.0)
	if _fill_light:
		_fill_light.light_color = Color("#9cc0e8")
		_fill_light.light_energy = 0.42
		_fill_light.rotation_degrees = Vector3(-20.0, 48.0, 0.0)

	_filter_west_plateau_multimeshes(main)
	var visuals := _collect_visuals(main)
	var sea_holdout := _create_sea_holdout_plane(main, -0.30, 1400.0)
	sea_holdout.position = Vector3(84.0, -0.30, 40.0)

	# 1. Main Retiro cliff, temple, terraces, forest, A2 winch house, west/east volcanic flanks & interior hinterland (sea-clipped!)
	_set_retiro_maritime_visibility(main, visuals, "with_hinterland")
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_maritime_raw.png"))

	# 1b. Separated distant Stormwreck interior hinterland ridge for parallax depth layering (Fase 2.2)
	_set_retiro_maritime_visibility(main, visuals, "hinterland_only")
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_hinterland_raw.png"))

	# 2. Exact SAME camera & perspective for RicketyWoodenPier (shared-union pixel-perfect alignment!)
	_set_retiro_maritime_visibility(main, visuals, "pier_only")
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("retiro_pier_3d_raw.png"))

	# 3. Exact SAME camera & perspective for night emissive glow mask
	sea_holdout.visible = false
	var dark_mat := StandardMaterial3D.new()
	dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_set_retiro_maritime_visibility(main, visuals, "with_hinterland")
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
		[Vector3(19.2, 2.1, 112.5), 0.55],
	])
	await _snap(raw_dir.path_join("retiro_maritime_emissive_raw.png"))
	beacons.queue_free()
	sea_holdout.queue_free()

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
		we.environment.ambient_light_color = Color("#c8dcf0")
		we.environment.ambient_light_energy = 0.96
		we.environment.tonemap_exposure = 1.12
	if dlight:
		dlight.light_color = Color("#fff4e0")
		dlight.light_energy = 1.62
		dlight.shadow_enabled = true
		dlight.shadow_opacity = 0.40
		# Front-3/4 sunlight from S-SW onto the starboard hull & decks (eliminates dark backlit hull!)
		dlight.rotation_degrees = Vector3(-32.0, -32.0, 0.0)
	if _fill_light:
		_fill_light.light_color = Color("#a8cae6")
		_fill_light.light_energy = 0.56
		_fill_light.rotation_degrees = Vector3(-18.0, 44.0, 0.0)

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

	# 2e. R1.3 Approach Shoals & Partial Dragon Bone Spires (centered cluster with clean sea margins on BOTH left & right!)
	cam.fov = 32.0
	cam.position = Vector3(-40.0, 5.4, 72.0)
	cam.look_at(Vector3(-40.0, 0.8, 4.0), Vector3.UP)
	_set_pecio_visibility(main, visuals, ["DistantSkeletalSpires", "Reefs"], [], orig_mats, holdout_mat, ["VertebraeSpine", "DragonSkull"], -16.0)
	sea_holdout.visible = true
	await _snap(raw_dir.path_join("pecio_approach_bones_raw.png"))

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

	root.transparent_bg = false
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 35.0
	cam.far = 420.0
	cam.position = center + Vector3(0.0, span * 0.22, span * 1.15)
	cam.look_at(center + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	await _snap(ref_dir.path_join("camp_playa_3d_ref.png"))

	_enter_transparent_neutral_mode(main, we, dlight)
	if dlight:
		dlight.light_color = Color("#fff3dc")
		dlight.light_energy = 1.48
		dlight.rotation_degrees = Vector3(-34.0, -30.0, 0.0)
	var sea_holdout := _create_sea_holdout_plane(main, -0.05, 500.0)
	sea_holdout.position = Vector3(center.x, -0.05, center.z)
	for v in visuals:
		var ch := _node_chain(v, main)
		if v is Sprite3D or ch.contains("Ocean") or ch.contains("Water") or ch.contains("Seabed") or ch.contains("Foam") or ch.contains("Sky") or ch.contains("Rowboat") or ch.contains("Token") or ch.contains("Sign") or ch.contains("Rope") or ch.contains("Buoy") or ch.contains("Stake") or ch.contains("Exit"):
			v.visible = false
	await _snap(raw_dir.path_join("camp_playa_raw.png"))
	sea_holdout.queue_free()
