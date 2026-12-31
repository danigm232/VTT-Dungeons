extends SceneTree

## Test ligero (headless, sin carga GPU) para verificar la acción de subir al bordillo o piedra
## para cada jugador (Mía, Trinity, Mike) en Las Cuevas de Pleamar.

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

	# 1. Bajamar: cada jugador cae al canal de B1 y debe poder subir al bordillo de basalto
	tide.call("set_tide", false, true)
	await _step_frames(3)
	var water_positions: Array[Vector3] = [
		PleamarStruct.cell_to_world(29.8, 34.4, -0.35),
		PleamarStruct.cell_to_world(31.0, 34.6, -0.35),
		PleamarStruct.cell_to_world(32.2, 34.2, -0.35),
	]
	var heroes: Array[Node3D] = [mia, trinity, mike]
	for i in range(heroes.size()):
		heroes[i].global_position = water_positions[i]
		heroes[i].set("in_water", true)
		heroes[i].set("in_deep_water", true)
	await _step_frames(3)

	var btn := climb.get("action_btn") as Button
	var panel := climb.get("action_panel") as Control
	vtt_ui.call("set_role", "player")
	await _step_frames(2)
	check(panel != null and panel.visible and btn != null and not btn.disabled, "Botón visible y activo en rol Jugador cuando Mía está en el agua")
	vtt_ui.call("set_role", "projector")
	await _step_frames(2)
	check(panel != null and not panel.visible, "Botón oculto en vista Proyector")
	vtt_ui.call("set_role", "dm")
	await _step_frames(2)
	check(panel != null and panel.visible, "Botón visible en rol DM")

	for tok in [mia, trinity, mike]:
		var ok_detect: bool = bool(climb.call("can_climb_token", tok))
		check(ok_detect, "%s en agua detecta bordillo escalable" % str(tok.get("token_name")))
		var ok_start: bool = bool(climb.call("try_climb_token", tok))
		check(ok_start, "%s inicia acción de subida al bordillo" % str(tok.get("token_name")))

	# Avanzar frames de física para completar el arco (0.42 s)
	await _step_frames(45)
	for tok in [mia, trinity, mike]:
		check(tok.global_position.y >= PleamarStruct.ELEV_WALKWAY_SUBMERGED - 0.05,
			"%s queda arriba en seco (y=%.2fm)" % [str(tok.get("token_name")), tok.global_position.y])
		check(not bool(tok.get("in_water")) and not bool(tok.get("in_deep_water")),
			"%s sale del estado de agua" % str(tok.get("token_name")))

	# 2. Pleamar: jugador en el agua junto al umbral seco de B2 puede subir
	tide.call("set_tide", true, true)
	await _step_frames(3)
	var water_near_b2 := PleamarStruct.cell_to_world(40.2, 29.5, PleamarStruct.ELEV_TIDE_HIGH - 0.35)
	mia.global_position = water_near_b2
	mia.set("in_water", true)
	mia.set("in_deep_water", true)
	await _step_frames(3)
	var t_b2: Dictionary = climb.call("find_climb_target_for_token", mia)
	check(not t_b2.is_empty(), "En Pleamar, Mía junto al umbral de B2 detecta superficie seca alcanzable")
	if not t_b2.is_empty():
		var ok_b2: bool = bool(climb.call("try_climb_token", mia))
		check(ok_b2, "En Pleamar, Mía inicia subida al umbral de B2")
		await _step_frames(45)
		check(mia.global_position.y >= PleamarStruct.ELEV_CAVE_MAIN - 0.1,
			"En Pleamar, Mía queda sobre el umbral seco de B2 (y=%.2fm)" % mia.global_position.y)

	print("PLEAMAR_LEDGE_CLIMB_SUMMARY PASS=%d FAIL=%d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)
