extends SceneTree
const Colony=preload("res://scripts/pleamar/pleamar_colony.gd")
const Cave=preload("res://scripts/pleamar/pleamar_structure.gd")
class Controller:
	var rules
class Events:
	signal b6_crystal_shattered
	var orange_crystal_shattered=false
var failures=0
func check(ok,what):
	if not ok:
		printerr("FAIL ",what)
		failures+=1
func _initialize():
	call_deferred("run")
func run():
	var builder=load("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
	root.add_child(builder)
	builder.build_all()
	var leader=builder.spawned_npcs["NPC_B5_Sinensa"]
	var anchor=leader.node.global_position
	for angle in 8:
		leader.facing_yaw=angle*PI/4
		builder.set_sinensa_recovered(false)
		check(leader.pose.begins_with("sick") and leader.prone,"ill")
		builder.set_sinensa_recovered(true)
		check(leader.pose.begins_with("platerecovery") and not leader.prone,"seated")
		leader.fauna.tick(0.55)
		builder.set_sinensa_recovered(false)
		check(leader.pose.begins_with("sick") and leader.fauna.state=="","cancel recovery")
		builder.set_sinensa_recovered(true)
		leader.fauna.tick(1.05)
		check(leader.pose.begins_with("rise"),"kneeling")
		leader.fauna.tick(1.1)
		check(leader.fauna.state=="" and leader.fauna.role=="recovered" and leader.node.global_position==anchor,"standing")
	builder.set_sinensa_recovered(false)
	var insect=builder.spawned_npcs["NPC_B3_Stirge_1"]
	builder.set_stirges_alerted(true)
	insect.fauna.tick(0.76)
	check(insect.pose.begins_with("platelaunch") and insect.sprite.texture==insect.frames[9],"full launch")
	insect.fauna.tick(0.1)
	check(insect.pose.begins_with("plateflight"),"flight")
	builder.set_stirges_alerted(false)
	insect.fauna.tick(0.01)
	check(insect.pose.begins_with("platelaunch") and insect.sprite.texture==insect.frames[9],"return")
	insect.fauna.tick(0.8)
	check(insect.pose in ["roost","feed"],"perched")
	var drake=builder.spawned_npcs["NPC_B6_FumeDrake_1"]
	drake.fauna.tick(1.05)
	drake.fauna.idle_time=15.15
	if builder._clips.has("sw-fume-drake-pleamar-plateperchs"):
		drake.fauna.tick(0.01)
		check(drake.pose.begins_with("plateperch") and is_zero_approx(drake.sprite.position.y),"ground rest")
		drake.fauna.idle_time=17.15
	drake.fauna.tick(0.01)
	var previous=drake.pose
	drake.fauna.tick(0.08)
	check(previous.begins_with("plateland") and drake.pose==previous and drake.sprite.texture==drake.frames[9],"takeoff")
	var dreams={}
	var palettes={}
	for key in builder.spawned_npcs:
		var e=builder.spawned_npcs[key]
		if not Colony.RADII.has(e.char_id):continue
		if e.char_id==Colony.ADULT:
			palettes[e.node.get_meta("colony_palette")]=true
			if e.pose=="meld":
				dreams[e.dream]=true
				check(builder._clips.has(e.char_id+"-pleamar-"+e.dream+"near"),key)
		var pos=e.node.global_position
		var cell=Cave.world_to_cell(pos)
		if e.room_id in ["b2","b3"]:
			var path=Colony.path_to(cell,Vector2i(29,12),{},false)
			print(key," ",cell," -> B4 ",path.size())
			check(not path.is_empty(),key)
		if key in ["NPC_B2_Hipsiz","NPC_B2_Rugoso"]:
			check(Cave.get_cell_kind(cell.x,cell.y)==Cave.CellKind.B2_UPPER_FLOOR,key+" dry ground")
			var child=Cave.world_to_cell(builder.spawned_npcs["NPC_B2_Molen"].node.global_position)
			var path=Colony.path_to(cell,child,{child:true},true)
			check(not path.is_empty() and path.back().distance_squared_to(child)<=2,"protect "+key)
	check(palettes.size()==10 and dreams.size()==4,"appearance")
	var pos=Cave.cell_to_world(12,14)
	check(Colony.exposure_at(pos,true,true)==1 and Colony.exposure_at(pos,false,true)==0 and Colony.exposure_at(pos,true,false)==0,"refracted")
	check(Colony.exposure_at(Cave.cell_to_world(13,40),true,true)==2,"exterior")
	check(Colony.eligible(2,"bestia") and not Colony.eligible(1,"planta"),"INT")
	for t in ["undead","elemental","construct"]:check(not Colony.eligible(8,t),t)
	var colony=Colony.new()
	var rules=load("res://combat/combat_rules.gd").new()
	var hero=Node3D.new()
	root.add_child(hero)
	hero.global_position=Cave.cell_to_world(27,23,Cave.ELEV_CAVE_MAIN)
	var controller=Controller.new()
	controller.rules=rules
	var host={"party":[hero],"npcs_builder":builder,"interactables_controller":Events.new(),"vtt_ui":{"combat_controller":controller,"current_role":"player","clock_seconds":43200}}
	colony.setup(host)
	colony._routines(15.0)
	check(colony.routes.size()==3,"B3 flight")
	for key in Colony.CULTIVATION:
		var e=colony.members[key]
		check(Cave.world_to_cell(e.node.global_position)==Colony.CULTIVATION[key],"work "+key)
		colony._plan(key,Vector2i(29,12),false)
	check(colony.routes.size()==7,"reservations")
	for t in 100: colony._move(1.0)
	var places={}
	for key in colony.members:
		var e=colony.members[key]
		if e.home_room not in ["b2","b3"]: continue
		var cell=Cave.world_to_cell(e.node.global_position)
		check(e.room_id=="b4" and not places.has(cell),"arrival "+key)
		places[cell]=true
	hero.free()
	colony.free()
	print("Failures ",failures)
	builder.free()
	quit(failures)
