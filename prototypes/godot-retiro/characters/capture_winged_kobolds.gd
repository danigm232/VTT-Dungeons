
extends SceneTree

const Registry = preload("res://characters/registry.gd")
const Stage = preload("res://characters/review_stage.gd")
const IDS := ["sw-mek", "sw-minn", "sw-winged-kobold"]
const VIEWS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const FOLDER := "res://../../output/winged-kobolds"

var errors: Array[String] = []
var checks := 0

func _initialize() -> void:
	_review.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)

func _capture(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(path) == OK, "Could not capture " + path)

func _review() -> void:
	root.size = Vector2i(1280, 720)
	var output := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(output)
	var stage := Stage.create(root, true)
	var captures: Array[Dictionary] = []
	var before := "--before" in OS.get_cmdline_user_args()
	if before:
		for id in IDS:
			var body := Stage.actor(stage.world, id)
			for action in ["idle", "walk", "fly"]:
				body.position.y = .92 if action == "fly" else .001
				for view in ["se", "ne"]:
					Stage.pose(body, action, view, 0)
					await _capture(output.path_join("%s-%s-%s-before.png" % [id, action, view]))
			body.free()
		quit(0 if errors.is_empty() else 1)
		return

	var scope_path := "res://characters/scopes/winged-kobolds.json"
	if not FileAccess.file_exists(scope_path):
		scope_path = "res://characters/scopes/winged-kobolds.candidate.json"
	var scope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(scope_path))
	Registry.inspect_candidate()
	for id in IDS:
		var body := Stage.actor(stage.world, id)
		var profile: Dictionary = body.char_profile
		for action in ["idle", "walk", "fly"]:
			var available: Dictionary = profile.dir_states.get(action, {})
			for view in VIEWS:
				_check(available.has(view), "%s/%s/%s missing" % [id, action, view])
				if not available.has(view):
					continue
				var clip: Dictionary = available[view]
				var count: int = clip.frames.size()
				_check(count >= (1 if action == "idle" else 6), "%s/%s/%s phase count" % [id, action, view])
				body.position.y = .92 if action == "fly" else .001
				Stage.pose(body, action, view, 0)
				_check(body.active_clip_definition == clip.modular_definition, "%s/%s/%s did not select registered clip" % [id, action, view])
				_check(body.active_clip_flip_h == bool(clip.get("flip_h", false)), "%s/%s/%s facing" % [id, action, view])
				var signatures := {}
				for entry in clip.frames:
					var pixels: Image = entry.tex.get_image()
					_check(pixels != null and pixels.detect_alpha() != Image.ALPHA_NONE and pixels.get_used_rect().has_area(), "Missing or opaque frame")
					if pixels:
						signatures[pixels.get_data().hex_encode().sha256_text()] = true
				_check(signatures.size() == count, "%s/%s/%s repeated frames" % [id, action, view])
				var phases: Array = range(count) if (action == "idle" and view == "se") or (action != "idle" and view in ["se", "ne"]) else [0]
				for index in phases:
					Stage.pose(body, action, view, index)
					var file := "%s-%s-%s-%02d.png" % [id, action, view, index + 1]
					await _capture(output.path_join(file))
					captures.append({"file": file, "id": id, "action": action, "view": view, "index": index})
		body.free()
	var report := {"scope": "winged-kobolds", "revision": scope.revision, "checks": checks, "errors": errors,
		"passed": errors.is_empty(), "captures": captures, "engine": Engine.get_version_info(),
		"camera": {"position": [0,4,10], "target": [0,.9,0], "size": 3.7, "resolution": [1280,720]}}
	FileAccess.open(output.path_join("native-proof.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	for message in errors:
		printerr(message)
	print("Winged kobolds: ", checks, " checks, ", captures.size(), " captures, ", errors.size(), " errors")
	quit(0 if errors.is_empty() else 1)
