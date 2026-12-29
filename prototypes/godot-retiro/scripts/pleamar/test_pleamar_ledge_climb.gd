extends SceneTree

## Test ligero (headless, sin carga GPU) para verificar la acción de subir al bordillo o piedra
## para cada jugador (Mía, Trinity, Mike) en Las Cuevas de Pleamar (Fase 1.2 canal amplio B1).

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

var passed: int = 0
var failed: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", msg)

func _step_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== TEST PLEAMAR LEDGE CLIMB ===")
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de res://scenes/pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(6)

	var climb := scene.get_node_or_null("PleamarLedgeClimb")
	var tide := scene.get_node_or_null("PleamarTideController")
	var vtt_ui := scene.get_node_or_null("VttRoleUi")
	check(climb != null and tide != null and vtt_ui != null, "Nodos PleamarLedgeClimb, Tide y VttRoleUi presentes")

	var mia := scene.get_node_or_null("PlayerToken") as Node3D
	var trinity := scene.get_node_or_null("RogueToken") as Node3D
	var mike := scene.get_node_or_null("WizardToken") as Node3D
	check(mia != null and trinity != null and mike != null, "Los 3 héroes están presentes")

	# 1. Bajamar: cada jugador cae al canal amplio de B1 junto al bordillo NW o SE y sube al basalto
	tide.call("set_tide", false, true)
	await _step_frames(3)
	var water_positions: Array[Vector3] = [
		PleamarStruct.cell_to_world(30.4, 35.0, -0.35),
		PleamarStruct.cell_to_world(33.4, 33.4, -0.35),
		PleamarStruct.cell_to_world(38.0, 33.0, -0.35),
	]
	var heroes: Array[Node3D] = [mia, trinity, mike]
	for i in range(heroes.size()):
		heroes[i].global_position = water_positions[i]
		heroes[i].set("in_water", true)
		heroes[i].set("in_deep_water", true)
	await _step_frames(3)

	var panel := climb.get("action_panel") as Control
	var hud_btn: Button = vtt_ui.player_hud.interact_btn as Button
	var dive_btn: Button = vtt_ui.player_hud.dive_btn as Button
	vtt_ui.call("set_role", "player")
	await _step_frames(3)
	check(panel != null and not panel.visible, "La barra flotante central permanece oculta (85385df9 / 3cfcf5eb)")
	check(hud_btn != null and hud_btn.visible and not hud_btn.disabled and hud_btn.text == "Trepar",
		"Botón contextual de 1 palabra 'Trepar' visible y activo junto a Acciones (actual: '%s')" % (hud_btn.text if hud_btn else ""))
	check(dive_btn == null or not dive_btn.visible, "Bucear cede su sitio al interactuable contextual cuando hay acción disponible")
	vtt_ui.call("set_role", "projector")
	await _step_frames(2)
	check(panel != null and not panel.visible, "Panel oculto en vista Proyector")
	vtt_ui.call("set_role", "dm")
	await _step_frames(2)
	check(panel != null and not panel.visible, "Sin barra central invasiva en rol DM")

	for tok in [mia, trinity, mike]:
		var ok_detect: bool = bool(climb.call("can_climb_token", tok))
		check(ok_detect, "%s en agua detecta bordillo escalable" % str(tok.get("token_name")))
		var ok_start: bool = bool(climb.call("try_climb_token", tok))
		check(ok_start, "%s inicia acción de subida al bordillo" % str(tok.get("token_name")))

	await _step_frames(45)
	for tok in [mia, trinity, mike]:
		check(tok.global_position.y >= PleamarStruct.ELEV_WALKWAY_SUBMERGED - 0.05,
			"%s queda arriba en seco (y=%.2fm)" % [str(tok.get("token_name")), tok.global_position.y])
		check(not bool(tok.get("in_water")) and not bool(tok.get("in_deep_water")),
			"%s sale del estado de agua" % str(tok.get("token_name")))

	# 1b. Rampa rocosa con salto B1 <-> B2 y acción contextual 'Saltar' (cd3723ea, 85385df9)
	vtt_ui.call("set_role", "player")
	mia.global_position = PleamarStruct.cell_to_world(42.0, 28.25, 1.78)
	mia.set("in_water", false)
	mia.set("in_deep_water", false)
	await _step_frames(4)
	check(bool(climb.call("can_jump_token", mia)), "En la rampa B1->B2, Mía detecta el salto hacia B2")
	check(hud_btn != null and hud_btn.visible and hud_btn.text == "Saltar",
		"En la rampa B1->B2, el botón contextual muestra 'Saltar' (actual: '%s')" % (hud_btn.text if hud_btn else ""))
	check(bool(climb.call("try_jump_token", mia)), "Mía inicia el salto desde la rampa B1 hacia B2")
	await _step_frames(45)
	check(mia.global_position.y >= PleamarStruct.ELEV_CAVE_MAIN - 0.10,
		"Mía aterriza en B2 Inferior tras saltar la rampa (y=%.2fm)" % mia.global_position.y)
	# Salto de vuelta B2 -> rampa B1
	mia.global_position = PleamarStruct.cell_to_world(42.0, 26.65, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	await _step_frames(4)
	check(bool(climb.call("can_jump_token", mia)) and bool(climb.call("try_jump_token", mia)),
		"Desde el borde sur de B2, Mía puede saltar de vuelta a la rampa de B1")
	await _step_frames(45)
	check(mia.global_position.y >= 0.85 and mia.global_position.y <= 2.35,
		"Mía aterriza de vuelta sobre la rampa rocosa B1 (y=%.2fm)" % mia.global_position.y)

	# 2. Pleamar: jugador en el agua junto al desembarco seco de B2 puede subir
	tide.call("set_tide", true, true)
	await _step_frames(3)
	var water_near_b2 := PleamarStruct.cell_to_world(41.4, 29.4, PleamarStruct.ELEV_TIDE_HIGH - 0.35)
	mia.global_position = water_near_b2
	mia.set("in_water", true)
	mia.set("in_deep_water", true)
	await _step_frames(3)
	var t_b2: Dictionary = climb.call("find_climb_target_for_token", mia)
	check(not t_b2.is_empty(), "En Pleamar, Mía junto al desembarco de B2 detecta superficie seca alcanzable")
	if not t_b2.is_empty():
		var ok_b2: bool = bool(climb.call("try_climb_token", mia))
		check(ok_b2, "En Pleamar, Mía inicia subida al desembarco de B2")
		await _step_frames(45)
		check(mia.global_position.y >= PleamarStruct.ELEV_CAVE_MAIN - 0.1,
			"En Pleamar, Mía queda sobre el umbral seco de B2 (y=%.2fm)" % mia.global_position.y)

	print("PLEAMAR_LEDGE_CLIMB_SUMMARY PASS=%d FAIL=%d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)
