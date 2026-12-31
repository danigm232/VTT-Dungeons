extends SceneTree
## Run with --path prototypes/godot-retiro. Pass the export directory in IDLE_PATH.
## Run scripts/bake-compass-idles.py heroes <directory> and the octopus mode from repo root.
func _initialize():
	var dest := OS.get_environment("IDLE_PATH")
	if not dest.is_absolute_path() or DirAccess.make_dir_recursive_absolute(dest) != OK:
		quit(1)
		return
	for hero in ["mia", "mike", "maria"]:
		var body = load("res://scripts/player_token.gd").new()
		body._load_character_profile(hero)
		# Use the base catalogue, bypassing the new cycles during regeneration.
		var authored: Dictionary = body.char_profile.get("dir_states", {}).get("idle", {})
		for direction in ["s", "se", "e", "ne", "n", "nw", "w", "sw"]:
			var clip: Dictionary = authored.get(direction, body.char_profile.dir_idle.get(direction, {}))
			if clip.is_empty():
				quit(1)
				return
			var img: Image = clip.frames[0].tex.get_image()
			img.clear_mipmaps()
			if img.save_png(dest.path_join(hero+"-idle-"+direction+".png")) != OK:
				quit(1)
				return
		body.free()
	quit()
