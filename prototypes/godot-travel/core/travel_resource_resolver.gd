class_name TravelResourceResolver
extends RefCounted
## Resolves shared Dungeons paths identically in BOTH:
## 1) Standalone `prototypes/godot-travel/` project
## 2) Unified `runtime/godot-table/` merged build (where build-godot-table.mjs rewrites res:// -> res://travel/)

const _RES_SCHEME := "res:" + "//"
static var _cache: Dictionary = {}

static func is_unified_table() -> bool:
	return ResourceLoader.exists(_RES_SCHEME + "table/table.gd") \
		or FileAccess.file_exists(_RES_SCHEME + "table/table.gd") \
		or String(ProjectSettings.get_setting("application/config/name", "")).contains("Mesa Stormwreck")

static func resolve_travel_asset(rel_path: String) -> String:
	var clean := rel_path.trim_prefix("/")
	if clean.begins_with("res://") or clean.begins_with(_RES_SCHEME):
		return clean
	# Note: literal "res://" is intentionally relocated to "res://travel/" by build-godot-table.mjs
	return "res://" + clean

static func resolve_shared_sprite(rel_path: String) -> String:
	var clean := rel_path.trim_prefix("/")
	var key := "spr:" + clean
	if _cache.has(key):
		return _cache[key]
	var candidates := [
		_RES_SCHEME + "sprites/" + clean,
		"res://../godot-shared/sprites/" + clean,
		"res://../godot-retiro/sprites/" + clean,
	]
	for c in candidates:
		if ResourceLoader.exists(c) or FileAccess.file_exists(c):
			_cache[key] = c
			return c
		var abs := ProjectSettings.globalize_path(c)
		if FileAccess.file_exists(abs):
			_cache[key] = abs
			return abs
	return ""

static func resolve_character_dir(folder_name: String) -> String:
	var key := "chr:" + folder_name
	if _cache.has(key):
		return _cache[key]
	var candidates := [
		_RES_SCHEME + "characters/imported/" + folder_name,
		"res://../godot-shared/characters/imported/" + folder_name,
		"res://../godot-retiro/characters/imported/" + folder_name,
	]
	for c in candidates:
		var abs := ProjectSettings.globalize_path(c)
		if DirAccess.dir_exists_absolute(abs):
			_cache[key] = abs
			return abs
	return ""

static func resolve_ui_font(font_filename: String) -> Font:
	var table_res := _RES_SCHEME + "assets/ui/fonts/" + font_filename
	if is_unified_table() and ResourceLoader.exists(table_res):
		var res = ResourceLoader.load(table_res)
		if res is Font:
			return res
	var abs_candidates := [
		ProjectSettings.globalize_path(table_res),
		ProjectSettings.globalize_path("res://../godot-retiro/assets/ui/fonts/" + font_filename),
	]
	for abs in abs_candidates:
		if FileAccess.file_exists(abs):
			var ff := FontFile.new()
			if ff.load_dynamic_font(abs) == OK:
				return ff
	return null

static func resolve_audio_path(audio_rel: String) -> String:
	var clean := audio_rel.trim_prefix("/")
	var key := "aud:" + clean
	if _cache.has(key):
		return _cache[key]
	if is_unified_table():
		for c in [
			_RES_SCHEME + "campamentos/assets/audio/" + clean,
			_RES_SCHEME + "campamentos/assets/audio/stormwreck/" + clean,
			_RES_SCHEME + "pecio/assets/audio/" + clean,
			_RES_SCHEME + "assets/audio/" + clean,
			_RES_SCHEME + "assets/audio/stormwreck/" + clean,
		]:
			if ResourceLoader.exists(c):
				_cache[key] = c
				return c
	var ext_candidates := [
		"res://../godot-campamentos/assets/audio/" + clean,
		"res://../godot-campamentos/assets/audio/stormwreck/" + clean,
		"res://../godot-pecio/assets/audio/" + clean,
		"res://../godot-retiro/assets/audio/" + clean,
		"res://../../campaigns/stormwreck-isle/public/audio/" + clean,
		"res://../../campaigns/stormwreck-isle/public/audio/stormwreck/" + clean,
		"res://../campaigns/stormwreck-isle/public/audio/" + clean,
		"res://../campaigns/stormwreck-isle/public/audio/stormwreck/" + clean,
	]
	for c in ext_candidates:
		var abs := ProjectSettings.globalize_path(c)
		if FileAccess.file_exists(abs):
			_cache[key] = abs
			return abs
	return ""

static func load_image_texture_safe(path_or_res: String, fix_alpha: bool = false, _pixel_filter: bool = true) -> Texture2D:
	if path_or_res.is_empty():
		return null
	var cache_key := "tex:" + path_or_res + ("|a" if fix_alpha else "")
	if _cache.has(cache_key) and _cache[cache_key] is Texture2D:
		return _cache[cache_key]
	if path_or_res.begins_with(_RES_SCHEME) and ResourceLoader.exists(path_or_res):
		var loaded = ResourceLoader.load(path_or_res)
		if loaded is Texture2D:
			_cache[cache_key] = loaded
			return loaded
	var abs := ProjectSettings.globalize_path(path_or_res)
	if not FileAccess.file_exists(abs):
		return null
	var img := Image.load_from_file(abs)
	if img == null or img.is_empty():
		return null
	if fix_alpha:
		img.fix_alpha_edges()
	var tex := ImageTexture.create_from_image(img)
	_cache[cache_key] = tex
	return tex
