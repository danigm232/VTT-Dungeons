extends SceneTree
func _initialize():
	var builder=load("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
	var colony="--colony" in OS.get_cmdline_user_args()
	var path="res://characters/scopes/pleamar-%s.candidate.json" % ("colony" if colony else "fauna")
	builder._clips.merge(JSON.parse_string(FileAccess.get_file_as_string(path)).animations)
	var count=0
	var clips=0
	for id in builder._clips:
		var definition=builder._clips[id]
		var who=definition.character
		var key=id.trim_prefix(who+"-pleamar-")
		if who in ["mia","mike","maria"]:
			var frames=load("res://characters/registry.gd")._animation_frames(definition)
			if frames.size()!=definition.runtimeFrames.size():continue
			count+=frames.size()
		else:
			var asset=builder._load_character_asset(who,key)
			if asset.pose!=key or asset.frames.size()!=definition.runtimeFrames.size():continue
			for i in asset.frames.size():
				var tex=builder.rest_frame(who,key,asset.frames,i)
				if tex==null or tex!=asset.frames[i]:
					print("Missing ",id,i)
					continue
				count+=1
		clips+=1
	print("LOADED ",clips," clips / ",count," frames")
	var motions=load("res://scripts/pleamar/pleamar_fauna_actions.gd")
	var coverage=0
	for species in motions.ATTACK:
		if not builder._clips.has(species+"-pleamar-front"):continue
		var selector=motions.new()
		selector.builder=builder
		selector.kind=species
		for bearing in motions.FACING:
			var poses=[selector._bearing_pose("",bearing,""),selector._bearing_pose("move",bearing,""),selector._bearing_pose("rush",bearing,"strike"),selector._bearing_pose("flinch",bearing,"hurt")]
			if colony:
				for prefix in ["fallen"]+{"sw-sinensa":["sick","rise","listen","welcome","visions"],"sw-myconid-adult":["protect","rapport","pacify","ruby","tend","nurse","trance","dreamfold","dreambow","dreamopen"],"sw-myconid-sprout":["carry","gather","spread","alarm","escape"]}[species]:
					poses.append(selector._bearing_pose(prefix,bearing,""))
			if species=="sw-stirge": poses.append(selector._bearing_pose("drink",bearing,"feed"))
			for pose in poses:
				var clip=builder._clips.get(species+"-pleamar-"+pose,{})
				if not clip.is_empty() and clip.direction in [bearing, bearing.replace("w","e")]:
					coverage+=1
				else: print("Missing bearing ",species," ",bearing," ",pose)
		selector.free()
	print("Directional slots ",coverage,"/280" if colony else "/136")
	var retained=0
	for asset in builder._frame_cache.values():
		for tex in asset.frames:
			if tex!=null: retained+=1
	print("Cached creature textures ",retained)
	var bounded=builder._frame_cache.size()<=builder.FAUNA_CACHE_LIMIT
	builder.free()
	if colony: quit(int(clips!=193 or count!=3058 or coverage!=280 or not bounded)); return
	quit(int(clips!=108 or count!=1451 or coverage!=136 or not bounded))
