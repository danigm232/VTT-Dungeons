extends SceneTree
const Colony=preload("res://scripts/pleamar/pleamar_colony.gd")
const Cave=preload("res://scripts/pleamar/pleamar_structure.gd")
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
			var child=Cave.world_to_cell(builder.spawned_npcs["NPC_B2_Molen"].node.global_position)
			var path=Colony.path_to(cell,child,{child:true},true)
			check(not path.is_empty() and path.back().distance_squared_to(child)<=2,"protect "+key)
	check(palettes.size()==10 and dreams.size()==4,"appearance")
	var pos=Cave.cell_to_world(12,14)
	check(Colony.exposure_at(pos,true,true)==1 and Colony.exposure_at(pos,false,true)==0 and Colony.exposure_at(pos,true,false)==0,"refracted")
	check(Colony.exposure_at(Cave.cell_to_world(13,40),true,true)==2,"exterior")
	check(Colony.eligible(2,"bestia") and not Colony.eligible(1,"planta"),"INT")
	for t in ["undead","elemental","construct"]:check(not Colony.eligible(8,t),t)
	print("Failures ",failures)
	builder.free()
	quit(failures)
