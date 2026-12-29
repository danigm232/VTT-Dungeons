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
	if "diorama" not in args:
		var ctrl = load("res://scenes/travel_stage.tscn").instantiate()
		root.add_child(ctrl)
		current_scene = ctrl
		await process_frame
		for entry in [["P1", 9.02],["P1",9.6],["P1",10.04],["P1",10.45],["P1",10.45,"night"],["P1",10.35,"return"],["P2",10.42],["P3",7.36]]:
			if "barca" in args and entry[0] != "P3":
				continue
			var km: float = entry[1]
			var mode: String = entry[2] if entry.size()>2 else "day"
			ctrl.setup_session({"route_id":entry[0],"direction":"return" if mode=="return" else "outbound","resume_km":km,
				"clock_seconds":79200 if mode=="night" else 39600,"weather":"clear","default_auto_march":false})
			ctrl.ui_node.set_projector_clean_mode(true)
			ctrl.ui_node.set_hud_visible(false)
			ctrl.dm_panel.visible = false
			ctrl.presentation.skip_active()
			for i in 25:
				ctrl._process(0.05)
			print("CAM ",ctrl.main_camera.position," ",ctrl.main_camera.zoom," ",ctrl.progress.outbound_km)
			await snap("%s-%s-%04d" % [entry[0],mode,roundi(km*100)])
		ctrl.queue_free()
		await process_frame
	if "barca" in args:
		quit()
		return
	var stage = load("res://scenes/p1_diorama.tscn").instantiate()
	stage.scripted = true
	root.add_child(stage)
	current_scene = stage
	stage.ui.visible = false
	for p in [Vector2(394,0), Vector2(405,-1.7), Vector2(414.5333,-3.211),Vector2(420,0)]:
		stage.spawn(p)
		print("CAM_D ",stage.camera.position," ",stage.camera.zoom," ",stage.points)
		await snap("diorama-%03d"%roundi(p.x))
	stage.zoom_factor = 0.64
	stage.refresh(0,true)
	await snap("panorama")
	quit()
