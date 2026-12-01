class_name TravelUI
extends CanvasLayer
## Clean, spoiler-free Player & Projector HUD for Dungeons Travel System 2D V2.
## Displays only public atmospheric info: route/segment, distance, clock, weather, tide,
## marching formation, active lighting, cinematic subtitles (pause/skip), and player event choices.
## Never exposes DM secrets, hidden DCs, or DM controls.

signal player_action_selected(action_id: String)
signal tide_choice_selected(choice_id: String)
signal actor_selected(actor_id: String)
signal dm_toggle_requested()

var title_font: Font
var body_font: Font

var root_ctrl: Control
var hud_panel: PanelContainer
var route_lbl: Label
var segment_lbl: Label
var meta_lbl: Label
var progress_bar: ProgressBar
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
var _last_event_id: String = ""
var _last_actions_sig: String = ""
var _last_tide_blocked_key: String = ""
var _selected_actor_id: String = "cleric"

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_font = TravelResourceResolver.resolve_ui_font("Metamorphous-Regular.ttf")
	body_font = TravelResourceResolver.resolve_ui_font("Almendra-Regular.ttf")
	_build_ui()

func bind_controller(ctrl: Node) -> void:
	_controller = ctrl

func _make_card_style(bg: Color = Color(0.06, 0.08, 0.11, 0.84), border: Color = Color(0.68, 0.56, 0.34, 0.72)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	return sb

func _style_label(lbl: Label, size: int, col: Color, is_title: bool = false) -> void:
	if is_title and title_font:
		lbl.add_theme_font_override("font", title_font)
	elif body_font:
		lbl.add_theme_font_override("font", body_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)

func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.name = "PlayerRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Top-left clean route header
	hud_panel = PanelContainer.new()
	hud_panel.position = Vector2(20, 16)
	hud_panel.custom_minimum_size = Vector2(620, 0)
	hud_panel.add_theme_stylebox_override("panel", _make_card_style())
	root_ctrl.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	hud_panel.add_child(vbox)

	route_lbl = Label.new()
	_style_label(route_lbl, 20, Color("#f2dfb8"), true)
	vbox.add_child(route_lbl)

	segment_lbl = Label.new()
	_style_label(segment_lbl, 15, Color("#cfdbe6"), false)
	vbox.add_child(segment_lbl)

	meta_lbl = Label.new()
	_style_label(meta_lbl, 14, Color("#9ec4cf"), false)
	vbox.add_child(meta_lbl)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 1.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(progress_bar)

	# Party marching formation & illumination strip (bottom-left)
	var strip_wrap := PanelContainer.new()
	strip_wrap.position = Vector2(20, 790)
	strip_wrap.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.07, 0.10, 0.78), Color(0.55, 0.46, 0.30, 0.6)))
	root_ctrl.add_child(strip_wrap)

	party_strip_box = HBoxContainer.new()
	party_strip_box.add_theme_constant_override("separation", 14)
	strip_wrap.add_child(party_strip_box)

	# Top-right subtle controls (Hide HUD + DM Panel toggle)
	top_right_bar = HBoxContainer.new()
	top_right_bar.position = Vector2(1310, 16)
	top_right_bar.add_theme_constant_override("separation", 8)
	root_ctrl.add_child(top_right_bar)

	toggle_hud_btn = Button.new()
	toggle_hud_btn.text = "HUD [H]"
	toggle_hud_btn.pressed.connect(toggle_hud)
	top_right_bar.add_child(toggle_hud_btn)

	dm_btn = Button.new()
	dm_btn.text = "Panel DM [Tab]"
	dm_btn.pressed.connect(func(): dm_toggle_requested.emit())
	top_right_bar.add_child(dm_btn)

	# Cinematic caption box (bottom-center)
	cinematic_panel = PanelContainer.new()
	cinematic_panel.position = Vector2(330, 740)
	cinematic_panel.custom_minimum_size = Vector2(940, 96)
	cinematic_panel.visible = false
	cinematic_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.03, 0.04, 0.06, 0.90), Color(0.84, 0.70, 0.42, 0.85)))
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
	_style_label(cin_caption_lbl, 15, Color("#dce6f0"), false)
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
	event_panel.position = Vector2(20, 155)
	event_panel.custom_minimum_size = Vector2(540, 0)
	event_panel.visible = false
	event_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.06, 0.08, 0.12, 0.92), Color(0.78, 0.63, 0.36, 0.9)))
	root_ctrl.add_child(event_panel)

	var ev_v := VBoxContainer.new()
	ev_v.add_theme_constant_override("separation", 6)
	event_panel.add_child(ev_v)

	ev_title_lbl = Label.new()
	_style_label(ev_title_lbl, 18, Color("#f6dfb0"), true)
	ev_v.add_child(ev_title_lbl)

	ev_prompt_lbl = Label.new()
	ev_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_style_label(ev_prompt_lbl, 14, Color("#e2eaf2"), false)
	ev_v.add_child(ev_prompt_lbl)

	ev_actor_row = HBoxContainer.new()
	ev_actor_row.add_theme_constant_override("separation", 8)
	ev_v.add_child(ev_actor_row)

	var actor_lbl := Label.new()
	actor_lbl.text = "Personaje activo:"
	_style_label(actor_lbl, 13, Color("#eadbc0"), false)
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
	_style_label(ev_result_lbl, 14, Color("#7ef0d6"), false)
	ev_v.add_child(ev_result_lbl)

	ev_buttons_box = VBoxContainer.new()
	ev_buttons_box.add_theme_constant_override("separation", 4)
	ev_v.add_child(ev_buttons_box)

func toggle_hud() -> void:
	_hud_visible = not _hud_visible
	hud_panel.visible = _hud_visible
	if party_strip_box.get_parent():
		party_strip_box.get_parent().visible = _hud_visible

func set_projector_clean_mode(is_clean: bool) -> void:
	if top_right_bar:
		top_right_bar.visible = not is_clean

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			toggle_hud()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB or event.keycode == KEY_F6:
			dm_toggle_requested.emit()
			get_viewport().set_input_as_handled()

func update_from_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var dir_lbl := "Vuelta ←" if String(snap.get("direction", "outbound")) == "return" else "Ida →"
	route_lbl.text = "%s · %s" % [String(snap.get("route_name", "Viaje")), dir_lbl]
	segment_lbl.text = String(snap.get("segment_name", ""))
	var trav := float(snap.get("traveled_km", 0.0))
	var tot := float(snap.get("total_km", 1.0))
	var tide_lbl := String(snap.get("tide", {}).get("label", "Bajamar"))
	var w_lbl := String(snap.get("weather", {}).get("weather_str", "clear")).capitalize()
	meta_lbl.text = "%s (%s) · %.2f / %.2f km · Clima: %s · Marea: %s" % [
		String(snap.get("clock_hhmm", "08:00")),
		String(snap.get("day_phase", "Día")),
		trav, tot, w_lbl, tide_lbl
	]
	progress_bar.value = float(snap.get("progress_ratio", 0.0))

	# Party marching formation strip (spoiler-free)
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
		_style_label(l, 13, Color("#eadbc0"), false)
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
	var tide_opts: Array = snap.get("tide", {}).get("tactical_options", [])
	var blocked_tide := bool(snap.get("tide", {}).get("blocked", false))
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
		var t_key := "%s_%s_%s" % [String(snap.get("segment_id", "")), String(snap.get("tide", {}).get("label", "")), _selected_actor_id]
		ev_title_lbl.text = "Marea en %s" % String(snap.get("segment_name", ""))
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
