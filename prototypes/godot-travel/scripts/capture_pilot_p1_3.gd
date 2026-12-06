extends SceneTree
## Fase 1.3 Visual Gate: captures Pilot Scene P1.3 at 1920x1080 Forward+
## across Day, No-HUD, Arch/Lantern beat, Dawn, and Night+Storm.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b2/pilot")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var pres: TravelPresentation = ctrl.get("presentation")
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")

	var capture := func(fname: String, hide_ui: bool = false) -> void:
		if ui:
			ui.visible = not hide_ui
		if dm:
			dm.visible = false
		for _f in range(16):
			ctrl._process(0.05)
			await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		root.get_texture().get_image().save_png(out_dir.path_join(fname))
		print("PILOT_SAVED=", fname)

	var shots := [
		["pilot_P1_3_day.png",         6.0, 13.0, "clear",  false],
		["pilot_P1_3_nohud.png",       6.0, 13.0, "clear",  true],
		["pilot_P1_3_vista_arch.png",  7.0, 16.5, "breeze", true],
		["pilot_P1_3_dawn.png",        6.0, 6.2,  "clear",  false],
		["pilot_P1_3_night_storm.png", 6.0, 22.5, "storm",  false],
	]
	for s in shots:
		ctrl.call("setup_session", {
			"route_id": "P1",
			"direction": "outbound",
			"resume_km": float(s[1]),
			"clock_seconds": int(float(s[2]) * 3600.0),
			"weather": String(s[3]),
			"tide_override": "auto",
		})
		if pres:
			pres.skip_active()
		await capture.call(String(s[0]), bool(s[4]))

	print("PILOT_GATE_COMPLETE")
	quit(0)
