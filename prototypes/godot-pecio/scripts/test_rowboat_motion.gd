extends SceneTree

const Motion = preload("res://scripts/rowboat_motion.gd")
const Model = preload("res://scripts/rowboat_model.gd")
const Facing = preload("res://sprites/sprite_facing.gd")
const HeroScene = preload("res://scenes/player_token.tscn")
const Registry = preload("res://characters/registry.gd")

var checks := 0
var failures := 0
var boat: Node3D
var camera: Camera3D
var capture_dir := ""

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func set_view(yaw: float, pitch: float) -> void:
	var distance := 9.0
	var flat_distance := cos(deg_to_rad(pitch)) * distance
	var focus := boat.global_position + Vector3.UP * 0.55
	camera.look_at_from_position(focus + Vector3(sin(deg_to_rad(yaw)) * flat_distance, sin(deg_to_rad(pitch)) * distance, cos(deg_to_rad(yaw)) * flat_distance), focus)

func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png"))
	check(result == OK, "saved native frame: " + name)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	root.size = Vector2i(1280, 720)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, -32, 0)
	light.light_energy = 1.25
	world.add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#26485c")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d0e6f4")
	environment.environment.ambient_light_energy = 0.50
	world.add_child(environment)
	var builder := ReefBuilder.new()
	builder._prebuilt = true
	world.add_child(builder)
	builder.setup_materials()
	builder.build_rowboat()
	boat = builder.get_node("Rowboat")
	boat.set_process(false)
	camera = Camera3D.new()
	camera.fov = 40.0
	world.add_child(camera)
	camera.make_current()

	var crew: Array[Node3D] = []
	for i in range(3):
		var hero := HeroScene.instantiate() as Node3D
		hero.set("token_name", ["Mía", "Mike", "Trinity"][i])
		hero.position = boat.to_global(Vector3(float(i) - 1.0, -0.46 if i == 0 else 0.66, 1.75 if i != 1 else -1.75))
		world.add_child(hero)
		hero.set("char_profile", Registry.profile(["mia", "mike", "maria"][i]))
		hero.set_physics_process(false)
		hero.set("in_water", i == 0)
		var approach := hero.global_position
		boat.call("board", hero)
		check(hero.global_position.is_equal_approx(approach), "boarding preserves start location")
		var first: Dictionary = hero.get_meta(Motion.POSE_META)
		check(first.state == ("swim" if i == 0 else "walk"), "correct initial motion")
		crew.append(hero)
	crew[0].call("set_active", true)
	boat.call("_process", 0.52)
	check(crew[0].get_meta(Motion.POSE_META).state == "open_chest", "swimmer pulls up at the gunwale")
	check(crew[1].get_meta(Motion.POSE_META).state == "jump", "dry boarding takes a step over the gunwale")
	for yaw in [-30, -15, 0, 15, 30]:
		for pitch in [5, 10, 15, 20, 25]:
			set_view(yaw, pitch)
			for hero in crew:
				Motion.present(hero, 0.0)
				check(not hero.get("active_clip_frames").is_empty(), "visible boarding pose through camera rotation")
			if pitch == 25 and yaw in [-30, 0, 30]:
				await capture("boarding-yaw-%d" % yaw)

	boat.call("_process", 0.85)
	var resting_oar: Vector3 = boat.oar_port.rotation
	Input.action_press("ui_right")
	boat.call("_process", 0.10)
	Input.action_release("ui_right")
	check(not boat.oar_port.rotation.is_equal_approx(resting_oar), "loaded oar rotates with stroke")
	check(crew[0].get_meta(Motion.POSE_META).row_strength > 0.0, "rower moves with the oars")
	check(is_zero_approx(crew[1].get_meta(Motion.POSE_META).row_strength), "passenger remains seated")
	for yaw in [-30, -15, 0, 15, 30]:
		for pitch in [5, 10, 15, 20, 25]:
			set_view(yaw, pitch)
			for slot in range(crew.size()):
				var hero := crew[slot]
				Motion.present(hero, 0.0)
				var direction := Facing.view_direction(hero, hero.get("facing_dir"))
				var clip: Dictionary = hero.call("_pick_clip_from_profile", "sit_on_prop", direction)
				check(str(clip.get("modular_definition", "")).contains("-seat-"), "authored seat pose in %s" % direction)
				check(boat.to_local(hero.global_position).is_equal_approx(Model.SEATS[slot]), "pelvis stays on the bench through camera rotation")
			if pitch == 25 and yaw in [-30, 0, 30]:
				await capture("rowing-yaw-%d" % yaw)
	for hero in crew:
		for direction in Facing.DIRECTIONS:
			var clip: Dictionary = hero.call("_pick_clip_from_profile", "row", direction)
			var frames: Array = clip.get("frames", [])
			check(str(clip.get("modular_definition", "")).ends_with("-row-" + direction), "exact rowing view: " + direction)
			check(frames.size() == 8, "eight imported frames: " + direction)
			if frames.size() != 8:
				continue
			var first: Dictionary = frames[0]
			var textures := {}
			for frame in frames:
				var texture := frame.tex as Texture2D
				textures[texture.get_instance_id()] = true
				check(frame.visual_pivot.is_equal_approx(first.visual_pivot) and frame.sole_contact.is_equal_approx(first.sole_contact), "stable registered supports")
			check(textures.size() == 8, "distinct rendered textures")
		set_view(0.0, 25.0)
		var active_pose := Motion.seated_pose(boat, Model.SEATS[0], PI, 1.0)
		hero.set_meta(Motion.POSE_META, active_pose)
		Motion.present(hero, 0.0)
		check(hero.get("current_anim") == "row" and hero.get("anim_frame_idx") == 4, "drawn stroke follows the oar clock")
		active_pose.row_phase = TAU + PI * 0.5
		Motion.present(hero, 0.0)
		check(hero.get("anim_frame_idx") == 2, "rowing phase wraps")
		active_pose.row_strength = 0.0
		Motion.present(hero, 0.0)
		check(hero.get("current_anim") == "sit_on_prop", "stopped rower returns to the seated pose")
	for hero in crew:
		boat.call("disembark", hero)
		check(not hero.get("in_boat") and not hero.has_meta(Motion.POSE_META), "disembark releases movement and pose")
	print("ROWBOAT MOTION: %d / %d checks" % [checks - failures, checks])
	if not capture_dir.is_empty():
		var result := FileAccess.open(capture_dir.path_join("native-validation.json"), FileAccess.WRITE)
		if result:
			result.store_string(JSON.stringify({
				"scope": "rowboat-sprites", "revision": Registry.data().get("rowing_revision", ""),
				"passed": failures == 0, "checks": checks, "errors": [] if failures == 0 else [failures],
			}, "\t"))
	quit(0 if failures == 0 else 1)
