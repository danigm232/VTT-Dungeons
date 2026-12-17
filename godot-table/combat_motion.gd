extends RefCounted
## Actor-specific artwork is loaded once. Commands and targeting remain in the rules.
const Registry = preload("res://characters/registry.gd")
const Catalog = preload("res://combat/combat_catalogue.gd")
const Library = preload("res://sprites/sprite_library.gd")
const PACK := "res://characters/scopes/trinity-combat.json"
const BASIC := {
	"dash":"run","hide":"stealth","dodge":"dodge","disengage":"disengage","ready":"guard",
	"help":"help","influence":"influence","search":"inspect","study":"read_scroll",
	"improvise":"interact","use-object":"interact","drink-potion":"drink_potion",
	"grapple":"grapple","shove":"shove","stabilize":"stabilize","pick-lock":"thieves_tools",
	"disarm-trap":"disarm_trap","climb":"climb","swim":"swim","jump":"jump","withdraw":"run",
	"short-rest":"sit","talk":"interact","torch":"use_torch","stealth":"stealth","prone":"prone","sit":"sit"
}
static var pack := {}
static var cache := {}

static func data() -> Dictionary:
	if pack.is_empty(): pack = JSON.parse_string(FileAccess.get_file_as_string(PACK))
	return pack

static func gestures(skin: String) -> Dictionary:
	if cache.has(skin): return cache[skin]
	var result := {}
	for entry in data().animations.values():
		if data().characters[entry.character].source.key!=skin: continue
		var frames := Registry._animation_frames(entry)
		if frames.size()!=entry.runtimeFrames.size():
			push_error("Missing gesture "+entry.id)
			continue
		result[entry.action] = {"frames":frames,"fps":entry.fps,"loop":false,"drawn_motion":true,"modular_definition":entry.id}
	cache[skin] = result
	return result

static func sequence(source: Dictionary,indices: Array,fps: float) -> Dictionary:
	var frames := []
	for i in indices: frames.append(source.frames[i])
	return {"frames":frames,"fps":fps,"loop":false,"drawn_motion":true}

static func install(profile: Dictionary,skin: String) -> void:
	var fresh := gestures(skin)
	if fresh.is_empty() or profile.get("combat_gestures",false): return
	profile.combat_gestures = true
	profile.combat_basic = BASIC
	var legacy := Catalog.sprite_profile(skin,["ready","search","study","help","influence","interact","hit-physical","hit-fire","hit-arcane","use-torch","sit"])
	var clips: Dictionary = profile.clips
	clips.merge(legacy.clips,true)
	clips.merge(fresh,true)
	clips.guard = clips.ready
	clips.inspect = clips.search
	clips.read_scroll = clips.study
	# Inspect first, work on the mechanism, lift hands clear and recheck.
	clips.disarm_trap = sequence(clips.thieves_tools,[0,1,2,4,3,5,4,6,7],9)
	# One dagger left after a throw. The dual-wield drawing would duplicate it.
	clips.attack_second = Catalog.sprite_profile(skin,["attack"]).clips.attack
	for action in ["stealth","jump","crawl","climb","swim"]:
		clips[action] = Library._row(skin+"-actions",Library.ACTIONS.find(action),10,action!="jump")
	if not profile.has("dir_run"): profile.dir_run = {}
	for i in Library.DIRECTIONS.size():
		var dir: String = Library.DIRECTIONS[i]
		profile.dir_run[dir] = Library._row(skin+"-run",i,16,true)
	clips.run = profile.dir_run.s
	if not profile.has("dir_states"): profile.dir_states = {}
	for key in ["attack_throw","attack_unarmed","attack_offhand","attack_second","grapple","shove","drink_potion","stabilize","thieves_tools","disarm_trap","dodge","disengage","guard","inspect","read_scroll","help","influence","interact","hit_physical","hit_fire","hit_arcane","crawl"]:
		var direct: Dictionary = clips[key]
		var reflected := direct.duplicate()
		reflected.flip_h = true
		profile.dir_states[key] = {"e":direct,"ne":direct,"n":direct,"se":direct,"s":direct,"sw":reflected,"w":reflected,"nw":reflected}
	# A sneak attack modifies the actual weapon, preserving the release frame and the ammunition.
	for key in ["attack","attack_arrow","attack_throw","attack_second","attack_offhand"]:
		var bank := {}
		for dir in Library.DIRECTIONS:
			var strike: Dictionary = profile.dir_attack.get(dir,{}) if key=="attack" else profile.clips.get(key,{})
			if strike.is_empty(): continue
			var from_cover := strike.duplicate()
			from_cover.frames = clips.stealth.frames.slice(3,6)+strike.frames
			from_cover.fps = 12.0
			from_cover.loop = false
			if dir in ["w","nw","sw"]:
				for i in from_cover.frames.size():
					if i>=3 and key=="attack": break
					var f: Dictionary = from_cover.frames[i].duplicate()
					f.flip_h = true
					from_cover.frames[i] = f
			bank[dir] = from_cover
		profile.dir_states["sneak_"+key] = bank
