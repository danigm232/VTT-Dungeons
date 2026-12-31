extends SceneTree

## Suite integral de validación técnica para el Núcleo Reutilizable Multi-Mapa
## (`prototypes/godot-shared/tactical_environment/tactical_environment_core.gd`)
## y los 3 bloques de entorno interactuable estilo Baldur's Gate 3 en Las Cuevas de Pleamar.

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
	print("=== TEST PLEAMAR BG3 TACTICAL ENVIRONMENT (BLOQUES 1, 2 Y 3 + NÚCLEO COMPARTIDO) ===")
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(10)

	var tenv := scene.get_node_or_null("PleamarTacticalEnvironment")
	var core: Node = tenv.get("core") if tenv else null
	var ledge := scene.get_node_or_null("PleamarLedgeClimb")
	var vtt_ui := scene.get_node_or_null("VttRoleUi")
	var npcs := scene.get_node_or_null("PleamarNpcsBuilder")
	var poison := scene.get_node_or_null("PleamarPoisonController")
	var mia := scene.get_node_or_null("PlayerToken") as Node3D
	var trinity := scene.get_node_or_null("RogueToken") as Node3D
	var mike := scene.get_node_or_null("WizardToken") as Node3D
	var cave_b := scene.get_node_or_null("PleamarCaveBuilder") as Node3D

	check(tenv != null and core != null, "Núcleo compartido TacticalEnvironmentCore cargado e inicializado")

	# ==========================================================================
	# VERIFICACIÓN BOTE CONDICIONAL (80a5967d): AUSENTE A PIE, PRESENTE EN BARCA
	# ==========================================================================
	var boat_n := scene.find_child("PleamarApproachRowboat", true, false) as Node3D
	check(boat_n != null and not boat_n.visible and not bool(cave_b.get("rowboat_present")),
		"Bote condicional (80a5967d): oculto por defecto al llegar a Pleamar a pie")
	cave_b.call("set_rowboat_present", true)
	check(boat_n.visible and bool(cave_b.get("rowboat_present")),
		"Bote condicional (80a5967d): visible cuando el grupo arriba en barca")

	# ==========================================================================
	# BLOQUE 1 · PULPO SIERVO ESPORA: BOTE, RAMPA, LANZAMIENTO Y BARRIDO
	# ==========================================================================
	var act = npcs.get("octopus_action")
	vtt_ui.call("set_role", "player")
	scene.call("_on_octopus_command", 101)
	check(act.state == "hidden", "La vista de jugador no dispara impactos")
	vtt_ui.call("set_role", "dm")
	scene.call("_on_octopus_command", 101)
	act.set_process(false)
	act._process(0.82)
	check(act._open_water(act.prop_root,0.54), "El brazo sale de agua libre junto al bote")
	check(act.actor.pose == "breach" and tenv.boat_state == "intact", "El bote sigue intacto al alzar el brazo")
	scene.call("_on_octopus_command", 5)
	act._process(0.1)
	scene.call("_on_octopus_command", 101)
	act._process(0.65)
	act._process(1.05)
	check(tenv.boat_state == "intact", "Cancelar y repetir sin adelantar el impacto")
	scene.call("_on_octopus_command", 102)
	act._process(0.12)
	act._process(0.11)
	check(tenv.ramp_state != "damaged", "Una orden simultánea no cambia el objetivo")
	check(tenv.b1_deformation_count == 1, "Un solo impacto, sin salpicadura en otra roca")
	check(str(tenv.get("boat_state")) == "damaged",
		"Bloque 1: Primer impacto del Pulpo daña y escora el bote ('damaged')")
	act._process(1.65)
	act.set_process(true)
	var r2: Dictionary = tenv.call("octopus_smash_boat", true)
	check(str(tenv.get("boat_state")) == "destroyed" and scene.find_child("ShatteredRowboatWreck", true, false) != null,
		"Bloque 1: Segundo impacto del Pulpo destroza el bote en tablones flotantes ('destroyed')")

	var wreck = scene.find_child("ShatteredRowboatWreck", true, false)
	check(wreck != null and wreck.has_node("Bow") and wreck.has_node("Stern") and wreck.get_child_count()==16,
		"Proa y popa separadas con catorce fragmentos")

	# Derrumbe parcial de la rampa B1->B2 + bloqueo de salto corto para FUE 8 + reparación con 'Anclar' cuerda
	var rr: Dictionary = tenv.call("octopus_break_ramp", true)
	check(str(tenv.get("ramp_state")) == "damaged" and bool(ledge.get("ramp_damaged")) and scene.find_child("RampFracturedBreachVisual", true, false) != null,
		"Bloque 1: El Pulpo fractura el labio de la rampa volcánica B1->B2")
	if trinity:
		trinity.global_position = PleamarStruct.cell_to_world(42.0, 28.5, 1.55)
		scene.call("select_party_member", 1, false)
	await _step_frames(3)
	var jump_blocked := not bool(ledge.call("try_jump_token", trinity))
	check(jump_blocked, "Bloque 1: Con la rampa rota, Trinity (FUE 8) no puede saltar hacia arriba sin cuerda anclada")
	var ctx_anchor: Dictionary = vtt_ui.call("_find_best_nearby_interactable")
	check(str(ctx_anchor.get("prompt", "")) == "Anclar",
		"Bloque 1: Botón contextual de 1 palabra ofrece 'Anclar' cuerda junto a la rampa fracturada")
	var anchored_ok: bool = bool(tenv.call("anchor_rope_on_damaged_ramp", trinity))
	check(anchored_ok and str(tenv.get("ramp_state")) == "anchored" and scene.find_child("RampAnchoredRopeVisual", true, false) != null,
		"Bloque 1: 'Anclar' tiende pitón y cuerda 3D sobre la rampa fracturada")
	var jump_after_rope: bool = bool(ledge.call("try_jump_token", trinity))
	check(jump_after_rope, "Bloque 1: Con la cuerda anclada, Trinity cruza la rampa fracturada hacia B2")
	await _step_frames(20)

	# Lanzamiento de escombros/maderos por el Pulpo
	var throw_target := PleamarStruct.cell_to_world(35.8, 30.8, PleamarStruct.ELEV_WALKWAY_SUBMERGED)
	var r_throw: Dictionary = tenv.call("octopus_throw_debris", throw_target, true)
	check(bool(r_throw.get("ok", false)) and int(core.call("get_cover_bonus_at", throw_target)) >= 2 and bool(core.call("is_difficult_terrain_at", throw_target)),
		"Bloque 1: El Pulpo arranca y lanza maderos/rocas generando cobertura parcial (+2 CA) y terreno difícil")

	# Barrido de pasarela al canal
	if mia:
		mia.global_position = PleamarStruct.cell_to_world(35.8, 31.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.06)
	var r_sweep: Dictionary = tenv.call("octopus_sweep_walkway", true)
	check((r_sweep.get("swept_actors", []) as Array).has("PlayerToken") and mia.has_meta("tactical_wet"),
		"Bloque 1: El barrido del Pulpo empuja a la ficha de la pasarela al canal marino y libera esporas")

	# ==========================================================================
	# BLOQUE 2 · REACTIVIDAD ELEMENTAL DE SETAS, SACOS, COMPOST, AGUA Y GASES
	# ==========================================================================
	# 1. Cortante sobre seta sana -> tala limpia ('felled'), apaga luz, cobertura +2 CA y penumbra, CERO nube de esporas
	var m_slash: Dictionary = core.call("apply_damage_to_prop", "tac_mush_b2_west", "cortante", 8, "mia", "handaxe")
	var p_west: Dictionary = core.call("get_prop", "tac_mush_b2_west")
	check(str(m_slash.get("new_state")) == "felled" and str(m_slash.get("surface")) == "darkness_patch" and int(core.call("get_cover_bonus_at", p_west["pos"])) >= 2,
		"Bloque 2: Daño cortante tala la seta gigante creando cobertura (+2 CA) y penumbra para Sigilo sin reventar esporas")

	# 2. Fuerza / Contundente sobre seta sana -> reventón de esporas ('spore_cloud')
	var m_force: Dictionary = core.call("apply_damage_to_prop", "tac_mush_b2_pond", "fuerza", 8, "mike", "magic-missile")
	check(str(m_force.get("new_state")) == "destroyed" and str(m_force.get("surface")) == "spore_cloud",
		"Bloque 2: Misil mágico / contundente revienta la seta gigante liberando nube de esporas (3 m)")

	# 3. Frío (Rayo de escarcha) sobre seta sana -> congela ('frozen'), y al romperse NO suelta esporas
	var m_cold1: Dictionary = core.call("apply_damage_to_prop", "tac_mush_b2_terrace", "frío", 6, "mike", "ray-of-frost")
	var m_cold2: Dictionary = core.call("apply_damage_to_prop", "tac_mush_b2_terrace", "contundente", 8, "mia", "mace")
	check(str(m_cold1.get("new_state")) == "frozen" and str(m_cold2.get("new_state")) == "destroyed" and str(m_cold2.get("surface")) == "ice",
		"Bloque 2: Rayo de escarcha cristaliza la seta y al romperla se fragmenta en hielo sin nube de esporas")

	# 4. Radiante (Llama sagrada) sobre foco de hongos marchitos -> purifica sin explosión y mejora actitud micónida
	var att_before := int(core.call("get_faction_attitude", "myconid_colony"))
	var m_rad: Dictionary = core.call("apply_damage_to_prop", "tac_blight_b2_south", "radiante", 6, "mia", "sacred-flame")
	var att_after := int(core.call("get_faction_attitude", "myconid_colony"))
	check(str(m_rad.get("new_state")) == "purified" and att_after > att_before,
		"Bloque 2: Llama sagrada purifica los hongos marchitos sin explosión y mejora la actitud de la Colonia Micónida")

	# 5. Disparo a distancia a saco colgante de Estirges en B3 -> cae ('fallen'), crea baba y neutraliza estirge
	var sac_res: Dictionary = core.call("apply_damage_to_prop", "tac_b3_sac_1", "perforante", 6, "maria", "shortbow")
	check(str(sac_res.get("new_state")) == "fallen" and str(sac_res.get("surface")) == "web_slime" and int(tenv.get("stirge_sacs_dropped")) == 1,
		"Bloque 2: Flechazo a saco colgante de B3 lo descuelga en plomada y neutraliza la estirge posada")

	# 6. Compost inflamable en B3 + extinción con frío generando cortina de vapor
	var comp_fire: Dictionary = core.call("apply_damage_to_prop", "tac_b3_compost_1", "fuego", 8, "mike", "burning-hands")
	var comp_pos: Vector3 = core.call("get_prop", "tac_b3_compost_1")["pos"]
	var comp_cold: Dictionary = core.call("apply_element_at_point", comp_pos, "frío", 1.8, 6, "mike", "ray-of-frost")
	check(str(comp_fire.get("new_state")) == "burning" and (comp_cold.get("created_surfaces", []) as Array).size() >= 1,
		"Bloque 2: El compost de B3 arde con fuego y al recibir frío se extingue levantando una cortina de vapor")

	# 7. Congelación del estanque de B2 con Rayo de escarcha
	var pond_pt := PleamarStruct.cell_to_world(45.2, 23.4, PleamarStruct.ELEV_B2_LOWER_POND_WATER)
	var pond_freeze: Dictionary = core.call("apply_element_at_point", pond_pt, "frío", 1.8, 6, "mike", "ray-of-frost")
	check(bool(pond_freeze.get("over_water", false)) and (pond_freeze.get("created_surfaces", []) as Array).size() >= 1,
		"Bloque 2: Rayo de escarcha sobre el estanque de B2 congela una placa de hielo resbaladiza")

	# 8. Ignición del gas sulfúrico en B6 con fuego mientras el respiradero está cerrado
	poison.call("set_vent_opened", false)
	var b6_pt := PleamarStruct.cell_to_world(11.0, 14.0, PleamarStruct.ELEV_CAVE_MAIN)
	var b6_blast: Dictionary = core.call("apply_element_at_point", b6_pt, "fuego", 2.4, 10, "mike", "burning-hands")
	var has_gas_boom := false
	for sid in b6_blast.get("created_surfaces", []):
		if str(sid).contains("gas_explosion"):
			has_gas_boom = true
	check(has_gas_boom, "Bloque 2: Lanzar fuego en B6 con el respiradero cerrado detona una deflagración de gas sulfúrico")

	# ==========================================================================
	# BLOQUE 3 · EMPUJONES CON DESNIVEL, ACEITE/BOLAS Y ACTITUD MICÓNIDA / SINENSA
	# ==========================================================================
	# 1. Empujón desde la terraza norte de B2 (y=6.25) hacia la planta baja (y=3.25 -> caída de 3,0 m = 1d6 + Derribado)
	var vf3_entry: Dictionary = npcs.get("spawned_npcs").get("NPC_B2_VioletFungus_3", {})
	var vf3_node := vf3_entry.get("node", null) as Node3D
	if is_instance_valid(vf3_node) and is_instance_valid(mia):
		vf3_node.global_position = PleamarStruct.cell_to_world(43.2, 18.7, PleamarStruct.ELEV_B2_UPPER + 0.05)
		mia.global_position = PleamarStruct.cell_to_world(43.2, 17.8, PleamarStruct.ELEV_B2_UPPER + 0.05)
		var shove_res: Dictionary = core.call("execute_tactical_shove", mia, vf3_node, 2.2, false, true)
		check(float(shove_res.get("drop_meters", 0.0)) >= 2.4 and int(shove_res.get("fall_d6", 0)) >= 1 and bool(shove_res.get("knocked_prone", false)),
			"Bloque 3: Empujar a un enemigo desde la terraza norte de B2 provoca caída real de +3 m (1d6) y estado Derribado")

	# 2. Objetos tácticos del inventario de María (Frascos de aceite y Bolas de metal) + química Aceite -> Fuego
	var cc: Node = vtt_ui.get("combat_controller")
	# La mochila inicial de esta escena no garantiza consumibles. Probar ambos estados en memoria.
	var stock: Dictionary = vtt_ui.inventory_bridge.items_for_actor("maria")
	var original := stock.duplicate(true)
	stock.clear()
	check(cc.call("_tactical_inventory_actions", "maria").is_empty(), "Sin objetos no aparecen acciones de lanzamiento")
	stock["aceite"] = {"count": 1}
	stock["bolas_de_metal"] = {"count": 1}
	var maria_inv_acts: Array = cc.call("_tactical_inventory_actions", "maria")
	stock.clear()
	stock.merge(original)
	var has_oil := false
	var has_balls := false
	for ia in maria_inv_acts:
		if str(ia.get("id")) == "throw-oil": has_oil = true
		if str(ia.get("id")) == "throw-ball-bearings": has_balls = true
	check(has_oil and has_balls, "Bloque 3: Rueda táctica de María expone 'Lanzar aceite' y 'Bolas de metal' desde su mochila real")

	var oil_spot := PleamarStruct.cell_to_world(28.5, 24.0, PleamarStruct.ELEV_CAVE_MAIN)
	core.call("launch_projectile", {"kind": "oil_flask", "from": oil_spot + Vector3(0, 1.5, 2.0), "to": oil_spot, "instant": true, "source_actor": "maria"})
	var ignite_oil: Dictionary = core.call("apply_element_at_point", oil_spot, "fuego", 1.5, 6, "mike", "fire-bolt")
	var oil_ignited := false
	for sid2 in ignite_oil.get("created_surfaces", []):
		if str(sid2).contains("surf_fire_"):
			oil_ignited = true
	check(oil_ignited, "Bloque 3: Química BG3 verificada: el charco de aceite lanzado por María prende en llamas (2d4) con fuego")

	# 3. Actitud de la Colonia Micónida y daño colateral sobre Sinensa en B5 -> ruptura de trance en B4 y hostilidad
	npcs.call("apply_revealed_rooms", ["b4", "b5"] as Array[String])
	var sinensa_pos: Vector3 = npcs.spawned_npcs.NPC_B5_Sinensa.node.global_position
	core.call("apply_element_at_point", sinensa_pos, "fuego", 2.2, 8, "mike", "burning-hands")
	var col_tier := str(core.call("get_faction_tier", "myconid_colony"))
	var craterel_pose := str(npcs.get("spawned_npcs").get("NPC_B4_Craterel", {}).get("pose", ""))
	check(col_tier == "hostile" and craterel_pose == "idle",
		"Bloque 3: Dañar colateralmente a Sinensa vuelve Hostil a toda la colonia y despierta del trance a los micónidos de B4")

	# ==========================================================================
	# VERIFICACIÓN REGRESIONES PLEAMAR REVIEW (20 ANOTACIONES)
	# ==========================================================================
	# c4a4a894: Celdas marinas exteriores al sur devuelven OPEN_SEA (sin saltos fantasma en agua)
	check(PleamarStruct.get_cell_kind(37, 42) == PleamarStruct.CellKind.OPEN_SEA and PleamarStruct.get_cell_kind(20, 48) == PleamarStruct.CellKind.OPEN_SEA,
		"Regresión agua (c4a4a894): celdas marinas exteriores al sur devuelven OPEN_SEA y no ROCK_WALL")
	# ce2ce442: Colisionador sólido en el promontorio rocoso este
	check(scene.find_child("EastHeadlandRockColliderBody", true, false) != null,
		"Colisión acantilado este (ce2ce442): EastHeadlandRockColliderBody presente")
	# fd037321: DM 'Traer todo el grupo' dentro de B3/B5 aterriza en suelo interior real (~3.25-3.55 m, no techo 26 m)
	vtt_ui.call("set_role", "dm")
	var b3_floor := PleamarStruct.cell_to_world(28.5, 24.5, PleamarStruct.ELEV_CAVE_MAIN)
	var tp_ok: bool = bool(vtt_ui.call("teleport_party_to_point", b3_floor, true))
	check(tp_ok and mia.global_position.y >= 2.8 and mia.global_position.y <= 4.4 and trinity.global_position.y <= 4.4,
		"Teletransporte DM interior (fd037321): grupo aterriza sobre suelo de caverna B3 (y=%.2f)" % mia.global_position.y)
	# a43f3417 & 080951fc: Acciones BG3 por héroe + Saltar primero + armas permitidas fuera de combate
	var cc_cat = load("res://combat/combat_catalogue.gd")
	var cc_tgt = load("res://combat/action_targeting.gd")
	var mia_exp: Array = cc_cat.explore_actions_for("mia")
	var mike_exp: Array = cc_cat.explore_actions_for("mike")
	var maria_exp: Array = cc_cat.explore_actions_for("maria")
	check(not mia_exp.is_empty() and str(mia_exp[0].get("id", "")) == "jump" and mia_exp.size() >= 10 and mike_exp.size() >= 10 and maria_exp.size() >= 10,
		"Acciones BG3 (080951fc): 'Saltar' primero y acciones de exploración específicas por héroe")
	var handaxe_act: Dictionary = {}
	for act_d in cc_cat.actions("mia"):
		if str(act_d.get("id", "")) == "thrown-handaxe":
			handaxe_act = act_d
	check(not handaxe_act.is_empty() and bool(cc_tgt.allows_free_cast(handaxe_act)),
		"Ataque fuera de combate (a43f3417): 'Lanzar hacha' (thrown-handaxe) permitido fuera de combate")
	# 350abbcf: Visión racial D&D 5e (Enana/Elfo = darkvision 18 m; Mediana sin luz = normal oscura)
	var rv_ctrl := scene.get_node_or_null("RacialVisionController")
	check(rv_ctrl != null, "Visión racial (350abbcf): RacialVisionController activo en escena")
	if rv_ctrl != null:
		vtt_ui.call("set_role", "player")
		mia.set("is_torch_lit", false)
		trinity.set("is_torch_lit", false)
		trinity.global_position = PleamarStruct.cell_to_world(28.5, 24.5, PleamarStruct.ELEV_CAVE_MAIN + 0.05)
		mia.global_position = PleamarStruct.cell_to_world(11.0, 14.0, PleamarStruct.ELEV_CAVE_MAIN + 0.05)
		scene.call("select_party_member", 0, false)
		await _step_frames(3)
		var mia_st: Dictionary = rv_ctrl.call("get_current_state")
		scene.call("select_party_member", 1, false)
		await _step_frames(3)
		var trin_st: Dictionary = rv_ctrl.call("get_current_state")
		check(str(mia_st.get("mode", "")) == "darkvision" and float(mia_st.get("range_m", 0.0)) >= 17.9 and str(trin_st.get("mode", "")) == "normal" and float(trin_st.get("vignette_amount", 0.0)) >= 0.4,
			"Visión racial (350abbcf): Mía tiene Visión en la oscuridad 18 m y Trinity (Mediana sin antorcha) oscuridad normal")
	# 5b0d3e20: Estirges de B3 visibles y reaccionan revoloteando ante antorcha
	mia.global_position = PleamarStruct.cell_to_world(28.5, 24.5, PleamarStruct.ELEV_CAVE_MAIN + 0.05)
	mia.set("is_torch_lit", true)
	await _step_frames(4)
	check(bool(npcs.call("get_stirges_fluttering")),
		"Estirges B3 (5b0d3e20): entrar en B3 con antorcha encendida activa el revoloteo canónico")
	# 850e3aa4 & 806712a6: Deformaciones de batalla B1 y escalada volcánica B6
	check(int(tenv.get("b1_deformation_count")) >= 3,
		"Físicas batalla B1 (850e3aa4): impactos del Pulpo generan deformaciones persistentes (%d)" % int(tenv.get("b1_deformation_count")))
	var b6_stal: Dictionary = core.call("apply_damage_to_prop", "tac_b6_stalactite_2", "contundente", 12, "mike", "magic-missile")
	tenv.call("trigger_b6_battle_escalation", 2)
	check(str(b6_stal.get("new_state", "")) == "fallen" and int(tenv.get("b6_battle_stage")) == 2,
		"Arena jefe B6 (806712a6): estalactita volcánica derrumbable y transformación progresiva del escenario")

	print("PLEAMAR_BG3_ENVIRONMENT_SUMMARY PASS=%d FAIL=%d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)
