extends SceneTree
var scene
var act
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
	scene.dm_phase4_controller.set_encounter_tier(1,true)
	scene._on_dm_phase3_event_selected(1)
	var id="pleamar_b1_octopus"
	check(cc.dialog.visible and rules.actors.has(id),"El menú abre el reparto")
	if not rules.actors.has(id):
		quit(1)
		return
	var sheet=rules.actors[id]
	var attack=rules.action_for(id,"octo-tentacle")
	check(sheet.hp_max==52 and sheet.ac==11 and sheet.passive_perception==8,"Ficha de B1")
	check(attack.attackBonus==5 and attack.damageDice=="1d8" and attack.damageBonus==3,"Dados")
	check(attack.range.kind=="melee" and attack.range.normalMeters==4.5,"Alcance")
	check(sheet.speed==1.5 and rules.effective_speed(id)==15.0,"Velocidad")
	check(not rules.availability(id,{"id":"grapple"}).is_empty(),"Sin presa")
	check(scene.encounter_reinforcements([id]).is_empty(),"Nivel 1")
	scene.dm_phase4_controller.set_encounter_tier(2,true)
	check(sheet.hp_max==52 and scene.encounter_reinforcements([id]).size()==2,"Nivel 2")
	for pair in [[{"hit":false},"miss"],[{"hit":true,"amount":5},"hit"],[{"hit":true,"amount":6,"critical":true},"critical"],[{"hit":false,"saved":true},"saved"],[{"kind":"blocked"},"blocked"],[{"hit":true,"amount":3,"action":{"healing":true}},"heal"],[{"hit":true,"action":{"attackBonus":3}},"absorbed"]]:
		check(rules.presentation_result(pair[0])==pair[1],"Resultado "+pair[1])
		check(rules.causes_impact(pair[0])==(pair[1] in ["hit","critical"]),"Impacto "+pair[1])
	print("SHEET failures=",failures)
	quit(int(failures>0))
