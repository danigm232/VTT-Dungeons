extends SceneTree
## CORRECCIÓN 02B — BOAT WOOD, WATER, OAR, LIGHTING, SHADOWS & VFX VERIFICATION
## Renders live-stepped Forward+ close-ups and full 1280x720 scenes covering:
##  1. Harmonized clinker oak wood grain across 0, 11.25, 45, 90 deg + HD oak oar & brass lantern
##  2. Animated dual-arm Kelvin V-wake, bow-wave foam collar, directional hull contact shadow & idle ripples
##  3. Dual-oar concentric ripples, foam vortices, splash bursts, wet-blade sheen & recovery water drips
##  4. Night / Dusk+Mist / Storm+Rain lighting, calibrated bow lantern radius, volumetric halo, motes & bow spray

const TravelStageScene := preload("res://scenes/travel_stage.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _wait_render(frames: int = 3) -> void:
	for _i in range(frames):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame

func _grab_crop(cx: int, cy: int, cw: int, ch: int) -> Image:
	var full := root.get_texture().get_image()
	full.convert(Image.FORMAT_RGBA8)
	var x0 := clampi(cx - cw / 2, 0, full.get_width() - cw)
	var y0 := clampi(cy - ch / 2, 0, full.get_height() - ch)
	return full.get_region(Rect2i(x0, y0, cw, ch))

func _step_live(ctrl: Node2D, veh: TravelVehicle, cam: Camera2D, nav: MaritimePerspective25D,
		wx: float, dir_enum: int, deg: float, depth_norm: float, rowing: bool, steps: int,
		start_phase: float, dock_calm: float = 0.20, zoom_val: float = 1.45, track_cam: bool = true) -> void:
	ctrl.boat_facing = dir_enum
	nav.set_explicit_pose("pecio_south", deg, depth_norm, dir_enum)
	veh.row_phase = start_phase
	veh.row_strength = 1.0 if rowing else 0.0
	var dt := 1.0 / 60.0
	for _i in range(steps):
		var bproj := nav.compute_boat_projection(wx, ctrl.tide.water_height_norm)
		var vis_env: Dictionary = ctrl.environment.update_visuals(dt, cam.position, ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation)
		veh.update_vessel(Vector2(wx, 0.0), dir_enum, ctrl.weather, ctrl.clock, ctrl.tide, rowing, dt, vis_env, dock_calm, bproj)
		if track_cam:
			cam.position = Vector2(veh.position.x - (30.0 if deg < 25.0 else 0.0), veh.position.y + 8.0)
			cam.zoom = Vector2(zoom_val, zoom_val)
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame

func _run() -> void:
	var out_dir := "c:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/correccion-02b-vfx/captures"
	DirAccess.make_dir_recursive_absolute(out_dir)

	root.size = Vector2i(1280, 720)
	var stage := TravelStageScene.instantiate()
	root.add_child(stage)
	current_scene = stage
	await _wait_render(4)

	var ctrl := stage as Node2D
	ctrl.setup_session({
		"route_id": "R1",
		"direction": "outbound",
		"clock_seconds": 43200,
		"weather": "clear",
		"role": "projector",
		"expedition_manual": true,
	})
	if ctrl.ui_node and is_instance_valid(ctrl.ui_node):
		ctrl.ui_node.visible = false
	await _wait_render(4)
	ctrl.set_process(false)

	var veh: TravelVehicle = ctrl.vehicle_node
	var cam: Camera2D = ctrl.main_camera
	var nav: MaritimePerspective25D = ctrl.maritime_nav
	var ppk := float(ctrl.call("get_route_px_per_km"))
	var target_km := 3.74
	ctrl.progress.jump_to_outbound_km(target_km)
	for mid in ctrl.actor_states:
		var st: Dictionary = ctrl.actor_states[mid]
		st["outbound_km"] = target_km
		st["world_x"] = target_km * ppk
	var wx := target_km * ppk

	# === SHEET 1: DAYLIGHT WOOD HARMONY, KELVIN V-WAKE, DUAL OARS, IDLE RIPPLES & DRIPS (3x2) ===
	var cw1 := 540
	var ch1 := 320
	var sheet1 := Image.create(cw1 * 3, ch1 * 2, false, Image.FORMAT_RGBA8)
	ctrl.clock.set_clock(12 * 3600, 1)
	ctrl.weather.set_weather("clear", true)

	var s1_specs := [
		{"col": 0, "row": 0, "deg": 0.0,   "row_on": true,  "phase": TAU * 0.08, "steps": 24, "zoom": 1.38}, # 0 deg rowing (dip + Kelvin V-wake!)
		{"col": 1, "row": 0, "deg": 11.25, "row_on": true,  "phase": TAU * 0.12, "steps": 22, "zoom": 1.48}, # 11.25 deg clinker wood harmony
		{"col": 2, "row": 0, "deg": 45.0,  "row_on": true,  "phase": TAU * 0.10, "steps": 24, "zoom": 1.48}, # 45 deg wood + dual oars + V-wake
		{"col": 0, "row": 1, "deg": 90.0,  "row_on": true,  "phase": TAU * 0.10, "steps": 24, "zoom": 1.50}, # 90 deg receding V-wake + both oars
		{"col": 1, "row": 1, "deg": 0.0,   "row_on": false, "phase": 0.0,        "steps": 20, "zoom": 1.45}, # 0 deg parked: idle ripples + shadow + unlit lantern
		{"col": 2, "row": 1, "deg": 0.0,   "row_on": true,  "phase": TAU * 0.42, "steps": 22, "zoom": 1.65}, # 0 deg recovery: wet blade sheen + falling drips!
	]
	for sp in s1_specs:
		veh.oar_water.reset()
		await _step_live(ctrl, veh, cam, nav, wx, TravelTypes.Direction.OUTBOUND,
			float(sp["deg"]), 0.0, bool(sp["row_on"]), int(sp["steps"]), float(sp["phase"]), 0.18, float(sp["zoom"]), true)
		var crop := _grab_crop(640, 360, cw1, ch1)
		sheet1.blit_rect(crop, Rect2i(0, 0, cw1, ch1), Vector2i(int(sp["col"]) * cw1, int(sp["row"]) * ch1))
		print("S1_CELL deg=", sp["deg"], " row=", sp["row_on"], " marks=", veh.oar_water._marks.size(), " sec_marks=", veh.oar_water._secondary_marks.size(), " drips=", veh.oar_water._drips.size())
	sheet1.save_png(out_dir.path_join("sheet_01_wood_and_water_day.png"))
	print("SAVED sheet_01_wood_and_water_day.png")

	# === SHEET 2: LIGHTING, SHADOWS, LANTERN, FOG & STORM VFX (2x2) ===
	var cw2 := 640
	var ch2 := 360
	var sheet2 := Image.create(cw2 * 2, ch2 * 2, false, Image.FORMAT_RGBA8)
	var s2_specs := [
		{"col": 0, "row": 0, "hour": 22.0, "weather": "clear", "deg": 0.0,  "phase": TAU * 0.12}, # Night 0 deg (localized warm bow + glint + motes)
		{"col": 1, "row": 0, "hour": 22.0, "weather": "clear", "deg": 45.0, "phase": TAU * 0.12}, # Night 45 deg (localized bow radius vs cool stern!)
		{"col": 0, "row": 1, "hour": 19.3, "weather": "mist",  "deg": 45.0, "phase": TAU * 0.14}, # Dusk + Mist (volumetric fog halo!)
		{"col": 1, "row": 1, "hour": 15.0, "weather": "storm", "deg": 45.0, "phase": TAU * 0.10}, # Storm + Rain (wet sheen + bow spray + dual splash!)
	]
	for sp in s2_specs:
		ctrl.clock.set_clock(int(float(sp["hour"]) * 3600.0), 1)
		ctrl.weather.set_weather(String(sp["weather"]), true)
		veh.oar_water.reset()
		await _step_live(ctrl, veh, cam, nav, wx, TravelTypes.Direction.OUTBOUND,
			float(sp["deg"]), 0.0, true, 26, float(sp["phase"]), 0.05, 1.48, true)
		var crop := _grab_crop(640, 360, cw2, ch2)
		sheet2.blit_rect(crop, Rect2i(0, 0, cw2, ch2), Vector2i(int(sp["col"]) * cw2, int(sp["row"]) * ch2))
		print("S2_CELL hr=", sp["hour"], " wx=", sp["weather"], " deg=", sp["deg"], " lantern=", snappedf(veh.last_lantern_glow, 0.01), " wet_near=", snappedf(veh._near_blade_wetness, 0.01))
	sheet2.save_png(out_dir.path_join("sheet_02_lighting_night_dusk_fog_storm.png"))
	print("SAVED sheet_02_lighting_night_dusk_fog_storm.png")

	# === FULL 1280x720 TRAVEL SCENES (VERIFYING CORRECCIÓN 01 + 02 + NEW VFX TOGETHER) ===
	var full_shots := [
		{"fn": "scene_01_day_outbound_0deg_wake.png",  "hr": 12.0, "wx": "clear", "deg": 0.0,  "d": 0.0,  "dir": TravelTypes.Direction.OUTBOUND},
		{"fn": "scene_02_day_outbound_45deg_pecio.png","hr": 12.0, "wx": "clear", "deg": 45.0, "d": 0.0,  "dir": TravelTypes.Direction.OUTBOUND},
		{"fn": "scene_03_day_outbound_90deg_d60.png",  "hr": 12.0, "wx": "clear", "deg": 90.0, "d": 0.60, "dir": TravelTypes.Direction.OUTBOUND},
		{"fn": "scene_04_night_fog_45deg_pecio.png",   "hr": 21.5, "wx": "mist",  "deg": 45.0, "d": 0.0,  "dir": TravelTypes.Direction.OUTBOUND},
	]
	for sh in full_shots:
		ctrl.clock.set_clock(int(float(sh["hr"]) * 3600.0), 1)
		ctrl.weather.set_weather(String(sh["wx"]), true)
		var s_dir: int = int(sh["dir"])
		ctrl.boat_facing = s_dir
		nav.set_explicit_pose("pecio_south", float(sh["deg"]), float(sh["d"]), s_dir)
		nav.is_reversing_depth = false
		ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
		ctrl.presentation.update_camera_for_group(cam, 1.0, ctrl.actor_states, ctrl.environment, s_dir, false, true, ctrl.weather.get_wave_choppiness(), "R1.4", ctrl.environment.world_length_px, -1.0, false, ctrl.TACTICAL_PX_PER_M)
		if ctrl.environment.has_method("update_maritime_25d_projections"):
			ctrl.environment.call("update_maritime_25d_projections", nav, wx)
		veh.oar_water.reset()
		await _step_live(ctrl, veh, cam, nav, wx, s_dir, float(sh["deg"]), float(sh["d"]), true, 22, TAU * 0.12, 0.22, 1.0, false)
		var full := root.get_texture().get_image()
		full.save_png(out_dir.path_join(String(sh["fn"])))
		print("SAVED ", sh["fn"])

	print("VERIFY_CORRECCION_02B_VFX_DONE")
	quit(0)
