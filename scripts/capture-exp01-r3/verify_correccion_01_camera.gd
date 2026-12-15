extends SceneTree
## CORRECCIÓN 01 Visual & Quantitative Verification Tool
## Validates camera stability, fixed-camera pinhole depth approach, coherent Phase-2 dolly,
## and 3D-calibrated relative scales FIRST on Pecio, then on Retiro & Campamento Playa!

func _arg(prefix: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var target := _arg("--target=", "pecio") # "pecio" | "all"
	var out_dir := _arg("--out-dir=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/correccion-01/captures")
	DirAccess.make_dir_recursive_absolute(out_dir)

	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(5):
		await process_frame

	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"resume_km": 3.74 if target == "pecio" else 0.22,
		"clock_seconds": int(13.0 * 3600.0),
		"weather": "clear",
		"role": "projector",
		"projector_ready": true,
		"expedition_manual": true,
	})
	var ui = ctrl.get("ui_node")
	if ui != null:
		if ui.has_method("set_hud_visible"):
			ui.call("set_hud_visible", false)
		ui.visible = false
	for cl in ctrl.find_children("*", "CanvasLayer", true, false):
		if cl.name != "TravelFXLayer":
			(cl as CanvasLayer).visible = false
	ctrl.set_process(false)
	for _i in range(4):
		await process_frame

	var targets := ["pecio"] if target == "pecio" else ["pecio", "retiro", "camp_playa"]
	for tname in targets:
		await _verify_destination(ctrl, tname, out_dir)

	print("CORRECCION01_VERIFY_DONE target=", target)
	quit(0)

func _verify_destination(ctrl: Node, tname: String, out_dir: String) -> void:
	var nav = ctrl.get("maritime_nav")
	var env = ctrl.get("environment")
	var veh = ctrl.get("vehicle_node")
	var pres = ctrl.get("presentation")
	var cam: Camera2D = ctrl.get("main_camera")
	var prog = ctrl.get("progress")
	var ppk: float = float(ctrl.call("get_route_px_per_km"))

	var dest_id := "pecio_south"
	var km := 3.74
	var landmark_name := "CompassRoseWreckSprite"
	var landmark_parent = env.props_container
	if tname == "retiro":
		dest_id = "retiro_pier"
		km = 0.22
		landmark_name = "RetiroMaritimeSanctuary"
		landmark_parent = env.trail_backdrop_container
	elif tname == "camp_playa":
		dest_id = "camp_playa"
		km = 2.04
		landmark_name = "R1PlayaCoveLandmark"
		landmark_parent = env.trail_backdrop_container

	var lm_sp: Sprite2D = landmark_parent.get_node_or_null(landmark_name)
	print("\n=== VERIFY %s (%s @ km=%.2f) ===" % [tname.to_upper(), dest_id, km])

	# 1. Lateral stability audit (3 X positions along the offshore lane -> ZERO zoom or landmark scale drift!)
	var lat_offsets := [-0.22, 0.0, 0.18]
	var ref_zoom := -1.0
	var ref_lm_sc := -1.0
	for lo in lat_offsets:
		var lkm := clampf(km + float(lo), 0.08, 3.92)
		prog.call("jump_to_outbound_km", lkm)
		ctrl.call("_sync_actor_world_positions")
		nav.set_explicit_pose("", 0.0, 0.0)
		var lwx := clampf(lkm * ppk, 180.0, env.world_length_px - 180.0)
		pres.maritime_depth_mods = nav.compute_camera_depth_modifiers()
		pres.update_camera_for_group(cam, 1.0, ctrl.get("actor_states"), env, 1, false, true, 0.1, prog.current_segment.id, env.world_length_px, -1.0, true, 16.0)
		env.call("update_maritime_25d_projections", nav, lwx)
		if ref_zoom < 0.0:
			ref_zoom = cam.zoom.x
			ref_lm_sc = lm_sp.scale.x if lm_sp else 1.0
		print("  LATERAL km=%.2f cam_x=%.1f cam_zoom=%.4f lm_scale=%.4f lm_y=%.1f" % [lkm, cam.position.x, cam.zoom.x, lm_sp.scale.x if lm_sp else -1.0, lm_sp.position.y if lm_sp else -1.0])

	# 2. Approach sequence captures: lateral -> 45 deg -> depth 0.25 -> depth 0.50 -> depth 0.70 (still FIXED!) -> depth 0.98 (Phase 2 mooring!)
	prog.call("jump_to_outbound_km", km)
	ctrl.call("_sync_actor_world_positions")
	var anchor_wx := clampf(km * ppk, 180.0, env.world_length_px - 180.0)
	# Prime lateral camera right at the approach station
	nav.set_explicit_pose("", 0.0, 0.0)
	pres.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	pres.update_camera_for_group(cam, 1.0, ctrl.get("actor_states"), env, 1, false, true, 0.1, prog.current_segment.id, env.world_length_px, -1.0, true, 16.0)

	var steps := [
		{"slug": "01_lateral",     "deg": 0.0,  "dr": 0.00},
		{"slug": "02_turn45",      "deg": 45.0, "dr": 0.00},
		{"slug": "03_fixed_d35",   "deg": 90.0, "dr": 0.35},
		{"slug": "04_fixed_d70",   "deg": 90.0, "dr": 0.70},
		{"slug": "05_moor_d98",    "deg": 90.0, "dr": 0.98},
	]
	for st in steps:
		nav.set_explicit_pose(dest_id, float(st["deg"]), float(st["dr"]))
		pres.maritime_depth_mods = nav.compute_camera_depth_modifiers()
		# Step camera smoothly (several frames in Phase 2 so lerp settles cleanly)
		for _s in range(18):
			pres.update_camera_for_group(cam, 0.05, ctrl.get("actor_states"), env, 1, false, true, 0.1, prog.current_segment.id, env.world_length_px, -1.0, true, 16.0)
		env.call("update_maritime_25d_projections", nav, anchor_wx)
		var bproj: Dictionary = nav.compute_boat_projection(anchor_wx, 0.25)
		veh.call("update_vessel", Vector2(anchor_wx, 708.0), TravelTypes.Direction.OUTBOUND, ctrl.get("weather"), ctrl.get("clock"), ctrl.get("tide"), float(st["dr"]) > 0.0, 0.016, {}, 1.0, bproj)
		env.call("update_visuals", 0.016, cam.position, prog.current_segment, ctrl.get("clock"), ctrl.get("weather"), ctrl.get("tide"), pres, false)
		for _f in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var fname := "%s_%s.png" % [tname, String(st["slug"])]
		if img != null:
			img.save_png(out_dir.path_join(fname))
		print("  STEP %-14s phase=%-15s cam=(%.1f,%.1f) zoom=%.4f | lm_sc=%.4f lm_y=%.1f | boat=(%.1f,%.1f) keel_y=%.1f boat_sc=%.4f" % [
			String(st["slug"]),
			String(bproj.get("camera_phase", "")),
			cam.position.x, cam.position.y, cam.zoom.x,
			lm_sp.scale.x if lm_sp else -1.0, lm_sp.position.y if lm_sp else -1.0,
			veh.position.x, veh.position.y, float(bproj.get("keel_world_y", 0.0)), veh.scale.x
		])
