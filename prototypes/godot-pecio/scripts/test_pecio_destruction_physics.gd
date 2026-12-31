extends SceneTree

const PecioWorldState = preload("res://scripts/pecio_world_state.gd")
const Structure = preload("res://scripts/wreck_structure.gd")

var passed: int = 0
var failed: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("[PASS] ", msg)
	else:
		failed += 1
		printerr("[FAIL] ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("=== TEST DESTRUCCION, MASTIL, FUEGO Y VISUALES AAA (FASES 1-4) ===")
	var main := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(main)
	for _i in range(6):
		await process_frame

	var vtt_ui := main.find_child("VttRoleUi", true, false)
	var tmp_save := "user://test-pecio-destruction-tmp.cfg"
	if vtt_ui and "world_state" in vtt_ui:
		vtt_ui.world_state = PecioWorldState.new(tmp_save, false)
		vtt_ui.world_state.reset_defaults()

	var dest := main.find_child("PecioDestructionController", true, false)
	check(dest != null, "PecioDestructionController instanciado en Main")
	if not dest:
		main.free()
		quit(1)
		return

	# --- FASE 1: INVARIANTES VISUALES Y LUZ SUBMARINA C9 ---
	var ember := main.find_child("GalleyStoveEmberBed", true, false) as MeshInstance3D
	var stove_l := main.find_child("GalleyStoveFireLight", true, false) as OmniLight3D
	check(ember != null and ember.material_override is StandardMaterial3D and not (ember.material_override as StandardMaterial3D).emission_enabled, "Fogon C5 inicia apagado por defecto (sin brasa falsa)")
	check(stove_l != null and is_equal_approx(stove_l.light_energy, 0.0), "GalleyStoveFireLight inicia en 0.0")
	check(main.find_child("MastFallPivot", true, false) != null, "MastFallPivot creado en MainMastRigging")
	check(main.find_child("MainMastDeckPartners", true, false) != null and main.find_child("MastIronHoops", true, false) != null, "Fogonadura y 7 zunchos de hierro presentes en Palo Mayor")
	check(main.find_child("SternNameplate", true, false) != null, "Placa de popa SternNameplate presente")
	check(main.find_child("C9_P16OrganicReefArch", true, false) != null, "Arco rocoso organico C9_P16OrganicReefArch presente")

	var hero := main.find_child("PlayerToken", true, false) as PlayerToken
	check(hero != null, "PlayerToken presente")
	if hero:
		hero.position = Structure.get_world_pos(2.5, 0.12, 1.2)
		hero.in_water = false
		hero.set_torch_mode(true, false)
		check(hero.is_torch_lit and not hero.is_arcane_light, "En cubierta C1 la antorcha activa fuego normal")
		# Sumergirse en C9 y activar luz submarina arcana / farol hermetico
		hero.position = Structure.get_world_pos(-12.0, -5.85, -1.0)
		hero.in_water = true
		hero.set_torch_mode(true, false)
		check(hero.is_torch_lit and hero.is_arcane_light and hero.carried_light.light_energy >= 4.0, "En C9 sumergido activa Luz arcana / farol hermetico (energy >= 4.0)")
		hero.set_torch_mode(false, false)
		hero.in_water = false
		hero.position = Structure.get_world_pos(2.5, 0.12, 1.2)

	# --- FASE 2: PUERTAS, SUELOS, CLARABOYAS Y POOL DE ESCOMBROS RIGIDBODY3D ---
	var door_c4 := main.find_child("DoorC4", true, false) as InteractiveDoor
	check(door_c4 != null and not door_c4.is_destroyed, "DoorC4 inicia intacta")
	var r1: Dictionary = dest.call("damage_door", "c4-barred-door", 8, "bludgeoning")
	check(bool(r1.get("ok", false)) and not bool(r1.get("destroyed", true)) and int(r1.get("hp", 99)) < door_c4.max_hp, "DoorC4 recibe dano intermedio y muestra grietas")
	var r2: Dictionary = dest.call("damage_door", "c4-barred-door", 14, "bludgeoning")
	check(bool(r2.get("destroyed", false)) and door_c4.is_destroyed and not door_c4.door_leaf.visible, "DoorC4 destruida con astillas y paso libre")
	check(vtt_ui.world_state.c4_zombies_alerted, "Romper DoorC4 alerta a los zombis de C4 (canon)")
	var debris_root := main.find_child("DestructionDebris", true, false)
	check(debris_root != null and debris_root.get_child_count() > 0, "Pool PecioDebrisPhysics genera fragmentos RigidBody3D")

	var broke_plank: bool = dest.call("break_floor_panel", "c1_weak_plank_1", false)
	var shaft1 := main.find_child("C8TrapLightShaft_c1_weak_plank_1", true, false) as Node3D
	check(broke_plank and shaft1 != null and shaft1.visible, "Romper panel de suelo C1 abre boquete y activa haz de luz hacia C8")
	var broke_sky: bool = dest.call("break_floor_panel", "Skylight_C3_Port", false)
	check(broke_sky and bool(vtt_ui.world_state.destroyed_props.get("Skylight_C3_Port", false)), "Romper claraboya C3 persiste y libera luz a C4")

	# --- FASE 3: CORTE DE OBENQUES Y CAIDA FISICA DEL PALO MAYOR + WALKABLE_GRID ---
	check(dest.call("cut_shrouds", "port", false), "Corte de obenques de babor ejecutado")
	var sh_port := main.find_child("Shrouds_Port", true, false) as Node3D
	check(sh_port != null and not sh_port.visible, "Shrouds_Port ocultos tras cortarse")
	check(dest.call("collapse_mast", "bow", true), "Caida del Palo Mayor hacia Proa (C2) ejecutada")
	var pivot := main.find_child("MastFallPivot", true, false) as Node3D
	var stump := main.find_child("MainMastBrokenStump", true, false) as Node3D
	var bridge := main.find_child("FallenMastBridgeCol", true, false)
	var ladder_cofa := main.find_child("LadderCofa", true, false) as Node3D
	check(dest.get("mast_state") == "fallen" and dest.get("mast_fall_dir") == "bow", "Estado de mastil actualizado a fallen/bow")
	check(pivot != null and not pivot.basis.is_equal_approx(Basis.IDENTITY), "MastFallPivot rotado fisicamente hacia proa")
	check(stump != null and stump.visible, "MainMastBrokenStump visible en cubierta C1")
	check(bridge != null, "Colisionador pisable FallenMastBridgeCol creado sobre el tronco caido")
	check(ladder_cofa != null and not ladder_cofa.visible, "Transicion vertical LadderCofa desactivada tras caer el mastil")
	for _f in range(5):
		await physics_frame
	var grid := main.find_child("TacticalGrid", true, false)
	var stats: Dictionary = grid.get("build_stats") if grid else {}
	check(int(stats.get("walkable", 0)) > 1150, "WALKABLE_GRID recalculado en vivo tras modificar el barco (walkable=%d)" % int(stats.get("walkable", 0)))

	# --- FASE 4: SISTEMA DE FUEGO, AGUA, TOPE MX350 Y RESTAURACION ---
	check(not bool(dest.call("ignite_target", "c8_bilge", true)), "Fuego bloqueado en sentina humeda C8")
	check(not bool(dest.call("ignite_target", "c9_hold", true)), "Fuego bloqueado en bodega sumergida C9")
	check(bool(dest.call("set_galley_stove_lit", true, true)) and stove_l.light_energy > 2.0, "Fogon C5 se enciende correctamente")
	check(bool(dest.call("ignite_target", "sails", true)), "Incendio de velas activado")
	check(bool(dest.call("ignite_target", "c10_nest", true)), "Incendio de nido C10 activado")
	check(bool(dest.call("ignite_target", "deck_c1_mid", true)), "Incendio en cubierta C1 activado")
	var fire_lights := int(dest.call("_count_active_fire_lights"))
	check(fire_lights <= 2 and fire_lights >= 1, "Presupuesto de luces de fuego MX350 respetado (%d <= 2)" % fire_lights)

	# --- RESTAURACION INTEGRAL ---
	dest.call("restore_ship_integrity", true)
	for _f2 in range(4):
		await process_frame
	check(dest.get("mast_state") == "intact" and pivot.basis.is_equal_approx(Basis.IDENTITY), "Restauracion devuelve Palo Mayor a intacto")
	check(not door_c4.is_destroyed and door_c4.door_leaf.visible, "Restauracion devuelve DoorC4 intacta")
	check((dest.get("active_fires") as Dictionary).is_empty() and is_equal_approx(stove_l.light_energy, 0.0), "Restauracion apaga todos los fuegos y el fogon C5")
	check(main.find_child("FallenMastBridgeCol", true, false) == null, "Restauracion limpia puente del mastil caido")

	var abs_tmp := ProjectSettings.globalize_path(tmp_save)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)
	main.free()
	print("PECIO DESTRUCTION & PHYSICS: %d PASS / %d FAIL" % [passed, failed])
	quit(0 if failed == 0 else 1)
