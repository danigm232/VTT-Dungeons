class_name VttDmHud
extends RefCounted

const ThemeKit := preload("res://scripts/vtt_ui_theme.gd")
const CampaignData := preload("res://scripts/vtt_campaign_data.gd")
const RoutinePanel := preload("res://scripts/retreat_routine_dm_panel.gd")

var ui # VttRoleUi
var root: Control
var appearance
var _view_signatures: Dictionary = {}

# Header
var hdr_sub_lbl: Label
var hdr_req_chip: Label
var hdr_mode_chip: Label
var hdr_proj_chip: Label

# Left Rail & Drawer
var drawer_panel: PanelContainer
var drawer_open: bool = false
var drawer_tab: String = "climate" # "layout", "climate", "audio", "settings"
var rail_buttons: Dictionary = {}
var drawer_body: VBoxContainer
var drawer_title: Label
var drawer_icon: TextureRect

# Climate controls synced
var clock_readout_lbl: Label
var clock_pause_btn: Button

# Map Tools Strip & Subpanel
var map_tools_bar: PanelContainer
var map_tools_pop: PanelContainer
var map_tools_pop_body: VBoxContainer
var _active_map_tab: String = "" # "", "scene", "camera", "objects"

# Workspace Windows
var win_exploration: PanelContainer
var exp_zone_lbl: Label
var exp_note_lbl: Label

var win_requests: PanelContainer
var requests_list_box: VBoxContainer

var win_players: PanelContainer
var players_list_box: VBoxContainer

var win_encounter: PanelContainer
var enemy_tabs_row: HFlowContainer
var enemy_body_box: VBoxContainer
var _enemy_tab: String = "info" # "info", "pose", "sheet"

var win_combat: PanelContainer
var combat_status_lbl: Label
var combat_action_btn: Button
var combat_next_btn: Button
var combat_list_box: VBoxContainer

const DM_LAYOUT_CFG := "user://dm-layout.cfg"

# Bottom Dock & Layout Preferences
var dock_buttons: Dictionary = {}
var win_visibility: Dictionary = {
	"map_tools": true,
	"exploration": true,
	"combat": true,
	"requests": false,
	"players": true,
	"encounter": true
}
var win_collapsed: Dictionary = {
	"exploration": false,
	"combat": true,
	"requests": false,
	"players": false,
	"encounter": false
}
var active_preset: String = "balanced"
var hud_hidden: bool = false
var _was_combat_active: bool = false
var _suppress_save: bool = false
var _collapse_buttons: Dictionary = {}
var _win_scrolls: Dictionary = {}
var _win_seps: Dictionary = {}
var _hdr_hide_btn: Button
var _hud_restore_btn: Button
var _left_scroll_ref: ScrollContainer
var _map_tools_wrap_ref: VBoxContainer

func _set_btn_svg(btn: Button, icon_id: String, icon_w: int = 16) -> void:
	if appearance == null or not is_instance_valid(btn): return
	var tex = appearance.icon(icon_id)
	if tex != null:
		btn.icon = tex
		btn.add_theme_constant_override("icon_max_width", icon_w)
		btn.add_theme_constant_override("h_separation", 6)

func _style_dm_hp_bar(bar: ProgressBar, cur_hp: float, max_hp: float) -> void:
	var ratio := clampf(cur_hp / maxf(1.0, max_hp), 0.0, 1.0)
	var fill_col := Color(0.28, 0.68, 0.44, 0.96) if ratio > 0.5 else (Color(0.84, 0.60, 0.20, 0.96) if ratio > 0.25 else Color(0.78, 0.25, 0.25, 0.96))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.07, 0.09, 0.92)
	bg.border_color = ThemeKit.COL_BORDER_SOFT
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)

func _sync_drawer_workspace_layout() -> void:
	if not is_instance_valid(root) or hud_hidden: return
	# Cuando el cajón lateral del DM está abierto, ceder temporalmente la columna izquierda
	# y las herramientas superiores para evitar cualquier solapamiento y maximizar el mapa visible.
	if is_instance_valid(_left_scroll_ref):
		_left_scroll_ref.visible = not drawer_open
	if is_instance_valid(_map_tools_wrap_ref):
		_map_tools_wrap_ref.visible = (not drawer_open) and bool(win_visibility.get("map_tools", true))
		if drawer_open and is_instance_valid(map_tools_pop):
			map_tools_pop.visible = false

func _init(owner_ui) -> void:
	ui = owner_ui

func build(parent: Control) -> Control:
	root = Control.new()
	root.name = "DmInterfaceRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	appearance = preload("res://dm_style/appearance.gd").new()
	root.add_child(appearance)
	appearance.setup(self)

	_build_header()
	_build_side_rail_and_drawer()
	_build_map_tools()
	_build_workspace_windows()
	_build_bottom_dock()
	_build_hud_restore_button()
	root.resized.connect(_sync_drawer_workspace_layout)
	_suppress_save = true
	apply_layout_preset("balanced")
	load_layout_prefs()
	_suppress_save = false
	_was_combat_active = ui.combat_active
	if ui.combat_active:
		win_visibility["combat"] = true
		win_collapsed["combat"] = false
	_sync_windows()
	refresh()
	return root

func _build_header() -> void:
	var hdr := ThemeKit.make_window_panel(ThemeKit.COL_BORDER, 0)
	hdr.name = "DmHeader"
	hdr.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.025, 0.06, 0.072, 0.94), ThemeKit.COL_BORDER, 0, 18, 8, 1))
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_bottom = 54
	root.add_child(hdr)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	hdr.add_child(row)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 1)
	row.add_child(title_box)
	title_box.add_child(ThemeKit.make_eyebrow("MESA DE DIRECCIÓN · PRIVADA"))
	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 10)
	title_box.add_child(t_row)
	var campaign_title := ThemeKit.make_label(ui.meta.get("title", "El Rosa de los Vientos"), 20, ThemeKit.COL_HEADING)
	campaign_title.set_meta("dm_heading", true)
	t_row.add_child(campaign_title)
	hdr_sub_lbl = ThemeKit.make_label("Cubierta Principal (C1)", 13, ThemeKit.COL_MUTED)
	t_row.add_child(hdr_sub_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var req_pill := ThemeKit.make_pill_panel(ThemeKit.COL_BORDER, ThemeKit.COL_SURFACE)
	row.add_child(req_pill)
	hdr_req_chip = ThemeKit.make_label("3 solicitudes", 13, ThemeKit.COL_INK)
	req_pill.add_child(hdr_req_chip)

	var mode_pill := ThemeKit.make_pill_panel(ThemeKit.COL_GREEN, Color(0.06, 0.16, 0.13, 0.90))
	row.add_child(mode_pill)
	hdr_mode_chip = ThemeKit.make_label("Exploración", 13, ThemeKit.COL_GREEN)
	mode_pill.add_child(hdr_mode_chip)

	var proj_pill := ThemeKit.make_pill_panel(ThemeKit.COL_BORDER, ThemeKit.COL_SURFACE)
	row.add_child(proj_pill)
	hdr_proj_chip = ThemeKit.make_label("Proyector listo [F3]", 13, ThemeKit.COL_GOLD_BRIGHT)
	proj_pill.add_child(hdr_proj_chip)

	_hdr_hide_btn = Button.new()
	_hdr_hide_btn.name = "DmHideHudButton"
	_hdr_hide_btn.text = "Ocultar [H]"
	_hdr_hide_btn.tooltip_text = "Ocultar temporalmente la interfaz del DM (pulsa H para alternar)"
	ThemeKit.style_button(_hdr_hide_btn, "secondary", 999, 10, 5)
	_set_btn_svg(_hdr_hide_btn, "eye", 15)
	_hdr_hide_btn.pressed.connect(func(): toggle_hud_hidden())
	row.add_child(_hdr_hide_btn)

	var save_btn := Button.new()
	save_btn.text = "Guardar mesa"
	ThemeKit.style_button(save_btn, "primary", 999, 12, 5)
	_set_btn_svg(save_btn, "save", 15)
	save_btn.pressed.connect(func(): ui.trigger_save_flash())
	row.add_child(save_btn)

func _build_side_rail_and_drawer() -> void:
	var rail := ThemeKit.make_window_panel(ThemeKit.COL_BORDER, 0)
	rail.name = "DmSideRail"
	rail.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.028, 0.065, 0.078, 0.94), ThemeKit.COL_BORDER, 0, 6, 10, 1))
	rail.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	rail.offset_top = 54
	rail.offset_bottom = 0
	rail.offset_right = 86
	root.add_child(rail)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 8)
	rail.add_child(rvb)

	var tabs := [
		["layout", "⊞\nMesa"],
		["climate", "☀\nClima"],
		["audio", "♪\nSonido"],
		["connection", "⇄\nConexión"],
		["settings", "⚙\nAjustes"]
	]
	for t in tabs:
		var tb := Button.new()
		tb.text = t[1]
		tb.custom_minimum_size = Vector2(70, 58)
		ThemeKit.style_button(tb, "ghost", 10, 4, 6)
		appearance.rail_button(tb, {"layout":"Mesa", "climate":"Clima", "audio":"Sonido", "connection":"Conexión", "settings":"Ajustes"}[t[0]], {"layout":"layout", "climate":"sun", "audio":"sound", "connection":"party", "settings":"settings"}[t[0]])
		tb.pressed.connect(func():
			if drawer_open and drawer_tab == t[0]:
				drawer_open = false
			else:
				drawer_open = true
				drawer_tab = t[0]
			_rebuild_drawer()
		)
		rvb.add_child(tb)
		rail_buttons[t[0]] = tb
	appearance.start_connection_poll(_rebuild_drawer)

	drawer_panel = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 12)
	drawer_panel.name = "DmSideDrawer"
	drawer_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	drawer_panel.offset_left = 84
	drawer_panel.offset_top = 64
	drawer_panel.offset_right = 430
	drawer_panel.offset_bottom = -66
	drawer_panel.visible = false
	root.add_child(drawer_panel)
	var drawer_content := VBoxContainer.new()
	drawer_content.add_theme_constant_override("separation", 10)
	drawer_panel.add_child(drawer_content)
	var drawer_header := HBoxContainer.new()
	drawer_header.add_theme_constant_override("separation", 8)
	drawer_content.add_child(drawer_header)
	drawer_icon = appearance.glyph("layout", 20)
	drawer_header.add_child(drawer_icon)
	drawer_title = ThemeKit.make_label("Panel DM", 18, ThemeKit.COL_HEADING)
	drawer_title.set_meta("dm_heading", true)
	drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_header.add_child(drawer_title)
	var close_drawer := Button.new()
	close_drawer.text = "✕"
	close_drawer.set_meta("dm_ghost", true)
	close_drawer.pressed.connect(func(): drawer_open = false; _rebuild_drawer())
	drawer_header.add_child(close_drawer)
	drawer_content.add_child(HSeparator.new())

	var dscroll := ScrollContainer.new()
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_content.add_child(dscroll)

	drawer_body = VBoxContainer.new()
	drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_body.add_theme_constant_override("separation", 8)
	dscroll.add_child(drawer_body)

func _build_map_tools() -> void:
	var wrap := VBoxContainer.new()
	wrap.name = "DmMapToolsWrap"
	wrap.position = Vector2(90, 64)
	wrap.add_theme_constant_override("separation", 6)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_tools_wrap_ref = wrap
	root.add_child(wrap)

	map_tools_bar = ThemeKit.make_window_panel(ThemeKit.COL_BORDER, 999)
	map_tools_bar.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(ThemeKit.COL_PANEL, ThemeKit.COL_BORDER, 999, 10, 6, 1))
	wrap.add_child(map_tools_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	map_tools_bar.add_child(row)

	for tab in [["scene", "Escena / Zona", "map"], ["camera", "Cámara", "camera"], ["objects", "Objetos", "backpack"]]:
		var b := Button.new()
		b.text = tab[1]
		ThemeKit.style_button(b, "pill", 999, 12, 5)
		_set_btn_svg(b, tab[2], 15)
		b.pressed.connect(func():
			_active_map_tab = "" if _active_map_tab == tab[0] else tab[0]
			_rebuild_map_pop()
		)
		row.add_child(b)

	map_tools_pop = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 12)
	map_tools_pop.name = "DmMapToolsPopover"
	map_tools_pop.add_theme_stylebox_override("panel",ThemeKit.make_panel_style(Color(0.035,0.082,0.094,1.0),ThemeKit.COL_GOLD,12,14,12,1))
	map_tools_pop.custom_minimum_size = Vector2(360, 0)
	map_tools_pop.visible = false
	wrap.add_child(map_tools_pop)

	var pscroll := ScrollContainer.new()
	pscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pscroll.custom_minimum_size = Vector2(390, 140)
	map_tools_pop.add_child(pscroll)

	map_tools_pop_body = VBoxContainer.new()
	map_tools_pop_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_tools_pop_body.add_theme_constant_override("separation", 8)
	pscroll.add_child(map_tools_pop_body)
	map_tools_pop_body.minimum_size_changed.connect(func():
		if is_instance_valid(pscroll) and is_instance_valid(map_tools_pop_body):
			var vp_h := root.get_viewport_rect().size.y if is_instance_valid(root) else 900.0
			var cap_h := clampf(vp_h - 210.0, 220.0, 470.0)
			pscroll.custom_minimum_size.y = clampf(map_tools_pop_body.get_combined_minimum_size().y + 10.0, 110.0, cap_h)
	)

func _build_workspace_windows() -> void:
	# Columna Izquierda: Exploración + Solicitudes (con scroll limpio)
	var left_scroll := ScrollContainer.new()
	left_scroll.name = "DmLeftScroll"
	_left_scroll_ref = left_scroll
	left_scroll.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_scroll.offset_left = 88
	left_scroll.offset_top = 112
	left_scroll.offset_right = 404
	left_scroll.offset_bottom = -64
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(left_scroll)

	var left_col := VBoxContainer.new()
	left_col.name = "DmLeftColumn"
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_scroll.add_child(left_col)

	win_exploration = _create_window("Exploración y Relato", "exploration", left_col)
	var exp_vb := win_exploration.find_child("WindowBody", true, false) as VBoxContainer
	exp_zone_lbl = ThemeKit.make_label("C1 · Cubierta Principal", 15, ThemeKit.COL_HEADING)
	exp_vb.add_child(exp_zone_lbl)
	exp_note_lbl = ThemeKit.make_label("", 13, ThemeKit.COL_MUTED)
	exp_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_vb.add_child(exp_note_lbl)

	var exp_btns := HBoxContainer.new()
	exp_btns.add_theme_constant_override("separation", 6)
	exp_vb.add_child(exp_btns)
	var z_btn := Button.new()
	z_btn.text = "Mapa y zona"
	z_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeKit.style_button(z_btn, "secondary", 8, 10, 5)
	_set_btn_svg(z_btn, "map", 15)
	z_btn.pressed.connect(func():
		_active_map_tab = "scene"
		_rebuild_map_pop()
	)
	exp_btns.add_child(z_btn)
	var cut_btn := Button.new()
	cut_btn.text = "Exterior"
	ThemeKit.style_button(cut_btn, "secondary", 8, 10, 5)
	_set_btn_svg(cut_btn, "refresh", 14)
	cut_btn.pressed.connect(func(): ui.focus_zone("exterior"))
	exp_btns.add_child(cut_btn)

	var bring_exp_btn := Button.new()
	bring_exp_btn.name = "DmBringPartyZoneButton"
	bring_exp_btn.text = "Traer grupo a esta vista / zona"
	ThemeKit.style_button(bring_exp_btn, "primary", 8, 10, 5)
	_set_btn_svg(bring_exp_btn, "party", 15)
	bring_exp_btn.pressed.connect(func(): ui.bring_party_here())
	exp_vb.add_child(bring_exp_btn)

	win_requests = _create_window("Solicitudes e Interacciones", "requests", left_col)
	var req_vb := win_requests.find_child("WindowBody", true, false) as VBoxContainer
	requests_list_box = VBoxContainer.new()
	requests_list_box.add_theme_constant_override("separation", 6)
	req_vb.add_child(requests_list_box)

	# Columna Derecha: Jugadores, PNJ y Combate (con scroll limpio)
	var right_scroll := ScrollContainer.new()
	right_scroll.name = "DmRightScroll"
	right_scroll.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right_scroll.offset_left = -364
	right_scroll.offset_top = 64
	right_scroll.offset_right = -14
	right_scroll.offset_bottom = -64
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(right_scroll)

	var right_col := VBoxContainer.new()
	right_col.name = "DmRightColumn"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_scroll.add_child(right_col)

	win_combat = _create_window("Combate e Iniciativa", "combat", right_col)
	var cmb_vb := win_combat.find_child("WindowBody", true, false) as VBoxContainer
	combat_status_lbl = ThemeKit.make_label("Sin combate activo · Exploración", 13, ThemeKit.COL_MUTED)
	cmb_vb.add_child(combat_status_lbl)
	var cmb_btns := HBoxContainer.new()
	cmb_btns.add_theme_constant_override("separation", 6)
	cmb_vb.add_child(cmb_btns)
	combat_action_btn = Button.new()
	combat_action_btn.name = "DmStartCombatButton"
	combat_action_btn.text = "Iniciar combate"
	combat_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeKit.style_button(combat_action_btn, "combat", 8, 10, 6)
	_set_btn_svg(combat_action_btn, "sword", 15)
	combat_action_btn.pressed.connect(func():
		if ui.combat_active:
			ui.end_combat()
		else:
			ui.start_combat()
	)
	cmb_btns.add_child(combat_action_btn)

	combat_next_btn = Button.new()
	combat_next_btn.name = "DmNextTurnButton"
	combat_next_btn.text = "Siguiente turno →"
	combat_next_btn.visible = false
	ThemeKit.style_button(combat_next_btn, "primary", 8, 10, 6)
	combat_next_btn.pressed.connect(func(): ui.next_combat_turn())
	cmb_btns.add_child(combat_next_btn)

	combat_list_box = VBoxContainer.new()
	combat_list_box.add_theme_constant_override("separation", 4)
	cmb_vb.add_child(combat_list_box)

	win_players = _create_window("Jugadores de la mesa", "players", right_col)
	var pl_vb := win_players.find_child("WindowBody", true, false) as VBoxContainer
	var pl_hdr_btns := HFlowContainer.new()
	pl_hdr_btns.add_theme_constant_override("h_separation", 6)
	pl_hdr_btns.add_theme_constant_override("v_separation", 6)
	pl_vb.add_child(pl_hdr_btns)
	var bring_all_b := Button.new()
	bring_all_b.name = "DmBringAllPlayersButton"
	bring_all_b.text = "Traer grupo aquí"
	bring_all_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeKit.style_button(bring_all_b, "primary", 6, 8, 4)
	_set_btn_svg(bring_all_b, "party", 15)
	bring_all_b.pressed.connect(func(): ui.bring_party_here())
	pl_hdr_btns.add_child(bring_all_b)
	var send_zone_b := Button.new()
	send_zone_b.text = "Mapas / Zonas"
	ThemeKit.style_button(send_zone_b, "secondary", 6, 8, 4)
	_set_btn_svg(send_zone_b, "map", 15)
	send_zone_b.pressed.connect(func():
		_active_map_tab = "scene"
		_rebuild_map_pop()
	)
	pl_hdr_btns.add_child(send_zone_b)

	players_list_box = VBoxContainer.new()
	players_list_box.add_theme_constant_override("separation", 6)
	pl_vb.add_child(players_list_box)

	win_encounter = _create_window("PNJ y Amenazas de Escena", "encounter", right_col)
	var enc_vb := win_encounter.find_child("WindowBody", true, false) as VBoxContainer
	var etabs_scroll := ScrollContainer.new()
	etabs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	etabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	etabs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etabs_scroll.custom_minimum_size = Vector2(0, 34)
	enc_vb.add_child(etabs_scroll)
	var etabs := HFlowContainer.new()
	etabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etabs.add_theme_constant_override("h_separation", 5)
	etabs.add_theme_constant_override("v_separation", 5)
	enemy_tabs_row = etabs
	etabs_scroll.add_child(enemy_tabs_row)
	etabs.minimum_size_changed.connect(func():
		if is_instance_valid(etabs_scroll) and is_instance_valid(etabs):
			etabs_scroll.custom_minimum_size.y = clampf(etabs.get_combined_minimum_size().y + 4.0, 32.0, 74.0)
	)
	enemy_body_box = VBoxContainer.new()
	enemy_body_box.add_theme_constant_override("separation", 6)
	enc_vb.add_child(enemy_body_box)

func _get_window_max_body_height(win_key: String) -> float:
	var vp_h: float = 720.0
	if is_instance_valid(root):
		var rect := root.get_viewport_rect()
		if rect.size.y > 100.0:
			vp_h = rect.size.y
	match win_key:
		"players":
			return clampf(vp_h * 0.52, 280.0, 580.0)
		"encounter":
			return clampf(vp_h * 0.38, 220.0, 460.0)
		"combat":
			return clampf(vp_h * 0.30, 160.0, 380.0)
		"requests":
			return clampf(vp_h * 0.30, 160.0, 360.0)
		_:
			return clampf(vp_h * 0.36, 180.0, 420.0)

func _create_window(title_text: String, win_key: String, parent: Control) -> PanelContainer:
	var panel := ThemeKit.make_window_panel(ThemeKit.COL_BORDER, 12)
	panel.name = "DmWin_" + win_key
	parent.add_child(panel)
	panel.set_meta("dm_window_key", win_key)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	var hdr := HBoxContainer.new()
	outer.add_child(hdr)
	hdr.add_theme_constant_override("separation", 8)
	hdr.add_child(appearance.glyph({"exploration":"book", "requests":"letter", "players":"party", "encounter":"skull", "combat":"sword"}.get(win_key, "book"), 20))
	var t := ThemeKit.make_label(title_text, 16, ThemeKit.COL_HEADING)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)

	var collapse_b := Button.new()
	collapse_b.name = "DmCollapse_" + win_key
	collapse_b.text = "−"
	collapse_b.tooltip_text = "Plegar o desplegar este panel"
	collapse_b.set_meta("dm_ghost", true)
	ThemeKit.style_button(collapse_b, "ghost", 6, 7, 2)
	collapse_b.pressed.connect(func(): toggle_collapse(win_key))
	hdr.add_child(collapse_b)
	_collapse_buttons[win_key] = collapse_b

	var close_b := Button.new()
	close_b.text = "✕"
	close_b.tooltip_text = "Ocultar panel (recuperable desde la barra inferior)"
	close_b.set_meta("dm_ghost", true)
	ThemeKit.style_button(close_b, "ghost", 6, 7, 2)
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
	return panel

func _build_bottom_dock() -> void:
	var dock := ThemeKit.make_window_panel(ThemeKit.COL_BORDER, 999)
	dock.name = "DmBottomDock"
	dock.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(ThemeKit.COL_PANEL, ThemeKit.COL_BORDER, 999, 10, 6, 1))
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -355
	dock.offset_top = -64
	dock.offset_right = 355
	dock.offset_bottom = -20
	root.add_child(dock)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	dock.add_child(row)

	var items := [
		["map_tools", "Mapa", "map"],
		["exploration", "Escena", "compass"],
		["combat", "Combate", "sword"],
		["requests", "Solicitudes", "scroll"],
		["players", "Jugadores", "party"],
		["encounter", "PNJ", "skull"]
	]
	for it in items:
		var b := Button.new()
		b.text = it[1]
		ThemeKit.style_button(b, "pill", 999, 10, 4)
		_set_btn_svg(b, it[2], 15)
		b.pressed.connect(func(): toggle_window(it[0]))
		row.add_child(b)
		dock_buttons[it[0]] = b

	var panel_btn := Button.new()
	panel_btn.text = "Panel DM"
	ThemeKit.style_button(panel_btn, "primary", 999, 12, 4)
	_set_btn_svg(panel_btn, "layout", 15)
	panel_btn.pressed.connect(func():
		drawer_open = not drawer_open
		_rebuild_drawer()
	)
	row.add_child(panel_btn)

func _build_hud_restore_button() -> void:
	_hud_restore_btn = Button.new()
	_hud_restore_btn.name = "DmRestoreHudButton"
	_hud_restore_btn.text = "Mostrar interfaz [H]"
	_hud_restore_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hud_restore_btn.offset_left = -224
	_hud_restore_btn.offset_top = 14
	_hud_restore_btn.offset_right = -14
	_hud_restore_btn.offset_bottom = 48
	_hud_restore_btn.visible = false
	ThemeKit.style_button(_hud_restore_btn, "primary", 999, 14, 6)
	_set_btn_svg(_hud_restore_btn, "eye", 15)
	_hud_restore_btn.pressed.connect(func(): set_hud_hidden(false))
	root.add_child(_hud_restore_btn)

func set_window_visible(key: String, vis: bool) -> void:
	win_visibility[key] = vis
	_sync_windows()
	save_layout_prefs()

func toggle_window(key: String) -> void:
	win_visibility[key] = not bool(win_visibility.get(key, true))
	_sync_windows()
	save_layout_prefs()

func set_window_collapsed(key: String, collapsed: bool) -> void:
	win_collapsed[key] = collapsed
	_sync_windows()
	save_layout_prefs()

func toggle_collapse(key: String) -> void:
	set_window_collapsed(key, not bool(win_collapsed.get(key, false)))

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

func toggle_hud_hidden() -> void:
	set_hud_hidden(not hud_hidden)

func apply_layout_preset(preset: String) -> void:
	active_preset = preset
	match preset:
		"story":
			win_visibility = {"map_tools": true, "exploration": true, "combat": false, "requests": true, "players": true, "encounter": false}
			win_collapsed = {"exploration": false, "combat": true, "requests": false, "players": false, "encounter": false}
		"combat":
			win_visibility = {"map_tools": true, "exploration": false, "combat": true, "requests": false, "players": true, "encounter": true}
			win_collapsed = {"exploration": false, "combat": false, "requests": false, "players": false, "encounter": false}
		"overview":
			win_visibility = {"map_tools": true, "exploration": false, "combat": false, "requests": false, "players": false, "encounter": false}
			win_collapsed = {"exploration": false, "combat": true, "requests": false, "players": false, "encounter": false}
		_: # "balanced"
			active_preset = "balanced"
			win_visibility = {"map_tools": true, "exploration": true, "combat": true, "requests": false, "players": true, "encounter": true}
			win_collapsed = {"exploration": false, "combat": not ui.combat_active, "requests": false, "players": false, "encounter": false}
	_sync_windows()
	save_layout_prefs()

func save_layout_prefs() -> void:
	if _suppress_save or DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value("layout", "preset", active_preset)
	for k in win_visibility.keys():
		cfg.set_value("visibility", k, bool(win_visibility[k]))
	for k in win_collapsed.keys():
		cfg.set_value("collapsed", k, bool(win_collapsed[k]))
	cfg.save(DM_LAYOUT_CFG)

func load_layout_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(DM_LAYOUT_CFG) != OK:
		return
	active_preset = str(cfg.get_value("layout", "preset", active_preset))
	for k in win_visibility.keys():
		win_visibility[k] = bool(cfg.get_value("visibility", k, win_visibility[k]))
	for k in win_collapsed.keys():
		win_collapsed[k] = bool(cfg.get_value("collapsed", k, win_collapsed[k]))

func _sync_windows() -> void:
	if hud_hidden:
		return
	map_tools_bar.visible = bool(win_visibility.get("map_tools", true))
	if not map_tools_bar.visible:
		map_tools_pop.visible = false
	win_exploration.visible = bool(win_visibility.get("exploration", true))
	win_requests.visible = bool(win_visibility.get("requests", false))
	win_combat.visible = bool(win_visibility.get("combat", true))
	win_players.visible = bool(win_visibility.get("players", true))
	win_encounter.visible = bool(win_visibility.get("encounter", true))
	for k in _win_scrolls.keys():
		var collapsed: bool = bool(win_collapsed.get(k, false))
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
		ThemeKit.style_button(dock_buttons[k], "pill_active" if active else "pill", 999, 10, 4)
		dock_buttons[k].set_meta("dm_active", active)
	if appearance: appearance.schedule_refresh()

func toggle_connection_drawer() -> void:
	if drawer_open and drawer_tab == "connection":
		drawer_open = false
	else:
		drawer_open = true
		drawer_tab = "connection"
	_rebuild_drawer()

func _rebuild_drawer() -> void:
	drawer_panel.visible = drawer_open
	_sync_drawer_workspace_layout()
	if drawer_open: root.move_child(drawer_panel, root.get_child_count() - 1)
	drawer_title.text = {"layout":"Organiza tu mesa", "climate":"Clima y reloj", "audio":"Paisaje sonoro", "connection":"Conexión y proyector", "settings":"Estilo y ajustes"}.get(drawer_tab, "Panel DM")
	if is_instance_valid(drawer_icon): drawer_icon.texture = appearance.icon({"layout":"layout", "climate":"sun", "audio":"sound", "connection":"party", "settings":"settings"}.get(drawer_tab, "book"))
	for k in rail_buttons.keys():
		ThemeKit.style_button(rail_buttons[k], "primary" if (drawer_open and drawer_tab == k) else "ghost", 10, 4, 6)
		rail_buttons[k].set_meta("dm_active", drawer_open and drawer_tab == k)
	if appearance: appearance.schedule_refresh()
	if not drawer_open:
		return
	for c in drawer_body.get_children():
		c.queue_free()

	if drawer_tab == "climate":
		var atm_card: VBoxContainer = appearance.make_section_card(drawer_body, "ATMÓSFERA Y HORA DEL DÍA")
		var cur_t: String = ui.get_env_time()
		var cur_w: String = ui.get_env_weather()
		atm_card.add_child(ThemeKit.make_label("%s · %s" % [CampaignData.get_time_label_es(cur_t), CampaignData.get_weather_label_es(cur_w)], 16, ThemeKit.COL_HEADING))

		var t_row := HBoxContainer.new()
		t_row.add_theme_constant_override("separation", 6)
		atm_card.add_child(t_row)
		for t in [["day", "Mediodía", "sun"], ["dusk", "Tarde", "sunset"], ["night", "Noche", "moon"]]:
			var tb := Button.new()
			tb.text = t[1]
			tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tb.set_meta("dm_active", cur_t == t[0])
			ThemeKit.style_button(tb, "primary" if cur_t == t[0] else "secondary", 8, 6, 6)
			_set_btn_svg(tb, t[2], 15)
			tb.pressed.connect(func():
				ui.set_env_time(t[0])
				_rebuild_drawer()
			)
			t_row.add_child(tb)

		atm_card.add_child(ThemeKit.make_eyebrow("METEOROLOGÍA"))
		var w_row := GridContainer.new()
		w_row.columns = 2
		w_row.add_theme_constant_override("h_separation", 6)
		w_row.add_theme_constant_override("v_separation", 6)
		atm_card.add_child(w_row)
		for w in [["clear", "Despejado"], ["rain", "Lluvia"], ["storm", "Tormenta"], ["fog", "Bruma"]]:
			var wb := Button.new()
			wb.text = w[1]
			wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wb.set_meta("dm_active", cur_w == w[0])
			ThemeKit.style_button(wb, "primary" if cur_w == w[0] else "secondary", 8, 8, 6)
			wb.pressed.connect(func():
				ui.set_env_weather(w[0])
				_rebuild_drawer()
			)
			w_row.add_child(wb)

		var gentle := CheckButton.new()
		gentle.text = "Efectos ambientales suaves"
		gentle.button_pressed = ui.get_env_reduced_effects()
		gentle.toggled.connect(func(v): ui.set_env_reduced_effects(v))
		atm_card.add_child(gentle)

		var mt_tide: Node = ui.get_tree().root.get_node_or_null("MapTransition")
		if mt_tide:
			var tide_card: VBoxContainer = appearance.make_section_card(drawer_body, "MAREA EN LA COSTA")
			var cur_tide := str(mt_tide.get("tide_state"))
			var tide_desc := "Baja (mar calmo, sendero libre)" if cur_tide == "low" else ("Media (oleaje activo en costa)" if cur_tide == "rising" else "Alta (rompiente alta, anega el sendero)")
			tide_card.add_child(ThemeKit.make_label("Estado: " + tide_desc, 14, ThemeKit.COL_HEADING))
			var tide_row := HBoxContainer.new()
			tide_row.add_theme_constant_override("separation", 6)
			tide_card.add_child(tide_row)
			for td in [["low", "Baja"], ["rising", "Media"], ["high", "Alta"]]:
				var td_id: String = str(td[0])
				var tdb := Button.new()
				tdb.text = str(td[1])
				tdb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ThemeKit.style_button(tdb, "primary" if cur_tide == td_id else "secondary", 8, 6, 6)
				tdb.pressed.connect(func():
					mt_tide.call("set_tide_state", td_id)
					_rebuild_drawer()
					ui.notify_mesa("Marea en costa ajustada a: %s" % str(mt_tide.call("get_tide_label")))
				)
				tide_row.add_child(tdb)

		var clk_card: VBoxContainer = appearance.make_section_card(drawer_body, "RELOJ DE CAMPAÑA")
		clock_readout_lbl = ThemeKit.make_label(CampaignData.format_clock_day_time(ui.clock_seconds)["day_label"], 18, ThemeKit.COL_HEADING)
		clk_card.add_child(clock_readout_lbl)

		var c_grid := GridContainer.new()
		c_grid.columns = 2
		c_grid.add_theme_constant_override("h_separation", 6)
		c_grid.add_theme_constant_override("v_separation", 6)
		clk_card.add_child(c_grid)

		clock_pause_btn = Button.new()
		clock_pause_btn.text = "Pausar" if ui.clock_running else "Reanudar"
		clock_pause_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clock_pause_btn.set_meta("dm_active", not ui.clock_running)
		ThemeKit.style_button(clock_pause_btn, "primary" if not ui.clock_running else "secondary", 8, 8, 6)
		_set_btn_svg(clock_pause_btn, "pause" if ui.clock_running else "play", 15)
		clock_pause_btn.pressed.connect(func():
			ui.clock_running = not ui.clock_running
			_rebuild_drawer()
			ui.refresh_all()
		)
		c_grid.add_child(clock_pause_btn)

		for adv in [["+10 min", 600], ["+1 h", 3600], ["+8 h", 28800]]:
			var ab := Button.new()
			ab.text = adv[0]
			ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ab.tooltip_text = "Avanzar el reloj de campaña: " + adv[0]
			ThemeKit.style_button(ab, "secondary", 8, 8, 6)
			ab.pressed.connect(func(): ui.advance_clock_seconds(adv[1]))
			c_grid.add_child(ab)

	elif drawer_tab == "layout":
		var preset_card: VBoxContainer = appearance.make_section_card(drawer_body, "DISTRIBUCIÓN DE VENTANAS")
		for p in [["balanced", "Mapa y relato (recomendada)"], ["story", "Lectura cómoda"], ["combat", "Control táctico"], ["overview", "Mapa despejado"]]:
			var pb := Button.new()
			pb.text = p[1]
			var is_cur_preset: bool = active_preset == str(p[0])
			pb.set_meta("dm_active", is_cur_preset)
			ThemeKit.style_button(pb, "primary" if is_cur_preset else "secondary", 8, 10, 6)
			pb.pressed.connect(func():
				apply_layout_preset(p[0])
				_rebuild_drawer()
			)
			preset_card.add_child(pb)

		if ui.is_retreat and is_instance_valid(ui.retreat_life):
			drawer_body.add_child(HSeparator.new())
			var routines := RoutinePanel.new()
			drawer_body.add_child(routines)
			routines.build(ui.retreat_life, ui.camera)

		var vis_card: VBoxContainer = appearance.make_section_card(drawer_body, "PANELES VISIBLES")
		for wkey in [["exploration", "Exploración y relato"], ["players", "Jugadores"], ["encounter", "PNJ de escena"], ["combat", "Combate e iniciativa"], ["requests", "Solicitudes"]]:
			var chk := CheckButton.new()
			chk.text = wkey[1]
			chk.button_pressed = bool(win_visibility.get(wkey[0], false))
			chk.toggled.connect(func(v): set_window_visible(wkey[0], v))
			vis_card.add_child(chk)

	elif drawer_tab == "audio":
		if appearance.build_unified_audio(drawer_body):
			appearance.schedule_refresh()
			return
		var mix_card: VBoxContainer = appearance.make_section_card(drawer_body, "MEZCLA DE ESCENA")
		var ch_list := [
			["music", "Ambiente del claustro" if ui.is_retreat else "Música principal"],
			["ocean", "Oleaje en acantilados" if ui.is_retreat else "Oleaje y casco"],
			["wind", "Brisa y pinar" if ui.is_retreat else "Viento en jarcia"],
			["rain", "Lluvia y tormenta"]
		]
		for ch in ch_list:
			var ch_id: String = ch[0]
			var ch_lbl: String = ch[1]
			var ch_row := HBoxContainer.new()
			mix_card.add_child(ch_row)
			var cl := ThemeKit.make_label(ch_lbl, 13, ThemeKit.COL_INK)
			cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ch_row.add_child(cl)
			var init_v: float = float(ui.audio_volumes.get(ch_id, 70.0)) if "audio_volumes" in ui else 70.0
			var vl := ThemeKit.make_label("%d %%" % roundi(init_v), 12, ThemeKit.COL_GOLD)
			vl.set_meta("dm_tone", "accent")
			vl.set_meta("dm_bold", true)
			ch_row.add_child(vl)
			var s := HSlider.new()
			s.min_value = 0.0
			s.max_value = 100.0
			s.value = init_v
			s.value_changed.connect(func(v):
				vl.text = "%d %%" % roundi(v)
				if ui.has_method("set_audio_channel_volume"):
					ui.set_audio_channel_volume(ch_id, v)
			)
			mix_card.add_child(s)
		var sfx_card: VBoxContainer = appearance.make_section_card(drawer_body, "DISPARAR EFECTOS PUNTUALES")
		var sfx_grid := GridContainer.new()
		sfx_grid.columns = 2
		sfx_grid.add_theme_constant_override("h_separation", 6)
		sfx_grid.add_theme_constant_override("v_separation", 6)
		sfx_card.add_child(sfx_grid)
		var sfx_list := ["Campana del templo", "Graznido de gaviotas", "Trueno costero", "Crujido del cabrestante", "Tirada de dados"] if ui.is_retreat else ["Canto de arpía", "Crujido de madera", "Trueno lejano", "Choque de aceros", "Tirada de dados"]
		for sfx in sfx_list:
			var sb := Button.new()
			sb.text = "♪ " + sfx
			sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(sb, "secondary", 8, 8, 5)
			sb.pressed.connect(func():
				if ui.has_method("play_dm_sfx"):
					ui.play_dm_sfx(sfx)
				else:
					ui.notify_mesa("♪ Efecto sonoro en mesa: " + sfx)
			)
			sfx_grid.add_child(sb)

	elif drawer_tab == "connection":
		var tactical_table = ui.get_node_or_null("/root/StormwreckTable")
		if tactical_table and tactical_table.has_method("add_lab_button"):
			tactical_table.add_lab_button(drawer_body)
		appearance.build_connection_drawer(drawer_body, _rebuild_drawer)

	elif drawer_tab == "settings":
		appearance.add_style_picker(drawer_body)
		var desk_card: VBoxContainer = appearance.make_section_card(drawer_body, "MESA Y ACCESOS DIRECTOS")
		var rec_b := Button.new()
		rec_b.text = "Recuperar todas las ventanas"
		ThemeKit.style_button(rec_b, "primary", 8, 10, 6)
		rec_b.pressed.connect(func():
			win_visibility = {"map_tools": true, "exploration": true, "combat": true, "requests": true, "players": true, "encounter": true}
			_sync_windows()
		)
		desk_card.add_child(rec_b)
		var reset_b := Button.new()
		reset_b.text = "↺ Inicio mesa recomendada"
		ThemeKit.style_button(reset_b, "secondary", 8, 10, 6)
		reset_b.pressed.connect(func(): apply_layout_preset("balanced"))
		desk_card.add_child(reset_b)
		desk_card.add_child(ThemeKit.make_label("Atajos: F1 Jugador · F2 DM · F3 Proyector · H Ocultar", 12, ThemeKit.COL_MUTED))

func _rebuild_map_pop() -> void:
	map_tools_pop.visible = _active_map_tab != ""
	if _active_map_tab != "": root.move_child(map_tools_bar.get_parent(), root.get_child_count() - 1)
	if _active_map_tab == "":
		return
	for c in map_tools_pop_body.get_children():
		c.queue_free()

	if _active_map_tab == "scene":
		map_tools_pop_body.add_child(ThemeKit.make_eyebrow("MAPAS DE CAMPAÑA (CAMBIO DIRECTO DM)"))
		var cur_map_id: String = ui.get_current_map_id()
		for m in ui.get_campaign_maps():
			var mid: String = m["id"]
			var is_cur := mid == cur_map_id
			var mb := Button.new()
			mb.name = "DmMapBtn_" + mid
			mb.text = ("✓ " if is_cur else "🗺 ") + m["label"]
			mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ThemeKit.style_button(mb, "primary" if is_cur else "secondary", 8, 10, 5)
			mb.pressed.connect(func():
				ui.dm_change_map(mid)
				_rebuild_map_pop()
			)
			map_tools_pop_body.add_child(mb)

		map_tools_pop_body.add_child(ThemeKit.make_eyebrow("VIAJES 2D · ENVIAR GRUPO A RUTA"))
		var tree: SceneTree = ui.get_tree() if ui else null
		var root_tbl: Node = tree.root.get_node_or_null("StormwreckTable") if tree else null
		if root_tbl != null and root_tbl.has_method("has_travel_resume_point") and bool(root_tbl.call("has_travel_resume_point")):
			var rsb := Button.new()
			rsb.name = "DmResumeTravelBtn"
			rsb.text = "▶ Reanudar viaje 2D pausado"
			rsb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ThemeKit.style_button(rsb, "primary", 8, 10, 5)
			rsb.pressed.connect(func():
				root_tbl.call("resume_travel_from_camp")
				_rebuild_map_pop()
			)
			map_tools_pop_body.add_child(rsb)
		if ui.has_method("get_campaign_travel_routes"):
			for tr in ui.call("get_campaign_travel_routes"):
				var tr_id := str(tr.get("id", ""))
				var tb := Button.new()
				tb.name = "DmTravelBtn_" + tr_id
				tb.text = "🧭 " + str(tr.get("label", tr_id))
				tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
				ThemeKit.style_button(tb, "secondary", 8, 10, 5)
				tb.pressed.connect(func():
					ui.call("dm_start_travel_route", str(tr.get("route_id", "P1")), str(tr.get("direction", "outbound")))
					_rebuild_map_pop()
				)
				map_tools_pop_body.add_child(tb)

		map_tools_pop_body.add_child(ThemeKit.make_eyebrow("ZONAS Y CUBIERTAS · MOVER CÁMARA O GRUPO"))
		for z in ui.get_zones_list():
			var zrow := HBoxContainer.new()
			zrow.add_theme_constant_override("separation", 4)
			map_tools_pop_body.add_child(zrow)

			var zb := Button.new()
			zb.text = z["label"]
			zb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			zb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(zb, "primary" if z["id"] == ui.selected_zone_id else "secondary", 8, 10, 5)
			zb.pressed.connect(func():
				ui.focus_zone(z["id"])
				_rebuild_map_pop()
			)
			zrow.add_child(zb)

			var ztp := Button.new()
			ztp.name = "DmZoneWarpBtn_" + z["id"]
			ztp.text = "⇢ Grupo"
			ztp.tooltip_text = "Llevar a todos los jugadores a " + z["label"]
			ThemeKit.style_button(ztp, "secondary", 8, 8, 5)
			ztp.pressed.connect(func():
				ui.teleport_party_to_zone(z["id"])
				_rebuild_map_pop()
			)
			zrow.add_child(ztp)

	elif _active_map_tab == "camera":
		var grid_card: VBoxContainer = appearance.make_section_card(map_tools_pop_body, "CÁMARA Y CUADRÍCULA")
		var gchk := CheckButton.new()
		gchk.text = "Cuadrícula táctica"
		gchk.button_pressed = ui.grid_enabled
		gchk.toggled.connect(func(v): ui.set_grid_enabled(v))
		grid_card.add_child(gchk)

		var share := CheckButton.new()
		share.text = "Compartir cámara con la mesa"
		appearance.bind_camera_sharing(share)
		grid_card.add_child(share)

		var ctrl_card: VBoxContainer = appearance.make_section_card(map_tools_pop_body, "ÓRBITA, INCLINACIÓN Y ENCUADRE")
		var PrefsCam = preload("res://player/player_preferences.gd")
		var cam_row := HBoxContainer.new()
		cam_row.add_theme_constant_override("separation", 6)
		ctrl_card.add_child(cam_row)
		for cmd in [["↶ " + PrefsCam.key_label("cam_orbit_left"), func(): ui.cam_orbit(-1)], ["↷ " + PrefsCam.key_label("cam_orbit_right"), func(): ui.cam_orbit(1)], ["↓ " + PrefsCam.key_label("cam_tilt_down"), func(): ui.cam_tilt(-1)], ["↑ " + PrefsCam.key_label("cam_tilt_up"), func(): ui.cam_tilt(1)]]:
			var cb := Button.new()
			cb.text = cmd[0]
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(cb, "secondary", 8, 8, 5)
			cb.pressed.connect(cmd[1])
			cam_row.add_child(cb)

		for child in cam_row.get_children():
			if child.text.begins_with("↓") or child.text.begins_with("↑"):
				child.pressed.disconnect(child.pressed.get_connections()[0]["callable"])
				var direction: int = -1 if child.text.begins_with("↓") else 1
				child.button_down.connect(func(): ui.camera._begin_tilt_hold(direction))
				child.button_up.connect(func(): ui.camera._end_tilt_hold())

		var mode_row := HBoxContainer.new()
		mode_row.add_theme_constant_override("separation", 6)
		ctrl_card.add_child(mode_row)
		for cmd in [["Conjunto", "map", func(): ui.cam_overview_toggle()], ["Detalle", "compass", func(): ui.cam_detail()], ["Inicio", "refresh", func(): ui.cam_reset()]]:
			var cb := Button.new()
			cb.text = cmd[0]
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(cb, "secondary", 8, 8, 5)
			_set_btn_svg(cb, cmd[1], 15)
			cb.pressed.connect(cmd[2])
			mode_row.add_child(cb)

		var follow_card: VBoxContainer = appearance.make_section_card(map_tools_pop_body, "SEGUIMIENTO")
		var movement := HBoxContainer.new()
		movement.add_theme_constant_override("separation", 6)
		follow_card.add_child(movement)
		var cur_fm: String = str(ui.camera.get("follow_mode")) if ui.camera else "follow"
		for item in [["Fija", "fixed"], ["Por zonas", "semiFixed"], ["Seguir", "follow"]]:
			var button := Button.new()
			button.text = item[0]
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.set_meta("dm_active", cur_fm == item[1])
			ThemeKit.style_button(button, "primary" if cur_fm == item[1] else "secondary", 8, 8, 5)
			button.pressed.connect(func():
				ui.camera.set_follow_mode(item[1])
				_rebuild_map_pop()
			)
			movement.add_child(button)

	elif _active_map_tab == "objects":
		map_tools_pop_body.add_child(ThemeKit.make_eyebrow("PUERTAS Y OBJETOS INTERACTIVOS"))
		var doors: Array = ui.get_scene_doors()
		for d in doors:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			map_tools_pop_body.add_child(row)
			var lbl := ThemeKit.make_label("%s (%s)" % [d.door_title, "Abierta" if d.is_open else "Cerrada"], 12, ThemeKit.COL_INK)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var b := Button.new()
			b.text = "Cerrar" if d.is_open else "Abrir"
			ThemeKit.style_button(b, "primary" if d.is_open else "secondary", 8, 10, 4)
			b.pressed.connect(func():
				d.toggle_door()
				_rebuild_map_pop()
			)
			row.add_child(b)
		if doors.is_empty():
			map_tools_pop_body.add_child(ThemeKit.make_label("Sin puertas dinámicas en esta escena.", 12, ThemeKit.COL_MUTED))

		map_tools_pop_body.add_child(ThemeKit.make_eyebrow("SALIDAS Y CONEXIONES ENTRE MAPAS"))
		var exits: Array = ui.get_scene_exits()
		var mark_chk := CheckButton.new()
		mark_chk.text = "Resaltar salidas (DM)"
		mark_chk.button_pressed = not exits.is_empty() and bool(exits[0].get("_dm_highlighted"))
		mark_chk.toggled.connect(func(v):
			ui.set_dm_exits_highlighted(v)
		)
		map_tools_pop_body.add_child(mark_chk)
		for ex in exits:
			var erow := HBoxContainer.new()
			erow.add_theme_constant_override("separation", 6)
			map_tools_pop_body.add_child(erow)
			var elbl := ThemeKit.make_label("%s" % str(ex.get("display_name")), 12, ThemeKit.COL_INK)
			elbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			erow.add_child(elbl)
			var lock_b := Button.new()
			var is_locked := bool(ex.get("dm_locked"))
			lock_b.text = "Abrir" if is_locked else "Cerrar"
			ThemeKit.style_button(lock_b, "secondary" if is_locked else "primary", 8, 8, 4)
			lock_b.pressed.connect(func():
				ui.toggle_exit_lock(str(ex.get("exit_id")))
				_rebuild_map_pop()
			)
			erow.add_child(lock_b)
			var go_b := Button.new()
			go_b.text = "Viajar"
			ThemeKit.style_button(go_b, "secondary", 8, 8, 4)
			go_b.pressed.connect(func():
				ui.travel_to_exit(str(ex.get("exit_id")))
			)
			erow.add_child(go_b)
		if exits.is_empty():
			map_tools_pop_body.add_child(ThemeKit.make_label("Sin salidas registradas en esta escena.", 12, ThemeKit.COL_MUTED))

func _rebuild_players_list() -> void:
	var portraits: Array = []
	for actor in ui.actors:
		var token = ui.tokens_by_node.get(actor.get("node_name", ""))
		var profile: Dictionary = token.char_profile if token else {}
		var frames: Array = profile.get("dir_idle", {}).get("s", {}).get("frames", [])
		portraits.append(frames[0].tex.get_instance_id() if not frames.is_empty() else 0)
	if not _needs_view_refresh("players", [ui.actors, ui.selected_actor_id, portraits]): return
	for child in players_list_box.get_children():
		players_list_box.remove_child(child); child.queue_free()
	for actor in ui.actors:
		var aid: String = actor.id
		var selected: bool = aid == ui.selected_actor_id
		var card := ThemeKit.make_window_panel(ThemeKit.COL_GOLD if selected else ThemeKit.COL_BORDER_SOFT, 6)
		card.name = "DmActorCard_" + aid
		card.set_meta("dm_card", true)
		card.set_meta("dm_selected_card", selected)
		players_list_box.add_child(card)
		var content := VBoxContainer.new(); content.add_theme_constant_override("separation", 4); card.add_child(content)
		var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 8); content.add_child(top)
		top.add_child(appearance.portrait(actor, 42))
		var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.add_theme_constant_override("separation", 2); top.add_child(info)
		var names := HBoxContainer.new(); names.add_theme_constant_override("separation", 6); info.add_child(names)
		var name_label := ThemeKit.make_label(actor.name, 15, ThemeKit.COL_HEADING)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(name_label)
		names.add_child(ThemeKit.make_label("CA %d" % actor.ac, 13, ThemeKit.COL_GOLD))
		var cls_lbl := ThemeKit.make_label(str(actor.class_line), 13, ThemeKit.COL_MUTED)
		cls_lbl.clip_text = true
		cls_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(cls_lbl)
		var hp_row := HBoxContainer.new(); hp_row.add_theme_constant_override("separation", 8); info.add_child(hp_row)
		var health := ProgressBar.new(); health.name = "DmHealth_" + aid
		health.min_value = 0; health.max_value = 100; health.value = 100.0 * float(actor.hp) / maxf(1, actor.hp_max)
		health.show_percentage = false; health.custom_minimum_size = Vector2(0, 14); health.size_flags_horizontal = Control.SIZE_EXPAND_FILL; health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_dm_hp_bar(health, float(actor.hp), float(actor.hp_max))
		hp_row.add_child(health)
		hp_row.add_child(ThemeKit.make_label("%d/%d PG" % [actor.hp, actor.hp_max], 13, ThemeKit.COL_INK))
		var actions := HFlowContainer.new()
		actions.add_theme_constant_override("h_separation", 4)
		actions.add_theme_constant_override("v_separation", 4)
		content.add_child(actions)
		for delta in [-1, 1]:
			var change := Button.new(); change.text = "-1" if delta < 0 else "+1"
			change.tooltip_text = "Modificar los puntos de golpe de " + str(actor.name)
			ThemeKit.style_button(change, "danger" if delta < 0 else "secondary", 3, 7, 3)
			change.pressed.connect(func(): ui.apply_hp_delta(aid, delta)); actions.add_child(change)
		var bring := Button.new(); bring.name = "DmBringActorBtn_" + aid; bring.text = "Traer"
		bring.tooltip_text = "Traer a %s a la vista actual del DM" % actor.name
		ThemeKit.style_button(bring, "secondary", 3, 7, 3)
		_set_btn_svg(bring, "compass", 14)
		bring.pressed.connect(func(): ui.bring_actor_here(aid)); actions.add_child(bring)
		var focus := Button.new(); focus.text = "Activo" if selected else "Controlar"
		focus.set_meta("dm_active", selected); focus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeKit.style_button(focus, "primary" if selected else "secondary", 3, 7, 3)
		focus.pressed.connect(func(): ui.select_player_character(aid)); actions.add_child(focus)
		var sheet := Button.new(); sheet.name = "DmCharacterSheet_" + aid; sheet.text = "Ficha"
		ThemeKit.style_button(sheet, "secondary", 3, 7, 3)
		_set_btn_svg(sheet, "scroll", 14)
		sheet.pressed.connect(func(): ui.select_player_character(aid); ui.player_hud.open_modal("sheet")); actions.add_child(sheet)

func _rebuild_encounter_card() -> bool:
	var beat_sig := [
		ui.is_retreat and ui.route_scene_kind.is_empty(),
		ui.is_retreat_zombie_reappearance_active() if ui.is_retreat else false,
		ui.is_retreat_runara_revelation_active() if ui.is_retreat else false,
		ui.is_retreat_dining_gathering_active() if ui.is_retreat else false
	]
	if not _needs_view_refresh("encounter", [ui.selected_enemy_id, ui.enemies, beat_sig]): return false
	for c in enemy_tabs_row.get_children():
		c.queue_free()
	for c in enemy_body_box.get_children():
		c.queue_free()

	for e in ui.enemies:
		var eid: String = e["id"]
		var b := Button.new()
		b.text = e["name"]
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.set_meta("dm_font_size", 12)
		b.set_meta("dm_active", eid == ui.selected_enemy_id)
		ThemeKit.style_button(b, "primary" if eid == ui.selected_enemy_id else "secondary", 6, 7, 3)
		b.pressed.connect(func():
			ui.selected_enemy_id = eid
			_rebuild_encounter_card()
		)
		enemy_tabs_row.add_child(b)

	var en: Dictionary = ui.get_selected_enemy()
	if en.is_empty():
		return true
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	enemy_body_box.add_child(top)
	var portrait = appearance.portrait(en, 44)
	if portrait.texture != null: top.add_child(portrait)
	else: portrait.queue_free()
	var enemy_info := VBoxContainer.new()
	enemy_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(enemy_info)
	var z := ThemeKit.make_label(str(en["zone"]), 13, ThemeKit.COL_MUTED)
	z.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_info.add_child(z)
	var en_hp_row := HBoxContainer.new()
	en_hp_row.add_theme_constant_override("separation", 6)
	enemy_info.add_child(en_hp_row)
	var en_bar := ProgressBar.new()
	en_bar.min_value = 0; en_bar.max_value = 100
	en_bar.value = 100.0 * float(en["hp"]) / maxf(1.0, float(en["hp_max"]))
	en_bar.show_percentage = false
	en_bar.custom_minimum_size = Vector2(0, 14)
	en_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	en_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_dm_hp_bar(en_bar, float(en["hp"]), float(en["hp_max"]))
	en_hp_row.add_child(en_bar)
	en_hp_row.add_child(ThemeKit.make_label("%d/%d PG · CA %d" % [en["hp"], en["hp_max"], en["ac"]], 13, ThemeKit.COL_INK))

	var vis_btn := Button.new()
	vis_btn.text = "Visible" if en["revealed"] else "Oculta"
	vis_btn.set_meta("dm_icon", "eye")
	vis_btn.tooltip_text = "Mostrar u ocultar este PNJ en la mesa"
	ThemeKit.style_button(vis_btn, "primary" if en["revealed"] else "secondary", 6, 8, 3)
	vis_btn.pressed.connect(func(): ui.toggle_enemy_revealed(en["id"]))
	top.add_child(vis_btn)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.add_theme_constant_override("h_separation", 4)
	ctrl_row.add_theme_constant_override("v_separation", 4)
	enemy_body_box.add_child(ctrl_row)
	for op in [["-5", -5], ["-1", -1], ["+1", 1], ["+5", 5]]:
		var hb := Button.new()
		hb.text = op[0]
		ThemeKit.style_button(hb, "danger" if op[1] < 0 else "secondary", 6, 7, 3)
		hb.pressed.connect(func(): ui.apply_enemy_hp_delta(en["id"], op[1]))
		ctrl_row.add_child(hb)

	var foc := Button.new()
	foc.text = "Enfocar"
	ThemeKit.style_button(foc, "secondary", 6, 8, 3)
	_set_btn_svg(foc, "compass", 14)
	foc.pressed.connect(func(): ui.focus_enemy_token(en["id"]))
	ctrl_row.add_child(foc)

	var atk_btn := Button.new()
	atk_btn.text = "Atacar"
	ThemeKit.style_button(atk_btn, "combat", 6, 8, 3)
	_set_btn_svg(atk_btn, "sword", 14)
	atk_btn.pressed.connect(func(): ui.play_enemy_animation(en["id"], "attack"))
	ctrl_row.add_child(atk_btn)

	var sum := ThemeKit.make_label(en.get("summary", ""), 13, ThemeKit.COL_MUTED)
	sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_body_box.add_child(sum)

	if ui.is_retreat and ui.route_scene_kind.is_empty():
		enemy_body_box.add_child(HSeparator.new())
		enemy_body_box.add_child(ThemeKit.make_title("Hitos del Retiro (DM)", 12, ThemeKit.COL_HEADING))
		var beat_row := HFlowContainer.new()
		beat_row.add_theme_constant_override("h_separation", 6)
		beat_row.add_theme_constant_override("v_separation", 6)
		enemy_body_box.add_child(beat_row)
		var z_on: bool = ui.is_retreat_zombie_reappearance_active()
		var z_btn := Button.new()
		z_btn.text = "🎣 Zombis + aparejos"
		z_btn.tooltip_text = "Activa la reaparición de zombis (p. 12): aparejos de pesca tirados en Z2 y 3 marineros ahogados"
		ThemeKit.style_button(z_btn, "primary" if z_on else "secondary", 6, 8, 4)
		z_btn.pressed.connect(func(): ui.toggle_retreat_zombie_reappearance())
		beat_row.add_child(z_btn)

		var r_on: bool = ui.is_retreat_runara_revelation_active()
		var r_btn := Button.new()
		r_btn.text = "🐉 Revelación A5"
		r_btn.tooltip_text = "Activa la revelación dracónica de Runara y la llave de piedra lunar en el Templo de Bahamut (p. 13)"
		ThemeKit.style_button(r_btn, "primary" if r_on else "secondary", 6, 8, 4)
		r_btn.pressed.connect(func(): ui.toggle_retreat_runara_revelation())
		beat_row.add_child(r_btn)

		var beat_row2 := HFlowContainer.new()
		beat_row2.add_theme_constant_override("h_separation", 6)
		beat_row2.add_theme_constant_override("v_separation", 6)
		enemy_body_box.add_child(beat_row2)

		var d_on: bool = ui.is_retreat_dining_gathering_active()
		var d_btn := Button.new()
		d_btn.text = "🍲 Comida A3"
		d_btn.tooltip_text = "Reúne a Runara (cabecera) y a los residentes en el Salón de la Comunidad A3"
		ThemeKit.style_button(d_btn, "primary" if d_on else "secondary", 6, 8, 4)
		d_btn.pressed.connect(func(): ui.toggle_retreat_dining_gathering())
		beat_row2.add_child(d_btn)

		var p_btn := Button.new()
		p_btn.text = "🧪 +2 Pociones"
		p_btn.tooltip_text = "Entrega la recompensa de Tarak (2 Pociones de curación, 2d4+2 PG) a la mochila activa"
		ThemeKit.style_button(p_btn, "secondary", 6, 8, 4)
		p_btn.pressed.connect(func(): ui.grant_canonical_quest_reward("tarak_potions"))
		beat_row2.add_child(p_btn)

		var k_btn := Button.new()
		k_btn.text = "🔑 Llave lunar"
		k_btn.tooltip_text = "Entrega la Llave de piedra lunar de Runara (p. 13) para el Observatorio a la mochila activa"
		ThemeKit.style_button(k_btn, "secondary", 6, 8, 4)
		k_btn.pressed.connect(func(): ui.grant_canonical_quest_reward("moonstone_key"))
		beat_row2.add_child(k_btn)
	return true

func _rebuild_requests_list() -> bool:
	if not _needs_view_refresh("requests", ui.dm_requests): return false
	for c in requests_list_box.get_children():
		c.queue_free()
	if ui.dm_requests.is_empty():
		requests_list_box.add_child(ThemeKit.make_label("Sin solicitudes pendientes.", 13, ThemeKit.COL_MUTED))
		return true
	for req in ui.dm_requests:
		var card := ThemeKit.make_window_panel(ThemeKit.COL_BORDER_SOFT, 8)
		requests_list_box.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		vb.add_child(ThemeKit.make_label("%s · %s" % [req["actor"], req["action"]], 13, ThemeKit.COL_HEADING))
		vb.add_child(ThemeKit.make_label("%s · %s" % [req["skill"], req["zone"]], 13, ThemeKit.COL_MUTED))
		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 6)
		vb.add_child(brow)
		var ok_b := Button.new()
		ok_b.text = "✓ Supera"
		ok_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeKit.style_button(ok_b, "primary", 6, 8, 3)
		ok_b.pressed.connect(func(): ui.resolve_dm_request(req["id"], true))
		brow.add_child(ok_b)
		var fail_b := Button.new()
		fail_b.text = "✕ Falla"
		fail_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeKit.style_button(fail_b, "danger", 6, 8, 3)
		fail_b.pressed.connect(func(): ui.resolve_dm_request(req["id"], false))
		brow.add_child(fail_b)
	return true

func _rebuild_combat_window() -> bool:
	if not _needs_view_refresh("combat", [ui.combat_active, ui.combat_round, ui.combat_turn_idx, ui.combat_order]): return false
	for c in combat_list_box.get_children():
		c.queue_free()
	combat_next_btn.visible = ui.combat_active
	if ui.combat_active:
		combat_action_btn.text = "✕ Fin combate"
		ThemeKit.style_button(combat_action_btn, "danger", 8, 10, 6)
		var cur: Dictionary = ui.get_current_combatant()
		combat_status_lbl.text = "Ronda %d · Turno de %s" % [ui.combat_round, cur.get("name", "—")]
		for i in range(ui.combat_order.size()):
			var entry: Dictionary = ui.combat_order[i]
			var is_turn: bool = i == ui.combat_turn_idx
			var row_p := ThemeKit.make_window_panel(ThemeKit.COL_GOLD_BRIGHT if is_turn else ThemeKit.COL_BORDER_SOFT, 8)
			combat_list_box.add_child(row_p)
			var hb := HBoxContainer.new()
			row_p.add_child(hb)
			var lbl := ThemeKit.make_label("%s %s" % ["▶" if is_turn else "•", entry["name"]], 13, ThemeKit.COL_HEADING if is_turn else ThemeKit.COL_INK)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(lbl)
			hb.add_child(ThemeKit.make_label("Inic. %d" % entry["init"], 13, ThemeKit.COL_MUTED))
	else:
		combat_action_btn.text = "Iniciar combate"
		ThemeKit.style_button(combat_action_btn, "combat", 8, 10, 6)
		_set_btn_svg(combat_action_btn, "sword", 15)
		combat_status_lbl.text = "Sin combate activo · Pulsa para tirar iniciativa."
	return true

func _needs_view_refresh(key: String, value: Variant) -> bool:
	var signature := JSON.stringify(value)
	if _view_signatures.get(key, "") == signature: return false
	_view_signatures[key] = signature
	return true

func refresh() -> void:
	if ui.combat_active and not _was_combat_active:
		win_visibility["combat"] = true
		win_collapsed["combat"] = false
		_sync_windows()
	elif not ui.combat_active and _was_combat_active:
		win_collapsed["combat"] = true
		_sync_windows()
	_was_combat_active = ui.combat_active

	var z: Dictionary = ui.get_selected_zone()
	hdr_sub_lbl.text = z.get("label", "Cubierta Principal (C1)")
	exp_zone_lbl.text = z.get("label", "C1 · Cubierta Principal")
	exp_note_lbl.text = z.get("note", "")

	var req_count: int = ui.dm_requests.size()
	hdr_req_chip.text = "Sin solic." if req_count == 0 else ("%d solic." % req_count)
	hdr_mode_chip.text = "Combate · R%d" % ui.combat_round if ui.combat_active else "Exploración"
	hdr_proj_chip.text = "Proyector listo [F3]" if ui.projector_ready else "Proyector [F3]"

	# Sincronizar badges y estado activo en el dock inferior
	if dock_buttons.has("requests") and is_instance_valid(dock_buttons["requests"]):
		var rb: Button = dock_buttons["requests"]
		rb.text = "Solicitudes (%d)" % req_count if req_count > 0 else "Solicitudes"
		ThemeKit.style_button(rb, "primary" if (req_count > 0 or bool(win_visibility.get("requests", false))) else "pill", 999, 10, 4)
	for dk in dock_buttons.keys():
		if dk == "requests": continue
		var db: Button = dock_buttons[dk]
		if is_instance_valid(db):
			ThemeKit.style_button(db, "primary" if bool(win_visibility.get(dk, false)) else "pill", 999, 10, 4)

	if clock_readout_lbl and is_instance_valid(clock_readout_lbl):
		clock_readout_lbl.text = CampaignData.format_clock_day_time(ui.clock_seconds)["day_label"]

	var dirty := false
	_rebuild_players_list()
	if _rebuild_encounter_card(): dirty = true
	if _rebuild_requests_list(): dirty = true
	if _rebuild_combat_window(): dirty = true
	if dirty and appearance: appearance.schedule_refresh()
