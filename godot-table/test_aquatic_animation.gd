extends SceneTree
## Run from the assembled project with --table-test --table-local-only.

const DIRECTIONS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const HEROES := ["mia", "mike", "maria"]
const WATER_POSITIONS := {
	"retiro": Vector3(16.0, -0.45, 130.0),
	"camp-playa": Vector3(9.0, -0.63, 35.0),
	"pecio": Vector3(32.5, -3.55, 12.0),
}

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)

func _enter_map(table: Node, map_id: String) -> bool:
	if table.scene_id != map_id and not table.switch_map(map_id):
		return false
	var deadline := Time.get_ticks_msec() + 190000
	while Time.get_ticks_msec() < deadline:
		if table.scene_id == map_id and is_instance_valid(table.ui) and is_instance_valid(table.ui.combat_controller):
			return true
		await process_frame
	return false

func _run() -> void:
	var table := root.get_node_or_null("StormwreckTable")
	if table == null:
		printerr("Run the test in the assembled Godot table project.")
		quit(1)
		return
	for map_id: String in WATER_POSITIONS:
		var ready := await _enter_map(table, map_id)
		check(ready, "load " + map_id)
		if not ready:
			break
		var before := failures
		_check_map(table, map_id)
		print("%s: %d failures" % [map_id, failures - before])
	print("Aquatic animation: %d passed, %d failed" % [checks - failures, failures])
	quit(0 if failures == 0 else 1)

func _check_map(table: Node, map_id: String) -> void:
	var camera := root.get_camera_3d()
	check(camera != null, map_id + " active camera")
	if camera == null:
		return
	var original_rotation := camera.global_rotation
	for hero_index in range(HEROES.size()):
		var id: String = HEROES[hero_index]
		var body = table.ui.combat_controller.token(id)
		check(is_instance_valid(body), "%s actor %s" % [map_id, id])
		if not is_instance_valid(body):
			continue
		body.action_lock_timer = 0.0
		body.is_sitting = false
		var water_position: Vector3 = WATER_POSITIONS[map_id] + Vector3.RIGHT * hero_index * 1.5
		if map_id == "pecio" and body.in_boat:
			body.exit_boat(water_position)
		else:
			body.global_position = water_position
		for i in range(12):
			body._physics_process(0.05)
		_check_cycle(body, camera, map_id, id, "swim")
		check(body.toggle_dive(), "%s %s can dive from the surface" % [map_id, id])
		for i in range(60):
			body._physics_process(0.05)
		_check_cycle(body, camera, map_id, id, "dive")
		check(body.toggle_dive(), "%s %s can resurface" % [map_id, id])
		for i in range(60):
			body._physics_process(0.05)
		check(body.current_anim == "swim", "%s %s resumes swimming" % [map_id, id])
		camera.global_rotation = original_rotation

func _check_cycle(body: Node, camera: Camera3D, map_id: String, id: String, action: String) -> void:
	var label := "%s %s %s" % [map_id, id, action]
	check(body.get("current_anim") == action, label + " entered through water physics")
	if body.get("current_anim") != action:
		return
	var first_frames := {}
	for index in range(DIRECTIONS.size()):
		var direction: String = DIRECTIONS[index]
		camera.global_rotation = Vector3(deg_to_rad(-42.0), index * PI / 4.0, 0.0)
		if body.has_method("face_world_direction"):
			body.call("face_world_direction", Vector3.RIGHT)
		else:
			body.set("facing_dir", "e")
		var phase := int(body.get("anim_frame_idx"))
		body.call("_process_pose_visuals", 0.0, Vector2.ZERO, action)
		var clip: Dictionary = body.call("_pick_clip_from_profile", action, direction)
		var frames: Array = clip.get("frames", [])
		var expected_id := "sw-%s-%s-%s" % [id, action, direction]
		var sprite := body.get("sprite") as Sprite3D
		var exact: bool = clip.get("modular_definition", "") == expected_id and frames.size() == 8
		check(exact and sprite.texture == frames[phase].tex and not sprite.flip_h, "%s plays %s" % [label, direction])
		check(body.get("anim_frame_idx") == phase and body.get("facing_dir") == "e", "%s preserves phase and world heading facing %s" % [label, direction])
		if exact:
			first_frames[frames.front().tex] = true
			body.call("_process_pose_visuals", 1.0 / float(clip.fps) + 0.001, Vector2.ZERO, action)
			var next_frame := (phase + 1) % frames.size()
			check(body.get("anim_frame_idx") == next_frame and sprite.texture == frames[next_frame].tex, "%s animates %s" % [label, direction])
	check(first_frames.size() == DIRECTIONS.size(), label + " uses eight distinct views")
