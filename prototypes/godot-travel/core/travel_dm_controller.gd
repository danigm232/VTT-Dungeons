class_name TravelDMController
extends CanvasLayer
## Unified Stormwreck VTT DM Interface adapted for Travel System 2D.
## Renders the exact same DmHeader, DmSideRail, DmSideDrawer, DmMapToolsWrap,
## filigree DmWin_* windows, DmBottomDock, Connection/QR drawer, and Obsidian / Parchment / Astral
## style switcher as 3D campaign maps, strictly isolated on CanvasLayer 25 for DM role only.

const _RES_SCHEME := "res:" + "//"

const WEATHER_BUTTONS := [
	["clear", "Despejado"],
	["breeze", "Brisa"],
	["overcast", "Nublado"],
	["mist", "Niebla"],
	["rain", "Lluvia"],
	["storm", "Tormenta"],
]

const TIDE_BUTTONS := [
	["auto", "Auto"],
	["low", "Bajamar"],
	["rising", "Subiendo"],
	["high", "Pleamar"],
]

const BOAT_LOCATIONS_ES := [
	["retiro_pier", "Embarcadero Retiro"],
	["camp_playa", "Cala Lateral (Playa)"],
	["pleamar_b1", "Pleamar (B1)"],
	["pecio_south", "Pecio (Sur)"],
	["hot_springs", "Aguas Termales"],
	["in_transit", "En travesía"],
]

const PECIO_STATES_ES := {
	"undiscovered": "Sin descubrir",
	"discovered_intact": "Descubierto intacto",
	"c1_shrouds_boarded": "Abordado por C1 (Jarcia)",
	"c9_hull_breached": "Acceso por C9 (Brecha)",
	"harpy_returned": "Arpía regresada",
	"talisman_recovered": "Talismán recuperado",
	"curse_broken_mist": "Maldición rota (Niebla)",
	"vanished_forever": "Desvanecido para siempre",
}

const MICRO_EVENTS_ES := [
	["micro_bird_flock", "Bandada de aves"],
	["micro_wind_gust", "Ráfaga de viento"],
	["micro_sea_creature", "Criatura marina"],
	["micro_pebble_fall", "Desprendimiento"],
	["micro_shy_critter", "Fauna esquiva"],
	["micro_mist_parting", "Claro en la niebla"],
	["micro_rainbow", "Arcoíris tras lluvia"],
]

const TABLE_MAPS := [
	["retiro", "Retiro del Dragón"],
	["pleamar", "Cuevas de Pleamar"],
	["camp-bosque", "Bosque camino a Pleamar"],
	["camp-playa", "Campamento · Playa"],
	["camp-a1", "Campamento · Celdas A1"],
	["pecio", "Pecio Rosa de los Vientos"],
]

# Compatibility & Test Contract Fields
var panel: Control
var scroll: ScrollContainer
var dm_notes_lbl: Label
var save_status_lbl: Label
var physical_die_spin: SpinBox
var pecio_state_opt: OptionButton
var pecio_entry_opt: OptionButton
var boat_loc_opt: OptionButton
var event_pick_opt: OptionButton
var cin_pick_opt: OptionButton
var section_headers: Array[String] = []
var advanced_drawers: Dictionary = {} ## drawer_id -> VBoxContainer
var dm_root: Control = null
var header_bar: PanelContainer = null
var general_dm_areas: Array[String] = []

# Unified VTT DM HUD Contract Fields (for shared dm_style/appearance.gd)
var ui # TravelController
var root: Control
var appearance = null
var hdr_title_lbl: Label
var hdr_sub_lbl: Label
var hdr_req_chip: Label
var hdr_mode_chip: Label
var hdr_proj_chip: Label
var _hdr_hide_btn: Button
var _hud_restore_btn: Button

var drawer_panel: PanelContainer
var drawer_open: bool = false
var drawer_tab: String = "layout"
var drawer_title: Label
var drawer_icon: TextureRect
var drawer_body: VBoxContainer
var rail_buttons: Dictionary = {}
var _drawer_tab_boxes: Dictionary = {}

var map_tools_bar: PanelContainer
var map_tools_pop: PanelContainer
var map_tools_pop_body: VBoxContainer
var _active_map_tab: String = "" # "", "route", "climate", "scenes"

var win_exploration: PanelContainer
var win_encounter: PanelContainer
var win_players: PanelContainer
var win_combat: PanelContainer = null

var _exp_route_lbl: Label
var _exp_meta_lbl: Label
var _exp_seg_lbl: Label
var _exp_progress_bar: ProgressBar
var _party_cards_box: VBoxContainer
var _clock_readout_lbl: Label

var dock_buttons: Dictionary = {}
var win_visibility: Dictionary = {
	"map_tools": true,
	"exploration": true,
	"encounter": true,
	"players": true,
}
var win_collapsed: Dictionary = {
	"exploration": false,
	"encounter": true,
	"players": false,
}
var hud_hidden: bool = false
var _collapse_buttons: Dictionary = {}
var _win_scrolls: Dictionary = {}
var _win_seps: Dictionary = {}
var _was_event_active: bool = false
var _last_party_sig: String = ""
var _last_snap: Dictionary = {}

var _controller: Node = null
var _theme_kit = null
var _title_font: Font = null
var _body_font: Font = null

func _ready() -> void:
	layer = 25
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_shared_modules()
	_build_panel()

func bind_controller(ctrl: Node) -> void:
	_controller = ctrl
	ui = ctrl
	if appearance and not appearance.ui and is_instance_valid(root):
		appearance.setup(self)

func _resolve_shared_modules() -> void:
	var tk_path := _RES_SCHEME + "scripts/vtt_ui_theme.gd"
	if ResourceLoader.exists(tk_path):
		_theme_kit = load(tk_path)
	_title_font = _theme_kit.get_title_font() if _theme_kit else TravelResourceResolver.resolve_ui_font("Metamorphous-Regular.ttf")
	_body_font = _theme_kit.get_body_font(false) if _theme_kit else TravelResourceResolver.resolve_ui_font("Almendra-Regular.ttf")

func toggle_panel() -> void:
	if not visible:
		visible = true
		return
	drawer_open = not drawer_open
	_rebuild_drawer()

func toggle_hud_hidden() -> void:
	set_hud_hidden(not hud_hidden)

func set_hud_hidden(hidden: bool) -> void:
	hud_hidden = hidden
	if is_instance_valid(_hud_restore_btn):
		_hud_restore_btn.visible = hud_hidden
	for child in root.get_children():
		if child == appearance or child == _hud_restore_btn:
			continue
		if child is Control:
			child.visible = not hud_hidden
	if not hud_hidden:
		_sync_windows()
		_rebuild_drawer()
		_rebuild_map_pop()
	if appearance:
		appearance.schedule_refresh()

func set_drawer_open(drawer_id: String, is_open: bool) -> void:
	if advanced_drawers.has(drawer_id):
		var d: VBoxContainer = advanced_drawers[drawer_id]
		if is_instance_valid(d):
			d.visible = is_open

func _panel_style(bg: Color = Color(0.035, 0.082, 0.094, 0.94), border: Color = Color(0.212, 0.325, 0.353, 0.88), radius: int = 10, px: int = 12, py: int = 8) -> StyleBoxFlat:
	if _theme_kit:
		return _theme_kit.make_panel_style(bg, border, radius, px, py, 1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb

func _make_window_panel(border: Color = Color(0.212, 0.325, 0.353, 0.88), radius: int = 12) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.082, 0.094, 0.92), border, radius, 14, 12))
	return pc

func _style_btn(btn: Button, kind: String = "secondary", radius: int = 8, px: int = 10, py: int = 5) -> void:
	if _theme_kit:
		_theme_kit.style_button(btn, kind, radius, px, py)
		return
	var sb := _panel_style(Color(0.08, 0.14, 0.17, 0.92), Color(0.76, 0.62, 0.36, 0.85) if kind == "primary" else Color(0.32, 0.44, 0.48, 0.72), radius, px, py)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", _panel_style(Color(0.14, 0.22, 0.25, 0.96), Color(0.88, 0.72, 0.42, 0.95), radius, px, py))
	btn.add_theme_stylebox_override("pressed", _panel_style(Color(0.22, 0.18, 0.10, 0.96), Color(0.92, 0.76, 0.44, 1.0), radius, px, py))
	if _body_font:
		btn.add_theme_font_override("font", _body_font)
	btn.add_theme_font_size_override("font_size", 14)

func _make_label(txt: String, size: int = 13, col: Color = Color("#e7e0d0"), heading: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	if heading and _title_font:
		l.add_theme_font_override("font", _title_font)
	elif _body_font:
		l.add_theme_font_override("font", _body_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _make_eyebrow(txt: String) -> Label:
	var l := _make_label(txt, 10, Color("#d2ad63"), false)
	l.set_meta("dm_tone", "accent")
	l.set_meta("dm_bold", true)
	return l

func _build_panel() -> void:
	section_headers.clear()
	advanced_drawers.clear()
	rail_buttons.clear()
	dock_buttons.clear()
	_drawer_tab_boxes.clear()
	_collapse_buttons.clear()
	_win_scrolls.clear()
	_win_seps.clear()

	root = Control.new()
	root.name = "DmInterfaceRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visibility_layer = 2
	dm_root = root
	add_child(root)
	panel = root
	general_dm_areas = [
		"Resumen y Ruta",
		"Grupo y Formación 1..N",
		"Tiempo y Velocidad",
		"Entorno, Clima y Viento",
		"Encuentros",
		"Cinematografía",
		"Guardado y Proyector",
	]

	var app_path := _RES_SCHEME + "dm_style/appearance.gd"
	if ResourceLoader.exists(app_path):
		var app_script = load(app_path)
		if app_script:
			appearance = app_script.new()
			root.add_child(appearance)
			if ui:
				appearance.setup(self)

	_build_header()
	_build_side_rail_and_drawer()
	_build_map_tools()
	_build_workspace_windows()
	_build_bottom_dock()
	_build_hud_restore_button()
	_populate_drawer_persistent_tabs()
	_sync_windows()
	if appearance:
		appearance.schedule_refresh(true)

func _build_header() -> void:
	var hdr := _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 0)
	hdr.name = "DmHeader"
	header_bar = hdr
	hdr.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.06, 0.072, 0.94), Color(0.212, 0.325, 0.353, 0.88), 0, 18, 8))
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 54
	root.add_child(hdr)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	hdr.add_child(row)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 1)
	row.add_child(title_box)
	title_box.add_child(_make_eyebrow("MESA DE DIRECCIÓN · PRIVADA"))

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 10)
	title_box.add_child(t_row)
	hdr_title_lbl = _make_label("Viaje 2D · Stormwreck", 20, Color("#f1dfba"), true)
	hdr_title_lbl.set_meta("dm_heading", true)
	t_row.add_child(hdr_title_lbl)
	hdr_sub_lbl = _make_label("Travesía", 12, Color("#9ca9a6"))
	t_row.add_child(hdr_sub_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var req_pill := _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 999)
	req_pill.add_theme_stylebox_override("panel", _panel_style(Color(0.063, 0.129, 0.149, 0.95), Color(0.212, 0.325, 0.353, 0.88), 999, 10, 4))
	row.add_child(req_pill)
	hdr_req_chip = _make_label("Sin encuentro", 12, Color("#e7e0d0"))
	req_pill.add_child(hdr_req_chip)

	var mode_pill := _make_window_panel(Color(0.396, 0.761, 0.541, 1.0), 999)
	mode_pill.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.16, 0.13, 0.90), Color(0.396, 0.761, 0.541, 1.0), 999, 10, 4))
	row.add_child(mode_pill)
	hdr_mode_chip = _make_label("Viaje 2D", 12, Color("#65c28a"))
	mode_pill.add_child(hdr_mode_chip)

	var proj_pill := _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 999)
	proj_pill.add_theme_stylebox_override("panel", _panel_style(Color(0.063, 0.129, 0.149, 0.95), Color(0.212, 0.325, 0.353, 0.88), 999, 10, 4))
	row.add_child(proj_pill)
	hdr_proj_chip = _make_label("● Proyector listo [F3]", 12, Color("#f1d895"))
	proj_pill.add_child(hdr_proj_chip)

	_hdr_hide_btn = Button.new()
	_hdr_hide_btn.name = "DmHideHudButton"
	_hdr_hide_btn.text = "👁 Ocultar [H]"
	_hdr_hide_btn.tooltip_text = "Ocultar temporalmente la interfaz del DM (pulsa H para alternar)"
	_style_btn(_hdr_hide_btn, "secondary", 999, 10, 5)
	_hdr_hide_btn.pressed.connect(func(): toggle_hud_hidden())
	row.add_child(_hdr_hide_btn)

	var save_btn := Button.new()
	save_btn.text = "Guardar mesa"
	_style_btn(save_btn, "primary", 999, 12, 5)
	save_btn.pressed.connect(func():
		var res := _send_ret({"action": "save_state"})
		if save_status_lbl:
			save_status_lbl.text = "Estado guardado atómicamente." if bool(res.get("ok", false)) else "Error al guardar estado."
	)
	row.add_child(save_btn)

func _build_side_rail_and_drawer() -> void:
	var rail := _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 0)
	rail.name = "DmSideRail"
	rail.add_theme_stylebox_override("panel", _panel_style(Color(0.028, 0.065, 0.078, 0.94), Color(0.212, 0.325, 0.353, 0.88), 0, 6, 10))
	rail.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	rail.offset_top = 54
	rail.offset_bottom = 0
	rail.offset_right = 86
	root.add_child(rail)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 8)
	rail.add_child(rvb)

	var tabs := [
		["layout", "⊞\nMesa", "Mesa", "layout"],
		["climate", "☀\nClima", "Clima", "sun"],
		["audio", "♪\nSonido", "Sonido", "sound"],
		["connection", "⇄\nConexión", "Conexión", "party"],
		["settings", "⚙\nAjustes", "Ajustes", "settings"],
	]
	for t in tabs:
		var t_id: String = t[0]
		var tb := Button.new()
		tb.text = t[1]
		tb.custom_minimum_size = Vector2(70, 58)
		_style_btn(tb, "ghost", 10, 4, 6)
		if appearance:
			appearance.rail_button(tb, t[2], t[3])
		tb.pressed.connect(func():
			if drawer_open and drawer_tab == t_id:
				drawer_open = false
			else:
				drawer_open = true
				drawer_tab = t_id
			_rebuild_drawer()
		)
		rvb.add_child(tb)
		rail_buttons[t_id] = tb

	drawer_panel = _make_window_panel(Color(0.824, 0.678, 0.388, 1.0), 12)
	drawer_panel.name = "DmSideDrawer"
	drawer_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	drawer_panel.offset_left = 96
	drawer_panel.offset_top = 64
	drawer_panel.offset_right = 468
	drawer_panel.offset_bottom = -78
	drawer_panel.visible = false
	root.add_child(drawer_panel)

	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 8)
	drawer_panel.add_child(d_vb)

	var d_hdr := HBoxContainer.new()
	d_vb.add_child(d_hdr)
	d_hdr.add_theme_constant_override("separation", 8)
	if appearance:
		drawer_icon = appearance.glyph("book", 20)
		d_hdr.add_child(drawer_icon)
	drawer_title = _make_label("Mesa y Viaje", 18, Color("#f1dfba"), true)
	drawer_title.set_meta("dm_heading", true)
	drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hdr.add_child(drawer_title)
	var d_close := Button.new()
	d_close.text = "✕"
	d_close.set_meta("dm_ghost", true)
	_style_btn(d_close, "ghost", 6, 8, 2)
	d_close.pressed.connect(func():
		drawer_open = false
		_rebuild_drawer()
	)
	d_hdr.add_child(d_close)
	d_vb.add_child(HSeparator.new())

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d_vb.add_child(scroll)

	drawer_body = VBoxContainer.new()
	drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_body.add_theme_constant_override("separation", 8)
	scroll.add_child(drawer_body)

func _build_map_tools() -> void:
	var wrap := VBoxContainer.new()
	wrap.name = "DmMapToolsWrap"
	wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	wrap.offset_left = 96
	wrap.offset_top = 62
	wrap.offset_right = 450
	wrap.add_theme_constant_override("separation", 6)
	root.add_child(wrap)

	map_tools_bar = _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 999)
	map_tools_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.082, 0.094, 0.92), Color(0.212, 0.325, 0.353, 0.88), 999, 8, 5))
	wrap.add_child(map_tools_bar)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 4)
	map_tools_bar.add_child(brow)
	for tab in [["route", "🗺 Ruta / Mapas"], ["climate", "☀ Clima y Marea"], ["dice", "🎲 Dados y Escena"]]:
		var tid: String = tab[0]
		var b := Button.new()
		b.name = "DmMapTool_" + tid
		b.text = tab[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_btn(b, "secondary", 999, 10, 4)
		b.pressed.connect(func():
			_active_map_tab = "" if _active_map_tab == tid else tid
			_rebuild_map_pop()
		)
		brow.add_child(b)

	map_tools_pop = _make_window_panel(Color(0.824, 0.678, 0.388, 1.0), 10)
	map_tools_pop.name = "DmMapToolsPopover"
	map_tools_pop.visible = false
	wrap.add_child(map_tools_pop)

	var pop_scroll := ScrollContainer.new()
	pop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pop_scroll.custom_minimum_size = Vector2(340, 220)
	map_tools_pop.add_child(pop_scroll)
	map_tools_pop_body = VBoxContainer.new()
	map_tools_pop_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_tools_pop_body.add_theme_constant_override("separation", 6)
	pop_scroll.add_child(map_tools_pop_body)

func _build_workspace_windows() -> void:
	var left_scroll := ScrollContainer.new()
	left_scroll.name = "DmLeftScroll"
	left_scroll.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_scroll.offset_left = 96
	left_scroll.offset_top = 112
	left_scroll.offset_right = 450
	left_scroll.offset_bottom = -78
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(left_scroll)

	var left_col := VBoxContainer.new()
	left_col.name = "DmLeftColumn"
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_scroll.add_child(left_col)

	# Left Window 1: Exploration / Journey Overview
	win_exploration = _create_window("Travesía y Relato", "exploration", left_col)
	var exp_vb := win_exploration.find_child("WindowBody", true, false) as VBoxContainer
	_exp_route_lbl = _make_label("Retiro → Pleamar", 15, Color("#f1dfba"), true)
	_exp_route_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_vb.add_child(_exp_route_lbl)
	_exp_meta_lbl = _make_label("12:00 · Día · Despejado · Baja", 12, Color("#9ca9a6"))
	_exp_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_vb.add_child(_exp_meta_lbl)
	_exp_seg_lbl = _make_label("Tramo actual · 0.0 / 0.0 km", 12, Color("#e7e0d0"))
	_exp_seg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_vb.add_child(_exp_seg_lbl)
	_exp_progress_bar = ProgressBar.new()
	_exp_progress_bar.min_value = 0.0
	_exp_progress_bar.max_value = 100.0
	_exp_progress_bar.show_percentage = false
	_exp_progress_bar.custom_minimum_size = Vector2(0, 12)
	exp_vb.add_child(_exp_progress_bar)

	dm_notes_lbl = _make_label("Sin encuentro activo.", 12, Color("#ffd090"))
	dm_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_vb.add_child(dm_notes_lbl)

	var q_row := _hbox(exp_vb)
	var q_pause := _btn(q_row, "▶ Pausa / Seguir", {"action": "toggle_pause"}, "secondary")
	q_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var q_sum := _btn(q_row, "Resumir tramo", {"action": "summarize_segment"}, "secondary")
	q_sum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var q_arr := _btn(q_row, "Llegar ahora", {"action": "complete_arrival"}, "primary")
	q_arr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var q_camp := _btn(q_row, "⛺ Desvío a Campamento", {"action": "camp_detour"}, "secondary")
	q_camp.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Left Window 2: 5. Encuentros (minimized during peaceful exploration, opens on encounter!)
	win_encounter = _create_window("Encuentros y Peligros", "encounter", left_col)
	var enc_vb := win_encounter.find_child("WindowBody", true, false) as VBoxContainer
	section_headers.append("5. Encuentros")
	var erow := _hbox(enc_vb)
	_btn(erow, "Aguas Termales", {"action": "trigger_event", "value": "enc_hot_springs_stir"}, "secondary")
	_btn(erow, "Kobolds", {"action": "trigger_event", "value": "enc_renegade_kobolds"}, "secondary")
	_btn(erow, "Oso Lechuza", {"action": "trigger_event", "value": "enc_owlbear_skirmish"}, "secondary")

	var crow := _hbox(enc_vb)
	_btn(crow, "Victoria", {"action": "resolve_combat", "value": "victory"}, "primary")
	_btn(crow, "Derrota (Rescate)", {"action": "resolve_combat", "value": "defeat"}, "danger")
	_btn(crow, "Huida", {"action": "resolve_combat", "value": "flee"}, "secondary")
	_btn(crow, "Negociación", {"action": "resolve_combat", "value": "negotiated"}, "secondary")
	_btn(crow, "Rendición", {"action": "resolve_combat", "value": "surrender"}, "secondary")
	_btn(crow, "Inconcluso", {"action": "resolve_combat", "value": "inconclusive"}, "secondary")

	var adv_ev := _add_collapsible(enc_vb, "adv_events", "Avanzado: Catálogo completo de eventos (21)")
	var ev_sel_row := _hbox(adv_ev)
	event_pick_opt = OptionButton.new()
	event_pick_opt.custom_minimum_size = Vector2(200, 0)
	event_pick_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_pick_opt.clip_text = true
	var defs := StormwreckEncounters.get_all_definitions()
	for k in defs.keys():
		event_pick_opt.add_item(String(defs[k]["title"]))
		event_pick_opt.set_item_metadata(event_pick_opt.item_count - 1, k)
	ev_sel_row.add_child(event_pick_opt)
	var fire_ev := Button.new()
	fire_ev.text = "Lanzar"
	_style_btn(fire_ev, "primary", 6, 8, 4)
	fire_ev.pressed.connect(func():
		var key := String(event_pick_opt.get_item_metadata(event_pick_opt.selected))
		_send({"action": "trigger_event", "value": key})
	)
	ev_sel_row.add_child(fire_ev)

	# Right Column: 2. Grupo y Marcha
	var right_scroll := ScrollContainer.new()
	right_scroll.name = "DmRightScroll"
	right_scroll.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right_scroll.offset_left = -428
	right_scroll.offset_top = 64
	right_scroll.offset_right = -14
	right_scroll.offset_bottom = -78
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(right_scroll)

	var right_col := VBoxContainer.new()
	right_col.name = "DmRightColumn"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_scroll.add_child(right_col)

	win_players = _create_window("Grupo y Marcha", "players", right_col)
	var pl_vb := win_players.find_child("WindowBody", true, false) as VBoxContainer
	section_headers.append("2. Grupo")
	var rp := _hbox(pl_vb)
	_btn(rp, "Sigiloso", {"action": "set_pace", "value": "slow"}, "secondary")
	_btn(rp, "Normal", {"action": "set_pace", "value": "normal"}, "secondary")
	_btn(rp, "Rápido (-5 PP)", {"action": "set_pace", "value": "fast"}, "secondary")
	var g2 := _hbox(pl_vb)
	_btn(g2, "🔥 Antorcha On/Off", {"action": "toggle_torch"}, "secondary")
	_btn(g2, "↺ Rotar Vanguardia", {"action": "rotate_vanguard"}, "secondary")

	_party_cards_box = VBoxContainer.new()
	_party_cards_box.add_theme_constant_override("separation", 6)
	pl_vb.add_child(_party_cards_box)

	# V3.1 Dynamic Formation 1..N, Separation, Camera Focus & Individual Control Tools
	var adv_form := _add_collapsible(pl_vb, "adv_v31_formation", "Formación 1..N, Separación y Viento (V3.1)")
	var f1 := _hbox(adv_form)
	_btn(f1, "Confirmar Prep.", {"action": "dm_confirm_preparation"}, "primary")
	_btn(f1, "Reabrir Prep.", {"action": "dm_reopen_preparation"}, "secondary")
	_btn(f1, "Reagrupar todos", {"action": "dm_regroup_all"}, "primary")
	_btn(f1, "Parar todos", {"action": "dm_stop_all"}, "secondary")
	var f2 := _hbox(adv_form)
	_btn(f2, "Auto todos ON", {"action": "dm_set_auto_march_all", "value": true}, "secondary")
	_btn(f2, "Auto todos OFF", {"action": "dm_set_auto_march_all", "value": false}, "secondary")
	_btn(f2, "+ Añadir Blepp", {"action": "dm_add_participant", "participant": {"id": "npc_blepp", "name": "Blepp", "role": "Kobold guía", "control_kind": "ally_npc", "sprite_id": "sw-kobold"}}, "secondary")
	var f3 := _hbox(adv_form)
	_btn(f3, "Cámara: Grupo", {"action": "dm_set_camera_focus", "value": "group"}, "secondary")
	_btn(f3, "Foco: Activo", {"action": "dm_set_camera_focus", "value": "cleric"}, "secondary")
	_btn(f3, "Sep. 15 m", {"action": "dm_set_max_separation", "value": 15.0}, "secondary")
	_btn(f3, "Sep. 25 m", {"action": "dm_set_max_separation", "value": 25.0}, "secondary")
	var f4 := _hbox(adv_form)
	for wp in [["auto", "Viento Auto"], ["calm", "Calma"], ["breeze", "Brisa"], ["strong", "Fuerte"], ["storm", "Tormenta"]]:
		_btn(f4, wp[1], {"action": "dm_set_wind", "value": wp[0]}, "secondary")

	var adv_dice := _add_collapsible(pl_vb, "adv_dice", "Avanzado: Dados de mesa física vs digital")
	var drow := _hbox(adv_dice)
	_btn(drow, "Modo Digital", {"action": "set_dice_mode", "value": "digital"}, "secondary")
	_btn(drow, "Modo Físico", {"action": "set_dice_mode", "value": "physical"}, "secondary")
	physical_die_spin = SpinBox.new()
	physical_die_spin.min_value = 1
	physical_die_spin.max_value = 20
	physical_die_spin.value = 15
	drow.add_child(physical_die_spin)
	var push_btn := Button.new()
	push_btn.text = "Fijar d20"
	_style_btn(push_btn, "primary", 6, 8, 4)
	push_btn.pressed.connect(func():
		_send({"action": "push_physical_die", "value": int(physical_die_spin.value)})
	)
	drow.add_child(push_btn)

func _populate_drawer_persistent_tabs() -> void:
	# Build persistent subtrees for "layout" (Viaje / Descanso / Guardado), "climate" (Tiempo / Entorno),
	# and "audio" (Cinematografía / Audio) so B4-14 section_headers/advanced_drawers remain always valid.
	var layout_box := VBoxContainer.new()
	layout_box.name = "Tab_layout"
	layout_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout_box.add_theme_constant_override("separation", 8)
	drawer_body.add_child(layout_box)
	_drawer_tab_boxes["layout"] = layout_box

	# 1. VIAJE
	var s1 := _make_drawer_card(layout_box, "1. VIAJE Y NAVEGACIÓN")
	section_headers.append("1. Viaje")
	var rsel := _hbox(s1)
	var route_opt := OptionButton.new()
	route_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for rspec in [["P1", "P1 · Acantilados"], ["P2", "P2 · Calas"], ["P3", "P3 · Bote Pleamar"], ["R1", "R1 · Bote Pecio"]]:
		route_opt.add_item(rspec[1])
		route_opt.set_item_metadata(route_opt.item_count - 1, rspec[0])
	rsel.add_child(route_opt)
	var dir_opt := OptionButton.new()
	dir_opt.add_item("Ida →")
	dir_opt.set_item_metadata(0, "outbound")
	dir_opt.add_item("Vuelta ←")
	dir_opt.set_item_metadata(1, "return")
	rsel.add_child(dir_opt)
	var go_route := Button.new()
	go_route.text = "Enviar"
	_style_btn(go_route, "primary", 6, 10, 5)
	go_route.pressed.connect(func():
		var rid := String(route_opt.get_item_metadata(route_opt.selected))
		var rdir := String(dir_opt.get_item_metadata(dir_opt.selected))
		_send({"action": "switch_route", "route_id": rid, "direction": rdir})
	)
	rsel.add_child(go_route)

	var vrow := _hbox(s1)
	_btn(vrow, "Pausa / Seguir", {"action": "toggle_pause"}, "secondary")
	_btn(vrow, "Invertir sentido", {"action": "reverse"}, "secondary")
	_btn(vrow, "Resumir tramo", {"action": "summarize_segment"}, "secondary")
	_btn(vrow, "Llegar ahora", {"action": "complete_arrival"}, "primary")

	var adv_viaje := _add_collapsible(s1, "adv_viaje", "Avanzado: Bote único y estado del Pecio")
	var brow := _hbox(adv_viaje)
	boat_loc_opt = OptionButton.new()
	boat_loc_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for loc in BOAT_LOCATIONS_ES:
		boat_loc_opt.add_item(loc[1])
		boat_loc_opt.set_item_metadata(boat_loc_opt.item_count - 1, loc[0])
	brow.add_child(boat_loc_opt)
	var set_boat := Button.new()
	set_boat.text = "Reubicar bote"
	_style_btn(set_boat, "secondary", 6, 8, 4)
	set_boat.pressed.connect(func():
		_send({"action": "set_rowboat_location", "value": String(boat_loc_opt.get_item_metadata(boat_loc_opt.selected))})
	)
	brow.add_child(set_boat)

	var prow := _hbox(adv_viaje)
	pecio_state_opt = OptionButton.new()
	pecio_state_opt.custom_minimum_size = Vector2(200, 0)
	pecio_state_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pecio_state_opt.clip_text = true
	for ps in TravelTypes.PECIO_NARRATIVE_STATES:
		pecio_state_opt.add_item(String(PECIO_STATES_ES.get(ps, ps)))
		pecio_state_opt.set_item_metadata(pecio_state_opt.item_count - 1, ps)
	prow.add_child(pecio_state_opt)
	var set_pecio := Button.new()
	set_pecio.text = "Fijar Pecio"
	_style_btn(set_pecio, "secondary", 6, 8, 4)
	set_pecio.pressed.connect(func():
		_send({"action": "set_pecio_state", "value": String(pecio_state_opt.get_item_metadata(pecio_state_opt.selected))})
	)
	prow.add_child(set_pecio)

	var erow_p := _hbox(adv_viaje)
	pecio_entry_opt = OptionButton.new()
	pecio_entry_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pecio_entry_opt.add_item("C1 · Jarcia y cubierta")
	pecio_entry_opt.set_item_metadata(0, "c1_shrouds")
	pecio_entry_opt.add_item("C9 · Brecha de popa")
	pecio_entry_opt.set_item_metadata(1, "c9_hull_breach")
	erow_p.add_child(pecio_entry_opt)
	var set_ep := Button.new()
	set_ep.text = "Fijar acceso"
	_style_btn(set_ep, "secondary", 6, 8, 4)
	set_ep.pressed.connect(func():
		_send({"action": "set_pecio_entry", "value": String(pecio_entry_opt.get_item_metadata(pecio_entry_opt.selected))})
	)
	erow_p.add_child(set_ep)

	# 6. DESCANSO
	var s6 := _make_drawer_card(layout_box, "6. DESCANSO Y CAMPAMENTO")
	section_headers.append("6. Descanso")
	var dsc_row := _hbox(s6)
	_btn(dsc_row, "Descanso corto (1h)", {"action": "short_rest"}, "secondary")
	_btn(dsc_row, "Descanso largo (8h)", {"action": "long_rest"}, "secondary")
	_btn(dsc_row, "⛺ Desvío a Campamento", {"action": "camp_detour"}, "primary")

	# 8. GUARDADO + VENTANAS DE MESA
	var s8 := _make_drawer_card(layout_box, "8. GUARDADO Y VENTANAS")
	section_headers.append("8. Guardado")
	var sv_row := _hbox(s8)
	var save_btn := Button.new()
	save_btn.text = "Guardar estado ahora"
	_style_btn(save_btn, "primary", 6, 8, 5)
	save_btn.pressed.connect(func():
		var res := _send_ret({"action": "save_state"})
		if save_status_lbl:
			save_status_lbl.text = "Estado guardado atómicamente." if bool(res.get("ok", false)) else "Error al guardar estado."
	)
	sv_row.add_child(save_btn)
	var load_btn := Button.new()
	load_btn.text = "Recargar guardado"
	_style_btn(load_btn, "secondary", 6, 8, 5)
	load_btn.pressed.connect(func():
		var res := _send_ret({"action": "load_state"})
		if save_status_lbl:
			save_status_lbl.text = "Guardado restaurado." if bool(res.get("ok", false)) else "Sin archivo de guardado previo."
	)
	sv_row.add_child(load_btn)
	save_status_lbl = _make_label("Guardado atómico disponible (sin afectar datos de mesa).", 12, Color("#9ec4cf"))
	save_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s8.add_child(save_status_lbl)

	var hud_proj := _hbox(s8)
	_btn(hud_proj, "Proyector HUD ON", {"action": "dm_toggle_projector_hud", "value": true}, "secondary")
	_btn(hud_proj, "Proyector HUD OFF", {"action": "dm_toggle_projector_hud", "value": false}, "secondary")

	for wkey in [["exploration", "Travesía y relato"], ["players", "Grupo y marcha"], ["encounter", "Encuentros y peligros"]]:
		var wk: String = wkey[0]
		var chk := CheckButton.new()
		chk.text = wkey[1]
		chk.button_pressed = bool(win_visibility.get(wk, true))
		chk.toggled.connect(func(v): set_window_visible(wk, v))
		s8.add_child(chk)

	# TAB CLIMATE (3. Tiempo + 4. Entorno)
	var climate_box := VBoxContainer.new()
	climate_box.name = "Tab_climate"
	climate_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	climate_box.add_theme_constant_override("separation", 8)
	climate_box.visible = false
	drawer_body.add_child(climate_box)
	_drawer_tab_boxes["climate"] = climate_box

	var s3 := _make_drawer_card(climate_box, "3. TIEMPO Y VELOCIDAD")
	section_headers.append("3. Tiempo")
	_clock_readout_lbl = _make_label("Día 1 · 12:00", 16, Color("#f1dfba"), true)
	s3.add_child(_clock_readout_lbl)
	var srow := _hbox(s3)
	for sp in [0.5, 1.0, 2.0, 4.0]:
		_btn(srow, "%sx" % str(sp), {"action": "set_speed", "value": sp}, "secondary")
	_btn(srow, "+15 min", {"action": "advance_minutes", "value": 15.0}, "secondary")
	_btn(srow, "Esperar 30m", {"action": "wait_minutes", "value": 30.0}, "secondary")
	var trow := _hbox(s3)
	_btn(trow, "Amanecer", {"action": "set_hour", "value": 6.2}, "secondary")
	_btn(trow, "☀ Día", {"action": "set_hour", "value": 13.0}, "secondary")
	_btn(trow, "🌇 Atardecer", {"action": "set_hour", "value": 19.0}, "secondary")
	_btn(trow, "☾ Noche", {"action": "set_hour", "value": 22.5}, "secondary")

	var s4 := _make_drawer_card(climate_box, "4. ENTORNO Y MAREA")
	section_headers.append("4. Entorno")
	var wrow := _hbox(s4)
	for wb in WEATHER_BUTTONS:
		_btn(wrow, wb[1], {"action": "set_weather", "value": wb[0]}, "secondary")
	var mrow := _hbox(s4)
	for mb in TIDE_BUTTONS:
		_btn(mrow, "Marea: " + mb[1], {"action": "set_tide", "value": mb[0]}, "secondary")

	var adv_fx := _add_collapsible(s4, "adv_env_fx", "Avanzado: Clima dinámico y microeventos")
	var fxrow := _hbox(adv_fx)
	_btn(fxrow, "Efectos reducidos", {"action": "toggle_reduced_effects"}, "secondary")
	_btn(fxrow, "Relámpago", {"action": "trigger_lightning"}, "secondary")
	var micro_opt := OptionButton.new()
	micro_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for mpair in MICRO_EVENTS_ES:
		micro_opt.add_item(mpair[1])
		micro_opt.set_item_metadata(micro_opt.item_count - 1, mpair[0])
	fxrow.add_child(micro_opt)
	var fire_micro := Button.new()
	fire_micro.text = "Lanzar"
	_style_btn(fire_micro, "primary", 6, 8, 4)
	fire_micro.pressed.connect(func():
		_send({"action": "trigger_micro_event", "value": String(micro_opt.get_item_metadata(micro_opt.selected))})
	)
	fxrow.add_child(fire_micro)

	# TAB AUDIO (7. Cinematografía + Audio/Escena)
	var audio_box := VBoxContainer.new()
	audio_box.name = "Tab_audio"
	audio_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_box.add_theme_constant_override("separation", 8)
	audio_box.visible = false
	drawer_body.add_child(audio_box)
	_drawer_tab_boxes["audio"] = audio_box

	var s7 := _make_drawer_card(audio_box, "7. CINEMATOGRAFÍA Y SILENCIO")
	section_headers.append("7. Cinematografía")
	var cquick := _hbox(s7)
	var pause_cin := Button.new()
	pause_cin.text = "⏸ Pausar escena"
	_style_btn(pause_cin, "secondary", 6, 8, 4)
	pause_cin.pressed.connect(func():
		if _controller and _controller.get("presentation"):
			_controller.get("presentation").call("toggle_pause")
	)
	cquick.add_child(pause_cin)
	var skip_cin := Button.new()
	skip_cin.text = "▶ Saltar escena"
	_style_btn(skip_cin, "secondary", 6, 8, 4)
	skip_cin.pressed.connect(func():
		if _controller and _controller.get("presentation"):
			_controller.get("presentation").call("skip_active")
	)
	cquick.add_child(skip_cin)
	var adv_cin := _add_collapsible(s7, "adv_cinematics", "Avanzado: Lanzar secuencia cinematográfica")
	var cin_row := _hbox(adv_cin)
	cin_pick_opt = OptionButton.new()
	cin_pick_opt.custom_minimum_size = Vector2(200, 0)
	cin_pick_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cin_pick_opt.clip_text = true
	for cid in TravelTypes.CINEMATICS:
		var cmeta: Dictionary = TravelTypes.CINEMATICS[cid] if typeof(TravelTypes.CINEMATICS) == TYPE_DICTIONARY else {}
		var cname := String(cmeta.get("title", cid))
		cin_pick_opt.add_item(cname)
		cin_pick_opt.set_item_metadata(cin_pick_opt.item_count - 1, cid)
	cin_row.add_child(cin_pick_opt)
	var fire_cin := Button.new()
	fire_cin.text = "Reproducir"
	_style_btn(fire_cin, "primary", 6, 8, 4)
	fire_cin.pressed.connect(func():
		_send({"action": "trigger_cinematic", "value": String(cin_pick_opt.get_item_metadata(cin_pick_opt.selected))})
	)
	cin_row.add_child(fire_cin)

	# Dynamic tabs container ("connection" and "settings")
	var dyn_box := VBoxContainer.new()
	dyn_box.name = "Tab_dynamic"
	dyn_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dyn_box.add_theme_constant_override("separation", 8)
	dyn_box.visible = false
	drawer_body.add_child(dyn_box)
	_drawer_tab_boxes["dynamic"] = dyn_box

func _build_bottom_dock() -> void:
	var dock := _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 999)
	dock.name = "DmBottomDock"
	dock.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.082, 0.094, 0.94), Color(0.212, 0.325, 0.353, 0.88), 999, 12, 6))
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -310
	dock.offset_top = -62
	dock.offset_right = 310
	dock.offset_bottom = -16
	root.add_child(dock)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	dock.add_child(row)

	var items := [
		["map_tools", "⌖ Ruta"],
		["exploration", "◎ Travesía"],
		["encounter", "⚔ Encuentros"],
		["players", "♙ Grupo"],
	]
	for it in items:
		var key: String = it[0]
		var b := Button.new()
		b.text = it[1]
		_style_btn(b, "pill", 999, 10, 4)
		b.pressed.connect(func(): toggle_window(key))
		row.add_child(b)
		dock_buttons[key] = b

	var panel_btn := Button.new()
	panel_btn.text = "☰ Panel DM"
	_style_btn(panel_btn, "primary", 999, 12, 4)
	panel_btn.pressed.connect(func():
		drawer_open = not drawer_open
		_rebuild_drawer()
	)
	row.add_child(panel_btn)

func _build_hud_restore_button() -> void:
	_hud_restore_btn = Button.new()
	_hud_restore_btn.name = "DmRestoreHudButton"
	_hud_restore_btn.text = "👁 Mostrar interfaz [H]"
	_hud_restore_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hud_restore_btn.offset_left = -224
	_hud_restore_btn.offset_top = 14
	_hud_restore_btn.offset_right = -14
	_hud_restore_btn.offset_bottom = 48
	_hud_restore_btn.visible = false
	_style_btn(_hud_restore_btn, "primary", 999, 14, 6)
	_hud_restore_btn.pressed.connect(func(): set_hud_hidden(false))
	root.add_child(_hud_restore_btn)

func _get_window_max_body_height(win_key: String) -> float:
	var vp_h := 720.0
	if is_instance_valid(root):
		var rect := root.get_viewport_rect()
		if rect.size.y > 100.0:
			vp_h = rect.size.y
	match win_key:
		"players":
			return clampf(vp_h * 0.62, 260.0, 620.0)
		"encounter":
			return clampf(vp_h * 0.34, 180.0, 420.0)
		_:
			return clampf(vp_h * 0.42, 200.0, 460.0)

func _create_window(title_text: String, win_key: String, parent: Control) -> PanelContainer:
	var panel_win := _make_window_panel(Color(0.212, 0.325, 0.353, 0.88), 12)
	panel_win.name = "DmWin_" + win_key
	parent.add_child(panel_win)
	panel_win.set_meta("dm_window_key", win_key)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel_win.add_child(outer)

	var hdr := HBoxContainer.new()
	outer.add_child(hdr)
	hdr.add_theme_constant_override("separation", 8)
	if appearance:
		hdr.add_child(appearance.glyph({"exploration":"book", "players":"party", "encounter":"skull"}.get(win_key, "book"), 20))
	var t := _make_label(title_text, 16, Color("#f1dfba"), true)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)

	var collapse_b := Button.new()
	collapse_b.name = "DmCollapse_" + win_key
	collapse_b.text = "−"
	collapse_b.tooltip_text = "Plegar o desplegar este panel"
	collapse_b.set_meta("dm_ghost", true)
	_style_btn(collapse_b, "ghost", 6, 7, 2)
	collapse_b.pressed.connect(func(): toggle_collapse(win_key))
	hdr.add_child(collapse_b)
	_collapse_buttons[win_key] = collapse_b

	var close_b := Button.new()
	close_b.text = "✕"
	close_b.tooltip_text = "Ocultar panel (recuperable desde la barra inferior)"
	close_b.set_meta("dm_ghost", true)
	_style_btn(close_b, "ghost", 6, 7, 2)
	close_b.pressed.connect(func(): set_window_visible(win_key, false))
	hdr.add_child(close_b)

	var sep := HSeparator.new()
	outer.add_child(sep)
	_win_seps[win_key] = sep

	var body_scroll := ScrollContainer.new()
	body_scroll.name = "WindowBodyScroll"
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.follow_focus = true
	outer.add_child(body_scroll)
	_win_scrolls[win_key] = body_scroll

	var body := VBoxContainer.new()
	body.name = "WindowBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	body_scroll.add_child(body)
	body.minimum_size_changed.connect(func():
		if is_instance_valid(body_scroll) and is_instance_valid(body):
			var max_h: float = _get_window_max_body_height(win_key)
			body_scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, max_h)
	)
	return panel_win

func set_window_visible(key: String, vis: bool) -> void:
	win_visibility[key] = vis
	_sync_windows()

func toggle_window(key: String) -> void:
	win_visibility[key] = not bool(win_visibility.get(key, true))
	_sync_windows()

func set_window_collapsed(key: String, collapsed: bool) -> void:
	win_collapsed[key] = collapsed
	_sync_windows()

func toggle_collapse(key: String) -> void:
	set_window_collapsed(key, not bool(win_collapsed.get(key, false)))

func _sync_windows() -> void:
	if hud_hidden:
		return
	if is_instance_valid(map_tools_bar):
		map_tools_bar.visible = bool(win_visibility.get("map_tools", true))
		if not map_tools_bar.visible and is_instance_valid(map_tools_pop):
			map_tools_pop.visible = false
	if is_instance_valid(win_exploration):
		win_exploration.visible = bool(win_visibility.get("exploration", true))
	if is_instance_valid(win_encounter):
		win_encounter.visible = bool(win_visibility.get("encounter", true))
	if is_instance_valid(win_players):
		win_players.visible = bool(win_visibility.get("players", true))
	for k in _win_scrolls.keys():
		var collapsed := bool(win_collapsed.get(k, false))
		var sc: Control = _win_scrolls.get(k)
		if is_instance_valid(sc):
			sc.visible = not collapsed
		var sep: Control = _win_seps.get(k)
		if is_instance_valid(sep):
			sep.visible = not collapsed
		var cb: Button = _collapse_buttons.get(k)
		if is_instance_valid(cb):
			cb.text = "+" if collapsed else "−"
	for k in dock_buttons.keys():
		var active := bool(win_visibility.get(k, false))
		_style_btn(dock_buttons[k], "pill_active" if active else "pill", 999, 10, 4)
		dock_buttons[k].set_meta("dm_active", active)
	if appearance:
		appearance.schedule_refresh()

func _rebuild_drawer() -> void:
	if not is_instance_valid(drawer_panel):
		return
	drawer_panel.visible = drawer_open
	if drawer_open:
		root.move_child(drawer_panel, root.get_child_count() - 1)
	if is_instance_valid(drawer_title):
		drawer_title.text = {"layout":"Mesa y Viaje 2D", "climate":"Clima, Hora y Marea", "audio":"Cinematografía y Silencio", "connection":"Conexión y Proyector", "settings":"Estilo y Ajustes"}.get(drawer_tab, "Panel DM")
	if appearance and is_instance_valid(drawer_icon):
		drawer_icon.texture = appearance.icon({"layout":"layout", "climate":"sun", "audio":"sound", "connection":"party", "settings":"settings"}.get(drawer_tab, "book"))
	for k in rail_buttons.keys():
		_style_btn(rail_buttons[k], "primary" if (drawer_open and drawer_tab == k) else "ghost", 10, 4, 6)
		rail_buttons[k].set_meta("dm_active", drawer_open and drawer_tab == k)

	var dyn_box: VBoxContainer = _drawer_tab_boxes.get("dynamic")
	for tk in ["layout", "climate", "audio"]:
		var tb: Control = _drawer_tab_boxes.get(tk)
		if is_instance_valid(tb):
			tb.visible = (drawer_tab == tk)
	if is_instance_valid(dyn_box):
		dyn_box.visible = drawer_tab in ["connection", "settings"]
		if drawer_open and dyn_box.visible:
			for c in dyn_box.get_children():
				dyn_box.remove_child(c)
				c.queue_free()
			if drawer_tab == "connection":
				if appearance:
					appearance.build_connection_drawer(dyn_box, _rebuild_drawer)
			elif drawer_tab == "settings":
				if appearance:
					appearance.add_style_picker(dyn_box)
				var desk := _make_drawer_card(dyn_box, "MESA Y ACCESOS DIRECTOS")
				var rec := Button.new()
				rec.text = "Recuperar todas las ventanas"
				_style_btn(rec, "primary", 8, 10, 6)
				rec.pressed.connect(func():
					win_visibility = {"map_tools": true, "exploration": true, "encounter": true, "players": true}
					win_collapsed = {"exploration": false, "encounter": false, "players": false}
					_sync_windows()
				)
				desk.add_child(rec)
				desk.add_child(_make_label("Atajos: F1 Jugador · F2 DM · F3 Proyector · H Ocultar · Tab Panel DM", 12, Color("#9ca9a6")))
	if appearance:
		appearance.schedule_refresh()

func _rebuild_map_pop() -> void:
	if not is_instance_valid(map_tools_pop):
		return
	map_tools_pop.visible = _active_map_tab != ""
	if _active_map_tab != "":
		root.move_child(map_tools_bar.get_parent(), root.get_child_count() - 1)
	if _active_map_tab == "":
		return
	for c in map_tools_pop_body.get_children():
		c.queue_free()

	if _active_map_tab == "route":
		map_tools_pop_body.add_child(_make_eyebrow("RUTA DE VIAJE 2D"))
		for rspec in [["P1", "outbound", "🧭 P1 · Retiro → Pleamar (Acantilados)"], ["P1", "return", "🧭 P1 · Pleamar → Retiro (Acantilados)"], ["P2", "outbound", "🧭 P2 · Retiro → Pleamar (Calas y marea)"], ["P3", "outbound", "⛵ P3 · Retiro → Pleamar (Bote)"], ["R1", "outbound", "⛵ R1 · Retiro → Rosa de los Vientos"]]:
			var rb := Button.new()
			rb.text = rspec[2]
			rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_style_btn(rb, "secondary", 6, 8, 4)
			var rid: String = rspec[0]
			var rdir: String = rspec[1]
			rb.pressed.connect(func():
				_send({"action": "switch_route", "route_id": rid, "direction": rdir})
				_active_map_tab = ""
				_rebuild_map_pop()
			)
			map_tools_pop_body.add_child(rb)

		var tbl := get_node_or_null("/root/StormwreckTable")
		if tbl and tbl.has_method("switch_map"):
			map_tools_pop_body.add_child(_make_eyebrow("SALTAR A MAPA 3D (CAMBIO DIRECTO DM)"))
			for mpair in TABLE_MAPS:
				var mb := Button.new()
				mb.text = "🗺 " + mpair[1]
				mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
				_style_btn(mb, "secondary", 6, 8, 4)
				var mid: String = mpair[0]
				mb.pressed.connect(func():
					_active_map_tab = ""
					_rebuild_map_pop()
					tbl.call("switch_map", mid)
				)
				map_tools_pop_body.add_child(mb)

	elif _active_map_tab == "climate":
		map_tools_pop_body.add_child(_make_eyebrow("METEOROLOGÍA RÁPIDA"))
		var wr := _hbox(map_tools_pop_body)
		for wb in WEATHER_BUTTONS:
			_btn(wr, wb[1], {"action": "set_weather", "value": wb[0]}, "secondary")
		map_tools_pop_body.add_child(_make_eyebrow("MAREA Y VELOCIDAD"))
		var mr := _hbox(map_tools_pop_body)
		for mb in TIDE_BUTTONS:
			_btn(mr, "Marea: " + mb[1], {"action": "set_tide", "value": mb[0]}, "secondary")
		var sr := _hbox(map_tools_pop_body)
		for sp in [0.5, 1.0, 2.0, 4.0]:
			_btn(sr, "%sx" % str(sp), {"action": "set_speed", "value": sp}, "secondary")

	elif _active_map_tab == "dice":
		map_tools_pop_body.add_child(_make_eyebrow("DADOS Y DESVÍO"))
		var dr := _hbox(map_tools_pop_body)
		_btn(dr, "Modo Digital", {"action": "set_dice_mode", "value": "digital"}, "secondary")
		_btn(dr, "Modo Físico", {"action": "set_dice_mode", "value": "physical"}, "secondary")
		_btn(dr, "⛺ Desvío a Campamento", {"action": "camp_detour"}, "primary")
	if appearance:
		appearance.schedule_refresh()

func _make_drawer_card(parent: Control, eyebrow_txt: String) -> VBoxContainer:
	if appearance:
		return appearance.make_section_card(parent, eyebrow_txt)
	var card := _make_window_panel(Color(0.286, 0.376, 0.400, 0.48), 8)
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	vb.add_child(_make_eyebrow(eyebrow_txt))
	return vb

func _add_collapsible(parent: Control, drawer_id: String, label_txt: String) -> VBoxContainer:
	var btn := Button.new()
	btn.text = "▸ " + label_txt
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_btn(btn, "ghost", 6, 8, 4)
	parent.add_child(btn)
	var box := VBoxContainer.new()
	box.name = "Drawer_" + drawer_id
	box.add_theme_constant_override("separation", 4)
	box.visible = false
	parent.add_child(box)
	advanced_drawers[drawer_id] = box
	btn.pressed.connect(func():
		box.visible = not box.visible
		btn.text = ("▾ " if box.visible else "▸ ") + label_txt
	)
	return box

func _hbox(parent: Control) -> Control:
	var hb := HFlowContainer.new()
	hb.add_theme_constant_override("h_separation", 5)
	hb.add_theme_constant_override("v_separation", 5)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(hb)
	return hb

func _btn(parent: Control, label: String, cmd: Dictionary, kind: String = "secondary") -> Button:
	var b := Button.new()
	b.text = label
	_style_btn(b, kind, 6, 8, 4)
	b.pressed.connect(func(): _send(cmd))
	parent.add_child(b)
	return b

func _send(cmd: Dictionary) -> void:
	if _controller and _controller.has_method("apply_dm_command"):
		_controller.call("apply_dm_command", cmd)

func _send_ret(cmd: Dictionary) -> Dictionary:
	if _controller and _controller.has_method("apply_dm_command"):
		var res = _controller.call("apply_dm_command", cmd)
		if typeof(res) == TYPE_DICTIONARY:
			return res
	return {"ok": false}

func _rebuild_party_cards(order: Array, active_aid: String) -> void:
	if not is_instance_valid(_party_cards_box):
		return
	var sig := JSON.stringify([order, active_aid])
	if sig == _last_party_sig:
		return
	_last_party_sig = sig
	for c in _party_cards_box.get_children():
		_party_cards_box.remove_child(c)
		c.queue_free()

	var slot_es := {"vanguard": "Vanguardia", "center": "Centro", "rearguard": "Retaguardia"}
	var pres_path := _RES_SCHEME + "character_sheet/presentation.gd"
	var pres = load(pres_path) if ResourceLoader.exists(pres_path) else null

	for m in order:
		var aid := String(m.get("id", ""))
		var selected := (aid == active_aid)
		var card := _make_window_panel(Color(0.824, 0.678, 0.388, 1.0) if selected else Color(0.286, 0.376, 0.400, 0.48), 6)
		card.name = "DmActorCard_" + aid
		card.set_meta("dm_card", true)
		card.set_meta("dm_selected_card", selected)
		_party_cards_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var profile_id := String(m.get("table_actor_id", aid)).to_lower()
		if profile_id == "cleric":
			profile_id = "mia"
		elif profile_id in ["rogue", "trinity", "t2", "nita"]:
			profile_id = "maria"
		elif profile_id == "wizard":
			profile_id = "mike"
		if pres and pres.PROFILES.has(profile_id):
			var med = pres.Medallion.new()
			med.custom_minimum_size = Vector2(44, 44)
			med.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			med.texture = pres.portrait({"id": profile_id, "name": String(m.get("name", ""))}, null)
			row.add_child(med)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		info.add_child(top_r)
		var nm := _make_label(String(m.get("name", aid)), 15, Color("#f1dfba"), true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(nm)
		var slot_lbl := _make_label(slot_es.get(String(m.get("slot", "center")), "Centro"), 12, Color("#9ca9a6"))
		top_r.add_child(slot_lbl)

		var ex := int(m.get("exhaustion", 0))
		var role_txt := String(m.get("role", "")) + ((" · Agot:%d" % ex) if ex > 0 else "")
		var sub := _make_label(role_txt, 12, Color("#9ca9a6"))
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(sub)

		var hp := int(m.get("hp", 0))
		var max_hp := maxi(1, int(m.get("max_hp", 1)))
		var hp_row := HBoxContainer.new()
		hp_row.add_theme_constant_override("separation", 8)
		info.add_child(hp_row)
		var bar := ProgressBar.new()
		bar.name = "DmHealth_" + aid
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 100.0 * float(hp) / float(max_hp)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hp_row.add_child(bar)
		hp_row.add_child(_make_label("%d/%d PG" % [hp, max_hp], 12, Color("#e7e0d0")))

		var sel_b := Button.new()
		sel_b.text = "Activo" if selected else "Foco"
		sel_b.set_meta("dm_active", selected)
		_style_btn(sel_b, "primary" if selected else "secondary", 6, 8, 3)
		sel_b.pressed.connect(func(): _send({"action": "set_active_actor", "value": aid}))
		top_r.add_child(sel_b)

	if appearance:
		appearance.schedule_refresh()

func update_from_snapshot(snap: Dictionary) -> void:
	_last_snap = snap
	var is_ret := String(snap.get("direction", "outbound")) == "return"
	var dir_lbl := "Vuelta ←" if is_ret else "Ida →"
	var rname := String(snap.get("route_name", "Viaje 2D"))
	if is_instance_valid(hdr_title_lbl):
		hdr_title_lbl.text = rname
	var hhmm := String(snap.get("clock_hhmm", "12:00"))
	var phase_es := String(snap.get("day_phase", "Día"))
	var w_es := TravelUI.weather_label_es(String(snap.get("weather", {}).get("weather_str", "clear")))
	var tide_lbl := String(snap.get("tide", {}).get("label", "Bajamar"))
	var trav := float(snap.get("traveled_km", 0.0))
	var tot := float(snap.get("total_km", 1.0))
	var seg_name := String(snap.get("segment_name", ""))

	if is_instance_valid(hdr_sub_lbl):
		hdr_sub_lbl.text = "%s · %s · %s" % [dir_lbl, hhmm, w_es]
	if is_instance_valid(_clock_readout_lbl):
		_clock_readout_lbl.text = "%s · %s" % [hhmm, phase_es]
	if is_instance_valid(_exp_route_lbl):
		_exp_route_lbl.text = "%s · %s" % [rname, dir_lbl]
	if is_instance_valid(_exp_meta_lbl):
		_exp_meta_lbl.text = "%s · %s · %s · Marea: %s" % [hhmm, phase_es, w_es, tide_lbl]
	if is_instance_valid(_exp_seg_lbl):
		_exp_seg_lbl.text = "%s (%.2f / %.2f km)" % [seg_name, trav, tot]
	if is_instance_valid(_exp_progress_bar):
		_exp_progress_bar.value = float(snap.get("progress_ratio", 0.0)) * 100.0

	var tbl := get_node_or_null("/root/StormwreckTable")
	if is_instance_valid(hdr_proj_chip):
		var proj_open := bool(tbl.call("is_projector_window_open")) if (tbl and tbl.has_method("is_projector_window_open")) else false
		hdr_proj_chip.text = "● Proyector en vivo [F3]" if proj_open else "○ Proyector en espera [F3]"

	var ev: Dictionary = snap.get("active_event", {})
	var enc_info: Dictionary = snap.get("encounter", {})
	var ev_active := not ev.is_empty()
	if is_instance_valid(hdr_req_chip):
		hdr_req_chip.text = String(ev.get("title", "Evento activo")) if ev_active else "Sin encuentro"
	if is_instance_valid(hdr_mode_chip):
		hdr_mode_chip.text = "Combate suspendido" if bool(enc_info.get("combat_pending", false)) else "Viaje 2D"

	if ev_active and not _was_event_active:
		win_visibility["encounter"] = true
		win_collapsed["encounter"] = false
		_sync_windows()
	_was_event_active = ev_active

	if ev_active:
		var note := "DM SECRET [%s]: %s" % [String(enc_info.get("state", "active")), String(ev.get("dm_notes", ""))]
		if ev.has("ambush_stealth_total"):
			note += "\nSorpresa kobolds=%d | Sorprendidos: %s" % [
				int(ev.get("ambush_stealth_total", 0)),
				str(ev.get("surprised_actor_ids", [])),
			]
		if bool(enc_info.get("combat_pending", false)):
			note += "\n⏳ COMBATE SUSPENDIDO — elige resultado en Encuentros."
		dm_notes_lbl.text = note
	else:
		var ws: Dictionary = snap.get("world_state", {})
		var bloc := String(ws.get("rowboat_state", {}).get("location_id", "retiro_pier"))
		var pstate := String(ws.get("pecio_state", {}).get("narrative_state", "undiscovered"))
		var pentry := String(ws.get("pecio_state", {}).get("entry_choice", "c1_shrouds"))
		var bloc_es := bloc
		for pair in BOAT_LOCATIONS_ES:
			if pair[0] == bloc:
				bloc_es = pair[1]
				break
		var pstate_es := String(PECIO_STATES_ES.get(pstate, pstate))
		var pentry_es := "C9 (Brecha)" if pentry == "c9_hull_breach" else "C1 (Jarcia)"
		dm_notes_lbl.text = "Bote: %s · Pecio: %s · Acceso: %s" % [bloc_es, pstate_es, pentry_es]

	var rules_d: Dictionary = snap.get("rules", {})
	var order: Array = rules_d.get("marching_order", [])
	_rebuild_party_cards(order, String(snap.get("active_actor_id", "")))
