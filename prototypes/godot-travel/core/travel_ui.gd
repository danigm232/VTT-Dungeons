class_name TravelUI
extends CanvasLayer
## Premium, spoiler-free Spanish Player & Projector HUD for Dungeons Travel System 2D V3.
## Permanent HUD stays intentionally minimal (destination, time, Spanish weather, optional progress bar)
## with an expandable details drawer ([D]) for segment, distance, pace, tide, and party formation,
## plus full no-HUD cinematic mode ([H]) and projector-clean mode (no buttons on projector).
## Never exposes DM secrets, hidden DCs, internal English weather tokens, or DM controls.

signal player_action_selected(action_id: String)
signal tide_choice_selected(choice_id: String)
signal actor_selected(actor_id: String)
signal dm_toggle_requested()
signal role_selected(role_id: String)

const WEATHER_ES := {
	"clear": "Despejado",
	"breeze": "Brisa marina",
	"overcast": "Nublado",
	"mist": "Niebla",
	"rain": "Lluvia",
	"storm": "Tormenta",
}

const PACE_ES := {
	"slow": "Sigiloso",
	"normal": "Normal",
	"fast": "Rápido",
}

var title_font: Font
var body_font: Font

var root_ctrl: Control
var hud_panel: PanelContainer
var route_lbl: Label
var segment_lbl: Label
var meta_lbl: Label
var details_lbl: Label
var progress_bar: ProgressBar
var details_toggle_btn: Button
var details_box: VBoxContainer
var party_strip_wrap: PanelContainer
var party_strip_box: HBoxContainer

var cinematic_panel: PanelContainer
var cin_title_lbl: Label
var cin_caption_lbl: Label
var cin_pause_btn: Button
var cin_skip_btn: Button

var event_panel: PanelContainer
var ev_title_lbl: Label
var ev_prompt_lbl: Label
var ev_actor_row: HBoxContainer
var ev_actor_opt: OptionButton
var ev_result_lbl: Label
var ev_buttons_box: VBoxContainer

var top_right_bar: HBoxContainer
var toggle_hud_btn: Button
var dm_btn: Button = null ## Null on public/projector HUD (DM uses General DM Interface on Layer 25!)
var table_btn: Button
var _role_layer: CanvasLayer
var role_switcher_panel: PanelContainer
var role_buttons: Dictionary = {}

## V3.1 Public Projector Indicators (CanvasLayer 10)
var separation_banner: PanelContainer
var separation_lbl: Label
var left_offscreen_panel: PanelContainer
var left_offscreen_lbl: Label
var right_offscreen_panel: PanelContainer
var right_offscreen_lbl: Label

## V3.1 Private Player Desktop Controls (CanvasLayer 15, visibility_layer = 2 -> NEVER shown in Projector!)
var player_layer: CanvasLayer
var player_root: Control
var player_bar: PanelContainer
var player_actor_opt: OptionButton
var auto_march_btn: Button
var run_btn: Button
var stop_btn: Button
var interact_btn: Button
var regroup_btn: Button
var formation_btn: Button
var boat_seat_opt: OptionButton
var player_notice_lbl: Label

var prep_panel: PanelContainer
var prep_title_lbl: Label
var prep_status_lbl: Label
var prep_conflict_lbl: Label
var prep_list_box: VBoxContainer
var prep_ready_btn: Button
var prep_close_btn: Button
var _formation_drawer_open: bool = false
var _last_formation_sig: String = ""
var _player_controls_enabled: bool = true

var _controller: Node = null
var current_role: String = "player"
var projector_ready: bool = false
var _dm_panel_open: bool = true
var _hud_visible: bool = true
var _details_expanded: bool = false
var _show_progress_bar: bool = true
var _projector_clean: bool = false
var _last_event_id: String = ""
var _last_actions_sig: String = ""
var _last_tide_blocked_key: String = ""
var _selected_actor_id: String = "cleric"

static func weather_label_es(raw_weather: String) -> String:
	var key := raw_weather.strip_edges().to_lower()
	if WEATHER_ES.has(key):
		return String(WEATHER_ES[key])
	return "Despejado"

static func pace_label_es(raw_pace: String) -> String:
	var key := raw_pace.strip_edges().to_lower()
	if PACE_ES.has(key):
		return String(PACE_ES[key])
	return "Normal"

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_font = TravelResourceResolver.resolve_ui_font("Metamorphous-Regular.ttf")
	body_font = TravelResourceResolver.resolve_ui_font("Almendra-Regular.ttf")
	_build_ui()
	if get_viewport() and not get_viewport().size_changed.is_connected(_layout_responsive):
		get_viewport().size_changed.connect(_layout_responsive)
	_layout_responsive()
	set_role(current_role, projector_ready)

func bind_controller(ctrl: Node) -> void:
	_controller = ctrl

func _make_card_style(bg: Color = Color(0.05, 0.07, 0.10, 0.80), border: Color = Color(0.76, 0.62, 0.36, 0.78), pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(pad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb

func _style_label(lbl: Label, size: int, col: Color, is_title: bool = false) -> void:
	if is_title and title_font:
		lbl.add_theme_font_override("font", title_font)
	elif body_font:
		lbl.add_theme_font_override("font", body_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.78))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)

func _style_progress_bar(pb: ProgressBar) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.14, 0.19, 0.85)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.84, 0.68, 0.36, 0.92)
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)

func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.name = "PlayerRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Top-left minimal permanent journey badge (destination, time, weather + optional progress bar)
	# EXP01-R2 Fase 9: full-width route title on top row + Details toggle on meta row so title NEVER truncates with "..."
	hud_panel = PanelContainer.new()
	hud_panel.name = "MinimalHudPanel"
	hud_panel.position = Vector2(16, 12)
	hud_panel.custom_minimum_size = Vector2(400, 0)
	hud_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.045, 0.065, 0.095, 0.82), Color(0.78, 0.64, 0.38, 0.78), 10))
	root_ctrl.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	hud_panel.add_child(vbox)

	route_lbl = Label.new()
	route_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_lbl.clip_text = false
	route_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(route_lbl, 16, Color("#f7e7c4"), true)
	vbox.add_child(route_lbl)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	vbox.add_child(meta_row)

	meta_lbl = Label.new()
	meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(meta_lbl, 15, Color("#bce0e8"), false)
	meta_row.add_child(meta_lbl)

	details_toggle_btn = Button.new()
	details_toggle_btn.name = "DetailsToggleBtn"
	details_toggle_btn.text = "Detalles ▾"
	details_toggle_btn.tooltip_text = "Mostrar u ocultar tramo, distancia, marea y formación [D]"
	if body_font:
		details_toggle_btn.add_theme_font_override("font", body_font)
	details_toggle_btn.add_theme_font_size_override("font_size", 13)
	details_toggle_btn.pressed.connect(toggle_details)
	meta_row.add_child(details_toggle_btn)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 1.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0, 6)
	_style_progress_bar(progress_bar)
	vbox.add_child(progress_bar)

	# Expandable details drawer (collapsed by default for clean projector presentation)
	details_box = VBoxContainer.new()
	details_box.name = "HudDetailsDrawer"
	details_box.add_theme_constant_override("separation", 3)
	details_box.visible = _details_expanded
	vbox.add_child(details_box)

	var sep := HSeparator.new()
	sep.modulate = Color(0.76, 0.62, 0.36, 0.45)
	details_box.add_child(sep)

	segment_lbl = Label.new()
	_style_label(segment_lbl, 15, Color("#e4edf5"), false)
	details_box.add_child(segment_lbl)

	details_lbl = Label.new()
	_style_label(details_lbl, 14, Color("#cbd9e2"), false)
	details_box.add_child(details_lbl)

	# Party marching formation & HP strip (bottom-left, cleanly above player_bar!)
	party_strip_wrap = PanelContainer.new()
	party_strip_wrap.name = "PartyFormationStrip"
	party_strip_wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	party_strip_wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	party_strip_wrap.offset_left = 16
	party_strip_wrap.offset_bottom = -78
	party_strip_wrap.visible = _details_expanded
	party_strip_wrap.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.07, 0.10, 0.78), Color(0.62, 0.50, 0.30, 0.65), 8))
	root_ctrl.add_child(party_strip_wrap)

	party_strip_box = HBoxContainer.new()
	party_strip_box.add_theme_constant_override("separation", 14)
	party_strip_wrap.add_child(party_strip_box)

	# Unified role switcher tabs (JUGADOR · F1 | DM · F2 | PROYECTOR · F3)
	_build_role_switcher()

	# Top-right subtle controls (DM panel toggle visible ONLY in DM mode; completely hidden in projector-clean)
	top_right_bar = HBoxContainer.new()
	top_right_bar.name = "TopRightControls"
	top_right_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right_bar.offset_top = 10
	top_right_bar.offset_right = -16
	top_right_bar.offset_bottom = 44
	top_right_bar.add_theme_constant_override("separation", 8)
	root_ctrl.add_child(top_right_bar)

	toggle_hud_btn = Button.new()
	toggle_hud_btn.text = "Ocultar HUD [H]"
	toggle_hud_btn.pressed.connect(toggle_hud)
	top_right_bar.add_child(toggle_hud_btn)

	table_btn = Button.new()
	table_btn.name = "TravelTableMenuBtn"
	table_btn.text = "Mesa [F6]"
	table_btn.visible = false
	table_btn.pressed.connect(func():
		var tbl := get_node_or_null("/root/StormwreckTable")
		if tbl and "menu" in tbl and is_instance_valid(tbl.menu):
			tbl.menu.visible = not tbl.menu.visible
	)
	top_right_bar.add_child(table_btn)

	# Public separation notice banner (top-center, discrete)
	separation_banner = PanelContainer.new()
	separation_banner.name = "SeparationNoticeBanner"
	separation_banner.position = Vector2(520, 52)
	separation_banner.custom_minimum_size = Vector2(520, 0)
	separation_banner.visible = false
	separation_banner.add_theme_stylebox_override("panel", _make_card_style(Color(0.22, 0.13, 0.05, 0.88), Color(0.92, 0.68, 0.28, 0.88), 8))
	root_ctrl.add_child(separation_banner)
	separation_lbl = Label.new()
	separation_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	separation_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_style_label(separation_lbl, 14, Color("#ffe3b3"), false)
	separation_banner.add_child(separation_lbl)

	# Discrete offscreen character edge indicators (shown ONLY when group splits beyond viewport!)
	left_offscreen_panel = PanelContainer.new()
	left_offscreen_panel.name = "OffscreenLeftIndicator"
	left_offscreen_panel.position = Vector2(18, 410)
	left_offscreen_panel.visible = false
	left_offscreen_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.08, 0.12, 0.82), Color(0.76, 0.62, 0.36, 0.78), 7))
	root_ctrl.add_child(left_offscreen_panel)
	left_offscreen_lbl = Label.new()
	_style_label(left_offscreen_lbl, 13, Color("#f5e3be"), false)
	left_offscreen_panel.add_child(left_offscreen_lbl)

	right_offscreen_panel = PanelContainer.new()
	right_offscreen_panel.name = "OffscreenRightIndicator"
	right_offscreen_panel.position = Vector2(1380, 410)
	right_offscreen_panel.visible = false
	right_offscreen_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.08, 0.12, 0.82), Color(0.76, 0.62, 0.36, 0.78), 7))
	root_ctrl.add_child(right_offscreen_panel)
	right_offscreen_lbl = Label.new()
	_style_label(right_offscreen_lbl, 13, Color("#f5e3be"), false)
	right_offscreen_panel.add_child(right_offscreen_lbl)

	# Cinematic caption box (bottom-center)
	cinematic_panel = PanelContainer.new()
	cinematic_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cinematic_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cinematic_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cinematic_panel.offset_left = -380
	cinematic_panel.offset_right = 380
	cinematic_panel.offset_top = -124
	cinematic_panel.offset_bottom = -18
	cinematic_panel.custom_minimum_size = Vector2(540, 90)
	cinematic_panel.visible = false
	cinematic_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.03, 0.04, 0.06, 0.90), Color(0.84, 0.70, 0.42, 0.85), 12))
	root_ctrl.add_child(cinematic_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cinematic_panel.add_child(cv)

	cin_title_lbl = Label.new()
	cin_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(cin_title_lbl, 19, Color("#f7e3b5"), true)
	cv.add_child(cin_title_lbl)

	cin_caption_lbl = Label.new()
	cin_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cin_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_style_label(cin_caption_lbl, 16, Color("#e0eaf3"), false)
	cv.add_child(cin_caption_lbl)

	var cbtns := HBoxContainer.new()
	cbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	cbtns.add_theme_constant_override("separation", 12)
	cv.add_child(cbtns)

	cin_pause_btn = Button.new()
	cin_pause_btn.text = "Pausar escena"
	cin_pause_btn.pressed.connect(func():
		if _controller and _controller.get("presentation"):
			_controller.get("presentation").call("toggle_pause")
	)
	cbtns.add_child(cin_pause_btn)

	cin_skip_btn = Button.new()
	cin_skip_btn.text = "Saltar escena"
	cin_skip_btn.pressed.connect(func():
		if _controller and _controller.get("presentation"):
			_controller.get("presentation").call("skip_active")
	)
	cbtns.add_child(cin_skip_btn)

	# Player-facing event / encounter / tide tactical card (center-left)
	event_panel = PanelContainer.new()
	event_panel.position = Vector2(16, 136)
	event_panel.custom_minimum_size = Vector2(460, 0)
	event_panel.visible = false
	event_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.07, 0.11, 0.92), Color(0.80, 0.65, 0.36, 0.90), 12))
	root_ctrl.add_child(event_panel)

	var ev_v := VBoxContainer.new()
	ev_v.add_theme_constant_override("separation", 6)
	event_panel.add_child(ev_v)

	ev_title_lbl = Label.new()
	_style_label(ev_title_lbl, 18, Color("#f6dfb0"), true)
	ev_v.add_child(ev_title_lbl)

	ev_prompt_lbl = Label.new()
	ev_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_style_label(ev_prompt_lbl, 15, Color("#e6eef6"), false)
	ev_v.add_child(ev_prompt_lbl)

	ev_actor_row = HBoxContainer.new()
	ev_actor_row.add_theme_constant_override("separation", 8)
	ev_v.add_child(ev_actor_row)

	var actor_lbl := Label.new()
	actor_lbl.text = "Personaje activo:"
	_style_label(actor_lbl, 14, Color("#eadbc0"), false)
	ev_actor_row.add_child(actor_lbl)

	ev_actor_opt = OptionButton.new()
	ev_actor_opt.custom_minimum_size = Vector2(260, 0)
	ev_actor_opt.item_selected.connect(func(idx: int):
		var aid := String(ev_actor_opt.get_item_metadata(idx))
		_selected_actor_id = aid
		actor_selected.emit(aid)
	)
	ev_actor_row.add_child(ev_actor_opt)

	ev_result_lbl = Label.new()
	ev_result_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_style_label(ev_result_lbl, 15, Color("#7ef0d6"), false)
	ev_v.add_child(ev_result_lbl)

	ev_buttons_box = VBoxContainer.new()
	ev_buttons_box.add_theme_constant_override("separation", 5)
	ev_v.add_child(ev_buttons_box)

	_build_player_desktop_layer()

func _build_player_desktop_layer() -> void:
	# Strictly isolated on CanvasLayer 15 + visibility_layer 2 so Projector Window (canvas_cull_mask = 1) NEVER renders it!
	player_layer = CanvasLayer.new()
	player_layer.name = "TravelPlayerControlsLayer"
	player_layer.layer = 15
	player_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player_layer)

	player_root = Control.new()
	player_root.name = "PlayerControlsRoot"
	player_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	player_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_root.visibility_layer = 2
	player_layer.add_child(player_root)

	# Bottom player contextual action bar (ZERO private DM controls!)
	player_bar = PanelContainer.new()
	player_bar.name = "PlayerTravelActionBar"
	player_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	player_bar.offset_left = 20
	player_bar.offset_right = -20
	player_bar.offset_top = -66
	player_bar.offset_bottom = -14
	player_bar.visibility_layer = 2
	player_bar.add_theme_stylebox_override("panel", _make_card_style(Color(0.04, 0.08, 0.10, 0.90), Color(0.76, 0.62, 0.36, 0.85), 8))
	player_root.add_child(player_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	player_bar.add_child(hbox)

	player_actor_opt = OptionButton.new()
	player_actor_opt.name = "PlayerActorSelector"
	player_actor_opt.custom_minimum_size = Vector2(180, 34)
	player_actor_opt.item_selected.connect(func(idx: int):
		var aid := String(player_actor_opt.get_item_metadata(idx))
		_selected_actor_id = aid
		actor_selected.emit(aid)
	)
	hbox.add_child(player_actor_opt)

	var left_btn := Button.new()
	left_btn.text = "◀"
	left_btn.tooltip_text = "Mover a la izquierda (A / ←)"
	left_btn.pressed.connect(func():
		if _controller and _controller.has_method("set_actor_manual_input"):
			_controller.call("set_actor_manual_input", _selected_actor_id, Vector2(-1.0, 0.0), false, "")
	)
	hbox.add_child(left_btn)

	var right_btn := Button.new()
	right_btn.text = "▶"
	right_btn.tooltip_text = "Mover a la derecha (D / →)"
	right_btn.pressed.connect(func():
		if _controller and _controller.has_method("set_actor_manual_input"):
			_controller.call("set_actor_manual_input", _selected_actor_id, Vector2(1.0, 0.0), false, "")
	)
	hbox.add_child(right_btn)

	auto_march_btn = Button.new()
	auto_march_btn.name = "AutoMarchToggleBtn"
	auto_march_btn.text = "Marcha automática: OFF [G]"
	auto_march_btn.pressed.connect(func():
		if _controller and _controller.has_method("set_actor_auto_march"):
			var cur_on := bool(auto_march_btn.get_meta("auto_on", false))
			_controller.call("set_actor_auto_march", _selected_actor_id, not cur_on, "", false)
	)
	hbox.add_child(auto_march_btn)
	run_btn=Button.new()
	run_btn.name="ToggleRun"
	run_btn.text="Correr [Mayús]"
	run_btn.pressed.connect(_toggle_running)
	hbox.add_child(run_btn)

	stop_btn = Button.new()
	stop_btn.text = "Detenerse"
	stop_btn.pressed.connect(func():
		if _controller and _controller.has_method("stop_actor"):
			_controller.call("stop_actor", _selected_actor_id, "", false)
	)
	hbox.add_child(stop_btn)

	interact_btn = Button.new()
	interact_btn.text = "Interactuar [E]"
	interact_btn.pressed.connect(func():
		if _controller and _controller.has_method("interact_near"):
			_controller.call("interact_near", _selected_actor_id, "")
	)
	hbox.add_child(interact_btn)

	regroup_btn = Button.new()
	regroup_btn.text = "Reagruparse [R]"
	regroup_btn.pressed.connect(func():
		if _controller and _controller.has_method("request_regroup"):
			_controller.call("request_regroup", _selected_actor_id, false, "", false)
	)
	hbox.add_child(regroup_btn)

	formation_btn = Button.new()
	formation_btn.name = "FormationToggleBtn"
	formation_btn.text = "Formación [F]"
	formation_btn.pressed.connect(func():
		_formation_drawer_open = not _formation_drawer_open
		if prep_panel:
			prep_panel.visible = _formation_drawer_open
	)
	hbox.add_child(formation_btn)

	boat_seat_opt = OptionButton.new()
	boat_seat_opt.name = "BoatSeatSelector"
	boat_seat_opt.visible = false
	for role_k in TravelFormation.BOAT_SEAT_ROLES:
		boat_seat_opt.add_item(String(TravelFormation.BOAT_SEAT_LABELS_ES.get(role_k, role_k)))
		boat_seat_opt.set_item_metadata(boat_seat_opt.item_count - 1, role_k)
	boat_seat_opt.item_selected.connect(func(idx: int):
		if _controller and _controller.has_method("apply_player_travel_action"):
			_controller.call("apply_player_travel_action", _selected_actor_id, {"kind": "select_boat_seat", "seat": String(boat_seat_opt.get_item_metadata(idx))}, "")
	)
	hbox.add_child(boat_seat_opt)

	player_notice_lbl = Label.new()
	player_notice_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_notice_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(player_notice_lbl, 13, Color("#a9e7dd"), false)
	hbox.add_child(player_notice_lbl)

	# Preparation & Dynamic N-Participant Formation Panel (center-left on Layer 15)
	prep_panel = PanelContainer.new()
	prep_panel.name = "FormationPreparationPanel"
	prep_panel.position = Vector2(360, 118)
	prep_panel.custom_minimum_size = Vector2(640, 0)
	prep_panel.visible = false
	prep_panel.visibility_layer = 2
	prep_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.04, 0.07, 0.10, 0.95), Color(0.84, 0.68, 0.36, 0.94), 14))
	player_root.add_child(prep_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	prep_panel.add_child(pv)

	var hdr_row := HBoxContainer.new()
	pv.add_child(hdr_row)
	prep_title_lbl = Label.new()
	prep_title_lbl.text = "Preparación del Viaje · Orden de Marcha"
	prep_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(prep_title_lbl, 19, Color("#f5dfb0"), true)
	hdr_row.add_child(prep_title_lbl)

	prep_close_btn = Button.new()
	prep_close_btn.text = "Cerrar"
	prep_close_btn.pressed.connect(func():
		_formation_drawer_open = false
		prep_panel.visible = false
	)
	hdr_row.add_child(prep_close_btn)

	prep_status_lbl = Label.new()
	prep_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_style_label(prep_status_lbl, 14, Color("#b8dbe3"), false)
	pv.add_child(prep_status_lbl)

	prep_conflict_lbl = Label.new()
	prep_conflict_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	prep_conflict_lbl.visible = false
	_style_label(prep_conflict_lbl, 13, Color("#ffb69e"), false)
	pv.add_child(prep_conflict_lbl)

	prep_list_box = VBoxContainer.new()
	prep_list_box.add_theme_constant_override("separation", 6)
	pv.add_child(prep_list_box)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	pv.add_child(act_row)

	prep_ready_btn = Button.new()
	prep_ready_btn.name = "FormationConfirmReadyBtn"
	prep_ready_btn.text = "Confirmar posición (Listo)"
	prep_ready_btn.pressed.connect(func():
		if _controller and _controller.has_method("apply_player_travel_action"):
			_controller.call("apply_player_travel_action", _selected_actor_id, {"kind": "confirm_formation", "ready": true}, "")
	)
	act_row.add_child(prep_ready_btn)

func _build_role_switcher() -> void:
	_role_layer = CanvasLayer.new()
	_role_layer.name = "TravelRoleSwitcherLayer"
	_role_layer.layer = 30
	_role_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_role_layer)

	var role_root := Control.new()
	role_root.name = "RoleSwitcherRoot"
	role_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	role_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_layer.add_child(role_root)

	role_switcher_panel = PanelContainer.new()
	role_switcher_panel.name = "RoleSwitcherBar"
	var pill := _make_card_style(Color(0.03, 0.075, 0.09, 0.94), Color(0.76, 0.62, 0.36, 0.85), 5)
	pill.set_corner_radius_all(999)
	pill.set_content_margin_all(4)
	role_switcher_panel.add_theme_stylebox_override("panel", pill)
	role_root.add_child(role_switcher_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	role_switcher_panel.add_child(row)

	for r in [["player", "JUGADOR · F1"], ["dm", "DM · F2"], ["projector", "PROYECTOR · F3"]]:
		var b := Button.new()
		b.name = "RoleBtn_" + r[0]
		b.text = r[1]
		b.focus_mode = Control.FOCUS_NONE
		if body_font:
			b.add_theme_font_override("font", body_font)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func(): role_selected.emit(r[0]))
		row.add_child(b)
		role_buttons[r[0]] = b

func _style_role_button(b: Button, is_active: bool) -> void:
	var n_sb := StyleBoxFlat.new()
	n_sb.set_corner_radius_all(999)
	n_sb.content_margin_left = 10
	n_sb.content_margin_right = 10
	n_sb.content_margin_top = 4
	n_sb.content_margin_bottom = 4
	n_sb.set_border_width_all(2 if is_active else 1)
	if is_active:
		n_sb.bg_color = Color(0.24, 0.19, 0.10, 0.95)
		n_sb.border_color = Color(0.92, 0.76, 0.42, 1.0)
		b.add_theme_color_override("font_color", Color("#fff3d4"))
	else:
		n_sb.bg_color = Color(0.07, 0.11, 0.14, 0.88)
		n_sb.border_color = Color(0.45, 0.48, 0.52, 0.45)
		b.add_theme_color_override("font_color", Color("#b8c4c9"))
	var h_sb := n_sb.duplicate()
	h_sb.border_color = Color(0.88, 0.72, 0.40, 0.95)
	b.add_theme_stylebox_override("normal", n_sb)
	b.add_theme_stylebox_override("hover", h_sb)
	b.add_theme_stylebox_override("pressed", n_sb)
	b.add_theme_stylebox_override("focus", n_sb)

func _position_role_switcher() -> void:
	if not is_instance_valid(role_switcher_panel):
		return
	role_switcher_panel.reset_size()
	if current_role == "projector":
		role_switcher_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		role_switcher_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		role_switcher_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		role_switcher_panel.offset_left = -role_switcher_panel.get_combined_minimum_size().x - 18.0
		role_switcher_panel.offset_top = -role_switcher_panel.get_combined_minimum_size().y - 16.0
		role_switcher_panel.offset_right = -18.0
		role_switcher_panel.offset_bottom = -16.0
		role_switcher_panel.modulate = Color(1, 1, 1, 0.78)
		role_switcher_panel.visible = true
	else:
		var half_w: float = maxf(160.0, role_switcher_panel.get_combined_minimum_size().x * 0.5)
		role_switcher_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		role_switcher_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		role_switcher_panel.grow_vertical = Control.GROW_DIRECTION_END
		role_switcher_panel.offset_left = -half_w
		role_switcher_panel.offset_top = 8.0
		role_switcher_panel.offset_right = half_w
		role_switcher_panel.offset_bottom = 44.0
		role_switcher_panel.modulate = Color(1, 1, 1, 1)
		role_switcher_panel.visible = true

func _layout_responsive() -> void:
	var vp := Vector2(1600.0, 900.0)
	if get_viewport():
		var rect := get_viewport().get_visible_rect()
		if rect.size.x > 100.0 and rect.size.y > 100.0:
			vp = rect.size
	if is_instance_valid(hud_panel):
		var max_hud_w := clampf(vp.x * 0.35, 360.0, 464.0)
		hud_panel.custom_minimum_size.x = max_hud_w
		hud_panel.size.x = max_hud_w
	if is_instance_valid(cinematic_panel):
		var cin_w := clampf(vp.x * 0.60, 520.0, 920.0)
		cinematic_panel.offset_left = -cin_w * 0.5
		cinematic_panel.offset_right = cin_w * 0.5
	if is_instance_valid(toggle_hud_btn):
		var compact := vp.x < 1420.0
		if compact:
			toggle_hud_btn.text = "HUD [H]" if _hud_visible else "Ver HUD [H]"
		else:
			toggle_hud_btn.text = "Ocultar HUD [H]" if _hud_visible else "Mostrar HUD [H]"
	_position_role_switcher()

func set_role(new_role: String, ready_proj: bool = false) -> void:
	var norm := new_role.strip_edges().to_lower()
	if norm in ["dm", "master", "director"]:
		current_role = "dm"
	elif norm in ["projector", "proyector", "mesa"]:
		current_role = "projector"
	else:
		current_role = "player"
	projector_ready = projector_ready or ready_proj or (current_role == "projector")
	if is_instance_valid(root_ctrl):
		root_ctrl.visible = (current_role != "dm")
	for rk in role_buttons.keys():
		_style_role_button(role_buttons[rk], rk == current_role)
	set_projector_clean_mode(current_role == "projector")
	if player_layer:
		player_layer.visible = (current_role == "player") and (not _projector_clean) and _player_controls_enabled
	_sync_dm_controls()
	_position_role_switcher()

func set_dm_panel_open(is_open: bool) -> void:
	_dm_panel_open = is_open
	if is_instance_valid(dm_btn):
		dm_btn.text = ("Ocultar Panel [Tab]" if current_role == "dm" and _dm_panel_open else "Panel DM [Tab]")

func _sync_dm_controls() -> void:
	var is_dm := current_role == "dm" and not _projector_clean
	if is_instance_valid(dm_btn):
		dm_btn.visible = is_dm
		dm_btn.text = ("Ocultar Panel [Tab]" if _dm_panel_open else "Panel DM [Tab]")
	if is_instance_valid(table_btn):
		table_btn.visible = is_dm and (get_node_or_null("/root/StormwreckTable") != null)

func set_hud_visible(is_visible: bool) -> void:
	_hud_visible = is_visible
	if hud_panel:
		hud_panel.visible = _hud_visible
	if party_strip_wrap:
		party_strip_wrap.visible = _hud_visible and _details_expanded
	_layout_responsive()

func toggle_hud() -> void:
	set_hud_visible(not _hud_visible)

func set_details_expanded(expanded: bool) -> void:
	_details_expanded = expanded
	if details_box:
		details_box.visible = _details_expanded
	if party_strip_wrap:
		party_strip_wrap.visible = _hud_visible and _details_expanded
	if details_toggle_btn:
		details_toggle_btn.text = "Detalles ▴" if _details_expanded else "Detalles ▾"

func toggle_details() -> void:
	set_details_expanded(not _details_expanded)

func set_progress_bar_visible(vis: bool) -> void:
	_show_progress_bar = vis
	if progress_bar:
		progress_bar.visible = _show_progress_bar

func set_projector_clean_mode(is_clean: bool) -> void:
	_projector_clean = is_clean
	if top_right_bar:
		top_right_bar.visible = not is_clean
	if details_toggle_btn:
		details_toggle_btn.visible = not is_clean
	if is_instance_valid(cin_pause_btn) and is_instance_valid(cin_pause_btn.get_parent()):
		cin_pause_btn.get_parent().visible = not is_clean
	if is_instance_valid(ev_actor_row):
		ev_actor_row.visible = not is_clean
	if is_instance_valid(ev_buttons_box):
		ev_buttons_box.visible = not is_clean
	if player_layer:
		player_layer.visible = (current_role == "player") and (not is_clean) and _player_controls_enabled
	if party_strip_wrap:
		party_strip_wrap.offset_bottom = -16 if is_clean else -78
	_sync_dm_controls()

func set_player_controls_visible(vis: bool) -> void:
	_player_controls_enabled = vis
	if player_layer:
		player_layer.visible = (current_role == "player") and vis and not _projector_clean
	if party_strip_wrap:
		party_strip_wrap.offset_bottom = -78 if (vis and not _projector_clean) else -16

func set_dm_header_clearance(dm_open: bool) -> void:
	if hud_panel:
		hud_panel.position.y = 66.0 if dm_open else 12.0
	if separation_banner:
		separation_banner.position.y = 66.0 if dm_open else 52.0

func _toggle_running() -> void:
	if current_role=="player" and _controller and run_btn.visible:
		_controller.call("toggle_running",_selected_actor_id)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.ctrl_pressed or kev.alt_pressed:
			return
		var focused := get_viewport().gui_get_focus_owner() if get_viewport() else null
		if focused is LineEdit or focused is TextEdit:
			return
		if kev.keycode == KEY_F1:
			role_selected.emit("player")
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_F2:
			role_selected.emit("dm")
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_F3:
			role_selected.emit("projector")
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_H and current_role != "dm":
			toggle_hud()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_D and current_role != "dm" and not _projector_clean:
			toggle_details()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_SHIFT and current_role=="player" and run_btn and run_btn.visible:
			_toggle_running()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_G and current_role == "player" and _controller and _controller.has_method("set_actor_auto_march"):
			var cur_on := bool(auto_march_btn.get_meta("auto_on", false)) if auto_march_btn else false
			_controller.call("set_actor_auto_march", _selected_actor_id, not cur_on, "", false)
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_R and current_role == "player" and _controller and _controller.has_method("request_regroup"):
			_controller.call("request_regroup", _selected_actor_id, false, "", false)
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_E and current_role == "player" and _controller and _controller.has_method("interact_near"):
			_controller.call("interact_near", _selected_actor_id, "")
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_F and current_role == "player":
			_formation_drawer_open = not _formation_drawer_open
			if prep_panel:
				prep_panel.visible = _formation_drawer_open
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_TAB and current_role == "dm":
			dm_toggle_requested.emit()
			get_viewport().set_input_as_handled()

func update_from_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var is_ret := String(snap.get("direction", "outbound")) == "return"
	var out_dir := int(snap.get("outbound_screen_dir", 1))
	var dir_lbl := ("Vuelta →" if is_ret else "← Ida") if out_dir < 0 else ("Vuelta ←" if is_ret else "Ida →")
	route_lbl.text = "%s · %s" % [String(snap.get("route_name", "Viaje")), dir_lbl]

	var w_es := weather_label_es(String(snap.get("weather", {}).get("weather_str", "clear")))
	var hhmm := String(snap.get("clock_hhmm", "08:00"))
	var phase_es := String(snap.get("day_phase", "Día"))
	meta_lbl.text = "%s · %s · %s" % [hhmm, phase_es, w_es]

	var trav := float(snap.get("traveled_km", 0.0))
	var tot := float(snap.get("total_km", 1.0))
	var tide_dict: Dictionary = snap.get("tide", {})
	var tide_lbl := String(tide_dict.get("label", "Bajamar"))
	var raw_pace = snap.get("rules", {}).get("pace", "normal")
	var pace_key := TravelTypes.pace_to_string(int(raw_pace)) if typeof(raw_pace) == TYPE_INT else str(raw_pace)
	var pace_es := pace_label_es(pace_key)
	var seg_name := String(snap.get("segment_name", ""))
	segment_lbl.text = "Tramo actual: %s" % seg_name
	var show_tide := String(snap.get("route_id", "")) in ["P2", "P3"] or bool(tide_dict.get("tidal_risk", false)) or bool(tide_dict.get("blocked", false))
	var tide_part := (" · Marea: %s" % tide_lbl) if show_tide else ""
	details_lbl.text = "%.2f / %.2f km · Ritmo: %s%s" % [trav, tot, pace_es, tide_part]

	progress_bar.visible = _show_progress_bar
	progress_bar.value = float(snap.get("progress_ratio", 0.0))

	# Party marching formation strip (dynamic 1..N labels, spoiler-free, shown when details expanded)
	for ch in party_strip_box.get_children():
		ch.queue_free()
	var order: Array = snap.get("rules", {}).get("marching_order", [])
	for m in order:
		var l := Label.new()
		var sname: String = String(m.get("slot_label", ""))
		if sname.is_empty():
			sname = TravelFormation.slot_label_for(int(m.get("slot_index", 0)), order.size())
		var ex := int(m.get("exhaustion", 0))
		var ex_txt := (" · Agot:%d" % ex) if ex > 0 else ""
		l.text = "[%s] %s · %d/%d PG%s" % [sname, String(m.get("name", "")), int(m.get("hp", 0)), int(m.get("max_hp", 0)), ex_txt]
		_style_label(l, 14, Color("#eadbc0"), false)
		party_strip_box.add_child(l)

	# Public separation warning banner & offscreen character edge indicators
	var sep_d: Dictionary = snap.get("separation", {})
	var warn_txt := String(snap.get("split_exit_warning", ""))
	if warn_txt.is_empty():
		warn_txt = String(sep_d.get("warning", ""))
	if separation_banner:
		separation_banner.visible = _hud_visible and not warn_txt.is_empty()
		separation_lbl.text = warn_txt
	var off_arr: Array = snap.get("offscreen_indicators", [])
	var left_lines: Array[String] = []
	var right_lines: Array[String] = []
	for ind in off_arr:
		if typeof(ind) != TYPE_DICTIONARY:
			continue
		var line := "%s (%.0f m)" % [String(ind.get("name", "")), float(ind.get("distance_m", 0.0))]
		if String(ind.get("side", "left")) == "left":
			left_lines.append("← " + line)
		else:
			right_lines.append(line + " →")
	if left_offscreen_panel:
		left_offscreen_panel.visible = _hud_visible and not left_lines.is_empty()
		left_offscreen_lbl.text = "\n".join(left_lines)
	if right_offscreen_panel:
		right_offscreen_panel.visible = _hud_visible and not right_lines.is_empty()
		right_offscreen_lbl.text = "\n".join(right_lines)

	_update_player_controls_and_formation(snap, order)

	# Cinematics banner
	var pres: Dictionary = snap.get("presentation", {})
	if not pres.is_empty():
		cinematic_panel.visible = true
		cin_title_lbl.text = String(pres.get("title", ""))
		cin_caption_lbl.text = String(pres.get("caption", ""))
		cin_pause_btn.text = "Reanudar" if bool(pres.get("paused", false)) else "Pausar"
	else:
		cinematic_panel.visible = false

	# Active Event or Tide hazard buttons (ONLY public player text, zero DM secrets!)
	_sync_actor_dropdown(order, String(snap.get("active_actor_id", _selected_actor_id)))
	var ev: Dictionary = snap.get("active_event", {})
	var tide_opts: Array = tide_dict.get("tactical_options", [])
	var blocked_tide := bool(tide_dict.get("blocked", false))
	if not ev.is_empty():
		event_panel.visible = true
		var eid := String(ev.get("id", ""))
		ev_title_lbl.text = String(ev.get("title", ""))
		ev_prompt_lbl.text = String(ev.get("player_prompt", ""))
		ev_result_lbl.text = String(ev.get("last_outcome_summary", ""))
		var actions_arr: Array = ev.get("actions", [])
		var sig := eid + "|" + JSON.stringify(actions_arr) + "|" + _selected_actor_id
		if sig != _last_actions_sig:
			_last_event_id = eid
			_last_actions_sig = sig
			_rebuild_action_buttons(actions_arr, false)
	elif blocked_tide or (not tide_opts.is_empty() and String(snap.get("route_id", "")) == "P2"):
		event_panel.visible = true
		var t_key := "%s_%s_%s" % [String(snap.get("segment_id", "")), tide_lbl, _selected_actor_id]
		ev_title_lbl.text = "Marea en %s" % seg_name
		ev_prompt_lbl.text = "El agua avanza entre las rocas. Elige personaje y maniobra táctica (sin muerte instantánea):"
		ev_result_lbl.text = String(snap.get("last_tide_outcome", ""))
		if t_key != _last_tide_blocked_key:
			_last_tide_blocked_key = t_key
			_last_event_id = ""
			_last_actions_sig = ""
			_rebuild_action_buttons(tide_opts, true)
	else:
		event_panel.visible = false
		_last_event_id = ""
		_last_actions_sig = ""
		_last_tide_blocked_key = ""

func _sync_actor_dropdown(order: Array, active_aid: String) -> void:
	if not is_instance_valid(ev_actor_opt) or order.is_empty():
		return
	var desired_sig := ""
	for m in order:
		desired_sig += String(m.get("id", "")) + ":" + String(m.get("name", "")) + ";"
	if ev_actor_opt.get_meta("sig", "") != desired_sig:
		ev_actor_opt.set_meta("sig", desired_sig)
		ev_actor_opt.clear()
		for m in order:
			var aid := String(m.get("id", ""))
			ev_actor_opt.add_item("%s (%s)" % [String(m.get("name", aid)), String(m.get("role", ""))])
			ev_actor_opt.set_item_metadata(ev_actor_opt.item_count - 1, aid)
	if not active_aid.is_empty():
		_selected_actor_id = active_aid
	for i in range(ev_actor_opt.item_count):
		if String(ev_actor_opt.get_item_metadata(i)) == _selected_actor_id:
			if ev_actor_opt.selected != i:
				ev_actor_opt.selected = i
			break

func _update_player_controls_and_formation(snap: Dictionary, order: Array) -> void:
	if not is_instance_valid(player_bar):
		return
	var active_aid := String(snap.get("active_actor_id", _selected_actor_id))
	if not active_aid.is_empty():
		_selected_actor_id = active_aid
	var sel_sig := ""
	for m in order:
		sel_sig += String(m.get("id", "")) + ":" + String(m.get("name", "")) + ";"
	if player_actor_opt.get_meta("sig", "") != sel_sig:
		player_actor_opt.set_meta("sig", sel_sig)
		player_actor_opt.clear()
		for m in order:
			var aid := String(m.get("id", ""))
			player_actor_opt.add_item("%s [%s]" % [String(m.get("name", aid)), String(m.get("slot_label", ""))])
			player_actor_opt.set_item_metadata(player_actor_opt.item_count - 1, aid)
	for i in range(player_actor_opt.item_count):
		if String(player_actor_opt.get_item_metadata(i)) == _selected_actor_id:
			if player_actor_opt.selected != i:
				player_actor_opt.selected = i
			break

	var is_boat := String(snap.get("transport", "foot")) == "boat"
	var exp_manual := bool(snap.get("expedition_manual", false))
	var a_states: Dictionary = snap.get("actor_states", {})
	var my_st: Dictionary = a_states.get(_selected_actor_id, {})
	var auto_on := bool(snap.get("boat_auto_sail", false)) if is_boat else bool(my_st.get("auto_march", false))
	auto_march_btn.set_meta("auto_on", auto_on)
	auto_march_btn.disabled = is_boat and exp_manual
	if is_boat and exp_manual:
		auto_march_btn.text = "Remo manual [A/D]"
	else:
		auto_march_btn.text = ("Navegación auto: ON [G]" if auto_on else "Navegación auto: OFF [G]") if is_boat else ("Marcha auto: ON [G]" if auto_on else "Marcha auto: OFF [G]")
	run_btn.visible = not is_boat
	run_btn.text = "Caminar [Mayús]" if my_st.get("running",false) else "Correr [Mayús]"
	regroup_btn.visible = not is_boat
	boat_seat_opt.visible = is_boat
	if is_boat:
		var my_seat := String(my_st.get("boat_seat", "lookout"))
		for si in range(boat_seat_opt.item_count):
			if String(boat_seat_opt.get_item_metadata(si)) == my_seat:
				if boat_seat_opt.selected != si:
					boat_seat_opt.selected = si
				break
	var nearby: Array = snap.get("nearby_interactables", [])
	if not nearby.is_empty():
		var raw_lbl := String(nearby[0].get("label", "")).strip_edges()
		if raw_lbl.length() > 48:
			var cut_idx := raw_lbl.rfind(" ", 47)
			raw_lbl = (raw_lbl.left(cut_idx) if cut_idx > 18 else raw_lbl.left(47)).strip_edges() + "…"
		interact_btn.text = "Interactuar: %s [E]" % raw_lbl
	else:
		interact_btn.text = "Observar [E]"
	player_notice_lbl.text = String(snap.get("last_interaction_notice", ""))

	var form: Dictionary = snap.get("formation", {})
	var prep_on := bool(form.get("prep_active", false))
	prep_panel.visible = (prep_on or _formation_drawer_open) and player_layer.visible
	prep_close_btn.visible = not prep_on
	if prep_panel.visible:
		prep_title_lbl.text = "Preparación del Viaje · Orden de Marcha (%d participantes)" % int(form.get("active_count", order.size())) if prep_on else "Formación de Marcha en Curso (%d)" % int(form.get("active_count", order.size()))
		prep_status_lbl.text = "Jugadores listos: %d / %d · Ordena tu personaje y confirma para iniciar la marcha." % [int(form.get("ready_players", 0)), int(form.get("total_players", 0))] if prep_on else "Puedes ajustar puestos o asientos durante el viaje sin reiniciar."
		var conflicts: Array = form.get("pending_conflicts", [])
		prep_conflict_lbl.visible = not conflicts.is_empty()
		if not conflicts.is_empty():
			var c0: Dictionary = conflicts[0]
			prep_conflict_lbl.text = "Conflicto de posición en %s — el DM puede aprobar o intercambiar puestos." % String(c0.get("slot_label", ""))
		prep_ready_btn.visible = prep_on
		var fsig := str(form.get("version", 0)) + "|" + str(is_boat) + "|" + _selected_actor_id
		if fsig != _last_formation_sig:
			_last_formation_sig = fsig
			_rebuild_formation_rows(form, is_boat)

func _rebuild_formation_rows(form: Dictionary, is_boat: bool) -> void:
	for ch in prep_list_box.get_children():
		ch.queue_free()
	var parts: Array = form.get("participants", [])
	var active_cnt := int(form.get("active_count", 0))
	for p in parts:
		if typeof(p) != TYPE_DICTIONARY or not bool(p.get("active_in_travel", true)):
			continue
		var pid := String(p.get("id", ""))
		var sidx := int(p.get("slot_index", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var slot_badge := Label.new()
		slot_badge.custom_minimum_size = Vector2(120, 0)
		slot_badge.text = "[%s]" % String(p.get("slot_label", TravelFormation.slot_label_for(sidx, active_cnt)))
		_style_label(slot_badge, 14, Color("#f5d88e"), true)
		row.add_child(slot_badge)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rdy_tag := " · ✓ Listo" if bool(p.get("ready", false)) else " · Pendiente"
		var seat_tag := (" · " + String(TravelFormation.BOAT_SEAT_LABELS_ES.get(String(p.get("boat_seat", "lookout")), ""))) if is_boat else ""
		name_lbl.text = "%s (%s · %s)%s%s" % [String(p.get("name", pid)), String(p.get("role", "")), TravelFormation.control_kind_label_es(String(p.get("control_kind", "player"))), seat_tag, rdy_tag]
		_style_label(name_lbl, 14, Color("#e8eff4"), false)
		row.add_child(name_lbl)

		var up_btn := Button.new()
		up_btn.text = "↑"
		up_btn.disabled = sidx <= 0
		up_btn.pressed.connect(func():
			if _controller and _controller.has_method("apply_player_travel_action"):
				_controller.call("apply_player_travel_action", pid, {"kind": "step_formation", "delta": -1}, "")
		)
		row.add_child(up_btn)

		var dn_btn := Button.new()
		dn_btn.text = "↓"
		dn_btn.disabled = sidx >= active_cnt - 1
		dn_btn.pressed.connect(func():
			if _controller and _controller.has_method("apply_player_travel_action"):
				_controller.call("apply_player_travel_action", pid, {"kind": "step_formation", "delta": 1}, "")
		)
		row.add_child(dn_btn)

		prep_list_box.add_child(row)

func _rebuild_action_buttons(actions: Array, is_tide: bool) -> void:
	for ch in ev_buttons_box.get_children():
		ch.queue_free()
	for a in actions:
		var aid := String(a.get("id", ""))
		var is_dis := bool(a.get("disabled", false))
		var reason := String(a.get("reason", ""))
		var btn := Button.new()
		btn.text = String(a.get("label", aid)) + ((" · [" + reason + "]") if is_dis and not reason.is_empty() else "")
		btn.disabled = is_dis
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func():
			if is_tide:
				tide_choice_selected.emit(aid)
			else:
				player_action_selected.emit(aid)
		)
		ev_buttons_box.add_child(btn)
