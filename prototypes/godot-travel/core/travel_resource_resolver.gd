class_name TravelResourceResolver
extends RefCounted
## Resolves shared Dungeons paths identically in BOTH:
## 1) Standalone `prototypes/godot-travel/` project
## 2) Unified `runtime/godot-table/` merged build

static var _cache: Dictionary = {}

static func is_unified_table() -> bool:
	return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://travel")) \
		or ResourceLoader.exists("res://table/table.gd") \
		or FileAccess.file_exists("res://table/table.gd")

static func resolve_travel_asset(rel_path: String) -> String:
	var clean := rel_path.trim_prefix("/")
	if clean.begins_with("res://"):
		return clean
	var candidates := [
		"res://travel/" + clean,
		"res://" + clean,
	]
	for c in candidates:
		if FileAccess.file_exists(c) or ResourceLoader.exists(c):
			return c
	return "res://" + clean

static func resolve_shared_sprite(rel_path: String) -> String:
	var clean := rel_path.trim_prefix("/")
	var key := "spr:" + clean
	if _cache.has(key):
		return _cache[key]
	var candidates := [
		"res://sprites/" + clean,
		"res://../godot-shared/sprites/" + clean,
		"res://../godot-retiro/sprites/" + clean,
	]
	for c in candidates:
		var abs := ProjectSettings.globalize_path(c)
		if FileAccess.file_exists(abs) or ResourceLoader.exists(c):
			_cache[key] = abs if abs.begins_with("/") or abs.contains(":/") or abs.contains(":\\") else c
			return _cache[key]
	return ""

static func resolve_character_dir(folder_name: String) -> String:
	var key := "chr:" + folder_name
	if _cache.has(key):
		return _cache[key]
	var candidates := [
		"res://characters/imported/" + folder_name,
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
	var candidates := [
		"res://assets/ui/fonts/" + font_filename,
		"res://../godot-retiro/assets/ui/fonts/" + font_filename,
		"res://fonts/" + font_filename,
	]
	for c in candidates:
		if ResourceLoader.exists(c):
			var res = ResourceLoader.load(c)
			if res is Font:
				return res
		var abs := ProjectSettings.globalize_path(c)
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
	var candidates := [
		"res://campamentos/assets/audio/" + clean,
		"res://../godot-campamentos/assets/audio/" + clean,
		"res://pecio/assets/audio/" + clean,
		"res://../godot-pecio/assets/audio/" + clean,
		"res://assets/audio/" + clean,
		"res://../godot-retiro/assets/audio/" + clean,
		"res://../../campaigns/stormwreck-isle/public/audio/" + clean,
		"res://../campaigns/stormwreck-isle/public/audio/" + clean,
	]
	for c in candidates:
		if ResourceLoader.exists(c):
			_cache[key] = c
			return c
		var abs := ProjectSettings.globalize_path(c)
		if FileAccess.file_exists(abs):
			_cache[key] = abs
			return abs
	return ""

static func load_image_texture_safe(path_or_res: String, fix_alpha: bool = false, pixel_filter: bool = true) -> Texture2D:
	if path_or_res.is_empty():
		return null
	var cache_key := "tex:" + path_or_res + ("|a" if fix_alpha else "")
	if _cache.has(cache_key) and _cache[cache_key] is Texture2D:
		return _cache[cache_key]
	if path_or_res.begins_with("res://") and ResourceLoader.exists(path_or_res):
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
