extends SceneTree

const Facing = preload("res://sprites/sprite_facing.gd")
const Work = preload("res://scripts/retreat_work_contacts.gd")
const CLIP := "sw-varnoth-retreat-walk-ne"
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL ", label)

func _orbit(view: Camera3D, focus: Vector3, yaw: float, pitch: float) -> void:
	var distance := 4.5
	var angle := deg_to_rad(pitch)
	var flat := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(yaw))
	view.global_position = focus + flat * distance * cos(angle) + Vector3.UP * distance * sin(angle)
	view.look_at(focus, Vector3.UP)

func _run() -> void:
	var destination := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			destination = arg.trim_prefix("--capture=")
	var user_directory := ProjectSettings.globalize_path("user://").replace("\\", "/").to_lower()
	if not user_directory.contains("retreat-walk-guided"):
		printerr("Abort: unexpected user directory ", user_directory)
		quit(2)
		return
	root.size = Vector2i(1280, 720)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for tick in range(20):
		await process_frame
	var village: Node3D = main.retreat_residents
	village.set_physics_process(false)
	_check_profiles(village, main.camera)
	var actor: CharacterBody3D = village.residents["varnoth"]
	actor.cancel_route()
	actor.set_physics_process(false)
	var view: Camera3D = main.camera
	view.persist_preferences = false
	view.set_process(false)
	view.set_physics_process(false)
	view.size = 3.4
	main.vtt_ui.clock_running = false
	actor.face_world_direction(Vector3.BACK)
	var heading: Vector3 = actor.world_heading_for_pose(actor.facing_dir)
	var open_floor: Vector3 = village._find_landing(actor.global_position + Vector3(-1.6, 0.0, 1.6), actor.target_height, actor)
	if open_floor.is_finite():
		actor.global_position = open_floor
	var focus: Vector3 = actor.global_position + Vector3.UP * (float(actor.target_height) * 0.53)
	var clip: Dictionary = actor._pick_clip_from_profile("walk", "ne")
	_expect(clip.get("modular_definition") == CLIP, "drawn northeast registered on the scene actor")
	_expect(clip.frames.size() == 8 and clip.fps == 8.0, "eight frames at eight FPS")
	_expect(not clip.get("flip_h", false), "prosthesis view is not reflected")
	var hashes := {}
	for index in range(clip.frames.size()):
		var texture: Texture2D = clip.frames[index].tex
		var image := texture.get_image()
		if image == null or image.is_empty():
			_expect(false, "frame texture missing " + str(index))
			continue
		hashes[image.get_data().hex_encode().sha256_text()] = true
		_expect(image.get_used_rect().has_area(), "frame silhouette " + str(index))
	_expect(hashes.size() == 8, "eight different textures")
	var directions := {}
	for yaw in [-30.0, -15.0, 0.0, 15.0, 30.0]:
		for pitch in [5.0, 10.0, 15.0, 20.0, 25.0]:
			_orbit(view, focus, -135.0 + yaw, pitch)
			var direction := Facing.view_direction(actor, actor.facing_dir)
			directions[direction] = true
			actor._resolve_and_apply_clip("walk", actor.facing_dir, false)
			actor.anim_frame_idx = 5
			actor.anim_timer = 0.04
			_orbit(view, focus, -135.0 + yaw + 2.0, pitch)
			actor._resolve_and_apply_clip("walk", actor.facing_dir, false)
			_expect(actor.anim_frame_idx == 5 and is_equal_approx(actor.anim_timer, 0.04), "phase preserved")
			_expect(actor.world_heading_for_pose(actor.facing_dir).is_equal_approx(heading), "world heading preserved")
	_expect(directions.has("ne") and directions.size() == 3, "view changes at both sides of sweep")
	_orbit(view, focus, -135.0, 18.0)
	actor._resolve_and_apply_clip("idle", actor.facing_dir, true)
	_expect(actor.current_anim == "idle" and not actor.active_clip_frames.is_empty(), "idle transition")
	actor._resolve_and_apply_clip("walk", actor.facing_dir, true)
	_expect(actor.active_clip_definition == CLIP, "return to northeast walk")
	if not destination.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(destination)
		var walk: Dictionary = actor.char_profile.dir_states.walk
		var candidate: Dictionary = walk.ne
		walk.erase("ne")
		for index in range(8):
			actor._resolve_and_apply_clip("walk", actor.facing_dir, false)
			actor.anim_frame_idx = index
			actor.update_sprite_frame()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(destination.path_join("before-%02d.png" % index))
		walk.ne = candidate
		for index in range(8):
			actor._resolve_and_apply_clip("walk", actor.facing_dir, false)
			actor.anim_frame_idx = index
			actor.update_sprite_frame()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(destination.path_join("after-%02d.png" % index))
		for resident: String in ["myla", "kilnip"]:
			var other: CharacterBody3D = village.residents[resident]
			other.cancel_route()
			other.set_physics_process(false)
			other.global_position = actor.global_position
			actor.hide()
			other.face_world_direction(Vector3.BACK)
			var other_focus: Vector3 = other.global_position + Vector3.UP * (float(other.target_height) * 0.53)
			_orbit(view, other_focus, -135.0, 18.0)
			view.size = 2.4
			other._resolve_and_apply_clip("walk", other.facing_dir, true)
			for phase: int in [0, 4]:
				other.anim_frame_idx = phase
				other.update_sprite_frame()
				await RenderingServer.frame_post_draw
				var filename := "%s-ne-%d.png" % [resident, phase]
				_expect(root.get_texture().get_image().save_png(destination.path_join(filename)) == OK, "saved " + filename)
			other.hide()
	await _check_carry(village, view, actor.global_position, destination)
	print("GUIDED_RETREAT ", JSON.stringify({"passed": failures.is_empty(), "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func _check_profiles(village: Node3D, view: Camera3D) -> void:
	_expect(village.residents.size() == 12, "twelve residents")
	view.persist_preferences = false
	view.set_process(false)
	view.set_physics_process(false)
	var octants := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
	for resident: String in village.residents:
		var actor: CharacterBody3D = village.residents[resident]
		actor.cancel_route()
		actor.set_physics_process(false)
		actor.face_world_direction(Vector3.BACK)
		var headings := ["ne", "se"] if resident == "kilnip" else ["ne", "se", "sw", "nw"]
		for direction: String in headings:
			var clip: Dictionary = actor._pick_clip_from_profile("walk", direction)
			var id := "sw-%s-retreat-walk-%s" % [resident, direction]
			_expect(clip.get("modular_definition") == id, id + " exact view selected")
			_expect(clip.get("frames", []).size() == 8 and clip.get("fps") == 8.0, id + " eight poses at eight FPS")
			_expect(not clip.get("flip_h", false), id + " original handedness")
		for index in range(8):
			var direction: String = octants[index]
			var gait: Dictionary = actor._pick_clip_from_profile("walk", direction)
			_expect(gait.get("frames", []).size() == 8, resident + " full walk " + direction)
			var focus: Vector3 = actor.global_position + Vector3.UP
			_orbit(view, focus, index * 45.0 - 90.0, 5.0 + index * 2.5)
			_expect(Facing.view_direction(actor, actor.facing_dir) == direction, resident + " camera octant " + direction)
			actor._resolve_and_apply_clip("walk", actor.facing_dir, false)
			_expect(actor.active_clip_frames == gait.frames, resident + " current pose uses the direction " + direction)
	var kilnip: CharacterBody3D = village.residents["kilnip"]
	for pair: Array in [["ne", "nw"], ["se", "sw"]]:
		var source: Dictionary = kilnip._pick_clip_from_profile("walk", pair[0])
		var reflected: Dictionary = kilnip._pick_clip_from_profile("walk", pair[1])
		_expect(reflected.get("flip_h", false), "kilnip mirrored " + pair[1])
		_expect(source.frames.size() == reflected.frames.size(), "kilnip same number of phases")
		for index in range(source.frames.size()):
			_expect(is_same(reflected.frames[index].tex, source.frames[(index + 4) % 8].tex), "kilnip reused texture and half-cycle at %d" % index)

func _check_carry(village: Node3D, view: Camera3D, floor_position: Vector3, destination: String) -> void:
	var tools: RefCounted = village.routine_props.tools
	for resident: String in ["frub", "zark"]:
		var worker: CharacterBody3D = village.residents[resident]
		worker.global_position = floor_position
		worker.face_world_direction(Vector3.BACK)
		worker.action_lock_timer = 0.0
		worker.show()
		var verb := "carry_box" if resident == "frub" else "carry_sack"
		_expect(tools.start(worker, verb, Vector3.INF), resident + " carries the existing scene prop")
		var state: Dictionary = tools._active[resident]
		for direction: String in ["s", "e" if resident == "frub" else "w"]:
			var yaw := 0.0 if direction == "s" else (-90.0 if direction == "e" else 90.0)
			var focus: Vector3 = floor_position + Vector3.UP * 0.43
			_orbit(view, focus, yaw, 18.0)
			view.size = 2.4
			worker._resolve_and_apply_clip("walk", worker.facing_dir, false)
			var id := "sw-%s-retreat-carry-%s" % [resident, direction]
			_expect(worker.active_clip_definition == id, id + " exact grip view selected")
			_expect(worker.active_clip_frames.size() == 8 and worker.active_clip_fps == 6.0, id + " retains carry timing")
			for phase: int in range(8):
				worker.anim_frame_idx = phase
				worker.update_sprite_frame()
				tools._update(state)
				var hands: Array[Vector3] = Work.hands(worker)
				var middle := (hands[0] + hands[1]) * 0.5
				var world: Vector3 = state.tool.global_position
				_expect(world.is_finite() and absf(world.y - middle.y) < .10, id + " prop at hand height")
				_expect(hands[0].distance_to(hands[1]) >= .025, id + " two separate grip points")
				if not destination.is_empty() and DisplayServer.get_name() != "headless" and phase in [0, 4]:
					await RenderingServer.frame_post_draw
					var filename := "%s-carry-%s-%d.png" % [resident, direction, phase]
					_expect(root.get_texture().get_image().save_png(destination.path_join(filename)) == OK, "saved " + filename)
		tools.release(resident)
		_expect(not tools.has_actor(resident), resident + " releases the real prop")
		worker.hide()
