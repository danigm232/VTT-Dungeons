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
var dm_btn: Button

var _controller: Node = null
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
	hud_panel = PanelContainer.new()
	hud_panel.name = "MinimalHudPanel"
	hud_panel.position = Vector2(20, 16)
	hud_panel.custom_minimum_size = Vector2(460, 0)
	hud_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.07, 0.10, 0.78), Color(0.76, 0.62, 0.36, 0.74), 10))
	root_ctrl.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	hud_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	route_lbl = Label.new()
	route_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(route_lbl, 18, Color("#f5e3be"), true)
	top_row.add_child(route_lbl)

	details_toggle_btn = Button.new()
	details_toggle_btn.name = "DetailsToggleBtn"
	details_toggle_btn.text = "Detalles ▾"
	details_toggle_btn.tooltip_text = "Mostrar u ocultar tramo, distancia, marea y formación [D]"
	details_toggle_btn.pressed.connect(toggle_details)
	top_row.add_child(details_toggle_btn)

	meta_lbl = Label.new()
	_style_label(meta_lbl, 15, Color("#b8dbe3"), false)
	vbox.add_child(meta_lbl)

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

	# Party marching formation & HP strip (bottom-left, shown when details drawer is expanded)
	party_strip_wrap = PanelContainer.new()
	party_strip_wrap.name = "PartyFormationStrip"
	party_strip_wrap.position = Vector2(20, 816)
	party_strip_wrap.visible = _details_expanded
	party_strip_wrap.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.07, 0.10, 0.78), Color(0.62, 0.50, 0.30, 0.65), 8))
	root_ctrl.add_child(party_strip_wrap)

	party_strip_box = HBoxContainer.new()
	party_strip_box.add_theme_constant_override("separation", 14)
	party_strip_wrap.add_child(party_strip_box)

	# Top-right subtle controls (hidden completely in projector-clean mode)
	top_right_bar = HBoxContainer.new()
	top_right_bar.name = "TopRightControls"
	top_right_bar.position = Vector2(1270, 16)
	top_right_bar.add_theme_constant_override("separation", 8)
	root_ctrl.add_child(top_right_bar)

	toggle_hud_btn = Button.new()
	toggle_hud_btn.text = "Ocultar HUD [H]"
	toggle_hud_btn.pressed.connect(toggle_hud)
	top_right_bar.add_child(toggle_hud_btn)

	dm_btn = Button.new()
	dm_btn.text = "Panel DM [Tab]"
	dm_btn.pressed.connect(func(): dm_toggle_requested.emit())
	top_right_bar.add_child(dm_btn)

	# Cinematic caption box (bottom-center)
	cinematic_panel = PanelContainer.new()
	cinematic_panel.position = Vector2(330, 736)
	cinematic_panel.custom_minimum_size = Vector2(940, 96)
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
	event_panel.position = Vector2(20, 152)
	event_panel.custom_minimum_size = Vector2(540, 0)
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

func set_hud_visible(is_visible: bool) -> void:
	_hud_visible = is_visible
	if hud_panel:
		hud_panel.visible = _hud_visible
	if party_strip_wrap:
		party_strip_wrap.visible = _hud_visible and _details_expanded
	if toggle_hud_btn:
		toggle_hud_btn.text = "Ocultar HUD [H]" if _hud_visible else "Mostrar HUD [H]"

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

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			toggle_hud()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_D:
			toggle_details()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB or event.keycode == KEY_F6:
			dm_toggle_requested.emit()
			get_viewport().set_input_as_handled()

func update_from_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var is_ret := String(snap.get("direction", "outbound")) == "return"
	var dir_lbl := "Vuelta ←" if is_ret else "Ida →"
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

	# Party marching formation strip (spoiler-free, shown when details expanded)
	for ch in party_strip_box.get_children():
		ch.queue_free()
	var order: Array = snap.get("rules", {}).get("marching_order", [])
	var slot_es := {"vanguard": "Vanguardia", "center": "Centro", "rearguard": "Retaguardia"}
	for m in order:
		var l := Label.new()
		var sname: String = slot_es.get(String(m.get("slot", "center")), "Centro")
		var ex := int(m.get("exhaustion", 0))
		var ex_txt := (" · Agot:%d" % ex) if ex > 0 else ""
		l.text = "[%s] %s · %d/%d PG%s" % [sname, String(m.get("name", "")), int(m.get("hp", 0)), int(m.get("max_hp", 0)), ex_txt]
		_style_label(l, 14, Color("#eadbc0"), false)
		party_strip_box.add_child(l)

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
