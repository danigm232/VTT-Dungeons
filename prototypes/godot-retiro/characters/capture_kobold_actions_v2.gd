extends SceneTree

const Registry = preload("res://characters/registry.gd")
const Stage = preload("res://characters/review_stage.gd")
const SCOPE := "kobold-actions-v2"
const IDS := ["sw-mek", "sw-minn", "sw-winged-kobold"]

var checks := 0
var errors: Array[String] = []
var captures: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)

func _run() -> void:
	var scope_dir := "res://characters/scopes/"
	var candidate := scope_dir + SCOPE + ".candidate.json"
	var path := candidate if FileAccess.file_exists(candidate) else scope_dir + SCOPE + ".json"
	var scope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var baselines := "--before" in OS.get_cmdline_user_args()
	if not baselines:
		Registry.inspect_candidate()

	root.size = Vector2i(1280,720)
	var output := ProjectSettings.globalize_path("res://../../output/kobold-actions-v2")
	DirAccess.make_dir_recursive_absolute(output)
	var stage := Stage.create(root, true)
	stage.camera.size = 2.4
	for id in IDS:
		var actor := Stage.actor(stage.world, id)
		for definition: Dictionary in scope.animations.values():
			if definition.character != id:
				continue
			var action: String = definition.action
			var direction: String = definition.direction
			actor.position.y = .53 if action in ["fly","drop_rock"] else .001
			if baselines:
				if action in ["land", "walk", "fly"]:
					Stage.pose(actor, action, direction, 0)
					await _capture(output, definition.id, 0, true)
				continue
			var clip: Dictionary = actor.char_profile.dir_states.get(action, {}).get(direction, {})
			var frames: Array = clip.get("frames", [])
			_expect(clip.get("modular_definition", "") == definition.id, definition.id + " registered")
			_expect(frames.size() == 6, definition.id + " six decoded phases")
			_expect(bool(clip.get("loop", false)) == (action in ["walk","fly"]), definition.id + " loop matches action")
			if action == "land" and frames.size() == 6:
				_expect(_floor_clearance(frames[0]) > .12, definition.id + " starts above the ground")
				_expect(absf(_floor_clearance(frames[5])) < .035, definition.id + " last pose makes ground contact")
			for phase in range(frames.size()):
				Stage.pose(actor, action, direction, phase)
				_expect(actor.active_clip_definition == definition.id and actor.anim_frame_idx == phase, definition.id + " selects exact phase")
				var pixels: Image = frames[phase].tex.get_image()
				_expect(pixels != null and pixels.detect_alpha() != Image.ALPHA_NONE and pixels.get_used_rect().has_area(), definition.id + " transparency")
				if phase in [0,3,5]:
					await _capture(output, definition.id, phase, false)
			print("SPRITE ", definition.id, " · ", frames.size(), " phases")
		actor.free()
	for error in errors:
		printerr(error)
	if not baselines:
		var report := {"scope": SCOPE,"revision": scope.revision,"checks": checks,"errors": errors,"passed": errors.is_empty(),"captures": captures,"camera": {"position":[0,4,10],"target":[0,.9,0],"size":2.4,"resolution":[1280,720]}}
		FileAccess.open(output.path_join("native-proof.json"), FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("KOBOLD ACTIONS ",checks," checks, ",captures.size()," captures, ",errors.size()," errors")
	quit(0 if errors.is_empty() else 1)

func _capture(output: String, clip: String, frame: int, baseline: bool) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var filename := clip + ("-before.png" if baseline else "-%02d.png" % [frame+1])
	var pixels := root.get_texture().get_image()
	_expect(pixels != null and pixels.save_png(output.path_join(filename)) == OK, filename + " saved")
	captures.append({"id":clip,"frame":frame,"file":filename})

func _floor_clearance(frame: Dictionary) -> float:
	var image: Image = frame.tex.get_image()
	var pivot: Vector2 = frame.visual_pivot
	return pivot.y - float(image.get_used_rect().end.y) / image.get_height()
