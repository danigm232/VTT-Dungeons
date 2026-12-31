extends SceneTree
func _initialize():
	call_deferred("check_roles")
func check_roles():
	var builder=load("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
	root.add_child(builder)
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	builder.build_all()
	var roles={}
	var errors=0
	for entry in builder.spawned_npcs.values():
		if entry.char_id not in ["sw-myconid-adult","sw-myconid-sprout","sw-sinensa"]:continue
		if not entry.has("fauna"):
			errors+=1
			continue
		var role=entry.fauna.role
		roles[role]=roles.get(role,0)+1
		entry.fauna.tick(0.1)
		if entry.sprite.texture==null or entry.fps!=10:errors+=1
	print("Colony roles ",roles)
	for role in {"meld":4,"healer":2,"ill":1,"compost":3,"idle":6}:
		if roles.get(role,0)!={"meld":4,"healer":2,"ill":1,"compost":3,"idle":6}[role]:errors+=1
	builder.set_sinensa_recovered(true)
	var king=builder.spawned_npcs["NPC_B5_Sinensa"]
	king.fauna.tick(0.1)
	if not king.pose.begins_with("rise"):errors+=1
	king.fauna.tick(1.7)
	if king.fauna.role!="recovered" or king.pose.begins_with("rise"):errors+=1
	print("Colony setup errors ",errors)
	builder.free()
	cam.free()
	quit(errors)
