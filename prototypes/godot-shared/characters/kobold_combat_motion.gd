extends RefCounted

const ACTIONS := ["takeoff", "attack_dagger", "drop_rock", "flight_turn"]
const VIEWS := {"s": "se", "e": "se", "w": "sw", "n": "ne"}

static func apply(profile: Dictionary, winged: bool) -> void:
	var states: Dictionary = profile.dir_states
	var idle: Dictionary = states.get("idle", {})
	idle.merge(profile.dir_idle)
	if winged:
		_mirror_views(idle)
		profile.dir_idle = idle
		states.idle = idle
		for action in ["walk", "fly"]:
			_fill_movement_views(states.get(action, {}))
			profile.clips.erase(action)

	var guard: Dictionary = states.get("combat_idle", {})
	_fill_movement_views(guard)
	guard.merge(idle)
	states.combat_idle = guard
	if guard.has("s"):
		profile.clips.combat_idle = guard.s

	if not winged:
		return
	for action in ACTIONS:
		var views: Dictionary = states.get(action, {})
		if views.is_empty():
			continue
		if action == "flight_turn" and views.has("se") and not views.has("ne"):
			views.ne = _reversed(views.se)
		_fill_movement_views(views)
		if views.has("s"):
			profile.clips[action] = views.s

	var departures: Dictionary = states.get("takeoff", {})
	if departures.is_empty():
		return
	var arrivals: Dictionary = states.get("land", {})
	_fill_movement_views(arrivals)
	for direction in departures:
		if not arrivals.has(direction):
			arrivals[direction] = _reversed(departures[direction])
	states.land = arrivals
	if arrivals.has("s"):
		profile.clips.land = arrivals.s

static func _mirror_views(views: Dictionary) -> void:
	for pair in [["se", "sw"], ["e", "w"], ["ne", "nw"]]:
		if views.has(pair[0]) and not views.has(pair[1]):
			var mirrored: Dictionary = views[pair[0]].duplicate()
			mirrored.flip_h = true
			views[pair[1]] = mirrored

static func _fill_movement_views(views: Dictionary) -> void:
	_mirror_views(views)
	for direction in VIEWS:
		var source: String = VIEWS[direction]
		if not views.has(direction) and views.has(source):
			views[direction] = views[source]

static func _reversed(clip: Dictionary) -> Dictionary:
	var result := clip.duplicate()
	result.frames = clip.frames.duplicate()
	result.frames.reverse()
	result.loop = false
	return result
