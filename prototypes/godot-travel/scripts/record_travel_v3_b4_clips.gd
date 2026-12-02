extends SceneTree
## Fixed-30-FPS Short Gameplay Video Recorder for Travel System 2D V3 — Bloque 4/4 V2.
## Intended to be invoked with Godot `--write-movie <out.avi> --fixed-fps 30 --resolution 1280x720`.
## Clips (`--clip=...`):
##   1) retiro_departure   — P1.1 real 3D->2D Retiro departure walking onto coastal trail (day)
##   2) pecio_approach     — R1.3 -> R1.4 boat approach through Clyssavar dragon bones to full Compass Rose (clear)
##   3) pleamar_tide_b1    — P2.4 tidal basalt walkway submerging dynamically from low -> high tide beside Pleamar B1
##   4) hotsprings_night   — P2.3 Aguas Termales crescent lagoon + P1.1 Retiro night homecoming with warm emissives

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var clip := "retiro_departure"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clip="):
			clip = arg.trim_prefix("--clip=")
	root.size = Vector2i(1280, 720)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(3):
		await process_frame

	var ui: TravelUI = ctrl.get("ui_node")
	if ui:
		ui.set_projector_clean_mode(true)
		ui.set_hud_visible(true)
		ui.set_details_expanded(false)

	match clip:
		"retiro_departure":
			ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 0.12, "clock_seconds": 9 * 3600, "weather": "breeze"})
			if ctrl.get("presentation"): ctrl.get("presentation").skip_active()
			ctrl.call("apply_dm_command", {"action": "set_speed", "value": 3.0})
			for _f in range(180):
				await process_frame
		"pecio_approach":
			ctrl.call("setup_session", {"route_id": "R1", "direction": "outbound", "resume_km": 2.45, "clock_seconds": 13 * 3600, "weather": "clear"})
			if ctrl.get("presentation"): ctrl.get("presentation").skip_active()
			ctrl.call("apply_dm_command", {"action": "set_speed", "value": 4.0})
			for _f in range(210):
				await process_frame
		"pleamar_tide_b1":
			ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "resume_km": 9.35, "clock_seconds": 13 * 3600, "weather": "breeze", "tide_override": "low"})
			if ctrl.get("presentation"): ctrl.get("presentation").skip_active()
			ctrl.call("apply_dm_command", {"action": "set_speed", "value": 1.2})
			var tide: TravelTide = ctrl.get("tide")
			for f in range(180):
				if tide:
					tide.set_manual_override("auto")
					var t_norm := clampf(float(f) / 160.0, 0.0, 1.0)
					var clk: TravelClock = ctrl.get("clock")
					if clk:
						clk.set_clock(int((12.0 + t_norm * 6.0) * 3600.0), 1)
				await process_frame
		"hotsprings_night":
			ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "resume_km": 5.85, "clock_seconds": 15 * 3600, "weather": "clear"})
			if ctrl.get("presentation"): ctrl.get("presentation").skip_active()
			ctrl.call("apply_dm_command", {"action": "set_speed", "value": 2.5})
			for _f in range(110):
				await process_frame
			# Second half: Retiro del Dragón night homecoming with glowing windows & campfire!
			ctrl.call("setup_session", {"route_id": "P1", "direction": "return", "resume_km": 0.95, "clock_seconds": 22 * 3600 + 1800, "weather": "clear"})
			if ctrl.get("presentation"): ctrl.get("presentation").skip_active()
			ctrl.call("apply_dm_command", {"action": "set_speed", "value": 3.0})
			for _f in range(110):
				await process_frame

	print("RECORDED_B4_CLIP=", clip)
	quit(0)
