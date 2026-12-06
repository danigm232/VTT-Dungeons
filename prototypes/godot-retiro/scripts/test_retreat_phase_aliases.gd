extends SceneTree

const Registry = preload("res://characters/registry.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func _run() -> void:
	var profile: Dictionary = Registry.profile("sw-kilnip")
	var walks: Dictionary = profile.get("dir_states", {}).get("walk", {})
	for pair in [["ne", "nw"], ["se", "sw"]]:
		var source: Dictionary = walks.get(pair[0], {})
		var alias: Dictionary = walks.get(pair[1], {})
		var src_frames: Array = source.get("frames", [])
		var dst_frames: Array = alias.get("frames", [])
		_check(bool(alias.get("flip_h", false)), "%s must be mirrored" % pair[1])
		_check(src_frames.size() == 8 and dst_frames.size() == 8, "%s must have eight frames" % pair[1])
		if src_frames.size() == 8 and dst_frames.size() == 8:
			for i in range(8):
				_check(dst_frames[i].tex == src_frames[(i + 4) % 8].tex, "%s phase %d" % [pair[1], i])
	print("RETREAT PHASE ALIASES: %d / %d checks" % [checks - failures, checks])
	quit(0 if failures == 0 else 1)
