class_name PleamarInteractablesController
extends Node3D

## FASE 3 · Interactividad estilo D&D / Baldur's Gate 3 para Las Cuevas de Pleamar:
## - Tooltips flotantes de inspección al pasar el ratón (hover) y aviso contextual por proximidad [E].
## - Panel de interacción de mesa presencial con soporte para d20 físico (0 = tirada automática) y modificadores reales.
## - B1: Agua interactiva con profundidad dinámica según marea + trigger oculto de emboscada del Pulpo siervo espora.
## - B2: 3 Hongos con sombrero de corazón recolectables (Naturaleza/Supervivencia CD 12 -> botín para pociones),
##       hongos marchitos inspeccionables (pista de la plaga) y 3 Hongos violetas camuflados con revelación a combate.
## - B3: Nido de estirges inspeccionable (Naturaleza CD 15), destructible/quemable y trigger de proximidad (1,5 m -> 6 estirges).
## - B5: Colmenilla Rubí tamaño barril inspeccionable y cosechable (con estado visual de "cosechado").
## - B6: Cristales morados inspeccionables (gas tóxico) y Puzzle del Cristal Naranja destructible (1 golpe fuerte):
##       1) Disipa todo el humo/gas sulfúrico de las cuevas (fin del debuff de veneno),
##       2) Entra haz volumétrico potente de luz solar brillante por la grieta oeste (+ zona táctica de luz solar),
##       3) Cae el huevo de obsidiana llameante -> eclosiona la Serpiente de fuego y deja 25 fragmentos de obsidiana.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const BasaltKit = preload("res://scripts/pleamar/pleamar_basalt_kit.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

signal interactable_state_changed(interact_id: String, new_state: String)
signal loot_collected(item_id: String, label: String, qty: int)
signal ambush_triggered(ambush_id: String, room_id: String)
signal b6_crystal_shattered()

const INTERACT_RANGE_M: float = 3.6
const STIRGE_PROXIMITY_M: float = 1.5
const VIOLET_AMBUSH_RANGE_M: float = 2.2
const OCTOPUS_AMBUSH_RANGE_M: float = 3.8

var camera: Camera3D = null
var cave_builder: Node3D = null
var phase2_art: Node3D = null
var npcs_builder: Node3D = null
var tide_controller: Node = null
var poison_controller: Node = null
var vtt_ui: Node = null
var party: Array[Node3D] = []
var active_token: Node3D = null
var hide_ui: bool = false

## Registro completo de interactuables { id -> Dictionary }
var interactables: Dictionary = {}
## Botín acumulado en Las Cuevas de Pleamar { item_id -> { "label": String, "qty": int } }
var party_loot: Dictionary = {}

var octopus_ambush_triggered: bool = false
var violet_fungi_revealed: Array[bool] = [false, false, false]
var stirge_nest_destroyed: bool = false
var ruby_morel_harvested: bool = false
var orange_crystal_shattered: bool = false
var obsidian_loot_collected: bool = false

var _revealed_rooms: Array[String] = []
var _hovered_id: String = ""
var _nearest_id: String = ""
var _open_dialog_id: String = ""
var _rng := RandomNumberGenerator.new()

# Nodos 3D dinámicos creados por Fase 3
var _rings_root: Node3D = null
var _vfx_root: Node3D = null
var _ring_mesh: TorusMesh = null
var _ring_mats: Dictionary = {}

var _b3_fire_vfx: Node3D = null
var _b6_sunlight_group: Node3D = null
var _b6_egg_shell_node: Node3D = null
var _b6_obsidian_loot_node: Node3D = null
var _b6_shatter_burst: GPUParticles3D = null
var _b6_sun_light: SpotLight3D = null

# UI BG3-style (Tooltip flotante + Prompt [E] + Botín + Modal de Interacción)
var _ui_layer: CanvasLayer = null
var _tooltip_panel: PanelContainer = null
var _tooltip_title: Label = null
var _tooltip_sub: Label = null
var _tooltip_hint: Label = null

var _prompt_panel: PanelContainer = null
var _prompt_btn: Button = null

var _loot_panel: PanelContainer = null
var _loot_lbl: Label = null

var _dialog_panel: PanelContainer = null
var _dlg_title: Label = null
var _dlg_badge: Label = null
var _dlg_body: Label = null
var _dlg_roll_row: HBoxContainer = null
var _dlg_roll_lbl: Label = null
var _dlg_d20_spin: SpinBox = null
var _dlg_result_lbl: Label = null
var _dlg_actions_box: HBoxContainer = null

func setup(
	cam: Camera3D,
	c_builder: Node3D,
	p2_art: Node3D,
	npcs: Node3D,
	tide_ctrl: Node,
	poison_ctrl: Node,
	ui_node: Node,
	party_tokens: Array[Node3D],
	active_tok: Node3D,
	ui_hidden: bool = false
) -> void:
	camera = cam
	cave_builder = c_builder
	phase2_art = p2_art
	npcs_builder = npcs
	tide_controller = tide_ctrl
	poison_controller = poison_ctrl
	vtt_ui = ui_node
	party = party_tokens
	active_token = active_tok
	hide_ui = ui_hidden
	_rng.randomize()

	_init_shared_visuals()
	_register_all_interactables()
	_build_b6_sunlight_and_egg_rig()
	_build_ui()

	# Estado inicial canónico de Fase 3: Pulpo sumergido en emboscada y Hongos violetas camuflados
	if is_instance_valid(npcs_builder):
		if npcs_builder.has_method("set_octopus_ambushed"):
			npcs_builder.call("set_octopus_ambushed", false)
		for vi in range(3):
			if npcs_builder.has_method("set_violet_fungus_revealed"):
				npcs_builder.call("set_violet_fungus_revealed", vi, false)
	apply_revealed_rooms(_revealed_rooms)

func set_active_token(tok: Node3D) -> void:
	active_token = tok

func apply_revealed_rooms(revealed: Array[String]) -> void:
	_revealed_rooms = revealed.duplicate()
	for iid in interactables:
		var it: Dictionary = interactables[iid]
		var rid := str(it.get("room_id", "b1"))
		var ring := it.get("ring") as Node3D
		if is_instance_valid(ring):
			var room_vis := (rid == "b1") or _revealed_rooms.has(rid)
			var is_secret := bool(it.get("secret_hidden", false))
			var is_active := bool(it.get("visible_in_world", true))
			ring.visible = room_vis and is_active and (not is_secret)
	if is_instance_valid(_b6_sunlight_group):
		_b6_sunlight_group.visible = orange_crystal_shattered and _revealed_rooms.has("b6")
	if is_instance_valid(_b6_egg_shell_node):
		_b6_egg_shell_node.visible = orange_crystal_shattered and _revealed_rooms.has("b6")
	if is_instance_valid(_b6_obsidian_loot_node):
		_b6_obsidian_loot_node.visible = orange_crystal_shattered and (not obsidian_loot_collected) and _revealed_rooms.has("b6")
	if is_instance_valid(_b3_fire_vfx):
		_b3_fire_vfx.visible = stirge_nest_destroyed and _revealed_rooms.has("b3")

func _init_shared_visuals() -> void:
	_rings_root = Node3D.new()
	_rings_root.name = "PleamarInteractableRings"
	add_child(_rings_root)

	_vfx_root = Node3D.new()
	_vfx_root.name = "PleamarPhase3DynamicVfx"
	add_child(_vfx_root)

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.93
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 22
	_ring_mesh.ring_segments = 6

	# Anillos sutiles y pictóricos que solo se iluminan al acercarse el grupo o al pulsar Alt (VA-01 / VA-12)
	var mat_defs := {
		"water": Color(0.28, 0.84, 0.94, 0.22),
		"harvest": Color(0.96, 0.44, 0.48, 0.28),
		"inspect": Color(0.90, 0.80, 0.44, 0.24),
		"danger": Color(0.94, 0.34, 0.24, 0.28),
		"puzzle": Color(0.98, 0.58, 0.18, 0.32),
		"loot": Color(0.96, 0.84, 0.36, 0.34),
		"done": Color(0.45, 0.52, 0.54, 0.10),
	}
	for k in mat_defs:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = mat_defs[k]
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_ring_mats[k] = m

func _register_item(def: Dictionary) -> void:
	var iid := str(def["id"])
	var pos: Vector3 = def["pos"]
	var rad := float(def.get("ring_radius", 0.75))
	var mat_key := str(def.get("ring_style", "inspect"))

	var ring := MeshInstance3D.new()
	ring.name = "InteractRing_" + iid
	ring.mesh = _ring_mesh
	ring.material_override = _ring_mats.get(mat_key, _ring_mats["inspect"])
	ring.position = pos + Vector3(0.0, 0.055, 0.0)
	ring.scale = Vector3(rad, 0.09, rad)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rings_root.add_child(ring)

	def["ring"] = ring
	def["base_radius"] = rad
	def["inspected"] = false
	def["state"] = str(def.get("state", "ready"))
	def["visible_in_world"] = bool(def.get("visible_in_world", true))
	interactables[iid] = def

func _find_prop(node_name: String) -> Node3D:
	if is_instance_valid(phase2_art):
		var n := phase2_art.find_child(node_name, true, false) as Node3D
		if n:
			return n
	if get_parent():
		return get_parent().find_child(node_name, true, false) as Node3D
	return null

func _register_all_interactables() -> void:
	interactables.clear()

	# --- B1: AGUA INTERACTIVA (PROFUNDIDAD DINÁMICA SEGÚN MAREA) ---
	_register_item({
		"id": "b1_water_channel",
		"room_id": "b1",
		"category": "Entorno · Marea",
		"title": "Canal Marino de B1",
		"subtitle": "Agua bioluminiscente sensible a la marea",
		"pos": PleamarStruct.cell_to_world(34.8, 33.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED),
		"pick_radius": 2.4,
		"ring_radius": 1.15,
		"ring_style": "water",
		"check_skill": "percepcion",
		"check_dc": 12,
	})

	# --- B2: 3 HONGOS CON SOMBRERO DE CORAZÓN (RECOLECTABLES · NATURALEZA/SUPERVIVENCIA CD 12) ---
	var heart_coords := [
		Vector3(42.4, 21.6, PleamarStruct.ELEV_CAVE_MAIN),
		Vector3(48.2, 25.4, PleamarStruct.ELEV_CAVE_MAIN),
		Vector3(42.8, 14.8, PleamarStruct.ELEV_B2_UPPER),
	]
	for i in range(3):
		var pname := "Prop_B2_Heartcap_%d" % (i + 1)
		var pnode := _find_prop(pname)
		var wp := pnode.global_position if pnode else PleamarStruct.cell_to_world(heart_coords[i].x, heart_coords[i].y, heart_coords[i].z)
		_register_item({
			"id": "b2_heartcap_%d" % (i + 1),
			"room_id": "b2",
			"category": "Recolección · Alquimia",
			"title": "Hongo con Sombrero de Corazón #%d" % (i + 1),
			"subtitle": "Seta rojiza apreciada para pociones curativas",
			"pos": wp,
			"target_node": pnode,
			"pick_radius": 1.25,
			"ring_radius": 0.68,
			"ring_style": "harvest",
			"check_skill": "naturaleza",
			"check_dc": 12,
		})

	# --- B2: HONGOS MARCHITOS CON MANCHAS NEGRAS (PISTA CANÓNICA DE LA PLAGA) ---
	var blight_spots := [
		{"id": "b2_withered_blight_1", "c": 41.2, "r": 25.0, "y": PleamarStruct.ELEV_CAVE_MAIN, "lbl": "Mancha de Hongos Marchitos (Sur B2)"},
		{"id": "b2_withered_blight_2", "c": 43.2, "r": 17.2, "y": PleamarStruct.ELEV_B2_UPPER, "lbl": "Hongos Marchitos (Terraza Norte B2)"},
	]
	for bs in blight_spots:
		_register_item({
			"id": str(bs["id"]),
			"room_id": "b2",
			"category": "Pista · Investigación",
			"title": str(bs["lbl"]),
			"subtitle": "Sombreros ennegrecidos y marchitos por la plaga",
			"pos": PleamarStruct.cell_to_world(float(bs["c"]), float(bs["r"]), float(bs["y"])),
			"pick_radius": 1.35,
			"ring_radius": 0.72,
			"ring_style": "inspect",
			"check_skill": "naturaleza",
			"check_dc": 11,
		})

	# --- B2: 3 HONGOS VIOLETAS CAMUFLADOS (REVELACIÓN A COMBATE POR PROXIMIDAD / INTERACCIÓN / DM) ---
	var vf_coords := [
		Vector3(40.6, 20.6, PleamarStruct.ELEV_CAVE_MAIN),
		Vector3(47.8, 21.4, PleamarStruct.ELEV_CAVE_MAIN),
		Vector3(47.6, 14.2, PleamarStruct.ELEV_B2_UPPER),
	]
	for vi in range(3):
		var vnode := _find_prop("Prop_B2_VioletFungus_%d" % (vi + 1))
		var vwp := vnode.global_position if vnode else PleamarStruct.cell_to_world(vf_coords[vi].x, vf_coords[vi].y, vf_coords[vi].z)
		_register_item({
			"id": "b2_violet_fungus_%d" % (vi + 1),
			"room_id": "b2",
			"category": "Flora Cavernosa",
			"title": "Hongo Violáceo Denso #%d" % (vi + 1),
			"subtitle": "Parece una seta violácea común entre el bosque",
			"pos": vwp,
			"target_node": vnode,
			"violet_index": vi,
			"pick_radius": 1.30,
			"ring_radius": 0.72,
			"ring_style": "danger",
			"secret_hidden": true,
			"check_skill": "naturaleza",
			"check_dc": 13,
		})

	# --- B3: NIDO DE ESTIRGES (MURO NORTE JUNTO AL PASO B3->B4 · NATURALEZA CD 15 + QUEMABLE + PROXIMIDAD 1,5 M) ---
	var nest_node := _find_prop("Prop_B3_StirgeNest")
	var nest_wp := nest_node.global_position if nest_node else PleamarStruct.cell_to_world(25.15, 20.15, PleamarStruct.ELEV_CAVE_MAIN)
	_register_item({
		"id": "b3_stirge_nest",
		"room_id": "b3",
		"category": "Peligro · Destructible",
		"title": "Nido de Estirges (Muro Norte)",
		"subtitle": "Masa bulbosa y viscosa bajo las cornisas junto al paso a B4",
		"pos": nest_wp + Vector3(0.45, 0.0, 0.95),
		"target_node": nest_node,
		"pick_radius": 1.95,
		"ring_radius": 1.25,
		"ring_style": "danger",
		"check_skill": "naturaleza",
		"check_dc": 15,
	})

	# --- B5: COLMENILLA RUBÍ (TAMAÑO BARRIL · RECOLECTABLE CON ESTADO VISUAL COSECHADO) ---
	var ruby_node := _find_prop("Prop_B5_RubyMorel")
	var ruby_wp := ruby_node.global_position if ruby_node else PleamarStruct.cell_to_world(40.7, 4.6, PleamarStruct.ELEV_B5_SANCTUARY)
	_register_item({
		"id": "b5_ruby_morel",
		"room_id": "b5",
		"category": "Reliquia Fúngica · Recolección",
		"title": "Colmenilla Rubí Gigante",
		"subtitle": "Hongo carmesí del tamaño de un barril con esporas curativas",
		"pos": ruby_wp,
		"target_node": ruby_node,
		"pick_radius": 1.50,
		"ring_radius": 0.92,
		"ring_style": "harvest",
		"check_skill": "naturaleza",
		"check_dc": 12,
	})

	# --- B6: CRISTALES MORADOS (INSPECCIONABLES -> EMANAN GAS TÓXICO) ---
	var purp_node := _find_prop("Prop_B6_PurpleCrystals")
	var purp_wp := purp_node.global_position if purp_node else PleamarStruct.cell_to_world(15.0, 9.0, PleamarStruct.ELEV_CAVE_MAIN + 0.35)
	_register_item({
		"id": "b6_purple_crystals",
		"room_id": "b6",
		"category": "Peligro · Investigación",
		"title": "Cúmulo de Cristales Morados",
		"subtitle": "Exhalan vapores sulfúricos y conectan con un rastro de hollín",
		"pos": Vector3(purp_wp.x, PleamarStruct.ELEV_CAVE_MAIN, purp_wp.z + 1.15),
		"target_node": purp_node,
		"pick_radius": 2.15,
		"ring_radius": 1.35,
		"ring_style": "inspect",
		"check_skill": "arcanos",
		"check_dc": 12,
	})

	# --- B6: GRAN CRISTAL NARANJA / OOTECA (PUZZLE DESTRUCTIBLE · 1 GOLPE FUERTE) ---
	var org_node := _find_prop("Prop_B6_OrangeCrystal")
	var org_wp := org_node.global_position if org_node else PleamarStruct.cell_to_world(4.85, 15.2, PleamarStruct.ELEV_B6_WEST_VENT)
	_register_item({
		"id": "b6_orange_crystal",
		"room_id": "b6",
		"category": "Puzzle · Destructible",
		"title": "Gran Cristal Naranja (Grieta Oeste)",
		"subtitle": "Tapona la grieta oeste y palpita con calor volcánico",
		"pos": Vector3(org_wp.x + 1.15, PleamarStruct.ELEV_B6_WEST_VENT, org_wp.z),
		"target_node": org_node,
		"pick_radius": 2.25,
		"ring_radius": 1.40,
		"ring_style": "puzzle",
		"check_skill": "fuerza",
		"check_dc": 10,
	})

	# --- B6: BOTÍN DE 25 FRAGMENTOS DE OBSIDIANA (VISIBLE SOLO TRAS ROMPER EL CRISTAL NARANJA) ---
	var loot_wp := PleamarStruct.cell_to_world(6.8, 15.6, PleamarStruct.ELEV_B6_WEST_VENT)
	_register_item({
		"id": "b6_obsidian_loot",
		"room_id": "b6",
		"category": "Tesoro · Botín",
		"title": "25 Fragmentos de Obsidiana",
		"subtitle": "Restos cristalinos del huevo llameante (10 po cada uno)",
		"pos": loot_wp,
		"pick_radius": 1.45,
		"ring_radius": 0.78,
		"ring_style": "loot",
		"visible_in_world": false,
		"state": "locked",
	})

# ==============================================================================
# RIG 3D DE EVENTOS DINÁMICOS DE B6 (HAZ DE LUZ SOLAR + HUEVO DE OBSIDIANA + BOTÍN)
# ==============================================================================

func _build_b6_sunlight_and_egg_rig() -> void:
	var cleft_pos := PleamarStruct.cell_to_world(4.85, 15.2, PleamarStruct.ELEV_B6_WEST_VENT)

	# 1. Haz potente de LUZ SOLAR BRILLANTE refractada por la grieta oeste (oculto hasta romper el cristal naranja)
	_b6_sunlight_group = Node3D.new()
	_b6_sunlight_group.name = "B6SunlightRefractionGroup"
	_b6_sunlight_group.visible = false
	_vfx_root.add_child(_b6_sunlight_group)

	# SpotLight3D solar real bañando toda B6 desde la grieta oeste
	_b6_sun_light = SpotLight3D.new()
	_b6_sun_light.name = "B6_SunlightBeamLight"
	_b6_sun_light.position = cleft_pos + Vector3(-0.35, 3.35, -0.15)
	_b6_sun_light.look_at_from_position(_b6_sun_light.position, PleamarStruct.cell_to_world(12.2, 14.5, PleamarStruct.ELEV_CAVE_MAIN), Vector3.UP)
	_b6_sun_light.light_color = Color(1.0, 0.94, 0.76)
	_b6_sun_light.light_energy = 12.5
	_b6_sun_light.spot_range = 28.0
	_b6_sun_light.spot_angle = 38.0
	_b6_sun_light.spot_attenuation = 0.75
	_b6_sun_light.shadow_enabled = true
	_b6_sun_light.shadow_bias = 0.05
	_b6_sunlight_group.add_child(_b6_sun_light)

	# Luz de rebote solar cálida en el suelo central de B6
	var bounce := OmniLight3D.new()
	bounce.name = "B6_SunlightFloorBounce"
	bounce.position = PleamarStruct.cell_to_world(9.6, 14.8, PleamarStruct.ELEV_CAVE_MAIN + 1.8)
	bounce.omni_range = 16.0
	bounce.light_energy = 2.45
	bounce.light_color = Color(1.0, 0.92, 0.72)
	bounce.shadow_enabled = false
	_b6_sunlight_group.add_child(bounce)

	# Cono volumétrico aditivo de rayos solares atravesando la grieta
	var shaft := MeshInstance3D.new()
	shaft.name = "B6SunlightVolumetricShaft"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.05
	cyl.bottom_radius = 3.65
	cyl.height = 13.8
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false
	shaft.mesh = cyl
	shaft.material_override = _make_sunbeam_shader_material()
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam_start := cleft_pos + Vector3(-0.2, 3.25, -0.1)
	var beam_end := PleamarStruct.cell_to_world(11.6, 14.6, PleamarStruct.ELEV_CAVE_MAIN + 0.1)
	var beam_dir := (beam_end - beam_start).normalized()
	var up_ax := -beam_dir
	var side_ax := up_ax.cross(Vector3.UP).normalized()
	if side_ax.length_squared() < 0.01:
		side_ax = Vector3.FORWARD
	var fwd_ax := side_ax.cross(up_ax).normalized()
	shaft.transform = Transform3D(Basis(side_ax, up_ax, fwd_ax), (beam_start + beam_end) * 0.5)
	_b6_sunlight_group.add_child(shaft)

	# Zona táctica visible de LUZ SOLAR BRILLANTE marcada sobre el suelo de B6
	var zone_mi := MeshInstance3D.new()
	zone_mi.name = "B6_SunlightZoneOverlay"
	var pm := PlaneMesh.new()
	pm.size = Vector2(12.2, 8.6)
	zone_mi.mesh = pm
	zone_mi.material_override = _make_sunlight_zone_material()
	zone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone_mi.position = PleamarStruct.cell_to_world(9.6, 14.8, PleamarStruct.ELEV_CAVE_MAIN + 0.075)
	zone_mi.rotation.y = deg_to_rad(-8.0)
	_b6_sunlight_group.add_child(zone_mi)

	# Motas doradas suaves y circulares flotando dentro del haz de luz solar (cero cuadrados!)
	var soft_orb_tex := _make_soft_particle_orb_tex()
	var motes := GPUParticles3D.new()
	motes.name = "B6SunlightDustMotes"
	motes.position = PleamarStruct.cell_to_world(8.6, 14.9, PleamarStruct.ELEV_CAVE_MAIN + 2.2)
	motes.amount = 36
	motes.lifetime = 5.0
	motes.preprocess = 1.5
	var pm_p := ParticleProcessMaterial.new()
	pm_p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm_p.emission_box_extents = Vector3(4.8, 2.0, 2.4)
	pm_p.gravity = Vector3(0.06, -0.04, 0.02)
	pm_p.initial_velocity_min = 0.03
	pm_p.initial_velocity_max = 0.12
	pm_p.scale_min = 0.06
	pm_p.scale_max = 0.15
	motes.process_material = pm_p
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	var m_mat := StandardMaterial3D.new()
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m_mat.albedo_texture = soft_orb_tex
	m_mat.albedo_color = Color(1.0, 0.92, 0.62, 0.82)
	m_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = m_mat
	motes.draw_pass_1 = qm
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_b6_sunlight_group.add_child(motes)

	# 2. Huevo de obsidiana llameante partido en el suelo (aparece al romperse el cristal naranja)
	_b6_egg_shell_node = Node3D.new()
	_b6_egg_shell_node.name = "Prop_B6_ObsidianEggShell"
	_b6_egg_shell_node.position = PleamarStruct.cell_to_world(6.0, 15.2, PleamarStruct.ELEV_B6_WEST_VENT)
	_b6_egg_shell_node.visible = false
	_vfx_root.add_child(_b6_egg_shell_node)

	var egg_mat := StandardMaterial3D.new()
	egg_mat.albedo_color = Color(0.08, 0.07, 0.10)
	egg_mat.roughness = 0.14
	egg_mat.metallic = 0.35
	egg_mat.emission_enabled = true
	egg_mat.emission = Color(1.0, 0.36, 0.05)
	egg_mat.emission_energy_multiplier = 1.45
	var rock_m := BasaltKit.create_sculpted_volcanic_rock_mesh(0)
	var egg_xf: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, 0.4).rotated(Vector3.RIGHT, 0.35).scaled(Vector3(0.75, 0.48, 0.62)), Vector3(-0.22, 0.04, -0.10)),
		Transform3D(Basis(Vector3.UP, 2.8).rotated(Vector3.FORWARD, -0.42).scaled(Vector3(0.68, 0.42, 0.56)), Vector3(0.26, 0.02, 0.18)),
	]
	BasaltKit.spawn_hex_multimesh(_b6_egg_shell_node, "MM_B6_ObsidianEggHalves", rock_m, egg_mat, egg_xf, [Color.WHITE, Color.WHITE], false)

	# 3. 25 fragmentos de obsidiana relucientes recolectables (loot)
	_b6_obsidian_loot_node = Node3D.new()
	_b6_obsidian_loot_node.name = "Prop_B6_ObsidianFragments"
	_b6_obsidian_loot_node.position = PleamarStruct.cell_to_world(6.8, 15.6, PleamarStruct.ELEV_B6_WEST_VENT)
	_b6_obsidian_loot_node.visible = false
	_vfx_root.add_child(_b6_obsidian_loot_node)

	var shard_mat := StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.06, 0.05, 0.09)
	shard_mat.roughness = 0.08
	shard_mat.metallic = 0.62
	shard_mat.emission_enabled = true
	shard_mat.emission = Color(1.0, 0.54, 0.14)
	shard_mat.emission_energy_multiplier = 0.95
	var shard_m := BasaltKit.create_hex_column_mesh(0.11, 0.34, 0.10, true)
	var s_xf: Array[Transform3D] = []
	var s_col: Array[Color] = []
	for k in range(25):
		var a := float(k) * 2.39996
		var r := sqrt(float(k) / 25.0) * 1.15
		var b := Basis(Vector3.UP, a).rotated(Vector3.RIGHT, 0.72 + float(k % 4) * 0.22).scaled(Vector3(0.85, 0.75 + float(k % 3) * 0.28, 0.85))
		s_xf.append(Transform3D(b, Vector3(cos(a) * r, 0.04, sin(a) * r)))
		s_col.append(Color(0.92, 0.88, 1.0))
	BasaltKit.spawn_hex_multimesh(_b6_obsidian_loot_node, "MM_B6_25ObsidianShards", shard_m, shard_mat, s_xf, s_col, false)

	# 4. Estallido de chispas incandescentes circulares al romperse el cristal
	_b6_shatter_burst = GPUParticles3D.new()
	_b6_shatter_burst.name = "B6CrystalShatterBurst"
	_b6_shatter_burst.position = cleft_pos + Vector3(0.6, 1.4, 0.0)
	_b6_shatter_burst.amount = 36
	_b6_shatter_burst.one_shot = true
	_b6_shatter_burst.explosiveness = 0.92
	_b6_shatter_burst.lifetime = 1.4
	_b6_shatter_burst.emitting = false
	var bp := ParticleProcessMaterial.new()
	bp.direction = Vector3(1.0, 0.45, 0.0)
	bp.spread = 46.0
	bp.initial_velocity_min = 2.6
	bp.initial_velocity_max = 6.2
	bp.gravity = Vector3(0.0, -7.5, 0.0)
	bp.scale_min = 0.10
	bp.scale_max = 0.24
	_b6_shatter_burst.process_material = bp
	var bq := QuadMesh.new()
	bq.size = Vector2(0.32, 0.32)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bm.albedo_texture = soft_orb_tex
	bm.albedo_color = Color(1.0, 0.56, 0.12, 0.92)
	bm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bq.material = bm
	_b6_shatter_burst.draw_pass_1 = bq
	_vfx_root.add_child(_b6_shatter_burst)

func _make_soft_particle_orb_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.92, 0.80, 0.50, 0.62),
		Color(0.22, 0.14, 0.05, 0.14),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.94, 0.5)
	gt.width = 64
	gt.height = 64
	return gt

func _make_sunbeam_shader_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.75);
	float fade_top = smoothstep(0.0, 0.20, UV.y);
	float fade_bot = 1.0 - smoothstep(0.38, 0.95, UV.y);
	float rays = 0.72 + 0.28 * sin(UV.x * 37.699 + TIME * 0.45) * cos(UV.y * 8.0 - TIME * 0.3);
	float alpha = fresnel * fade_top * fade_bot * rays * 0.26;
	ALBEDO = vec3(1.0, 0.90, 0.58) * alpha;
	ALPHA = clamp(alpha, 0.0, 0.40);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

func _make_sunlight_zone_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge_mask = 1.0 - smoothstep(0.82, 0.96, r);
	float core = (1.0 - smoothstep(0.10, 0.84, r)) * 0.24;
	float ring = smoothstep(0.70, 0.78, r) * (1.0 - smoothstep(0.80, 0.88, r)) * (0.48 + 0.16 * sin(TIME * 2.2));
	float a = clamp((core + ring * 0.45) * edge_mask, 0.0, 0.52);
	ALBEDO = mix(vec3(1.0, 0.93, 0.66), vec3(1.0, 0.80, 0.34), smoothstep(0.45, 0.84, r)) * a;
	ALPHA = a;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

# ==============================================================================
# ACCIONES CANÓNICAS DE FASE 3 (DISPARABLES POR JUGADORES, PROXIMIDAD O DM)
# ==============================================================================

func get_b1_water_readout_es() -> String:
	var high := is_instance_valid(tide_controller) and bool(tide_controller.get("is_high_tide"))
	var depth := float(tide_controller.call("get_b1_center_depth_meters")) if is_instance_valid(tide_controller) else (7.5 if high else 4.5)
	var subm := float(tide_controller.call("get_walkway_submersion_meters")) if is_instance_valid(tide_controller) else (2.45 if high else 0.0)
	if high:
		return "PLEAMAR · Profundidad central %.1f m · Pasarelas sumergidas bajo %.2f m de agua (acceso solo nadando o en bote)." % [depth, subm]
	return "BAJAMAR · Profundidad central %.1f m · Pasarelas laterales de 1,5 m secas (%.1f m inmersión)." % [depth, subm]

## B1: Emboscada oculta del Pulpo siervo espora
func trigger_b1_octopus_ambush(force: bool = false, submerged: bool = false) -> bool:
	if octopus_ambush_triggered and not force:
		return false
	octopus_ambush_triggered = true
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("set_octopus_ambushed"):
		npcs_builder.call("set_octopus_ambushed", true, submerged)
	_notify("¡Algo se agita bajo el agua del canal!" if submerged else "¡EMBOSCADA EN B1! Un Pulpo siervo espora (Grande) emerge entre los remolinos de esporas del canal.")
	ambush_triggered.emit("b1_octopus_ambush", "b1")
	interactable_state_changed.emit("b1_octopus_ambush", "triggered")
	return true

## B2: Recolección de Hongos con sombrero de corazón (Naturaleza / Supervivencia CD 12)
func _resolved_pose(pose: String) -> void:
	if not is_instance_valid(active_token) or not active_token is PlayerToken: return
	if not is_instance_valid(npcs_builder) or not npcs_builder.has_method("party_action_clip"): return
	if is_instance_valid(vtt_ui):
		var prefs = vtt_ui.get("preferences")
		if prefs and prefs.values.get("reducedMotion",false): return
	var clip: String = npcs_builder.call("party_action_clip",active_token,pose)
	if not clip.is_empty(): active_token.play_action_animation(clip,1.0)

func attempt_harvest_heartcap(interact_id: String, manual_d20: int = 0) -> Dictionary:
	if not interactables.has(interact_id):
		return {"ok": false, "reason": "unknown"}
	var it: Dictionary = interactables[interact_id]
	if str(it["state"]) != "ready":
		return {"ok": false, "already_done": true, "state": str(it["state"])}

	var roll := _resolve_skill_check("naturaleza", 12, manual_d20, "supervivencia")
	var pnode := it.get("target_node") as Node3D
	if bool(roll["passed"]):
		it["state"] = "harvested"
		it["subtitle"] = "Cosechado · Ingrediente para poción recolectado"
		if is_instance_valid(pnode):
			pnode.scale = Vector3(0.42, 0.28, 0.42)
		_set_ring_style(interact_id, "done")
		_add_loot("heartcap_mushroom", "Hongo sombrero de corazón (pociones)", 1)
		_notify("%s cosecha un Hongo con sombrero de corazón (%s %d+%d=%d vs CD 12) -> ingrediente para poción." % [
			roll["actor_name"], roll["skill_label"], roll["d20"], roll["mod"], roll["total"]
		])
	else:
		it["state"] = "spoiled"
		it["subtitle"] = "Estropeado al intentar cortarlo"
		if is_instance_valid(pnode):
			pnode.scale = Vector3(0.32, 0.16, 0.32)
		_set_ring_style(interact_id, "done")
		_notify("%s falla la recolección (%s %d+%d=%d < CD 12): el sombrero de corazón se deshace en esporas." % [
			roll["actor_name"], roll["skill_label"], roll["d20"], roll["mod"], roll["total"]
		])
	_resolved_pose("gather" if roll["passed"] else "sample")
	interactable_state_changed.emit(interact_id, str(it["state"]))
	return roll

## B2: Inspección de Hongos marchitos con manchas negras (pista canónica de la plaga)
func inspect_withered_mushrooms(interact_id: String, manual_d20: int = 0) -> Dictionary:
	if not interactables.has(interact_id):
		return {"ok": false}
	var it: Dictionary = interactables[interact_id]
	var roll := _resolve_skill_check("naturaleza", 11, manual_d20, "medicina")
	it["inspected"] = true
	it["state"] = "inspected"
	_set_ring_style(interact_id, "done")
	var msg := ""
	if bool(roll["passed"]):
		msg = "Pista de la plaga (%s %d+%d=%d vs CD 11): las manchas negras y violáceas no son podredumbre natural; son quemaduras tóxicas por gases sulfúricos procedentes de las cámaras del oeste (B6)." % [
			roll["skill_label"], roll["d20"], roll["mod"], roll["total"]
		]
	else:
		msg = "Inspección (%d+%d=%d): los hongos están cubiertos de manchas negras aceitosas y desprenden un leve hedor sulfúrico." % [roll["d20"], roll["mod"], roll["total"]]
	roll["clue"] = msg
	_notify(msg)
	_resolved_pose("study")
	interactable_state_changed.emit(interact_id, "inspected")
	return roll

## B2: Revelar uno o los 3 Hongos violetas camuflados -> tentáculos y combate
func reveal_violet_fungus(violet_idx: int, reveal_all: bool = false) -> bool:
	var any_new := false
	var indices: Array[int] = []
	if reveal_all:
		indices.assign([0, 1, 2])
	else:
		indices.append(clampi(violet_idx, 0, 2))
	for idx in indices:
		if violet_fungi_revealed[idx]:
			continue
		violet_fungi_revealed[idx] = true
		any_new = true
		var iid := "b2_violet_fungus_%d" % (idx + 1)
		if interactables.has(iid):
			var it: Dictionary = interactables[iid]
			it["state"] = "hostile"
			it["secret_hidden"] = false
			it["category"] = "Combate · Criatura"
			it["title"] = "Hongo Violeta #%d (¡Hostil!)" % (idx + 1)
			it["subtitle"] = "Extiende sus tentáculos podridos y entra en combate"
			_set_ring_style(iid, "danger")
			var ring := it.get("ring") as Node3D
			if is_instance_valid(ring):
				ring.visible = _revealed_rooms.has("b2")
		if is_instance_valid(npcs_builder) and npcs_builder.has_method("set_violet_fungus_revealed"):
			npcs_builder.call("set_violet_fungus_revealed", idx, true)
		interactable_state_changed.emit(iid, "hostile")
	if any_new:
		var msg := "¡EMBOSCADA EN B2! Los Hongos violetas revelan sus tentáculos putrefactos y pasan a combate." if reveal_all else "¡EMBOSCADA EN B2! Un Hongo violeta camuflado despliega sus tentáculos y ataca."
		_notify(msg)
		ambush_triggered.emit("b2_violet_fungus", "b2")
	return any_new

## B3: Inspeccionar Nido de Estirges (Naturaleza CD 15)
func inspect_stirge_nest(manual_d20: int = 0) -> Dictionary:
	var roll := _resolve_skill_check("naturaleza", 15, manual_d20)
	var it: Dictionary = interactables["b3_stirge_nest"]
	it["inspected"] = true
	var msg := ""
	if bool(roll["passed"]):
		msg = "Naturaleza (%d+%d=%d >= CD 15): reconoces un nido activo de 6 estirges escondidas en las grietas sobre la masa gelatinosa. Sus sacos son muy inflamables y el enjambre atacará si alguien se acerca a menos de 1,5 m." % [roll["d20"], roll["mod"], roll["total"]]
	else:
		msg = "Naturaleza (%d+%d=%d < CD 15): una masa bulbosa húmeda y tibia que palpita levemente en la esquina suroeste; algo diminuto se agita en las sombras superiores." % [roll["d20"], roll["mod"], roll["total"]]
	roll["clue"] = msg
	_notify(msg)
	_resolved_pose("study")
	return roll

## B3: Disparar enjambre de 6 estirges (por proximidad <= 1,5 m o acción DM)
func trigger_b3_stirge_swarm(reason: String = "proximidad (1,5 m)") -> bool:
	if stirge_nest_destroyed:
		return false
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("get_stirges_alerted") and bool(npcs_builder.call("get_stirges_alerted")):
		return false
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("set_stirges_alerted"):
		npcs_builder.call("set_stirges_alerted", true)
	if interactables.has("b3_stirge_nest"):
		interactables["b3_stirge_nest"]["state"] = "swarm_triggered"
		interactables["b3_stirge_nest"]["subtitle"] = "¡Enjambre de 6 estirges en vuelo! (Aún quemable/destructible)"
	_notify("¡ENJAMBRE EN B3! Por %s, las 6 estirges se desprenden de las grietas de la pared SW y atacan." % reason)
	ambush_triggered.emit("b3_stirge_swarm", "b3")
	interactable_state_changed.emit("b3_stirge_nest", "swarm_triggered")
	return true

## B3: Destruir / quemar el Nido de Estirges
func destroy_stirge_nest(with_fire: bool = true) -> bool:
	if stirge_nest_destroyed:
		return false
	stirge_nest_destroyed = true
	var it: Dictionary = interactables["b3_stirge_nest"]
	it["state"] = "destroyed"
	it["subtitle"] = "Nido carbonizado y destruido" if with_fire else "Nido destrozado"
	_set_ring_style("b3_stirge_nest", "done")

	var nest_node := it.get("target_node") as Node3D
	if is_instance_valid(nest_node):
		nest_node.scale = Vector3(0.62, 0.34, 0.62)
		var mi := nest_node.get_node_or_null("StirgeNestGelatinousMesh") as MeshInstance3D
		if mi:
			var charred := StandardMaterial3D.new()
			charred.albedo_color = Color(0.08, 0.07, 0.06)
			charred.roughness = 0.96
			mi.material_override = charred

	if is_instance_valid(phase2_art):
		var nl := phase2_art.find_child("B3_Light_StirgeNestGlow", true, false) as Light3D
		if nl:
			nl.light_energy = 0.25 if with_fire else 0.0
			if with_fire:
				nl.light_color = Color(1.0, 0.42, 0.12)

	if with_fire and not is_instance_valid(_b3_fire_vfx):
		_b3_fire_vfx = Node3D.new()
		_b3_fire_vfx.name = "B3StirgeNestFireVfx"
		_b3_fire_vfx.position = it["pos"] as Vector3
		_vfx_root.add_child(_b3_fire_vfx)
		var embers := GPUParticles3D.new()
		embers.name = "B3NestFireEmbers"
		embers.amount = 28
		embers.lifetime = 1.9
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.75
		pm.gravity = Vector3(0.0, 1.45, 0.0)
		pm.scale_min = 0.14
		pm.scale_max = 0.36
		embers.process_material = pm
		var qm := QuadMesh.new()
		qm.size = Vector2(0.42, 0.42)
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		fm.albedo_texture = _make_soft_particle_orb_tex()
		fm.albedo_color = Color(1.0, 0.46, 0.08, 0.86)
		fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qm.material = fm
		embers.draw_pass_1 = qm
		embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_b3_fire_vfx.add_child(embers)

	# Si las estirges seguían dentro al arder, se desprenden alarmadas o quedan dispersas
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("set_stirges_alerted"):
		var already_out := bool(npcs_builder.call("get_stirges_alerted"))
		if not already_out:
			npcs_builder.call("set_stirges_alerted", true)
	_notify("¡Nido de estirges %s! Las membranas gelatinosas colapsan entre humo acre." % ("incendiado" if with_fire else "destruido"))
	interactable_state_changed.emit("b3_stirge_nest", "destroyed")
	return true

## B5: Cosechar la Colmenilla Rubí (estado visual de "cosechado" + botín)
func harvest_ruby_morel() -> bool:
	if ruby_morel_harvested:
		return false
	ruby_morel_harvested = true
	var it: Dictionary = interactables["b5_ruby_morel"]
	it["state"] = "harvested"
	it["title"] = "Colmenilla Rubí (Cosechada)"
	it["subtitle"] = "Tallo recolectado; sus esporas aún titilan suavemente"
	_set_ring_style("b5_ruby_morel", "done")

	var ruby_node := it.get("target_node") as Node3D
	if is_instance_valid(ruby_node):
		ruby_node.scale = Vector3(0.46, 0.30, 0.46)
	if is_instance_valid(phase2_art):
		var l1 := phase2_art.find_child("B5_Light_RubyMorel", true, false) as Light3D
		var l2 := phase2_art.find_child("B5_Light_RubyCenterWash", true, false) as Light3D
		var sp := phase2_art.find_child("B5RubyMorelSpores", true, false) as GPUParticles3D
		if l1: l1.light_energy = 0.45
		if l2: l2.light_energy = 0.30
		if sp: sp.emitting = false

	_add_loot("ruby_morel", "Colmenilla Rubí (esporas curativas)", 1)
	_notify("Colmenilla Rubí cosechada: el grupo recoge el gran hongo carmesí (útil para sanar a Sinensa o crear antídotos).")
	interactable_state_changed.emit("b5_ruby_morel", "harvested")
	return true

## B6: Inspeccionar los Cristales Morados (gas tóxico + pista del hollín)
func inspect_purple_crystals(manual_d20: int = 0) -> Dictionary:
	var roll := _resolve_skill_check("arcanos", 12, manual_d20, "naturaleza")
	var it: Dictionary = interactables["b6_purple_crystals"]
	it["inspected"] = true
	it["state"] = "inspected"
	_set_ring_style("b6_purple_crystals", "done")
	var msg := "Cristales morados (%s %d+%d=%d): emanan continuamente el gas sulfúrico venenoso de la cueva. El rastro negro de hollín demuestra que el humo salía antes por la grieta oeste, hoy taponada por el cristal naranja." % [
		roll["skill_label"], roll["d20"], roll["mod"], roll["total"]
	]
	roll["clue"] = msg
	_notify(msg)
	_resolved_pose("mineral")
	interactable_state_changed.emit("b6_purple_crystals", "inspected")
	return roll

## B6: EL PUZZLE DEL CRISTAL NARANJA (1 golpe fuerte -> secuencia reactiva completa!)
func shatter_orange_crystal() -> bool:
	if orange_crystal_shattered:
		return false
	orange_crystal_shattered = true

	# 1. Destruir visualmente el cristal naranja y apagar su foco naranja titilante
	var org_node := _find_prop("Prop_B6_OrangeCrystal")
	if is_instance_valid(org_node):
		org_node.visible = false
	if is_instance_valid(phase2_art):
		var o_light := phase2_art.find_child("B6_Light_OrangeCrystalFlicker", true, false) as Light3D
		if o_light:
			o_light.visible = false
		# Disipar también la neblina sulfúrica residual filtrada en B4
		var b4_mist := phase2_art.find_child("B4WestSulfurForeshadowMist", true, false) as Node3D
		if b4_mist:
			b4_mist.visible = false
	if is_instance_valid(_b6_shatter_burst):
		_b6_shatter_burst.restart()
		_b6_shatter_burst.emitting = true

	# 2. Disipar toda la niebla/humo sulfúrico y finalizar definitivamente el peligro de veneno
	if is_instance_valid(poison_controller) and poison_controller.has_method("set_vent_opened"):
		poison_controller.call("set_vent_opened", true)

	# 3. Encender haz potente de LUZ SOLAR BRILLANTE refractada por la grieta oeste (+ zona táctica de luz solar)
	if is_instance_valid(_b6_sunlight_group):
		_b6_sunlight_group.visible = _revealed_rooms.has("b6") or true
	if is_instance_valid(_b6_egg_shell_node):
		_b6_egg_shell_node.visible = true
	if is_instance_valid(_b6_obsidian_loot_node):
		_b6_obsidian_loot_node.visible = true

	# 4. Eclosionar la SERPIENTE DE FUEGO del huevo de obsidiana llameante y activar el botín de 25 fragmentos
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("set_fire_snake_hatched"):
		npcs_builder.call("set_fire_snake_hatched", true)

	if interactables.has("b6_orange_crystal"):
		var it_c: Dictionary = interactables["b6_orange_crystal"]
		it_c["state"] = "shattered"
		it_c["title"] = "Grieta Oeste Despejada (Luz Solar)"
		it_c["subtitle"] = "El humo sulfúrico se ha disipado y entra un haz de luz solar brillante"
		_set_ring_style("b6_orange_crystal", "done")
	if interactables.has("b6_obsidian_loot"):
		var it_l: Dictionary = interactables["b6_obsidian_loot"]
		it_l["visible_in_world"] = true
		it_l["state"] = "ready"
		var l_ring := it_l.get("ring") as Node3D
		if is_instance_valid(l_ring):
			l_ring.visible = _revealed_rooms.has("b6")

	_notify("¡Cristal naranja roto! Humo sulfúrico disipado · Entra luz solar brillante · ¡Eclosiona la Serpiente de fuego (+25 obsidianas)!")
	b6_crystal_shattered.emit()
	ambush_triggered.emit("b6_fire_snake_hatch", "b6")
	_resolved_pose("fracture")
	interactable_state_changed.emit("b6_orange_crystal", "shattered")
	return true

## B6: Recolectar los 25 fragmentos de obsidiana tras romper el Cristal Naranja
func collect_obsidian_fragments() -> bool:
	if not orange_crystal_shattered or obsidian_loot_collected:
		return false
	obsidian_loot_collected = true
	if is_instance_valid(_b6_obsidian_loot_node):
		_b6_obsidian_loot_node.visible = false
	if interactables.has("b6_obsidian_loot"):
		var it: Dictionary = interactables["b6_obsidian_loot"]
		it["state"] = "collected"
		it["visible_in_world"] = false
		var r := it.get("ring") as Node3D
		if is_instance_valid(r):
			r.visible = false
	_add_loot("obsidian_fragments", "Fragmentos de obsidiana (10 po c/u)", 25)
	_notify("Botín recogido: 25 fragmentos de obsidiana (valor total 250 po).")
	_resolved_pose("sample")
	interactable_state_changed.emit("b6_obsidian_loot", "collected")
	return true

# ==============================================================================
# UTILIDADES DE REGLAS D&D, BOTÍN Y NOTIFICACIÓN
# ==============================================================================

func _resolve_skill_check(skill_id: String, dc: int, manual_d20: int = 0, alt_skill: String = "") -> Dictionary:
	var actor_name := "Grupo"
	var mod := 1
	var used_skill := skill_id
	if is_instance_valid(vtt_ui) and vtt_ui.has_method("get_active_actor"):
		var actor: Dictionary = vtt_ui.call("get_active_actor")
		if not actor.is_empty():
			actor_name = str(actor.get("name", actor_name))
			var m1 := _skill_mod_from_actor(actor, skill_id)
			if not alt_skill.is_empty():
				var m2 := _skill_mod_from_actor(actor, alt_skill)
				if m2 > m1:
					m1 = m2
					used_skill = alt_skill
			mod = m1
	var d20 := clampi(manual_d20, 1, 20) if manual_d20 > 0 else _rng.randi_range(1, 20)
	var total := d20 + mod
	return {
		"ok": true,
		"actor_name": actor_name,
		"skill_id": used_skill,
		"skill_label": _skill_label_es(used_skill),
		"d20": d20,
		"mod": mod,
		"total": total,
		"dc": dc,
		"passed": total >= dc,
	}

func _skill_mod_from_actor(actor: Dictionary, skill_id: String) -> int:
	var ab: Dictionary = actor.get("abilities", {})
	var stat_key := "INT"
	match skill_id:
		"supervivencia", "percepcion", "medicina":
			stat_key = "SAB" if ab.has("SAB") else "WIS"
		"fuerza":
			stat_key = "FUE" if ab.has("FUE") else "STR"
		_:
			stat_key = "INT"
	var score := int(ab.get(stat_key, 12))
	var base_mod := floori(float(score - 10) / 2.0)
	var profs: Array = actor.get("skills", [])
	if profs.has(skill_id) or profs.has(_skill_label_es(skill_id)):
		base_mod += int(actor.get("proficiency_bonus", 2))
	return base_mod

func _skill_label_es(skill_id: String) -> String:
	match skill_id:
		"naturaleza": return "Naturaleza"
		"supervivencia": return "Supervivencia"
		"medicina": return "Medicina"
		"percepcion": return "Percepción"
		"arcanos": return "Arcanos"
		"fuerza": return "Fuerza"
		_: return skill_id.capitalize()

func _add_loot(item_id: String, label: String, qty: int) -> void:
	if not party_loot.has(item_id):
		party_loot[item_id] = {"label": label, "qty": 0}
	party_loot[item_id]["qty"] = int(party_loot[item_id]["qty"]) + qty
	_refresh_loot_chip()
	loot_collected.emit(item_id, label, int(party_loot[item_id]["qty"]))

func _set_ring_style(iid: String, style_key: String) -> void:
	if not interactables.has(iid):
		return
	var ring := interactables[iid].get("ring") as MeshInstance3D
	if is_instance_valid(ring):
		ring.material_override = _ring_mats.get(style_key, _ring_mats["inspect"])

func _notify(msg: String) -> void:
	if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		vtt_ui.call("notify_mesa", msg)

# ==============================================================================
# PROXIMIDAD AUTOMÁTICA (EMBOSCADAS CANÓNICAS) + HOVER BG3 + INTERACCIÓN
# ==============================================================================

func _process(_delta: float) -> void:
	_check_proximity_triggers()
	_update_ring_pulse()
	if not hide_ui:
		_update_nearest_prompt()
		_update_hover_tooltip()

func _check_proximity_triggers() -> void:
	if party.is_empty():
		return
	for tok in party:
		if not is_instance_valid(tok):
			continue
		var p := tok.global_position
		var z := PleamarStruct.get_zone_at(p)
		var zid := str(z.get("id", "exterior"))

		# 1. Trigger oculto en B1: emboscada del Pulpo siervo espora al entrar en la zona central del canal
		if not octopus_ambush_triggered and zid == "b1":
			var octo_center := PleamarStruct.cell_to_world(37.4, 32.1, p.y)
			var d_oct := Vector2(p.x - octo_center.x, p.z - octo_center.z).length()
			if d_oct <= OCTOPUS_AMBUSH_RANGE_M:
				trigger_b1_octopus_ambush(false)

		# 2. Trigger en B2: 3 Hongos violetas se revelan al acercarse un token <= 2,2 m
		if zid in ["b2", "b2_lower", "b2_upper"]:
			for vi in range(3):
				if violet_fungi_revealed[vi]:
					continue
				var iid := "b2_violet_fungus_%d" % (vi + 1)
				if not interactables.has(iid):
					continue
				var vp: Vector3 = interactables[iid]["pos"]
				if absf(p.y - vp.y) < 1.6 and Vector2(p.x - vp.x, p.z - vp.z).length() <= VIOLET_AMBUSH_RANGE_M:
					reveal_violet_fungus(vi, false)

		# 3. Trigger en B3: reacciones canónicas de las 6 estirges (5b0d3e20):
		#    - Antorcha / conjuro Luz o cercanía sin sigilo (< 6,5 m de posaderos): comienzan a revolotear inquietas.
		#    - Proximidad directa de 1,8 m al nido o a las cornisas sin sigilo: enjambre completo.
		if zid == "b3" and not stirge_nest_destroyed and interactables.has("b3_stirge_nest"):
			var np: Vector3 = interactables["b3_stirge_nest"]["pos"]
			var d_nest := Vector2(p.x - np.x, p.z - np.z).length()
			if d_nest <= STIRGE_PROXIMITY_M:
				trigger_b3_stirge_swarm("proximidad de 1,5 m al nido")
			elif is_instance_valid(npcs_builder) and npcs_builder.has_method("set_stirges_fluttering") and not bool(npcs_builder.call("get_stirges_fluttering")):
				var roost_center := PleamarStruct.cell_to_world(28.6, 21.0, p.y)
				var d_roost := Vector2(p.x - roost_center.x, p.z - roost_center.z).length()
				var carrying_light := (bool(tok.get("is_torch_lit")) if "is_torch_lit" in tok else false) or bool(tok.get_meta("light_cantrip_active", false))
				var stealthing := bool(tok.get("is_stealth")) if "is_stealth" in tok else false
				if carrying_light or (not stealthing and d_roost <= 6.8):
					npcs_builder.call("set_stirges_fluttering", true)
					_notify("🦇 Las estirges de los muros norte de B3 %s y empiezan a revolotear inquietas." % ("se alteran por la luz" if carrying_light else "detectan movimiento en la cámara"))

func _update_ring_pulse() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var show_all_alt := Input.is_key_pressed(KEY_ALT)
	var tok_valid := is_instance_valid(active_token)
	var tok_p := active_token.global_position if tok_valid else Vector3.ZERO
	for iid in interactables:
		var it: Dictionary = interactables[iid]
		var ring := it.get("ring") as Node3D
		if not is_instance_valid(ring):
			continue
		var rid := str(it.get("room_id", "b1"))
		var room_vis := (rid == "b1") or _revealed_rooms.has(rid)
		var is_secret := bool(it.get("secret_hidden", false))
		var is_active := bool(it.get("visible_in_world", true))
		var base_allowed := room_vis and is_active and (not is_secret) and _is_interactable_actionable(iid)
		if not base_allowed:
			ring.visible = false
			continue
		var ip: Vector3 = it["pos"]
		var near_hero := tok_valid and absf(tok_p.y - ip.y) <= 2.6 and Vector2(tok_p.x - ip.x, tok_p.z - ip.z).length() <= 4.8
		# Solo mostrar el anillo sutil cuando el héroe está cerca (< 4.8 m) o al mantener Alt (escenas limpias sin marcas de debug!)
		ring.visible = show_all_alt or near_hero or (iid == _nearest_id)
		if not ring.visible:
			continue
		var base_r := float(it.get("base_radius", 0.75))
		var boost := 1.08 if (iid == _hovered_id or iid == _nearest_id) else 1.0
		var pulse := 1.0 + 0.04 * sin(t * 2.8 + float(abs(iid.hash()) % 17))
		var r := base_r * boost * pulse
		ring.scale = Vector3(r, 0.06, r)

func _is_interactable_selectable(iid: String) -> bool:
	if not interactables.has(iid):
		return false
	var it: Dictionary = interactables[iid]
	if not bool(it.get("visible_in_world", true)):
		return false
	var rid := str(it.get("room_id", "b1"))
	if rid != "b1" and not _revealed_rooms.has(rid):
		return false
	return true

func _is_interactable_actionable(iid: String) -> bool:
	if not _is_interactable_selectable(iid):
		return false
	var it: Dictionary = interactables[iid]
	var state := str(it.get("state", "ready"))
	match iid:
		"b1_water_channel":
			return not octopus_ambush_triggered
		"b2_heartcap_1", "b2_heartcap_2", "b2_heartcap_3":
			return state == "ready"
		"b2_withered_blight_1", "b2_withered_blight_2":
			return not bool(it.get("inspected", false))
		"b2_violet_fungus_1", "b2_violet_fungus_2", "b2_violet_fungus_3":
			var vi := int(it.get("violet_index", 0))
			return not violet_fungi_revealed[vi]
		"b3_stirge_nest":
			return not stirge_nest_destroyed
		"b5_ruby_morel":
			return not ruby_morel_harvested
		"b6_purple_crystals":
			return not bool(it.get("inspected", false))
		"b6_orange_crystal":
			return not orange_crystal_shattered
		"b6_obsidian_loot":
			return orange_crystal_shattered and not obsidian_loot_collected
	return true

func get_one_word_verb(iid: String) -> String:
	if not interactables.has(iid):
		return "Usar"
	var it: Dictionary = interactables[iid]
	match iid:
		"b1_water_channel":
			return "Sondear"
		"b2_heartcap_1", "b2_heartcap_2", "b2_heartcap_3":
			return "Recolectar"
		"b2_withered_blight_1", "b2_withered_blight_2":
			return "Examinar"
		"b2_violet_fungus_1", "b2_violet_fungus_2", "b2_violet_fungus_3":
			return "Examinar"
		"b3_stirge_nest":
			return "Quemar" if bool(it.get("inspected", false)) else "Examinar"
		"b5_ruby_morel":
			return "Cosechar"
		"b6_purple_crystals":
			return "Examinar"
		"b6_orange_crystal":
			return "Romper"
		"b6_obsidian_loot":
			return "Recoger"
	return "Usar"

func get_contextual_action_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok):
		return {}
	var best_id := ""
	var best_d := INTERACT_RANGE_M
	var p := tok.global_position
	for iid in interactables:
		if not _is_interactable_actionable(iid):
			continue
		var ip: Vector3 = interactables[iid]["pos"]
		if absf(p.y - ip.y) > 2.4:
			continue
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d < best_d:
			best_d = d
			best_id = iid
	if best_id.is_empty():
		return {}
	var it: Dictionary = interactables[best_id]
	return {
		"id": best_id,
		"verb": get_one_word_verb(best_id),
		"detail": str(it.get("title", "")),
	}

## Ejecuta directamente la acción del interactuable elegido por el jugador SIN abrir ventanas emergentes molestas (3cfcf5eb)
func execute_contextual_interactable(interact_id: String) -> bool:
	if not interactables.has(interact_id) or not _is_interactable_actionable(interact_id):
		return false
	var it: Dictionary = interactables[interact_id]
	match interact_id:
		"b1_water_channel":
			trigger_b1_octopus_ambush(false)
			return true
		"b2_heartcap_1", "b2_heartcap_2", "b2_heartcap_3":
			var res := attempt_harvest_heartcap(interact_id, 0)
			var msg := "¡Hongo con Sombrero de Corazón recolectado! (%d+%d=%d)" % [int(res.get("d20", 0)), int(res.get("mod", 0)), int(res.get("total", 0))] if bool(res.get("passed", false)) else "No lograste extraer el hongo sano (%d+%d=%d < 12)." % [int(res.get("d20", 0)), int(res.get("mod", 0)), int(res.get("total", 0))]
			_notify_user(msg)
			return true
		"b2_withered_blight_1", "b2_withered_blight_2":
			var res := inspect_withered_mushrooms(interact_id, 0)
			_notify_user(str(res.get("clue", "Hongos marchitos examinados.")))
			return true
		"b2_violet_fungus_1", "b2_violet_fungus_2", "b2_violet_fungus_3":
			var vi := int(it.get("violet_index", 0))
			reveal_violet_fungus(vi, false)
			return true
		"b3_stirge_nest":
			if not bool(it.get("inspected", false)):
				var res := inspect_stirge_nest(0)
				_notify_user(str(res.get("clue", "Nido examinado.")))
			else:
				destroy_stirge_nest(true)
			return true
		"b5_ruby_morel":
			harvest_ruby_morel()
			return true
		"b6_purple_crystals":
			var res := inspect_purple_crystals(0)
			_notify_user(str(res.get("clue", "Cristales morados analizados.")))
			return true
		"b6_orange_crystal":
			shatter_orange_crystal()
			return true
		"b6_obsidian_loot":
			collect_obsidian_fragments()
			return true
	return false

func _notify_user(msg: String) -> void:
	if is_instance_valid(vtt_ui):
		if vtt_ui.has_method("notify_mesa"):
			vtt_ui.call("notify_mesa", msg)
		elif vtt_ui.has_method("show_toast"):
			vtt_ui.call("show_toast", msg)

func _update_nearest_prompt() -> void:
	_nearest_id = ""
	if is_instance_valid(_prompt_panel):
		# El prompt central desaparece: ahora sale como 1 palabra junto a Acciones en VttPlayerHud (85385df9, 3cfcf5eb)
		_prompt_panel.visible = false
	if not is_instance_valid(active_token):
		return
	var ctx := get_contextual_action_for_token(active_token)
	_nearest_id = str(ctx.get("id", ""))

func _pick_hovered_interactable(mouse_pos: Vector2) -> String:
	if not is_instance_valid(camera):
		return ""
	var vp := get_viewport()
	if vp and vp.gui_get_hovered_control() != null:
		var hc := vp.gui_get_hovered_control()
		if hc.name not in ["VttUiRoot", "PlayerHudRoot", "DmHudRoot", "ProjectorHudRoot"]:
			return ""
	var best_id := ""
	var best_px := 54.0
	for iid in interactables:
		if not _is_interactable_selectable(iid):
			continue
		var wp: Vector3 = (interactables[iid]["pos"] as Vector3) + Vector3(0.0, 0.75, 0.0)
		if camera.is_position_behind(wp):
			continue
		var sp := camera.unproject_position(wp)
		var px_d := sp.distance_to(mouse_pos)
		var pick_px := clampf(float(interactables[iid].get("pick_radius", 1.35)) * 34.0, 32.0, 68.0)
		if px_d < pick_px and px_d < best_px:
			best_px = px_d
			best_id = iid
	return best_id

func _update_hover_tooltip() -> void:
	if not is_instance_valid(_tooltip_panel):
		return
	# No mostrar ventanas emergentes automáticas al pasar el ratón (3cfcf5eb); solo bajo petición expresa con Alt.
	if not Input.is_key_pressed(KEY_ALT) or (is_instance_valid(_dialog_panel) and _dialog_panel.visible):
		_tooltip_panel.visible = false
		return
	var vp := get_viewport()
	if not vp:
		return
	var mpos := vp.get_mouse_position()
	_hovered_id = _pick_hovered_interactable(mpos)
	if _hovered_id.is_empty():
		_tooltip_panel.visible = false
		return
	var it: Dictionary = interactables[_hovered_id]
	_tooltip_title.text = str(it["title"])
	if _hovered_id == "b1_water_channel":
		_tooltip_sub.text = get_b1_water_readout_es()
	else:
		_tooltip_sub.text = str(it["subtitle"])
	_tooltip_hint.text = "%s · Acércate para usar '%s'" % [str(it["category"]), get_one_word_verb(_hovered_id)]
	_tooltip_panel.visible = true
	_tooltip_panel.size = Vector2.ZERO
	_tooltip_panel.reset_size()
	var sz := vp.get_visible_rect().size
	var tx := clampf(mpos.x + 18.0, 12.0, maxf(12.0, sz.x - 320.0))
	var ty := clampf(mpos.y - 12.0, 12.0, maxf(12.0, sz.y - 96.0))
	_tooltip_panel.position = Vector2(tx, ty)

func _unhandled_input(event: InputEvent) -> void:
	if hide_ui:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var ek := event as InputEventKey
		if ek.keycode == KEY_E and not ek.ctrl_pressed and not ek.alt_pressed:
			if is_instance_valid(_dialog_panel) and _dialog_panel.visible:
				return
			if not _nearest_id.is_empty():
				execute_contextual_interactable(_nearest_id)
				get_viewport().set_input_as_handled()
		elif ek.keycode == KEY_ESCAPE and is_instance_valid(_dialog_panel) and _dialog_panel.visible:
			_dialog_panel.visible = false
			get_viewport().set_input_as_handled()

# ==============================================================================
# INTERFAZ BG3-STYLE (TOOLTIP + PROMPT + BOTÍN + MODAL DE INTERACCIÓN)
# ==============================================================================

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "PleamarPhase3InteractLayer"
	_ui_layer.layer = 126
	add_child(_ui_layer)

	# 1. Tooltip flotante BG3 al pasar el ratón
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "PleamarInspectTooltip"
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.05, 0.07, 0.09, 0.94), ThemeKit.COL_GOLD, 8, 10, 7))
	_tooltip_panel.custom_minimum_size = Vector2(280, 0)
	_tooltip_panel.visible = false
	_ui_layer.add_child(_tooltip_panel)

	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_theme_constant_override("separation", 2)
	_tooltip_panel.add_child(tvb)
	_tooltip_title = ThemeKit.make_label("", 13, ThemeKit.COL_GOLD, true)
	_tooltip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(_tooltip_title)
	_tooltip_sub = ThemeKit.make_label("", 11, Color(0.88, 0.92, 0.90))
	_tooltip_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(_tooltip_sub)
	_tooltip_hint = ThemeKit.make_label("", 10, Color(0.66, 0.80, 0.78))
	_tooltip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(_tooltip_hint)

	# 2. Botón contextual de proximidad [E]
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "PleamarInteractPrompt"
	_prompt_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.06, 0.09, 0.11, 0.92), ThemeKit.COL_GOLD, 8, 8, 5))
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -165
	_prompt_panel.offset_right = 165
	_prompt_panel.offset_top = -148
	_prompt_panel.offset_bottom = -108
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)

	_prompt_btn = Button.new()
	_prompt_btn.text = "[E] Interactuar"
	ThemeKit.style_button(_prompt_btn, "primary", 6, 12, 4)
	_prompt_btn.pressed.connect(func():
		if not _nearest_id.is_empty():
			open_interact_dialog(_nearest_id)
	)
	_prompt_panel.add_child(_prompt_btn)

	# 3. Insignia discreta de Botín de Pleamar (visible solo cuando el grupo recolecta algo)
	_loot_panel = PanelContainer.new()
	_loot_panel.name = "PleamarLootChip"
	_loot_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.06, 0.09, 0.08, 0.90), Color(0.88, 0.74, 0.34, 0.85), 8, 10, 6))
	_loot_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_loot_panel.offset_left = 16
	_loot_panel.offset_right = 330
	_loot_panel.offset_top = 68
	_loot_panel.offset_bottom = 114
	_loot_panel.visible = false
	_ui_layer.add_child(_loot_panel)

	_loot_lbl = ThemeKit.make_label("", 11, Color(0.96, 0.88, 0.62))
	_loot_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loot_panel.add_child(_loot_lbl)

	# 4. Modal interactivo BG3 / Mesa Presencial
	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "PleamarInteractDialog"
	_dialog_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.05, 0.07, 0.10, 0.97), ThemeKit.COL_GOLD, 10, 18, 14))
	_dialog_panel.set_anchors_preset(Control.PRESET_CENTER)
	_dialog_panel.offset_left = -250
	_dialog_panel.offset_right = 250
	_dialog_panel.offset_top = -132
	_dialog_panel.offset_bottom = 132
	_dialog_panel.visible = false
	_ui_layer.add_child(_dialog_panel)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	_dialog_panel.add_child(dvb)

	_dlg_badge = ThemeKit.make_label("", 11, Color(0.68, 0.84, 0.82), true)
	dvb.add_child(_dlg_badge)
	_dlg_title = ThemeKit.make_label("", 17, ThemeKit.COL_GOLD, true)
	dvb.add_child(_dlg_title)
	_dlg_body = ThemeKit.make_label("", 13, Color(0.88, 0.91, 0.89))
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_child(_dlg_body)

	_dlg_roll_row = HBoxContainer.new()
	_dlg_roll_row.add_theme_constant_override("separation", 10)
	dvb.add_child(_dlg_roll_row)
	_dlg_roll_lbl = ThemeKit.make_label("d20 físico (0 = auto):", 12, Color(0.90, 0.92, 0.86))
	_dlg_roll_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_roll_row.add_child(_dlg_roll_lbl)
	_dlg_d20_spin = SpinBox.new()
	_dlg_d20_spin.min_value = 0
	_dlg_d20_spin.max_value = 20
	_dlg_d20_spin.step = 1
	_dlg_d20_spin.value = 0
	_dlg_d20_spin.custom_minimum_size = Vector2(78, 28)
	_dlg_roll_row.add_child(_dlg_d20_spin)

	_dlg_result_lbl = ThemeKit.make_label("", 12, Color(0.68, 0.96, 0.62))
	_dlg_result_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_result_lbl.visible = false
	dvb.add_child(_dlg_result_lbl)

	_dlg_actions_box = HBoxContainer.new()
	_dlg_actions_box.alignment = BoxContainer.ALIGNMENT_END
	_dlg_actions_box.add_theme_constant_override("separation", 8)
	dvb.add_child(_dlg_actions_box)

func _refresh_loot_chip() -> void:
	if not is_instance_valid(_loot_panel) or hide_ui:
		return
	if party_loot.is_empty():
		_loot_panel.visible = false
		return
	var parts: Array[String] = []
	for k in party_loot:
		var e: Dictionary = party_loot[k]
		parts.append("%d× %s" % [int(e["qty"]), str(e["label"])])
	_loot_lbl.text = "BOTÍN PLEAMAR: " + " · ".join(parts)
	_loot_panel.visible = true

func open_interact_dialog(interact_id: String) -> void:
	if not interactables.has(interact_id) or not is_instance_valid(_dialog_panel):
		return
	_open_dialog_id = interact_id
	var it: Dictionary = interactables[interact_id]
	_dlg_badge.text = str(it["category"]).to_upper()
	_dlg_title.text = str(it["title"])
	_dlg_d20_spin.value = 0
	_dlg_result_lbl.visible = false
	_dlg_result_lbl.text = ""

	for ch in _dlg_actions_box.get_children():
		ch.queue_free()

	var state := str(it["state"])
	_dlg_roll_row.visible = false

	match interact_id:
		"b1_water_channel":
			_dlg_body.text = get_b1_water_readout_es() + "\n\nEl agua marina brilla con remolinos tornasolados de esporas. Bajo la superficie oscura del canal algo pesado se desliza entre las sombras."
			if not octopus_ambush_triggered:
				_add_dlg_btn("Sondear el agua", "primary", func():
					trigger_b1_octopus_ambush(false)
					_show_dlg_result("¡Un Pulpo siervo espora surge de las profundidades del canal!")
				)
		"b2_heartcap_1", "b2_heartcap_2", "b2_heartcap_3":
			if state == "ready":
				_dlg_body.text = "Hongos rojizos de sombrero acorazonado creciendo entre el bosque fúngico. Se pueden recolectar con una prueba de Naturaleza o Supervivencia CD 12 como ingrediente para pociones."
				_dlg_roll_row.visible = true
				_dlg_roll_lbl.text = "Naturaleza / Supervivencia (CD 12) · d20 físico (0=auto):"
				_add_dlg_btn("Recolectar (CD 12)", "primary", func():
					var res := attempt_harvest_heartcap(interact_id, int(_dlg_d20_spin.value))
					_show_dlg_result("¡Éxito! (%d+%d=%d) Recolectado para pociones." % [res["d20"], res["mod"], res["total"]] if bool(res.get("passed")) else "Fallo (%d+%d=%d < 12): la seta se estropeó." % [res["d20"], res["mod"], res["total"]])
				)
			else:
				_dlg_body.text = "Solo queda el tallo cortado del hongo con sombrero de corazón."
		"b2_withered_blight_1", "b2_withered_blight_2":
			_dlg_body.text = "Hongos marchitos con manchas negras y violáceas entremezclados con setas sanas. Puedes examinarlos para averiguar el origen de la plaga (Naturaleza o Medicina CD 11)."
			_dlg_roll_row.visible = true
			_dlg_roll_lbl.text = "Naturaleza / Medicina (CD 11) · d20 físico (0=auto):"
			_add_dlg_btn("Examinar plaga", "primary", func():
				var res := inspect_withered_mushrooms(interact_id, int(_dlg_d20_spin.value))
				_show_dlg_result(str(res.get("clue", "")))
			)
		"b2_violet_fungus_1", "b2_violet_fungus_2", "b2_violet_fungus_3":
			var vi := int(it.get("violet_index", 0))
			if not violet_fungi_revealed[vi]:
				_dlg_body.text = "Una seta violácea densa con ramas fibrosas que parecen moverse levemente sin corriente de aire..."
				_add_dlg_btn("Acercarse / Tocar", "primary", func():
					reveal_violet_fungus(vi, false)
					_show_dlg_result("¡Trampa! Es un Hongo violeta hostil: extiende sus tentáculos y entra en combate.")
				)
			else:
				_dlg_body.text = "¡Hongo violeta activo en combate! Sus tentáculos pudren la carne al contacto."
		"b3_stirge_nest":
			if stirge_nest_destroyed:
				_dlg_body.text = "Restos carbonizados del nido gelatinoso de estirges en la esquina suroeste."
			else:
				_dlg_body.text = "Estructura bulbosa, húmeda y gelatinosa adherida a la pared SW bajo varias cornisas rocosas oscuras. Puedes inspeccionarlo (Naturaleza CD 15) o destruirlo/prenderle fuego."
				_dlg_roll_row.visible = true
				_dlg_roll_lbl.text = "Inspección Naturaleza (CD 15) · d20 físico (0=auto):"
				_add_dlg_btn("Inspeccionar (CD 15)", "secondary", func():
					var res := inspect_stirge_nest(int(_dlg_d20_spin.value))
					_show_dlg_result(str(res.get("clue", "")))
				)
				_add_dlg_btn("Prender fuego / Destruir", "primary", func():
					destroy_stirge_nest(true)
					_show_dlg_result("¡El nido arde y queda destruido!")
				)
		"b5_ruby_morel":
			if ruby_morel_harvested:
				_dlg_body.text = "La Colmenilla Rubí ya ha sido cosechada. Queda la base húmeda con un tenue resplandor carmesí."
			else:
				_dlg_body.text = "Un hongo rojo brillante del tamaño de un barril con pliegues similares a un cerebro. Sus esporas mitigan el veneno y la plaga que afecta a Sinensa."
				_add_dlg_btn("Cosechar Colmenilla Rubí", "primary", func():
					harvest_ruby_morel()
					_show_dlg_result("Colmenilla Rubí cosechada y añadida al botín del grupo.")
				)
		"b6_purple_crystals":
			_dlg_body.text = "Un denso cúmulo de cristales morados que exhalan volutas tóxicas hacia la caverna. Un oscuro rastro de hollín recorre suelo y pared hacia la grieta oeste."
			_dlg_roll_row.visible = true
			_dlg_roll_lbl.text = "Arcanos / Naturaleza (CD 12) · d20 físico (0=auto):"
			_add_dlg_btn("Analizar cristales", "primary", func():
				var res := inspect_purple_crystals(int(_dlg_d20_spin.value))
				_show_dlg_result(str(res.get("clue", "")))
			)
		"b6_orange_crystal":
			if not orange_crystal_shattered:
				_dlg_body.text = "Un enorme cristal naranja incrustado taponando la grieta de la pared oeste. Su interior palpita como una ooteca incandescente y un único golpe fuerte bastaría para fracturarlo."
				_add_dlg_btn("Golpear / Romper cristal", "primary", func():
					shatter_orange_crystal()
					_show_dlg_result("¡El cristal estalla! El humo sulfúrico desaparece, entra LUZ SOLAR BRILLANTE y eclosiona la Serpiente de fuego junto a 25 fragmentos de obsidiana.")
				)
			else:
				_dlg_body.text = "La grieta oeste está abierta: el humo venenoso se ha disipado y un potente haz de luz solar brillante ilumina B6."
		"b6_obsidian_loot":
			if not obsidian_loot_collected:
				_dlg_body.text = "25 fragmentos pulidos de obsidiana caídos del huevo llameante (10 po cada uno · 250 po en total)."
				_add_dlg_btn("Recoger 25 fragmentos", "primary", func():
					collect_obsidian_fragments()
					_show_dlg_result("25 fragmentos de obsidiana añadidos al botín.")
				)
			else:
				_dlg_body.text = "Fragmentos ya recogidos."

	_add_dlg_btn("Cerrar", "secondary", func(): _dialog_panel.visible = false)
	_dialog_panel.visible = true

func _add_dlg_btn(label: String, variant: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	ThemeKit.style_button(b, variant, 6, 12, 5)
	b.pressed.connect(cb)
	_dlg_actions_box.add_child(b)

func _show_dlg_result(txt: String) -> void:
	if is_instance_valid(_dlg_result_lbl):
		_dlg_result_lbl.text = txt
		_dlg_result_lbl.visible = true
