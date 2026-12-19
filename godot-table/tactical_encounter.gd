extends RefCounted
## Command boundary shared by DM, LAN and AI. Never serialize the rules object to a client.
const Rules = preload("res://combat/combat_rules.gd")
const Grid = preload("res://table/tactical_grid.gd")
const FIELDS := ["actors","order","active","initiative_pending","round_number","turn_index",
	"turn_serial","pending","effects","followups","sequence","interrupted","visual_queue","serial","completed"]
const BASIC := {"dash":"Correr","disengage":"Destrabarse","dodge":"Esquivar","hide":"Esconderse"}
const GUIDED := {"ready":"Preparar arma","grapple":"Agarrar","shove":"Empujar","drink-potion":"Beber poción",
	"search":"Buscar","study":"Estudiar","use-object":"Usar objeto","pick-lock":"Cerradura",
	"disarm-trap":"Desarmar trampa","influence":"Influir","improvise":"Improvisar"}
signal cue(event: Dictionary)
var rules := Rules.new()
var grid := Grid.new()
var history := []
var ai := true
var aggressive := true
var auto_dice := true
var revision := 0
var result := ""
var message := ""
var selection := "move"
var aim := Vector2i(-1,-1)
var radius := 3.0
var cast := 9.0
var height := 3.0
var template := [Vector2i.ZERO,Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
var player := ""
var route := []
var threats := []
var override_mode := 0
var last_die := ""
var rng := RandomNumberGenerator.new()
var cache := {}
var last_turn := -1

func setup(roster: Array,terrain) -> void:
	grid = terrain
	rules = Rules.new()
	rules.resolved.connect(_resolved)
	player = ""
	for entry in roster:
		var actor: Dictionary = entry.duplicate(true)
		actor.position = grid.cells[actor.spawn]
		var profile = actor.profile
		var actions = actor.loadout
		actor.erase("profile")
		actor.erase("loadout")
		if actor.kind=="player" and player=="": player = actor.id
		rules.register(actor,actions,profile)
	rules.start(rules.actors.keys())
	history.clear()
	result = ""
	last_die = ""
	route.clear()
	threats.clear()
	selection = "move"
	aim = Vector2i(-1,-1)
	last_turn = -1
	override_mode = 0
	message = "Registra las iniciativas o tira por todos."
	_touch()

func _touch() -> void:
	revision += 1
	cache.clear()
	if last_turn!=rules.turn_serial:
		last_turn = rules.turn_serial
		if rules.active and not rules.initiative_pending: message = "Turno de "+current().name
		selection = "move"
		aim = Vector2i(-1,-1)
		override_mode = 0
		route.clear()
		threats.clear()

func _resolved(e: Dictionary) -> void:
	if e.type=="end":
		result = "Retirada" if "Retirada" in e.label else "Victoria" if "enemigos" in e.label else "Derrota"
	elif e.type=="basic" and e.action.id=="dash":
		rules.actors[e.actor].dash_turn = rules.turn_serial
	elif e.type=="action":
		var a: Dictionary = rules.actors[e.actor]
		if e.actor==rules.current_id(): aim = Vector2i(-1,-1)
		a.hidden = false
		if e.action.id in [a.get("light",""),a.get("thrown","")] and e.actor==rules.current_id() and e.action.get("actionCost","action")=="action":
			a.dual_turn = rules.turn_serial
			a.dual_required = 1 if e.action.id==a.get("thrown","") else 2
		var t: Dictionary = rules.actors.get(e.target,{})
		if not t.is_empty():
			if e.action.get("healing",false):
				message = "%s · %s · +%d PG"%[a.name,t.name,e.amount]
				cue.emit(e)
				return
			if e.action.damageType in t.immunities: e.amount = 0
			elif e.action.damageType in t.resistances: e.amount = floori(e.amount/2.0)
			message = "%s · %s · %s"%[a.name,t.name,("−%d PG"%e.amount if e.hit else "Fallo")]
	cue.emit(e)

func checkpoint() -> Dictionary:
	var data := {}
	for k in FIELDS: data[k] = rules.get(k)
	return {"data":data,"route":route,"threats":threats,"aim":aim,"selection":selection,
		"result":result,"last":last_die,"mode":override_mode,"state":rng.state,"message":message}.duplicate(true)

func undo() -> bool:
	if history.is_empty(): return false
	var snapshot: Dictionary = history.pop_back()
	for k in snapshot.data: rules.set(k,snapshot.data[k])
	last_turn = rules.turn_serial
	selection = snapshot.selection
	aim = snapshot.aim
	threats = snapshot.threats
	route = snapshot.route
	result = snapshot.result
	last_die = snapshot.last
	message = snapshot.message
	override_mode = snapshot.mode
	rng.state = snapshot.state
	ai = false
	_touch()
	return true

func current() -> Dictionary:
	return rules.actors.get(rules.current_id(),{})

func is_hero(id: String) -> bool:
	return rules.actors.has(id) and rules.actors[id].kind=="player"

func can_act(a: Dictionary) -> bool:
	return not a.is_empty() and not a.defeated and not a.dead and not rules._incapacitated(a)

func actions(a: Dictionary) -> Dictionary:
	var out := {"move":"Mover"}
	for item in a.actions:
		if item.get("resolution","")=="guided" and item.id!="zombie-grapple": continue
		if item.id==a.get("light","") and a.ammunition.dagger<1: continue
		out[item.id] = item.label.split(" · ")[0]
	if a.get("dual_turn",-1)==rules.turn_serial and not a.bonus_used and a.ammunition.dagger>=a.get("dual_required",2):
		out["offhand"] = "Segunda daga · adicional"
	return out

func weapon(a: Dictionary,key: String) -> Dictionary:
	if key!="offhand": return rules.action_for(a.id,key)
	var item: Dictionary = rules.action_for(a.id,a.light).duplicate(true)
	item.id = "offhand"
	item.dual = a.ammunition.dagger>=2
	item.label = "Segunda daga"
	item.actionCost = "bonus"
	item.damageBonus = mini(0,item.damageBonus)
	return item

func spec(a: Dictionary,key: String) -> Dictionary:
	if Grid.AREAS.has(key):
		return {"shape":key,"normal":cast,"limit":cast,"radius":radius,"width":1.5,"height":height,"offsets":template}
	var attack := weapon(a,key)
	var data: Dictionary = attack.get("range",{})
	var normal := float(data.get("normalMeters",0))
	return {"shape":data.get("kind","melee"),"normal":normal,"limit":data.get("longMeters",normal),"ally":attack.get("healing",false)}

func movement() -> Dictionary:
	var a := current()
	if not cache.has("routes"):
		cache.routes = grid.routes(a,rules.actors,a.movement if can_act(a) and rules.effective_speed(a.id)>0 else 0)
	return cache.routes

func preview(c: Vector2i,key: String=selection) -> Dictionary:
	var a := current()
	if a.is_empty() or not grid.cells.has(c): return {}
	if key=="move":
		var r := movement()
		return {"ok":r.paths.has(c),"cell":c,"meters":r.cost.get(c,0),"footprint":r.paths.get(c,[]),"affected":[]}
	var view := grid.preview(a,rules.actors,spec(a,key),c)
	if not can_act(a) or not rules.pending.is_empty(): view.ok = false
	if view.area:
		if a.action_used: view.ok = false
	elif not actions(a).has(key) or not rules.availability(a.id,weapon(a,key)).is_empty():
		view.ok = false
	return view

func details(view: Dictionary) -> String:
	if view.is_empty(): return "Elige una casilla o una criatura."
	var names := PackedStringArray()
	for id in view.affected:
		var t: Dictionary = rules.actors[id]
		names.append(t.name+(" (aliado)" if t.kind==current().kind else ""))
	var reason := "Válido" if view.ok else "No válido"
	if view.has("ray"):
		if view.ray.blocked: reason = "Bloqueado"
		elif view.ray.cover: reason += " · cobertura +2"
		if view.long: reason += " · alcance largo" if view.meters<=view.spec.limit else " · fuera de alcance"
		if not view.area:
			reason += " · alcance %.1f m"%view.spec.normal
			if view.spec.limit>view.spec.normal: reason += " / %.1f m"%view.spec.limit
		if view.area:
			reason += " · lanzamiento %.1f m"%cast
			if selection!="mask":
				reason += " · %s %.1f m"%["longitud" if selection in ["cone","line"] else "semilado" if selection in ["cube","square"] else "radio",radius]
			else: reason += " · %d casillas de plantilla"%template.size()
	return "%s · distancia %.1f m (%.1f casillas)  %s"%[reason,view.meters,view.meters/Grid.STEP,", ".join(names)]

func die(a: Dictionary) -> int:
	var n := rng.randi_range(1,20)
	return rng.randi_range(1,20) if n==1 and a.traits.get("lucky",false) else n

func dice(expr: String,crit: bool) -> int:
	var parts := expr.split("d")
	var total := 0
	for i in int(parts[0])*(2 if crit else 1): total += rng.randi_range(1,int(parts[1]))
	return total

func roll_pending(value: int=0) -> bool:
	var p: Dictionary = rules.pending
	if p.is_empty(): return false
	var a: Dictionary = rules.actors[p.owner]
	var kind: String = p.kind
	var healing: bool = p.get("action",{}).get("healing",false)
	var display := ""
	if kind in ["guided","withdraw","basic"]: value = 1
	elif value==0:
		if kind=="damage":
			var crit := bool(p.get("critical",false))
			value = dice(p.action.damageDice,crit)
			if p.options.get("sneak",false): value += dice(a.traits.sneakAttackDice,crit)
		else:
			value = die(a)
			var mode := int(p.get("roll_mode",0))
			if mode:
				var second := die(a)
				display = "%d / %d → "%[value,second]
				value = maxi(value,second) if mode>0 else mini(value,second)
	var was_down: bool = a.defeated
	var victim: String = p.get("target","")
	var move_owner: String = p.owner
	if not rules.submit(value,p.owner,"lab-%d-%d"%[revision,rules.completed.size()]): return false
	if kind=="withdraw":
		cue.emit({"type":"basic","actor":move_owner,"action":{"id":"withdraw"}})
		if rules.active: rules.finish("Retirada")
	elif kind=="basic":
		message = "Maniobra confirmada. El DM aplica los efectos de mesa."
	elif kind=="guided" and rules.actors.has(victim):
		rules.add_condition(victim,"apresada")
	elif kind=="fortitude" or kind=="death":
		if was_down and not a.defeated: cue.emit({"type":"fortitude" if kind=="fortitude" else "stand","actor":move_owner})
	if kind not in ["withdraw","guided","basic"]:
		last_die = "%s · %s%s%d"%[a.name,{"attack":"Ataque ", "damage":"Curación " if healing else "Daño ","death":"Muerte ","fortitude":"Fortaleza "}.get(kind,"Dado "),display,value]
		cue.emit({"type":"dice"})
	return true

func attack(a: Dictionary,key: String,v: Dictionary,reaction:=false) -> bool:
	var item := weapon(a,key)
	var opts := {"advantage":a.get("hidden",false) or override_mode==1,"disadvantage":override_mode==-1,"cover":v.ray.cover}
	if key=="offhand": a.actions.append(item)
	var ok: bool = rules.react(a.id,key,v.target,"opportunity",opts) if reaction else rules.declare(a.id,key,v.target,opts)
	if key=="offhand": a.actions.pop_back()
	if not ok: return false
	var p: Dictionary = rules.pending
	if p.kind=="attack" and a.traits.has("sneakAttackDice") and a.sneak_turn!=rules.turn_serial and (item.get("finesse",false) or item.range.kind=="ranged"):
		var ally := false
		for other in rules.actors.values():
			if other.id!=a.id and other.kind==a.kind and can_act(other) and rules.distance(other.id,v.target)<=1.5: ally = true
		p.options.sneak = p.roll_mode>0 or (ally and p.roll_mode==0)
	override_mode = 0
	return true

func area(v: Dictionary) -> bool:
	var a := current()
	if not rules.basic(a.id,"improvise",{"dm_confirmed":true}): return false
	var amount := dice("2d6",false)
	last_die = "Área · 2d6 = %d"%amount
	for id in v.affected:
		var t: Dictionary = rules.actors[id]
		var save: int = die(t)+rules._save_modifier(id,"dex")
		var n := floori(amount/2.0) if save>=13 else amount
		rules.damage(id,n,"fuego")
		cue.emit({"type":"area","target":id,"amount":n})
	rules._next_followup()
	rules._auto_end()
	return true

func melee(a: Dictionary) -> String:
	for item in a.actions:
		if item.range.kind=="melee" and not item.has("resolution") and actions(a).has(item.id): return item.id
	return ""

func opportunity(a: Dictionary,c: Vector2i) -> Array:
	var out := []
	if a.stance=="disengage": return out
	for b in rules.actors.values():
		if b.kind==a.kind or not can_act(b) or b.reaction_used or melee(b)=="": continue
		if rules.distance(a.id,b.id)<=Grid.STEP and Grid.distance(b.position,grid.cells[c])>Grid.STEP and not grid.sight(b.position+Vector3.UP*b.eye,a.position+Vector3.UP*a.eye).blocked:
			out.append(b.id)
	return out

func walk() -> void:
	var a := current()
	var path := [a.position]
	var gait := "walk"
	if "derribada" in a.conditions: gait = "crawl"
	elif a.get("hidden",false): gait = "stealth"
	elif a.get("dash_turn",-1)==rules.turn_serial: gait = "run"
	while not route.is_empty() and can_act(a):
		var c: Vector2i = route.front()
		if threats.is_empty(): threats = opportunity(a,c)
		if not threats.is_empty() and threats.front()!="": break
		threats.clear()
		var occupied: bool = grid.occupants(rules.actors).has(c)
		if not rules.spend_movement(a.id,Grid.STEP,occupied):
			route.clear()
			break
		route.pop_front()
		a.position = grid.cells[c]
		a.hidden = false
		path.append(a.position)
	if path.size()>1: cue.emit({"type":"move","actor":a.id,"path":path,"gait":gait})

func settle() -> void:
	if not rules.pending.is_empty() or not rules.active or rules.initiative_pending: return
	if not rules.actors.values().any(func(h): return h.kind=="player" and not h.dead and not (h.defeated and h.stable)):
		rules.finish("Derrota")
		return
	if not can_act(current()):
		route.clear()
		threats.clear()
	elif not route.is_empty(): walk()

func initiative(id: String,value: int=-99) -> bool:
	var a: Dictionary = rules.actors[id]
	if value==-99: value = die(a)+a.initiative_bonus
	return rules.submit_initiative(id,value)

func owner() -> String:
	if not rules.pending.is_empty(): return rules.pending.owner
	if not threats.is_empty() and threats.front()!="": return threats.front()
	return rules.current_id()

func request_maneuver(a: Dictionary,key: String) -> bool:
	if not is_hero(a.id) or not GUIDED.has(key) or not can_act(a): return false
	var context := {}
	var prep := ""
	var label: String = GUIDED[key]
	if key=="ready":
		if selection=="move" or selection=="offhand" or not actions(a).has(selection):
			return rules.error("Primero selecciona el arma que quieres preparar.")
		prep = selection
		label += " · "+actions(a)[selection]
	elif key in ["grapple","shove","influence"]:
		var id: String = grid.occupants(rules.actors).get(aim,"")
		if id=="" or id==a.id or rules.actors[id].defeated: return rules.error("Elige un objetivo en el tablero.")
		var t: Dictionary = rules.actors[id]
		if grid.sight(a.position+Vector3.UP*a.eye,t.position+Vector3.UP*t.eye).blocked: return rules.error("Hay un obstáculo.")
		context.target = id
		label += " · "+t.name
	elif key in ["search","use-object","pick-lock","disarm-trap"]:
		if not grid.cells.has(aim): return rules.error("Señala la casilla de la prueba.")
		context.point = grid.cells[aim]
		if key!="search" and Grid.distance(a.position,context.point)>Grid.STEP: return rules.error("Elige una casilla al alcance.")
		context.object_label = "Objeto de prueba "+str(aim)
	return rules.request_basic(a.id,key,label,prep,context)

func trigger_ready(id: String,source: String=player) -> bool:
	if not is_hero(source): return false
	var a: Dictionary = rules.actors[source]
	if a.stance!="ready" or a.readied_action=="" or not rules.actors.has(id) or not can_act(a): return false
	var key: String = a.readied_action
	var v := grid.preview(a,rules.actors,spec(a,key),grid.cell(rules.actors[id].position))
	if not v.get("ok",false): return rules.error("Objetivo fuera de alcance o sin visión.")
	return rules.react(a.id,key,id,"ready",{"cover":v.ray.cover})

func command(op: String,arg: Variant=null,seat: String="") -> bool:
	rules.last_error = ""
	if not seat.is_empty():
		if not is_hero(seat) or (seat!=owner() and op!="initiative"): return false
		if op not in ["initiative","select","aim","confirm","roll","cancel","end","dash","hide","dodge","disengage","withdraw","react","pass","maneuver","posture"]: return false
		if op=="select" and Grid.AREAS.has(str(arg)): return false
		if op=="confirm" and Grid.AREAS.has(selection): return false
		if op=="roll" and rules.pending.get("kind","") in ["guided","withdraw","basic"]: return false
	if op=="undo": return undo()
	if op=="restart": return false
	if op=="ai":
		ai = not ai
		_touch()
		return true
	if not rules.active: return false
	var a := current()
	var snap := checkpoint()
	var ok := false
	if op=="initiative" and rules.initiative_pending:
		ok = initiative(player if seat.is_empty() else seat,int(arg))
	elif op=="all" and rules.initiative_pending:
		for id in rules.order.duplicate():
			if rules.actors[id].init==null: ok = initiative(id)
	elif op=="edit" and rules.actors.has(arg.id):
		var t: Dictionary = rules.actors[arg.id]
		if arg.key=="init":
			if rules.initiative_pending and t.init==null: ok = initiative(t.id,arg.value)
			else:
				var keep := rules.current_id()
				var index := rules.order.duplicate()
				t.init = int(arg.value)
				if not rules.initiative_pending:
					rules.order.sort_custom(func(x,y):
						return index.find(x)<index.find(y) if rules.actors[x].init==rules.actors[y].init else rules.actors[x].init>rules.actors[y].init)
					rules.turn_index = rules.order.find(keep)
				ok = true
		elif arg.key=="hp":
			var was_down: bool = t.defeated
			t.hp = clampi(int(arg.value),0,t.hp_max)
			t.dead = t.hp==0 and t.kind=="enemy"
			t.defeated = t.hp==0
			if t.hp>0:
				rules.heal(t.id,1)
				t.hp = mini(arg.value,t.hp_max)
				if rules.pending.get("owner","")==t.id and rules.pending.kind in ["death","fortitude"]:
					rules.pending.clear()
					rules._next_followup()
			if was_down!=t.defeated: cue.emit({"type":"fall" if t.defeated else "stand","actor":t.id})
			ok = true
		elif arg.key in ["ac","movement","speed"]:
			t[arg.key] = clampf(arg.value,0,99)
			ok = true
		elif arg.key=="condition":
			if arg.value in t.conditions: t.conditions.erase(arg.value)
			else: rules.add_condition(t.id,arg.value)
			ok = true
		if ok: rules._auto_end()
	elif not rules.pending.is_empty():
		if op=="roll": ok = roll_pending(int(arg))
		elif op=="cancel":
			var reactor: String = rules.pending.get("actor","") if rules.pending.get("options",{}).get("trigger","")=="opportunity" else ""
			ok = rules.cancel()
			if ok and reactor!="":
				threats.erase("")
				threats.push_front(reactor)
	elif not threats.is_empty():
		if op in ["react","pass"]:
			var b: Dictionary = rules.actors[threats.front()]
			var v := grid.preview(b,rules.actors,spec(b,melee(b)),grid.cell(a.position))
			ok = op=="pass" or attack(b,melee(b),v,true)
			if ok:
				threats.pop_front()
				if threats.is_empty(): threats.append("")
	elif not a.is_empty():
		match op:
			"maneuver": ok = arg is String and request_maneuver(a,arg)
			"trigger": ok = trigger_ready(arg.target,arg.actor) if arg is Dictionary else arg is String and trigger_ready(arg)
			"posture":
				if not can_act(a) or not is_hero(a.id): return false
				if "derribada" in a.conditions:
					var speed := rules.effective_speed(a.id)
					if speed<=0 or a.movement<speed*.5: return rules.error("Necesitas la mitad de tu velocidad para levantarte.")
					a.movement -= speed*.5
					a.conditions.erase("derribada")
					cue.emit({"type":"stand","actor":a.id})
				else:
					rules.add_condition(a.id,"derribada")
					cue.emit({"type":"fall","actor":a.id})
				ok = true
			"end": ok = rules.next_turn(a.id)
			"withdraw": ok = rules.request_withdraw(a.id)
			"select":
				if not actions(a).has(str(arg)) and not Grid.AREAS.has(str(arg)): return false
				selection = str(arg)
				aim = Vector2i(-1,-1)
				_touch()
				return true
			"aim":
				if not grid.cells.has(arg): return false
				aim = arg
				_touch()
				return true
			"dash","disengage","dodge": ok = rules.basic(a.id,op)
			"hide":
				var obscure := true
				for foe in rules.actors.values():
					if foe.kind==a.kind or not can_act(foe): continue
					var ray := grid.sight(foe.position+Vector3.UP*foe.eye,a.position+Vector3.UP*a.eye)
					if not ray.blocked and not ray.cover: obscure = false
				if not obscure: return rules.error("Busca cobertura para esconderte.")
				ok = rules.basic(a.id,"hide",{"dm_confirmed":true})
				if ok:
					var total: int = die(a)+a.get("stealth",0)
					a.hidden = true
					for foe in rules.actors.values():
						if foe.kind!=a.kind and total<foe.get("passive",10): a.hidden = false
					last_die = "Sigilo %d"%total
			"confirm":
				var view := preview(aim)
				if not view.get("ok",false): return rules.error(details(view))
				if selection=="move":
					route = view.footprint.duplicate()
					ok = true
				elif view.area: ok = area(view)
				else: ok = attack(a,selection,view)
	if not ok: return false
	history.append(snap)
	if history.size()>48: history.pop_front()
	_touch()
	settle()
	return true

func automatic() -> bool:
	if not ai or not rules.active or rules.initiative_pending: return false
	var id := owner()
	if id=="" or rules.actors[id].kind!="enemy": return false
	if not rules.pending.is_empty():
		return auto_dice and not rules.pending.kind in ["guided","withdraw","basic"] and command("roll",0)
	if not threats.is_empty(): return command("react")
	var a := current()
	if not can_act(a) or a.action_used: return command("end")
	var goal := {}
	var nearest := INF
	for hero in rules.actors.values():
		if hero.kind!="player" or hero.defeated or hero.dead: continue
		var distance := Grid.distance(a.position,hero.position)
		if distance<nearest:
			nearest = distance
			goal = hero
	if goal.is_empty(): return command("end")
	var key := melee(a)
	if key!="" and preview(grid.cell(goal.position),key).get("ok",false):
		selection = key
		aim = grid.cell(goal.position)
		return command("confirm")
	var reachable: Dictionary = movement().paths
	var all: Dictionary = grid.routes(a,rules.actors,100).paths
	var best := []
	for c in all:
		if Grid.distance(grid.cells[c],goal.position)>Grid.STEP: continue
		if best.is_empty() or all[c].size()<best.size(): best = all[c]
	for i in range(best.size()-1,-1,-1):
		if reachable.has(best[i]):
			selection = "move"
			aim = best[i]
			return command("confirm")
	if aggressive and not best.is_empty() and rules.effective_speed(id)>0:
		# Spend Dash and follow the route now, before passing the turn.
		if command("dash"):
			var more: Dictionary = movement().paths
			for i in range(best.size()-1,-1,-1):
				if more.has(best[i]):
					selection = "move"
					aim = best[i]
					return command("confirm")
			return true
	return command("end")
