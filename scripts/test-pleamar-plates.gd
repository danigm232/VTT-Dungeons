extends SceneTree
func _initialize():
	var builder=load("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
	var actor=load("res://scripts/pleamar/pleamar_fauna_actions.gd").new()
	var sheet=JSON.parse_string(FileAccess.get_file_as_string("res://characters/scopes/pleamar-plates.candidate.json"))
	builder._clips.merge(sheet.animations)
	actor.builder=builder
	actor.spr=Sprite3D.new()
	var count=0
	var slots=0
	for id in sheet.animations:
		var clip=sheet.animations[id]
		actor.kind=clip.character
		var view=clip.direction
		var pose=id.trim_prefix(actor.kind+"-pleamar-")
		var action=pose.trim_prefix("plate").trim_suffix(view)
		actor.e={"sprite":actor.spr,"char_id":actor.kind,"visual_height":1.0,"pose":""}
		for bearing in actor.FACING:
			if bearing.replace("w","e")!=view: continue
			if actor._plate(action,bearing,"")!=pose: continue
			var mirror=bearing.contains("w")
			for i in 10:
				actor._show(pose,(i+0.01)/10.0,mirror)
				if actor.e.pose!=pose or actor.spr.texture==null or actor.spr.flip_h!=mirror or actor.spr.texture!=actor.e.frames[i]: continue
				if bearing==view: count+=1
			slots+=1
	print("PLATES ",count," frames ",slots," slots cache ",builder._frame_cache.size())
	var ok=count==1050 and slots==168 and builder._frame_cache.size()<=builder.FAUNA_CACHE_LIMIT
	actor.spr.free()
	actor.free()
	builder.free()
	quit(int(not ok))

