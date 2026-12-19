extends RefCounted
const Campaign = preload("res://scripts/vtt_campaign_data.gd")
const Book = preload("res://combat/combat_catalogue.gd")

static func roster(count: int, party:=false) -> Array:
	var result := []
	for actor in Campaign.create_default_actors():
		if actor.id!="maria":
			if not party or actor.id not in ["mia","mike"]: continue
			var cleric: bool = actor.id=="mia"
			if cleric: actor.name = "Mía"
			var caster := Book.profile(actor.id)
			caster.resources = {"spell-slot-1":{"label":"Espacios nivel 1","current":2,"max":2}}
			actor.merge({"kind":"player","skin":"cleric" if cleric else "wizard",
				"height":1.3 if cleric else 1.8,"eye":1.11 if cleric else 1.6,
				"spawn":Vector2i(0,5) if cleric else Vector2i(1,7),
				"saves":{"wis":5,"cha":3} if cleric else {"int":5,"wis":3},
				"ammunition":{},"loadout":Book.actions(actor.id).filter(func(action): return action.get("resolution","")!="guided"),"profile":caster})
			result.append(actor)
			continue
		var actions: Array = Book.actions(actor.id).filter(func(a): return a.id!="steady-aim")
		var profile := Book.profile(actor.id)
		profile.ruleTraits.merge({"nimble":true,"lucky":true,"naturallyStealthy":true})
		actor.merge({"kind":"player","skin":"rogue","height":1.02,"eye":.86,"spawn":Vector2i(2,5),
			"ground_scale":{"prone":.50,"defeated":.38},
			"saves":{"dex":5,"int":3},"stealth":7,"ammunition":{"arrow":20,"dagger":2},
			"loadout":actions,"profile":profile,"light":"dagger","thrown":"thrown-dagger"})
		result.append(actor)
	result.sort_custom(func(a,b): return a.id=="maria" and b.id!="maria")
	var sailors := Campaign.create_retreat_opening_enemies()
	var spawns := [Vector2i(8,5),Vector2i(10,2),Vector2i(9,7),Vector2i(12,6),Vector2i(9,0),Vector2i(12,8),Vector2i(11,2),Vector2i(7,1)]
	for i in clampi(count,1,spawns.size()):
		var actor: Dictionary = sailors[i%sailors.size()].duplicate(true)
		actor.id = "zombie" if i==0 else "zombie-%d"%(i+1)
		actor.name = "Marinero %d"%(i+1)
		actor.merge({"kind":"enemy","skin":"zombie" if i%4==0 else "zombie-%d"%(i%4+1),
			"height":1.75,"eye":1.42,"spawn":spawns[i],"loadout":Book.actions(actor.id),
			"profile":Book.profile(actor.id),"passive":8,"voice":"undead"})
		result.append(actor)
	return result
