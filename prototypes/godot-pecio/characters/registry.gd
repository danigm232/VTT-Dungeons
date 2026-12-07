extends RefCounted
## Central adapter. Existing animation catalogues remain their authoritative source.
static var _data: Dictionary={}
static var _profiles: Dictionary={}
static var _water_clips: Dictionary={}
const STREAMED_WATER_ACTIONS := ["swim", "dive", "open_door", "open_chest", "dive_chest", "stow_item", "row"]
const WATER_CLIP_CACHE_LIMIT := 12
static func data() -> Dictionary:
	if _data.is_empty():
		var path:="res://characters/catalogue.json"
		if not FileAccess.file_exists(path): path="res://characters/candidate-catalogue.json"
		if FileAccess.file_exists(path): _data=JSON.parse_string(FileAccess.get_file_as_string(path))
		if path.ends_with("/catalogue.json") and FileAccess.file_exists("res://characters/candidate-catalogue.json"):
			var candidate: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://characters/candidate-catalogue.json"))
			if candidate.get("revision","")!=_data.get("revision",""): _data=candidate
		_add_scoped_candidate("stormwreck-beasts", "beast_revision")
		_add_scoped_candidate("pecio-monstruos-direcciones", "pecio_monster_directions_revision", true)
		_add_scoped_candidate("pecio-monstruos-repertorio", "pecio_monster_repertoire_revision", true)
		_add_scoped_candidate("stormwreck-aquatic", "aquatic_revision")
		_add_scoped_candidate("rowboat-sprites", "rowing_revision")
		_add_winged_kobold_scope(false)
	return _data
static func inspect_candidate() -> void:
	_data=JSON.parse_string(FileAccess.get_file_as_string("res://characters/candidate-catalogue.json"))
	_add_scoped_candidate("stormwreck-beasts", "beast_revision")
	_add_scoped_candidate("pecio-monstruos-direcciones", "pecio_monster_directions_revision")
	_add_scoped_candidate("pecio-monstruos-repertorio", "pecio_monster_repertoire_revision")
	_add_scoped_candidate("stormwreck-aquatic", "aquatic_revision")
	_add_scoped_candidate("rowboat-sprites", "rowing_revision")
	_add_winged_kobold_scope(true)
	_profiles.clear()
	_water_clips.clear()

static func _add_scoped_candidate(scope_name: String, revision_key: String, prefer_reviewed: bool = false) -> void:
	var path := "res://characters/scopes/%s.candidate.json" % scope_name
	if prefer_reviewed:
		var reviewed := "res://characters/scopes/%s.json" % scope_name
		if FileAccess.file_exists(reviewed):
			path = reviewed
	if not FileAccess.file_exists(path):
		return
	var candidate: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for bucket in ["characters", "animations"]:
		_data[bucket].merge(candidate[bucket], true)
	_data[revision_key] = candidate.revision
	_data.revision = (str(_data.revision) + ":" + str(candidate.revision)).sha256_text()
static func _add_winged_kobold_scope(inspect: bool) -> void:
	const PATH := "res://characters/scopes/winged-kobolds.json"
	const CANDIDATE := "res://characters/scopes/winged-kobolds.candidate.json"
	var path := CANDIDATE if inspect and FileAccess.file_exists(CANDIDATE) else PATH
	if not FileAccess.file_exists(path):
		return
	var scope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for bucket in ["characters", "animations"]:
		_data[bucket].merge(scope[bucket], true)
	_data.revision = (str(_data.revision) + ":" + str(scope.revision)).sha256_text()

static func character(id: String) -> Dictionary:
	for key in data().get("characters",{}):
		var d: Dictionary=data().characters[key]
		if id.to_lower()==str(key).to_lower(): return d
		for alias in d.get("aliases",[]):
			if str(alias).to_lower()==id.to_lower(): return d
	return {}
static func profile(id: String) -> Dictionary:
	var d:=character(id)
	if d.is_empty(): return {}
	if d.source.kind=="legacy-profile":
		if not _profiles.has(d.id):
			var legacy: Dictionary = load("res://scripts/character_sprite_catalog.gd").get_character_clips(str(d.source.key)).duplicate(true)
			_profiles[d.id] = with_animations(legacy, d)
			if d.id == "harpy":
				_configure_harpy(_profiles[d.id])
		return _profiles[d.id]
	if _profiles.has(d.id): return _profiles[d.id]
	var frames: Array=[]
	var reference:=0.0
	for path in d.source.get("frames",[]):
		var image:=Image.load_from_file(ProjectSettings.globalize_path(path))
		if image==null or image.is_empty(): continue
		var used:=image.get_used_rect()
		if used.size.x<1 or used.size.y<1: continue
		if d.source.get("preserveCanvas",false):
			var calibrated: float=float(d.source.get("referenceHeightPixels",used.size.y))
			var pivot: Array=d.source.get("pivot",[.5,1])
			image.fix_alpha_edges(); image.generate_mipmaps()
			frames.append({"tex":ImageTexture.create_from_image(image),"height_scale":float(image.get_height())/calibrated,"floor_offset":float(pivot[1])-1.0,"silhouette_size":Vector2(used.size)/calibrated})
			continue
		if reference==0: reference=float(used.size.y)
		var cropped:=image.get_region(used); cropped.fix_alpha_edges(); cropped.generate_mipmaps()
		frames.append({"tex":ImageTexture.create_from_image(cropped),"height_scale":float(used.size.y)/reference,"floor_offset":0.0,"silhouette_size":Vector2(used.size)/reference})
	if frames.is_empty(): return {}
	var clip: Dictionary={"frames":frames,"fps":float(d.source.get("fps",3)),"loop":true,"drawn_motion":true}
	if d.get("campaign","")=="stormwreck-isle": clip.modular_definition=d.id
	var directions: Dictionary={}
	for dir in d.source.get("directions",["n","ne","e","se","s","sw","w","nw"]): directions[dir]=clip
	var result: Dictionary={"clips":{"idle":clip,"combat_idle":clip},"dir_idle":directions,"dir_walk":{},"dir_run":{},"dir_attack":{},"dir_states":{},"anatomy":d.anatomy,"individual_source":true}
	_profiles[d.id] = with_animations(result,d)
	if d.id == "sw-ghoul":
		_configure_ghoul(_profiles[d.id])
	if d.get("wingedKoboldMotion", false):
		_configure_winged_kobold(_profiles[d.id])
	return _profiles[d.id]

static func _configure_harpy(profile: Dictionary) -> void:
	var states: Dictionary = profile.get("dir_states", {})
	var departures: Dictionary = {}
	for direction in states.get("land", {}):
		var landing: Dictionary = states.land[direction]
		if landing.frames.size() < 2:
			continue
		var departure := landing.duplicate()
		departure.frames = landing.frames.duplicate()
		departure.frames.reverse()
		departure.loop = false
		departure.events = []
		departure.modular_definition = "sw-harpy-takeoff-from-land-" + direction
		departures[direction] = departure
	if not departures.is_empty():
		states["takeoff"] = departures
		if departures.has("s"):
			profile.clips.takeoff = departures.s
	if states.has("song"):
		states["spell"] = states.song
		profile.clips.spell = profile.clips.song
	if states.has("fly"):
		profile.dir_run = states.fly
		if states.fly.has("s"):
			profile.clips.run = states.fly.s

static func _configure_winged_kobold(profile: Dictionary) -> void:
	var states: Dictionary = profile.dir_states
	var idle: Dictionary = states.get("idle", {})
	idle.merge(profile.dir_idle)
	for views in [idle, states.get("walk", {}), states.get("fly", {})]:
		for pair in [["se", "sw"], ["e", "w"], ["ne", "nw"]]:
			if views.has(pair[0]) and not views.has(pair[1]):
				views[pair[1]] = _mirrored(views[pair[0]])
	profile.dir_idle = idle
	states.idle = idle
	states["combat_idle"] = idle
	for action in ["walk", "fly"]:
		var views: Dictionary = states.get(action, {})
		# Use the nearest moving view for the cardinals without a drawn cycle.
		var cardinals := {"s": "se", "e": "se", "w": "sw", "n": "ne"}
		for direction in cardinals:
			var source: String = cardinals[direction]
			if not views.has(direction) and views.has(source):
				views[direction] = views[source]
		profile.clips.erase(action)

static func _configure_ghoul(profile: Dictionary) -> void:
	profile["npc_species"] = "ghoul"
	var states: Dictionary = profile.dir_states
	if not states.has("idle"):
		states["idle"] = {}
	states.idle["se"] = profile.dir_idle.se
	# Fill uncovered octants from the established three-quarter views.
	for action in ["idle", "walk", "run", "stealth", "turn", "claw", "bite", "crawl", "fall", "hit"]:
		var clips: Dictionary = states.get(action, {})
		if not clips.has("se"):
			continue
		var front: Dictionary = clips.se
		var rear: Dictionary = clips.get("nw", front)
		var left := _mirrored(front)
		var back_left := rear if clips.has("nw") else left
		clips.merge({
			"s": front, "e": front, "sw": left, "w": left, "nw": back_left, "n": back_left,
			"ne": _mirrored(rear) if rear != front else front,
		}, false)
		profile.clips[action] = front
	profile.dir_idle = states.idle
	states["combat_idle"] = states.idle
	var held: Dictionary = {}
	for direction in states.idle:
		var clip: Dictionary = states.idle[direction].duplicate()
		clip.frames = [clip.frames[0]]
		held[direction] = clip
	for action in ["condition_paralizada", "condition_petrificada", "condition_aturdida", "condition_incapacitada"]:
		states[action] = held
	if states.has("walk"):
		for action in ["run", "stealth"]:
			if states.has(action):
				continue
			var paced: Dictionary = {}
			for direction in states.walk:
				var clip: Dictionary = states.walk[direction].duplicate()
				clip.fps = 15.0 if action == "run" else 6.0
				paced[direction] = clip
			states[action] = paced
			profile.clips[action] = paced.se
		var starts: Dictionary = {}
		var stops: Dictionary = {}
		for direction in states.walk:
			var step: Dictionary = states.walk[direction]
			var rest: Dictionary = states.idle[direction]
			if rest.frames.size() < 8 or step.frames.size() < 8:
				continue
			starts[direction] = _ghoul_transition(_clip_frames_for_transition(rest, 5, 7) + _clip_frames_for_transition(step, 2, 8), 14.0)
			stops[direction] = _ghoul_transition(_clip_frames_for_transition(step, 6, 8) + _clip_frames_for_transition(rest, 0, 6), 12.0)
		states["start"] = starts
		states["stop"] = stops
	if states.has("fall"):
		var prone: Dictionary = {}
		var stand: Dictionary = {}
		for direction in states.fall:
			var clip: Dictionary = states.fall[direction].duplicate()
			clip.frames = [clip.frames.back()]
			clip.loop = true
			prone[direction] = clip
			clip = states.fall[direction].duplicate()
			clip.frames = clip.frames.duplicate()
			clip.frames.reverse()
			stand[direction] = clip
		for action in ["prone", "defeated", "condition_derribada", "condition_inconsciente"]:
			states[action] = prone
			profile.clips[action] = prone.se
		states["stand"] = stand
		profile.clips["stand"] = stand.se

static func _mirrored(clip: Dictionary) -> Dictionary:
	var mirrored := clip.duplicate()
	mirrored.flip_h = true
	return mirrored

static func _clip_frames_for_transition(clip: Dictionary, first: int, limit: int) -> Array:
	var frames: Array = clip.frames.slice(first, limit)
	if not bool(clip.get("flip_h", false)):
		return frames
	return frames.map(func(frame: Dictionary) -> Dictionary:
		var reflected := frame.duplicate()
		reflected["flip_h"] = true
		return reflected
	)

static func _ghoul_transition(frames: Array, fps: float) -> Dictionary:
	return {"frames": frames, "fps": fps, "loop": false, "drawn_motion": true}

static func with_animations(profile: Dictionary,definition: Dictionary) -> Dictionary:
	for animation in data().get("animations",{}).values():
		if animation.character!=definition.id or animation.anatomy!=definition.anatomy: continue
		var streamed: bool = animation.action in STREAMED_WATER_ACTIONS and animation.character in ["mia", "mike", "maria"]
		var frames: Array = [] if streamed else _animation_frames(animation)
		if frames.is_empty() and not streamed: continue
		var clip: Dictionary={"frames":frames,"fps":animation.fps,"loop":animation.get("loop",false),"drawn_motion":true,"modular_definition":animation.id,"events":animation.get("events",[])}
		if streamed:
			clip["deferred_animation"] = animation.id
		var action: String=animation.action; var direction: String=animation.get("direction","s")
		if not profile.has("dir_states"): profile.dir_states={}
		if not profile.dir_states.has(action): profile.dir_states[action]={}
		profile.dir_states[action][direction]=clip
		if direction=="s": profile.clips[action]=clip
		if action=="idle" and animation.get("production",{}).get("method","")=="reuse-existing-authored-idle-row":
			# NPC ambience alternates idle/combat_idle. Keep its reused stance
			# aliases on the same registered frames so the root never jumps.
			var old_stance: Dictionary=profile.clips.get("combat_idle",{})
			for alias in ["combat_idle","ready","dodge","help","search","study","interact"]:
				if profile.clips.get(alias,{})==old_stance: profile.clips[alias]=clip
			if not profile.dir_states.has("combat_idle"): profile.dir_states.combat_idle={}
			profile.dir_states.combat_idle[direction]=clip
	return profile

static func load_water_clip(clip: Dictionary) -> Dictionary:
	var id := str(clip.get("deferred_animation", ""))
	if id.is_empty():
		return clip
	if _water_clips.has(id):
		var cached: Dictionary = _water_clips[id]
		_water_clips.erase(id)
		_water_clips[id] = cached
		return cached
	var loaded := clip.duplicate()
	loaded.frames = _animation_frames(data().animations[id])
	if loaded.frames.is_empty():
		return {}
	if _water_clips.size() >= WATER_CLIP_CACHE_LIMIT:
		_water_clips.erase(_water_clips.keys()[0])
	_water_clips[id] = loaded
	return loaded

static func _animation_frames(animation: Dictionary) -> Array:
	var frames: Array = []
	for frame in animation.get("runtimeFrames", []):
		var image := Image.load_from_file(ProjectSettings.globalize_path(frame.file))
		if image == null or image.is_empty():
			continue
		var height: float = image.get_height()
		var pivot: Array = frame.pivot
		var mirror := bool(animation.get("mirrorHorizontally", false))
		if mirror:
			image.flip_x()
		var pivot_u := 1.0 - float(pivot[0]) if mirror else float(pivot[0])
		var source_width := image.get_width()
		var pivot_x := pivot_u * source_width
		var half_width := ceili(maxf(pivot_x, source_width - pivot_x))
		var padding_x := roundi(half_width - pivot_x)
		var padded := Image.create(half_width * 2, image.get_height(), false, Image.FORMAT_RGBA8)
		padded.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(padding_x, 0))
		image = padded
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var pose := {"tex": ImageTexture.create_from_image(image), "height_scale": height / float(animation.referenceHeight), "floor_offset": float(pivot[1]) - 1.0, "visual_pivot": Vector2(0.5, float(pivot[1]))}
		if animation.has("soleContact"):
			var sole: Array = animation.soleContact
			var sole_u := 1.0 - float(sole[0]) if mirror else float(sole[0])
			pose["sole_contact"] = Vector2((sole_u * source_width + padding_x) / image.get_width(), float(sole[1]))
		if animation.has("restVolume"):
			pose["rest_volume"] = animation.restVolume
			pose["rest_contour"] = _rest_contour(image)
			pose["rest_blanket"] = animation.get("restBlanket", {})
			var sculpt: Dictionary = animation.get("restSculpt", {}).duplicate(true)
			if not sculpt.is_empty():
				var nose_u := float(sculpt.nose[0])
				if mirror:
					nose_u = 1.0 - nose_u
				sculpt.nose[0] = (nose_u * source_width + padding_x) / image.get_width()
				sculpt.faceHalfWidth = float(sculpt.faceHalfWidth) * source_width / image.get_width()
			pose["rest_sculpt"] = sculpt
		frames.append(pose)
	return frames

static func _rest_contour(image: Image) -> Array[PackedVector2Array]:
	var contour: Array[PackedVector2Array] = []
	for row in range(73):
		var y := roundi(float(row) / 72.0 * (image.get_height() - 1))
		var spans := PackedVector2Array()
		var start := -1
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a >= 0.5:
				if start < 0: start = x
			elif start >= 0:
				# Ignore isolated outline pixels. Real gaps between boots stay open.
				if x - start >= 5:
					spans.append(Vector2(start, x) / float(image.get_width()))
				start = -1
		if start >= 0 and image.get_width() - start >= 5:
			spans.append(Vector2(float(start) / image.get_width(), 1.0))
		contour.append(spans)
	return contour
static func compatible(character_id: String,item_id: String) -> Dictionary:
	var d:=character(character_id)
	var item: Dictionary=data().get("equipment",{}).get(item_id,{})
	if d.is_empty() or item.is_empty(): return {"ok":false,"reason":"Recurso no registrado"}
	if str(item.get("review",{}).get("visual","")).begins_with("rejected"): return {"ok":false,"reason":"Este acabado fue rechazado y está en revisión"}
	if d.anatomy not in item.get("anatomies",[]): return {"ok":false,"reason":"Este objeto no es compatible con la anatomía"}
	if item.slot not in d.get("equipmentSlots",[]): return {"ok":false,"reason":"Esta ranura todavía no está adaptada"}
	if item.slot in d.get("embeddedSlots",[]) and not item.has("replacementMask"): return {"ok":false,"reason":"El equipo original está pintado: falta una máscara de reemplazo revisada"}
	return {"ok":true}
