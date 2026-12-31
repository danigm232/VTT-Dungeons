extends SceneTree
func _initialize():
	var ok=true
	var n=0
	var body=load("res://scripts/player_token.gd").new()
	for hero in ["cleric","wizard","rogue"]:
		body.char_key=hero
		for state in ["idle","combat_idle"]:
			for d in ["s","se","e","ne","n","nw","w","sw"]:
				var clip=body._pick_clip_from_profile(state,d)
				if clip.get("fps")!=10 or not clip.get("loop",false) or clip.get("frames",[]).size()<30:
					print("FAIL ",hero,state,d)
					ok=false
				else:
					for idx in clip.frames.size():
						if not load("res://characters/compass_idle.gd").materialize(clip.frames,idx):ok=false
						if clip.frames[idx].get("tex")!=null:n+=1
	print("Hero frames ",n)
	body.free()
	if FileAccess.file_exists("res://scripts/pleamar/pleamar_npcs_builder.gd"):
		var builder=load("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
		for file in ["pleamar-idles","pleamar-octopus","pleamar-scar.candidate"]:
			builder._clips.merge(JSON.parse_string(FileAccess.get_file_as_string("res://characters/scopes/"+file+".json")).animations)
		builder._load_rest_cycles()
		var total=0
		for id in builder._clips:
			var clip=builder._clips[id]
			if not clip.id.begins_with("sw-spore-octopus-pleamar-flow"):continue
			var key=id.trim_prefix("sw-spore-octopus-pleamar-")
			var asset=builder._load_character_asset("sw-spore-octopus",key)
			if asset.pose!=key or asset.fps!=10:ok=false
			for idx in asset.frames.size():
				var tex=builder.rest_frame("sw-spore-octopus",key,asset.frames,idx)
				if tex!=null and tex==asset.frames[idx]:total+=1
		print("Octopus frames ",total)
		if total!=608:ok=false
		builder.free()
	quit(int(not ok or n!=1536))
