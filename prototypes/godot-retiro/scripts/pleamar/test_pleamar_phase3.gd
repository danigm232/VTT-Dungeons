extends SceneTree

## Suite automatizada de validación para FASE 3 (Interactividad estilo D&D / Baldur's Gate 3)
## de Las Cuevas de Pleamar:
## - B1: Lectura dinámica de profundidad según marea + trigger oculto de emboscada del Pulpo siervo espora.
## - B2: Recolección de Hongos con sombrero de corazón (CD 12 -> botín), inspección de hongos marchitos (pista plaga),
##       y camuflaje + revelación por proximidad / DM de los 3 Hongos violetas.
## - B3: Inspección del Nido de Estirges (Naturaleza CD 15), trigger de proximidad (1,5 m -> 6 estirges) y destrucción/fuego.
## - B5: Cosecha de Colmenilla Rubí con estado visual de "cosechado" y botín.
## - B6: Inspección de Cristales morados + Puzzle del Cristal Naranja (1 golpe -> fin humo/veneno, haz de luz solar brillante,
##       huevo de obsidiana + eclosión de Serpiente de fuego + 25 fragmentos de obsidiana recolectables).
## - UI BG3: Tooltip de inspección, modal presencial, chip de botín y botón privado DM ("Eventos F3").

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
	print("=== TEST PLEAMAR PHASE 3 (INTERACTIVIDAD ESTILO D&D / BALDUR'S GATE 3) ===")
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de res://scenes/pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(10)

	var ic := scene.get_node_or_null("PleamarInteractablesController")
	var npcs := scene.get_node_or_null("PleamarNpcsBuilder")
	var tide := scene.get_node_or_null("PleamarTideController")
	var poison := scene.get_node_or_null("PleamarPoisonController")
	var vtt_ui := scene.get_node_or_null("VttRoleUi")
	var mia := scene.get_node_or_null("PlayerToken") as Node3D
	check(ic != null and npcs != null and tide != null and poison != null and vtt_ui != null and mia != null,
		"Controlador PleamarInteractablesController y dependencias presentes")

	var items: Dictionary = ic.get("interactables")
	check(items.size() == 14, "14 nodos interactuables canónicos registrados en B1–B6 (actual: %d)" % items.size())
	check(scene.find_child("PleamarInspectTooltip", true, false) != null, "Tooltip flotante BG3 presente")
	check(scene.find_child("PleamarInteractDialog", true, false) != null, "Modal presencial de interacción presente")
	check(scene.find_child("BtnPhase3DmEvents", true, false) != null, "Menú DM 'Eventos F3' presente en barra privada DM")

	# --- 1. B1: AGUA DINÁMICA POR MAREA + EMBOSCADA OCULTA DEL PULPO ---
	tide.set_tide(false, true)
	await _step_frames(3)
	var read_low: String = str(ic.call("get_b1_water_readout_es"))
	check(read_low.contains("BAJAMAR") and read_low.contains("4.5"), "B1 agua en Bajamar indica 4,5 m: " + read_low)
	tide.set_tide(true, true)
	await _step_frames(3)
	var read_high: String = str(ic.call("get_b1_water_readout_es"))
	check(read_high.contains("PLEAMAR") and read_high.contains("7.5") and read_high.contains("2.45"), "B1 agua en Pleamar indica 7,5 m / 2,45 m: " + read_high)
	tide.set_tide(false, true)
	await _step_frames(3)

	check(not bool(ic.get("octopus_ambush_triggered")) and not bool(npcs.get("octopus_ambushed")),
		"B1: Pulpo siervo espora inicia oculto/acechando bajo el agua")
	# Mover a Mia al tramo central de B1 -> dispara el trigger oculto automáticamente
	mia.global_position = PleamarStruct.cell_to_world(36.8, 32.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08)
	await _step_frames(5)
	check(bool(ic.get("octopus_ambush_triggered")) and bool(npcs.get("octopus_ambushed")),
		"B1: Trigger oculto de proximidad dispara emboscada del Pulpo siervo espora")

	# --- 2. B2: RECOLECCIÓN SOMBRERO CORAZÓN (CD 12), MARCHITOS Y 3 HONGOS VIOLETAS ---
	var r_ok: Dictionary = ic.call("attempt_harvest_heartcap", "b2_heartcap_1", 16)
	check(bool(r_ok.get("passed")) and str(items["b2_heartcap_1"]["state"]) == "harvested",
		"B2: Hongo sombrero de corazón #1 recolectado con d20=16 (>= CD 12)")
	var r_fail: Dictionary = ic.call("attempt_harvest_heartcap", "b2_heartcap_2", 2)
	check(not bool(r_fail.get("passed")) and str(items["b2_heartcap_2"]["state"]) == "spoiled",
		"B2: Hongo sombrero de corazón #2 falla con d20=2 (< CD 12) y se estropea")
	var loot_now: Dictionary = ic.get("party_loot")
	check(loot_now.has("heartcap_mushroom") and int(loot_now["heartcap_mushroom"]["qty"]) == 1,
		"B2: Botín registra 1 × Hongo sombrero de corazón para pociones")

	var w_res: Dictionary = ic.call("inspect_withered_mushrooms", "b2_withered_blight_1", 15)
	check(bool(w_res.get("passed")) and str(w_res.get("clue", "")).contains("B6"),
		"B2: Inspección de hongos marchitos revela pista canónica de la plaga procedente de B6")

	var vf_arr: Array = ic.get("violet_fungi_revealed")
	check(not vf_arr[0] and not vf_arr[1] and not vf_arr[2], "B2: Los 3 Hongos violetas inician camuflados")
	# Acercar a Mia al Hongo violeta #1 -> se revela automáticamente por proximidad
	mia.global_position = PleamarStruct.cell_to_world(40.8, 20.8, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	await _step_frames(5)
	vf_arr = ic.get("violet_fungi_revealed")
	check(vf_arr[0] and not vf_arr[1], "B2: Proximidad de token revela Hongo violeta #1 a combate")
	# DM revela el resto de Hongos violetas
	ic.call("reveal_violet_fungus", 0, true)
	vf_arr = ic.get("violet_fungi_revealed")
	check(vf_arr[0] and vf_arr[1] and vf_arr[2], "B2: Orden DM revela los 3 Hongos violetas")

	# --- 3. B3: NIDO DE ESTIRGES (CD 15, PROXIMIDAD 1,5 M Y QUEMADO/DESTRUIBLE) ---
	var n_ins: Dictionary = ic.call("inspect_stirge_nest", 18)
	check(bool(n_ins.get("passed")) and str(n_ins.get("clue", "")).contains("6 estirges"),
		"B3: Inspección de Nido de Estirges (Naturaleza CD 15) revela las 6 estirges ocultas")
	check(not bool(npcs.call("get_stirges_alerted")), "B3: Estirges siguen colgadas/ocultas antes de acercarse a 1,5 m")
	# Acercar a Mia a <= 1,5 m del nido SW -> dispara enjambre de 6 estirges
	var nest_pos: Vector3 = items["b3_stirge_nest"]["pos"]
	mia.global_position = nest_pos + Vector3(0.9, 0.06, 0.0)
	await _step_frames(5)
	check(bool(npcs.call("get_stirges_alerted")), "B3: Área de proximidad (1,5 m) dispara el enjambre de 6 estirges")
	# Destruir / quemar nido
	var burned: bool = bool(ic.call("destroy_stirge_nest", true))
	check(burned and bool(ic.get("stirge_nest_destroyed")) and scene.find_child("B3StirgeNestFireVfx", true, false) != null,
		"B3: Nido de estirges destructible/quemable genera VFX de fuego y estado destruido")

	# --- 4. B5: COLMENILLA RUBÍ COSECHABLE ---
	var ruby_node := scene.find_child("Prop_B5_RubyMorel", true, false) as Node3D
	check(ruby_node != null and not bool(ic.get("ruby_morel_harvested")), "B5: Colmenilla Rubí lista antes de cosechar")
	check(bool(ic.call("harvest_ruby_morel")) and bool(ic.get("ruby_morel_harvested")), "B5: Colmenilla Rubí cosechada")
	check(ruby_node != null and ruby_node.scale.y < 0.5, "B5: Estado visual 'cosechado' aplicado a Prop_B5_RubyMorel")
	check((ic.get("party_loot") as Dictionary).has("ruby_morel"), "B5: Colmenilla Rubí añadida al botín")

	# --- 5. B6: CRISTALES MORADOS Y PUZZLE DEL CRISTAL NARANJA (EVENTO DINÁMICO COMPLETO) ---
	var p_res: Dictionary = ic.call("inspect_purple_crystals", 14)
	check(bool(p_res.get("passed")) and str(p_res.get("clue", "")).contains("sulfúrico"),
		"B6: Inspección de cristales morados revela emanación de gas tóxico y hollín")

	var org_node := scene.find_child("Prop_B6_OrangeCrystal", true, false) as Node3D
	var sun_grp := scene.find_child("B6SunlightRefractionGroup", true, false) as Node3D
	var sun_zone := scene.find_child("B6_SunlightZoneOverlay", true, false) as Node3D
	var egg_node := scene.find_child("Prop_B6_ObsidianEggShell", true, false) as Node3D
	var fire_snake := npcs.get("fire_snake_node") as Node3D
	var smoke_grp := scene.find_child("B6SulfurSmokeGroup", true, false) as Node3D

	check(org_node != null and org_node.visible and sun_grp != null and not sun_grp.visible and fire_snake != null and not fire_snake.visible,
		"B6 estado previo al golpe: cristal naranja intacto, luz solar apagada y Serpiente de fuego oculta")

	# 1 GOLPE FUERTE -> dispara toda la secuencia reactiva
	var shattered: bool = bool(ic.call("shatter_orange_crystal"))
	await _step_frames(6)
	check(shattered and bool(ic.get("orange_crystal_shattered")), "B6: Cristal naranja destruido tras 1 golpe fuerte")
	check(org_node != null and not org_node.visible, "B6 secuencia 1: Cristal naranja desaparece de la grieta oeste")
	check(bool(poison.get("vent_opened")) and smoke_grp != null and not smoke_grp.visible,
		"B6 secuencia 2: Desaparece toda la niebla/humo sulfúrico y cesa el debuff de veneno")
	check(sun_grp != null and sun_grp.visible and sun_zone != null and sun_zone.is_visible_in_tree(),
		"B6 secuencia 3: Entra haz potente de luz solar brillante refractada + zona táctica de luz solar")
	check(egg_node != null and egg_node.visible and fire_snake != null and fire_snake.visible,
		"B6 secuencia 4: Cae huevo de obsidiana llameante y eclosiona la Serpiente de fuego")

	# Recolectar los 25 fragmentos de obsidiana
	check(bool(ic.call("collect_obsidian_fragments")) and bool(ic.get("obsidian_loot_collected")),
		"B6 secuencia 5: Recolección de 25 fragmentos de obsidiana")
	var final_loot: Dictionary = ic.get("party_loot")
	check(final_loot.has("obsidian_fragments") and int(final_loot["obsidian_fragments"]["qty"]) == 25,
		"B6 botín exacto: 25 fragmentos de obsidiana registrados (actual: %d)" % int(final_loot.get("obsidian_fragments", {}).get("qty", 0)))

	# Verificar apertura de diálogo presencial BG3
	ic.call("open_interact_dialog", "b6_orange_crystal")
	var dlg := scene.find_child("PleamarInteractDialog", true, false) as Control
	check(dlg != null and dlg.visible, "Modal de interacción BG3 abre limpiamente al interactuar")

	print("PLEAMAR_PHASE3_SUMMARY PASS=%d FAIL=%d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)
