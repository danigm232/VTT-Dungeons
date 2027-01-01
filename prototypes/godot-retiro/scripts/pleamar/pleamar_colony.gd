extends Node
## Pleamar chapter 2. Effects use campaign seconds and actual token positions, never camera visibility.
const Cave = preload("res://scripts/pleamar/pleamar_structure.gd")
const SMALL := "sw-myconid-sprout"
const ADULT := "sw-myconid-adult"
const KING := "sw-sinensa"
const RADII := {SMALL:3.0,ADULT:6.0,KING:9.0}
const DIRS := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
var scene
var ui
var rules
var builder
var members := {}
var links := {}
var routes := {}
var exposures := {}
var last_alarm := ""
var last_origin := Vector3.ZERO
var last_cloud := ""
var next_morning := -1
var warned := false
var b3_fled := false
var protected_child := ""
var rescued := false
var fallen_fungi := {}
var work_time := 0.0
const CULTIVATION := {"NPC_B2_Molen":Vector2i(41,22),"NPC_B2_Kraz":Vector2i(48,23),"NPC_B2_Hipsiz":Vector2i(42,15),"NPC_B2_Rugoso":Vector2i(48,15)}
var cooldown := 0.0
var paused := false
var last_day := 0

func setup(host) -> void:
	scene=host
	ui=scene.vtt_ui
	builder=scene.npcs_builder
	for key in builder.spawned_npcs:
		var e: Dictionary=builder.spawned_npcs[key]
		if RADII.has(e.char_id):
			members[key]=e
			e.origin_cell=Cave.world_to_cell(e.node.global_position)
			e.work_due=3.0+float(str(key).hash()%90)/10.0
			e.work_away=false
			if e.has("fauna") and CULTIVATION.has(key):
				e.fauna.set_role("spread" if e.char_id==SMALL else "tend")
				e.work_yaw=PI/2 if e.origin_cell.x<45 else -PI/2
	last_day=int(ui.clock_seconds/86400)
	scene.interactables_controller.b6_crystal_shattered.connect(_opened)
	_bind()

func _bind() -> void:
	if not is_instance_valid(ui.combat_controller) or rules==ui.combat_controller.rules: return
	rules=ui.combat_controller.rules
	rules.took_damage.connect(_hurt)
	rules.resolved.connect(_resolved)
	rules.time_advanced.connect(_advance)

func _opened() -> void:
	if next_morning<0: next_morning=(int(ui.clock_seconds/86400)+1)*86400+21600

func _actor(node: Node) -> Dictionary:
	if not rules: return {}
	var key := str(node.get_meta("combat_id",""))
	if rules.actors.has(key): return rules.actors[key]
	for a in rules.actors.values():
		if str(a.get("node_name",""))==str(node.name): return a
	return {}

func _dead(node: Node) -> bool:
	return node.get_meta("sun_dead",false) or _actor(node).get("dead",false)

func _room(node: Node3D) -> String:
	var c := Cave.world_to_cell(node.global_position)
	return Cave.get_room_id_for_cell(c.x,c.y)

func _attitude() -> int:
	return scene.tactical_environment.core.get_faction_attitude("myconid_colony")

func fungus_down(key: String) -> void:
	fallen_fungi[key]=true
	if rescued or fallen_fungi.size()<3: return
	rescued=true
	protected_child=""
	for id in routes.keys():
		if routes[id].protect: routes.erase(id)
	if _attitude()<0:
		scene.tactical_environment.core.adjust_faction_attitude("myconid_colony",-_attitude(),"proteger a los brotes de B2")
	warned=false

func _resolved(event: Dictionary) -> void:
	if event.get("type","")!="action": return
	var id := str(event.get("action",{}).get("id",""))
	if id=="myconid-rapport" and event.get("hit",false):
		var key := str(rules.actors.get(event.actor,{}).get("node_name",""))
		if members.has(key):
			cloud(key)
			if members[key].has("fauna"): members[key].fauna.emit_spores("rapport",null)
	elif id in ["myconid-pacify","myconid-hallucination"]:
		var key := str(rules.actors.get(event.actor,{}).get("node_name",""))
		if members.has(key) and members[key].has("fauna"):
			members[key].fauna.emit_spores("pacify" if id=="myconid-pacify" else "visions",ui.combat_controller.token(event.target))
	var victim := str(rules.actors.get(event.get("target",""),{}).get("node_name",""))
	if victim.begins_with("NPC_B2_VioletFungus_") and event.get("target_defeated",false): fungus_down(victim)
	if not rescued and (id=="violet-touch" or victim.begins_with("NPC_B2_VioletFungus_")):
		var target := str(rules.actors.get(event.target,{}).get("node_name",""))
		if members.has(target) and members[target].char_id==SMALL and _room(members[target].node)=="b2":
			_protect(members[target].node)
		else:
			for child in ["NPC_B2_Molen","NPC_B2_Kraz"]:
				if not _dead(members[child].node) and _room(members[child].node)=="b2":
					_protect(members[child].node)
					break

static func eligible(intelligence: int, species: String) -> bool:
	return intelligence>=2 and species.to_lower() not in ["construct","constructo","autómata","automata","elemental","undead","muerto viviente","no muerto"]

func _participants() -> Dictionary:
	var result := {}
	for key in members:
		var node: Node3D=members[key].node
		if not _dead(node): result[key]=node
	for hero in scene.party:
		var a := _actor(hero)
		if not _dead(hero) and eligible(int(a.get("abilities",{}).get("INT",10)),str(a.get("creatureType","humanoid"))):
			result[str(hero.name)]=hero
	for key in builder.spawned_npcs:
		var e: Dictionary=builder.spawned_npcs[key]
		# Stirges have INT 2. Violet fungi have INT 1, the octopus is undead and B6 inhabitants are elementals.
		if e.char_id=="sw-stirge" and not _dead(e.node): result[key]=e.node
	return result

func cloud(key: String) -> void:
	var e: Dictionary=members[key]
	if _dead(e.node): return
	var radius: float=RADII[e.char_id]
	var actors := _participants()
	for id in actors:
		if e.node.global_position.distance_to(actors[id].global_position)<=radius:
			actors[id].set_meta("rapport_seconds",3600.0)
	if key!="NPC_B5_Sinensa" and builder.sinensa_recovered:
		var leader: Dictionary=members["NPC_B5_Sinensa"]
		if leader.has("fauna") and leader.fauna.state.is_empty() and leader.node.global_position.distance_to(e.node.global_position)<=radius:
			leader.fauna.emit_spores("listen",e.node)
	last_cloud=key
	_refresh_links()

func _refresh_links() -> void:
	var actors := _participants()
	links.clear()
	for id in actors:
		var node: Node3D=actors[id]
		if node.get_meta("rapport_seconds",0.0)<=0: continue
		links[id]=[]
		for other in actors:
			if id!=other and actors[other].get_meta("rapport_seconds",0.0)>0 and node.global_position.distance_to(actors[other].global_position)<=9.0:
				links[id].append(other)

func _greet() -> void:
	if warned or rules.active or not last_alarm.is_empty(): return
	for key in members:
		var e: Dictionary=members[key]
		if e.char_id!=ADULT or e.pose=="meld" or e.room_id not in ["b2","b4"]: continue
		if e.node.get_meta("faction","")=="meld" or routes.has(key): continue
		if not e.node.is_visible_in_tree() or _actor(e.node).get("defeated",false): continue
		for hero in scene.party:
			if not hero.is_visible_in_tree() or _dead(hero) or e.node.global_position.distance_to(hero.global_position)>6.0: continue
			if e.room_id=="b2" and e.node.global_position.y-hero.global_position.y>2.0: continue
			cloud(key)
			if not str(hero.name) in links.get(key,[]): continue
			warned=true
			if e.has("fauna"): e.fauna.emit_spores("rapport",hero)
			if ui.current_role=="dm": ui.notify_mesa("Comprensión activa · Los adultos piden que los visitantes se marchen." if _attitude()<0 else "Comprensión activa · Los adultos están dispuestos a hablar.")
			return

func _hurt(id: String, amount: int) -> void:
	var source := str(rules.actors.get(id,{}).get("node_name",""))
	if amount<=0 or not members.has(source): return
	var e: Dictionary=members[source]
	last_alarm=source
	last_origin=e.node.global_position
	var listeners := 0
	var protect: bool=e.char_id==SMALL and _room(e.node)=="b2" and _fungi_active()
	for key in members:
		var other: Dictionary=members[key]
		if key==source or _dead(other.node) or last_origin.distance_to(other.node.global_position)>72.0: continue
		other.node.set_meta("distress_from",source)
		if other.char_id==SMALL and other.has("fauna") and other.fauna.state=="" and other.fauna.role!="flight" and other.fauna._plate("help","s","")!="":
			other.fauna._start("help",1.0)
		listeners+=1
		if _room(other.node) not in ["b2","b3"]: continue
		if protect and _room(other.node)=="b2" and other.char_id==ADULT: continue
		_plan(key,Vector2i(29,12),false)
	if protect: _protect(e.node)
	if ui.current_role=="dm": ui.notify_mesa("Auxilio de %s · %d micónidos lo perciben" % [source.get_slice("_",2),listeners])

func _guard(entry: Dictionary) -> void:
	if not entry.has("fauna") or rescued: return
	var nearest: Node3D
	var best := INF
	for fungus in builder.spawned_npcs.values():
		if fungus.char_id!="sw-violet-fungus" or not fungus.node.get_meta("combat_revealed",false) or _actor(fungus.node).get("defeated",false): continue
		var distance: float=entry.node.global_position.distance_squared_to(fungus.node.global_position)
		if distance<best:
			best=distance
			nearest=fungus.node
	entry.fauna.protect_brood(nearest)

func _fungi_active() -> bool:
	for e in builder.spawned_npcs.values():
		if e.char_id=="sw-violet-fungus" and e.node.get_meta("combat_revealed",false) and not _actor(e.node).get("defeated",false): return true
	return false

func _protect(child: Node3D) -> void:
	if rescued or protected_child==str(child.name): return
	protected_child=str(child.name)
	for key in members:
		var e: Dictionary=members[key]
		if e.char_id==ADULT and _room(e.node)=="b2" and not _dead(e.node):
			_plan(key,Cave.world_to_cell(child.global_position),true)

static func _floor(cell: Vector2i) -> float:
	return Cave.get_floor_height_at_cell(cell.x,cell.y)

static func path_to(start: Vector2i, goal: Vector2i, occupied: Dictionary, protect: bool) -> Array:
	var queue := [start]
	var parent := {start:start}
	var i := 0
	var best := start
	var score := INF
	while i<queue.size():
		var here: Vector2i=queue[i]
		i+=1
		var d := here.distance_squared_to(goal)
		if not occupied.has(here) and (protect or Cave.get_cell_kind(here.x,here.y)==Cave.CellKind.B4_FLOOR) and d<score:
			score=d
			best=here
			if d<=1: break
		for dir in DIRS:
			var dest: Vector2i=here+dir
			if parent.has(dest) or not Cave.is_walkable_cell_for_tide(dest.x,dest.y,true): continue
			if absf(_floor(dest)-_floor(here))>1.0: continue
			parent[dest]=here
			queue.append(dest)
	var path := []
	while best!=start:
		path.push_front(best)
		best=parent[best]
	return path

func _plan(key: String, goal: Vector2i, protect: bool) -> void:
	var occupied := {}
	routes.erase(key)
	for entry in builder.spawned_npcs.values(): occupied[Cave.world_to_cell(entry.node.global_position)]=true
	for hero in scene.party: occupied[Cave.world_to_cell(hero.global_position)]=true
	for r in routes.values():
		if not r.steps.is_empty(): occupied[r.steps.back()]=true
	var start := Cave.world_to_cell(members[key].node.global_position)
	occupied.erase(start)
	var steps := path_to(start,goal,occupied,protect)
	if members[key].has("fauna"):
		if members[key].char_id==SMALL and not steps.is_empty():
			members[key].fauna.flee()
		else: members[key].fauna.set_role("idle")
	if steps.is_empty() and protect: _guard(members[key])
	if not steps.is_empty(): routes[key]={"steps":steps,"credit":0.0,"protect":protect}

func _routines(seconds: float) -> void:
	if paused: return
	if not b3_fled:
		for hero in scene.party:
			var c := Cave.world_to_cell(hero.global_position)
			if _dead(hero) or Cave.get_cell_kind(c.x,c.y)!=Cave.CellKind.B3_FLOOR: continue
			b3_fled=true
			for key in members:
				var e: Dictionary=members[key]
				if e.home_room=="b3" and _room(e.node)=="b3" and not _dead(e.node):
					_plan(key,Vector2i(29,12),false)
			break
	if rules.active or not last_alarm.is_empty() or not protected_child.is_empty(): return
	work_time+=seconds
	for key in CULTIVATION:
		var e: Dictionary=members[key]
		if not e.has("fauna") or routes.has(key) or _dead(e.node) or _actor(e.node).get("defeated",false): continue
		var cell := Cave.world_to_cell(e.node.global_position)
		if cell!=e.origin_cell and cell!=CULTIVATION[key]: continue
		e.fauna.set_role("spread" if e.char_id==SMALL else "tend")
		if work_time<e.work_due: continue
		e.work_due=work_time+8.0+float(str(key).hash()%5)
		var dest: Vector2i=e.origin_cell if e.work_away else CULTIVATION[key]
		if not Cave.is_walkable_cell_for_tide(dest.x,dest.y,true) or _occupied(dest,key): continue
		e.work_away=not e.work_away
		e.node.global_position=Cave.cell_to_world(dest.x,dest.y,_floor(dest))
		var pond := Vector2(45.4,16.4) if e.char_id==ADULT else Vector2(45.2,23.4)
		e.work_yaw=atan2(pond.x-dest.x-0.5,pond.y-dest.y-0.5)
		var a := _actor(e.node)
		if not a.is_empty(): a.position=e.node.position

func _occupied(dest: Vector2i, key: String) -> bool:
	for hero in scene.party:
		if Cave.world_to_cell(hero.global_position)==dest: return true
	for id in builder.spawned_npcs:
		if id!=key and Cave.world_to_cell(builder.spawned_npcs[id].node.global_position)==dest: return true
	return false

func _move(seconds: float) -> void:
	if paused: return
	for key in routes.keys():
		var e: Dictionary=members[key]
		var a := _actor(e.node)
		var r: Dictionary=routes[key]
		if _dead(e.node) or r.steps.is_empty():
			if r.protect and not _dead(e.node): _guard(e)
			if e.has("fauna") and e.fauna.role=="flight": e.fauna.set_role("idle")
			routes.erase(key)
			continue
		if a.get("defeated",false): continue
		if e.has("fauna") and e.fauna.state=="alarm" and seconds<=0: continue
		var in_order: bool=rules.active and a.get("id","") in rules.order
		var speed := 3.0 if e.char_id==SMALL else 6.0
		if in_order:
			if rules.current_id()!=a.id or not rules.pending.is_empty() or rules.initiative_pending: continue
			speed=rules.effective_speed(a.id)
		else: r.credit+=seconds*speed/6.0
		while not r.steps.is_empty() and (in_order or r.credit>=Cave.TILE_METERS):
			var dest: Vector2i=r.steps.front()
			var now := Cave.world_to_cell(e.node.global_position)
			if now.distance_squared_to(dest)!=1:
				routes.erase(key)
				break
			if r.steps.size()==1 and _occupied(dest,key):
				routes.erase(key)
				break
			if in_order and (speed<=0 or not rules.spend_movement(a.id,Cave.TILE_METERS)): break
			r.credit=maxf(0,r.credit-Cave.TILE_METERS)
			r.steps.pop_front()
			var room := Cave.get_room_id_for_cell(dest.x,dest.y)
			if room!=e.room_id and builder.room_npc_groups.has(room):
				e.node.reparent(builder.room_npc_groups[room],true)
				e.room_id=room
				e.node.set_meta("room_id",room)
			e.node.global_position=Cave.cell_to_world(dest.x,dest.y,_floor(dest))
			if not a.is_empty(): a.position=e.node.position
			if e.has("fauna") and e.fauna.role=="compost": e.fauna.set_role("idle")
			if in_order: break

static func exposure_at(pos: Vector3, open: bool, day: bool) -> int:
	if not day: return 0
	var cell := Cave.world_to_cell(pos)
	var kind := Cave.get_cell_kind(cell.x,cell.y)
	if kind in [Cave.CellKind.B6_FLOOR,Cave.CellKind.B6_BOULDER]:
		return 1 if open else 0
	return 0 if Cave.is_interior_cave_cell(cell.x,cell.y) else 2

func _sun(seconds: float, clock: int) -> void:
	var day := posmod(clock,86400)>=21600 and posmod(clock,86400)<64800
	for key in members:
		var e: Dictionary=members[key]
		if _dead(e.node): continue
		var level := exposure_at(e.node.global_position,scene.interactables_controller.orange_crystal_shattered,day)
		var a := _actor(e.node)
		e.node.set_meta("sunlight",level>0)
		if not a.is_empty(): a.sunlight=level>0
		var previous_seconds := float(exposures.get(key,0.0))
		exposures[key]=previous_seconds+seconds if level==2 else 0.0
		# Visual cue halfway through direct exposure, without changing damage or conditions.
		if previous_seconds<1800 and exposures[key]>=1800 and exposures[key]<=3600 and e.char_id==ADULT and e.has("fauna") and e.fauna.state=="" and e.fauna.role!="meld" and e.fauna._plate("illness","s","")!="":
			e.fauna._start("illness",1.0)
		if exposures[key]>3600.0:
			e.node.set_meta("sun_dead",true)
			if not a.is_empty():
				a.hp=0
				a.dead=true
				a.defeated=true
				rules.end_concentration(a.id)
			if e.has("fauna"): e.fauna.wound(true,false)
			else: e.node.hide()
			if ui.current_role=="dm": ui.notify_mesa("%s muere por exposición solar directa." % key.get_slice("_",2))

func _advance(seconds: float) -> void:
	var now := int(ui.clock_seconds)
	var start := now-int(seconds)
	while start<now:
		var boundary := (int(start/86400)*86400)+21600
		if boundary<=start: boundary+=43200
		if boundary<=start: boundary+=43200
		var end := mini(now,boundary)
		_sun(end-start,start)
		start=end
	_sun(0,now)
	for node in _participants().values():
		if node.has_meta("rapport_seconds"):
			var left := maxf(0,float(node.get_meta("rapport_seconds"))-seconds)
			if left==0: node.remove_meta("rapport_seconds")
			else: node.set_meta("rapport_seconds",left)
	_routines(seconds)
	_move(seconds)
	_refresh_links()
	_calendar(now)

func _calendar(now: int) -> void:
	if next_morning>=0 and now>=next_morning:
		next_morning=-1
		if not builder.sinensa_recovered and not _dead(members["NPC_B5_Sinensa"].node): builder.set_sinensa_recovered(true)
	var today := int(now/86400)
	if today>last_day:
		last_day=today
		for e in members.values():
			var a := _actor(e.node)
			for id in ["pacify","rapport"]:
				if a.get("resources",{}).has(id): a.resources[id].current=a.resources[id].max

func _process(delta: float) -> void:
	cooldown-=delta
	if cooldown>0: return
	cooldown=0.4
	_bind()
	if not rules: return
	_calendar(ui.clock_seconds)
	_sun(0,ui.clock_seconds)
	_greet()
	_refresh_links()
	if rules.active:
		_routines(0)
		_move(0)

func report() -> String:
	var lines := PackedStringArray()
	for hero in scene.party:
		var id := str(hero.name)
		if not links.has(id): continue
		var names := PackedStringArray()
		for other in links[id]:
			if members.has(other): names.append(other.get_slice("_",2))
			elif other in ["WizardToken","PlayerToken","RogueToken"]: names.append({"WizardToken":"Mike","PlayerToken":"Mía","RogueToken":"Trinity"}[other])
		lines.append("%s · %d min · %s" % [{"WizardToken":"Mike","PlayerToken":"Mía","RogueToken":"Trinity"}.get(id,id),ceili(hero.get_meta("rapport_seconds",0.0)/60.0),", ".join(names) if not names.is_empty() else "sin interlocutor"])
	var solar := PackedStringArray()
	for key in members:
		if members[key].node.get_meta("sunlight",false):
			solar.append("%s (%d s directos)" % [key.get_slice("_",2),int(exposures.get(key,0))])
	if not solar.is_empty(): lines.append("Sol · "+", ".join(solar))
	if not last_alarm.is_empty(): lines.append("Último auxilio · "+last_alarm.get_slice("_",2))
	return "\n".join(lines) if not lines.is_empty() else "Sin enlaces ni exposición solar"
