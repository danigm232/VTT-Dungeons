extends SceneTree

const Registry = preload("res://characters/registry.gd")
const Facing = preload("res://sprites/sprite_facing.gd")
const Stage = preload("res://characters/review_stage.gd")
const SCOPE := "pecio-monstruos-repertorio"
const ACTIONS := {"sw-ghoul": ["claw", "bite", "run", "stealth", "turn", "hit", "fall", "crawl", "idle"], "harpy": ["song", "fly"]}

var checks := 0
var errors: Array[String] = []
var destination := ""
var camera: Camera3D

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		printerr("FAIL: ", message)

func _run() -> void:
	var legacy := "--legacy-sprites" in OS.get_cmdline_user_args()
	var profiles_only := "--workshop" in OS.get_cmdline_user_args()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			destination = argument.trim_prefix("--capture=")
	var scope_path := "res://characters/scopes/" + SCOPE + ".candidate.json"
	if not FileAccess.file_exists(scope_path):
		_expect(false, "catalogue installed")
		_finish("", legacy)
		return
	var candidate: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(scope_path))
	if profiles_only:
		Registry.inspect_candidate()
		_check_workshop(candidate.animations)
		_finish(candidate.revision, false)
		return
	_expect(Registry.data().get("pecio_monster_repertoire_revision") == candidate.revision, "catalogue revision")
	if legacy:
		for id in candidate.animations:
			Registry.data().animations.erase(id)
		for direction in Facing.DIRECTIONS:
			Registry.data().animations.erase("sw-harpy-land-" + direction)

	root.size = Vector2i(1280, 720)
	var scene: Node3D = load("res://scenes/main.tscn").instantiate()
	camera = scene.get_node("TacticalCamera")
	camera.set("persist_preferences", false)
	root.add_child(scene)
	current_scene = scene
	for tick in range(10):
		await process_frame
	var ui: Node = scene.vtt_ui
	ui.clock_running = false
	ui.clock_seconds = 43200
	ui.audio_muted = true
	ui.set_role("dm")
	camera.set_process(false)
	camera.set_physics_process(false)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.8
	var ghoul: Node3D = ui.combat_controller.token("ghoul_c8")
	var cofa: Node3D = ui.combat_controller.token("harpy")
	var ballista: Node3D = ui.combat_controller.token("harpy_c2_lvl2")
	_expect(is_instance_valid(ghoul) and is_instance_valid(cofa) and is_instance_valid(ballista) and cofa != ballista, "three campaign actors")
	if not errors.is_empty():
		_finish(candidate.revision, legacy)
		return
	for body in ui.tokens_by_node.values():
		body.set_physics_process(false)
	if not legacy:
		_expect(is_same(cofa.char_profile, ballista.char_profile), "harpies share the installed profile")
		for animation: Dictionary in candidate.animations.values():
			var actors := [cofa, ballista] if animation.character == "harpy" else [ghoul]
			for actor: Node3D in actors:
				_check_direction(actor, animation)
		for actor: Node3D in [cofa, ballista]:
			_check_takeoff(actor)
			_check_locomotion(actor)
		_check_direction_coverage(ghoul, "sw-ghoul")
		_check_direction_coverage(cofa, "harpy")
		_check_direction_coverage(ballista, "harpy")

	if not destination.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(destination)
		ui.ui_root.hide()
		var roof: Node = scene.find_child("RoofCutout", true, false)
		roof.set_interior_mode("lower_c8_bilge", true)
		ghoul.show()
		for action in ACTIONS["sw-ghoul"]:
			for direction in Facing.DIRECTIONS:
				if candidate.animations.has("sw-ghoul-%s-%s" % [action, direction]):
					_pose(ghoul, action, direction, 4)
					await _capture("gul-%s-%s" % [action, direction])
		ui._apply_harpy_world_presence(true, false)
		scene.canon_ctrl.apply_party_level(2, false)
		ballista.set_meta("npc_reinforcement_visible", true)
		roof.set_interior_mode("exterior", true)
		await create_timer(1.7).timeout
		_expect(cofa.is_visible_in_tree() and ballista.is_visible_in_tree(), "both harpies visible in DM capture")
		for entry in [[cofa, "cofa"], [ballista, "c2"]]:
			var actor: Node3D = entry[0]
			for action in ["song", "takeoff", "fly"]:
				for direction in Facing.DIRECTIONS:
					if action == "takeoff" or candidate.animations.has("sw-harpy-%s-%s" % [action, direction]):
						_pose(actor, action, direction, 6 if action == "takeoff" else 4)
						await _capture("%s-%s-%s" % [entry[1], action, direction])
	_finish(candidate.revision, legacy)

func _check_direction(actor: Node3D, animation: Dictionary) -> void:
	var label := "%s %s" % [actor.name, animation.id]
	var clip: Dictionary = actor._pick_clip_from_profile(animation.action, animation.direction)
	_expect(clip.get("modular_definition") == animation.id, label)
	_expect(_distinct(clip) == 8 and not clip.get("flip_h", false), "eight distinct unmirrored poses " + label)
	if _distinct(clip) != 8:
		return
	_pose(actor, animation.action, animation.direction, 4)
	_expect(actor.facing_dir == "s" and actor.sprite.texture == clip.frames[4].tex, "camera pose " + label)

func _check_direction_coverage(actor: Node3D, character: String) -> void:
	for action in ACTIONS[character]:
		for direction in Facing.DIRECTIONS:
			var clip: Dictionary = actor._pick_clip_from_profile(action, direction)
			_expect(not clip.get("frames", []).is_empty(), "%s %s %s usable" % [actor.name, action, direction])

func _check_takeoff(actor: Node3D) -> void:
	var original_position := actor.global_position
	for direction in Facing.DIRECTIONS:
		var departure: Dictionary = actor._pick_clip_from_profile("takeoff", direction)
		var landing: Dictionary = actor._pick_clip_from_profile("land", direction)
		var label := "%s %s" % [actor.name, direction]
		_expect(departure.get("modular_definition") == "sw-harpy-takeoff-from-land-" + direction, "takeoff exact view " + label)
		if _distinct(departure) != 8 or _distinct(landing) != 8:
			_expect(false, "takeoff or landing incomplete " + label)
			continue
		var shared := true
		for i in range(8):
			shared = shared and departure.frames[i].tex == landing.frames[7 - i].tex
		_expect(shared and not departure.loop and departure.events.is_empty(), "reuses eight textures without replaying landing events " + label)
		_pose(actor, "takeoff", direction, 0)
		_expect(is_zero_approx(actor.harpy_arrival_lift("takeoff")), "starts at the perch " + label)
		_pose(actor, "takeoff", direction, 7)
		_expect(is_equal_approx(actor.harpy_arrival_lift("takeoff"), actor.harpy_arrival_lift("fly")), "continuous lift into fly " + label)
		_expect(actor.global_position.is_equal_approx(original_position), "visual offset only " + label)

func _check_locomotion(actor: Node3D) -> void:
	_pose(actor, "idle", "s", 0)
	actor._process_pose_visuals(0.0, Vector2.UP, "run")
	_expect(actor.current_anim == "takeoff", "sprint begins with takeoff " + str(actor.name))
	actor._process_pose_visuals(0.0, Vector2.ZERO, "idle")
	_expect(actor.current_anim == "takeoff", "early stop completes takeoff " + str(actor.name))
	actor.anim_frame_idx = 7
	actor._process_pose_visuals(0.0, Vector2.UP, "run")
	_expect(actor.current_anim == "fly", "takeoff enters flight " + str(actor.name))
	actor._process_pose_visuals(0.0, Vector2.ZERO, "idle")
	_expect(actor.current_anim == "land", "flight enters landing " + str(actor.name))
	actor.anim_frame_idx = 7
	actor._process_pose_visuals(0.0, Vector2.ZERO, "idle")
	_expect(actor.current_anim == "idle", "landing returns to idle " + str(actor.name))

func _check_workshop(animations: Dictionary) -> void:
	var stage := Stage.create(root, true)
	var actors := {"sw-ghoul": Stage.actor(stage.world, "sw-ghoul"), "harpy": Stage.actor(stage.world, "harpy")}
	for animation: Dictionary in animations.values():
		var body: Node3D = actors[animation.character]
		var textures := {}
		for phase in range(8):
			Stage.pose(body, animation.action, animation.direction, phase)
			var tex := (body.get("sprite") as Sprite3D).texture
			var validated := tex != null and tex.get_image().get_used_rect().has_area()
			_expect(validated, "%s phase %d appears in workshop" % [animation.id, phase + 1])
			if validated:
				textures[tex.get_instance_id()] = true
		_expect(textures.size() == 8, "eight distinct workshop poses for " + animation.id)
	stage.world.free()



func _distinct(clip: Dictionary) -> int:
	var textures := {}
	for frame: Dictionary in clip.get("frames", []):
		textures[frame.tex.get_instance_id()] = true
	return textures.size()

func _orbit(actor: Node3D, direction: String) -> void:
	var yaw := (Facing.DIRECTIONS.find(direction) - Facing.DIRECTIONS.find("s")) * PI / 4.0
	var target := actor.global_position + Vector3.UP * 0.9
	camera.global_position = target + Vector3(0, 2.45, 5.2).rotated(Vector3.UP, yaw)
	camera.look_at(target)

func _pose(actor: Node3D, action: String, direction: String, frame: int) -> void:
	actor.facing_dir = "s"
	_orbit(actor, direction)
	_expect(Facing.view_direction(actor, "s") == direction, "encuadre " + direction)
	actor._resolve_and_apply_clip(action, "s", true)
	actor.anim_frame_idx = clampi(frame, 0, maxi(0, actor.active_clip_frames.size() - 1))
	actor.anim_timer = 0.0
	actor.update_sprite_frame()
	actor._apply_procedural_motion(0.0, Vector2.ZERO, action)

func _capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_expect(image != null and image.save_png(destination.path_join(name + ".png")) == OK, "captura " + name)

func _finish(revision: String, legacy: bool) -> void:
	var result := {"scope": SCOPE, "revision": revision, "checks": checks, "errors": errors, "passed": errors.is_empty(), "legacy": legacy}
	if not destination.is_empty():
		var file := FileAccess.open(destination.path_join("native-validation.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(result) + "\n")
	print("PECIO_MONSTER_REPERTOIRE ", JSON.stringify(result))
	quit(0 if errors.is_empty() else 1)
