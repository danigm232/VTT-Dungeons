class_name PleamarMainController
extends Node3D

## Controlador principal del mapa 3D HD-2D de Las Cuevas de Pleamar (Capítulo 2 · Stormwreck Isle).
## Integra geometría modular de basalto hexagonal, Sistema de Mareas con Toggle DM (Pleamar / Bajamar),
## cuadrícula táctica de 1,5 m reactiva a la marea, cámara táctica 2.5D con tilt-shift sutil,
## party (Mía, Trinity, Mike) con natación automática en B1 e interfaces DM / Jugador / Proyector.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const CaveBuilderScript = preload("res://scripts/pleamar/pleamar_cave_builder.gd")
const TideCtrlScript = preload("res://scripts/pleamar/pleamar_tide_controller.gd")
const CutawayCtrlScript = preload("res://scripts/pleamar/pleamar_cutaway_controller.gd")
const GridOverlayScript = preload("res://scripts/pleamar/pleamar_grid_overlay.gd")
const LedgeClimbScript = preload("res://scripts/pleamar/pleamar_ledge_climb.gd")
const VttRoleUi = preload("res://scripts/vtt_role_ui.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

@export var scene_kind: String = "pleamar_coves"

@onready var camera: Camera3D = get_node_or_null("TacticalCamera") as Camera3D

var cave_builder: Node3D
var tide_controller: Node
var cutaway_controller: Node
var tactical_grid: Node3D
var ledge_climb: Node
var vtt_ui: VttRoleUi

var party: Array[Node3D] = []
var active_party_idx: int = 0
var player: Node3D = null

# Barra rápida exclusiva del DM para Mareas (Pleamar/Bajamar), Corte 2.5D y Cámaras B1-B6
var dm_bar_layer: CanvasLayer
var dm_bar_panel: PanelContainer
var btn_tide_low: Button
var btn_tide_high: Button
var btn_cutaway: Button
var lbl_tide_status: Label
var lbl_zone_readout: Label

var _cli_capture_shot: String = ""
var _cli_capture_suite: String = ""
var _cli_tide: String = ""
var _cli_preset: String = ""
var _cli_hide_ui: bool = false

func _ready() -> void:
	set_meta("map_bounds_xz", PleamarStruct.get_map_bounds_xz())
	_parse_cli_args()

	# 1. Construir geometría 3D completa de Fase 1
	cave_builder = CaveBuilderScript.new()
	cave_builder.name = "PleamarCaveBuilder"
	add_child(cave_builder)
	cave_builder.build_all()

	_build_phase1_blockout_lights()

	# 2. Cuadrícula táctica caminable (1 casilla = 1,5 m) conectada automáticamente con VttRoleUi ("TacticalGrid")
	tactical_grid = GridOverlayScript.new()
	tactical_grid.name = "TacticalGrid"
	add_child(tactical_grid)

	# 3. Vincular tokens de los 3 héroes con el constructor acuático/mareal
	_collect_party()

	# 4. Sistema de Mareas (Pleamar / Bajamar) y Cutaway HD-2D + Tilt-Shift
	tide_controller = TideCtrlScript.new()
	tide_controller.name = "PleamarTideController"
	add_child(tide_controller)
	tide_controller.tide_changed.connect(_on_tide_changed)
	tide_controller.setup(cave_builder, tactical_grid, party)
	if _cli_tide in ["high", "pleamar"]:
		tide_controller.set_tide(true, true)
	elif _cli_tide in ["low", "bajamar"]:
		tide_controller.set_tide(false, true)

	cutaway_controller = CutawayCtrlScript.new()
	cutaway_controller.name = "PleamarCutawayController"
	add_child(cutaway_controller)

	# 5. Rol inicial e interfaces VTT (DM / Jugador / Proyector)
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

	if camera and "_overview_points" in camera:
		var env_pts: Array[Vector3] = [
			Vector3(-40.5, -1.0, -30.0),
			Vector3(42.0, -1.0, -30.0),
			Vector3(-40.5, 16.0, 31.5),
			Vector3(42.0, 16.0, 31.5),
		]
		camera.set("_overview_points", env_pts)

	cutaway_controller.setup(camera, cave_builder, player)

	vtt_ui = VttRoleUi.new()
	vtt_ui.name = "VttRoleUi"
	vtt_ui.configure_initial(initial_role, initial_projector_ready, not _cli_hide_ui)
	vtt_ui.role_changed.connect(_on_vtt_role_changed)
	add_child(vtt_ui)
	_apply_scene_titles()

	_build_dm_pleamar_bar()
	_sync_dm_bar_visibility()
	_refresh_tide_ui()

	ledge_climb = LedgeClimbScript.new()
	ledge_climb.name = "PleamarLedgeClimb"
	add_child(ledge_climb)
	ledge_climb.call("setup", tide_controller, vtt_ui, party, player, _cli_hide_ui)

	if has_pending_spawn and mt.has_method("apply_pending_spawn"):
		mt.apply_pending_spawn(self, party, camera)
	elif not _cli_preset.is_empty():
		apply_camera_preset(_cli_preset, true)
	else:
		apply_camera_preset("exterior", true)

	if not _cli_capture_suite.is_empty():
		call_deferred("_run_capture_suite_and_quit", _cli_capture_suite)
	elif not _cli_capture_shot.is_empty():
		call_deferred("_run_capture_shot_and_quit", _cli_capture_shot)

func _parse_cli_args() -> void:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--capture-shot="):
			_cli_capture_shot = arg.trim_prefix("--capture-shot=")
		elif arg.begins_with("--capture-pleamar-suite="):
			_cli_capture_suite = arg.trim_prefix("--capture-pleamar-suite=")
		elif arg.begins_with("--tide="):
			_cli_tide = arg.trim_prefix("--tide=").to_lower()
		elif arg.begins_with("--preset="):
			_cli_preset = arg.trim_prefix("--preset=").to_lower()
		elif arg == "--hide-ui":
			_cli_hide_ui = true

func _build_phase1_blockout_lights() -> void:
	# Iluminación base neutra de lectura arquitectónica para revisar volúmenes y desniveles en Fase 1
	# (En Fase 2 se sustituirá/ampliará con la dirección de arte bioluminiscente, niebla sulfúrica y cristal naranja).
	var rig := Node3D.new()
	rig.name = "Phase1BlockoutLighting"
	add_child(rig)

	var specs := [
		{"name": "Fill_B1_Tunnel", "col": 34.5, "row": 32.5, "y": 6.2, "range": 18.0, "energy": 1.15, "color": Color(0.56, 0.78, 0.88)},
		{"name": "Fill_B2_Lower", "col": 44.5, "row": 23.5, "y": 9.5, "range": 22.0, "energy": 1.35, "color": Color(0.68, 0.84, 0.90)},
		{"name": "Fill_B2_Upper", "col": 45.4, "row": 16.0, "y": 11.2, "range": 16.0, "energy": 1.25, "color": Color(0.72, 0.88, 0.94)},
		{"name": "Fill_B3_Larder", "col": 28.2, "row": 24.2, "y": 7.4, "range": 15.0, "energy": 1.05, "color": Color(0.80, 0.72, 0.66)},
		{"name": "Fill_B4_Circle", "col": 29.2, "row": 11.8, "y": 7.8, "range": 18.0, "energy": 1.25, "color": Color(0.62, 0.88, 0.82)},
		{"name": "Fill_B5_Sanctuary", "col": 39.0, "row": 4.6, "y": 7.6, "range": 13.0, "energy": 1.15, "color": Color(0.84, 0.68, 0.86)},
		{"name": "Fill_B6_Crystal", "col": 11.2, "row": 13.8, "y": 7.6, "range": 19.0, "energy": 1.25, "color": Color(0.94, 0.72, 0.54)},
	]
	for sp in specs:
		var omni := OmniLight3D.new()
		omni.name = str(sp["name"])
		omni.position = PleamarStruct.cell_to_world(float(sp["col"]), float(sp["row"]), float(sp["y"]))
		omni.omni_range = float(sp["range"])
		omni.omni_attenuation = 1.35
		omni.light_energy = float(sp["energy"])
		omni.light_color = sp["color"]
		omni.shadow_enabled = false # Cero sobrecoste de shadow atlas en MX350 para luces de relleno
		rig.add_child(omni)

func _collect_party() -> void:
	party.clear()
	var default_positions := [
		PleamarStruct.cell_to_world(27.0, 34.2, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08),
		PleamarStruct.cell_to_world(29.0, 33.5, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08),
		PleamarStruct.cell_to_world(24.6, 34.9, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08),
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
	if camera:
		camera.set("target", player)
		if focus_camera and camera.has_method("set_target_character"):
			camera.set_target_character(player)
	if vtt_ui and vtt_ui.has_method("sync_selected_actor_from_party_index"):
		vtt_ui.call("sync_selected_actor_from_party_index", active_party_idx)

func apply_camera_preset(preset_id: String, instant: bool = false) -> void:
	if not camera:
		return
	var presets := PleamarStruct.get_camera_presets()
	if not presets.has(preset_id):
		return
	var p: Dictionary = presets[preset_id]
	camera.set("is_overview", preset_id == "overview")
	camera.set("is_following", false)
	camera.set("target_focus", p["target"])
	camera.set("target_distance", float(p["distance"]))
	camera.set("target_pitch", float(p["pitch"]))
	camera.set("target_yaw", float(p["yaw"]))
	if instant:
		camera.set("focus_point", p["target"])
		camera.set("current_distance", float(p["distance"]))
		camera.set("current_pitch", float(p["pitch"]))
		camera.set("current_yaw", float(p["yaw"]))
		if camera.has_method("update_camera_transform"):
			camera.call("update_camera_transform")

func _apply_scene_titles() -> void:
	var title := "Las Cuevas de Pleamar"
	if vtt_ui:
		if vtt_ui.get("meta") is Dictionary:
			vtt_ui.meta["title"] = title
		if vtt_ui.get("player_hud"):
			var lbl = vtt_ui.player_hud.get("scene_notice_lbl")
			if lbl is Label:
				(lbl as Label).text = title
		if vtt_ui.get("dm_hud"):
			var tl = vtt_ui.dm_hud.get("hdr_title_lbl")
			if tl is Label:
				(tl as Label).text = title
			var hl = vtt_ui.dm_hud.get("hdr_sub_lbl")
			if hl is Label:
				(hl as Label).text = "Capítulo 2 · Isla de las Tempestades"

func _build_dm_pleamar_bar() -> void:
	dm_bar_layer = CanvasLayer.new()
	dm_bar_layer.name = "PleamarDmControlLayer"
	dm_bar_layer.layer = 125
	add_child(dm_bar_layer)

	dm_bar_panel = PanelContainer.new()
	dm_bar_panel.name = "PleamarDmTidePanel"
	dm_bar_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.06, 0.08, 0.11, 0.92), ThemeKit.COL_GOLD, 10, 14, 10))
	dm_bar_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dm_bar_panel.offset_left = 180
	dm_bar_panel.offset_right = -180
	# Evitar solapamiento con el botón "Subir al bordillo" en DM
	dm_bar_panel.offset_top = -94
	dm_bar_panel.offset_bottom = -12
	dm_bar_layer.add_child(dm_bar_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	dm_bar_panel.add_child(root_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(top_row)

	var title_lbl := ThemeKit.make_label("DM · MAREA EN CUEVAS DE PLEAMAR:", 13, ThemeKit.COL_GOLD, true)
	top_row.add_child(title_lbl)

	btn_tide_low = Button.new()
	btn_tide_low.name = "BtnTideBajamar"
	btn_tide_low.text = "Bajamar (-3 m · Pasarelas libres)"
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
	btn_cutaway.text = "Vista: Corte 2.5D"
	ThemeKit.style_button(btn_cutaway, "secondary", 6, 10, 4)
	btn_cutaway.add_theme_font_size_override("font_size", 13)
	btn_cutaway.pressed.connect(func():
		var next_full: bool = not bool(cutaway_controller.get("full_walls_preview"))
		cutaway_controller.call("set_full_walls_preview", next_full)
		btn_cutaway.text = "Vista: Muros Completos" if next_full else "Vista: Corte 2.5D"
	)
	top_row.add_child(btn_cutaway)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 6)
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(bot_row)

	lbl_tide_status = ThemeKit.make_label("", 12, ThemeKit.COL_HEADING)
	bot_row.add_child(lbl_tide_status)
	bot_row.add_child(VSeparator.new())

	var cam_Order := [
		["exterior", "Exterior"],
		["b1", "B1 Entrada"],
		["b2", "B2 Granja (2 Niv.)"],
		["b3", "B3 Despensa"],
		["b4", "B4 Círculo"],
		["b5", "B5 Santuario"],
		["b6", "B6 Cristal"],
		["overview", "General"],
	]
	for item in cam_Order:
		var pid: String = item[0]
		var b := Button.new()
		b.text = item[1]
		ThemeKit.style_button(b, "secondary", 5, 8, 3)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func(): apply_camera_preset(pid, false))
		bot_row.add_child(b)

	lbl_zone_readout = ThemeKit.make_label("", 12, Color(0.75, 0.84, 0.90))
	bot_row.add_child(lbl_zone_readout)

func _on_vtt_role_changed(_new_role: String) -> void:
	_sync_dm_bar_visibility()

func _sync_dm_bar_visibility() -> void:
	if not is_instance_valid(dm_bar_layer):
		return
	var is_dm := vtt_ui != null and vtt_ui.current_role == "dm" and not _cli_hide_ui
	dm_bar_layer.visible = is_dm

func _on_tide_changed(_is_high: bool, _water_y: float, _tide_id: String) -> void:
	_refresh_tide_ui()

func _refresh_tide_ui() -> void:
	if not is_instance_valid(tide_controller):
		return
	var high: bool = bool(tide_controller.get("is_high_tide"))
	if is_instance_valid(btn_tide_low):
		ThemeKit.style_button(btn_tide_low, "secondary" if high else "primary", 6, 12, 4)
		btn_tide_low.add_theme_font_size_override("font_size", 13)
	if is_instance_valid(btn_tide_high):
		ThemeKit.style_button(btn_tide_high, "primary" if high else "secondary", 6, 12, 4)
		btn_tide_high.add_theme_font_size_override("font_size", 13)
	if is_instance_valid(lbl_tide_status):
		lbl_tide_status.text = str(tide_controller.call("get_status_summary_es"))

func _process(_delta: float) -> void:
	if is_instance_valid(lbl_zone_readout) and is_instance_valid(player) and dm_bar_layer and dm_bar_layer.visible:
		var z := PleamarStruct.get_zone_at(player.global_position)
		var cell := PleamarStruct.world_to_cell(player.global_position)
		lbl_zone_readout.text = " · [%s | casilla %d,%d | y=%.1fm]" % [str(z.get("id", "ext")).to_upper(), cell.x, cell.y, player.global_position.y]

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

func _run_capture_shot_and_quit(out_path: String) -> void:
	for _i in range(10):
		await get_tree().process_frame
	await _save_viewport_png(out_path)
	get_tree().quit()

func _run_capture_suite_and_quit(out_dir: String) -> void:
	var abs_dir := out_dir
	if out_dir.begins_with("res://") or out_dir.begins_with("user://"):
		abs_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	for _i in range(10):
		await get_tree().process_frame

	var shots := [
		{"file": "01_exterior_b1_bajamar.png", "preset": "exterior", "high_tide": false, "role": "dm"},
		{"file": "02_exterior_b1_pleamar.png", "preset": "exterior", "high_tide": true, "role": "dm"},
		{"file": "03_b2_dos_niveles_cascada.png", "preset": "b2", "high_tide": false, "role": "dm"},
		{"file": "04_b3_b4_camara_circular.png", "preset": "b4", "high_tide": false, "role": "dm"},
		{"file": "05_b5_santuario.png", "preset": "b5", "high_tide": false, "role": "dm"},
		{"file": "06_b6_cueva_cristal_rocas.png", "preset": "b6", "high_tide": false, "role": "dm"},
		{"file": "07_overview_completo_55x41.png", "preset": "overview", "high_tide": false, "role": "projector"},
	]
	for sh in shots:
		if vtt_ui:
			if str(sh["role"]) == "projector":
				vtt_ui.projector_ready = true
			vtt_ui.set_role(str(sh["role"]))
		_apply_scene_titles()
		_sync_dm_bar_visibility()
		tide_controller.set_tide(bool(sh["high_tide"]), true)
		apply_camera_preset(str(sh["preset"]), true)
		for _f in range(10):
			await get_tree().process_frame
		await _save_viewport_png(abs_dir.path_join(str(sh["file"])))

	# Medición real de rendimiento GPU Forward+ en estado estacionario (tras construir grid y calentar shaders)
	if vtt_ui:
		vtt_ui.set_role("dm")
	_sync_dm_bar_visibility()
	apply_camera_preset("b2", true)
	for _warm in range(15):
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
	var p95_ms := frame_ms_samples[mini(frame_ms_samples.size() - 1, int(float(frame_ms_samples.size()) * 0.95))]
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	print("PLEAMAR_PERF_FORWARD_PLUS avg_fps=%.1f avg_ms=%.2f p95_ms=%.2f draws=%d prims=%d vram_mb=%.1f" % [
		1000.0 / maxf(0.1, avg_ms), avg_ms, p95_ms, draws, prims, vram_mb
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
