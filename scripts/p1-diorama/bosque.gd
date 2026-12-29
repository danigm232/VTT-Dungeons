extends SceneTree
# Comparación determinista en la escena jugable, sin conectarse a la mesa.
var folder: String

func _initialize() -> void:
	run.call_deferred()

func snap(id: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	print(id, " ", pic.get_size())
	if pic.save_png(folder.path_join(id+".png")) != OK:
		quit(2)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	if "sample" not in args:
		var ctrl = load("res://scenes/travel_stage.tscn").instantiate()
		root.add_child(ctrl)
		current_scene = ctrl
		await process_frame
		var entries := [[0.3],[1.2],[1.95],[2.95],[4.15],[4.65],[5.15],[6.0],[8.65],[10.45],[2.2,"return"],[1.9,"night"],[0.4,"walk"],[2.2,"walk"]]
		if "hd" in args:
			entries = [[0.3],[1.2],[1.95],[2.95],[4.15],[4.65],[1.9,"night"],[2.2,"walk"]]
		for entry in entries:
			var km: float = entry[0]
			var mode: String = entry[1] if entry.size()>1 else "day"
			ctrl.setup_session({"route_id":"P1","direction":"return" if mode=="return" else "outbound","resume_km":km,
				"clock_seconds":79200 if mode=="night" else 39600,"weather":"clear","default_auto_march":mode=="walk"})
			ctrl.ui_node.set_projector_clean_mode(true)
			ctrl.ui_node.set_hud_visible(false)
			ctrl.dm_panel.visible = false
			ctrl.presentation.skip_active()
			for i in 25:
				ctrl._process(0.05)
			print("CAM ",ctrl.main_camera.position," ",ctrl.main_camera.zoom," ",ctrl.progress.outbound_km)
			await snap("%s-%04d" % [mode,roundi(km*100)])
		ctrl.queue_free()
		await process_frame
	var stage = load("res://scenes/p1_diorama.tscn").instantiate()
	stage.scripted = true
	root.add_child(stage)
	current_scene = stage
	stage.ui.visible = false
	var views := [Vector2(2,0),Vector2(13,3),Vector2(29,-13),Vector2(53,-3),Vector2(76,0),Vector2(91,-9),
		stage.surface.from_local(stage.surface.bridge),Vector2(121.6,0),Vector2(145,-9),Vector2(171,4),Vector2(190,-4)]
	if "sample" in args:
		views = [views[0],views[4],views[6],views[7],views[9]]
	if "hd" not in args:
		views = [Vector2(2,0),Vector2(76,0),Vector2(121.6,0),Vector2(190,-4),Vector2(263,0),stage.surface.point(stage.JUMPS.back())]
	for p in views:
		stage.spawn(p)
		print("CAM_D ",stage.camera.position," ",stage.camera.zoom," ",stage.points)
		await snap("diorama-%03d"%roundi(p.x))
	if "hd" in args:
		stage.spawn(Vector2(76,0))
		await snap("idle-a")
		for i in 45: await process_frame
		await snap("idle-b")
		for i in 32:
			stage.tick([Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO],1./30.)
			await process_frame
		print("CAM_D ",stage.camera.position," ",stage.camera.zoom," ",stage.points)
		await snap("marcha")
	quit()
