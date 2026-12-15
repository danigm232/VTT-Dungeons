extends SceneTree
## CORRECCIÓN 02: Visual & Quantitative Verification Script for Progressive 0->90 Rowboat Turn,
## Crew Seat Invariance, Dual-Hand Oar Sync, Hull/Crew/Oar Occlusions, Bow Lantern Mounting,
## and Bidirectional Arrival/Departure Maneuvers (OUTBOUND & RETURN).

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

func _run() -> void:
	var out_dir := "c:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/correccion-02/captures"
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
		"clock_seconds": 43200, # 12:00 daylight clear
		"weather": "clear",
		"role": "projector",
		"expedition_manual": true,
	})
	# Hide HUD cleanly for unobstructed inspection
	if ctrl.ui_node and is_instance_valid(ctrl.ui_node):
		ctrl.ui_node.visible = false
	await _wait_render(4)
	# Pause live _process so our controlled test poses & rowing phases stay exact during capture
	ctrl.set_process(false)

	var veh: TravelVehicle = ctrl.vehicle_node
	var cam: Camera2D = ctrl.main_camera
	var nav: MaritimePerspective25D = ctrl.maritime_nav
	var angles := [0.0, 11.25, 22.5, 33.75, 45.0, 56.25, 67.5, 78.75, 90.0]

	# Place boat cleanly in front of Pecio at 3.74 km
	var ppk := float(ctrl.call("get_route_px_per_km"))
	var target_km := 3.74
	ctrl.progress.jump_to_outbound_km(target_km)
	for mid in ctrl.actor_states:
		var st: Dictionary = ctrl.actor_states[mid]
		st["outbound_km"] = target_km
		st["world_x"] = target_km * ppk
	var wx := target_km * ppk

	# 1) Build 3x3 close-up contact sheet for ALL 9 angles in OUTBOUND (rowing mid-stroke) and RETURN (rowing mid-stroke)
	var cell_w := 420
	var cell_h := 280
	for dir_spec in [
		{"name": "outbound", "dir": TravelTypes.Direction.OUTBOUND},
		{"name": "return",   "dir": TravelTypes.Direction.RETURN},
	]:
		var sheet := Image.create(cell_w * 3, cell_h * 3, false, Image.FORMAT_RGBA8)
		var dir_enum: int = int(dir_spec["dir"])
		var dir_name: String = String(dir_spec["name"])
		for ai in range(angles.size()):
			var deg: float = float(angles[ai])
			ctrl.boat_facing = dir_enum
			nav.set_explicit_pose("pecio_south", deg, 0.0, dir_enum)
			var bproj := nav.compute_boat_projection(wx, ctrl.tide.water_height_norm)
			var vis_env: Dictionary = ctrl.environment.update_visuals(0.016, cam.position, ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation)
			# Set mid-stroke rowing frame (phase ~ 0.30 * TAU = strong pull!)
			veh.row_phase = TAU * 0.30
			veh.row_strength = 1.0
			veh.update_vessel(Vector2(wx, 0.0), dir_enum, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.0, vis_env, 0.25, bproj)
			cam.position = Vector2(veh.position.x, veh.position.y - 20.0)
			cam.zoom = Vector2(1.45, 1.45)
			await _wait_render(2)

			var crop := _grab_crop(640, 380, cell_w, cell_h)
			var col_i := ai % 3
			var row_i := ai / 3
			sheet.blit_rect(crop, Rect2i(0, 0, cell_w, cell_h), Vector2i(col_i * cell_w, row_i * cell_h))

			# Log quantitative invariants
			var z_crew := []
			var anims := []
			for e in veh.seated_nodes:
				var s: AnimatedSprite2D = e["sprite"]
				z_crew.append(s.z_index)
				anims.append("%s:%s(f%d)" % [e["id"], s.animation, s.frame])
			print("C02_ANGLE dir=%s deg=%.2f slug=%s hull_front_z=%d lan_z=%d draw_post=%s crew_z=%s anims=%s" % [
				dir_name, deg, veh._active_angle_slug, veh.hull_front.z_index, veh.bow_lantern.z_index,
				str(veh.bow_lantern._draw_post), str(z_crew), str(anims)
			])
		var spath := out_dir.path_join("sheet_9angles_%s_row.png" % dir_name)
		sheet.save_png(spath)
		print("SAVED ", spath)

	# 2) Parked / stopped mid-turn + night lantern glow check (0, 45, 90 deg at dusk/night, stopped & rowing)
	var sheet_states := Image.create(cell_w * 3, cell_h * 2, false, Image.FORMAT_RGBA8)
	ctrl.clock.set_clock(21 * 3600 + 30 * 60, 1) # Night so lantern flame + PointLight2D + water glint shine!
	for idx in range(3):
		var deg: float = [0.0, 45.0, 90.0][idx]
		# Row 0: Stopped mid-turn (parked seat_* pose, no floating oars, lit bow lantern!)
		nav.set_explicit_pose("pecio_south", deg, 0.0, TravelTypes.Direction.OUTBOUND)
		var bproj := nav.compute_boat_projection(wx, ctrl.tide.water_height_norm)
		var vis_env: Dictionary = ctrl.environment.update_visuals(0.016, cam.position, ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation)
		veh.row_strength = 0.0
		veh.update_vessel(Vector2(wx, 0.0), TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, false, 0.0, vis_env, 0.35, bproj)
		cam.position = Vector2(veh.position.x, veh.position.y - 20.0)
		cam.zoom = Vector2(1.45, 1.45)
		await _wait_render(2)
		sheet_states.blit_rect(_grab_crop(640, 380, cell_w, cell_h), Rect2i(0, 0, cell_w, cell_h), Vector2i(idx * cell_w, 0))

		# Row 1: Night rowing at same angles (lantern lit + dual hands rowing!)
		veh.row_phase = TAU * 0.28
		veh.row_strength = 1.0
		veh.update_vessel(Vector2(wx, 0.0), TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.0, vis_env, 0.35, bproj)
		await _wait_render(2)
		sheet_states.blit_rect(_grab_crop(640, 380, cell_w, cell_h), Rect2i(0, 0, cell_w, cell_h), Vector2i(idx * cell_w, cell_h))
	sheet_states.save_png(out_dir.path_join("sheet_night_stopped_vs_rowing.png"))
	print("SAVED ", out_dir.path_join("sheet_night_stopped_vs_rowing.png"))

	# 3) Full-scene 1280x720 views of Pecio arrival & bidirectional departure (with real Corrección 01 camera!)
	ctrl.clock.set_clock(12 * 3600, 1)
	for shot in [
		{"fn": "scene_01_outbound_turn45.png", "deg": 45.0, "d": 0.0,  "dir": TravelTypes.Direction.OUTBOUND, "rev": false},
		{"fn": "scene_02_outbound_depth65.png","deg": 90.0, "d": 0.65, "dir": TravelTypes.Direction.OUTBOUND, "rev": false},
		{"fn": "scene_03_return_turn45.png",   "deg": 45.0, "d": 0.0,  "dir": TravelTypes.Direction.RETURN,   "rev": false},
		{"fn": "scene_04_depart_reverse_to_return45.png", "deg": 45.0, "d": 0.0, "dir": TravelTypes.Direction.RETURN, "rev": true},
	]:
		var s_dir: int = int(shot["dir"])
		ctrl.boat_facing = s_dir
		nav.set_explicit_pose("pecio_south", float(shot["deg"]), float(shot["d"]), s_dir)
		nav.is_reversing_depth = bool(shot["rev"])
		ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
		ctrl.presentation.update_camera_for_group(cam, 1.0, ctrl.actor_states, ctrl.environment, s_dir, false, true, ctrl.weather.get_wave_choppiness(), "R1.4", ctrl.environment.world_length_px, -1.0, false, ctrl.TACTICAL_PX_PER_M)
		if ctrl.environment.has_method("update_maritime_25d_projections"):
			ctrl.environment.call("update_maritime_25d_projections", nav, wx)
		var vis_env: Dictionary = ctrl.environment.update_visuals(0.016, cam.position, ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation)
		var bproj := nav.compute_boat_projection(wx, ctrl.tide.water_height_norm)
		veh.row_phase = TAU * 0.25
		veh.row_strength = 1.0
		veh.update_vessel(Vector2(wx, 0.0), s_dir, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.0, vis_env, 0.25, bproj)
		await _wait_render(3)
		var full := root.get_texture().get_image()
		full.save_png(out_dir.path_join(String(shot["fn"])))
		print("SAVED ", out_dir.path_join(String(shot["fn"])))

	print("VERIFY_CORRECCION_02_DONE")
	quit(0)
