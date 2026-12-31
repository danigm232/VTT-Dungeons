class_name PleamarDmPhase4Controller
extends Node3D

## FASE 4 · Tokens/Spawns escalables (Nivel 1 / Nivel 2), Auras DM y Pulido Técnico
## para Las Cuevas de Pleamar (Capítulo 2 · Los Dragones de la Isla de las Tempestades):
## - Sustituye el listado genérico de encuentros del panel lateral DM por el reparto canónico B1–B6.
## - Escalado dinámico DM Nivel 1 (grupo inicial) <-> Nivel 2 (amenaza completa) ajustando PG,
##   notas tácticas y criaturas de refuerzo activas (2 vs 3 Hongos violetas; 4 vs 6 Estirges).
## - Auras / overlays opcionales privados del DM (ocultos por defecto y en Jugador/Proyector):
##   * Esporas de la comprensión (telepatía · radio 9,0 m / 30 pies).
##   * Esporas de auxilio (alerta comunitaria micónida · 72 m desde el herido).
##   * Aura de Gas sulfúrico (B6 + filtración oeste B4; se apaga al abrir el respiradero B6).
##   * Marcadores 3D de spawn por zona (B1–B6).
## - Auditoría ligera de navegación (WalkableGrid) y presupuesto de luces/partículas por sala.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

signal encounter_tier_changed(tier: int)
signal dm_aura_changed(aura_id: String, enabled: bool)

var main_ctrl: Node3D = null
var npcs_builder: Node3D = null
var poison_controller: Node = null
var tactical_grid: Node3D = null
var vtt_ui: Node = null
var hide_ui: bool = false

## Nivel de escalado activo: 1 (Nivel 1) | 2 (Nivel 2, canon completo)
var encounter_tier: int = 2

var aura_rapport_enabled: bool = false
var aura_distress_enabled: bool = false
var aura_sulfur_enabled: bool = false
var spawn_markers_enabled: bool = false

var _revealed_rooms: Array[String] = []
var _auras_root: Node3D = null
var _rapport_group: Node3D = null
var _distress_group: Node3D = null
var _sulfur_group: Node3D = null
var _markers_group: Node3D = null

var _mat_rapport: ShaderMaterial = null
var _mat_distress: ShaderMaterial = null
var _mat_sulfur: ShaderMaterial = null
var _mat_marker_hostile: StandardMaterial3D = null
var _mat_marker_ally: StandardMaterial3D = null

func setup(
	scene_ctrl: Node3D,
	npcs: Node3D,
	poison_ctrl: Node,
	grid_node: Node3D,
	ui_node: Node,
	ui_hidden: bool = false
) -> void:
	main_ctrl = scene_ctrl
	npcs_builder = npcs
	poison_controller = poison_ctrl
	tactical_grid = grid_node
	vtt_ui = ui_node
	hide_ui = ui_hidden

	_build_aura_materials()
	_build_dm_auras_and_markers()

	if is_instance_valid(vtt_ui) and vtt_ui.has_signal("role_changed"):
		var cb_role := Callable(self, "_on_role_changed")
		if not vtt_ui.is_connected("role_changed", cb_role):
			vtt_ui.connect("role_changed", cb_role)
	if is_instance_valid(poison_controller) and poison_controller.has_signal("poison_state_changed"):
		var cb_p := Callable(self, "_on_poison_state_changed")
		if not poison_controller.is_connected("poison_state_changed", cb_p):
			poison_controller.connect("poison_state_changed", cb_p)

	set_encounter_tier(2, true)
	_sync_overlay_visibility()

func _is_dm_view() -> bool:
	return is_instance_valid(vtt_ui) and str(vtt_ui.get("current_role")) == "dm" and not hide_ui

func _on_role_changed(_new_role: String) -> void:
	_sync_overlay_visibility()

func _on_poison_state_changed(_poisoned: Array[String], _vent_open: bool) -> void:
	_sync_overlay_visibility()

func apply_revealed_rooms(revealed: Array[String]) -> void:
	_revealed_rooms = revealed.duplicate()
	_sync_overlay_visibility()

## Configura el escalado canónico Nivel 1 / Nivel 2 y sincroniza el panel lateral DM de amenazas.
func set_encounter_tier(tier: int, silent: bool = false) -> void:
	encounter_tier = clampi(tier, 1, 2)
	_apply_tier_to_spawned_npcs()
	_sync_pleamar_enemies_into_vtt_ui()
	encounter_tier_changed.emit(encounter_tier)
	if not silent and is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		if encounter_tier == 1:
			vtt_ui.call("notify_mesa", "Escalado DM: NIVEL 1 (2 Hongos violetas, 4 Estirges, PG ajustados para grupo de nivel 1).")
		else:
			vtt_ui.call("notify_mesa", "Escalado DM: NIVEL 2 (reparto canónico completo: 3 Hongos violetas, 6 Estirges, 2 Dracos y Serpiente de fuego).")

func _apply_tier_to_spawned_npcs() -> void:
	if not is_instance_valid(npcs_builder):
		return
	var spawned: Dictionary = npcs_builder.get("spawned_npcs") if npcs_builder.get("spawned_npcs") is Dictionary else {}
	# En Nivel 1 reservamos 1 Hongo violeta y 2 Estirges para equilibrar la letalidad sin romper el canon
	var tier2_only_nodes := ["NPC_B2_VioletFungus_3", "NPC_B3_Stirge_5", "NPC_B3_Stirge_6"]
	for node_key in tier2_only_nodes:
		if not spawned.has(node_key):
			continue
		var entry: Dictionary = spawned[node_key]
		var n := entry.get("node") as Node3D
		if is_instance_valid(n):
			n.visible = (encounter_tier >= 2)
			n.set_meta("tier_active", encounter_tier >= 2)

func _build_pleamar_encounter_roster() -> Array[Dictionary]:
	var is_l1 := (encounter_tier == 1)
	return [
		{
			"id": "pleamar_b1_octopus",
			"name": "Pulpo siervo espora (Grande)",
			"zone": "B1 · Canal de Pleamar",
			"ac": 11,
			"hp": 52,
			"hp_max": 52,
			"revealed": false,
			"node_name": "NPC_B1_SporeOctopus",
			"note": "Tentáculos +5 · 4,5 m · 1d8 + 3 contundente · Sin agarre. Nadar 15 m, tierra 1,5 m. Visión ciega 9 m. Percepción pasiva 8. Respira en el agua y aguanta 1 h fuera." + (" Se suman dos estirges." if not is_l1 else ""),
		},
		{
			"id": "pleamar_b2_violet_fungi",
			"name": "Hongos violetas (%d activos)" % (2 if is_l1 else 3),
			"zone": "B2 · Granja de Hongos",
			"ac": 5,
			"hp": 14 if is_l1 else 18,
			"hp_max": 14 if is_l1 else 18,
			"revealed": false,
			"node_name": "NPC_B2_VioletFungus_1",
			"note": "Nivel %d · Camuflados como flora hasta proximidad 2,2 m o señal DM." % encounter_tier,
		},
		{
			"id": "pleamar_b3_stirges",
			"name": "Enjambre de Estirges (%d activas)" % (4 if is_l1 else 6),
			"zone": "B3 · Despensa (Nido SW)",
			"ac": 14,
			"hp": 2,
			"hp_max": 2,
			"revealed": false,
			"node_name": "NPC_B3_Stirge_1",
			"note": "Nivel %d · Ocultas en pared/viseras SW; atacan a 1,5 m del nido." % encounter_tier,
		},
		{
			"id": "pleamar_b4_myconids",
			"name": "Círculo Micónido (6 Adultos)",
			"zone": "B4 · Cámara Circular",
			"ac": 12,
			"hp": 22,
			"hp_max": 22,
			"revealed": true,
			"node_name": "NPC_B4_Agric",
			"note": "Aliados · Agric y Omphalo vigían; 4 adultos en unión.",
		},
		{
			"id": "pleamar_b5_sinensa",
			"name": "Sinensa (Líder micónido · Postrado)",
			"zone": "B5 · Santuario Rubí",
			"ac": 13,
			"hp": 36 if is_l1 else 45,
			"hp_max": 36 if is_l1 else 45,
			"revealed": true,
			"node_name": "NPC_B5_Sinensa",
			"note": "Aliado enfermo por la plaga · Atendido por Auranta y Enoc con esporas de Colmenilla Rubí.",
		},
		{
			"id": "pleamar_b6_fume_drakes",
			"name": "Dracos de humo (2)",
			"zone": "B6 · Cueva del Cristal",
			"ac": 12,
			"hp": 16 if is_l1 else 22,
			"hp_max": 16 if is_l1 else 22,
			"revealed": false,
			"node_name": "NPC_B6_FumeDrake_1",
			"note": "Nivel %d · Acechan entre vapores sulfúricos; explotan en humo al morir." % encounter_tier,
		},
		{
			"id": "pleamar_b6_fire_snake",
			"name": "Serpiente de fuego (Ooteca)",
			"zone": "B6 · Grieta Oeste",
			"ac": 14,
			"hp": 16 if is_l1 else 22,
			"hp_max": 16 if is_l1 else 22,
			"revealed": false,
			"node_name": "NPC_B6_FireSnake",
			"note": "Nivel %d · Eclosiona del huevo de obsidiana al romper el Cristal Naranja." % encounter_tier,
		},
	]

func _sync_pleamar_enemies_into_vtt_ui() -> void:
	if not is_instance_valid(vtt_ui):
		return
	var roster := _build_pleamar_encounter_roster()
	var prev_hp_by_id: Dictionary = {}
	if vtt_ui.get("enemies") is Array:
		for old_e in vtt_ui.enemies:
			if old_e is Dictionary and str(old_e.get("id", "")).begins_with("pleamar_"):
				if old_e.id == "pleamar_b1_octopus" and old_e.hp == old_e.hp_max:
					continue
				prev_hp_by_id[str(old_e["id"])] = int(old_e.get("hp", -1))
	for e in roster:
		var eid := str(e["id"])
		if prev_hp_by_id.has(eid) and int(prev_hp_by_id[eid]) >= 0:
			e["hp"] = mini(int(prev_hp_by_id[eid]), int(e["hp_max"]))
		if eid == "pleamar_b1_octopus" and vtt_ui.combat_controller:
			var sheet: Dictionary = vtt_ui.combat_controller.rules.actors.get(eid,{})
			if not sheet.is_empty():
				sheet.hp = e.hp_max if sheet.hp == sheet.hp_max else mini(sheet.hp,e.hp_max)
				sheet.hp_max = e.hp_max
				e.hp = sheet.hp
	vtt_ui.set("enemies", roster)

	var tmap = vtt_ui.get("tokens_by_node")
	if tmap is Dictionary and is_instance_valid(npcs_builder):
		var spawned: Dictionary = npcs_builder.get("spawned_npcs") if npcs_builder.get("spawned_npcs") is Dictionary else {}
		for e in roster:
			var nname := str(e.get("node_name", ""))
			if spawned.has(nname) and is_instance_valid(spawned[nname].get("node")):
				var npc_node: Node3D = spawned[nname]["node"]
				if not npc_node.has_meta("appearance_portrait"):
					var sp := npc_node.find_child("*", true, false)
					var tex: Texture2D = null
					for child in npc_node.find_children("*", "Sprite3D", true, false):
						var s3 := child as Sprite3D
						if s3 and s3.texture != null:
							tex = s3.texture
							break
					if tex != null:
						npc_node.set_meta("appearance_portrait", tex)
				tmap[nname] = npc_node

	var cur_sel := str(vtt_ui.get("selected_enemy_id"))
	var found := false
	for e in roster:
		if str(e["id"]) == cur_sel:
			found = true
			break
	if not found and not roster.is_empty():
		vtt_ui.set("selected_enemy_id", str(roster[0]["id"]))

	if vtt_ui.has_method("refresh_all"):
		vtt_ui.call("refresh_all")

func set_aura_enabled(aura_id: String, enabled: bool) -> void:
	match aura_id:
		"rapport":
			aura_rapport_enabled = enabled
		"distress":
			aura_distress_enabled = enabled
		"sulfur":
			aura_sulfur_enabled = enabled
		"markers":
			spawn_markers_enabled = enabled
		_:
			return
	_sync_overlay_visibility()
	dm_aura_changed.emit(aura_id, enabled)

func get_aura_enabled(aura_id: String) -> bool:
	match aura_id:
		"rapport": return aura_rapport_enabled
		"distress": return aura_distress_enabled
		"sulfur": return aura_sulfur_enabled
		"markers": return spawn_markers_enabled
		_: return false

func _sync_overlay_visibility() -> void:
	var dm_ok := _is_dm_view()
	var vent_open := is_instance_valid(poison_controller) and bool(poison_controller.get("vent_opened"))
	if is_instance_valid(_auras_root):
		_auras_root.visible = dm_ok
	if is_instance_valid(_rapport_group):
		_rapport_group.visible = dm_ok and aura_rapport_enabled
	if is_instance_valid(_distress_group):
		_distress_group.visible = dm_ok and aura_distress_enabled
	if is_instance_valid(_sulfur_group):
		_sulfur_group.visible = dm_ok and aura_sulfur_enabled and (not vent_open)
	if is_instance_valid(_markers_group):
		_markers_group.visible = dm_ok and spawn_markers_enabled

# ==============================================================================
# CONSTRUCCIÓN DE AURAS TÁCTICAS DM Y MARCADORES DE SPAWN (BAJO COSTE MX350)
# ==============================================================================

func _build_aura_materials() -> void:
	_mat_rapport = _make_aura_ring_shader(Color(0.24, 0.88, 0.96), Color(0.56, 0.34, 0.96), 0.24, 1.8)
	_mat_distress = _make_aura_ring_shader(Color(0.98, 0.68, 0.20), Color(0.22, 0.92, 0.56), 0.22, 2.8)
	_mat_sulfur = _make_aura_ring_shader(Color(0.76, 0.84, 0.18), Color(0.94, 0.42, 0.10), 0.30, 1.4)

	_mat_marker_hostile = StandardMaterial3D.new()
	_mat_marker_hostile.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_marker_hostile.albedo_color = Color(0.96, 0.30, 0.22, 0.92)
	_mat_marker_hostile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_marker_ally = StandardMaterial3D.new()
	_mat_marker_ally.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_marker_ally.albedo_color = Color(0.24, 0.90, 0.72, 0.92)
	_mat_marker_ally.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _make_aura_ring_shader(col_a: Color, col_b: Color, fill_alpha: float, pulse_speed: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 col_inner : source_color = vec3(0.24, 0.88, 0.96);
uniform vec3 col_outer : source_color = vec3(0.56, 0.34, 0.96);
uniform float fill_opacity = 0.22;
uniform float speed = 1.8;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float inside = 1.0 - smoothstep(0.94, 1.0, r);
	float border = smoothstep(0.86, 0.93, r) * inside;
	float wave = smoothstep(0.78, 0.96, sin(r * 16.0 - TIME * speed) * 0.5 + 0.5) * 0.16 * inside;
	float alpha = (fill_opacity * (0.35 + 0.65 * r) * inside) + border * 0.68 + wave;
	ALBEDO = mix(col_inner, col_outer, smoothstep(0.2, 0.95, r));
	ALPHA = clamp(alpha, 0.0, 0.78);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("col_inner", Vector3(col_a.r, col_a.g, col_a.b))
	sm.set_shader_parameter("col_outer", Vector3(col_b.r, col_b.g, col_b.b))
	sm.set_shader_parameter("fill_opacity", fill_alpha)
	sm.set_shader_parameter("speed", pulse_speed)
	return sm

func _add_aura_disc(parent: Node3D, node_name: String, world_pos: Vector3, radius_m: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius_m * 2.0, radius_m * 2.0)
	mi.mesh = pm
	mi.material_override = mat
	mi.position = world_pos + Vector3(0.0, 0.085, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _process(_delta: float) -> void:
	if not is_instance_valid(main_ctrl) or not _is_dm_view() or not (aura_rapport_enabled or aura_distress_enabled): return
	var colony = main_ctrl.get("colony")
	if not is_instance_valid(colony): return
	if aura_distress_enabled:
		var ring := _distress_group.get_node("Distress") as MeshInstance3D
		ring.visible=not colony.last_alarm.is_empty()
		ring.global_position=colony.last_origin+Vector3.UP*0.085
	if aura_rapport_enabled:
		for disc in _rapport_group.get_children():
			var key := str(disc.name)
			var node: Node3D=colony.members.get(key,{}).get("node")
			if not node: node=main_ctrl.get_node_or_null(NodePath(key))
			disc.visible=is_instance_valid(node) and node.is_visible_in_tree() and (colony.members.has(key) or colony.links.has(key))
			if disc.visible: disc.global_position=node.global_position+Vector3.UP*0.085

func _build_dm_auras_and_markers() -> void:
	_auras_root = Node3D.new()
	_auras_root.name = "PleamarDmAurasAndSpawnsRoot"
	_auras_root.visible = false
	add_child(_auras_root)

	# 1. Esporas de la comprensión (telepatía · radio canónico 30 pies = 9,0 m)
	_rapport_group = Node3D.new()
	_rapport_group.name = "DmAura_EsporasComprension"
	_rapport_group.visible = false
	_auras_root.add_child(_rapport_group)
	for key in npcs_builder.spawned_npcs:
		var e: Dictionary=npcs_builder.spawned_npcs[key]
		var radius: float={"sw-myconid-adult":6.0,"sw-myconid-sprout":3.0,"sw-sinensa":9.0}.get(e.char_id,0.0)
		if radius>0:
			_add_aura_disc(_rapport_group,key,e.node.global_position,radius,_mat_rapport)
	for hero in main_ctrl.party:
		_add_aura_disc(_rapport_group,hero.name,hero.global_position,9.0,_mat_rapport)
	_distress_group = Node3D.new()
	_distress_group.name = "DmAura_EsporasAuxilio"
	_distress_group.visible = false
	_auras_root.add_child(_distress_group)
	_add_aura_disc(_distress_group,"Distress",Vector3.ZERO,72.0,_mat_distress).hide()

	# 3. Aura de Gas sulfúrico (zona tóxica densa en B6 + filtración oeste hacia B4)
	_sulfur_group = Node3D.new()
	_sulfur_group.name = "DmAura_GasSulfurico"
	_sulfur_group.visible = false
	_auras_root.add_child(_sulfur_group)
	_add_aura_disc(_sulfur_group, "SulfurAura_B6_Core", PleamarStruct.cell_to_world(11.4, 14.0, PleamarStruct.ELEV_CAVE_MAIN), 10.5, _mat_sulfur)
	_add_aura_disc(_sulfur_group, "SulfurAura_B4_TunnelSeep", PleamarStruct.cell_to_world(20.6, 10.4, PleamarStruct.ELEV_CAVE_MAIN), 5.2, _mat_sulfur)

	# 4. Marcadores 3D de spawn para el DM (B1–B6)
	_markers_group = Node3D.new()
	_markers_group.name = "DmSpawnMarkers_B1_B6"
	_markers_group.visible = false
	_auras_root.add_child(_markers_group)

	var pin_mesh := PrismMesh.new()
	pin_mesh.size = Vector3(0.55, 0.72, 0.55)
	var marker_defs: Array[Dictionary] = [
		{"id": "SpawnPin_B1_Octopus",     "c": 37.4, "r": 32.1, "y": PleamarStruct.ELEV_TIDE_LOW + 2.4, "hostile": true},
		{"id": "SpawnPin_B2_Myconids",    "c": 44.8, "r": 23.0, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.4, "hostile": false},
		{"id": "SpawnPin_B2_VioletFungi", "c": 40.6, "r": 20.6, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.4, "hostile": true},
		{"id": "SpawnPin_B3_Stirges",     "c": 24.4, "r": 26.2, "y": PleamarStruct.ELEV_CAVE_MAIN + 3.0, "hostile": true},
		{"id": "SpawnPin_B4_Circle",      "c": 29.2, "r": 11.8, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.5, "hostile": false},
		{"id": "SpawnPin_B5_Sinensa",     "c": 38.4, "r": 4.3,  "y": PleamarStruct.ELEV_B5_SANCTUARY + 2.6, "hostile": false},
		{"id": "SpawnPin_B6_FumeDrakes",  "c": 11.2, "r": 13.8, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.5, "hostile": true},
		{"id": "SpawnPin_B6_FireSnake",   "c": 6.4,  "r": 15.2, "y": PleamarStruct.ELEV_B6_WEST_VENT + 2.3, "hostile": true},
	]
	for md in marker_defs:
		var m := MeshInstance3D.new()
		m.name = str(md["id"])
		m.mesh = pin_mesh
		m.material_override = _mat_marker_hostile if bool(md["hostile"]) else _mat_marker_ally
		m.position = PleamarStruct.cell_to_world(float(md["c"]), float(md["r"]), float(md["y"]))
		m.rotation.x = PI
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_markers_group.add_child(m)

## Auditoría técnica en vivo de navegación (WalkableGrid) y presupuesto de luces/partículas por sala.
func audit_navigation_and_budget() -> Dictionary:
	var walkable_count := 0
	if is_instance_valid(tactical_grid) and tactical_grid.get("verified_cells") is Array:
		walkable_count = (tactical_grid.get("verified_cells") as Array).size()
	var active_lights := 0
	var active_particles := 0
	if is_instance_valid(main_ctrl):
		for l in main_ctrl.find_children("*", "Light3D", true, false):
			if (l as Light3D).is_visible_in_tree():
				active_lights += 1
		for p in main_ctrl.find_children("*", "GPUParticles3D", true, false):
			var gp := p as GPUParticles3D
			if gp.is_visible_in_tree() and gp.process_mode != Node.PROCESS_MODE_DISABLED:
				active_particles += 1
	return {
		"walkable_cells": walkable_count,
		"active_lights": active_lights,
		"active_particles": active_particles,
		"encounter_tier": encounter_tier,
	}
