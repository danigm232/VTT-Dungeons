extends SceneTree
# Ejecución externa en cada proyecto original. No cambia la cámara guardada.
func _initialize() -> void:
	run.call_deferred()

var output: String
func snap(id: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_png(output.path_join(id + ".png")) != OK:
		quit(2)
	print("ORIGINAL ", id, " ", img.get_size())

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := args[0]
	output = args[1]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1600, 900)
	if kind == "viaje":
		var ctrl = load("res://scenes/travel_stage.tscn").instantiate()
		root.add_child(ctrl)
		current_scene = ctrl
		await process_frame
		for km in [0.01, 1.48, 1.52, 2.95, 4.48, 4.52, 6.0, 7.48, 7.52, 9.5, 10.49]:
			ctrl.setup_session({"route_id":"P1","direction":"outbound","resume_km":km,
				"clock_seconds":39600,"weather":"clear","default_auto_march":false})
			ctrl.ui_node.set_projector_clean_mode(true)
			ctrl.ui_node.set_hud_visible(false)
			ctrl.dm_panel.visible = false
			ctrl.presentation.skip_active()
			for i in 25:
				ctrl._process(0.05)
			await snap("p1-%04d" % roundi(km*100))
		quit()
		return
	var sources := {"retiro":"main", "camp":"camp_forest_pleamar","b1":"pleamar_coves"}
	var stage = load("res://scenes/" + sources[kind] + ".tscn").instantiate()
	var old_cam = stage.find_child("TacticalCamera",true,false)
	if old_cam and "persist_preferences" in old_cam:
		old_cam.persist_preferences = false
	root.add_child(stage)
	current_scene = stage
	if stage.has_method("set_env_time"):
		stage.set_env_time("day")
	for i in 6:
		await process_frame
	for n in stage.find_children("*","CanvasLayer",true,false):
		n.visible = false
	for n in stage.find_children("*","Control",true,false):
		n.visible = false
	for n in stage.find_children("*","Camera3D",true,false):
		n.set_process(false)
		n.set_physics_process(false)
	for n in stage.find_children("*Grid*","Node3D",true,false):
		n.visible = false
	var cam := Camera3D.new()
	cam.far = 600
	stage.add_child(cam)
	cam.make_current()
	var views := {
		"retiro":[[Vector3(-7,35,55),Vector3(10,21,43)],[Vector3(-20,63,3),Vector3(33,18,65)]],
		"camp":[[Vector3(9,32,31),Vector3(12,0,15)],[Vector3(4,8,24),Vector3(4,0,17)],[Vector3(18,18,21),Vector3(19,0,6)]],
		"b1":[[Vector3(31,28,5),Vector3(16,6,-13)],[Vector3(-9,27,34),Vector3(0,3,-4)]]}
	if kind == "camp":
		var bridge = stage.find_child("StreamFootbridge",true,false)
		var deck = bridge.get_node("StreamFootbridgeBody").get_child(0)
		var b: Vector3 = bridge.global_position
		var river := []
		for z in range(-8,43):
			river.append([stage.outdoor_builder._river_center_x(z),z,stage.outdoor_builder._river_half_width(z)])
		var data := {"id":"camp-forest-pleamar","bridge":[b.x,b.y,b.z],
			"deck":[deck.shape.size.x,deck.global_position.y+deck.shape.size.y*0.5,deck.shape.size.z],
			"river":river}
		var file := FileAccess.open(output.path_join("forest.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(data,"\t"))
		file.close()
		print("BRIDGE ",b," DECK ",data.deck)
	for i in views[kind].size():
		var pair = views[kind][i]
		cam.global_position = pair[0]
		cam.look_at(pair[1])
		cam.make_current()
		await snap(kind+str(i))
	if kind in ["retiro","b1"]:
		var marks := [Vector3(4.3,20.95,40.65),Vector3(9.8,21.25,42)] if kind=="retiro" else [Vector3(18,7.72,-14.2),Vector3(24.5,8.52,-18),Vector3(-11.2,0.6,1.6)]
		for mark: Vector3 in marks:
			var ray := PhysicsRayQueryParameters3D.create(mark+Vector3.UP*24,mark-Vector3.UP*5,1)
			var hit: Dictionary = stage.get_world_3d().direct_space_state.intersect_ray(ray)
			print("ANCHOR ",mark," FIRST SURFACE ",hit.get("position"), " ",hit.get("collider"))
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 17 if kind=="retiro" else 24
		cam.global_position = marks[0]+Vector3(0,50,0.2)
		cam.look_at(marks[0])
		await snap(kind+"2")
	quit()
