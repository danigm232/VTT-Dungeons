extends SceneTree
const Controller=preload("res://combat/combat_controller.gd")
const Catalogue=preload("res://combat/combat_catalogue.gd")

class Table extends Node3D:
	var selected_actor_id:="mike"
	var current_role:="player"
	var actors: Array=[{"id":"mike"},{"id":"mia"},{"id":"maria"}]
	var tokens_by_node: Dictionary={}
	var main_ctrl: Node
	var last_note:=""
	func notify_mesa(s: String) -> void: last_note=s
	func refresh_all() -> void: pass

var failed:=0
var total:=0
var log_events: Array=[]
func check(ok: bool, label: String) -> void:
	total+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var table:=Table.new()
	root.add_child(table)
	table.main_ctrl=table
	var c:=Controller.new()
	c.ui=table
	c.prompt=PanelContainer.new()
	c.action_tray=VBoxContainer.new()
	table.add_child(c.prompt)
	table.add_child(c.action_tray)
	var r=c.rules
	r.resolved.connect(func(event): log_events.append(event))
	var weapon:=Catalogue.weapon("bow","Arco",5,"1d6",2,"perforante",9,18,"arrow")
	weapon.inventoryCost="arrow"
	for id in ["mike","mia","maria","foe"]:
		var body:=Node3D.new()
		table.add_child(body)
		table.tokens_by_node[id]=body
		body.position=Vector3.RIGHT*1.5 if id=="foe" else Vector3.ZERO
		r.register({"id":id,"name":id,"node_name":id,"hp":12,"hp_max":12,"kind":"enemy" if id=="foe" else "player","ammunition":{"arrow":2},"position":body.position},[weapon])
	c.armed=weapon.duplicate(true)
	c.declare_target("foe",c.token("foe").global_position)
	check(not c._opening.is_empty() and not r.active and r.pending.is_empty(),"intent before initiative")
	check(log_events.is_empty() and r.actors.foe.hp==12 and r.actors.mike.ammunition.arrow==2,"no free hit")
	c._opening_prompt()
	check(c.prompt.visible and c.prompt.find_children("*","Button",true,false).size()==1,"player can withdraw only")
	table.current_role="dm"
	c._opening_prompt()
	check(c.prompt.find_children("*","Button",true,false).size()==2,"DM chooses roster or rejects")
	check(r.start(["mike","mia","maria","foe"]),"start")
	table.current_role="player"
	c._roll_enemy_initiatives()
	check(r.actors.foe.init==null,"no player rolling for others")
	table.current_role="dm"
	c._roll_enemy_initiatives()
	check(r.actors.foe.init!=null and r.actors.mike.init==null and r.actors.mia.init==null and r.actors.maria.init==null,"only NPCs")
	r.submit_initiative("mike",35)
	r.submit_initiative("mia",40)
	r.submit_initiative("maria",30)
	c._offer_opening()
	check(c.armed.is_empty() and not c._opening.is_empty(),"wait for actor")
	r.next_turn("mia")
	table.current_role="player"
	c._offer_opening()
	check(c.armed.get("id","")=="bow" and r.pending.is_empty() and c.preview_valid and c.preview_target=="foe","retarget, never auto roll")
	c.armed.clear()
	check(r.request_basic("mike","shove","Empujar","",{"target":"foe"}),"request shove")
	var request: Dictionary=r.pending
	c._dm_decide(request,1)
	check(not r.pending.is_empty() and log_events.is_empty(),"player cannot approve")
	table.current_role="dm"
	c._refresh_action_tray()
	check(c.action_tray.find_children("*","Button",true,false).size()==3,"DM success, failure and cancel")
	c.cancel_selection()
	check(not r.actors.mike.action_used and r.pending.is_empty(),"cancel without cost")
	r.request_basic("mike","shove","Empujar","",{"target":"foe"})
	c._dm_decide(request,1)
	check(not r.pending.is_empty(),"stale decision ignored")
	c._dm_decide(r.pending,0)
	check(r.actors.mike.action_used and log_events.size()==1 and not log_events[0].success,"failed check spends action once")
	check(not r.request_prop_attack("mike","bow","crate",Vector3.RIGHT,1.0),"spent action")
	r.next_turn("mike")
	check(not r.request_prop_attack("maria","bow","crate",Vector3.RIGHT*24,24.0),"no distant object")
	check(r.request_prop_attack("maria","bow","crate",Vector3.RIGHT,1.0),"object requires DM")
	check(r.actors.maria.ammunition.arrow==2 and not r.actors.maria.action_used,"nothing spent before confirmation")
	check(r.submit(7,"maria","prop-1") and r.submit(7,"maria","prop-1"),"idempotent confirmation")
	check(log_events.size()==2 and log_events[1].amount==7 and r.actors.maria.ammunition.arrow==1 and r.actors.maria.action_used,"actual damage and cost once")
	c.free()
	table.free()
	print("DM ",total-failed,"/",total)
	quit(int(failed>0))
