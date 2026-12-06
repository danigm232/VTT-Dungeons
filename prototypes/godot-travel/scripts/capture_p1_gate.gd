extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var stage := packed.instantiate()
	root.add_child(stage)
	current_scene = stage
	for _i in range(4):
		await process_frame

	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v2/p1-gate")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var shots := [
		{"file": "p1_gate_s1_retiro.png", "dir": "outbound", "km": 0.45, "hour": 9.0, "weather": "clear"},
		{"file": "p1_gate_s2_pines_camp.png", "dir": "outbound", "km": 2.9, "hour": 16.5, "weather": "breeze"},
		{"file": "p1_gate_s3_cliffs_vista.png", "dir": "outbound", "km": 6.0, "hour": 12.5, "weather": "clear"},
		{"file": "p1_gate_s4_pleamar_stairs.png", "dir": "outbound", "km": 9.6, "hour": 19.2, "weather": "mist"},
		{"file": "p1_gate_s3_return_west.png", "dir": "return", "km": 6.0, "hour": 21.8, "weather": "rain"},
	]

	for s in shots:
		stage.call("setup_session", {
			"route_id": "P1",
			"direction": s["dir"],
			"resume_km": float(s["km"]),
			"clock_seconds": int(float(s["hour"]) * 3600.0),
			"weather": s["weather"],
		})
		var ctrl = stage
		ctrl.set("initialized", true)
		var pres = ctrl.get("presentation")
		if pres:
			pres.call("skip_active")
		var prog = ctrl.get("progress")
		if prog:
			prog.set("paused", false)
			prog.set("manual_mode", false)
		# Step camera smoothly onto target before snap
		for _f in range(18):
			ctrl._process(0.05)
			await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		var img := root.get_texture().get_image()
		img.save_png(out_dir.path_join(s["file"]))
		print("SAVED_P1_GATE=", s["file"])

	quit(0)
