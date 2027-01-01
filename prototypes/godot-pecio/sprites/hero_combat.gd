extends RefCounted

# Shared by the map, tactical encounter and sprite viewer.
const HEROES := {"wizard":"mike", "rogue":"maria", "cleric":"mia"}
static var _cache := {}

static func clip(skin: String, direction: String, action: String) -> Dictionary:
	if not HEROES.has(skin): return {}
	var id := ""
	var weapon := false
	if action in ["hit", "hit_physical", "hit_fire", "hit_arcane"]:
		id = HEROES[skin] + "-" + direction
	elif action in ["attack_arrow", "sneak_attack_arrow"] and skin == "rogue":
		id = "bow"
		weapon = true
	elif action == "attack_throw" and skin == "cleric":
		id = "mia-axe"
		weapon = true
	else:
		return {}
	if not _cache.has(id):
		var path := ProjectSettings.globalize_path("res://sprites/hero_combat/") + id
		if not FileAccess.file_exists(path + ".json"):
			path = ProjectSettings.globalize_path("res://").path_join("../godot-shared/sprites/hero_combat/").path_join(id)
		if not FileAccess.file_exists(path + ".json"): return {}
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
		var atlas := Image.load_from_file(path + ".webp")
		if atlas == null or atlas.is_empty(): return {}
		var size := Vector2i(info.cell[0], info.cell[1])
		if atlas.get_size() != size * Vector2i(4, 2): return {}
		var frames := []
		for i in 8:
			var frame := atlas.get_region(Rect2(Vector2i(i % 4, i >> 2) * size, size))
			frame.fix_alpha_edges()
			frame.generate_mipmaps()
			frames.append({"tex":ImageTexture.create_from_image(frame), "height_scale":info.height_scale, "floor_offset":info.floor_offset})
		var base := {"frames":frames, "fps":float(info.fps), "drawn_motion":true, "loop":false, "hero_sheet":id}
		if weapon:
			base.release_frame = 4
			var mirrored := base.duplicate()
			mirrored.flip_h = true
			_cache[id + "-left"] = mirrored
		_cache[id] = base
	return _cache[id + "-left" if weapon and direction in ["w", "sw", "nw"] else id]

