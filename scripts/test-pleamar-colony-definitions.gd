extends SceneTree

# Definition checks only. No encounter, initiative, rolls or live characters.
func _initialize():
	var controller = load("res://combat/combat_controller.gd").new()
	var expected = [
		["Brote micónido",10,7,3,1,"1d4",-1,"1d4",0],
		["Micónido adulto",12,22,6,2,"2d4",0,"2d4",11],
		["Sinensa",13,60,9,3,"3d4",1,"2d4",12]
	]
	var errors = 0
	for row in expected:
		var sb = controller._pleamar_npc_statblock("",row[0],"myconid")
		var actions = {}
		for a in sb.atk: actions[a.id]=a
		var fist = actions.get("myconid-fist",actions.get("sprout-fist"))
		var actual = [row[0],sb.ac,sb.hp,int(sb.speed),fist.attackBonus,fist.damageDice,fist.damageBonus,fist.secondaryDamage.damageDice]
		var spores = actions.get("myconid-hallucination",actions.get("myconid-pacify",{}))
		actual.append(spores.get("save",{}).get("dc",0))
		if actual != row or fist.range.normalMeters!=1.5 or fist.secondaryDamage.damageType!="veneno":
			printerr(actual)
			errors+=1
		if row[8]==12:
			if actions["sinensa-multi"].followUpActionId!=spores.id or actions["sinensa-multi"].attackCount!=2: errors+=1
		elif sb.resources.values()[0].current!=3: errors+=1
		if not actions.has("myconid-rapport"): errors+=1
	print("Colony definitions checked: ",expected.size()," errors: ",errors)
	controller.free()
	quit(errors)
