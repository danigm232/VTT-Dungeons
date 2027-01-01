extends SceneTree
const Rules=preload("res://combat/combat_rules.gd")
const Catalogue=preload("res://combat/combat_catalogue.gd")
const Cave=preload("res://scripts/pleamar/pleamar_structure.gd")
var failed:=0
var checks:=0

func check(cond: bool, label: String) -> void:
	checks+=1
	if not cond:
		printerr(label)
		failed+=1

func _initialize() -> void:
	var rules:=Rules.new()
	var bow:=Catalogue.weapon("bow","Arco",4,"1d6",2,"perforante",9,18,"arrow")
	rules.register({"id":"a","hp":10,"hp_max":10,"position":Vector3.ZERO},[bow])
	rules.register({"id":"b","hp":10,"hp_max":10,"position":Vector3.RIGHT*6,"ac":15,"kind":"enemy"})
	rules.active=true
	rules.order.assign(["a","b"])
	var original:=rules.actors.duplicate(true)
	var normal:=rules.forecast("a","bow","b",{},true)
	check(normal.get("percent")==50.0 and normal.get("damage")=="Base 3–8","normal")
	check(not rules.forecast("a","bow","b",{},false).has("percent"),"unknown defence")
	check(rules.forecast("a","bow","b",{"advantage":true},true).get("percent")==75.0,"advantage")
	check(rules.forecast("a","bow","b",{"disadvantage":true},true).get("percent")==25.0,"disadvantage")
	check(rules.forecast("a","bow","b",{"advantage":true,"disadvantage":true},true).get("percent")==50.0,"cancellation")
	rules.sight_check=func(_a,_b): return {"cover":2}
	check(is_equal_approx(rules.forecast("a","bow","b",{},true).get("percent",-1.0),40.0),"cover")
	rules.sight_check=func(_a,_b): return {"blocked":true}
	check(not rules.forecast("a","bow","b",{},true).valid,"rock")
	check(rules.actors==original and rules.pending.is_empty() and rules.serial==0 and rules.last_error=="","preview must not spend or declare")
	rules.sight_check=Callable()
	rules.actors.b.position=Vector3.RIGHT*12
	check(rules.forecast("a","bow","b",{},true).get("percent")==25.0,"long range")
	rules.actors.a.underwater=true
	check(rules.forecast("a","bow","b",{},true).get("warning",false),"underwater")
	rules.actors.b.position=Vector3.RIGHT*21
	check(not rules.forecast("a","bow","b",{},true).valid,"too far")
	rules.actors.b.position=Vector3.RIGHT*6
	rules.actors.a.action_used=true
	check(not rules.forecast("a","bow","b",{},true).valid,"turn budget")
	var reach:=Catalogue.weapon("arm","Tentáculo",5,"1d8",3,"contundente",4.5)
	reach.range.kind="melee"
	rules.actors.b.actions=[reach]
	check(rules.opportunity_weapon("b","a",1.5,2.0).is_empty(),"still within reach")
	check(not rules.opportunity_weapon("b","a",4.5,4.7).is_empty(),"long reach")
	rules.actors.a.stance="disengage"
	check(rules.opportunity_weapon("b","a",4.5,4.7).is_empty(),"disengage")
	rules.actors.a.stance=""
	rules.actors.b.reaction_used=true
	check(rules.opportunity_weapon("b","a",4.5,4.7).is_empty(),"reaction used")
	rules.actors.b.reaction_used=false
	rules.sight_check=func(_a,_b): return {"blocked":true}
	check(rules.opportunity_weapon("b","a",4.5,4.7).is_empty(),"blocked reach")
	rules.actors.a.swimming=true
	rules.actors.a.movement=6.0
	check(rules.can_step("a",2,true) and not rules.can_step("a",2.1,true),"water and difficult terrain")
	check(rules.actors.a.movement==6.0,"no movement spent")
	rules.actors.a.conditions.append("aturdida")
	check(not rules.can_step("a",.1),"incapacitated")
	var cave:=preload("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
	var clear:=0
	var blocked:=0
	var errors:=0
	for y in Cave.GRID_ROWS:
		for x in range(Cave.GRID_COLS-2):
			if Cave.get_cell_kind(x,y)==Cave.CellKind.ROCK_WALL or Cave.get_cell_kind(x+2,y)==Cave.CellKind.ROCK_WALL: continue
			var wall:=Cave.get_cell_kind(x+1,y)==Cave.CellKind.ROCK_WALL
			var ray:=cave.combat_sight(Cave.cell_to_world(x,y),Cave.cell_to_world(x+2,y))
			if ray.blocked!=wall: errors+=1
			if wall: blocked+=1
			else: clear+=1
	cave.free()
	check(clear>0 and blocked>0 and errors==0,"Pleamar wall samples")
	print("GRID open=",clear," blocked=",blocked," errors=",errors)
	print("FORECAST ",checks-failed,"/",checks)
	quit(int(failed>0))
