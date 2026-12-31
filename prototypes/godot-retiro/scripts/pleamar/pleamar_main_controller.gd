class_name PleamarMainController
extends Node3D

## Controlador principal del mapa 3D HD-2D de Las Cuevas de Pleamar (Capítulo 2 · Stormwreck Isle).
## Integra geometría modular de basalto hexagonal + continuaciones escénicas costeras,
## Sistema de Mareas con Toggle DM (Pleamar / Bajamar), cuadrícula táctica de 1,5 m reactiva,
## cámara adaptativa Exterior 2.5D <-> Interior Perspectiva 3D, revelado progresivo sala por sala,
## Dirección de Arte HD-2D + Iluminación bioluminiscente/elemental (Fase 2) y escalada al bordillo.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const CaveBuilderScript = preload("res://scripts/pleamar/pleamar_cave_builder.gd")
const Phase2ArtScript = preload("res://scripts/pleamar/pleamar_phase2_art_builder.gd")
const NpcsBuilderScript = preload("res://scripts/pleamar/pleamar_npcs_builder.gd")
const PoisonCtrlScript = preload("res://scripts/pleamar/pleamar_poison_controller.gd")
const InteractablesCtrlScript = preload("res://scripts/pleamar/pleamar_interactables_controller.gd")
const DmPhase4CtrlScript = preload("res://scripts/pleamar/pleamar_dm_phase4_controller.gd")
const TacticalEnvScript = preload("res://scripts/pleamar/pleamar_tactical_environment.gd")
const TideCtrlScript = preload("res://scripts/pleamar/pleamar_tide_controller.gd")
const CutawayCtrlScript = preload("res://scripts/pleamar/pleamar_cutaway_controller.gd")
const GridOverlayScript = preload("res://scripts/pleamar/pleamar_grid_overlay.gd")
const LedgeClimbScript = preload("res://scripts/pleamar/pleamar_ledge_climb.gd")
const VttRoleUi = preload("res://scripts/vtt_role_ui.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

@export var scene_kind: String = "pleamar_coves"

@onready var camera: Camera3D = get_node_or_null("TacticalCamera") as Camera3D
@onready var world_env: WorldEnvironment = get_node_or_null("WorldEnvironment") as WorldEnvironment
@onready var sun_light: DirectionalLight3D = get_node_or_null("DirectionalLight3D") as DirectionalLight3D

var cave_builder: Node3D
var phase2_art: Node3D
var colony := preload("res://scripts/pleamar/pleamar_colony.gd").new()
var npcs_builder: Node3D
var poison_controller: Node
var interactables_controller: Node3D
var dm_phase4_controller: Node3D
var tactical_environment: Node3D
var racial_vision: Node
var tide_controller: Node
var cutaway_controller: Node
var tactical_grid: Node3D
var ledge_climb: Node
var vtt_ui: VttRoleUi

var party: Array[Node3D] = []
var active_party_idx: int = 0
const HERO_STRIKES := ["lash", "double_lash", "miss", "sweep", "grip"]
const STRIKE_LABELS := ["Latigazo", "Doble latigazo", "Esquiva", "Barrido bajo", "Agarre y liberación"]
const HERO_NAMES := {"cleric":"Mía", "rogue":"Trinity", "wizard":"Mike"}
var player: Node3D = null

var dm_bar_layer: CanvasLayer
var dm_bar_panel: PanelContainer
var btn_tide_low: Button
var btn_tide_high: Button
var btn_cutaway: Button
var btn_cam_mode: Button
var btn_long_rest: Button
var btn_lesser_rest: Button
var btn_b6_vent: Button
var btn_phase3_events: MenuButton
var btn_phase4_dm: MenuButton
const OCTOPUS_COMMANDS := ["show", "left", "right", "double", "dive", "rest", "routine", "front", "side", "rear", "high", "deep_left", "deep_right", "pincer", "surge", "recoil", "orbit_left", "orbit_right", "stalk", "rake", "trap"]
var lbl_tide_status: Label
var lbl_zone_readout: Label

var _cli_capture_shot: String = ""
var _cli_capture_suite: String = ""
var _cli_capture_phase2: String = ""
var _cli_tide: String = ""
var _cli_preset: String = ""
var _cli_hide_ui: bool = false

func _ready() -> void:
	set_meta("map_bounds_xz", PleamarStruct.get_map_bounds_xz())
	_parse_cli_args()

	# 1. Construir geometría 3D completa + revelado por salas + continuaciones escénicas
	cave_builder = CaveBuilderScript.new()
	cave_builder.name = "PleamarCaveBuilder"
	add_child(cave_builder)
	cave_builder.build_all()

	# 2. Construir Dirección de Arte HD-2D, bioluminiscencia, hongos, cristales y atmósfera (Fase 2)
	phase2_art = Phase2ArtScript.new()
	phase2_art.name = "PleamarPhase2ArtBuilder"
	add_child(phase2_art)
	phase2_art.build_all()

	# 2b. Poblar PNJ y criaturas canónicas (PDF págs. 18–21) reutilizando sprites importados a escala D&D exacta
	npcs_builder = NpcsBuilderScript.new()
	npcs_builder.name = "PleamarNpcsBuilder"
	add_child(npcs_builder)
	npcs_builder.build_all()

	# 3. Cuadrícula táctica caminable (1 casilla = 1,5 m) conectada automáticamente con VttRoleUi ("TacticalGrid")
	tactical_grid = GridOverlayScript.new()
	tactical_grid.name = "TacticalGrid"
	add_child(tactical_grid)

	# 4. Vincular tokens de los 3 héroes con el constructor acuático/mareal
	_collect_party()

	# 5. Sistema de Mareas (Pleamar / Bajamar) y Cutaway progresivo sala por sala + Tilt-Shift
	tide_controller = TideCtrlScript.new()
	tide_controller.name = "PleamarTideController"
	add_child(tide_controller)
	tide_controller.tide_changed.connect(_on_tide_changed)
	tide_controller.setup(cave_builder, tactical_grid, party)
	tide_controller.call("set_npcs_builder", npcs_builder)
	if _cli_tide in ["high", "pleamar"]:
		tide_controller.set_tide(true, true)
	elif _cli_tide in ["low", "bajamar"]:
		tide_controller.set_tide(false, true)

	cutaway_controller = CutawayCtrlScript.new()
	cutaway_controller.name = "PleamarCutawayController"
	add_child(cutaway_controller)

	# 6. Rol inicial e interfaces VTT (DM / Jugador / Proyector)
	var initial_role := "player"
	var initial_projector_ready := false
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			initial_role = arg.trim_prefix("--role=")
		elif arg == "--projector-ready":
			initial_projector_ready = true

	var mt := get_node_or_null("/root/MapTransition")
	var has_pending_spawn := mt != null and not str(mt.get("pending_spawn_id")).is_empty()
	if mt and not str(mt.get("pending_role")).is_empty() and not ("--role=" in " ".join(OS.get_cmdline_args() + OS.get_cmdline_user_args())):
		initial_role = str(mt.get("pending_role"))

	if party.size() > 0:
		select_party_member(0, false)

	if camera and camera.has_signal("camera_interior_mode_changed"):
		camera.connect("camera_interior_mode_changed", Callable(self, "_on_camera_interior_mode_changed"))

	cutaway_controller.setup(camera, cave_builder, player, phase2_art, npcs_builder)

	vtt_ui = VttRoleUi.new()
	vtt_ui.name = "VttRoleUi"
	if vtt_ui.get("meta") is Dictionary:
		vtt_ui.meta["title"] = "Las Cuevas de Pleamar"
		vtt_ui.meta["subtitle"] = "Capítulo 2 · Isla de las Tempestades"
	vtt_ui.configure_initial(initial_role, initial_projector_ready, not _cli_hide_ui)
	vtt_ui.role_changed.connect(_on_vtt_role_changed)
	add_child(vtt_ui)
	_apply_scene_titles()

	# Dinámica canónica de gases volcánicos y envenenamiento (PDF pág. 17 · Salv. CON CD 13 en descanso largo)
	poison_controller = PoisonCtrlScript.new()
	poison_controller.name = "PleamarPoisonController"
	add_child(poison_controller)
	poison_controller.call("setup", vtt_ui, phase2_art, party, player, _cli_hide_ui)
	if poison_controller.has_signal("poison_state_changed"):
		poison_controller.connect("poison_state_changed", Callable(self, "_on_poison_state_changed"))

	# Fase 3: Interactividad estilo D&D / Baldur's Gate 3 (tooltips, recolección, emboscadas y puzzle B6)
	interactables_controller = InteractablesCtrlScript.new()
	interactables_controller.name = "PleamarInteractablesController"
	add_child(interactables_controller)
	interactables_controller.call("setup", camera, cave_builder, phase2_art, npcs_builder, tide_controller, poison_controller, vtt_ui, party, player, _cli_hide_ui)
	cutaway_controller.call("set_interactables_controller", interactables_controller)

	# Fase 4: Spawns/encuentros canónicos DM (Nivel 1 / Nivel 2), Auras DM y optimización técnica
	dm_phase4_controller = DmPhase4CtrlScript.new()
	dm_phase4_controller.name = "PleamarDmPhase4Controller"
	add_child(dm_phase4_controller)
	dm_phase4_controller.call("setup", self, npcs_builder, poison_controller, tactical_grid, vtt_ui, _cli_hide_ui)
	cutaway_controller.call("set_dm_phase4_controller", dm_phase4_controller)

	_build_dm_pleamar_bar()
	_sync_dm_bar_visibility()
	_refresh_tide_ui()
	_refresh_camera_mode_button()
	_refresh_poison_dm_buttons()

	ledge_climb = LedgeClimbScript.new()
	ledge_climb.name = "PleamarLedgeClimb"
	add_child(ledge_climb)
	ledge_climb.call("setup", tide_controller, vtt_ui, party, player, _cli_hide_ui)

	# Entorno táctico interactivo estilo BG3 (Núcleo compartido multi-mapa + Bloques 1, 2 y 3 de Pleamar)
	colony.name="PleamarColony"
	add_child(colony)
	colony.setup(self)
	tactical_environment = TacticalEnvScript.new()
	tactical_environment.name = "PleamarTacticalEnvironment"
	add_child(tactical_environment)
	tactical_environment.call("setup", self, cave_builder, phase2_art, npcs_builder, tide_controller, poison_controller, interactables_controller, ledge_climb, vtt_ui)

	# Visión racial D&D 5e situacional (Mía Enana 18 m, Mike Alto Elfo 18 m, Trinity Mediana visión normal · 350abbcf)
	var VisionScript := _load_vision_script()
	if VisionScript != null:
		racial_vision = VisionScript.new()
		racial_vision.name = "RacialVisionController"
		add_child(racial_vision)
		racial_vision.call("setup", camera, vtt_ui, party, player, Callable(self, "_query_pleamar_vision_env"), _cli_hide_ui)

	if has_pending_spawn and mt.has_method("apply_pending_spawn"):
		mt.apply_pending_spawn(self, party, camera)
	elif not _cli_preset.is_empty():
		apply_camera_preset(_cli_preset, true)
	else:
		apply_camera_preset("exterior", true)

	_update_atmosphere_for_camera(1.0)

	if not _cli_capture_phase2.is_empty():
		call_deferred("_run_capture_phase2_and_reviews_and_quit", _cli_capture_phase2)
	elif not _cli_capture_suite.is_empty():
		call_deferred("_run_capture_phase2_and_reviews_and_quit", _cli_capture_suite)
	elif not _cli_capture_shot.is_empty():
		call_deferred("_run_capture_shot_and_quit", _cli_capture_shot)

func _parse_cli_args() -> void:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--capture-shot="):
			_cli_capture_shot = arg.trim_prefix("--capture-shot=")
		elif arg.begins_with("--capture-pleamar-suite="):
			_cli_capture_suite = arg.trim_prefix("--capture-pleamar-suite=")
		elif arg.begins_with("--capture-phase2-suite="):
			_cli_capture_phase2 = arg.trim_prefix("--capture-phase2-suite=")
		elif arg.begins_with("--tide="):
			_cli_tide = arg.trim_prefix("--tide=").to_lower()
		elif arg.begins_with("--preset="):
			_cli_preset = arg.trim_prefix("--preset=").to_lower()
		elif arg == "--hide-ui":
			_cli_hide_ui = true

func _collect_party() -> void:
	party.clear()
	var default_positions := [
		PleamarStruct.cell_to_world(24.8, 35.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08),
		PleamarStruct.cell_to_world(26.4, 35.3, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08),
		PleamarStruct.cell_to_world(22.6, 34.8, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08),
	]
	var names := ["PlayerToken", "RogueToken", "WizardToken"]
	for i in range(names.size()):
		var tok := get_node_or_null(names[i]) as Node3D
		if tok:
			if not tok.has_meta("combat_controller"):
				tok.set_meta("combat_controller", null)
			tok.set("_layout_builder", cave_builder)
			tok.global_position = default_positions[i]
			if "facing_dir" in tok:
				tok.set("facing_dir", "ne")
			party.append(tok)

func select_party_member(idx: int, focus_camera: bool = true) -> void:
	if party.is_empty():
		return
	active_party_idx = wrapi(idx, 0, party.size())
	for i in range(party.size()):
		if party[i].has_method("set_active"):
			party[i].set_active(i == active_party_idx)
	player = party[active_party_idx]
	if cutaway_controller:
		cutaway_controller.set_active_token(player)
	if is_instance_valid(ledge_climb):
		ledge_climb.call("set_active_token", player)
	if is_instance_valid(poison_controller):
		poison_controller.call("set_active_token", player)
	if is_instance_valid(interactables_controller):
		interactables_controller.call("set_active_token", player)
	if is_instance_valid(racial_vision) and racial_vision.has_method("set_active_token"):
		racial_vision.call("set_active_token", player)
	if camera:
		camera.set("target", player)
		if focus_camera and camera.has_method("set_target_character"):
			camera.set_target_character(player)
	if vtt_ui and vtt_ui.has_method("sync_selected_actor_from_party_index"):
		vtt_ui.call("sync_selected_actor_from_party_index", active_party_idx)

func apply_camera_preset(preset_id: String, instant: bool = false) -> void:
	if not camera:
		return
	if vtt_ui and "selected_zone_id" in vtt_ui:
		vtt_ui.selected_zone_id = "b2_lower" if preset_id == "b2" else preset_id
	if camera.has_method("apply_pleamar_preset"):
		camera.call("apply_pleamar_preset", preset_id, instant)
	if instant and is_instance_valid(cutaway_controller) and cutaway_controller.has_method("apply_cutaway_immediate"):
		cutaway_controller.call("apply_cutaway_immediate")
		_update_atmosphere_for_camera(1.0)

static func _load_vision_script() -> GDScript:
	if ResourceLoader.exists("res://shared/vision/racial_vision_controller.gd"):
		return load("res://shared/vision/racial_vision_controller.gd") as GDScript
	var abs_p := ProjectSettings.globalize_path("res://").path_join("../godot-shared/vision/racial_vision_controller.gd").simplify_path()
	if FileAccess.file_exists(abs_p):
		return ResourceLoader.load(abs_p) as GDScript
	return null

func _query_pleamar_vision_env(tok: Node3D) -> Dictionary:
	var pos := tok.global_position if is_instance_valid(tok) else Vector3.ZERO
	var z := PleamarStruct.get_zone_at(pos)
	var zid := str(z.get("id", "exterior"))
	var inside := PleamarStruct.is_zone_inside_cave(zid)
	if not inside:
		return {"is_dark_env": false, "ambient_light_level": 1.0, "zone_id": zid}
	# Si en B6 ya se rompió el cristal naranja y entra luz solar brillante, B6 pasa a estar iluminado
	if zid == "b6" and is_instance_valid(poison_controller) and bool(poison_controller.get("vent_opened")):
		return {"is_dark_env": false, "ambient_light_level": 0.95, "zone_id": zid}
	# B3 y túneles son más oscuros (0.18); B1/B2/B4/B5/B6 tienen penumbra bioluminiscente/volcánica (0.36..0.46)
	var amb := 0.16 if zid == "b3" else (0.32 if zid == "b6" else 0.42)
	return {"is_dark_env": true, "ambient_light_level": amb, "zone_id": zid}

## Contraste atmosférico HD-2D adaptativo por bioma (referencia BG3 Underdark + Octopath Traveler):
## - Exterior: bruma marina atlántica luminosa.
## - Interior B1..B5: penumbra húmeda azul-verdosa con niebla de profundidad suave y reflejos especulares en charcos.
## - Interior B6: atmósfera volcánica sulfúrica densa en tonos ámbar-ceniza.
func _update_atmosphere_for_camera(blend_alpha: float) -> void:
	if not is_instance_valid(world_env) or world_env.environment == null or not is_instance_valid(camera):
		return
	var env := world_env.environment
	var is_ov := bool(camera.get("is_overview")) if camera.get("is_overview") != null else false
	var in_cave := bool(camera.get("in_interior_cave")) if camera.get("in_interior_cave") != null else false
	var zone_id := str(camera.get("current_zone_id")) if camera.get("current_zone_id") != null else "exterior"

	var target_amb := 0.64
	var target_amb_col := Color(0.32, 0.40, 0.48)
	var target_sun := 1.56
	var target_glow := 0.28
	var target_bloom := 0.04
	var target_fog_col := Color(0.28, 0.40, 0.48)
	var target_fog_energy := 0.62
	var target_fog_dens := 0.14
	# La cámara ortográfica exterior enfoca desde ~240 m: reservar la bruma exclusivamente para el horizonte lejano (73580f6f).
	var target_fog_begin := 264.0
	var target_fog_end := 365.0

	if is_ov:
		target_amb = 0.44
		target_amb_col = Color(0.22, 0.28, 0.35)
		target_sun = 0.84
		target_glow = 0.38
		target_bloom = 0.07
		target_fog_col = Color(0.16, 0.25, 0.32)
		target_fog_energy = 0.65
		target_fog_dens = 0.26
		target_fog_begin = 74.0
		target_fog_end = 240.0
	elif in_cave and zone_id == "b6":
		var b6_vent_open := is_instance_valid(poison_controller) and bool(poison_controller.get("vent_opened"))
		if b6_vent_open:
			# Tras romper el Cristal Naranja: aire despejado y haz potente de luz solar brillante
			target_amb = 0.56
			target_amb_col = Color(0.46, 0.42, 0.34)
			target_sun = 0.72
			target_glow = 0.44
			target_bloom = 0.10
			target_fog_col = Color(0.44, 0.40, 0.30)
			target_fog_energy = 0.45
			target_fog_dens = 0.16
			target_fog_begin = 26.0
			target_fog_end = 88.0
		else:
			target_amb = 0.34
			target_amb_col = Color(0.24, 0.19, 0.17)
			target_sun = 0.26
			target_glow = 0.42
			target_bloom = 0.09
			target_fog_col = Color(0.30, 0.22, 0.11)
			target_fog_energy = 0.86
			target_fog_dens = 0.56
			target_fog_begin = 11.5
			target_fog_end = 44.0
	elif in_cave and zone_id == "b3":
		target_amb = 0.40
		target_amb_col = Color(0.22, 0.27, 0.23)
		target_sun = 0.28
		target_glow = 0.34
		target_bloom = 0.06
		target_fog_col = Color(0.11, 0.17, 0.14)
		target_fog_energy = 0.66
		target_fog_dens = 0.40
		target_fog_begin = 14.0
		target_fog_end = 50.0
	elif in_cave:
		target_amb = 0.38
		target_amb_col = Color(0.18, 0.26, 0.34)
		target_sun = 0.34
		target_glow = 0.40
		target_bloom = 0.08
		target_fog_col = Color(0.08, 0.23, 0.28)
		target_fog_energy = 0.76
		target_fog_dens = 0.42
		target_fog_begin = 15.0
		target_fog_end = 56.0

	env.ambient_light_energy = lerpf(env.ambient_light_energy, target_amb, blend_alpha)
	env.ambient_light_color = env.ambient_light_color.lerp(target_amb_col, blend_alpha)
	env.glow_intensity = lerpf(env.glow_intensity, target_glow, blend_alpha)
	env.glow_bloom = lerpf(env.glow_bloom, target_bloom, blend_alpha)
	env.fog_light_color = env.fog_light_color.lerp(target_fog_col, blend_alpha)
	env.fog_light_energy = lerpf(env.fog_light_energy, target_fog_energy, blend_alpha)
	env.fog_density = lerpf(env.fog_density, target_fog_dens, blend_alpha)
	env.fog_depth_begin = lerpf(env.fog_depth_begin, target_fog_begin, blend_alpha)
	env.fog_depth_end = lerpf(env.fog_depth_end, target_fog_end, blend_alpha)
	if is_instance_valid(sun_light):
		var coast := not in_cave and not is_ov
		var reach := 296.0 if coast else 135.0
		if sun_light.directional_shadow_max_distance != reach:
			sun_light.directional_shadow_max_distance = reach
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if coast else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.light_energy = lerpf(sun_light.light_energy, target_sun, blend_alpha)
	if is_instance_valid(tactical_grid) and tactical_grid.has_method("apply_preferences"):
		tactical_grid.call("apply_preferences")

func _apply_scene_titles() -> void:
	var title := "Las Cuevas de Pleamar"
	var sub := "Capítulo 2 · Isla de las Tempestades"
	if vtt_ui:
		if vtt_ui.get("meta") is Dictionary:
			vtt_ui.meta["title"] = title
			vtt_ui.meta["subtitle"] = sub
		if vtt_ui.get("player_hud"):
			var lbl = vtt_ui.player_hud.get("scene_notice_lbl")
			if lbl is Label:
				(lbl as Label).text = title
		if vtt_ui.get("dm_hud"):
			var hl = vtt_ui.dm_hud.get("hdr_sub_lbl")
			if hl is Label:
				(hl as Label).text = sub
			var dm_r = vtt_ui.dm_hud.get("root") as Node
			if dm_r:
				for ch in dm_r.find_children("*", "Label", true, false):
					var lb := ch as Label
					if lb and lb.text == "El Retiro del Dragón":
						lb.text = title
			var ez = vtt_ui.dm_hud.get("exp_zone_lbl")
			if ez is Label and (ez as Label).text == "Sendero Costero":
				(ez as Label).text = "Costa y Boca de Pleamar"
			var en = vtt_ui.dm_hud.get("exp_note_lbl")
			if en is Label and (en as Label).text.begins_with("Entrada al sendero"):
				(en as Label).text = "Columnas de basalto, marea viva (±3 m) y cámaras micónidas B1–B6."

func _build_dm_pleamar_bar() -> void:
	dm_bar_layer = CanvasLayer.new()
	dm_bar_layer.name = "PleamarDmControlLayer"
	dm_bar_layer.layer = 125
	add_child(dm_bar_layer)

	dm_bar_panel = PanelContainer.new()
	dm_bar_panel.name = "PleamarDmTidePanel"
	dm_bar_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.06, 0.08, 0.11, 0.92), ThemeKit.COL_GOLD, 10, 14, 10))
	dm_bar_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dm_bar_panel.offset_left = 72
	dm_bar_panel.offset_right = -72
	dm_bar_panel.offset_top = -98
	dm_bar_panel.offset_bottom = -10
	dm_bar_layer.add_child(dm_bar_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	dm_bar_panel.add_child(root_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(top_row)

	var title_lbl := ThemeKit.make_label("DM · MAREA:", 13, ThemeKit.COL_GOLD, true)
	top_row.add_child(title_lbl)

	btn_tide_low = Button.new()
	btn_tide_low.name = "BtnTideBajamar"
	btn_tide_low.text = "Bajamar (0 m · Pasarelas)"
	btn_tide_low.pressed.connect(func():
		tide_controller.set_tide(false, false)
		if vtt_ui:
			vtt_ui.notify_mesa("Bajamar: el mar baja 3 m y descubre las pasarelas de basalto de 1,5 m.")
	)
	top_row.add_child(btn_tide_low)

	btn_tide_high = Button.new()
	btn_tide_high.name = "BtnTidePleamar"
	btn_tide_high.text = "Pleamar (+3 m · Inunda B1)"
	btn_tide_high.pressed.connect(func():
		tide_controller.set_tide(true, false)
		if vtt_ui:
			vtt_ui.notify_mesa("Pleamar: el mar sube 3 m e inunda B1; acceso solo en bote o nadando.")
	)
	top_row.add_child(btn_tide_high)

	top_row.add_child(VSeparator.new())

	btn_cutaway = Button.new()
	btn_cutaway.name = "BtnToggleCutaway"
	btn_cutaway.text = str(cutaway_controller.call("get_cutaway_mode_label_es"))
	ThemeKit.style_button(btn_cutaway, "secondary", 6, 10, 4)
	btn_cutaway.add_theme_font_size_override("font_size", 12)
	btn_cutaway.pressed.connect(func():
		cutaway_controller.call("cycle_cutaway_mode")
		btn_cutaway.text = str(cutaway_controller.call("get_cutaway_mode_label_es"))
	)
	top_row.add_child(btn_cutaway)

	btn_cam_mode = Button.new()
	btn_cam_mode.name = "BtnToggleCameraMode"
	btn_cam_mode.text = "Cámara: Auto (Ext/Int)"
	ThemeKit.style_button(btn_cam_mode, "secondary", 6, 10, 4)
	btn_cam_mode.add_theme_font_size_override("font_size", 12)
	btn_cam_mode.pressed.connect(func():
		if camera and camera.has_method("toggle_projection_mode"):
			camera.call("toggle_projection_mode")
			_refresh_camera_mode_button()
	)
	top_row.add_child(btn_cam_mode)

	top_row.add_child(VSeparator.new())

	btn_long_rest = Button.new()
	btn_long_rest.name = "BtnLongRestPoison"
	btn_long_rest.text = "Descanso Largo (CD 13)"
	ThemeKit.style_button(btn_long_rest, "secondary", 6, 8, 4)
	btn_long_rest.add_theme_font_size_override("font_size", 12)
	btn_long_rest.pressed.connect(func():
		if is_instance_valid(poison_controller):
			poison_controller.call("open_long_rest_dialog")
	)
	top_row.add_child(btn_long_rest)

	btn_lesser_rest = Button.new()
	btn_lesser_rest.name = "BtnLesserRestoration"
	btn_lesser_rest.text = "Rest. Menor"
	ThemeKit.style_button(btn_lesser_rest, "secondary", 6, 8, 4)
	btn_lesser_rest.add_theme_font_size_override("font_size", 12)
	btn_lesser_rest.pressed.connect(func():
		if is_instance_valid(poison_controller):
			poison_controller.call("cast_lesser_restoration", "")
	)
	top_row.add_child(btn_lesser_rest)

	btn_b6_vent = Button.new()
	btn_b6_vent.name = "BtnToggleB6Vent"
	btn_b6_vent.text = "Respiradero B6: Cerrado"
	ThemeKit.style_button(btn_b6_vent, "secondary", 6, 8, 4)
	btn_b6_vent.add_theme_font_size_override("font_size", 12)
	btn_b6_vent.pressed.connect(func():
		if is_instance_valid(poison_controller):
			poison_controller.call("set_vent_opened", not bool(poison_controller.get("vent_opened")))
	)
	top_row.add_child(btn_b6_vent)

	btn_phase3_events = MenuButton.new()
	btn_phase3_events.name = "BtnPhase3DmEvents"
	btn_phase3_events.text = "Eventos F3 ▾"
	ThemeKit.style_button(btn_phase3_events, "secondary", 6, 8, 4)
	btn_phase3_events.add_theme_font_size_override("font_size", 12)
	var p3_pop := btn_phase3_events.get_popup()
	p3_pop.add_item("B1 · Iniciar encuentro", 1)
	var advanced := PopupMenu.new()
	advanced.name = "B1Narrative"
	p3_pop.add_child(advanced)
	p3_pop.add_submenu_item("B1 · Narración y cámara",advanced.name,8)
	advanced.add_item("Mostrar al guardián",1)
	var camera_menu := PopupMenu.new()
	camera_menu.name = "ChannelCamera"
	advanced.add_child(camera_menu)
	advanced.add_submenu_item("Cámara",camera_menu.name,91)
	camera_menu.id_pressed.connect(_on_octopus_command)
	var octo_menu := PopupMenu.new()
	octo_menu.name = "OctopusMenu"
	advanced.add_child(octo_menu)
	advanced.add_submenu_item("Animaciones libres · Fuera de combate","OctopusMenu",90)
	advanced.add_separator("Intervenciones del DM · Afectan al mapa")
	advanced.add_item("Golpear la barca",101)
	advanced.add_item("Romper el borde de la rampa",102)
	advanced.add_item("Lanzar un objeto",103)
	advanced.add_item("Barrer la pasarela",104)
	advanced.id_pressed.connect(func(id: int):
		if not vtt_ui or vtt_ui.current_role != "dm": return
		if id == 1: interactables_controller.call("trigger_b1_octopus_ambush",true)
		elif id >= 101: _on_octopus_command(id)
	)
	var index := -1
	for label in ["Asomar medio cuerpo", "Golpe izquierdo", "Golpe derecho", "Doble golpe", "Sumergirse", "Volver al reposo", "Rutinas", "Frente", "Perfil", "Espalda", "Cenital oblicua", "Desde el agua · izquierda", "Desde el agua · derecha", "Desde el agua · pinza doble"]:
		index += 1
		if index in [7,8,9,10]:
			camera_menu.add_item(label,index)
			continue
		if OCTOPUS_COMMANDS[index] == "routine":
			octo_menu.add_check_item(label, index)
		else:
			octo_menu.add_item(label, index)
	octo_menu.add_item("Desde el agua · aplastamiento simultáneo", OCTOPUS_COMMANDS.find("surge"))
	octo_menu.add_item("Replegarse al recibir un golpe", OCTOPUS_COMMANDS.find("recoil"))
	camera_menu.add_item("Girar a la izquierda", OCTOPUS_COMMANDS.find("orbit_left"))
	camera_menu.add_item("Girar a la derecha", OCTOPUS_COMMANDS.find("orbit_right"))
	octo_menu.add_item("Acechar bajo el agua", OCTOPUS_COMMANDS.find("stalk"))
	octo_menu.add_item("Desde el agua · barrido de tres brazos", OCTOPUS_COMMANDS.find("rake"))
	octo_menu.add_item("Desde el agua · cerrar la pinza", OCTOPUS_COMMANDS.find("trap"))
	var targets := PopupMenu.new()
	targets.name = "HeroStrikes"
	octo_menu.add_child(targets)
	for idx in party.size():
		var hero := party[idx]
		_install_hero_reactions(hero)
		var name_label: String = HERO_NAMES.get(hero.char_key,hero.token_name)
		for choice in HERO_STRIKES.size():
			targets.add_item(name_label + " · " + STRIKE_LABELS[choice],idx*HERO_STRIKES.size()+choice)
	targets.id_pressed.connect(_on_hero_strike)
	targets.about_to_popup.connect(func():
		for idx in party.size():
			var ready: bool = npcs_builder.octopus_action.can_target(party[idx])
			for choice in HERO_STRIKES.size():
				targets.set_item_disabled(idx*HERO_STRIKES.size()+choice,not ready)
	)
	octo_menu.add_submenu_item("Ensayar reacciones · Sin tiradas",targets.name)
	if npcs_builder._clips.has("mia-pleamar-hold"):
		_add_rescue_menu(octo_menu)
	p3_pop.about_to_popup.connect(func():
		var action: Node = npcs_builder.octopus_action
		var active: bool = vtt_ui.combat_controller and vtt_ui.combat_controller.rules.active
		p3_pop.set_item_disabled(p3_pop.get_item_index(1),active or not action)
		advanced.set_item_disabled(advanced.get_item_index(90),active)
		advanced.set_item_disabled(advanced.get_item_index(1),active or npcs_builder.octopus_ambushed)
		p3_pop.set_item_disabled(p3_pop.get_item_index(8), not action)
		if action:
			for i in 7:
				octo_menu.set_item_disabled(i, not npcs_builder.octopus_ambushed)
			octo_menu.set_item_disabled(octo_menu.get_item_index(OCTOPUS_COMMANDS.find("recoil")), not npcs_builder.octopus_ambushed)
			octo_menu.set_item_checked(OCTOPUS_COMMANDS.find("routine"), action.routines)
	)
	octo_menu.id_pressed.connect(_on_octopus_command)
	p3_pop.add_item("B2 · Revelar 3 Hongos Violetas", 2)
	p3_pop.add_item("B3 · Disparar enjambre Estirges", 3)
	p3_pop.add_item("B3 · Quemar / destruir Nido", 4)
	p3_pop.add_item("B5 · Cosechar Colmenilla Rubí", 5)
	p3_pop.add_check_item("B5 · Sinensa despierta (mañana tras destruir el cristal naranja)", 7)
	p3_pop.add_item("B6 · Romper Cristal Naranja (Luz solar + Serpiente)", 6)
	p3_pop.id_pressed.connect(_on_dm_phase3_event_selected)
	top_row.add_child(btn_phase3_events)

	btn_phase4_dm = MenuButton.new()
	btn_phase4_dm.name = "BtnPhase4DmTools"
	btn_phase4_dm.text = "Fase 4 DM ▾"
	ThemeKit.style_button(btn_phase4_dm, "secondary", 6, 8, 4)
	btn_phase4_dm.add_theme_font_size_override("font_size", 12)
	var p4_pop := btn_phase4_dm.get_popup()
	p4_pop.add_radio_check_item("Escalado · Nivel 1 (Grupo inicial)", 1)
	p4_pop.add_radio_check_item("Escalado · Nivel 2 (Canon completo)", 2)
	p4_pop.add_separator("Auras y Overlays DM")
	p4_pop.add_check_item("Comprensión · nube 3/6/9 m y enlace 9 m", 10)
	p4_pop.add_check_item("Último auxilio · 72 m", 11)
	p4_pop.add_check_item("Aura · Gas sulfúrico (B6 / B4 oeste)", 12)
	p4_pop.add_check_item("Marcadores 3D de Spawn (B1–B6)", 13)
	p4_pop.add_separator("Colonia")
	p4_pop.add_check_item("Pausar desplazamientos de auxilio",14)
	p4_pop.add_item("Estado de la colonia",15)
	p4_pop.set_item_disabled(p4_pop.get_item_index(15),true)
	p4_pop.about_to_popup.connect(func():
		if vtt_ui.current_role=="dm":
			p4_pop.set_item_checked(p4_pop.get_item_index(14),colony.paused)
			p4_pop.set_item_text(p4_pop.get_item_index(15),colony.report())
		if not is_instance_valid(dm_phase4_controller):
			return
		var tier: int = int(dm_phase4_controller.get("encounter_tier"))
		p4_pop.set_item_checked(p4_pop.get_item_index(1), tier == 1)
		p4_pop.set_item_checked(p4_pop.get_item_index(2), tier == 2)
		p4_pop.set_item_checked(p4_pop.get_item_index(10), bool(dm_phase4_controller.call("get_aura_enabled", "rapport")))
		p4_pop.set_item_checked(p4_pop.get_item_index(11), bool(dm_phase4_controller.call("get_aura_enabled", "distress")))
		p4_pop.set_item_checked(p4_pop.get_item_index(12), bool(dm_phase4_controller.call("get_aura_enabled", "sulfur")))
		p4_pop.set_item_checked(p4_pop.get_item_index(13), bool(dm_phase4_controller.call("get_aura_enabled", "markers")))
	)
	p4_pop.id_pressed.connect(_on_dm_phase4_tool_selected)
	top_row.add_child(btn_phase4_dm)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 6)
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(bot_row)

	lbl_tide_status = ThemeKit.make_label("", 12, ThemeKit.COL_HEADING)
	bot_row.add_child(lbl_tide_status)
	bot_row.add_child(VSeparator.new())

	var cam_order := [
		["exterior", "Exterior"],
		["b1", "B1 Canal"],
		["b2", "B2 Granja"],
		["b3", "B3 Despensa"],
		["b4", "B4 Círculo"],
		["b5", "B5 Santuario"],
		["b6", "B6 Cristal"],
		["overview", "General"],
	]
	for item in cam_order:
		var pid: String = item[0]
		var b := Button.new()
		b.text = item[1]
		ThemeKit.style_button(b, "secondary", 5, 8, 3)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func(): apply_camera_preset(pid, false))
		bot_row.add_child(b)

	lbl_zone_readout = ThemeKit.make_label("", 12, Color(0.75, 0.84, 0.90))
	bot_row.add_child(lbl_zone_readout)

func _on_camera_interior_mode_changed(_in_cave: bool, _zone_id: String, _persp: bool) -> void:
	_refresh_camera_mode_button()

func _refresh_camera_mode_button() -> void:
	if not is_instance_valid(btn_cam_mode) or not is_instance_valid(camera):
		return
	var ov_mode: String = str(camera.get("camera_mode_override")) if camera.get("camera_mode_override") != null else "auto"
	var persp_on: bool = bool(camera.get("interior_perspective_active")) if camera.get("interior_perspective_active") != null else false
	match ov_mode:
		"interior_perspective":
			btn_cam_mode.text = "Cámara: Persp. Interior"
		"ortho_25d":
			btn_cam_mode.text = "Cámara: Orto 2.5D"
		_:
			btn_cam_mode.text = "Cámara: Auto (%s)" % ("3D Int." if persp_on else "2.5D Ext.")

func _on_vtt_role_changed(_new_role: String) -> void:
	_apply_scene_titles()
	_sync_dm_bar_visibility()

func _sync_dm_bar_visibility() -> void:
	if not is_instance_valid(dm_bar_layer):
		return
	var is_dm := vtt_ui != null and vtt_ui.current_role == "dm" and not _cli_hide_ui
	dm_bar_layer.visible = is_dm

# Una ficha recolocada por el DM puede conservar is_on_floor() de su casilla
# anterior. Solo corregir la caída sin apoyo en el canal, nunca un salto o asiento.
func _physics_process(delta: float) -> void:
	if not is_instance_valid(tactical_environment): return
	var sea: float = cave_builder.current_sea_level_y
	for hero in party:
		if not is_instance_valid(hero) or hero.is_jumping or hero.is_transitioning or hero.has_meta("b1_grapple"): continue
		if hero.has_meta("rowboat_pose") or hero.has_meta("prop_seat_pos") or hero.has_meta("_jump_plan"): continue
		var pos := hero.global_position
		if pos.y<=sea-0.44 or pos.y>sea+1.25 or hero.aquatic.wants_dive: continue
		var cell := PleamarStruct.world_to_cell(pos)
		if PleamarStruct.get_cell_kind(cell.x,cell.y)!=PleamarStruct.CellKind.B1_CHANNEL: continue
		if cave_builder.rowboat_present:
			var aboard: Vector3 = cave_builder.rowboat_node.to_local(pos)
			if absf(aboard.x)<2.35 and absf(aboard.z)<0.88: continue
		if tactical_environment._query_pleamar_floor_y(pos)>=sea-0.4: continue
		hero.global_position.y = move_toward(pos.y,sea-0.46,delta*3.2)

func _on_tide_changed(_is_high: bool, _water_y: float, _tide_id: String) -> void:
	_refresh_tide_ui()

func _on_poison_state_changed(_poisoned_ids: Array[String], _vent_open: bool) -> void:
	_refresh_poison_dm_buttons()

func get_tactical_environment() -> Node3D:
	return tactical_environment

func _install_hero_reactions(hero: Node3D) -> void:
	var key: String = {"cleric":"mia","wizard":"mike","rogue":"maria"}.get(hero.char_key,"")
	for reaction in ["brace","stagger","evade","sweep","grip","hold","struggle","haul","recover"]:
		var id := key + "-pleamar-" + str(reaction)
		var entry: Dictionary = npcs_builder._clips.get(id,{})
		if entry.is_empty() or hero.char_profile.clips.has(entry.action):
			continue
		var frames := preload("res://characters/registry.gd")._animation_frames(entry)
		if frames.size() != entry.runtimeFrames.size():
			continue
		var clip := {"frames":frames,"fps":entry.fps,"loop":false,"modular_definition":id,"drawn_motion":true}
		hero.char_profile.clips[entry.action] = clip
		var reverse := clip.duplicate()
		reverse.flip_h = true
		var views := {entry.direction:clip}
		for dir in entry.directionAliases:
			views[dir] = reverse if entry.directionAliases[dir] else clip
		hero.char_profile.dir_states[entry.action] = views

func _add_rescue_menu(parent: PopupMenu) -> void:
	var menu := PopupMenu.new()
	menu.name = "ChannelRescue"
	parent.add_child(menu)
	parent.add_submenu_item("Variante opcional · Agarre y rescate",menu.name)
	for idx in party.size():
		menu.add_item("Atrapar a " + str(HERO_NAMES.get(party[idx].char_key,party[idx].token_name)),idx)
	menu.add_item("Apretar la presa",13)
	menu.add_item("Arrastrar bajo el agua",10)
	menu.add_item("Forcejear",11)
	menu.add_item("Liberarse y volver a la orilla",12)
	menu.add_item("Soltar de golpe por daño",14)
	for idx in party.size():
		menu.add_item("Rescatar con " + str(HERO_NAMES.get(party[idx].char_key,party[idx].token_name)),20+idx)
	menu.add_item("Cancelar y restituir posiciones",30)
	menu.about_to_popup.connect(func():
		for i in menu.item_count:
			menu.set_item_disabled(i,not npcs_builder.octopus_action.can_grapple_command(menu.get_item_id(i)))
	)
	menu.id_pressed.connect(func(id: int):
		if vtt_ui and vtt_ui.current_role=="dm" and not vtt_ui.combat_controller.rules.active:
			npcs_builder.octopus_action.grapple_command(id)
	)

func _on_hero_strike(id: int) -> void:
	if vtt_ui and vtt_ui.combat_controller and vtt_ui.combat_controller.rules.active: return
	if not vtt_ui or vtt_ui.current_role != "dm" or id < 0 or id >= party.size()*HERO_STRIKES.size():
		return
	var hero := party[floori(float(id)/HERO_STRIKES.size())]
	npcs_builder.octopus_action.attack_hero(hero,HERO_STRIKES[id%HERO_STRIKES.size()])

func _on_octopus_command(id: int) -> void:
	if not vtt_ui or vtt_ui.current_role != "dm":
		return
	if id in [101, 102, 103, 104] and is_instance_valid(tactical_environment):
		tactical_environment.call("attack_from_water", id)
		return
	if id < 0 or id >= OCTOPUS_COMMANDS.size():
		return
	var action: Node = npcs_builder.octopus_action
	if not action:
		return
	var cmd: String = OCTOPUS_COMMANDS[id]
	if vtt_ui.combat_controller and vtt_ui.combat_controller.rules.active and cmd not in ["front","side","rear","high","orbit_left","orbit_right"]: return
	if cmd in ["deep_left", "deep_right", "pincer", "surge", "stalk", "rake", "trap"] and not npcs_builder.octopus_ambushed:
		interactables_controller.call("trigger_b1_octopus_ambush", true, true)
	action.command(cmd)

func encounter_reinforcements(ids: Array) -> Array:
	if "pleamar_b1_octopus" in ids and dm_phase4_controller.encounter_tier==2:
		return npcs_builder.b1_reinforcements()
	return []

func _on_dm_phase3_event_selected(id: int) -> void:
	if not vtt_ui or vtt_ui.current_role != "dm": return
	if not is_instance_valid(interactables_controller):
		return
	match id:
		1:
			var cc = vtt_ui.combat_controller
			if not cc or cc.rules.active: return
			var act = npcs_builder.octopus_action
			if act and act.state=="duel": act.command("rest")
			interactables_controller.call("trigger_b1_octopus_ambush",true)
			var enemy: String = cc._ensure_pleamar_npc_registered(npcs_builder.octopus_node)
			var participants := [enemy]
			for key in cc.rules.actors:
				if cc.rules.actors[key].kind=="player" and not cc.rules.actors[key].defeated: participants.append(key)
			cc.show_roster(participants)
		2: interactables_controller.call("reveal_violet_fungus", 0, true)
		3: interactables_controller.call("trigger_b3_stirge_swarm", "orden del DM")
		4: interactables_controller.call("destroy_stirge_nest", true)
		5: interactables_controller.call("harvest_ruby_morel")
		6: interactables_controller.call("shatter_orange_crystal")
		7:
			if not vtt_ui or vtt_ui.current_role != "dm":
				return
			npcs_builder.call("set_sinensa_recovered", not npcs_builder.sinensa_recovered)
			var popup := btn_phase3_events.get_popup()
			popup.set_item_checked(popup.get_item_index(7), npcs_builder.sinensa_recovered)

func _on_dm_phase4_tool_selected(id: int) -> void:
	if not is_instance_valid(dm_phase4_controller):
		return
	match id:
		1: dm_phase4_controller.call("set_encounter_tier", 1, false)
		2: dm_phase4_controller.call("set_encounter_tier", 2, false)
		10: dm_phase4_controller.call("set_aura_enabled", "rapport", not bool(dm_phase4_controller.call("get_aura_enabled", "rapport")))
		11: dm_phase4_controller.call("set_aura_enabled", "distress", not bool(dm_phase4_controller.call("get_aura_enabled", "distress")))
		12: dm_phase4_controller.call("set_aura_enabled", "sulfur", not bool(dm_phase4_controller.call("get_aura_enabled", "sulfur")))
		14: colony.paused=not colony.paused
		13: dm_phase4_controller.call("set_aura_enabled", "markers", not bool(dm_phase4_controller.call("get_aura_enabled", "markers")))

func _refresh_poison_dm_buttons() -> void:
	if not is_instance_valid(poison_controller):
		return
	var vent_open: bool = bool(poison_controller.get("vent_opened"))
	var poisoned: Array = poison_controller.call("get_poisoned_actor_ids")
	if is_instance_valid(btn_b6_vent):
		btn_b6_vent.text = "Respiradero B6: Abierto" if vent_open else "Respiradero B6: Cerrado"
		ThemeKit.style_button(btn_b6_vent, "primary" if vent_open else "secondary", 6, 8, 4)
		btn_b6_vent.add_theme_font_size_override("font_size", 12)
	if is_instance_valid(btn_lesser_rest):
		btn_lesser_rest.text = "Rest. Menor (%d)" % poisoned.size() if not poisoned.is_empty() else "Rest. Menor"
		ThemeKit.style_button(btn_lesser_rest, "primary" if not poisoned.is_empty() else "secondary", 6, 8, 4)
		btn_lesser_rest.add_theme_font_size_override("font_size", 12)

func _refresh_tide_ui() -> void:
	if not is_instance_valid(tide_controller):
		return
	var high: bool = bool(tide_controller.get("is_high_tide"))
	if is_instance_valid(btn_tide_low):
		ThemeKit.style_button(btn_tide_low, "secondary" if high else "primary", 6, 10, 4)
		btn_tide_low.add_theme_font_size_override("font_size", 12)
	if is_instance_valid(btn_tide_high):
		ThemeKit.style_button(btn_tide_high, "primary" if high else "secondary", 6, 10, 4)
		btn_tide_high.add_theme_font_size_override("font_size", 12)
	if is_instance_valid(lbl_tide_status):
		lbl_tide_status.text = str(tide_controller.call("get_status_summary_es"))

func _process(delta: float) -> void:
	_update_atmosphere_for_camera(clampf(delta * 4.5, 0.0, 1.0))
	if is_instance_valid(lbl_zone_readout) and is_instance_valid(player) and dm_bar_layer and dm_bar_layer.visible:
		var z := PleamarStruct.get_zone_at(player.global_position)
		var cell := PleamarStruct.world_to_cell(player.global_position)
		var mode_s := "3D" if (camera and bool(camera.get("interior_perspective_active"))) else "2.5D"
		lbl_zone_readout.text = " · [%s · %s | %d,%d | y=%.1fm]" % [str(z.get("id", "ext")).to_upper(), mode_s, cell.x, cell.y, player.global_position.y]

func _unhandled_input(event: InputEvent) -> void:
	var Prefs = preload("res://player/player_preferences.gd")
	if Prefs.is_capturing_key():
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var ek := event as InputEventKey
		if ek.ctrl_pressed or ek.alt_pressed or ek.meta_pressed:
			return
		var kc := ek.keycode
		if Prefs.matches_key("party_1", kc):
			select_party_member(0)
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("party_2", kc):
			select_party_member(1)
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("party_3", kc):
			select_party_member(2)
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("party_next", kc):
			select_party_member(active_party_idx + 1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_M and vtt_ui and vtt_ui.current_role == "dm":
			tide_controller.toggle_tide(false)
			get_viewport().set_input_as_handled()
		elif kc == KEY_L and vtt_ui and vtt_ui.current_role == "dm" and is_instance_valid(poison_controller):
			poison_controller.call("open_long_rest_dialog")
			get_viewport().set_input_as_handled()

func _run_capture_shot_and_quit(out_path: String) -> void:
	for _i in range(10):
		await get_tree().process_frame
	await _save_viewport_png(out_path)
	get_tree().quit()

func _set_manual_camera(focus: Vector3, dist: float, pitch: float, yaw: float, in_cave: bool, zone_id: String, is_ov: bool = false) -> void:
	if not camera:
		return
	camera.set("is_overview", is_ov)
	camera.set("is_following", false)
	camera.set("in_interior_cave", in_cave)
	camera.set("current_zone_id", zone_id)
	camera.set("_last_inside_zone", in_cave)
	camera.set("_interior_initialized", true)
	camera.set("target_focus", focus)
	camera.set("focus_point", focus)
	camera.set("target_distance", dist)
	camera.set("current_distance", dist)
	camera.set("target_pitch", pitch)
	camera.set("current_pitch", pitch)
	camera.set("target_yaw", yaw)
	camera.set("current_yaw", yaw)
	if camera.has_method("_sync_projection_and_framing"):
		camera.call("_sync_projection_and_framing", true)
	if camera.has_method("update_camera_transform"):
		camera.call("update_camera_transform")
	cutaway_controller.call("apply_cutaway_immediate")
	_update_atmosphere_for_camera(1.0)

## Captura las 6 evidencias exactas de Dungeons Review (1600x900) + todas las cámaras de Fase 2 HD-2D + benchmark MX350
func _run_capture_phase2_and_reviews_and_quit(out_dir: String) -> void:
	var abs_dir := out_dir
	if out_dir.begins_with("res://") or out_dir.begins_with("user://"):
		abs_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	for _i in range(10):
		await get_tree().process_frame

	var mia := get_node_or_null("PlayerToken") as Node3D
	var mike := get_node_or_null("WizardToken") as Node3D
	if vtt_ui:
		vtt_ui.set_role("player")
	_apply_scene_titles()
	_sync_dm_bar_visibility()
	tide_controller.set_tide(false, true)
	cutaway_controller.call("set_cutaway_mode", "room_by_room", true)
	if camera and camera.has_method("set_camera_mode_override"):
		camera.call("set_camera_mode_override", "auto")

	# --- 6 CAPTURAS EXACTAS PARA LAS 6 FICHAS DE DUNGEONS REVIEW (1600x900) ---
	# 1. ff1451b0: Continuación escénica izquierda (Mike en Exit_Back_Pleamar_High)
	if mike:
		mike.global_position = Vector3(-35.2, 9.25, 5.35)
		select_party_member(2, false)
	_set_manual_camera(Vector3(-38.0, 10.1, 5.35), 32.0, 21.0, 0.0, false, "exterior")
	for _f in range(10):
		await get_tree().process_frame
	await _save_viewport_jpg(abs_dir.path_join("review_ff1451b0.jpg"))

	# 2. 439ddcc5: Camino costero NW continuo sin charcos/muescas
	if mike:
		mike.global_position = Vector3(-9.8, 0.62, 21.65)
	_set_manual_camera(Vector3(-9.8, 1.48, 21.65), 14.5, 21.0, 0.0, false, "exterior")
	for _f in range(10):
		await get_tree().process_frame
	await _save_viewport_jpg(abs_dir.path_join("review_439ddcc5.jpg"))

	# 3. c3313b40: Escalera exterior SE ensanchada y despejada (Mia pasando holgadamente)
	if mia:
		mia.global_position = PleamarStruct.cell_to_world(38.8, 37.8, 3.15)
		select_party_member(0, false)
	_set_manual_camera(PleamarStruct.cell_to_world(39.4, 37.8, 3.8), 20.0, 21.0, 15.0, false, "exterior")
	for _f in range(10):
		await get_tree().process_frame
	await _save_viewport_jpg(abs_dir.path_join("review_c3313b40.jpg"))

	# 4. a9b9bed5: Túnel B2<->B3 con detección 100% interior (un paso a la derecha en col 36, row 25)
	if mia:
		mia.global_position = PleamarStruct.cell_to_world(36.2, 25.3, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	_set_manual_camera(PleamarStruct.cell_to_world(36.2, 25.3, 4.1), 19.5, 45.0, 0.0, true, "b3")
	for _f in range(10):
		await get_tree().process_frame
	await _save_viewport_jpg(abs_dir.path_join("review_a9b9bed5.jpg"))

	# 5. 60b44b5e: Revelado sala por sala en B4 (solo B4 abierta + 6 cúmulos gigantes verde-cian; B2/B5 cerradas)
	if mia:
		mia.global_position = PleamarStruct.cell_to_world(29.2, 11.8, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	_set_manual_camera(PleamarStruct.cell_to_world(29.2, 11.8, 4.1), 19.5, 46.0, 0.0, true, "b4")
	for _f in range(10):
		await get_tree().process_frame
	await _save_viewport_jpg(abs_dir.path_join("review_60b44b5e.jpg"))

	# 6. ef406039: B6 sin recorte innecesario en muro oeste + rocas naturales elevadas + Fase 2 (humo + cristales)
	if mia:
		mia.global_position = PleamarStruct.cell_to_world(11.4, 14.0, PleamarStruct.ELEV_CAVE_MAIN + 0.06)
	_set_manual_camera(PleamarStruct.cell_to_world(10.8, 13.8, 4.3), 20.5, 45.0, 8.0, true, "b6")
	for _f in range(12):
		await get_tree().process_frame
	await _save_viewport_jpg(abs_dir.path_join("review_ef406039.jpg"))

	# --- CAPTURAS SHOWCASE DE FASE 2 HD-2D (TODOS LOS BIOMAS) ---
	if mia:
		mia.global_position = PleamarStruct.cell_to_world(24.8, 35.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08)
	if mike:
		mike.global_position = PleamarStruct.cell_to_world(22.6, 34.8, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08)

	var p2_shots := [
		{"file": "p2_01_exterior_b1_esporas_arcoiris.png", "preset": "exterior", "role": "player", "cut": "room_by_room"},
		{"file": "p2_02_b1_interior_multicolor.png", "preset": "b1", "role": "player", "cut": "room_by_room"},
		{"file": "p2_03_b2_bosque_hongos_cascada.png", "preset": "b2", "role": "player", "cut": "room_by_room"},
		{"file": "p2_04_b3_despensa_nido_estirges.png", "preset": "b3", "role": "player", "cut": "room_by_room"},
		{"file": "p2_05_b4_circulo_6_cumulos.png", "preset": "b4", "role": "player", "cut": "room_by_room"},
		{"file": "p2_06_b5_santuario_colmenilla_rubi.png", "preset": "b5", "role": "player", "cut": "room_by_room"},
		{"file": "p2_07_b6_humo_cristales_naranja.png", "preset": "b6", "role": "player", "cut": "room_by_room"},
		{"file": "p2_08_continuacion_este_costa.png", "preset": "east_cont", "role": "player", "cut": "room_by_room"},
		{"file": "p2_09_overview_todos_biomas.png", "preset": "overview", "role": "dm", "cut": "all_open"},
	]
	for sh in p2_shots:
		if vtt_ui:
			vtt_ui.set_role(str(sh["role"]))
		_apply_scene_titles()
		_sync_dm_bar_visibility()
		cutaway_controller.call("set_cutaway_mode", str(sh["cut"]), true)
		if str(sh["preset"]) == "east_cont":
			_set_manual_camera(Vector3(34.0, 9.2, 28.5), 34.0, 21.0, 0.0, false, "exterior")
		else:
			apply_camera_preset(str(sh["preset"]), true)
		for _fx in range(12):
			await get_tree().process_frame
		await _save_viewport_png(abs_dir.path_join(str(sh["file"])))

	# Benchmark real GPU Forward+ en interior B2 (bosque denso + cascada + partículas + glow HDR)
	if vtt_ui:
		vtt_ui.set_role("player")
	_sync_dm_bar_visibility()
	cutaway_controller.call("set_cutaway_mode", "room_by_room", true)
	apply_camera_preset("b2", true)
	for _warm in range(20):
		await get_tree().process_frame
	var frame_ms_samples: Array[float] = []
	for _b in range(60):
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		frame_ms_samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	frame_ms_samples.sort()
	var sum_ms := 0.0
	for v in frame_ms_samples:
		sum_ms += v
	var avg_ms := sum_ms / maxf(1.0, float(frame_ms_samples.size()))
	var p50_ms := frame_ms_samples[int(float(frame_ms_samples.size()) * 0.50)]
	var p95_ms := frame_ms_samples[mini(frame_ms_samples.size() - 1, int(float(frame_ms_samples.size()) * 0.95))]
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	print("PLEAMAR_PHASE2_PERF_MX350 p50_fps=%.1f avg_ms=%.2f p50_ms=%.2f p95_ms=%.2f draws=%d prims=%d vram_mb=%.1f" % [
		1000.0 / maxf(0.1, p50_ms), avg_ms, p50_ms, p95_ms, draws, prims, vram_mb
	])

	get_tree().quit()

func _save_viewport_png(out_path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		var abs_path := out_path
		if out_path.begins_with("res://") or out_path.begins_with("user://"):
			abs_path = ProjectSettings.globalize_path(out_path)
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		var err := img.save_png(abs_path)
		print("CAPTURE_SAVED=", abs_path, " ERR=", err)

func _save_viewport_jpg(out_path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		var abs_path := out_path
		if out_path.begins_with("res://") or out_path.begins_with("user://"):
			abs_path = ProjectSettings.globalize_path(out_path)
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		var err := img.save_jpg(abs_path, 0.92)
		print("CAPTURE_SAVED=", abs_path, " ERR=", err, " SIZE=", img.get_width(), "x", img.get_height())
