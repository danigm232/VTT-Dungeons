extends SceneTree

const Registry = preload("res://characters/registry.gd")
const Stage = preload("res://characters/review_stage.gd")
const SCOPE := "kobold-combat-motion"
const IDS := ["sw-mek", "sw-minn", "sw-winged-kobold", "sw-kobold"]
const FOLDER := "res://../../output/stormwreck-sprites-20261212"

var checks := 0
var errors: Array[String] = []
var captures: Array[Dictionary] = []

func _initialize() -> void:
	_review.call_deferred()

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)

func _capture(folder: String, clip: String, phase: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var filename := "%s-%02d.png" % [clip, phase + 1]
	var pixels := root.get_texture().get_image()
	_expect(pixels != null and pixels.save_png(folder.path_join(filename)) == OK, "Could not capture " + filename)
	captures.append({"clip": clip, "frame": phase, "file": filename})

func _review() -> void:
	root.size = Vector2i(1280,720)
	var output := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(output)
	var stage := Stage.create(root, true)
	stage.camera.size = 2.4
	if "--before" in OS.get_cmdline_user_args():
		for id in IDS:
			var actor := Stage.actor(stage.world, id)
			Stage.pose(actor, "combat_idle", "se", 0)
			await _capture(output, id + "-before", 0)
			actor.free()
		quit(0 if errors.is_empty() else 1)
		return

	var candidate := "res://characters/scopes/" + SCOPE + ".candidate.json"
	if not FileAccess.file_exists(candidate):
		candidate = "res://characters/scopes/" + SCOPE + ".json"
	var scope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(candidate))
	Registry.inspect_candidate()
	for id in IDS:
		var actor := Stage.actor(stage.world, id)
		var profile: Dictionary = actor.char_profile
		var states: Dictionary = profile.dir_states
		_expect(profile.dir_idle.se.modular_definition == id, id + " neutral idle retains original")
		_expect(states.get("combat_idle", {}).get("se", {}).get("modular_definition", "") == id + "-combat-idle-se", id + " aggressive pose selects distinct artwork")
		for animation: Dictionary in scope.animations.values():
			if animation.character != id:
				continue
			var action: String = animation.action
			var direction: String = animation.direction
			actor.position.y = .53 if action in ["flight_turn","drop_rock"] else .001
			var clip: Dictionary = states.get(action, {}).get(direction, {})
			var frames: Array = clip.get("frames", [])
			_expect(clip.get("modular_definition", "") == animation.id, animation.id + " registered")
			_expect(frames.size() == animation.frames.size(), animation.id + " decoded every frame")
			_expect(bool(clip.get("loop", false)) == (action == "combat_idle"), animation.id + " loop matches action")
			_expect(states.get(action, {}).get("sw", {}).get("flip_h", false), animation.id + " reflected southwest")
			for phase in range(frames.size()):
				Stage.pose(actor, action, direction, phase)
				_expect(actor.active_clip_definition == animation.id and actor.anim_frame_idx == phase, animation.id + " selected exact phase in player token")
				var frame := frames[phase] as Dictionary
				var texture := frame.tex as Texture2D
				var image := texture.get_image()
				_expect(image != null and image.detect_alpha() != Image.ALPHA_NONE and image.get_used_rect().has_area(), animation.id + " full transparent frame")
				if phase == 0 or phase == 3 or phase == frames.size() - 1:
					await _capture(output, animation.id, phase)
			if action == "takeoff" and not frames.is_empty():
				var land: Dictionary = states.get("land", {}).get(direction, {})
				_expect(land.get("frames", []).size() == frames.size() and land.frames[0].tex == frames.back().tex and land.frames.back().tex == frames[0].tex, id + " landing reverses takeoff and shares textures")
		actor.free()

	for id in ["sw-myla", "sw-kobold"]:
		_expect(not Registry.profile(id).dir_states.has("takeoff"), id + " terrestrial profile")
	for message in errors:
		printerr(message)
	var report := {"scope": SCOPE, "revision": scope.revision, "checks": checks, "errors": errors,
		"passed": errors.is_empty(), "captures": captures, "engine": Engine.get_version_info(),
		"camera": {"position": [0,4,10], "target": [0,.9,0], "size": 2.4, "resolution": [1280,720]}}
	FileAccess.open(output.path_join("kobold-motion-native.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("KOBOLD COMBAT MOTION ", checks, " checks, ", captures.size(), " captures, ", errors.size(), " errors")
	quit(0 if errors.is_empty() else 1)
