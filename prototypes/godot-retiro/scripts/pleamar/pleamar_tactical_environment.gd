class_name PleamarTacticalEnvironment
extends Node3D

## Adaptador de campaña para Las Cuevas de Pleamar sobre el núcleo reutilizable
## `prototypes/godot-shared/tactical_environment/tactical_environment_core.gd`.
##
## Conecta los 3 bloques de interactividad tipo Baldur's Gate 3:
## - Bloque 1 (Pulpo Siervo Espora y destrucción B1):
##   * Daño progresivo y hundimiento/destrozo en tablones del bote (`PleamarApproachRowboat` + cierre de salida marítima).
##   * Fractura física del labio norte de la rampa volcánica B1->B2 (ensancha la brecha de salto; reparable con cuerda/pitones).
##   * Arranque y lanzamiento parabólico de peñascos de basalto o maderos del bote roto contra pasarelas / borde sur B2.
##   * Barrido de tentáculo sobre pasarela empujando fichas al agua y descolgando hongos de repisa.
## - Bloque 2 (Ecología reactiva por tipo de daño en B1–B6):
##   * Setas gigantes tácticas (cortante/perforante = tala para cobertura +2 CA y penumbra; contundente/fuerza = nube de esporas;
##     frío = cristaliza sin esporas; fuego = brasas; radiante = destello).
##   * Focos de hongos marchitos y Hongos Violetas reactivos a frío/radiante/fuego.
##   * 4 sacos/posaderos colgantes de Estirges descolgables a distancia en B3 + montículos de compost inflamables.
##   * Agua congelable con `Rayo de escarcha` (B1 y estanques B2) y deflagración de gas sulfúrico con fuego en B6/B4 oeste.
## - Bloque 3 (Física táctica contra PNJs, objetos de inventario y Actitud de la Colonia Micónida):
##   * Empujones (`shove`) con caída real desde la terraza norte de B2 (+3 m) o al canal B1 y choque contra setas/cristales.
##   * Reacción viva de la Colonia Micónida (`myconid_colony`: ruptura de trance en B4, cambio de anillos, protección de Sinensa).

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const BasaltKit = preload("res://scripts/pleamar/pleamar_basalt_kit.gd")

static var _core_script_cache: GDScript = null

var core: Node3D = null
var main_ctrl: Node3D = null
var cave_builder: Node3D = null
var phase2_art: Node3D = null
var npcs_builder: Node3D = null
var tide_controller: Node = null
var poison_controller: Node = null
var interactables_controller: Node3D = null
var ledge_climb: Node = null
var vtt_ui: Node = null

var boat_wreck_visual: Node3D = null
var wreck_age := 0.0
var damage_age := 0.0
var ramp_breach_visual: Node3D = null
var ramp_rope_anchor_visual: Node3D = null
var tactical_props_root: Node3D = null
var battle_deformations_root: Node3D = null

var boat_state: String = "intact" # intact | damaged | destroyed
var ramp_state: String = "intact" # intact | damaged | anchored
var stirge_sacs_dropped: int = 0
var b1_deformation_count: int = 0
var b6_battle_stage: int = 0 # 0: sulfúrica intacta, 1: fracturada en llamas, 2: devastada / grieta abierta
var _battle_sfx_player: AudioStreamPlayer = null
var _b1_ambient_drip_timer: float = 0.0
var _b6_vent_flare_timer: float = 0.0

static func _load_core_script() -> GDScript:
	if _core_script_cache != null:
		return _core_script_cache
	if ResourceLoader.exists("res://shared/tactical_environment/tactical_environment_core.gd"):
		_core_script_cache = load("res://shared/tactical_environment/tactical_environment_core.gd") as GDScript
	else:
		var abs_p := ProjectSettings.globalize_path("res://").path_join("../godot-shared/tactical_environment/tactical_environment_core.gd").simplify_path()
		_core_script_cache = ResourceLoader.load(abs_p) as GDScript
	return _core_script_cache

func setup(
	scene_ctrl: Node3D,
	c_builder: Node3D,
	p2_art: Node3D,
	npcs: Node3D,
	tide_ctrl: Node,
	poison_ctrl: Node,
	interact_ctrl: Node3D,
	climb_ctrl: Node,
	ui_node: Node
) -> void:
	main_ctrl = scene_ctrl
	cave_builder = c_builder
	phase2_art = p2_art
	npcs_builder = npcs
	tide_controller = tide_ctrl
	poison_controller = poison_ctrl
	interactables_controller = interact_ctrl
	ledge_climb = climb_ctrl
	vtt_ui = ui_node

	var CoreScript := _load_core_script()
	if CoreScript == null:
		push_error("No se pudo cargar TacticalEnvironmentCore")
		return
	core = CoreScript.new()
	core.name = "TacticalEnvironmentCore"
	add_child(core)

	tactical_props_root = Node3D.new()
	tactical_props_root.name = "PleamarTacticalPropsRoot"
	add_child(tactical_props_root)

	battle_deformations_root = Node3D.new()
	battle_deformations_root.name = "PleamarBattleDeformationsRoot"
	add_child(battle_deformations_root)

	core.call("configure_callbacks", {
		"floor_height_fn": Callable(self, "_query_pleamar_floor_y"),
		"is_water_at_fn": Callable(self, "_is_pleamar_water_at"),
		"water_level_fn": Callable(self, "_get_pleamar_water_y"),
		"flammable_gas_fn": Callable(self, "_get_pleamar_flammable_gas_at"),
		"notify_fn": Callable(self, "_notify_mesa"),
	})

	core.connect("prop_state_changed", Callable(self, "_on_prop_state_changed"))
	core.connect("faction_attitude_changed", Callable(self, "_on_faction_attitude_changed"))
	core.connect("vip_collateral_hit", Callable(self, "_on_vip_collateral_hit"))

	if is_instance_valid(tide_controller) and tide_controller.has_signal("tide_changed"):
		tide_controller.connect("tide_changed", Callable(self, "_on_tide_changed"))

	_register_factions_and_vips()
	_register_block1_octopus_targets()
	_register_block2_elemental_flora_and_hazards()
	_register_b6_volcanic_battlefield_props()
	_sync_with_interactables_signals()
	_connect_octopus_battle_deformations()

# ==============================================================================
# CALLBACKS AMBIENTALES DE PLEAMAR PARA EL NÚCLEO COMPARTIDO
# ==============================================================================

func _query_pleamar_floor_y(world_pos: Vector3, fallback_y: float = 0.0) -> float:
	if is_inside_tree() and get_world_3d():
		var space := get_world_3d().direct_space_state
		var exclude: Array[RID] = []
		if main_ctrl and main_ctrl.get("party") is Array:
			for pt in main_ctrl.get("party"):
				if is_instance_valid(pt) and pt is CollisionObject3D:
					exclude.append((pt as CollisionObject3D).get_rid())
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(world_pos.x, maxf(fallback_y, 7.5) + 2.5, world_pos.z),
			Vector3(world_pos.x, PleamarStruct.ELEV_SEABED_DEEP - 1.0, world_pos.z)
		)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return float(hit.position.y)
	var cell := PleamarStruct.world_to_cell(world_pos)
	return PleamarStruct.get_floor_height_at_cell(cell.x, cell.y)

func _get_pleamar_water_y(world_pos: Vector3) -> float:
	var cell := PleamarStruct.world_to_cell(world_pos)
	var kind := PleamarStruct.get_cell_kind(cell.x, cell.y)
	if kind == PleamarStruct.CellKind.B2_UPPER_POND:
		return PleamarStruct.ELEV_B2_UPPER_POND_WATER
	if kind in [PleamarStruct.CellKind.B2_LOWER_POND, PleamarStruct.CellKind.B2_WATERFALL]:
		return PleamarStruct.ELEV_B2_LOWER_POND_WATER
	if is_instance_valid(cave_builder) and "current_sea_level_y" in cave_builder:
		return float(cave_builder.get("current_sea_level_y"))
	return PleamarStruct.ELEV_TIDE_LOW

func _is_pleamar_water_at(world_pos: Vector3) -> bool:
	var cell := PleamarStruct.world_to_cell(world_pos)
	var kind := PleamarStruct.get_cell_kind(cell.x, cell.y)
	if kind in [PleamarStruct.CellKind.OPEN_SEA, PleamarStruct.CellKind.B1_CHANNEL, PleamarStruct.CellKind.B2_LOWER_POND, PleamarStruct.CellKind.B2_UPPER_POND]:
		return true
	if kind == PleamarStruct.CellKind.TIDAL_WALKWAY and is_instance_valid(tide_controller) and bool(tide_controller.get("is_high_tide")):
		return true
	return false

func _get_pleamar_flammable_gas_at(world_pos: Vector3) -> float:
	if is_instance_valid(poison_controller) and bool(poison_controller.get("vent_opened")):
		return 0.0
	var z := PleamarStruct.get_zone_at(world_pos)
	var zid := str(z.get("id", "exterior"))
	if zid == "b6":
		return 1.0
	# Fuga sulfúrica en el extremo oeste de B4 (junto al túnel hacia B6)
	var cell := PleamarStruct.world_to_cell(world_pos)
	if zid == "b4" and cell.x <= 24:
		return 0.65
	return 0.0

func _notify_mesa(msg: String) -> void:
	if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		vtt_ui.call("notify_mesa", msg)

# ==============================================================================
# BLOQUE 1 · PULPO SIERVO ESPORA, BOTE DESTRUCTIBLE, RAMPA Y LANZAMIENTO DE ROCAS
# ==============================================================================

func _register_block1_octopus_targets() -> void:
	# 1. Bote de aproximación en la boca de B1
	var boat_node: Node3D = cave_builder.get("rowboat_node") as Node3D if is_instance_valid(cave_builder) else null
	var boat_pos := boat_node.global_position if is_instance_valid(boat_node) else PleamarStruct.cell_to_world(28.4, 37.8, PleamarStruct.ELEV_TIDE_LOW + 0.08)
	core.call("register_prop", {
		"id": "b1_approach_rowboat",
		"title": "Bote de Remo del Grupo",
		"room_id": "b1",
		"material_tag": "wood_hull",
		"max_hp": 18,
		"hp": 18,
		"ac": 11,
		"pos": boat_pos,
		"radius": 2.0,
		"aim_height": 0.45,
		"visual_node": boat_node,
		"custom_wreck": true,
		"verb": "Romper",
	})

	# 2. Labio norte fracturable de la rampa volcánica B1 -> B2
	var ramp_lip_pos := PleamarStruct.cell_to_world(42.0, 27.9, PleamarStruct.B1_RAMP_LIP_Y)
	core.call("register_prop", {
		"id": "b1_to_b2_ramp_lip",
		"title": "Saliente Volcánico de la Rampa B1→B2",
		"room_id": "b1",
		"material_tag": "fractured_rock",
		"max_hp": 16,
		"hp": 16,
		"ac": 13,
		"pos": ramp_lip_pos,
		"radius": 1.65,
		"aim_height": 0.35,
		"verb": "Romper",
	})

## Las órdenes del DM se resuelven una sola vez, al tocar el agua.
## Reposo, reinicio de la emboscada o inmersión cancelan el contacto pendiente.
func attack_from_water(id: int) -> bool:
	var act = npcs_builder.get("octopus_action")
	if not is_instance_valid(act) or not is_instance_valid(core):
		return false
	var effect: Callable
	match id:
		101: effect = _hit_boat
		102: effect = _hit_ramp
		103: effect = _launch_debris.bind(Vector3.INF, false)
		104: effect = _sweep.bind(false)
		_: return false
	if id == 101:
		if boat_state=="destroyed": return false
		if is_instance_valid(cave_builder) and "rowboat_present" in cave_builder and not bool(cave_builder.get("rowboat_present")):
			_notify_mesa("No hay ningún bote en la boca de B1 (el grupo llegó a pie).")
			return false
	if not npcs_builder.get("octopus_ambushed"):
		interactables_controller.call("trigger_b1_octopus_ambush", true, true)
	var target := Vector3.INF
	if id == 101:
		target = cave_builder.rowboat_node.global_position
	elif id == 102:
		target = PleamarStruct.cell_to_world(40.65, 29.88, 0.7)
		target.y = _query_pleamar_floor_y(target,0.7)
	var started: bool = act.strike_from_water(-1 if id in [101, 104] else 1, effect, target)
	if started and target.is_finite():
		# La cámara abarca el punto de contacto y la raíz del brazo, sin mover la ficha.
		var focus := target + Vector3.UP * (_get_octopus_world_pos().y + 1.0 - target.y)
		main_ctrl.call("_set_manual_camera", focus, 11.5, 37.0, -22.0 if id == 101 else 49.0, id != 101, "b1")
	return started

func octopus_smash_boat(instant: bool = false) -> Dictionary:
	_ensure_octopus_active_and_strike(-1, instant)
	return _hit_boat()

func _hit_boat() -> Dictionary:
	var bpos: Vector3 = cave_builder.rowboat_node.global_position
	bpos.y = _get_pleamar_water_y(bpos)
	var res: Dictionary = core.call("apply_damage_to_prop", "b1_approach_rowboat", "bludgeoning", 10, "Pulpo Siervo Espora", "octopus-slam")
	_pulse_water_wave_at(bpos)
	_spawn_b1_impact_deformation(bpos, "timber")
	return res

func octopus_break_ramp(instant: bool = false) -> Dictionary:
	_ensure_octopus_active_and_strike(1, instant)
	return _hit_ramp()

func _hit_ramp() -> Dictionary:
	var rpos := PleamarStruct.cell_to_world(40.65,29.88,0.7)
	rpos.y = _query_pleamar_floor_y(rpos,0.7)
	var res: Dictionary = core.call("apply_damage_to_prop", "b1_to_b2_ramp_lip", "bludgeoning", 18, "Pulpo Siervo Espora", "octopus-slam")
	_pulse_water_wave_at(PleamarStruct.cell_to_world(41.2, 29.8, 0.2))
	_spawn_b1_impact_deformation(rpos, "basalt")
	return res

func octopus_throw_debris(target_world_pos: Vector3 = Vector3.INF, instant: bool = false) -> Dictionary:
	_ensure_octopus_active_and_strike(1, instant)
	return _launch_debris(target_world_pos, instant)

func _launch_debris(target_world_pos: Vector3, instant: bool) -> Dictionary:
	var octo_pos := _get_octopus_world_pos() + Vector3(0.0, 1.35, 0.0)
	var goal := target_world_pos
	if not goal.is_finite():
		goal = _pick_best_octopus_throw_target()
	var use_timber := boat_state in ["damaged", "destroyed"]
	var proj_kind := "boat_timber" if use_timber else "boulder"
	var proj: Dictionary = core.call("launch_projectile", {
		"kind": proj_kind,
		"from": octo_pos,
		"to": goal,
		"duration": 0.54,
		"arc_height": 2.65,
		"radius": 1.5,
		"source_actor": "Pulpo Siervo Espora",
		"instant": instant,
	})
	_pulse_water_wave_at(octo_pos)
	_spawn_b1_impact_deformation(goal, "basalt" if not use_timber else "timber")
	return {"ok": true, "projectile_kind": proj_kind, "target": goal, "projectile": proj}

func octopus_sweep_walkway(instant: bool = false) -> Dictionary:
	_ensure_octopus_active_and_strike(-1, instant)
	return _sweep(instant)

func _sweep(instant: bool) -> Dictionary:
	var octo_node := npcs_builder.get("octopus_node") as Node3D if is_instance_valid(npcs_builder) else null
	var octo_pos := _get_octopus_world_pos()
	var swept_actors: Array[String] = []
	if main_ctrl and main_ctrl.get("party") is Array:
		for tok_v in main_ctrl.get("party"):
			var tok := tok_v as Node3D
			if not is_instance_valid(tok):
				continue
			if tok.global_position.distance_to(octo_pos) <= 7.8 and tok.global_position.y <= 3.6:
				# Empujar hacia el canal central de B1
				var channel_pt := PleamarStruct.cell_to_world(37.2, 32.0, _get_pleamar_water_y(octo_pos))
				var fake_origin := tok.global_position - (channel_pt - tok.global_position).normalized() * 1.2
				var dummy := Node3D.new()
				add_child(dummy)
				dummy.global_position = fake_origin
				core.call("execute_tactical_shove", dummy, tok, 1.85, false, instant)
				dummy.queue_free()
				swept_actors.append(str(tok.name))
	# Sacudir hongos de la pared norte liberando nube de esporas en la pasarela
	var spore_spot := PleamarStruct.cell_to_world(35.8, 29.8, PleamarStruct.ELEV_WALKWAY_SUBMERGED)
	var sid: String = core.call("spawn_surface", "spore_cloud", spore_spot, 2.6, 2, {"save_dc": 12, "source": "Pulpo Siervo Espora"})
	if swept_actors.is_empty():
		_notify_mesa("¡El tentáculo del Pulpo barre la pasarela de B1 y sacude el muro desprendiendo una nube de esporas!")
	return {"ok": true, "swept_actors": swept_actors, "spore_surface_id": sid}

func anchor_rope_on_damaged_ramp(actor_tok: Node3D = null) -> bool:
	if ramp_state != "damaged":
		return false
	ramp_state = "anchored"
	if is_instance_valid(ledge_climb) and ledge_climb.has_method("set_ramp_rope_anchored"):
		ledge_climb.call("set_ramp_rope_anchored", true)
	_build_ramp_rope_anchor_visual()
	var who := "El grupo"
	if is_instance_valid(actor_tok) and "token_name" in actor_tok:
		who = str(actor_tok.get("token_name"))
	_notify_mesa("%s clava un pitón y tiende una cuerda firme sobre la rampa fracturada: ¡el paso B1↔B2 vuelve a ser seguro!" % who)
	return true

func _ensure_octopus_active_and_strike(side_dir: int, instant: bool) -> void:
	if is_instance_valid(interactables_controller) and not bool(interactables_controller.get("octopus_ambush_triggered")):
		interactables_controller.call("trigger_b1_octopus_ambush", true, false)
	elif is_instance_valid(npcs_builder) and not bool(npcs_builder.get("octopus_ambushed")):
		npcs_builder.call("set_octopus_ambushed", true)
	if not instant and is_instance_valid(npcs_builder):
		var act = npcs_builder.get("octopus_action")
		if is_instance_valid(act) and act.has_method("command"):
			act.call("command", "left" if side_dir < 0 else "right")

func _get_octopus_world_pos() -> Vector3:
	if is_instance_valid(npcs_builder):
		var onode := npcs_builder.get("octopus_node") as Node3D
		if is_instance_valid(onode):
			return onode.global_position
	return PleamarStruct.cell_to_world(37.6, 32.0, _get_pleamar_water_y(Vector3.ZERO))

func _pick_best_octopus_throw_target() -> Vector3:
	var octo_p := _get_octopus_world_pos()
	var best_p := PleamarStruct.cell_to_world(35.8, 31.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED)
	var best_d := 999.0
	if main_ctrl and main_ctrl.get("party") is Array:
		for tok_v in main_ctrl.get("party"):
			var tok := tok_v as Node3D
			if not is_instance_valid(tok):
				continue
			var d := tok.global_position.distance_to(octo_p)
			if d <= 16.0 and d < best_d:
				best_d = d
				best_p = Vector3(tok.global_position.x, _query_pleamar_floor_y(tok.global_position, tok.global_position.y), tok.global_position.z)
	return best_p

func _pulse_water_wave_at(pos: Vector3) -> void:
	# El clip ya actualiza la onda en cada fotograma hasta su extinción.
	if is_instance_valid(npcs_builder) and npcs_builder.get("octopus_action") != null:
		return
	if is_instance_valid(cave_builder) and cave_builder.get("mat_ocean_water") is ShaderMaterial:
		var sm := cave_builder.get("mat_ocean_water") as ShaderMaterial
		sm.set_shader_parameter("b1_impact", Vector4(pos.x, pos.z, 0.08, 1.0))

# ==============================================================================
# BLOQUE 2 · FLORA REACTIVA, SACOS DE ESTIRGES, COMPOST Y CRISTALES (B1–B6)
# ==============================================================================

func _register_block2_elemental_flora_and_hazards() -> void:
	var mush_mesh: Mesh = phase2_art.get("_mesh_mush_broad") as Mesh if is_instance_valid(phase2_art) else SphereMesh.new()
	var glow_mat: Material = phase2_art.get("_mat_mush_glow") as Material if is_instance_valid(phase2_art) else StandardMaterial3D.new()

	# 1. Setas gigantes tácticas individuales con luz propia (para tala / penumbra / reventón de esporas / congelación)
	var tactical_mushrooms := [
		{"id": "tac_mush_b1_mouth",   "room": "b1", "c": 32.8, "r": 31.6, "y": PleamarStruct.ELEV_WALKWAY_SUBMERGED, "sc": 1.05, "col": Color(0.18, 0.92, 0.86), "title": "Seta Luminosa de Orilla (B1)"},
		{"id": "tac_mush_b2_west",    "room": "b2", "c": 41.4, "r": 22.8, "y": PleamarStruct.ELEV_CAVE_MAIN,         "sc": 1.55, "col": Color(0.22, 0.94, 0.62), "title": "Seta Gigante Esmeralda (B2 Oeste)"},
		{"id": "tac_mush_b2_pond",    "room": "b2", "c": 47.2, "r": 23.2, "y": PleamarStruct.ELEV_CAVE_MAIN,         "sc": 1.48, "col": Color(0.76, 0.32, 0.98), "title": "Seta Gigante Amatista (B2 Estanque)"},
		{"id": "tac_mush_b2_terrace", "room": "b2", "c": 44.2, "r": 17.6, "y": PleamarStruct.ELEV_B2_UPPER,          "sc": 1.52, "col": Color(0.16, 0.88, 0.94), "title": "Seta Gigante de Terraza (B2 Norte)"},
		{"id": "tac_mush_b4_ring",    "room": "b4", "c": 26.6, "r": 13.8, "y": PleamarStruct.ELEV_CAVE_MAIN,         "sc": 1.60, "col": Color(0.20, 0.94, 0.78), "title": "Seta Guardiana del Círculo (B4)"},
	]
	for tm in tactical_mushrooms:
		var wp := PleamarStruct.cell_to_world(float(tm["c"]), float(tm["r"]), float(tm["y"]))
		var holder := Node3D.new()
		holder.name = "Prop_" + str(tm["id"])
		holder.position = wp
		var host_grp := _room_art_host(str(tm["room"]))
		host_grp.add_child(holder)

		var sc := float(tm["sc"])
		var t_mm := MultiMesh.new()
		t_mm.transform_format = MultiMesh.TRANSFORM_3D
		t_mm.use_colors = true
		t_mm.mesh = mush_mesh
		t_mm.instance_count = 1
		t_mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(sc, sc * 1.12, sc)), Vector3.ZERO))
		t_mm.set_instance_color(0, tm["col"] as Color)
		var mi := MultiMeshInstance3D.new()
		mi.name = "TacticalMushroomMesh"
		mi.multimesh = t_mm
		mi.material_override = glow_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

		var omni := OmniLight3D.new()
		omni.light_color = tm["col"]
		omni.light_energy = 1.25
		omni.omni_range = 4.8
		omni.position = Vector3(0.0, sc * 1.05, 0.0)
		holder.add_child(omni)

		core.call("register_prop", {
			"id": str(tm["id"]),
			"title": str(tm["title"]),
			"room_id": str(tm["room"]),
			"material_tag": "fungus_healthy",
			"max_hp": 8,
			"hp": 8,
			"ac": 10,
			"pos": wp,
			"radius": 1.15,
			"aim_height": sc * 0.85,
			"visual_node": holder,
			"light_node": omni,
			"faction_owner": "myconid_colony",
			"verb": "Cortar",
		})

	# 2. Focos de hongos marchitos plagados (B2) -> purificables con frío/radiante o incinerables con fuego
	var withered_mesh: Mesh = mush_mesh
	var withered_mat: Material = phase2_art.get("_mat_mush_withered") as Material if is_instance_valid(phase2_art) else glow_mat
	for wb in [
		{"id": "tac_blight_b2_south", "c": 41.2, "r": 25.0, "y": PleamarStruct.ELEV_CAVE_MAIN, "title": "Cúmulo de Hongos Marchitos (B2 Sur)"},
		{"id": "tac_blight_b2_north", "c": 43.2, "r": 17.2, "y": PleamarStruct.ELEV_B2_UPPER,  "title": "Cúmulo de Hongos Marchitos (B2 Terraza)"},
	]:
		var bwp := PleamarStruct.cell_to_world(float(wb["c"]), float(wb["r"]), float(wb["y"]))
		var bnode := Node3D.new()
		bnode.name = "Prop_" + str(wb["id"])
		bnode.position = bwp
		_room_art_host("b2").add_child(bnode)
		var bmi := MeshInstance3D.new()
		bmi.mesh = withered_mesh
		bmi.material_override = withered_mat
		bmi.scale = Vector3(1.15, 0.95, 1.15)
		bnode.add_child(bmi)

		core.call("register_prop", {
			"id": str(wb["id"]),
			"title": str(wb["title"]),
			"room_id": "b2",
			"material_tag": "fungus_blighted",
			"max_hp": 6,
			"hp": 6,
			"ac": 9,
			"pos": bwp,
			"radius": 1.1,
			"aim_height": 0.65,
			"visual_node": bnode,
			"faction_owner": "myconid_colony",
			"verb": "Purificar",
		})

	# 3. Los 3 Hongos Violetas hostiles de B2 (reaccionan a frío/fuego)
	var vf_coords := [
		Vector3(40.6, 20.6, PleamarStruct.ELEV_CAVE_MAIN),
		Vector3(47.8, 21.4, PleamarStruct.ELEV_CAVE_MAIN),
		Vector3(47.6, 14.2, PleamarStruct.ELEV_B2_UPPER),
	]
	for vi in range(3):
		var vwp := PleamarStruct.cell_to_world(vf_coords[vi].x, vf_coords[vi].y, vf_coords[vi].z)
		var v_entry: Dictionary = npcs_builder.spawned_npcs.get("NPC_B2_VioletFungus_%d" % (vi + 1), {}) if is_instance_valid(npcs_builder) else {}
		var vnode: Node3D = v_entry.get("node", null)
		core.call("register_prop", {
			"id": "tac_violet_fungus_%d" % (vi + 1),
			"title": "Hongo Violeta #%d" % (vi + 1),
			"room_id": "b2",
			"material_tag": "fungus_hostile",
			"max_hp": 18,
			"hp": 18,
			"ac": 5,
			"pos": vwp,
			"radius": 1.1,
			"aim_height": 0.9,
			"visual_node": vnode,
			"violet_index": vi,
			"faction_owner": "myconid_colony",
			"targetable": true,
		})

	# 4. 4 Sacos colgantes de Estirges en el muro norte de B3 (descolgables con arco / Misil mágico / Rayo de escarcha)
	var sac_spots := [
		{"id": "tac_b3_sac_1", "c": 25.45, "r": 20.65, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.35, "stirge_idx": 0},
		{"id": "tac_b3_sac_2", "c": 26.50, "r": 20.18, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.70, "stirge_idx": 1},
		{"id": "tac_b3_sac_3", "c": 31.15, "r": 20.72, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.55, "stirge_idx": 2},
		{"id": "tac_b3_sac_4", "c": 32.25, "r": 21.70, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.08, "stirge_idx": 4},
	]
	var sac_mesh: Mesh = phase2_art.get("_mesh_nest") as Mesh if is_instance_valid(phase2_art) else SphereMesh.new()
	var sac_mat: Material = phase2_art.get("_mat_nest") as Material if is_instance_valid(phase2_art) else StandardMaterial3D.new()
	for ss in sac_spots:
		var swp := PleamarStruct.cell_to_world(float(ss["c"]), float(ss["r"]), float(ss["y"]))
		var snode := MeshInstance3D.new()
		snode.name = "Prop_" + str(ss["id"])
		snode.mesh = sac_mesh
		snode.material_override = sac_mat
		snode.position = swp
		snode.rotation.x = PI
		snode.scale = Vector3(0.28, 0.38, 0.28)
		_room_art_host("b3").add_child(snode)

		core.call("register_prop", {
			"id": str(ss["id"]),
			"title": "Saco Colgante de Estirges",
			"room_id": "b3",
			"material_tag": "chitin_sac",
			"max_hp": 5,
			"hp": 5,
			"ac": 11,
			"pos": swp,
			"radius": 0.85,
			"aim_height": 0.0,
			"visual_node": snode,
			"stirge_idx": int(ss["stirge_idx"]),
			"faction_owner": "myconid_colony",
			"verb": "Derribar",
		})

	# 5. Nido principal de Estirges (B3) + 3 montículos de compost inflamables (B3)
	var nest_n := phase2_art.find_child("Prop_B3_StirgeNest", true, false) as Node3D if is_instance_valid(phase2_art) else null
	var nest_p := nest_n.global_position if is_instance_valid(nest_n) else PleamarStruct.cell_to_world(24.95, 20.55, PleamarStruct.ELEV_CAVE_MAIN)
	core.call("register_prop", {
		"id": "tac_b3_stirge_nest",
		"title": "Nido Gelatinoso de Estirges",
		"room_id": "b3",
		"material_tag": "compost_organic",
		"max_hp": 12,
		"hp": 12,
		"ac": 10,
		"pos": nest_p,
		"radius": 1.35,
		"aim_height": 0.9,
		"visual_node": nest_n,
		"verb": "Quemar",
	})

	for ci in range(3):
		var c_coords: Array[Vector2] = [Vector2(26.4, 24.8), Vector2(30.4, 24.4), Vector2(28.0, 20.6)]
		var cwp := PleamarStruct.cell_to_world(c_coords[ci].x, c_coords[ci].y, PleamarStruct.ELEV_CAVE_MAIN)
		core.call("register_prop", {
			"id": "tac_b3_compost_%d" % (ci + 1),
			"title": "Montículo de Compost Húmedo #%d" % (ci + 1),
			"room_id": "b3",
			"material_tag": "compost_organic",
			"max_hp": 14,
			"hp": 14,
			"ac": 8,
			"pos": cwp,
			"radius": 1.35,
			"aim_height": 0.45,
			"verb": "Quemar",
		})

	# 6. B6: Cristales morados tóxicos (peligro al chocar/empujar) y Gran Cristal Naranja (rompible con ataque/Misil mágico)
	var purp_n := phase2_art.find_child("Prop_B6_PurpleCrystals", true, false) as Node3D if is_instance_valid(phase2_art) else null
	var purp_p := purp_n.global_position if is_instance_valid(purp_n) else PleamarStruct.cell_to_world(15.0, 9.0, PleamarStruct.ELEV_CAVE_MAIN)
	core.call("register_prop", {
		"id": "tac_b6_purple_crystals",
		"title": "Cristales Morados Tóxicos",
		"room_id": "b6",
		"material_tag": "fungus_blighted",
		"max_hp": 14,
		"hp": 14,
		"ac": 12,
		"pos": purp_p,
		"radius": 1.45,
		"aim_height": 0.85,
		"visual_node": purp_n,
		"verb": "Romper",
	})

	var org_n := phase2_art.find_child("Prop_B6_OrangeCrystal", true, false) as Node3D if is_instance_valid(phase2_art) else null
	var org_p := org_n.global_position if is_instance_valid(org_n) else PleamarStruct.cell_to_world(4.85, 15.2, PleamarStruct.ELEV_B6_WEST_VENT)
	core.call("register_prop", {
		"id": "tac_b6_orange_crystal",
		"title": "Gran Cristal Naranja (Grieta Oeste)",
		"room_id": "b6",
		"material_tag": "fractured_rock",
		"max_hp": 8,
		"hp": 8,
		"ac": 11,
		"pos": org_p,
		"radius": 1.65,
		"aim_height": 1.25,
		"visual_node": org_n,
		"verb": "Romper",
	})

func _room_art_host(room_id: String) -> Node3D:
	if is_instance_valid(phase2_art) and phase2_art.get("room_art_groups") is Dictionary:
		var dict: Dictionary = phase2_art.get("room_art_groups")
		if dict.has(room_id) and is_instance_valid(dict[room_id]):
			return dict[room_id] as Node3D
	return tactical_props_root

# ==============================================================================
# BLOQUE 3 · FACCIONES PNJ (COLONIA MICÓNIDA), SINENSA Y EMPUJONES TÁCTICOS
# ==============================================================================

func _register_factions_and_vips() -> void:
	core.call("register_faction", "myconid_colony", "Colonia Micónida de Pleamar", 0)
	if is_instance_valid(npcs_builder) and npcs_builder.get("spawned_npcs") is Dictionary:
		var sp: Dictionary = npcs_builder.get("spawned_npcs")
		var sinensa_entry: Dictionary = sp.get("NPC_B5_Sinensa", {})
		var sinensa_node := sinensa_entry.get("node", null) as Node3D
		if is_instance_valid(sinensa_node):
			core.call("register_protected_vip", "NPC_B5_Sinensa", sinensa_node, "myconid_colony", "Sinensa (Líder Micónido)", 2.1)

func _sync_with_interactables_signals() -> void:
	if not is_instance_valid(interactables_controller):
		return
	if interactables_controller.has_signal("interactable_state_changed"):
		interactables_controller.connect("interactable_state_changed", Callable(self, "_on_phase3_interactable_changed"))

func _on_phase3_interactable_changed(iid: String, new_state: String) -> void:
	if iid == "b3_stirge_nest" and new_state == "destroyed":
		core.call("adjust_faction_attitude", "myconid_colony", 1, "destruir el nido de estirges de B3")
	elif iid == "b6_orange_crystal" and new_state == "shattered":
		var p: Dictionary = core.call("get_prop", "tac_b6_orange_crystal")
		if not p.is_empty():
			p["state"] = "destroyed"
		core.call("adjust_faction_attitude", "myconid_colony", 2, "ventilar los vapores tóxicos de B6")

func _on_prop_state_changed(prop_id: String, _old_state: String, new_state: String, context: Dictionary) -> void:
	match prop_id:
		"b1_approach_rowboat":
			_handle_rowboat_state_transition(new_state)
		"b1_to_b2_ramp_lip":
			if new_state in ["damaged", "destroyed"]:
				_handle_ramp_fractured()
		"tac_b3_stirge_nest":
			if new_state == "burning" and is_instance_valid(interactables_controller) and not bool(interactables_controller.get("stirge_nest_destroyed")):
				interactables_controller.call("destroy_stirge_nest", true)
		"tac_b6_orange_crystal":
			if new_state == "destroyed" and is_instance_valid(interactables_controller) and not bool(interactables_controller.get("orange_crystal_shattered")):
				interactables_controller.call("shatter_orange_crystal")
			trigger_b6_battle_escalation(2)
		"tac_b6_purple_crystals":
			if new_state in ["damaged", "destroyed"]:
				_spawn_b6_crystal_shatter_burst(core.call("get_prop", prop_id).get("pos", Vector3.ZERO), Color(0.84, 0.20, 0.98))
				trigger_b6_battle_escalation(maxi(b6_battle_stage, 1))
		_:
			if prop_id.begins_with("tac_b6_stalactite_") and new_state in ["fallen", "destroyed"]:
				_collapse_b6_stalactite(prop_id)
			elif prop_id.begins_with("tac_b6_vent_") and new_state in ["burning", "damaged", "destroyed", "frozen"]:
				_react_b6_sulfur_vent(prop_id, new_state)
			elif prop_id.begins_with("tac_violet_fungus_"):
				var p: Dictionary = core.call("get_prop", prop_id)
				var vi := int(p.get("violet_index", 0))
				if is_instance_valid(interactables_controller):
					interactables_controller.call("reveal_violet_fungus", vi, false)
				if new_state == "destroyed":
					core.call("adjust_faction_attitude", "myconid_colony", 1, "abatir un Hongo Violeta invasor")
			elif prop_id.begins_with("tac_b3_sac_") and new_state == "fallen":
				stirge_sacs_dropped += 1
				var p2: Dictionary = core.call("get_prop", prop_id)
				var sidx := int(p2.get("stirge_idx", -1))
				_neutralize_roosting_stirge(sidx)

func _handle_rowboat_state_transition(new_state: String) -> void:
	boat_state = new_state
	var boat_node: Node3D = cave_builder.get("rowboat_node") as Node3D if is_instance_valid(cave_builder) else null
	if new_state == "damaged":
		if is_instance_valid(boat_node):
			damage_age = 0.0
			boat_node.rotation.z = deg_to_rad(4.0)
			boat_node.rotation.x = deg_to_rad(-6.0)
		_notify_mesa("¡CRUJE EL BOTE! El impacto abre una vía de agua en el casco (Dañado · sirve de cobertura precaria, un golpe más lo partirá).")
	elif new_state == "destroyed":
		if is_instance_valid(boat_node):
			boat_node.visible = false
		_spawn_shattered_boat_wreck()
		cave_builder.call("set_rowboat_present",false)
		# Cualquier héroe subido/pegado al bote cae al agua
		var bpos: Vector3 = core.call("get_prop", "b1_approach_rowboat").get("pos", Vector3.ZERO)
		if main_ctrl and main_ctrl.get("party") is Array:
			for tok_v in main_ctrl.get("party"):
				var tok := tok_v as Node3D
				if not is_instance_valid(tok) or not boat_node: continue
				var local := (tok.global_position-bpos).rotated(Vector3.UP,-boat_node.rotation.y)
				if absf(local.x)<2.3 and absf(local.z)<0.85 and _query_pleamar_floor_y(tok.global_position)<_get_pleamar_water_y(bpos):
					tok.global_position.y = _get_pleamar_water_y(bpos) - 0.45
					tok.set_meta("tactical_wet", true)
		# Bloquear salida marítima en bote si estaba activa
		if main_ctrl:
			var sea_exit := main_ctrl.find_child("Exit_Return_Retreat_Sea", true, false)
			if is_instance_valid(sea_exit):
				sea_exit.set("dm_locked", true)
				if sea_exit is Node3D:
					(sea_exit as Node3D).visible = false
		_notify_mesa("¡BOTE DESTROZADO! El casco se parte en tablones flotantes: la huida en bote queda anulada (regreso obligatorio por costa o bosque P1).")

func _spawn_shattered_boat_wreck() -> void:
	if is_instance_valid(boat_wreck_visual):
		return
	var bpos: Vector3 = core.call("get_prop", "b1_approach_rowboat").get("pos", PleamarStruct.cell_to_world(28.4, 37.8, 0.08))
	boat_wreck_visual = Node3D.new()
	boat_wreck_visual.name = "ShatteredRowboatWreck"
	boat_wreck_visual.position = Vector3(bpos.x, _get_pleamar_water_y(bpos) + 0.05, bpos.z)
	add_child(boat_wreck_visual)

	var boat: Node3D = cave_builder.rowboat_node
	boat_wreck_visual.rotation.y = boat.rotation.y
	# Conservar el color, la veta y los remaches del modelo real en dos mitades.
	for sign_x in [-1.0,1.0]:
		var half := Node3D.new()
		half.name = "Bow" if sign_x>0 else "Stern"
		boat_wreck_visual.add_child(half)
		for key in ["BoatHullMesh","BoatGunwaleTrimMesh"]:
			var source := boat.get_node(key) as MeshInstance3D
			var arrays := source.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var triangles := PackedInt32Array()
			for j in range(0,vertices.size(),3):
				if sign_x*(vertices[j].x+vertices[j+1].x+vertices[j+2].x)>0:
					triangles.append_array(PackedInt32Array([j,j+1,j+2]))
			arrays[Mesh.ARRAY_INDEX] = triangles
			var fragment := MeshInstance3D.new()
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			fragment.mesh = mesh
			fragment.material_override = source.material_override
			half.add_child(fragment)
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://assets/textures/oak-v4.webp")
	wood.vertex_color_use_as_albedo = true
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	wood.roughness = 0.6
	for i in 14:
		var chip := MeshInstance3D.new()
		chip.mesh = _broken_board(i)
		chip.material_override = wood
		boat_wreck_visual.add_child(chip)
	_animate_boat(0.0)

func _broken_board(i: int) -> ArrayMesh:
	# Listones con dos caras, cantos y testas astilladas.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.42+float((i*7)%11)*0.107
	var width := 0.085+float(i%5)*0.028
	var tone := Color("#d4a674").darkened(0.06*(i%6))
	for j in 6:
		var strip: Array[Vector3] = []
		for row in [j,j+1]:
			var z := width*(float(row)/6.0-0.5)
			var a := length*(-0.5+0.15*sin(row*4.8+i))
			var b := length*(0.5+0.12*cos(row*4.1-i))
			strip.append_array([Vector3(a,0,z),Vector3(b,0,z),Vector3(b,0.055,z),Vector3(a,0.055,z)])
		for k in 4:
			var n := (k+1)%4
			st.set_color(tone if k==2 else tone.darkened(0.33))
			for idx in [k,n,n+4,k,n+4,k+4]:
				var v := strip[idx]
				st.set_uv(Vector2(v.x,v.z*2+v.y))
				st.add_vertex(v)
		for end in [0,4]:
			if (end==0 and j==0) or (end==4 and j==5):
				for idx in [0,1,2,0,2,3]:
					var v := strip[end+idx]
					st.set_uv(Vector2(v.x,v.y))
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _animate_boat(delta: float) -> void:
	if boat_state=="damaged" and is_instance_valid(cave_builder.rowboat_node):
		damage_age += delta
		var boat: Node3D = cave_builder.rowboat_node
		var sway := sin(9.0*damage_age)*exp(-2.2*damage_age)
		boat.rotation.z = 0.07+0.18*sway
		boat.rotation.x = -0.10-0.20*sway
		boat.position.y = _get_pleamar_water_y(boat.position)-0.055*smoothstep(0.0,0.8,damage_age)-0.12*sway
	if not is_instance_valid(boat_wreck_visual): return
	var old := wreck_age
	wreck_age += delta
	var t := wreck_age
	boat_wreck_visual.position.y = _get_pleamar_water_y(boat_wreck_visual.position)
	for i in boat_wreck_visual.get_child_count():
		var part := boat_wreck_visual.get_child(i) as Node3D
		if i<2:
			var side := 1.0 if i==0 else -1.0
			var split := 1.0-exp(-2.7*t)
			part.position = Vector3(side*0.52*split,0.16*sin(t*8)*exp(-2*t)-0.42*split,side*0.26*split)
			part.rotation = Vector3(side*0.35*split,side*0.17*split,0.07+side*0.21*split)
			continue
		var phase := i*2.4
		var duration := 0.57+0.067*(i%7)
		var u := minf(1.0,t/duration)
		var drift := 1.0-exp(-0.74*maxf(0,t-duration))
		var radius := (0.44+0.28*(i%6))*u+drift*0.39
		var height := 0.27*(1.0-u)+4.9*t*maxf(0,duration-t)
		part.position = Vector3(radius*cos(phase),height+0.022*sin(2.4*t+phase),radius*sin(phase))
		part.rotation = Vector3(0.12*cos(t+phase)+TAU*u,phase+0.18*drift,0.08*sin(t+phase)+PI*2*u)
		if old<duration and t>=duration:
			_spawn_burst_particles(part.global_position,Color("#bfebfc"),6,1.6)

func _handle_ramp_fractured() -> void:
	if ramp_state != "intact":
		return
	ramp_state = "damaged"
	if is_instance_valid(ledge_climb) and ledge_climb.has_method("set_ramp_damaged"):
		ledge_climb.call("set_ramp_damaged", true)

	if not is_instance_valid(ramp_breach_visual):
		ramp_breach_visual = Node3D.new()
		ramp_breach_visual.name = "RampFracturedBreachVisual"
		ramp_breach_visual.position = PleamarStruct.cell_to_world(42.0, 27.95, PleamarStruct.B1_RAMP_LIP_Y - 0.22)
		add_child(ramp_breach_visual)

		var scar_mat := BasaltKit.make_basalt_material(Color("#1d242d"), 0.94, 0.0, true, false)
		var rock_m := BasaltKit.create_sculpted_volcanic_rock_mesh(0)
		for i in range(5):
			var mi := MeshInstance3D.new()
			mi.mesh = rock_m
			mi.material_override = scar_mat
			mi.position = Vector3(-1.4 + float(i) * 0.7, -0.15 - 0.08 * float(i % 2), 0.08 * sin(float(i) * 2.0))
			mi.scale = Vector3(0.85, 0.55, 0.80)
			ramp_breach_visual.add_child(mi)

	core.call("spawn_surface", "rubble", PleamarStruct.cell_to_world(42.0, 29.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED), 1.65, 0, {"cover_ac": 2})
	_notify_mesa("¡LA RAMPA B1→B2 SE DERRUMBA PARCIALMENTE! La brecha de salto aumenta (+1,4 m): exige carrerilla/FUE >= 12 o clavar cuerda y pitón ('Anclar').")

func _build_ramp_rope_anchor_visual() -> void:
	if is_instance_valid(ramp_rope_anchor_visual):
		ramp_rope_anchor_visual.visible = true
		return
	ramp_rope_anchor_visual = Node3D.new()
	ramp_rope_anchor_visual.name = "RampAnchoredRopeVisual"
	add_child(ramp_rope_anchor_visual)

	var p_top := PleamarStruct.cell_to_world(42.0, 26.6, PleamarStruct.ELEV_CAVE_MAIN + 0.12)
	var p_bot := PleamarStruct.cell_to_world(42.0, 28.4, PleamarStruct.B1_RAMP_LIP_Y - 0.25)

	# Pitón de hierro clavado en el borde superior de B2
	var piton := MeshInstance3D.new()
	var cyl_p := CylinderMesh.new()
	cyl_p.top_radius = 0.045
	cyl_p.bottom_radius = 0.03
	cyl_p.height = 0.36
	piton.mesh = cyl_p
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color("#3b434c")
	imat.metallic = 0.75
	imat.roughness = 0.45
	piton.material_override = imat
	piton.position = p_top
	ramp_rope_anchor_visual.add_child(piton)

	# Cuerda de cáñamo tensada entre el pitón de B2 y el lomo de la rampa B1
	var rope := MeshInstance3D.new()
	var span := p_bot - p_top
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.032
	rcyl.bottom_radius = 0.032
	rcyl.height = span.length()
	rope.mesh = rcyl
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#b59663")
	rmat.roughness = 0.92
	rope.material_override = rmat
	var up_ax := span.normalized()
	var side_ax := up_ax.cross(Vector3.UP).normalized()
	if side_ax.length_squared() < 0.01:
		side_ax = Vector3.RIGHT
	var fwd_ax := side_ax.cross(up_ax).normalized()
	rope.transform = Transform3D(Basis(side_ax, up_ax, fwd_ax), (p_top + p_bot) * 0.5)
	ramp_rope_anchor_visual.add_child(rope)

func _neutralize_roosting_stirge(stirge_idx: int) -> void:
	if not is_instance_valid(npcs_builder) or not (npcs_builder.get("_stirge_entries") is Array):
		return
	var arr: Array = npcs_builder.get("_stirge_entries")
	if stirge_idx >= 0 and stirge_idx < arr.size():
		var e: Dictionary = arr[stirge_idx]
		var n := e.get("node", null) as Node3D
		if is_instance_valid(n):
			n.visible = false
			n.set_meta("neutralized_by_falling_sac", true)

func _on_faction_attitude_changed(faction_id: String, score: int, tier: String, _reason: String) -> void:
	if faction_id != "myconid_colony" or not is_instance_valid(npcs_builder):
		return
	var sp: Dictionary = npcs_builder.get("spawned_npcs")
	var ring_mats: Dictionary = npcs_builder.get("_ring_mats")
	# Despertar a los 4 micónidos en trance de B4 si la colonia entra en alerta o hostilidad
	if score <= -1:
		for mid in ["NPC_B4_Craterel", "NPC_B4_Pleuro", "NPC_B4_Subrufus", "NPC_B4_Virosa"]:
			if sp.has(mid):
				npcs_builder.call("_switch_pose", sp[mid], "idle")
	# Actualizar color de anillo de facción de todos los micónidos según actitud
	var target_mat_key := "hostile" if tier == "hostile" else ("elemental" if tier == "wary" else "myconid")
	var mat_use: Material = ring_mats.get(target_mat_key, null)
	if mat_use:
		for k in sp:
			if str(k).contains("Sinensa") or str(k).contains("Violet") or str(k).contains("Stirge") or str(k).contains("Octopus") or str(k).contains("Drake") or str(k).contains("Snake"):
				continue
			var entry: Dictionary = sp[k]
			var node := entry.get("node", null) as Node3D
			if is_instance_valid(node):
				var ring := node.get_node_or_null("FactionRing") as MeshInstance3D
				if is_instance_valid(ring):
					ring.material_override = mat_use
					ring.visible = true

func _on_vip_collateral_hit(vip_id: String, damage_type: String, _source_actor: String) -> void:
	if vip_id == "NPC_B5_Sinensa":
		_notify_mesa("¡ALERTA EN B5! El impacto (%s) ha alcanzado a Sinensa inconsciente: ¡toda la Colonia Micónida se vuelve HOSTIL en su defensa!" % damage_type)

func _on_tide_changed(_is_high: bool, water_y: float, _tide_id: String) -> void:
	if is_instance_valid(boat_wreck_visual):
		boat_wreck_visual.position.y = water_y + 0.05
	if is_instance_valid(core):
		for surface in core.get("surfaces").values():
			if surface.kind == "wood_debris" and is_instance_valid(surface.node):
				surface.node.position.y = maxf(surface.ground_y, _get_pleamar_water_y(surface.pos)) + 0.045
				surface.pos = surface.node.position

# ==============================================================================
# ACCIONES CONTEXTUALES DE 1 PALABRA JUNTO A `⚔ ACCIONES` Y RESOLUCIÓN DE COMBATE
# ==============================================================================

func get_contextual_action_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok) or not is_instance_valid(core):
		return {}
	var p := tok.global_position

	# Prioridad 1: Si la rampa B1->B2 está fracturada (`damaged`), ofrecer `Anclar` cuerda al acercarse al borde
	if ramp_state == "damaged":
		var ramp_lip := PleamarStruct.cell_to_world(42.0, 27.6, p.y)
		if Vector2(p.x - ramp_lip.x, p.z - ramp_lip.z).length() <= 3.1 and _party_has_rope():
			return {
				"id": "__anchor_ramp_rope__",
				"verb": "Anclar",
				"detail": "Clavar pitón y cuerda en la rampa fracturada",
			}

	# Prioridad 2: Props tácticos cercanos en la misma cota (`Cortar` seta, `Purificar` foco marchito, `Quemar` compost)
	var near_p: Dictionary = core.call("find_nearest_prop", p, 2.15, true)
	if not near_p.is_empty():
		var pid := str(near_p["id"])
		# No eclipsar interactuables principales de Fase 3 que ya tienen su propio botón (Heartcaps, Colmenilla, Cristal naranja, Nido)
		if pid in ["tac_b6_orange_crystal", "tac_b3_stirge_nest", "b1_approach_rowboat", "b1_to_b2_ramp_lip"] or pid.begins_with("tac_violet_"):
			return {}
		return {
			"id": pid,
			"verb": str(near_p.get("verb", "Usar")),
			"detail": str(near_p.get("title", "")),
		}
	return {}

func execute_contextual_action(action_id: String, actor_tok: Node3D = null) -> bool:
	if action_id == "__anchor_ramp_rope__":
		return anchor_rope_on_damaged_ramp(actor_tok)
	if not is_instance_valid(core) or not bool(core.call("is_prop_active_target", action_id)):
		return false
	var p: Dictionary = core.call("get_prop", action_id)
	var mat := str(p.get("material_tag", ""))
	var actor_id := _infer_actor_id(actor_tok)
	var dtype := "slashing"
	if mat == "fungus_blighted":
		dtype = "radiant" if actor_id == "mia" else ("cold" if actor_id == "mike" else "fire")
	elif mat == "compost_organic":
		dtype = "fire"
	core.call("apply_damage_to_prop", action_id, dtype, 8, actor_id, "contextual")
	return true

func _party_has_rope() -> bool:
	if not is_instance_valid(vtt_ui) or not vtt_ui.get("inventory_bridge"):
		return true
	var ib = vtt_ui.get("inventory_bridge")
	for aid in ["maria", "mia", "mike"]:
		var stock: Dictionary = ib.call("items_for_actor", aid)
		for k in stock:
			if str(k).contains("cuerda") and int(stock[k].get("count", 0)) > 0:
				return true
	return true

static func _infer_actor_id(tok: Node3D) -> String:
	if not is_instance_valid(tok):
		return "mia"
	if tok.has_meta("combat_id"):
		return str(tok.get_meta("combat_id"))
	var nm := str(tok.name)
	if nm.contains("Rogue"):
		return "maria"
	if nm.contains("Wizard"):
		return "mike"
	return "mia"

## Busca un PNJ/criatura de Pleamar cerca de `world_pos` o `screen_pos` para permitir `Empujar` (`shove`) o ataques ambientales.
func find_pleamar_npc_at_point(world_pos: Vector3, max_dist: float = 1.65) -> Node3D:
	if not is_instance_valid(npcs_builder) or not (npcs_builder.get("spawned_npcs") is Dictionary):
		return null
	var sp: Dictionary = npcs_builder.get("spawned_npcs")
	var best_n: Node3D = null
	var best_d := max_dist
	for k in sp:
		var entry: Dictionary = sp[k]
		var n := entry.get("node", null) as Node3D
		if not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		if absf(n.global_position.y - world_pos.y) > 2.4:
			continue
		var d := Vector2(n.global_position.x - world_pos.x, n.global_position.z - world_pos.z).length()
		if d < best_d:
			best_d = d
			best_n = n
	return best_n

# ==============================================================================
# FÍSICAS AMBIENTALES, DEFORMACIONES B1 (850e3aa4) Y ARENA VOLCÁNICA B6 (806712a6)
# ==============================================================================

func _connect_octopus_battle_deformations() -> void:
	if not is_instance_valid(npcs_builder):
		return
	var act = npcs_builder.get("octopus_action")
	if is_instance_valid(act) and act.has_signal("strike_contact"):
		if not act.is_connected("strike_contact", Callable(self, "_on_octopus_strike_contact")):
			act.connect("strike_contact", Callable(self, "_on_octopus_strike_contact"))

func _on_octopus_strike_contact(side_dir: int) -> void:
	# El impacto dirigido ya generó la deformación en _hit_boat o _hit_ramp.
	var act = npcs_builder.get("octopus_action")
	if is_instance_valid(act) and act.contact_target.is_finite(): return
	var octo_p := _get_octopus_world_pos()
	var impact_p := octo_p + Vector3(float(side_dir) * 2.1, 0.0, -0.8 if side_dir < 0 else 0.8)
	_spawn_b1_impact_deformation(impact_p, "water_slam")

## Genera deformaciones persistentes en B1 (cráteres de basalto, rocas partidas, lluvia de guijarros, géiseres y SFX · 850e3aa4)
func _spawn_b1_impact_deformation(world_pos: Vector3, kind: String = "basalt") -> void:
	b1_deformation_count += 1
	var ground_y := _query_pleamar_floor_y(world_pos, world_pos.y)
	var water_y := _get_pleamar_water_y(world_pos)
	var on_land := ground_y >= water_y - 0.10
	var base_p := Vector3(world_pos.x, ground_y + 0.04 if on_land else water_y + 0.04, world_pos.z)

	var host := Node3D.new()
	host.name = "B1BattleDeformation_%d" % b1_deformation_count
	host.position = base_p
	battle_deformations_root.add_child(host)

	# 1. Cráter / grieta oscura de impacto + fragmentos angulosos de basalto (o astillas del bote)
	if (on_land and kind!="timber") or kind == "basalt":
		var crater := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.15
		cm.bottom_radius = 1.45
		cm.height = 0.07
		cm.radial_segments = 9
		crater.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.08, 0.12, 0.15)
		cmat.roughness = 0.92
		crater.material_override = cmat
		host.add_child(crater)

		var rock_m := BasaltKit.create_sculpted_volcanic_rock_mesh(b1_deformation_count % 3)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color("#4d5d6b") if kind != "timber" else Color("#785838")
		rmat.roughness = 0.84
		for k in range(6):
			var a := float(k) / 6.0 * TAU + float(b1_deformation_count) * 0.7
			var rad := 0.55 + float(k % 3) * 0.34
			var chunk := MeshInstance3D.new()
			chunk.mesh = rock_m
			chunk.material_override = rmat
			chunk.position = Vector3(cos(a) * rad, 0.08, sin(a) * rad)
			chunk.scale = Vector3(0.32, 0.22, 0.30) * (0.85 + float(k % 2) * 0.45)
			chunk.rotation = Vector3(0.3 * sin(a), a, 0.25 * cos(a))
			host.add_child(chunk)

	# 2. Géiser de espuma / esquirlas de piedra + lluvia de guijarros del techo de B1
	if kind=="timber":
		for flank in [-1.0,1.0]:
			_spawn_burst_particles(base_p+Vector3(-0.4*flank,0.14,0.74*flank),Color("#c5f6ff"),24,3.8)
		_spawn_burst_particles(base_p+Vector3.UP*0.41,Color("#af7941"),12,4.4)
	else:
		_spawn_burst_particles(base_p + Vector3(0.0, 0.25, 0.0), Color(0.62, 0.95, 1.0) if kind == "water_slam" else Color(0.46, 0.58, 0.66), 34, 4.8)
		_spawn_burst_particles(base_p + Vector3(0.0, 5.2, 0.0), Color(0.34, 0.42, 0.48), 16, 1.6)
	_pulse_camera_shake(0.28 if kind == "basalt" else 0.18)
	_play_procedural_battle_sfx("timber_crack" if kind == "timber" else ("rock_shatter" if kind == "basalt" else "water_slam"))

## Registra elementos físicos e interactivos exclusivos de la gran arena volcánica B6 (806712a6)
func _register_b6_volcanic_battlefield_props() -> void:
	if not is_instance_valid(core):
		return
	var b6_host := _room_art_host("b6")
	var rock_m := BasaltKit.create_sculpted_volcanic_rock_mesh(1)
	var rock_mat := BasaltKit.make_basalt_material(Color("#4c4544"), 0.86, 0.0, false, false)

	# 1. Dos columnas volcánicas fracturadas e inestables en B6 (arraigadas al suelo con grieta incandescente -> cero rocas flotantes AAA-01)
	var stal_defs := [
		{"id": "tac_b6_stalactite_1", "c": 9.8,  "r": 13.0, "title": "Aguja Volcánica Inestable (B6 Oeste)", "tilt": 0.16},
		{"id": "tac_b6_stalactite_2", "c": 13.2, "r": 14.6, "title": "Aguja Volcánica Inestable (B6 Este)", "tilt": -0.15},
	]
	var crack_mat := StandardMaterial3D.new()
	crack_mat.albedo_color = Color(0.22, 0.08, 0.03)
	crack_mat.emission_enabled = true
	crack_mat.emission = Color(1.0, 0.38, 0.08)
	crack_mat.emission_energy_multiplier = 1.85
	crack_mat.roughness = 0.65
	for sd in stal_defs:
		var fy := PleamarStruct.get_floor_height_at_cell(roundi(float(sd["c"])), roundi(float(sd["r"])))
		var wp := PleamarStruct.cell_to_world(float(sd["c"]), float(sd["r"]), fy)
		var sroot := Node3D.new()
		sroot.name = "Prop_" + str(sd["id"])
		sroot.position = wp
		b6_host.add_child(sroot)

		var base_rock := MeshInstance3D.new()
		base_rock.name = "GroundedVolcanicBase"
		base_rock.mesh = rock_m
		base_rock.material_override = rock_mat
		base_rock.position = Vector3(0.0, -0.06, 0.0)
		base_rock.scale = Vector3(0.95, 1.45, 0.90)
		sroot.add_child(base_rock)

		var fault_seam := MeshInstance3D.new()
		fault_seam.name = "GlowingFaultSeam"
		var seam_m := CylinderMesh.new()
		seam_m.top_radius = 0.34
		seam_m.bottom_radius = 0.42
		seam_m.height = 0.14
		seam_m.radial_segments = 10
		fault_seam.mesh = seam_m
		fault_seam.material_override = crack_mat
		fault_seam.position = Vector3(0.0, 0.72, 0.0)
		sroot.add_child(fault_seam)

		var top_crag := MeshInstance3D.new()
		top_crag.name = "UnstableLeaningCrag"
		top_crag.mesh = rock_m
		top_crag.material_override = rock_mat
		top_crag.position = Vector3(float(sd["tilt"]) * 0.45, 0.76, 0.0)
		top_crag.rotation.z = float(sd["tilt"])
		top_crag.scale = Vector3(0.76, 1.55, 0.72)
		sroot.add_child(top_crag)

		core.call("register_prop", {
			"id": str(sd["id"]),
			"title": str(sd["title"]),
			"room_id": "b6",
			"material_tag": "hanging_hazard",
			"max_hp": 6,
			"hp": 6,
			"ac": 11,
			"pos": wp + Vector3(0.0, 1.25, 0.0),
			"radius": 1.25,
			"aim_height": 0.35,
			"visual_node": sroot,
			"verb": "Derribar",
		})

	# 2. Tres respiraderos/grietas sulfúricas reactivas en el suelo de B6 (fuego = erupción y brasas; frío = sella con vapor!)
	var vent_defs := [
		{"id": "tac_b6_vent_1", "c": 8.6,  "r": 14.8, "title": "Grieta Sulfúrica Incandescente (Oeste)"},
		{"id": "tac_b6_vent_2", "c": 12.2, "r": 12.6, "title": "Grieta Sulfúrica Incandescente (Centro)"},
		{"id": "tac_b6_vent_3", "c": 13.8, "r": 16.0, "title": "Grieta Sulfúrica Incandescente (Sur)"},
	]
	for vd in vent_defs:
		var fy2 := PleamarStruct.get_floor_height_at_cell(roundi(float(vd["c"])), roundi(float(vd["r"])))
		var vwp := PleamarStruct.cell_to_world(float(vd["c"]), float(vd["r"]), fy2)
		core.call("register_prop", {
			"id": str(vd["id"]),
			"title": str(vd["title"]),
			"room_id": "b6",
			"material_tag": "compost_organic",
			"max_hp": 10,
			"hp": 10,
			"ac": 10,
			"pos": vwp,
			"radius": 1.35,
			"aim_height": 0.25,
			"verb": "Detonar",
		})

func _collapse_b6_stalactite(prop_id: String) -> void:
	var p: Dictionary = core.call("get_prop", prop_id)
	if p.is_empty():
		return
	var pos: Vector3 = p["pos"]
	var ground_y := _query_pleamar_floor_y(pos, PleamarStruct.ELEV_CAVE_MAIN)
	var hit_p := Vector3(pos.x, ground_y + 0.05, pos.z)
	core.call("spawn_surface", "rubble", hit_p, 1.95, 0, {"cover_ac": 2, "difficult": true})
	_spawn_b1_impact_deformation(hit_p, "basalt")
	_spawn_burst_particles(hit_p + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.54, 0.14), 28, 4.4)
	_notify_mesa("💥 ¡DERRUMBE EN B6! La estalactita volcánica se desploma (2d6 contundente · Salv. DES CD 13) dejando escombros y cobertura +2 CA.")
	trigger_b6_battle_escalation(maxi(b6_battle_stage, 1))

func _react_b6_sulfur_vent(prop_id: String, new_state: String) -> void:
	var p: Dictionary = core.call("get_prop", prop_id)
	if p.is_empty():
		return
	var vpos: Vector3 = p["pos"]
	if new_state == "frozen":
		core.call("spawn_surface", "steam", vpos, 2.2, 2, {})
		_spawn_burst_particles(vpos + Vector3(0.0, 0.4, 0.0), Color(0.76, 0.94, 1.0), 26, 3.2)
		_play_procedural_battle_sfx("steam_hiss")
		_notify_mesa("❄️ El frío sella temporalmente la grieta sulfúrica en B6 levantando una densa nube de vapor.")
	else:
		core.call("spawn_surface", "fire", vpos, 2.4, 3, {"damage": "1d6 fuego"})
		_spawn_burst_particles(vpos + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.44, 0.08), 38, 5.2)
		_pulse_camera_shake(0.32)
		_play_procedural_battle_sfx("volcanic_blast")
		_notify_mesa("🔥 ¡ERUPCIÓN SULFÚRICA EN B6! La grieta estalla en llamas y fractura el basalto circundante.")
		trigger_b6_battle_escalation(maxi(b6_battle_stage, 1))

func _spawn_b6_crystal_shatter_burst(pos: Vector3, col: Color) -> void:
	_spawn_burst_particles(pos + Vector3(0.0, 0.8, 0.0), col, 36, 4.6)
	core.call("spawn_surface", "blight_spores", Vector3(pos.x, PleamarStruct.ELEV_CAVE_MAIN + 0.04, pos.z), 2.35, 3, {"save_dc": 13})
	_play_procedural_battle_sfx("crystal_shatter")
	_pulse_camera_shake(0.24)
	_notify_mesa("💎 ¡CRISTAL MORADO FRACTURADO! Estalla una nube tóxica violeta sobre el suelo de B6.")

## Transformación progresiva del campo de batalla B6 durante el combate contra Dracos de humo y Serpiente de fuego (806712a6)
func trigger_b6_battle_escalation(stage: int) -> void:
	var target_stage := clampi(stage, 0, 2)
	if target_stage <= b6_battle_stage:
		return
	b6_battle_stage = target_stage
	var b6_center := PleamarStruct.cell_to_world(11.4, 14.0, PleamarStruct.ELEV_CAVE_MAIN + 0.04)
	if b6_battle_stage >= 1:
		# Fase 1: Grietas de brasas, rocas volcánicas sueltas proyectadas por el suelo y llamaradas
		for spot in [Vector2(10.2, 13.4), Vector2(12.8, 15.2)]:
			var sp := PleamarStruct.cell_to_world(spot.x, spot.y, PleamarStruct.ELEV_CAVE_MAIN + 0.04)
			core.call("spawn_surface", "embers", sp, 1.85, 4, {"damage": "1d4 fuego"})
			_spawn_b1_impact_deformation(sp, "basalt")
		_play_procedural_battle_sfx("volcanic_blast")
		_pulse_camera_shake(0.30)
	if b6_battle_stage >= 2:
		# Fase 2: Arena transformada tras romper el cristal naranja (esquirlas de obsidiana y brasas calcinadas)
		_spawn_burst_particles(b6_center + Vector3(-5.0, 1.5, 1.2), Color(1.0, 0.56, 0.14), 48, 6.2)
		_play_procedural_battle_sfx("crystal_shatter")
		_pulse_camera_shake(0.38)

func _spawn_burst_particles(world_pos: Vector3, col: Color, amount: int, speed_max: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.position = world_pos
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = 0.85
	p.direction = Vector3.UP
	p.spread = 68.0
	p.gravity = Vector3(0.0, -9.2, 0.0)
	p.initial_velocity_min = speed_max * 0.35
	p.initial_velocity_max = speed_max
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.25
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new()
	sm.radius = 0.065
	sm.height = 0.13
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	sm.material = mat
	p.mesh = sm
	battle_deformations_root.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)

func _pulse_camera_shake(strength: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(main_ctrl):
		return
	var cam := main_ctrl.get("camera") as Camera3D
	if not is_instance_valid(cam):
		return
	var tw := create_tween()
	var orig_h := cam.h_offset
	var orig_v := cam.v_offset
	for step in range(4):
		var decay := 1.0 - float(step) / 4.0
		var sgn := 1.0 if step % 2 == 0 else -1.0
		tw.tween_property(cam, "h_offset", orig_h + sgn * strength * 0.35 * decay, 0.045)
		tw.parallel().tween_property(cam, "v_offset", orig_v - sgn * strength * 0.25 * decay, 0.045)
	tw.tween_property(cam, "h_offset", orig_h, 0.05)
	tw.parallel().tween_property(cam, "v_offset", orig_v, 0.05)

func _play_procedural_battle_sfx(kind: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_battle_sfx_player):
		_battle_sfx_player = AudioStreamPlayer.new()
		_battle_sfx_player.name = "PleamarBattleProceduralSfx"
		_battle_sfx_player.volume_db = -8.0
		if AudioServer.get_bus_index("SFX") >= 0:
			_battle_sfx_player.bus = "SFX"
		add_child(_battle_sfx_player)
	var sr := 22050
	var dur := 0.65 if kind in ["volcanic_blast", "rock_shatter"] else 0.48
	var n := int(float(sr) * dur)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = abs(kind.hash()) + b1_deformation_count
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var env := exp(-t * (4.5 if kind != "volcanic_blast" else 3.2))
		var wn := r.randf_range(-1.0, 1.0)
		lp = lerpf(lp, wn, 0.12 if kind in ["volcanic_blast", "rock_shatter"] else 0.30)
		var s := 0.0
		match kind:
			"rock_shatter":
				s = (lp * 0.72 + sin(TAU * (85.0 - t * 40.0) * t) * 0.45 + wn * 0.22 * exp(-t * 14.0)) * env
			"timber_crack":
				s = (wn * 0.65 * exp(-t * 18.0) + sin(TAU * 240.0 * t) * 0.35 * exp(-t * 12.0) + lp * 0.35) * env
			"crystal_shatter":
				s = (sin(TAU * 1820.0 * t) * 0.25 + sin(TAU * 2740.0 * t) * 0.22 + wn * 0.45 * exp(-t * 9.0)) * env
			"steam_hiss":
				s = (wn * 0.48 - lp * 0.24) * sin(PI * clampf(t / dur, 0.0, 1.0))
			"volcanic_blast":
				s = (lp * 0.85 + sin(TAU * (62.0 - t * 28.0) * t) * 0.55) * env
			_:
				s = (lp * 0.68 + wn * 0.32 * exp(-t * 6.0)) * env
		var iv := int(clampf(s, -0.95, 0.95) * 32767.0)
		pcm[i * 2] = iv & 0xFF
		pcm[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = pcm
	_battle_sfx_player.stream = wav
	_battle_sfx_player.play()

func _process(delta: float) -> void:
	_animate_boat(delta)
	if DisplayServer.get_name() == "headless":
		return
	# Física ambiental viva: goteo en B1 + llamaradas periódicas en las grietas sulfúricas de B6 (850e3aa4 & 806712a6)
	_b1_ambient_drip_timer += delta
	if _b1_ambient_drip_timer >= 3.4:
		_b1_ambient_drip_timer = 0.0
		var drip_p := PleamarStruct.cell_to_world(34.5 + sin(float(Time.get_ticks_msec()) * 0.001) * 3.0, 32.6, _get_pleamar_water_y(Vector3.ZERO) + 0.08)
		_spawn_burst_particles(drip_p, Color(0.55, 0.92, 0.98), 8, 1.4)
	_b6_vent_flare_timer += delta
	if _b6_vent_flare_timer >= 4.2 and not (is_instance_valid(poison_controller) and bool(poison_controller.get("vent_opened"))):
		_b6_vent_flare_timer = 0.0
		var vspots := [Vector2(8.6, 14.8), Vector2(12.2, 12.6), Vector2(13.8, 16.0)]
		var pick: Vector2 = vspots[int(Time.get_ticks_msec() / 1000) % vspots.size()]
		var vp := PleamarStruct.cell_to_world(pick.x, pick.y, PleamarStruct.ELEV_CAVE_MAIN + 0.14)
		_spawn_burst_particles(vp, Color(1.0, 0.48, 0.10), 14, 2.6)
