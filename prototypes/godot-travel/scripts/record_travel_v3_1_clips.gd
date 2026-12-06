extends SceneTree
## Records 4 real fixed-30-FPS 1600x900 gameplay clips for Travel System 2D V3.1 (--write-movie).

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var clip_id := "static_camera_wind"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clip="):
			clip_id = arg.trim_prefix("--clip=")

	var ctrl := TravelController.new()
	root.add_child(ctrl)
	await process_frame
	await process_frame

	match clip_id:
		"static_camera_wind":
			# Stationary camera & stopped heroes: Calm -> Breeze -> Strong Wind -> Storm (proving rocks stay 100% rigid!)
			ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 2.46, "clock_seconds": 13 * 3600, "weather": "clear", "default_auto_march": false})
			ctrl.progress.paused = true
			ctrl.ui_node.set_projector_clean_mode(true)
			ctrl.ui_node.set_hud_visible(true)
			for f in range(180):
				if f == 0:
					ctrl.apply_dm_command({"action": "dm_set_wind", "value": "calm"})
				elif f == 45:
					ctrl.apply_dm_command({"action": "set_weather", "value": "breeze"})
					ctrl.apply_dm_command({"action": "dm_set_wind", "value": "breeze"})
				elif f == 95:
					ctrl.apply_dm_command({"action": "dm_set_wind", "value": "strong"})
				elif f == 135:
					ctrl.apply_dm_command({"action": "set_weather", "value": "storm"})
					ctrl.apply_dm_command({"action": "dm_set_wind", "value": "storm"})
				await process_frame
		"manual_auto_mixed":
			# Mia moves manually + overtakes/depth, Mike auto-marches, Trinity pauses to inspect
			ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 5.75, "clock_seconds": 13 * 3600, "weather": "breeze", "default_auto_march": false})
			ctrl.ui_node.set_projector_clean_mode(false)
			ctrl.ui_node.set_player_controls_visible(true)
			ctrl.set_actor_auto_march("wizard", true, "", true)
			ctrl.set_actor_auto_march("rogue", false, "", true)
			for f in range(180):
				if f < 90:
					ctrl.set_actor_manual_input("cleric", Vector2(1.0, 0.35 if f < 45 else -0.35), true)
				elif f == 95:
					ctrl.interact_near("rogue", "mirador_vista")
				elif f >= 115:
					ctrl.set_actor_manual_input("rogue", Vector2(1.0, 0.5), true)
				await process_frame
		"separation_regroup_cam":
			# Group separates past 15m -> adaptive camera + offscreen indicators -> real-walk regroup!
			ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 5.80, "clock_seconds": 14 * 3600, "weather": "clear", "default_auto_march": false})
			ctrl.ui_node.set_projector_clean_mode(true)
			ctrl.apply_dm_command({"action": "dm_set_allow_wide_split", "value": true})
			for f in range(180):
				if f < 75:
					ctrl.set_actor_manual_input("cleric", Vector2(1.0, 0.0), true)
					ctrl.set_actor_manual_input("rogue", Vector2(-0.85, 0.0), true)
				elif f == 75:
					ctrl.apply_dm_command({"action": "dm_set_allow_wide_split", "value": false})
					ctrl.apply_dm_command({"action": "dm_regroup_all"})
				await process_frame
		"maritime_boat_p3":
			# Shared rowboat P3 departure from Retiro pier under coastal breeze
			ctrl.setup_session({"route_id": "P3", "direction": "outbound", "resume_km": 0.28, "clock_seconds": 16 * 3600, "weather": "breeze", "default_auto_march": true})
			ctrl.ui_node.set_projector_clean_mode(true)
			for f in range(180):
				await process_frame

	print("RECORDED_V31_CLIP=%s" % clip_id)
	quit(0)
