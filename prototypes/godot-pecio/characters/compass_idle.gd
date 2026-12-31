extends RefCounted

# Independent of the base catalogue so an absent or incomplete scope can fall back.
const Registry := preload("res://characters/registry.gd")
const HERO := {"cleric":"mia", "wizard":"mike", "rogue":"maria"}
static var _loaded := false
static var _animations := {}
static var _cache := {}

static func resolve(hero: String, state: String, direction: String) -> Dictionary:
	if not HERO.has(hero) or state not in ["idle", "combat_idle"]:
		return {}
	if not _loaded:
		_loaded = true
		var path := "res://characters/scopes/idle-compass.json"
		if not FileAccess.file_exists(path) and OS.has_feature("editor"):
			path = "res://characters/scopes/idle-compass.candidate.json"
		if FileAccess.file_exists(path):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary: _animations = data.get("animations", {})
	var pose := "guard" if state == "combat_idle" else "rest"
	var key := "sw-compass-%s-%s-%s" % [HERO[hero], pose, direction]
	if _cache.has(key): return _cache[key]
	if not _animations.has(key): return {}
	var clip: Dictionary = _animations[key]
	var frames := []
	for file in clip.runtimeFrames:
		frames.append({"pending_cycle": key})
	if frames.size() < 30 or not materialize(frames, 0):
		_animations.erase(key)
		return {}
	# Two camera sets for the party, shared across tokens.
	if _cache.size() >= 6: _cache.erase(_cache.keys()[0])
	_cache[key] = {"frames": frames, "fps": clip.fps, "loop": true,
		"drawn_motion": true, "modular_definition": key, "compass_idle": true}
	return _cache[key]

static func materialize(frames: Array, index: int) -> bool:
	var key: String = frames[index].get("pending_cycle", "")
	if key.is_empty(): return true
	var frame: Dictionary = _animations[key].duplicate()
	frame.runtimeFrames = [frame.runtimeFrames[index]]
	var decoded := Registry._animation_frames(frame)
	if decoded.is_empty(): return false
	frames[index] = decoded[0]
	return true
