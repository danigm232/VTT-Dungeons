extends SceneTree
## EXP01-R3 Point 10: Continuous Real-Time Voyage Video Recording (--write-movie --fixed-fps 30)
## Sails continuously along the entire R1 coastline from Retiro del Dragon (km 0.20) ->
## intermediate cliffs/forests/coves -> Campamento Playa depression (km 2.04) ->
## northern volcanic cape & islet chain -> 90-deg progressive turn & monumental Pecio approach (km 3.74)!

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"resume_km": 0.22,
		"clock_seconds": int(13.0 * 3600.0),
		"weather": "clear",
		"role": "projector",
		"projector_ready": true,
		"expedition_manual": true,
	})
	var ui = ctrl.get("ui_node")
	if ui != null and ui.has_method("set_hud_visible"):
		ui.call("set_hud_visible", false)
	var dm = ctrl.get("dm_panel")
	if dm != null:
		dm.visible = false
	for child in ctrl.get_children():
		if child is CanvasLayer and child.name != "TravelFXLayer":
			child.visible = false
	for _i in range(4):
		await process_frame

	var prog = ctrl.get("progress")
	var nav = ctrl.get("maritime_nav")
	var veh = ctrl.get("vehicle_node")
	var env = ctrl.get("environment")
	var route = ctrl.get("route")
	var ppk: float = float(ctrl.call("get_route_px_per_km"))
	var cam: Camera2D = ctrl.get("main_camera")
	if cam != null:
		cam.position_smoothing_enabled = true

	# Phase 1: Continuous lateral sailing from km 0.22 (Retiro) -> km 3.74 (Pecio) over 270 frames (9s @ 30fps)
	var sail_frames := 270
	for f in range(sail_frames):
		var t := float(f) / float(sail_frames - 1)
		var km := lerpf(0.22, 3.74, t)
		prog.call("jump_to_outbound_km", km)
		ctrl.call("_sync_actor_world_positions")
		nav.set_explicit_pose("", 0.0, 0.0)
		var wx := clampf(km * ppk, 180.0, env.world_length_px - 180.0)
		if env != null:
			env.call("update_maritime_25d_projections", nav, wx)
		if veh != null:
			var bproj: Dictionary = nav.compute_boat_projection(wx, 0.25)
			veh.call("update_vessel", Vector2(wx, 720.0), 1, ctrl.get("weather"), ctrl.get("clock"), ctrl.get("tide"), true, 1.0 / 30.0, {}, 0.0, bproj)
		await process_frame

	# Phase 2: Smooth 90-degree progressive turn & depth approach to monumental Pecio over 90 frames (3s @ 30fps)
	var app_frames := 90
	var pecio_wx := 3.74 * ppk
	for f in range(app_frames):
		var t := float(f) / float(app_frames - 1)
		var heading := clampf(t * 2.2, 0.0, 1.0) * 90.0
		var depth_r := smoothstep(0.35, 1.0, t) * 0.94
		nav.set_explicit_pose("pecio_south", heading, depth_r)
		if env != null:
			env.call("update_maritime_25d_projections", nav, pecio_wx)
		if veh != null:
			var bproj: Dictionary = nav.compute_boat_projection(pecio_wx, 0.25)
			veh.call("update_vessel", Vector2(pecio_wx, 720.0), 1, ctrl.get("weather"), ctrl.get("clock"), ctrl.get("tide"), true, 1.0 / 30.0, {}, 0.0, bproj)
		await process_frame

	print("CONTINUOUS_VOYAGE_RECORDING_DONE frames=", sail_frames + app_frames)
	quit(0)
