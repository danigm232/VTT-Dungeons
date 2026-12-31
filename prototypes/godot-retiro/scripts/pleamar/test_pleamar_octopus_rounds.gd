extends SceneTree
var scene
var act
var hits=[]
var failures=0
func check(ok:bool,label:String):
	if not ok:
		failures+=1
		push_error(label)
func _initialize():
	call_deferred("go")
func settle(n=4):
	for i in n:
		await process_frame
func go():
	scene=load("res://scenes/pleamar_coves.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await settle(10)
	scene.vtt_ui.set_role("dm")
	scene.cutaway_controller.set_cutaway_mode("room_by_room",true)
	scene.apply_camera_preset("b1",true)
	act=scene.npcs_builder.octopus_action
	var cc=scene.vtt_ui.combat_controller
	var rules=cc.rules
	scene.interactables_controller.trigger_b1_octopus_ambush(true,"--underwater" in OS.get_cmdline_user_args())
	var npc=scene.npcs_builder.octopus_node
	var enemy=cc._ensure_pleamar_npc_registered(npc)
	print("REGISTER ",enemy," ",rules.actors[enemy].hp," ",npc.global_position)
	scene.dm_phase4_controller.set_encounter_tier(1,true)
	check(enemy=="pleamar_b1_octopus" and rules.actors[enemy].hp==52,"Ficha B1 nivel 1")
	scene.dm_phase4_controller.set_encounter_tier(2,true)
	check(rules.actors[enemy].hp==52,"Ficha B1 nivel 2")
	# Esta prueba aísla al guardián. Los refuerzos se comprueban en test_pleamar_sheet.
	scene.dm_phase4_controller.set_encounter_tier(1,true)
	act.hero_contact.connect(func(hero,miss): hits.append([hero,hero.current_anim,miss]))
	var ids=["mike","mia","maria",enemy]
	for j in 3:
		var hero=cc.token(ids[j])
		hero.global_position=[Vector3(15.75,.55,21.75),Vector3(17.25,.55,21.75),Vector3(18.75,.55,20.25)][j]
		check(absf(scene.tactical_environment._query_pleamar_floor_y(hero.global_position,-99.)-.55)<.02,"Apoyo de "+hero.token_name)
	await settle(85)
	cc._sync_positions()
	check(rules.start(ids),"Inicio")
	for j in 4:
		rules.submit_initiative(ids[j],18-j*3)
	for j in 15:
		var id=ids[j%4]
		var tgt=enemy if j%4!=3 else ids[[1,0,2][j/4]]
		var weapon=["ray-of-frost","thrown-handaxe","shortbow","octo-tentacle"][j%4]
		scene.vtt_ui.set_role("dm" if id==enemy else "player")
		if id!=enemy: scene.select_party_member(scene.party.find(cc.token(id)),false)
		cc._sync_positions()
		check(cc.acting_id()==id and rules.current_id()==id,"Turno de "+id)
		var before=rules.actors[tgt].hp
		cc.choose_action(weapon)
		cc.declare_target(tgt,cc.token(tgt).global_position)
		var ok=rules.pending.get("actor")==id and rules.pending.get("target")==tgt
		var d20=[12,10,14,18,3,4,8,1,9,2,2,18,14,15,12][j]
		if ok: ok=rules.submit(d20,id,"d%d"%j)
		if ok and rules.pending.get("kind")=="damage": ok=rules.submit([6,6,5,2,2,2,2,2,6,2,2,2,8,4,2][j],id,"p%d"%j)
		print("TURN ",j," ",scene.vtt_ui.current_role," ",id," ",weapon," ",tgt," dist ",rules.distance(id,tgt)," d20 ",d20," hp ",before," -> ",rules.actors[tgt].hp," ok ",ok," ",rules.last_error," state ",act.state," ui ",scene.vtt_ui.enemies[0].hp)
		check(ok,"Acción "+weapon)
		if not ok: break
		if id==enemy: scene.vtt_ui.set_role("player")
		await settle(85)
		check(before-rules.actors[tgt].hp==[6,8,8,5,0,0,5,0,6,0,0,5,8,6,5][j],"Daño único en turno %d"%j)
		check(scene.vtt_ui.enemies[0].hp==rules.actors[enemy].hp,"PG sincronizados")
		if id==enemy:
			var miss=d20==1
			check(hits==[[cc.token(tgt),"pleamar_evade" if miss else "pleamar_brace",miss]],"Una reacción por resultado")
			hits.clear()
		if j<14: check(rules.next_turn(id),"Fin de turno")
	check(not rules.active and rules.actors[enemy].defeated,"Fin por derrota")
	check(not npc.visible and act.state=="hidden","Retirada del pulpo")
	check(scene.vtt_ui.enemies[0].hp==0,"Cero PG en las dos vistas")
	print("OCTOPUS_ROUNDS failures=",failures)
	quit(int(failures>0))
