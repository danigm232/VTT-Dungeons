extends SceneTree

## Muestra visual de la gaviota compartida (poses estáticas) en Forward+.
## Godot --path prototypes/godot-campamentos -s res://scripts/capture_gull_showcase.gd -- --out=<carpeta>

const Model = preload("res://fauna/gull_model.gd")

func _out_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			return a.substr(6)
	return "c:/Users/User/Desktop/Dungeons/output/godot-gulls-20261210/after"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := _out_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1500, 720)
	var scene := Node3D.new()
	root.add_child(scene)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#8fb0c4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9fb4c4")
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	scene.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#6f6a5a"); gm.roughness = 0.95
	ground.material_override = gm
	scene.add_child(ground)

	var poses := [
		{"name": "perched", "pose": {}},
		{"name": "alert", "pose": {"pitch": 0.82, "neck": 1.0, "head_pitch": -0.1, "spread": 0.05}},
		{"name": "preen", "pose": {"head_yaw": 1.25, "head_pitch": 0.62, "head_roll": 0.2, "neck": 0.7, "ext_l": 0.22}},
		{"name": "call", "pose": {"pitch": 0.7, "head_pitch": -0.75, "neck": 1.0, "beak": 0.9, "puff": 0.2}},
		{"name": "glide", "pose": {"spread": 1.0, "tuck": 1.0, "pitch": 0.06, "wrist_droop": 0.32, "neck": 0.2, "tail_spread": 0.25, "roll": 0.0}, "lift": 1.2},
		{"name": "up", "pose": {"spread": 1.0, "tuck": 1.0, "flap": 0.9, "hand_flap": 0.5, "wrist_droop": 0.05, "pitch": 0.2, "neck": 0.2}, "lift": 1.2},
		{"name": "down", "pose": {"spread": 1.0, "tuck": 1.0, "flap": -0.9, "hand_flap": -0.6, "wrist_droop": 0.0, "pitch": 0.2, "neck": 0.2}, "lift": 1.2},
		{"name": "flare", "pose": {"spread": 1.0, "flap": 0.4, "hand_flap": 0.3, "pitch": 0.95, "down": 1.0, "aoa": -0.55, "tail_spread": 1.0, "tail_pitch": -0.35, "neck": 0.8, "beak": 0.3}, "lift": 0.5},
	]
	var birds: Array = []
	for i in range(poses.size()):
		var g := Model.create({"name": "G_%s" % poses[i]["name"]})
		g.position = Vector3(0.0, float(poses[i].get("lift", 0.0)), (float(i) - 3.5) * 1.55)
		scene.add_child(g)
		Model.set_pose(g, poses[i]["pose"])
		birds.append(g)

	var cam := Camera3D.new()
	cam.fov = 34.0
	scene.add_child(cam)
	cam.current = true

	var shots := [
		{"name": "gull-side.png", "pos": Vector3(7.5, 1.2, 0.0), "look": Vector3(0.0, 0.7, 0.0)},
		{"name": "gull-top.png", "pos": Vector3(2.2, 9.5, 0.1), "look": Vector3(0.0, 1.0, 0.0)},
		{"name": "gull-front34.png", "pos": Vector3(5.0, 1.8, 7.0), "look": Vector3(0.0, 0.6, 0.6)},
	]
	for s in shots:
		cam.position = s["pos"]
		cam.look_at(s["look"], Vector3.UP)
		for _f in range(4):
			await process_frame
		var img := root.get_texture().get_image()
		print("SHOT=", s["name"], " ERR=", img.save_png(out_dir.path_join(str(s["name"]))))
	# Primer plano de una gaviota posada
	var gp: Node3D = birds[0]
	cam.fov = 30.0
	cam.position = gp.position + Vector3(1.55, 0.55, 1.25)
	cam.look_at(gp.position + Vector3(0.0, 0.34, 0.0), Vector3.UP)
	for _f in range(4):
		await process_frame
	var close := root.get_texture().get_image()
	print("SHOT=gull-closeup.png ERR=", close.save_png(out_dir.path_join("gull-closeup.png")))
	quit(0)
