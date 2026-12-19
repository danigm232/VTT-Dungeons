extends RefCounted
## Body artwork is shared between native actors, combat and the private viewer.
const Registry = preload("res://characters/registry.gd")
const PACK := "res://characters/scopes/idle-hd.json"
static var catalogue := {}
static var cache := {}

static func data() -> Dictionary:
	if catalogue.is_empty():
		if not FileAccess.file_exists(PACK): return {"animations":{}}
		catalogue = JSON.parse_string(FileAccess.get_file_as_string(PACK))
	return catalogue

static func load_clip(entry: Dictionary) -> Dictionary:
	if cache.has(entry.id): return cache[entry.id]
	var frames := []
	for frame in entry.runtimeFrames:
		var image := Image.load_from_file(ProjectSettings.globalize_path(frame.file))
		if image==null or image.is_empty():
			push_error("Missing HD sprite "+frame.file)
			return {}
		var pose := Registry._build_animation_pose_cpu(image,frame,entry)
		frames.append(Registry._finalize_prewarmed_pose(pose))
	var clip := {"frames":frames,"fps":entry.fps,"loop":entry.loop,"modular_definition":entry.id,"drawn_motion":true}
	cache[entry.id] = clip
	return clip

static func install(profile: Dictionary, skin: String) -> void:
	if profile.get("idle_hd",false): return
	for entry in data().animations.values():
		if data().characters[entry.character].source.key!=skin: continue
		var clip := load_clip(entry)
		if clip.is_empty(): continue
		if not profile.has("dir_states"): profile.dir_states = {}
		var west := clip.duplicate()
		west.flip_h = true
		var bank := {entry.direction:clip}
		for dir in entry.directionAliases:
			bank[dir] = west if entry.directionAliases[dir] else clip
		profile.clips[entry.action] = clip
		if entry.action!="idle":
			profile.dir_states[entry.action] = bank
		if entry.action=="combat_idle" and skin in ["cleric","wizard"]:
			profile.clips.guard = clip
			profile.dir_states.guard = bank
		if entry.action=="idle" or profile.get("npc_species","")=="zombie":
			# Preserve authored profile and back views during exploration.
			profile.clips.idle = clip
			if not profile.has("dir_idle"): profile.dir_idle = {}
			var views: Dictionary = profile.dir_states.get("idle",{}).duplicate()
			for dir in ["s","se","sw"]:
				views[dir] = bank[dir]
				profile.dir_idle[dir] = bank[dir]
			profile.dir_states.idle = views
		profile.idle_hd = true
