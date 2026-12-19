extends RefCounted
## Explicit player projection. Previews and dice are computed in Godot.
static func state(lab,id: String) -> Dictionary:
	var e = lab.e
	var data := {"revision":e.revision,"title":lab.public_title(),"own":e.is_hero(id)}
	if not data.own: return data
	var hero: Dictionary = e.rules.actors[id]
	var p: Dictionary = e.rules.pending
	data.merge({"name":hero.name,"bonusInit":hero.initiative_bonus,"slots":hero.resources.get("spell-slot-1",{}).get("current",-1),"hp":hero.hp,"max":hero.hp_max,"movement":hero.movement,"ammo":hero.ammunition,
		"action":not hero.action_used,"bonus":not hero.bonus_used,"reaction":not hero.reaction_used,
		"initiative":e.rules.initiative_pending and hero.init==null,"turn":e.owner()==id,"selection":e.selection,
		"status":" · ".join(hero.conditions),"result":e.result,"detail":e.details(e.preview(e.aim)) if e.owner()==id else "",
		"actions":e.actions(hero),"can_confirm":e.owner()==id and e.preview(e.aim).get("ok",false),"targets":[],
		"maneuvers":e.GUIDED if not hero.action_used else {},"down":"derribada" in hero.conditions})
	var ally: bool = e.owner()==id and e.rules.action_for(id,e.selection).get("healing",false)
	for a in e.rules.actors.values():
		if (a.kind=="player")==ally and not a.dead: data.targets.append({"name":a.name,"x":e.grid.cell(a.position).x,"z":e.grid.cell(a.position).y})
	if p.is_empty():
		data.opportunity = not e.threats.is_empty() and e.owner()==id
	elif p.owner==id:
		data.pending = p.kind
		data.cancel = not p.get("committed",false)
		data.prompt = str(p.label).split(" contra CA")[0]
		if p.get("options",{}).get("sneak",false): data.prompt += " · Furtivo"
	if e.last_die.begins_with(hero.name): data.roll = e.last_die
	return data

static func execute(lab,id: String,payload: Dictionary) -> String:
	var e = lab.e
	if not e.is_hero(id) or int(payload.get("revision",-1))!=e.revision: return "Actualiza el turno."
	var op := str(payload.get("op",""))
	var arg = payload.get("arg",null)
	if op=="aim":
		if payload.has("u") and payload.has("v"):
			if not (payload.u is float and payload.v is float): return "Posición inválida."
			if not (payload.u>=0 and payload.u<=1 and payload.v>=0 and payload.v<=1): return "Fuera del tablero."
			arg = lab.board.pick(Vector2(payload.u,payload.v)*lab.view.size)
		else:
			if not (payload.get("x") is float and payload.get("z") is float): return "Falta la casilla."
			arg = Vector2i(int(payload.x),int(payload.z))
	if op in ["roll","initiative"]:
		if not (arg is float or arg is int) or int(arg)!=arg or arg < (-20 if op=="initiative" else 0) or arg>100: return "Dado inválido."
	if op=="select" and not arg is String: return "Falta una acción."
	if not lab.issue(op,arg,id): return "Acción no disponible. Revisa turno, alcance o dado."
	return ""
