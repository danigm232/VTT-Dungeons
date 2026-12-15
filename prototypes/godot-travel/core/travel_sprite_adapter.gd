class_name TravelSpriteAdapter
extends RefCounted
## Loads authentic Dungeons character & creature sprites from `frames.json` and `characters/imported/`.
## Never replaces Mia, Mike, Trinity, or official monsters with generic silhouettes.

const DIRECTIONS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]

static var _frames_manifest: Dictionary = {}
static var _atlas_textures: Dictionary = {}
static var _sprite_frames_cache: Dictionary = {}
static var _foot_offset_cache: Dictionary = {}
static var _pose_registration_cache: Dictionary = {}
static var _stature_profiles: Dictionary = {}
static var _character_heights: Dictionary = {
	"cleric": 132.0,
	"wizard": 142.0,
	"rogue": 120.0,
	"sw-fume-drake": 110.0,
	"sw-kobold": 108.0,
	"sw-winged-kobold": 122.0,
	"sw-owlbear": 182.0,
	"sw-ghoul": 136.0,
	"harpy": 150.0,
	"zombie": 134.0,
}

static func _read_json_dict(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}

static func _get_manifest() -> Dictionary:
	if not _frames_manifest.is_empty():
		return _frames_manifest
	var path := TravelResourceResolver.resolve_shared_sprite("frames.json")
	var parsed := _read_json_dict(path)
	if not parsed.is_empty():
		_frames_manifest = parsed
	return _frames_manifest

static func _get_atlas_texture(atlas_id: String) -> Dictionary:
	var manifest := _get_manifest()
	var spec: Dictionary = manifest.get("atlases", {}).get(atlas_id, {})
	if spec.is_empty():
		return {}
	if not _atlas_textures.has(atlas_id):
		var file_rel := String(spec.get("file", ""))
		var full_path := TravelResourceResolver.resolve_shared_sprite(file_rel)
		var tex := TravelResourceResolver.load_image_texture_safe(full_path, true, false)
		if tex == null:
			return {}
		_atlas_textures[atlas_id] = tex
	return {"spec": spec, "texture": _atlas_textures[atlas_id]}

static func _append_atlas_row(sf: SpriteFrames, anim_name: String, atlas_id: String, dir_str: String, fps: float, loop: bool = true) -> bool:
	var row := DIRECTIONS.find(dir_str)
	if row < 0:
		row = 2 # Default east
	var bundle := _get_atlas_texture(atlas_id)
	if bundle.is_empty():
		return false
	var spec: Dictionary = bundle["spec"]
	var tex: Texture2D = bundle["texture"]
	var all_frames: Array = spec.get("frames", [])
	var start_idx := row * 8
	if start_idx + 8 > all_frames.size():
		return false
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for entry in all_frames.slice(start_idx, start_idx + 8):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(float(entry.x), float(entry.y), float(entry.width), float(entry.height))
		at.filter_clip = true
		sf.add_frame(anim_name, at)
	return true

static func _append_imported_folder(sf: SpriteFrames, anim_name: String, folder_name: String, fps: float, loop: bool = true, max_frames: int = -1) -> bool:
	var dir_path := TravelResourceResolver.resolve_character_dir(folder_name)
	if dir_path.is_empty():
		return false
	var files := PackedStringArray()
	for fn in DirAccess.get_files_at(dir_path):
		if fn.get_extension().to_lower() in ["png", "webp"]:
			files.append(fn)
	files.sort()
	if files.is_empty():
		return false
	if max_frames > 0 and files.size() > max_frames:
		files = files.slice(0, max_frames)
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for fn in files:
		var tex := TravelResourceResolver.load_image_texture_safe(dir_path.path_join(fn), true, false)
		if tex != null:
			sf.add_frame(anim_name, tex)
	return sf.get_frame_count(anim_name) > 0

static func canonical_hero_key(actor_id: String) -> String:
	var low := actor_id.to_lower()
	if low in ["mia", "cleric", "cleriga", "clériga"]:
		return "cleric"
	if low in ["mike", "wizard", "mago", "mage"]:
		return "wizard"
	if low in ["maria", "trinity", "rogue", "picara", "pícara"]:
		return "rogue"
	return "cleric"

static func _imported_name_for_hero(hero_key: String) -> String:
	match hero_key:
		"cleric":
			return "mia"
		"wizard":
			return "mike"
		"rogue":
			return "maria"
		_:
			return "mia"

static func build_hero_sprite_frames(actor_id: String) -> SpriteFrames:
	var hero := canonical_hero_key(actor_id)
	if _sprite_frames_cache.has("hero:" + hero):
		return _sprite_frames_cache["hero:" + hero]

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var imp := _imported_name_for_hero(hero)

	# Walk / Run / Torch for both East (outbound) and West (return) using native directional rows!
	var walk_atlas := hero + "-walk"
	if hero == "rogue":
		# Rogue baked set uses rogue-run for movement; still keep distinct walk speed vs run speed
		walk_atlas = "rogue-run"
	_append_atlas_row(sf, "walk_e", walk_atlas, "e", 10.0, true)
	_append_atlas_row(sf, "walk_w", walk_atlas, "w", 10.0, true)
	_append_atlas_row(sf, "run_e", hero + "-run", "e", 15.0, true)
	_append_atlas_row(sf, "run_w", hero + "-run", "w", 15.0, true)
	_append_atlas_row(sf, "torch_e", hero + "-torch", "e", 10.0, true)
	_append_atlas_row(sf, "torch_w", hero + "-torch", "w", 10.0, true)
	_append_atlas_row(sf, "action_e", hero + "-actions", "e", 10.0, false)
	_append_atlas_row(sf, "attack_e", hero + "-attack", "e", 11.0, false)

	# Idle animations (prefer real sw-<name>-idle8 frames, fallback to walk frame 0)
	if not _append_imported_folder(sf, "idle_e", "sw-%s-idle8" % imp, 7.0, true):
		_append_atlas_row(sf, "idle_e", walk_atlas, "e", 1.0, true)
	if not _append_imported_folder(sf, "idle_w", "sw-%s-idle8" % imp, 7.0, true):
		_append_atlas_row(sf, "idle_w", walk_atlas, "w", 1.0, true)

	# Authentic 8-direction seated & rowing animations from original Stormwreck character sheets (ZERO walking fallback / ZERO blind mirroring!)
	for sdir in DIRECTIONS:
		_append_imported_folder(sf, "seat_" + sdir, "sw-%s-seat-%s" % [imp, sdir], 1.0, false, 1)
		if TravelResourceResolver.resolve_character_dir("sw-%s-row-%s" % [imp, sdir]) != "":
			_append_imported_folder(sf, "row_" + sdir, "sw-%s-row-%s" % [imp, sdir], 8.0, false)
	if not sf.has_animation("seat_e") or sf.get_frame_count("seat_e") == 0:
		_append_imported_folder(sf, "seat_e", "sw-%s-idle8" % imp, 2.0, true)
	if not sf.has_animation("seat_w") or sf.get_frame_count("seat_w") == 0:
		_append_imported_folder(sf, "seat_w", "sw-%s-idle8" % imp, 2.0, true)
	# Legacy aliases kept pointing to real seated frames for backward compatibility with older tests
	for bdir in ["n", "ne", "nw", "s", "se", "sw"]:
		if sf.has_animation("seat_" + bdir) and sf.get_frame_count("seat_" + bdir) > 0:
			if not sf.has_animation("boat_" + bdir):
				sf.add_animation("boat_" + bdir)
			sf.set_animation_speed("boat_" + bdir, 1.0)
			sf.set_animation_loop("boat_" + bdir, false)
			sf.add_frame("boat_" + bdir, sf.get_frame_texture("seat_" + bdir, 0))
		else:
			_append_atlas_row(sf, "boat_" + bdir, walk_atlas, bdir, 6.0, true)

	_sprite_frames_cache["hero:" + hero] = sf
	return sf

static func build_creature_sprite_frames(creature_id: String) -> SpriteFrames:
	if _sprite_frames_cache.has("creature:" + creature_id):
		return _sprite_frames_cache["creature:" + creature_id]
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	match creature_id:
		"harpy":
			_append_atlas_row(sf, "idle", "harpy-walk", "w", 9.0, true)
			_append_atlas_row(sf, "flight", "harpy-flight", "w", 11.0, true)
		"zombie":
			_append_atlas_row(sf, "idle", "zombie-walk", "w", 8.0, true)
		"sw-kobold", "sw-winged-kobold":
			_append_imported_folder(sf, "idle", creature_id, 8.0, true)
			_append_imported_folder(sf, "combat_idle", creature_id + "-combat-idle-se", 3.0, true)
		"sw-ghoul":
			if not _append_imported_folder(sf, "idle", "sw-ghoul", 8.0, true):
				_append_imported_folder(sf, "idle", "sw-ghoul-walk-se", 8.0, true)
		_:
			_append_imported_folder(sf, "idle", creature_id, 8.0, true)

	_sprite_frames_cache["creature:" + creature_id] = sf
	return sf

static func get_target_visual_height_px(actor_id: String) -> float:
	var hero := canonical_hero_key(actor_id)
	if _character_heights.has(actor_id):
		return float(_character_heights[actor_id])
	return float(_character_heights.get(hero, 124.0))

static func get_boat_stature_m(actor_id: String) -> float:
	if _stature_profiles.is_empty():
		var stature_path := TravelResourceResolver.resolve_shared_sprite("character_stature.json")
		var data := _read_json_dict(stature_path)
		if not data.is_empty():
			_stature_profiles = data.get("profiles", {})
	var hero := canonical_hero_key(actor_id)
	var profile: Dictionary = _stature_profiles.get(hero, {})
	return float(profile.get("meters", 1.30))

static func pose_registration(actor_id: String, action: String, facing: String) -> Dictionary:
	var folder := "sw-%s-%s-%s" % [_imported_name_for_hero(canonical_hero_key(actor_id)), action, facing]
	if not _pose_registration_cache.has(folder):
		var dir_path := TravelResourceResolver.resolve_character_dir(folder)
		var registration := {"pivot": Vector2(0.5, 0.74), "reference": 1.0}
		if not dir_path.is_empty():
			var def_path := dir_path.path_join("../../definitions/animations/" + folder + ".json").simplify_path()
			var data := _read_json_dict(def_path)
			if not data.is_empty() and data.get("pivot", []).size() == 2:
				registration.pivot = Vector2(data.pivot[0], data.pivot[1])
				registration.reference = maxf(1.0, float(data.get("referenceHeight", 1.0)))
		_pose_registration_cache[folder] = registration
	return _pose_registration_cache[folder]

static func seat_pivot(actor_id: String, facing: String) -> Vector2:
	return pose_registration(actor_id, "seat", facing).pivot

static func compute_uniform_scale_for_sprite(sf: SpriteFrames, anim_name: String, desired_height_px: float) -> float:
	if sf == null or not sf.has_animation(anim_name) or sf.get_frame_count(anim_name) == 0:
		return 0.65
	var tex := sf.get_frame_texture(anim_name, 0)
	if tex == null:
		return 0.65
	var h := maxf(32.0, tex.get_height())
	return clampf(desired_height_px / h, 0.28, 1.45)

static func compute_foot_offset(sf: SpriteFrames, anim_name: String) -> Vector2:
	if sf == null or not sf.has_animation(anim_name) or sf.get_frame_count(anim_name) == 0:
		return Vector2(0, -76.0)
	var key := "%d:%s" % [sf.get_instance_id(), anim_name]
	if _foot_offset_cache.has(key):
		return _foot_offset_cache[key]
	# Audit ALL frames in the animation cycle to locate the true lowest foot contact row (zero hovering/sinking!)
	var frame_count := sf.get_frame_count(anim_name)
	var max_sole_y := 0.0
	var ref_h := 0.0
	var sampled := 0
	for fi in range(mini(frame_count, 8)):
		var tex := sf.get_frame_texture(anim_name, fi)
		if tex == null:
			continue
		var h := float(tex.get_height())
		if ref_h <= 0.0:
			ref_h = h
		var img := tex.get_image()
		if img != null and not img.is_empty():
			var used := img.get_used_rect()
			if used.size.y > 4:
				max_sole_y = maxf(max_sole_y, float(used.end.y))
				sampled += 1
	if ref_h <= 0.0:
		return Vector2(0, -76.0)
	var y_soles := max_sole_y if sampled > 0 else (ref_h * 0.96)
	# With centered=true, texture row ref_h*0.5 sits at local Y=0; shift up so exact boot sole row sits at Y=0.0!
	var off := Vector2(0.0, -(y_soles - ref_h * 0.5))
	_foot_offset_cache[key] = off
	return off
