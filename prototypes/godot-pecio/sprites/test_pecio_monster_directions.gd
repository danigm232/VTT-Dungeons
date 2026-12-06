extends SceneTree

const Registry = preload("res://characters/registry.gd")
const Facing = preload("res://sprites/sprite_facing.gd")
const SCOPE := "pecio-monstruos-direcciones"
const NEW_WALKS := ["n", "ne", "e", "s", "sw", "w"]
const NEW_LANDINGS := ["ne", "se", "sw", "nw"]

class ContactProbe extends Node:
	var impacts := 0
	func play_harpy_landing() -> void:
		impacts += 1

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
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			destination = argument.trim_prefix("--capture=")
	var revision := str(Registry.data().get("pecio_monster_directions_revision", ""))
	if legacy:
		for direction in NEW_WALKS:
			Registry.data().animations.erase("sw-ghoul-walk-" + direction)
		for direction in NEW_LANDINGS:
			Registry.data().animations.erase("sw-harpy-land-" + direction)
	else:
		_expect(not revision.is_empty(), "directional catalogue loaded")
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
	_expect(is_instance_valid(ghoul) and is_instance_valid(cofa) and is_instance_valid(ballista) and cofa != ballista, "all three campaign actors remain distinct")
	if not errors.is_empty():
		_finish(revision, legacy)
		return
	var roof: Node = scene.find_child("RoofCutout", true, false)
	for body in ui.tokens_by_node.values():
		body.set_physics_process(false)
	if not legacy:
		_check_ghoul(ghoul)
		_check_harpy(cofa)
		_check_harpy(ballista)
	if not destination.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(destination)
		ui.ui_root.hide()
		roof.set_interior_mode("lower_c8_bilge", true)
		ghoul.show()
		for direction in NEW_WALKS:
			_pose(ghoul, "walk", direction, 3)
			await _capture("gul-" + direction)
		ui._apply_harpy_world_presence(true, false)
		scene.canon_ctrl.apply_party_level(2, false)
		ballista.set_meta("npc_reinforcement_visible", true)
		roof.set_interior_mode("exterior", true)
		await create_timer(1.7).timeout
		_expect(cofa.is_visible_in_tree() and ballista.is_visible_in_tree(), "ambas arpías reveladas para la captura")
		for entry in [[cofa, "cofa"], [ballista, "c2"]]:
			var actor: Node3D = entry[0]
			actor.show()
			for direction in NEW_LANDINGS:
				_pose(actor, "land", direction, 5)
				await _capture(str(entry[1]) + "-" + direction)
	_finish(revision, legacy)

func _check_ghoul(actor: Node3D) -> void:
	for direction in Facing.DIRECTIONS:
		var clip: Dictionary = actor._pick_clip_from_profile("walk", direction)
		_expect(clip.get("modular_definition") == "sw-ghoul-walk-" + direction, "gul marcha " + direction)
		_expect(_distinct(clip) == 8 and not clip.get("flip_h", false), "gul ocho texturas propias " + direction)
		var start: Dictionary = actor._pick_clip_from_profile("start", direction)
		var stop: Dictionary = actor._pick_clip_from_profile("stop", direction)
		var idle: Dictionary = actor._pick_clip_from_profile("idle", direction)
		_expect(_distinct(start) == 8 and _distinct(stop) == 8, "tramos de arranque y frenada " + direction)
		_expect(bool(start.frames[0].get("flip_h", false)) == bool(idle.get("flip_h", false)), "reflejo del reposo conservado " + direction)
		_expect(not start.frames[2].get("flip_h", false) and not stop.frames[0].get("flip_h", false), "marcha dibujada sin reflejo en transición " + direction)
	_pose(actor, "walk", "s", 4)
	_orbit(actor, "ne")
	actor._process_pose_visuals(0.0, Vector2.UP, "walk")
	var expected: Dictionary = actor._pick_clip_from_profile("walk", "ne")
	_expect(actor.facing_dir == "s" and actor.anim_frame_idx == 4 and actor.sprite.texture == expected.frames[4].tex, "orbitar durante la marcha conserva rumbo y fase")

func _check_harpy(actor: Node3D) -> void:
	for direction in Facing.DIRECTIONS:
		var label := "%s %s" % [actor.name, direction]
		var clip: Dictionary = actor._pick_clip_from_profile("land", direction)
		_expect(clip.get("modular_definition") == "sw-harpy-land-" + direction, "aterrizaje exacto " + label)
		_expect(_distinct(clip) == 8 and not clip.get("flip_h", false), "sin reflejo y ocho texturas " + label)
		_expect(actor._pick_clip_from_profile("flight_turn", direction).get("modular_definition") == "sw-harpy-flight-turn-" + direction, "viraje previo conservado " + label)
		if direction not in NEW_LANDINGS:
			continue
		actor.show()
		var source := actor.global_position
		var probe := ContactProbe.new()
		root.add_child(probe)
		_pose(actor, "land", direction, 0)
		actor.queue_harpy_perch_contact(probe)
		_pose(actor, "land", direction, 4)
		_expect(actor.harpy_arrival_lift("land") > 0.0 and probe.impacts == 0, "aproximación elevada " + label)
		_pose(actor, "land", direction, 5)
		_expect(is_zero_approx(actor.harpy_arrival_lift("land")) and probe.impacts == 1, "contacto en fase seis " + label)
		_pose(actor, "land", direction, 7)
		_expect(probe.impacts == 1 and actor.global_position.is_equal_approx(source), "un solo contacto, misma posición " + label)
		probe.queue_free()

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
	actor.anim_frame_idx = frame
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
	print("PECIO_MONSTER_DIRECTIONS ", JSON.stringify(result))
	quit(0 if errors.is_empty() else 1)
