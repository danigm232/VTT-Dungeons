extends SceneTree
const Encounter = preload("res://table/tactical_encounter.gd")
const Roster = preload("res://table/retreat_encounter.gd")
const Grid = preload("res://table/tactical_grid.gd")
var e := Encounter.new()
var g := Grid.new()
var checks := 0
var failures := 0

func check(condition: bool,label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ",label)

func reset(count:=1) -> void:
	e.setup(Roster.roster(count),g)
	e.rng.seed = 111
	e.ai = true
	e.command("initiative",30,e.player)
	e.command("all")

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	g.greybox()
	reset(3)
	check(e.current().id==e.player and e.rules.order.size()==4,"roster")
	check(not e.command("select","cone",e.player),"private tools")
	check(not e.command("edit",{},e.player),"private changes")
	check(not e.movement().paths.has(Vector2i(5,4)),"wall")
	check(not e.preview(Vector2i(10,2),"shortbow").ok,"occlusion")
	check(e.preview(Vector2i(8,5),"thrown-dagger").long,"long range")
	check(e.preview(Vector2i(8,5),"shortbow").ok,"bow")
	check(not e.preview(Vector2i(8,5),"dagger").ok,"melee")
	check(g.sight(Vector3(0,.84,9),Vector3(9,1,9)).cover==2,"half cover")
	for key in Grid.AREAS:
		var v := e.preview(Vector2i(4,5),key)
		check(v.ok and v.footprint.size()>0,key)
		for id in v.affected: check(g.cell(e.rules.actors[id].position) in v.footprint,"geometry "+key)
	e.command("select","circle")
	e.command("aim",Vector2i(3,5))
	check(e.player in e.preview(e.aim).affected,"friendly fire")
	check(e.command("confirm") and e.current().hp<9,"area applied")
	check(e.undo() and e.current().hp==9,"undo area")
	reset()
	e.command("select","shortbow")
	e.command("aim",Vector2i(8,5))
	check(e.command("confirm"),"attack")
	check(e.command("roll",20) and e.rules.pending.critical,"crit")
	check(e.command("roll",12) and e.rules.actors.zombie.hp==7,"crit damage")
	check(e.current().ammunition.arrow==19,"ammo")
	check(not e.command("confirm"),"spent action")
	check(e.undo() and e.current().ammunition.arrow==20,"undo hit")
	e.command("roll",12)
	e.command("end")
	check(not e.command("end",null,e.player),"out of turn")
	reset()
	e.rules.actors.zombie.hp = 3
	e.command("select","shortbow")
	e.command("aim",Vector2i(8,5))
	e.command("confirm")
	e.command("roll",14)
	e.command("roll",3)
	check(e.rules.pending.get("kind")=="fortitude","fortitude")
	e.command("roll",20)
	check(e.rules.actors.zombie.hp==1,"stand up")
	e.undo()
	e.command("roll",1)
	check(e.result=="Victoria","win")
	reset()
	e.command("withdraw")
	check(not e.command("roll",1,e.player),"DM only")
	e.command("roll",1)
	check(e.result=="Retirada","leave")
	reset()
	e.rules.actors.zombie.position=g.cells[Vector2i(3,5)]
	e.command("aim",Vector2i(1,5))
	e.command("confirm")
	check(e.owner()=="zombie" and e.current().position.x==3.0,"interrupt")
	check(e.automatic(),"AI reaction")
	e.command("roll",1)
	check(e.current().position.x==1.5 and e.rules.actors.zombie.reaction_used,"resume")
	reset(3)
	var n := 0
	while e.rules.active and n<150:
		n += 1
		if e.owner()==e.player:
			if not e.rules.pending.is_empty(): e.command("roll",0)
			elif not e.threats.is_empty(): e.command("pass")
			else: e.command("end")
		elif not e.automatic(): break
	check(e.result=="Derrota","loss after %d commands"%n)
	reset()
	e.rules.actors.zombie.position = g.cells[Vector2i(3,5)]
	e.command("select","dagger")
	e.command("aim",Vector2i(3,5))
	e.override_mode = 1
	e.command("confirm")
	check(e.rules.pending.roll_mode==1 and e.rules.pending.options.sneak,"eligible sneak")
	e.command("roll",14)
	e.command("roll",8)
	check(e.rules.actors.zombie.hp==11 and e.actions(e.current()).has("offhand"),"sneak and light")
	e.command("select","offhand")
	e.command("aim",Vector2i(3,5))
	e.command("confirm")
	check(not e.rules.pending.options.get("sneak",false),"no second sneak")
	e.command("roll",15)
	e.command("roll",4)
	check(e.current().bonus_used and e.rules.actors.zombie.hp==7,"bonus without positive modifier")
	reset()
	e.command("select","thrown-dagger")
	e.command("aim",Vector2i(8,5))
	e.command("confirm")
	check(e.rules.pending.roll_mode==-1,"disadvantage")
	e.command("roll",1)
	check(e.current().ammunition.dagger==1,"miss expends item")
	check(not e.weapon(e.current(),"offhand").dual,"one blade after throw")
	for key in Encounter.GUIDED:
		reset()
		e.rules.actors.zombie.position = g.cells[Vector2i(3,5)]
		if key=="ready": e.command("select","shortbow")
		e.command("aim",Vector2i(3,5))
		check(e.command("maneuver",key,e.player),"request "+key)
		check(not e.command("roll",1,e.player),"cannot self approve "+key)
		check(e.command("roll",1) and e.current().action_used,"approval "+key)
		check(e.undo() and not e.current().action_used and e.rules.pending.kind=="basic","undo "+key)
	reset()
	check(e.command("posture",null,e.player) and "derribada" in e.current().conditions,"prone")
	check(e.command("confirm")==false,"no aim")
	e.command("aim",Vector2i(3,5))
	check(e.command("confirm") and e.current().movement==4.5,"crawl cost")
	check(e.command("posture",null,e.player) and e.current().movement==.75,"stand cost")
	reset()
	check(not e.command("maneuver","stand",e.player),"unknown maneuver")
	e.command("aim",Vector2i(8,5))
	check(not e.command("maneuver","grapple",e.player),"far grapple")
	e.command("select","shortbow")
	e.command("maneuver","ready")
	e.command("roll",1)
	e.command("end")
	check(not e.command("trigger","zombie",e.player),"only DM can trigger")
	check(e.command("trigger","zombie"),"readied shot")
	e.command("roll",1)
	check(e.rules.actors.maria.reaction_used and e.rules.actors.maria.ammunition.arrow==19,"ready consumes one shot")
	reset()
	e.rules.actors.zombie.position = g.cells[Vector2i(3,5)]
	e.rules.actors.zombie.kind = "player"
	e.rules.actors.zombie.hp = 0
	check(e.rules.basic(e.player,"stabilize",{"target":"zombie","dm_confirmed":true}),"adjacent ally maneuver")
	reset()
	e.rules.sight_check = func(_id,_target): return {"blocked":true}
	check(not e.rules.declare(e.player,"shortbow","zombie"),"map obstruction")
	e.rules.sight_check = func(_id,_target): return {"cover":2}
	e.rules.declare(e.player,"shortbow","zombie")
	e.command("roll",4)
	check(e.rules.pending.is_empty(),"cover turns hit into miss")
	reset(3)
	var rounds := 0
	while e.rules.active and rounds<140:
		rounds += 1
		if not e.rules.pending.is_empty():
			var p := e.rules.pending
			var value := 2
			if p.owner==e.player: value = 20 if p.kind=="attack" else 12
			if not e.command("roll",value): break
		elif e.owner()!=e.player:
			if not e.automatic(): break
		elif e.current().action_used: e.command("end")
		else:
			var found := false
			for enemy in e.rules.actors.values():
				if enemy.kind!="enemy" or enemy.defeated: continue
				var c := g.cell(enemy.position)
				if not e.preview(c,"shortbow").ok: continue
				e.command("select","shortbow")
				e.command("aim",c)
				found = e.command("confirm")
				break
			if not found: e.command("end")
	check(e.result=="Victoria" and e.rules.round_number>=6,"three enemies, AI, complete victory")
	print("TACTICAL checks=",checks," failures=",failures," commands=",n)
	quit(1 if failures else 0)
