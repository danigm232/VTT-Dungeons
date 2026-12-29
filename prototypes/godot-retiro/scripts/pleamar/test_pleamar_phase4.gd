extends SceneTree

## Suite automatizada de validación para FASE 4 (Tokens/Spawns escalables Nv.1/Nv.2,
## Auras DM de Esporas/Gas sulfúrico y optimización de luces/partículas/navegación).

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
	print("=== TEST PLEAMAR PHASE 4 (SPAWNS NV.1/NV.2, AURAS DM Y OPTIMIZACIÓN) ===")
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de res://scenes/pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(10)

	var p4 := scene.get_node_or_null("PleamarDmPhase4Controller")
	var npcs := scene.get_node_or_null("PleamarNpcsBuilder")
	var poison := scene.get_node_or_null("PleamarPoisonController")
	var vtt_ui := scene.get_node_or_null("VttRoleUi")
	check(p4 != null and npcs != null and poison != null and vtt_ui != null,
		"Controlador PleamarDmPhase4Controller presente con dependencias")

	# 1. Catálogo DM sustituido por el reparto canónico de Pleamar (sin 'Kobold vigilante')
	var enemies: Array = vtt_ui.get("enemies")
	check(enemies.size() == 7, "Catálogo DM de Pleamar con 7 grupos/encuentros canónicos B1–B6 (actual: %d)" % enemies.size())
	var has_kobold := false
	var has_octo := false
	var has_sinensa := false
	var has_drakes := false
	for e in enemies:
		var nm := str(e.get("name", ""))
		if nm.to_lower().contains("kobold"): has_kobold = true
		if nm.contains("Pulpo"): has_octo = true
		if nm.contains("Sinensa"): has_sinensa = true
		if nm.contains("Dracos"): has_drakes = true
	check(not has_kobold and has_octo and has_sinensa and has_drakes,
		"Panel DM muestra amenazas/aliados reales de Pleamar (Pulpo, Sinensa, Dracos) y 0 marcadores genéricos de Kobold")

	# 2. Escalado dinámico Nivel 1 / Nivel 2
	var spawned: Dictionary = npcs.get("spawned_npcs")
	var vf3: Node3D = spawned["NPC_B2_VioletFungus_3"]["node"] as Node3D
	var st6: Node3D = spawned["NPC_B3_Stirge_6"]["node"] as Node3D
	check(int(p4.get("encounter_tier")) == 2 and vf3.visible and st6.visible,
		"Nivel 2 por defecto: 3 Hongos violetas y 6 Estirges activos")

	p4.call("set_encounter_tier", 1, true)
	enemies = vtt_ui.get("enemies")
	check(int(p4.get("encounter_tier")) == 1 and (not vf3.visible) and (not st6.visible),
		"Escalado Nivel 1: reserva 1 Hongo violeta y 2 Estirges para grupo de nivel 1")
	check(int(enemies[0]["hp_max"]) == 24 and str(enemies[1]["name"]).contains("2"),
		"Escalado Nivel 1 ajusta PG del Pulpo (24) y contador de Hongos violetas (2 activos)")

	p4.call("set_encounter_tier", 2, true)
	enemies = vtt_ui.get("enemies")
	check(int(enemies[0]["hp_max"]) == 37 and vf3.visible and st6.visible,
		"Vuelta a Nivel 2 restaura PG completos (37) y todas las criaturas activas")

	# 3. Auras DM opcionales y privacidad estricta (solo visibles en rol DM)
	var rapport_grp := scene.find_child("DmAura_EsporasComprension", true, false) as Node3D
	var distress_grp := scene.find_child("DmAura_EsporasAuxilio", true, false) as Node3D
	var sulfur_grp := scene.find_child("DmAura_GasSulfurico", true, false) as Node3D
	var markers_grp := scene.find_child("DmSpawnMarkers_B1_B6", true, false) as Node3D
	check(rapport_grp != null and distress_grp != null and sulfur_grp != null and markers_grp != null,
		"Grupos 3D de las 3 auras DM y marcadores de spawn presentes")

	vtt_ui.set_role("dm")
	p4.call("set_aura_enabled", "rapport", true)
	p4.call("set_aura_enabled", "distress", true)
	p4.call("set_aura_enabled", "sulfur", true)
	p4.call("set_aura_enabled", "markers", true)
	check(rapport_grp.is_visible_in_tree() and distress_grp.is_visible_in_tree() and sulfur_grp.is_visible_in_tree() and markers_grp.is_visible_in_tree(),
		"En rol DM, todas las auras opcionales y marcadores se encienden limpiamente")

	# Al abrir respiradero B6, el aura de gas sulfúrico se apaga automáticamente
	poison.call("set_vent_opened", true)
	check(not sulfur_grp.is_visible_in_tree(), "Aura de Gas sulfúrico se oculta automáticamente al abrir el respiradero B6")
	poison.call("set_vent_opened", false)
	check(sulfur_grp.is_visible_in_tree(), "Aura de Gas sulfúrico reaparece si el respiradero vuelve a cerrarse")

	# Privacidad en Jugador y Proyector
	vtt_ui.set_role("player")
	check(not rapport_grp.is_visible_in_tree() and not sulfur_grp.is_visible_in_tree() and not markers_grp.is_visible_in_tree(),
		"Privacidad Jugador: auras y marcadores DM 100 % ocultos en vista Jugador")
	vtt_ui.set_role("projector")
	check(not rapport_grp.is_visible_in_tree() and not markers_grp.is_visible_in_tree(),
		"Privacidad Proyector: auras y marcadores DM 100 % ocultos en vista Proyector")

	# 4. Menú DM Fase 4 y auditoría de navegación / presupuesto de luces y partículas
	check(scene.find_child("BtnPhase4DmTools", true, false) != null, "Menú 'Fase 4 DM ▾' presente en la barra privada DM")
	vtt_ui.set_role("dm")
	scene.call("apply_camera_preset", "overview", true)
	await _step_frames(4)
	var audit_all: Dictionary = p4.call("audit_navigation_and_budget")
	check(int(audit_all["walkable_cells"]) >= 640, "WalkableGrid mantiene malla navegable completa en bajamar (actual: %d)" % int(audit_all["walkable_cells"]))

	scene.call("apply_camera_preset", "exterior", true)
	await _step_frames(4)
	var audit_ext: Dictionary = p4.call("audit_navigation_and_budget")
	check(int(audit_ext["active_lights"]) <= 8, "Presupuesto de luces en Exterior contenido (actual: %d luces activas)" % int(audit_ext["active_lights"]))

	scene.call("apply_camera_preset", "b2", true)
	await _step_frames(4)
	var audit_b2: Dictionary = p4.call("audit_navigation_and_budget")
	check(int(audit_b2["active_lights"]) < int(audit_all["active_lights"]),
		"Culling de luces en B2 reduce luces activas frente a overview (%d vs %d)" % [int(audit_b2["active_lights"]), int(audit_all["active_lights"])])
	check(int(audit_b2["active_particles"]) < int(audit_all["active_particles"]),
		"Partículas de salas ocultas pausadas fuera de B2 (%d vs %d en overview)" % [int(audit_b2["active_particles"]), int(audit_all["active_particles"])])

	print("PLEAMAR_PHASE4_SUMMARY PASS=%d FAIL=%d WALKABLE=%d LIGHTS_B2=%d/%d PARTICLES_B2=%d/%d" % [
		passed, failed, int(audit_b2["walkable_cells"]),
		int(audit_b2["active_lights"]), int(audit_all["active_lights"]),
		int(audit_b2["active_particles"]), int(audit_all["active_particles"])
	])
	scene.free()
	quit(0 if failed == 0 else 1)
