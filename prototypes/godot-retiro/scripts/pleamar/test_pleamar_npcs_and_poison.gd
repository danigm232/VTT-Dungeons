extends SceneTree

## Suite automatizada para verificar:
## 1) Mejora de rocas volcánicas talladas, escaleras con peldaños cincelados y cartel de madera integrado en basalto.
## 2) Población canónica completa de Las Cuevas de Pleamar (29 actores, visibilidad contextual)
##    con sprites de la campaña, alturas de referencia visual y espacios de combate de B1 y B5.
## 3) Dinámica canónica de gases y envenenamiento del PDF (pág. 17): gradiente de olor a azufre,
##    Descanso Largo interior -> Salvación CON CD 13 -> condición nativa "envenenada",
##    curación mediante Restablecimiento menor o Descanso Largo al aire libre, y cierre al abrir respiradero B6.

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
	print("=== TEST PLEAMAR NPCS, ROCKS/STAIRS/SIGNPOST & CANONICAL POISONING ===")
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de res://scenes/pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(10)

	var npcs_builder := scene.get_node_or_null("PleamarNpcsBuilder")
	var poison_ctrl := scene.get_node_or_null("PleamarPoisonController")
	var tide_ctrl := scene.get_node_or_null("PleamarTideController")
	var cutaway_ctrl := scene.get_node_or_null("PleamarCutawayController")
	var vtt_ui := scene.get_node_or_null("VttRoleUi")
	check(npcs_builder != null and poison_ctrl != null and tide_ctrl != null and cutaway_ctrl != null and vtt_ui != null,
		"Controladores PleamarNpcsBuilder y PleamarPoisonController instanciados")

	# --- 1. ROCAS VOLCÁNICAS, ESCALERAS CINCELADAS Y CARTEL INTEGRADO ---
	for n in [
		"ExteriorWestCliffStaircase_ChiseledSteps",
		"ExteriorWestCliffStaircase_HexCurbs",
		"ExteriorEastCliffStaircase_ChiseledSteps",
		"ExteriorEastCliffStaircase_HexCurbs",
		"B1ToB2LandingStaircase",
		"B2EasternBasaltStaircase_ChiseledSteps",
		"MM_ExteriorSculptedRocks_0",
		"MM_ExteriorSculptedRocks_1",
		"MM_ExteriorSculptedRocks_2",
		"MM_InteriorSculptedRocks_0",
		"MM_InteriorSculptedRocks_1",
		"MM_InteriorSculptedRocks_2",
	]:
		check(scene.find_child(n, true, false) != null, "Geometría tallada/cincelada presente: " + n)

	var exit_low := scene.find_child("Exit_Back_Pleamar_Low", true, false)
	var exit_high := scene.find_child("Exit_Back_Pleamar_High", true, false)
	check(exit_low != null and exit_low.find_child("BasaltCairnSocket", true, false) != null,
		"Cartel Exit_Back_Pleamar_Low integrado con pedestal de rocas de basalto (BasaltCairnSocket)")
	check(exit_high != null and exit_high.find_child("BasaltCairnSocket", true, false) != null,
		"Cartel Exit_Back_Pleamar_High integrado con pedestal de rocas de basalto (BasaltCairnSocket)")
	var mound_low := exit_low.find_child("SoilMound", true, false) as Node3D if exit_low else null
	check(mound_low == null or not mound_low.visible, "Cartel de madera oculta montículo de tierra marrón genérico en favor del basalto")

	# --- 2. POBLACIÓN CANÓNICA DE PNJ Y CRIATURAS (28 VISIBLES + 1 LATENTE = 29) ---
	var spawned: Dictionary = npcs_builder.get("spawned_npcs") if npcs_builder else {}
	check(spawned.size() == 29, "Total canónico exacto: 29 criaturas/PNJ registrados (28 visibles + 1 Serpiente de fuego latente; actual: %d)" % spawned.size())

	var expected_heights := {
		"NPC_B1_SporeOctopus": 2.85, # Escala Grande D&D ajustada en 93f8e4b0 (1.50 * 1.90)
		"NPC_B2_Molen": 0.75,
		"NPC_B2_Kraz": 0.75,
		"NPC_B2_Hipsiz": 1.65,
		"NPC_B2_Rugoso": 1.65,
		"NPC_B2_VioletFungus_1": 1.40,
		"NPC_B2_VioletFungus_2": 1.40,
		"NPC_B2_VioletFungus_3": 1.40,
		"NPC_B3_Bispo": 0.75,
		"NPC_B3_Valup": 0.75,
		"NPC_B3_Popple": 0.75,
		"NPC_B3_Stirge_1": 0.35,
		"NPC_B3_Stirge_6": 0.35,
		"NPC_B4_Agric": 1.65,
		"NPC_B4_Omphalo": 1.65,
		"NPC_B4_Craterel": 1.65,
		"NPC_B4_Pleuro": 1.65,
		"NPC_B4_Subrufus": 1.65,
		"NPC_B4_Virosa": 1.65,
		"NPC_B5_Sinensa": 2.70,
		"NPC_B5_Auranta": 1.65,
		"NPC_B5_Enoc": 1.65,
		"NPC_B6_FumeDrake_1": 0.90,
		"NPC_B6_FumeDrake_2": 0.90,
		"NPC_B6_FireSnake": 1.20,
	}
	for k in expected_heights:
		check(spawned.has(k), "PNJ/criatura canónica presente: " + k)
		if spawned.has(k):
			var e: Dictionary = spawned[k]
			var frames: Array = e["frames"]
			var camo := str(k).begins_with("NPC_B2_VioletFungus")
			check(frames.size() == (1 if camo else 10) and e.pose != "legacy", "%s ciclo de sala (actual: %d)" % [k, frames.size()])
			check(is_equal_approx(float(e["height_m"]), float(expected_heights[k])),
				"%s altura de referencia visual %.2fm (actual: %.2fm)" % [k, float(expected_heights[k]), float(e["height_m"])])

	# Verificar jerarquía estricta de escalas D&D (Diminuto < Pequeño < Mediano < Grande)
	check(
		float(spawned["NPC_B3_Stirge_1"]["height_m"]) < float(spawned["NPC_B2_Molen"]["height_m"])
		and float(spawned["NPC_B2_Molen"]["height_m"]) < float(spawned["NPC_B6_FumeDrake_1"]["height_m"])
		and float(spawned["NPC_B6_FumeDrake_1"]["height_m"]) < float(spawned["NPC_B4_Agric"]["height_m"])
		and float(spawned["NPC_B4_Agric"]["height_m"]) < float(spawned["NPC_B5_Sinensa"]["height_m"]),
		"Jerarquía de tamaños D&D respetada: Estirge (0,35 m) < Brote (0,75 m) < Draco (0,90 m) < Adulto (1,65 m) < Sinensa (2,70 m)"
	)

	# Sinensa postrada, Estirges colgadas/agarradas medio escondidas en pared norte y Serpiente de fuego latente
	check(bool(spawned["NPC_B5_Sinensa"]["prone"]), "Sinensa presentada postrada/inconsciente en B5")
	check(scene.find_child("B3_StirgeWallRoostZone", true, false) != null and scene.find_child("MM_B3_StirgeRoostLedges", true, false) != null,
		"Zona de recovecos y cornisas de pared para estirges presente en B3 (B3_StirgeWallRoostZone)")
	for s_idx in range(1, 7):
		check(scene.find_child("StirgeRoostAnchor_%d" % s_idx, true, false) != null, "Marcador de posadero StirgeRoostAnchor_%d presente" % s_idx)
	var st1_node: Node3D = spawned["NPC_B3_Stirge_1"]["node"] as Node3D
	var st4_node: Node3D = spawned["NPC_B3_Stirge_4"]["node"] as Node3D
	check(not bool(npcs_builder.call("get_stirges_alerted")) and str(st1_node.get_meta("roost_state", "")) == "hanging" and str(st4_node.get_meta("roost_state", "")) == "wall_cling",
		"Las 6 estirges inician colgadas boca abajo y agarradas a la pared (medio escondidas según canon)")
	npcs_builder.call("set_stirges_alerted", true)
	check(bool(npcs_builder.call("get_stirges_alerted")) and str(st1_node.get_meta("roost_state", "")) == "swarming",
		"set_stirges_alerted(true) desprende el enjambre de la pared para combate en Fase 3")
	npcs_builder.call("set_stirges_alerted", false)
	var fire_snake: Node3D = npcs_builder.get("fire_snake_node") as Node3D
	check(fire_snake != null and not fire_snake.visible, "Serpiente de fuego permanece oculta dentro del cristal naranja hasta Fase 3")
	npcs_builder.call("set_fire_snake_hatched", true)
	check(fire_snake != null and fire_snake.visible, "set_fire_snake_hatched(true) muestra la Serpiente de fuego para Fase 3")
	npcs_builder.call("set_fire_snake_hatched", false)

	var leader: Dictionary = spawned["NPC_B5_Sinensa"]
	var original: Node3D = leader.node
	for key in ["NPC_B1_SporeOctopus", "NPC_B5_Sinensa"]:
		var large: Node3D = spawned[key].node
		var cells: Rect2i = npcs_builder.call("large_creature_cells", large)
		check(large.get_meta("size_category") == "Grande", key + " · categoría del apéndice B")
		check(cells.size == Vector2i(2, 2) and large.get_meta("space_meters") == Vector2(3, 3), key + " · cuatro casillas")
		check(cells.has_point(PleamarStruct.world_to_cell(large.global_position)), key + " · apoyo dentro de la ficha")
		check(is_equal_approx(large.get_meta("height_meters"), spawned[key].height_m), key + " · altura de escena coherente")
	var sanctuary_cells: Rect2i = npcs_builder.call("large_creature_cells", original)
	var origin := original.position
	check(leader.pose == "ill" and leader.sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y, "Postura propia de Sinensa")
	vtt_ui.set_role("player")
	scene.call("_on_dm_phase3_event_selected", 7)
	check(leader.pose == "ill", "El jugador no controla la recuperación de Sinensa")
	vtt_ui.set_role("dm")
	scene.call("_on_dm_phase3_event_selected", 7)
	check(leader.pose == "recovered" and not leader.prone and leader.frames.size() == 10 and spawned["NPC_B5_Enoc"].pose == "idle", "Recuperación y cuidadores")
	check(npcs_builder.call("large_creature_cells", original) == sanctuary_cells, "Sinensa conserva su espacio al recuperarse")
	scene.call("_on_dm_phase3_event_selected", 7)
	vtt_ui.set_role("player")
	check(leader.pose == "ill" and leader.prone and leader.node == original and original.position == origin and spawned["NPC_B5_Auranta"].pose == "healer", "Mismo actor y apoyo al volver")
	check(spawned["NPC_B4_Pleuro"].pose == "meld" and spawned["NPC_B3_Valup"].pose == "compost", "Unión y recolectores")
	var violet: Dictionary = spawned["NPC_B2_VioletFungus_1"]
	npcs_builder.call("set_violet_fungus_revealed", 0, true)
	check(violet.pose == "wake" and violet.frames.size() == 8, "Despertar del hongo")
	var old_visibility: bool = violet.node.get_parent().visible
	violet.node.get_parent().visible = true
	npcs_builder.call("_process", 1.0)
	check(violet.pose == "idle" and violet.frames.size() == 10, "El hongo despierta una sola vez y entra en reposo")
	violet.node.get_parent().visible = old_visibility
	npcs_builder.call("set_violet_fungus_revealed", 0, false)
	check(violet.pose == "camo", "Recupera su aspecto ambiental")
	# Pulpo siervo espora reacciona a la marea (+3,0 m)
	tide_ctrl.set_tide(false, true)
	await _step_frames(4)
	var octo: Node3D = npcs_builder.get("octopus_node") as Node3D
	check(not octo.visible and not octo.has_node("FactionRing") and not octo.get_node("Waterline").is_visible_in_tree(), "B1 sin silueta, estela ni anillo antes de la emboscada")
	var octo_y_low := octo.position.y if octo else -99.0
	var channel_cells: Rect2i = npcs_builder.call("large_creature_cells", octo)
	tide_ctrl.set_tide(true, true)
	await _step_frames(4)
	check(not octo.visible, "Pleamar no revela la criatura")
	var action = npcs_builder.get("octopus_action")
	check(action != null, "Acciones de B1 instaladas")
	if action:
		check(action.sounds.size() == 4 and action.sounds.values().all(func(p): return p.stream != null), "Cuatro sonidos WAV")
		for i in action.BEARINGS.size():
			var degrees: float = action.BEARINGS[i]
			check(action._nearest_view(degrees - 360.0, -1) == i, "Ángulo horizontal %d°" % degrees)
		check(action._nearest_view(16.0, 0) == 0 and action._nearest_view(17.0, 0) == 1, "Margen al pasar del frente a tres cuartos")
		check(action._nearest_view(-179.0, 5) == 5 and action._nearest_view(179.0, 5) == 5, "Sin salto al cruzar la vista posterior")
		var contacts := []
		action.strike_contact.connect(func(side): contacts.append(side))
		vtt_ui.call("set_role", "player")
		scene.call("_on_octopus_command", 13)
		check(not octo.visible, "Los jugadores no pueden iniciar ataques")
		vtt_ui.call("set_role", "dm")
		scene.call("_on_octopus_command", 13)
		action.set_process(false)
		action._process(0.20)
		check(not action.sprite.visible and action.wave.w > 0, "Solo una onda antes de salir")
		action._process(0.62)
		check(action.sprite.visible and action.actor.pose == "breach" and contacts.is_empty(), "Aparece solo el brazo")
		action._process(0.33)
		check(contacts == [1] and action.wave.w == 1.0 and action.reaction_at > 0.0, "Primer impacto en el canal y respuesta de la pared")
		action._process(0.62)
		action._process(1.14)
		check(contacts == [1, -1] and action.sprite.flip_h, "Pinza con dos contactos opuestos")
		action._process(2.40)
		check(not octo.visible and action.wave == Vector4.ZERO and not action.glow.visible, "Fin del ataque sin restos de luz ni onda")
		scene.call("_on_dm_phase3_event_selected", 1)
		action.set_process(false)
		action._process(0.96)
		action._process(33.0)
		check(action.state in ["display", "watch"] and contacts.size() == 2, "La rutina no ataca")
		scene.call("_on_octopus_command", 3)
		for i in 2:
			action._process(0.82)
			action._process(0.60)
		check(contacts == [1, -1, 1, -1] and action.state == "rest", "Dos golpes en superficie")
		scene.call("_on_octopus_command", 11)
		action._process(0.65)
		action._process(1.2)
		action._process(1.6)
		check(action.state == "rise" and contacts.back() == -1, "Ataque desde el agua con regreso a superficie")
		scene.call("_on_octopus_command", 4)
		action._process(1.2)
		check(not octo.visible and not action.is_processing(), "Inmersión completa")
		vtt_ui.call("set_role", "player")
		scene.call("_on_octopus_command", 14)
		check(not octo.visible, "El jugador no activa los dos brazos")
		vtt_ui.call("set_role", "dm")
		var before := contacts.size()
		scene.call("_on_octopus_command", 14)
		action.set_process(false)
		action._process(0.82)
		check(action.actor.pose == "surge" and contacts.size() == before, "Dos brazos sin adelantar el golpe")
		action._process(0.34)
		action._process(0.12)
		check(contacts.size() == before + 1 and contacts.back() == 0, "Aplastamiento con un solo contacto central")
		action._process(2.4)
		check(not octo.visible, "El cuerpo sigue oculto después del aplastamiento")
		scene.call("_on_dm_phase3_event_selected", 1)
		action.set_process(false)
		action._process(0.95)
		scene.call("_on_octopus_command", 15)
		action._process(0.56)
		check(action.actor.pose == "recoil" and action.sprite.texture == action.actor.frames[4], "Se protege al recibir un golpe")
		action._process(0.78)
		check(action.state == "rest" and contacts.size() == before + 1, "El repliegue no genera otro contacto")
		var cam := scene.get_node("TacticalCamera")
		scene.call("_on_octopus_command", 7)
		var pitch: float = cam.get("target_pitch")
		var distance: float = cam.get("target_distance")
		for i in 10:
			scene.call("_on_octopus_command", 17)
			check(action._nearest_view(float(cam.get("target_yaw")) - action.FRONT_YAW, -1) == (i+1) % 10, "Giro horizontal del DM %d" % i)
		scene.call("_on_octopus_command", 16)
		check(is_equal_approx(float(cam.get("target_yaw")), -52.0), "Giro contrario del DM")
		check(is_equal_approx(float(cam.get("target_pitch")), pitch) and is_equal_approx(float(cam.get("target_distance")), distance), "Girar mantiene el zoom y la inclinación")
		scene.call("_set_manual_camera", octo.global_position + Vector3.UP, 9.3, 36.0, -157.0, true, "b1")
		check(cam.near > 5.0 and cam.is_position_in_frustum(octo.global_position + Vector3.UP), "B1 · el corte de la pared conserva al pulpo")
		scene.call("_set_manual_camera", octo.global_position + Vector3.UP, 9.3, 36.0, -22.0, true, "b1")
		check(is_equal_approx(cam.near, 0.25), "B1 · se restablece el plano frontal al salir del ángulo oculto")
		check(action.actor.visual_height <= action.actor.height_m * 0.5, "El frontal ya recortado no supera media altura")
		for pose in ["body", "quarter", "flank", "profile", "aft", "back", "slam", "recoil"]:
			action._pose(pose)
			for frame in 10:
				action._draw(frame, 1.0)
				check(action.actor.pose == pose and action.sprite.region_enabled and action.sprite.region_rect.size.y <= action.sprite.texture.get_height() * 0.5, "Media silueta en el canal %s %d" % [pose, frame])
		var water_y := octo.position.y
		var line_mat: ShaderMaterial = action.foam.material_override
		var water_cut: Vector4 = line_mat.get_shader_parameter("cut")
		check(action.foam.global_position.y > float(npcs_builder.get("_sea_level_y")) + 0.085, "El contacto supera la cresta del shader de agua")
		check(line_mat.get_shader_parameter("skin") == action.sprite.texture and is_equal_approx(water_cut.z, action.sprite.region_rect.size.y / action.sprite.texture.get_height()), "El reflejo sigue el recorte real del manto")
		octo.position.y += 1.0
		action._pose("body")
		action._draw(0, 1.0)
		check(action.sprite.region_rect.size.y > action.sprite.texture.get_height() * 0.85 and not action.foam.visible, "Cuerpo entero sin espuma fuera del agua")
		octo.position.y = water_y
		vtt_ui.call("set_role", "player")
		for id in [18,19,20]:
			scene.call("_on_octopus_command", id)
			check(action.state == "rest", "Solo el DM controla el acecho y los brazos %d" % id)
		vtt_ui.call("set_role", "dm")
		npcs_builder.call("set_octopus_ambushed", false)
		scene.call("_on_octopus_command", 18)
		action.set_process(false)
		action._process(0.75)
		check(action.state == "stalk" and not action.sprite.visible and action.arms.size() == 8, "Ocho brazos sin revelar el manto")
		var origin_tips = action.tips.duplicate()
		var active_arms := {}
		for tick in 160:
			action._process(0.1)
			for i in action.arms.size():
				if action.arms[i].visible:
					active_arms[i] = true
		check(active_arms.size() == 8 and contacts.size() == before + 1, "Los ocho brazos exploran sin hacer daño")
		for i in action.tips.size():
			check(origin_tips[i] != action.tips[i], "Trayectoria propia del brazo %d" % i)
		var start_hits := contacts.size()
		scene.call("_on_octopus_command", 19)
		action._process(1.48)
		check(contacts.size() == start_hits and not action.command("trap"), "Sin impacto prematuro ni ataques solapados")
		action._process(1.32)
		check(contacts.slice(start_hits) == [-1,0,1], "El barrido conserva los tres contactos si cae la cadencia")
		action._process(1.0)
		check(action.state == "stalk" and not action.sprite.visible, "Regresa al acecho bajo el agua")
		scene.call("_on_octopus_command", 20)
		action._process(1.21)
		check(action.arms[0].visible and action.arms[1].visible and action.arms[0].flip_h != action.arms[1].flip_h, "Pinza opuesta")
		var contact_materials := {line_mat: true}
		for arm in action.arms:
			var contact: ShaderMaterial = arm.get_node("Waterline").material_override
			contact_materials[contact] = true
			if arm.visible:
				var cut: Vector4 = contact.get_shader_parameter("cut")
				check(arm.get_node("Waterline").global_position.y > float(npcs_builder.get("_sea_level_y")) + 0.085, "La espuma de la pinza queda sobre las olas")
				check(contact.get_shader_parameter("skin") == arm.texture and (cut.w < 0.0) == arm.flip_h, "Contacto reflejado con su propio tentáculo")
		check(contact_materials.size() == 9, "El manto y los ocho brazos conservan materiales independientes")
		action._process(1.6)
		check(contacts.slice(start_hits) == [-1,0,1,0] and action.state == "stalk", "Pinza central con un solo contacto")
		scene.call("_on_octopus_command", 4)
		check(not octo.visible and action.depth_weight == 0.0 and not action.arms.any(func(arm): return arm.visible), "Al ocultar se retiran silueta y brazos")
		vtt_ui.call("set_role", "player")
	npcs_builder.call("set_octopus_ambushed", true)
	check(octo.visible and spawned["NPC_B1_SporeOctopus"].pose == "wide", "B1 emergido")
	check(npcs_builder.call("large_creature_cells", octo) == channel_cells, "El pulpo conserva su espacio al emerger en pleamar")
	npcs_builder.call("set_octopus_ambushed", false)
	var octo_y_high := octo.position.y if octo else -99.0
	check(is_equal_approx(octo_y_high - octo_y_low, 3.0),
		"Pulpo siervo espora en B1 sube exactamente +3,0 m en Pleamar (%.2f -> %.2f)" % [octo_y_low, octo_y_high])
	tide_ctrl.set_tide(false, true)
	await _step_frames(4)

	var dry_positions := []
	for j in 3:
		dry_positions.append(scene.party[j].global_position)
		scene.party[j].global_position = Vector3(14.475-1.5*j,0.59,20.625)
	for step in 65: await physics_frame
	tide_ctrl.set_tide(true,false)
	check(scene.party[0].global_position.y < 0.0, "La ficha no anticipa la pleamar")
	tide_ctrl._process(0.35)
	check(absf(scene.party[0].global_position.y - (tide_ctrl.current_water_y-0.45))<0.03,"Flotación al subir la marea")
	tide_ctrl._process(1.0)
	tide_ctrl.set_tide(false,false)
	tide_ctrl._process(0.35)
	check(absf(scene.party[0].global_position.y - (tide_ctrl.current_water_y-0.45))<0.03,"Flotación al bajar la marea")
	tide_ctrl._process(1.0)
	await _step_frames(4)
	for j in 3:
		var swimmer = scene.party[j]
		check(swimmer.aquatic.in_water and swimmer.global_position.y < -0.3, "Sin apoyo entra en natación " + swimmer.token_name)
		swimmer.global_position = dry_positions[j]
	await _step_frames(4)

	# Contactos sincronizados sin cambiar casilla, PG ni condiciones de la mesa.
	var received := []
	action.hero_contact.connect(func(who, avoided): received.append([who.name,avoided]))
	var targets := scene.find_child("HeroStrikes",true,false) as PopupMenu
	check(targets != null and targets.item_count == 15, "Cinco acciones por héroe")
	for idx in 3:
		var hero = scene.party[idx]
		var saved_pos: Vector3 = hero.global_position
		hero.global_position=Vector3(14.475,0.59,20.625)
		check(not action.can_target(hero),"Rechaza apoyo falso sobre el canal")
		var mark := PleamarStruct.cell_to_world(37,34,0.55)
		check(absf(scene.tactical_environment._query_pleamar_floor_y(mark,-99.0)-mark.y)<0.02,"Apoyo físico en basalto")
		hero.global_position = mark
		vtt_ui.set_role("player")
		targets.id_pressed.emit(idx*5)
		check(not octo.visible, "Jugador sin autoridad sobre el latigazo")
		vtt_ui.set_role("dm")
		for mode in 5:
			received.clear()
			targets.id_pressed.emit(idx*5+mode)
			action.set_process(false)
			check(action.state == "duel" and action.defender == hero, "Objetivo %s · %d" % [hero.name,mode])
			action._process(1.09)
			check(received.is_empty() and not action.sprite.visible, "Anticipación con manto oculto")
			action._process(0.18)
			check(received == [[hero.name,mode==2 or (mode==3 and hero.char_key!="cleric")]], "Contacto en el turno del personaje")
			if mode == 4:
				check(hero.current_anim=="pleamar_grip" and hero.active_clip_frames.size()==6,"Agarre individual")
				check(action.arms[0].texture==action.grip_clip.frames[3],"Extensión del agarre")
			elif mode == 3:
				check(hero.current_anim=="pleamar_sweep" and hero.active_clip_frames.size()==8,"Defensa contra barrido")
				check(action.arms[0].texture==action.sweep_clip.frames[5],"Extensión del barrido")
				var tip: Sprite3D = action.arms[0]
				var toward: Vector3 = (mark-action.arm_origin).slide(Vector3.UP).normalized()
				check(tip.global_basis.y.dot(toward)<-0.15,"Extremo del brazo por encima del borde de basalto")
				check(tip.get_node("Waterline").global_basis.y.is_equal_approx(Vector3.UP),"Espuma horizontal durante el barrido")
			elif mode == 2:
				check(hero.current_anim == "pleamar_evade" and hero.active_clip_frames.size()==6, "Esquiva propia antes del impacto")
			else:
				check(hero.current_anim == "pleamar_brace" and hero.active_clip_frames.size() == 6, "Impacto dibujado de %s" % hero.name)
			if mode < 3:
				check(action.arms[0].texture == action.duel_clips[0].frames[4],"Fotograma del latigazo")
			action._process(0.82)
			if mode == 1:
				check(hero.current_anim == "pleamar_stagger" and action.arms[1].texture == action.duel_clips[1].frames[3],"Segundo impacto con poses distintas")
			action._process(1.28)
			check(received.size() == (2 if mode == 1 else 1) and not octo.visible and hero.global_position == mark, "Contactos exactos y casilla conservada")
		received.clear()
		targets.id_pressed.emit(idx*5)
		action.set_process(false)
		hero.global_position = saved_pos
		action._process(1.4)
		check(received.is_empty() and action.state == "hidden" and not action.can_target(hero), "Objetivo fuera del canal cancela sin impacto")
	vtt_ui.set_role("player")

	# Privacidad sala por sala en grupos de PNJ
	scene.call("apply_camera_preset", "exterior", true)
	await _step_frames(4)
	var grp_b5 := scene.find_child("RoomNPCs_B5", true, false) as Node3D
	check(grp_b5 != null and not grp_b5.visible, "En Exterior, RoomNPCs_B5 permanece oculto (sala por sala)")
	scene.call("apply_camera_preset", "b5", true)
	await _step_frames(4)
	check(grp_b5 != null and grp_b5.visible, "Al entrar en B5, RoomNPCs_B5 se hace visible automáticamente")

	# --- 3. DINÁMICA CANÓNICA DE ENVENENAMIENTO (PDF PÁG. 17) ---
	check(int(poison_ctrl.call("get_sulfur_level_for_zone", "exterior")) == 0, "Gradiente de azufre: Exterior = 0")
	check(int(poison_ctrl.call("get_sulfur_level_for_zone", "b2")) == 1, "Gradiente de azufre: B1-B3 = 1 (sutil)")
	check(int(poison_ctrl.call("get_sulfur_level_for_zone", "b4")) == 2, "Gradiente de azufre: B4-B5 = 2 (intenso)")
	check(int(poison_ctrl.call("get_sulfur_level_for_zone", "b6")) == 3, "Gradiente de azufre: B6 = 3 (vapores tóxicos)")

	# Colocar a los 3 héroes dentro de B4 y resolver Descanso Largo con tiradas fijas deterministas:
	# Mia: d20=14 (+2 CON = 16 >= 13 -> supera), Maria: d20=13 (+1 CON = 14 >= 13 -> supera), Mike: d20=5 (+2 CON = 7 < 13 -> ENVENENADO)
	var mia := scene.get_node_or_null("PlayerToken") as Node3D
	var maria := scene.get_node_or_null("RogueToken") as Node3D
	var mike := scene.get_node_or_null("WizardToken") as Node3D
	if mia: mia.global_position = PleamarStruct.cell_to_world(28.5, 11.8, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	if maria: maria.global_position = PleamarStruct.cell_to_world(29.5, 11.8, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	if mike: mike.global_position = PleamarStruct.cell_to_world(29.0, 12.6, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	await _step_frames(4)

	var rep_inside: Dictionary = poison_ctrl.call("trigger_long_rest", {"mia": 14, "maria": 13, "mike": 5})
	check(not bool(poison_ctrl.call("is_actor_poisoned", "mia")), "Descanso largo interior: Mia supera CD 13 (no envenenada)")
	check(not bool(poison_ctrl.call("is_actor_poisoned", "maria")), "Descanso largo interior: Trinity supera CD 13 (no envenenada)")
	check(bool(poison_ctrl.call("is_actor_poisoned", "mike")), "Descanso largo interior: Mike falla CD 13 (5+2=7) y queda Envenenado")
	check(str(rep_inside.get("summary", "")).contains("CD 13"), "Informe de descanso largo menciona CD 13")

	# Verificar sincronización con CombatRules y VttRoleUi.actors ("envenenada")
	var mike_has_rule_cond := false
	if vtt_ui.get("combat_controller") and vtt_ui.combat_controller.get("rules"):
		var r_mike: Dictionary = vtt_ui.combat_controller.rules.actors.get("mike", {})
		mike_has_rule_cond = (r_mike.get("conditions", []) as Array).has("envenenada")
	check(mike_has_rule_cond, "Estado nativo 'envenenada' sincronizado en CombatRules para Mike (desventaja real en ataques)")

	# Curación #1: Restablecimiento menor
	var cured_lr: bool = bool(poison_ctrl.call("cast_lesser_restoration", "mike"))
	check(cured_lr and not bool(poison_ctrl.call("is_actor_poisoned", "mike")),
		"Restablecimiento menor elimina el estado Envenenado de Mike")

	# Curación #2: Descanso largo al aire libre (exterior)
	poison_ctrl.call("trigger_long_rest", {"mia": 18, "maria": 18, "mike": 3})
	check(bool(poison_ctrl.call("is_actor_poisoned", "mike")), "Mike vuelve a quedar Envenenado al fallar descanso interior")
	if mike:
		mike.global_position = PleamarStruct.cell_to_world(24.8, 35.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08)
	await _step_frames(3)
	poison_ctrl.call("trigger_long_rest", {"mia": 18, "maria": 18, "mike": 2})
	check(not bool(poison_ctrl.call("is_actor_poisoned", "mike")),
		"Descanso largo al aire libre (exterior) cura automáticamente el estado Envenenado de Mike")

	# Apertura del respiradero B6: disipa humo sulfúrico y elimina riesgo de envenenamiento interior
	poison_ctrl.call("set_vent_opened", true)
	var b6_smoke := scene.find_child("B6SulfurSmokeGroup", true, false) as Node3D
	check(int(poison_ctrl.call("get_sulfur_level_for_zone", "b6")) == 0, "Con respiradero B6 abierto, nivel de azufre = 0")
	check(b6_smoke != null and not b6_smoke.visible, "Con respiradero B6 abierto, B6SulfurSmokeGroup se oculta")
	if mike:
		mike.global_position = PleamarStruct.cell_to_world(12.0, 14.0, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	poison_ctrl.call("trigger_long_rest", {"mia": 1, "maria": 1, "mike": 1})
	check(not bool(poison_ctrl.call("is_actor_poisoned", "mike")),
		"Con respiradero B6 abierto, el descanso largo interior ya NO envenena incluso con d20=1")

	# Privacidad de controles DM de descanso/veneno
	vtt_ui.set_role("dm")
	var dm_layer := scene.get_node_or_null("PleamarDmControlLayer") as CanvasLayer
	check(dm_layer != null and dm_layer.visible and scene.find_child("BtnLongRestPoison", true, false) != null,
		"Botones DM de Descanso Largo / Rest. Menor / Respiradero B6 visibles solo en rol DM")
	vtt_ui.set_role("player")
	check(dm_layer != null and not dm_layer.visible, "Barra DM oculta en vista Jugador")

	print("PLEAMAR_NPCS_POISON_SUMMARY PASS=%d FAIL=%d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)
