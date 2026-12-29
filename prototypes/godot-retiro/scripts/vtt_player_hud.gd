class_name VttPlayerHud
extends RefCounted

const ThemeKit := preload("res://scripts/vtt_ui_theme.gd")
const UiStyle := preload("res://player/player_ui_style.gd")
const CampaignData := preload("res://scripts/vtt_campaign_data.gd")

var ui # VttRoleUi
var root: Control

# Top-left identity & dropdown
var identity_btn: Button
var hp_btn: Button
var status_chip: Label
var torch_chip: Label
var identity_menu: PanelContainer
var identity_menu_open: bool = false
var _inv_menu_btn: Button
var _settings_scroll: ScrollContainer

# Top-right clock
var clock_time_lbl: Label
var clock_sub_lbl: Label

# Top-center scene & combat notice
var scene_notice_panel: PanelContainer
var scene_notice_lbl: Label
var combat_notice_panel: PanelContainer
var combat_notice_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label

# Bottom-left virtual joystick
var joystick: ThemeKit.TacticalThumbStick

# Bottom-right actions
var interact_btn: Button
var dive_btn: Button
var _has_active_interactable: bool = false
var action_toggle_btn: Button
var exploration_menu: PanelContainer
var exploration_list: VBoxContainer
var end_turn_btn: Button
var air_lbl: Label
var exploration_open: bool = false

# Combat strip (bottom center)
var combat_strip: PanelContainer
var combat_init_row: HBoxContainer
var combat_hero_lbl: Label
var combat_cmd_row: HBoxContainer

# Modals
var modal_backdrop: ColorRect
var join_modal: PanelContainer
var join_cards_row: HBoxContainer
var join_confirm_btn: Button
var _pending_join_id: String = "mia"

var hp_modal: PanelContainer
var hp_modal_title: Label
var hp_modal_current_lbl: Label
var hp_amount_spin: SpinBox
var hp_modal_bar: ProgressBar
var _cam_follow_btns: Dictionary = {}

var sheet_modal: PanelContainer
var sheet_title_lbl: Label
var sheet_subtitle_lbl: Label
var sheet_tabs_bar: Control
var sheet_body_box: VBoxContainer
var _sheet_tab: String = "summary"

var inventory_modal
var inv_search_edit: LineEdit
var inv_gold_lbl: Label
var inv_list_box: VBoxContainer
var inv_detail_title: Label
var inv_detail_desc: Label
var inv_torch_btn: Button
var inv_add_panel: VBoxContainer
var inv_add_name: LineEdit
var inv_add_qty: SpinBox
var _inv_filter: String = "all"
var _inv_edit_mode: bool = false
var _inv_selected_key: String = "torch"

var settings_modal: PanelContainer
var settings_grid_chk: CheckButton
var settings_opacity_slider: HSlider
var settings_notice_chk: CheckButton

func _init(owner_ui) -> void:
	ui = owner_ui

func build(parent: Control) -> Control:
	root = Control.new()
	root.name = "PlayerInterfaceRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)

	_build_top_identity()
	_build_top_clock()
	_build_center_notices()
	_build_joystick()
	_build_bottom_actions()
	_build_combat_hud()
	_build_modals()
	refresh()
	return root

func _build_top_identity() -> void:
	var wrap := VBoxContainer.new()
	wrap.name = "IdentityWrap"
	wrap.position = Vector2(20, 18)
	wrap.add_theme_constant_override("separation", 8)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)

	var bar := ThemeKit.make_panel_style(ThemeKit.COL_PANEL, ThemeKit.COL_BORDER, 14, 10, 8, 1)
	var bar_panel := PanelContainer.new()
	bar_panel.add_theme_stylebox_override("panel", bar)
	wrap.add_child(bar_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar_panel.add_child(row)

	identity_btn = Button.new()
	identity_btn.name = "IdentityButton"
	ThemeKit.style_button(identity_btn, "pill", 999, 12, 6)
	identity_btn.pressed.connect(func():
		identity_menu_open = not identity_menu_open
		identity_menu.visible = identity_menu_open
	)
	row.add_child(identity_btn)

	hp_btn = Button.new()
	hp_btn.name = "HpButton"
	ThemeKit.style_button(hp_btn, "danger", 999, 12, 6)
	hp_btn.pressed.connect(func(): open_modal("hp"))
	row.add_child(hp_btn)

	status_chip = ThemeKit.make_label("Exploración", 13, ThemeKit.COL_GREEN)
	var chip_wrap := ThemeKit.make_pill_panel(Color(0.396, 0.761, 0.541, 0.55), Color(0.05, 0.14, 0.12, 0.85))
	chip_wrap.add_child(status_chip)
	row.add_child(chip_wrap)

	torch_chip = ThemeKit.make_label("Sin antorcha", 13, ThemeKit.COL_MUTED)
	var torch_wrap := ThemeKit.make_pill_panel(ThemeKit.COL_BORDER_SOFT, Color(0.06, 0.11, 0.13, 0.85))
	var torch_row := HBoxContainer.new()
	torch_row.add_theme_constant_override("separation", 5)
	torch_row.add_child(UiStyle.glyph("sun", 14, UiStyle.GOLD))
	torch_row.add_child(torch_chip)
	torch_wrap.add_child(torch_row)
	row.add_child(torch_wrap)

	# Desplegable rápido de jugador
	identity_menu = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 10)
	identity_menu.name = "IdentityMenu"
	identity_menu.visible = false
	UiStyle.decorate_modal(identity_menu, 0.0, 12, 10, true)
	wrap.add_child(identity_menu)

	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 5)
	identity_menu.add_child(mbox)

	var PrefsMenu = preload("res://player/player_preferences.gd")
	var actions := [
		["Hoja de personaje", "scroll", func(): open_modal("sheet"), false],
		["Mochila y equipo [%s]" % PrefsMenu.key_label("inventory"), "backpack", func(): open_modal("inventory"), true],
		["Cambiar aventurero", "party", func(): open_modal("join"), false],
		["Configuración y controles", "settings", func(): open_modal("settings"), false],
		["Enfocar vista Detalle", "compass", func(): ui.cam_detail(), false],
		["Vista Conjunto / Mapa", "map", func(): ui.cam_overview_toggle(), false]
	]
	for item in actions:
		var b := Button.new()
		b.text = item[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiStyle.style_button(b, "ghost", item[1])
		if bool(item[3]):
			_inv_menu_btn = b
		b.pressed.connect(func():
			identity_menu_open = false
			identity_menu.visible = false
			item[2].call()
		)
		mbox.add_child(b)

func _build_top_clock() -> void:
	var panel := ThemeKit.make_window_panel(ThemeKit.COL_BORDER, 12)
	panel.name = "PlayerClockOverlay"
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -268
	panel.offset_top = 18
	panel.offset_right = -20
	panel.offset_bottom = 92
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var eye := ThemeKit.make_eyebrow("RELOJ DE CAMPAÑA")
	vb.add_child(eye)

	clock_time_lbl = ThemeKit.make_label("Día 1 · 12:00:00", 16, ThemeKit.COL_HEADING)
	vb.add_child(clock_time_lbl)

	clock_sub_lbl = ThemeKit.make_label("Mediodía · Despejado · Exploración", 13, ThemeKit.COL_MUTED)
	vb.add_child(clock_sub_lbl)

func _build_center_notices() -> void:
	var vb := VBoxContainer.new()
	vb.name = "CenterNotices"
	vb.set_anchors_preset(Control.PRESET_TOP_WIDE)
	vb.offset_left = 430
	vb.offset_right = -430
	vb.offset_top = 58
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vb)

	scene_notice_panel = ThemeKit.make_pill_panel(ThemeKit.COL_BORDER, ThemeKit.COL_PANEL)
	scene_notice_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(scene_notice_panel)
	scene_notice_lbl = ThemeKit.make_title("Cubierta Principal (C1)", 13, ThemeKit.COL_HEADING)
	scene_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scene_notice_panel.add_child(scene_notice_lbl)

	combat_notice_panel = ThemeKit.make_pill_panel(ThemeKit.COL_COMBAT, Color(0.06, 0.14, 0.22, 0.94))
	combat_notice_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	combat_notice_panel.visible = false
	vb.add_child(combat_notice_panel)
	combat_notice_lbl = ThemeKit.make_label("Ronda 1 · Tu turno", 13, Color(0.86, 0.95, 1.0))
	combat_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_notice_panel.add_child(combat_notice_lbl)

	toast_panel = ThemeKit.make_pill_panel(ThemeKit.COL_GOLD, Color(0.05, 0.12, 0.13, 0.95))
	toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast_panel.visible = false
	vb.add_child(toast_panel)
	toast_lbl = ThemeKit.make_label("", 13, ThemeKit.COL_GOLD_BRIGHT)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_lbl)

func _build_joystick() -> void:
	var panel := ThemeKit.make_window_panel(ThemeKit.COL_BORDER_SOFT, 999)
	panel.name = "JoystickContainer"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 22
	panel.offset_top = -170
	panel.offset_right = 166
	panel.offset_bottom = -22
	panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.03, 0.07, 0.08, 0.55), ThemeKit.COL_BORDER_SOFT, 999, 6, 6, 1))
	root.add_child(panel)

	joystick = ThemeKit.TacticalThumbStick.new()
	joystick.name = "VirtualJoystick"
	joystick.direction_changed.connect(func(dir: Vector2): ui.set_virtual_joystick_vector(dir))
	panel.add_child(joystick)

func _build_bottom_actions() -> void:
	var wrap := VBoxContainer.new()
	wrap.name = "ActionControls"
	wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wrap.offset_left = -350
	wrap.offset_top = -360
	wrap.offset_right = -22
	wrap.offset_bottom = -22
	wrap.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_theme_constant_override("separation", 8)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)

	exploration_menu = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 12)
	exploration_menu.name = "ExplorationMenu"
	exploration_menu.visible = false
	wrap.add_child(exploration_menu)

	var ex_vb := VBoxContainer.new()
	ex_vb.add_theme_constant_override("separation", 6)
	exploration_menu.add_child(ex_vb)

	var ex_hdr := HBoxContainer.new()
	ex_vb.add_child(ex_hdr)
	var ex_title := ThemeKit.make_title("Acciones del Aventurero", 13, ThemeKit.COL_HEADING)
	ex_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_hdr.add_child(ex_title)
	var ex_close := Button.new()
	ex_close.text = "✕"
	ThemeKit.style_button(ex_close, "ghost", 6, 8, 2)
	ex_close.pressed.connect(func(): toggle_exploration_menu(false))
	ex_hdr.add_child(ex_close)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(296, 220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ex_vb.add_child(scroll)
	var fit_ex_scroll := func():
		if not is_instance_valid(scroll): return
		var vp := root.get_viewport_rect().size
		if vp.x <= 0.0 or vp.y <= 0.0: return
		scroll.custom_minimum_size = Vector2(clampf(vp.x * 0.24, 260.0, 320.0), clampf(vp.y * 0.34, 180.0, 340.0))
	root.resized.connect(fit_ex_scroll)
	fit_ex_scroll.call_deferred()

	exploration_list = VBoxContainer.new()
	exploration_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exploration_list.add_theme_constant_override("separation", 4)
	scroll.add_child(exploration_list)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(row)

	interact_btn = Button.new()
	interact_btn.name = "InteractButton"
	interact_btn.text = ""
	interact_btn.disabled = true
	interact_btn.visible = false
	interact_btn.focus_mode = Control.FOCUS_NONE
	ThemeKit.style_button(interact_btn, "gold_solid", 999, 16, 9)
	interact_btn.pressed.connect(func(): ui.trigger_nearby_interaction())
	row.add_child(interact_btn)

	dive_btn = Button.new()
	dive_btn.name = "AquaticDepthButton"
	dive_btn.tooltip_text = "U · Cambiar entre superficie y buceo"
	dive_btn.focus_mode = Control.FOCUS_NONE
	dive_btn.hide()
	ThemeKit.style_button(dive_btn, "pill_active", 999, 16, 9)
	dive_btn.pressed.connect(func(): ui.toggle_aquatic_depth())
	row.add_child(dive_btn)

	action_toggle_btn = Button.new()
	action_toggle_btn.name = "ActionToggleButton"
	action_toggle_btn.text = "Acciones"
	action_toggle_btn.icon = UiStyle.icon("sword")
	action_toggle_btn.add_theme_constant_override("icon_max_width", 16)
	action_toggle_btn.add_theme_color_override("icon_normal_color", ThemeKit.COL_GOLD_BRIGHT)
	action_toggle_btn.add_theme_color_override("icon_hover_color", ThemeKit.COL_HEADING)
	action_toggle_btn.focus_mode = Control.FOCUS_NONE
	ThemeKit.style_button(action_toggle_btn, "pill_active", 999, 14, 9)
	action_toggle_btn.pressed.connect(func(): toggle_exploration_menu(not exploration_open))
	row.add_child(action_toggle_btn)

	end_turn_btn = Button.new()
	end_turn_btn.name = "EndTurnButton"
	end_turn_btn.text = "Terminar turno →"
	end_turn_btn.visible = false
	end_turn_btn.focus_mode = Control.FOCUS_NONE
	ThemeKit.style_button(end_turn_btn, "combat", 999, 14, 9)
	end_turn_btn.pressed.connect(func(): ui.next_combat_turn())
	row.add_child(end_turn_btn)

	air_lbl = ThemeKit.make_label("", 13, ThemeKit.COL_MUTED)
	air_lbl.name = "AquaticAir"
	air_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	air_lbl.hide()
	wrap.add_child(air_lbl)

static func to_one_word_action(raw_prompt: String) -> String:
	var s := raw_prompt.strip_edges()
	if s.is_empty():
		return ""
	if s.begins_with("["):
		var close_idx := s.find("]")
		if close_idx != -1:
			s = s.substr(close_idx + 1).strip_edges()
	var low := s.to_lower()
	if "saltar" in low: return "Saltar"
	if "trepar" in low or "escalar" in low or "bordillo" in low: return "Trepar"
	if "emerger" in low: return "Emerger"
	if "bucear" in low: return "Bucear"
	if "hablar" in low or "conversar" in low: return "Hablar"
	if "abrir" in low: return "Abrir"
	if "cerrar" in low: return "Cerrar"
	if "avivar" in low: return "Avivar"
	if "cocinar" in low or "rancho" in low: return "Cocinar"
	if "encender" in low: return "Encender"
	if "apagar" in low: return "Apagar"
	if "sentarse" in low or "sentarte" in low: return "Sentarse"
	if "levantarse" in low or "incorporarse" in low or "levantarte" in low: return "Levantarse"
	if "tumbarse" in low or "acostarse" in low or "dormir" in low: return "Dormir"
	if "recolectar" in low: return "Recolectar"
	if "cosechar" in low: return "Cosechar"
	if "recoger" in low or "saquear" in low or "botín" in low: return "Recoger"
	if "romper" in low or "golpear" in low or "fracturar" in low: return "Romper"
	if "quemar" in low or "prender" in low or "destruir" in low: return "Quemar"
	if "sondear" in low: return "Sondear"
	if "examinar" in low or "inspeccionar" in low or "analizar" in low or "investigar" in low or "leer" in low or "mirar" in low or "observar" in low: return "Examinar"
	if "desembarcar" in low or "bajar del bote" in low: return "Bajar"
	if "embarcar" in low or "navegar" in low or "bote" in low: return "Navegar"
	if "palanca" in low or "torno" in low or "accionar" in low or "tirar" in low: return "Accionar"
	if "viajar" in low or "salir" in low or "continuar" in low or "regresar" in low or "senda" in low or "camino" in low or "ir a" in low or "entrar" in low or "cruzar" in low: return "Viajar"
	if "subir" in low: return "Subir"
	if "bajar" in low or "descender" in low: return "Bajar"
	if "tocar" in low: return "Tocar"
	for p in s.split(" ", false):
		var clean := p.strip_edges().trim_prefix("·").trim_suffix(":").trim_suffix(".")
		if clean.length() >= 2 and clean[0].to_upper() != clean[0].to_lower():
			return clean.substr(0, 1).to_upper() + clean.substr(1)
	return "Usar"

func refresh_aquatic_status(body: Node3D) -> void:
	if not dive_btn or not air_lbl:
		return
	var state = body.get("aquatic") if body else null
	# El interactuable contextual ocupa el hueco junto a Acciones en lugar de Bucear (85385df9)
	dive_btn.visible = (not _has_active_interactable) and state != null and state.surface_available
	air_lbl.visible = state != null and (state.submerged or state.wetness > 0.2)
	if dive_btn.visible:
		dive_btn.text = "Emerger" if state.wants_dive else "Bucear"
		dive_btn.disabled = bool(body.get("is_defeated")) or bool(body.get("is_transitioning")) or (ui.combat_controller and not ui.combat_controller.can_move(body))
	if air_lbl.visible:
		if state.submerged:
			var seconds := maxi(0, ceili(state.air_remaining))
			var breathing := "Respirando" if state.can_breathe() else "Aire %d:%02d" % [floori(seconds / 60.0), seconds % 60]
			air_lbl.text = "Sin aire · Agotamiento %d" % state.suffocation_exhaustion if state.suffocation_exhaustion > 0 else breathing
		else:
			air_lbl.text = "Empapado" if state.wetness > 0.7 else "Mojado"

func _build_combat_hud() -> void:
	combat_strip = ThemeKit.make_window_panel(ThemeKit.COL_COMBAT, 12)
	combat_strip.name = "CombatHudStrip"
	combat_strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	combat_strip.offset_left = -330
	combat_strip.offset_top = -126
	combat_strip.offset_right = 220
	combat_strip.offset_bottom = -20
	combat_strip.visible = false
	root.add_child(combat_strip)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	combat_strip.add_child(vb)

	combat_init_row = HBoxContainer.new()
	combat_init_row.add_theme_constant_override("separation", 6)
	vb.add_child(combat_init_row)

	combat_hero_lbl = ThemeKit.make_label("Movimiento: 7.5 m · Acción disponible", 13, ThemeKit.COL_HEADING)
	vb.add_child(combat_hero_lbl)

	combat_cmd_row = HBoxContainer.new()
	combat_cmd_row.add_theme_constant_override("separation", 6)
	vb.add_child(combat_cmd_row)

	var cmds := [
		["Atacar", "sword", func(): ui.perform_player_combat_action("Atacar", "attack")],
		["Conjurar", "sun", func(): ui.perform_player_combat_action("Conjurar", "cast")],
		["Esquivar", "shield", func(): ui.perform_player_combat_action("Esquivar", "stealth")],
		["Correr", "compass", func(): ui.perform_player_combat_action("Correr (+7.5 m)", "interact")]
	]
	for cmd in cmds:
		var b := Button.new()
		b.text = cmd[0]
		b.icon = UiStyle.icon(cmd[1])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 15)
		ThemeKit.style_button(b, "secondary", 8, 10, 5)
		b.pressed.connect(cmd[2])
		combat_cmd_row.add_child(b)

func _build_modals() -> void:
	modal_backdrop = ColorRect.new()
	modal_backdrop.name = "PlayerModalBackdrop"
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.015, 0.035, 0.045, 0.68)
	modal_backdrop.visible = false
	modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_backdrop.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close_modals()
	)
	root.add_child(modal_backdrop)

	_build_join_modal()
	_build_hp_modal()
	_build_sheet_modal()
	_build_inventory_modal()
	_build_settings_modal()

func _build_join_modal() -> void:
	join_modal = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 12)
	join_modal.name = "PlayerJoinModal"
	join_modal.set_anchors_preset(Control.PRESET_CENTER)
	join_modal.offset_left = -380
	join_modal.offset_top = -215
	join_modal.offset_right = 380
	join_modal.offset_bottom = 215
	join_modal.visible = false
	UiStyle.decorate_modal(join_modal, 72.0, 22, 16)
	root.add_child(join_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	join_modal.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	hdr.add_child(UiStyle.glyph("party", 26, UiStyle.GOLD))
	var hcol := VBoxContainer.new()
	hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hcol.add_theme_constant_override("separation", 2)
	hdr.add_child(hcol)
	hcol.add_child(ThemeKit.make_eyebrow(ui.meta.get("title", "El Rosa de los Vientos") + " · MESA DE JUGADORES"))
	hcol.add_child(ThemeKit.make_label("Elige tu aventurero", 21, ThemeKit.COL_HEADING))

	var sub := UiStyle.make_label("Selecciona el personaje con el que vas a explorar, combatir y consultar tu mochila o ficha.", 14, UiStyle.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)

	join_cards_row = HBoxContainer.new()
	join_cards_row.add_theme_constant_override("separation", 12)
	join_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(join_cards_row)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 8)
	vb.add_child(footer)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cerrar"
	UiStyle.style_button(cancel_btn, "secondary")
	cancel_btn.pressed.connect(func(): close_modals())
	footer.add_child(cancel_btn)

	join_confirm_btn = Button.new()
	join_confirm_btn.name = "JoinConfirmButton"
	join_confirm_btn.text = "Entrar a la mesa"
	UiStyle.style_button(join_confirm_btn, "gold_solid", "check")
	join_confirm_btn.pressed.connect(func():
		ui.select_player_character(_pending_join_id)
		close_modals()
	)
	footer.add_child(join_confirm_btn)

func _build_hp_modal() -> void:
	hp_modal = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 12)
	hp_modal.name = "HpDialogModal"
	hp_modal.set_anchors_preset(Control.PRESET_CENTER)
	hp_modal.offset_left = -215
	hp_modal.offset_top = -155
	hp_modal.offset_right = 215
	hp_modal.offset_bottom = 155
	hp_modal.visible = false
	UiStyle.decorate_modal(hp_modal, 50.0, 20, 16)
	root.add_child(hp_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	hp_modal.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	hdr.add_child(UiStyle.glyph("heart", 20, UiStyle.DANGER))
	hp_modal_title = ThemeKit.make_label("Puntos de golpe", 18, ThemeKit.COL_HEADING)
	hp_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hp_modal_title)
	var x_btn := Button.new()
	x_btn.text = "✕"
	UiStyle.style_button(x_btn, "ghost")
	x_btn.pressed.connect(func(): close_modals())
	hdr.add_child(x_btn)

	var status_card := UiStyle.make_section_card(vb, "")
	hp_modal_current_lbl = UiStyle.make_label("Actuales: 11 / 11", 15, UiStyle.GOLD_HI, true)
	hp_modal_current_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_card.add_child(hp_modal_current_lbl)
	hp_modal_bar = ProgressBar.new()
	UiStyle.style_hp_bar(hp_modal_bar, 11.0, 11.0)
	status_card.add_child(hp_modal_bar)

	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 6)
	vb.add_child(quick_row)
	for qd in [[-5, "−5"], [-1, "−1"], [1, "+1"], [5, "+5"]]:
		var qb := Button.new()
		qb.text = qd[1]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_button(qb, "danger" if qd[0] < 0 else "secondary")
		var d_val: int = qd[0]
		qb.pressed.connect(func():
			ui.apply_hp_delta(ui.selected_actor_id, d_val)
			refresh()
		)
		quick_row.add_child(qb)

	var spin_row := HBoxContainer.new()
	spin_row.add_theme_constant_override("separation", 10)
	vb.add_child(spin_row)
	spin_row.add_child(UiStyle.make_label("Cantidad exacta:", 14, UiStyle.MUTED))
	hp_amount_spin = SpinBox.new()
	hp_amount_spin.min_value = 1
	hp_amount_spin.max_value = 99
	hp_amount_spin.value = 1
	hp_amount_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_spinbox(hp_amount_spin)
	spin_row.add_child(hp_amount_spin)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var dmg_btn := Button.new()
	dmg_btn.name = "HpDamageButton"
	dmg_btn.text = "Daño −"
	dmg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(dmg_btn, "danger")
	dmg_btn.pressed.connect(func():
		ui.apply_hp_delta(ui.selected_actor_id, -int(hp_amount_spin.value))
		refresh()
	)
	btn_row.add_child(dmg_btn)

	var heal_btn := Button.new()
	heal_btn.name = "HpHealButton"
	heal_btn.text = "Curación +"
	heal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(heal_btn, "primary")
	heal_btn.pressed.connect(func():
		ui.apply_hp_delta(ui.selected_actor_id, int(hp_amount_spin.value))
		refresh()
	)
	btn_row.add_child(heal_btn)

	var close_btn := Button.new()
	close_btn.text = "Listo"
	UiStyle.style_button(close_btn, "secondary", "check")
	close_btn.pressed.connect(func(): close_modals())
	vb.add_child(close_btn)

func _build_sheet_modal() -> void:
	var host := Control.new()
	host.name = "CharacterSheetHost"
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.ui_root.add_child(host)
	var backdrop := ColorRect.new()
	backdrop.name = "CharacterSheetBackdrop"
	backdrop.color = Color(0.025, 0.018, 0.012, 0.20)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.hide()
	host.add_child(backdrop)
	backdrop.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: close_modals()
	)
	sheet_modal = preload("res://character_sheet/character_sheet.gd").new()
	sheet_modal.setup(ui, close_modals)
	sheet_modal.set("external_backdrop", backdrop)
	host.add_child(sheet_modal)
	sheet_title_lbl = sheet_modal.get("title_label")
	sheet_subtitle_lbl = sheet_modal.get("subtitle_label")
	sheet_tabs_bar = sheet_modal.get("tabs")
	sheet_body_box = sheet_modal.get("body_box")

func _build_inventory_modal() -> void:
	inventory_modal = preload("res://inventory/backpack_panel.gd").new()
	inventory_modal.setup(ui)
	inventory_modal.close_requested.connect(close_modals)
	root.add_child(inventory_modal)

func _sync_camera_follow_buttons() -> void:
	if _cam_follow_btns.is_empty():
		return
	var cur_fm: String = str(ui.camera.get("follow_mode")) if ui.camera else "follow"
	for mode_id in _cam_follow_btns:
		var btn: Button = _cam_follow_btns[mode_id]
		if is_instance_valid(btn):
			UiStyle.style_button(btn, "primary" if cur_fm == mode_id else "secondary")

func _build_settings_modal() -> void:
	settings_modal = ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 12)
	settings_modal.name = "PlayerSettingsModal"
	settings_modal.set_anchors_preset(Control.PRESET_CENTER)
	settings_modal.offset_left = -360
	settings_modal.offset_top = -300
	settings_modal.offset_right = 360
	settings_modal.offset_bottom = 300
	settings_modal.visible = false
	UiStyle.decorate_modal(settings_modal, 62.0, 20, 16)
	root.add_child(settings_modal)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 10)
	settings_modal.add_child(outer_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	outer_vb.add_child(hdr)
	hdr.add_child(UiStyle.glyph("settings", 24, UiStyle.GOLD))
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 1)
	hdr.add_child(title_col)
	title_col.add_child(ThemeKit.make_label("Configuración y controles", 19, ThemeKit.COL_HEADING))
	title_col.add_child(UiStyle.make_label("Preferencias locales del jugador · Guardado automático", 13, UiStyle.MUTED))
	var close_b := Button.new()
	close_b.text = "✕"
	UiStyle.style_button(close_b, "ghost")
	close_b.pressed.connect(func(): close_modals())
	hdr.add_child(close_b)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	outer_vb.add_child(tabs_row)

	var scroll := ScrollContainer.new()
	scroll.name = "PlayerSettingsScroll"
	_settings_scroll = scroll
	var _fit_settings_modal := func():
		if not is_instance_valid(_settings_scroll) or not is_instance_valid(root): return
		var vp := root.get_viewport_rect().size
		var sw := clampf(vp.x - 100.0, 420.0, 740.0)
		var sh := clampf(vp.y - 220.0, 260.0, 560.0)
		_settings_scroll.custom_minimum_size = Vector2(sw, sh)
		if is_instance_valid(settings_modal):
			var hw := (sw + 52.0) * 0.5
			var hh := (sh + 148.0) * 0.5
			settings_modal.offset_left = -hw
			settings_modal.offset_right = hw
			settings_modal.offset_top = -hh
			settings_modal.offset_bottom = hh
	_fit_settings_modal.call()
	root.resized.connect(_fit_settings_modal)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sbar := scroll.get_v_scroll_bar()
	if sbar:
		sbar.custom_minimum_size.x = 7.0
		var st_track := StyleBoxFlat.new()
		st_track.bg_color = Color(0.02, 0.05, 0.06, 0.55)
		st_track.set_corner_radius_all(4)
		var st_grab := StyleBoxFlat.new()
		st_grab.bg_color = Color(0.84, 0.68, 0.36, 0.78)
		st_grab.set_corner_radius_all(4)
		sbar.add_theme_stylebox_override("scroll", st_track)
		sbar.add_theme_stylebox_override("grabber", st_grab)
		sbar.add_theme_stylebox_override("grabber_highlight", st_grab)
		sbar.add_theme_stylebox_override("grabber_pressed", st_grab)
	outer_vb.add_child(scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 10)
	scroll.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(vb)

	var panel_wheel := VBoxContainer.new()
	panel_wheel.name = "SettingsWheelTab"
	panel_wheel.add_theme_constant_override("separation", 10)
	vb.add_child(panel_wheel)
	ui.preferences.build_wheel_controls(panel_wheel)

	var panel_display := VBoxContainer.new()
	panel_display.name = "SettingsDisplayTab"
	panel_display.add_theme_constant_override("separation", 10)
	panel_display.visible = false
	vb.add_child(panel_display)
	ui.preferences.build_controls(panel_display)

	var panel_keys := VBoxContainer.new()
	panel_keys.name = "SettingsKeybindsTab"
	panel_keys.add_theme_constant_override("separation", 8)
	panel_keys.visible = false
	vb.add_child(panel_keys)
	ui.preferences.build_keybinds_ui(panel_keys)

	var panel_cam := VBoxContainer.new()
	panel_cam.name = "SettingsCameraTab"
	panel_cam.add_theme_constant_override("separation", 10)
	panel_cam.visible = false
	vb.add_child(panel_cam)

	var cam_card := UiStyle.make_section_card(panel_cam, "Cámara táctica y encuadres", "camera", "Controla la órbita (±30°), la inclinación continua (5°–25°) y las vistas rápidas sobre el tablero.")
	var cam_row1 := HBoxContainer.new()
	cam_row1.add_theme_constant_override("separation", 6)
	cam_card.add_child(cam_row1)
	for c in [["↶ Orbitar −", func(): ui.cam_orbit(-1)], ["↷ Orbitar +", func(): ui.cam_orbit(1)], ["↓ Bajar", func(): ui.cam_tilt(-1)], ["↑ Subir", func(): ui.cam_tilt(1)]]:
		var cb := Button.new()
		cb.text = c[0]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_button(cb, "secondary")
		if cb.text.begins_with("↓") or cb.text.begins_with("↑"):
			var direction: int = -1 if cb.text.begins_with("↓") else 1
			cb.button_down.connect(func(): ui.camera._begin_tilt_hold(direction))
			cb.button_up.connect(func(): ui.camera._end_tilt_hold())
		else:
			cb.pressed.connect(c[1])
		cam_row1.add_child(cb)

	var cam_row2 := HBoxContainer.new()
	cam_row2.add_theme_constant_override("separation", 6)
	cam_card.add_child(cam_row2)
	for c in [["Detalle", "compass", func(): ui.cam_detail()], ["Conjunto", "map", func(): ui.cam_overview_toggle()], ["Inicio", "refresh", func(): ui.cam_reset()]]:
		var cb := Button.new()
		cb.text = c[0]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_button(cb, "secondary", c[1])
		cb.pressed.connect(c[2])
		cam_row2.add_child(cb)

	var follow_card := UiStyle.make_section_card(panel_cam, "Modo de seguimiento", "compass", "Elige si la cámara sigue al personaje activo, se ancla por zonas o permanece fija.")
	var follow_row := HBoxContainer.new()
	follow_row.add_theme_constant_override("separation", 8)
	follow_card.add_child(follow_row)
	_cam_follow_btns.clear()
	for item in [["Fija", "fixed"], ["Por zonas", "semiFixed"], ["Seguir", "follow"]]:
		var button := Button.new()
		button.text = item[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_button(button, "secondary")
		var fm_id: String = item[1]
		button.pressed.connect(func():
			ui.camera.set_follow_mode(fm_id)
			_sync_camera_follow_buttons()
		)
		follow_row.add_child(button)
		_cam_follow_btns[fm_id] = button
	_sync_camera_follow_buttons()

	var tips_card := UiStyle.make_section_card(panel_cam, "Atajos rápidos de cámara", "keyboard")
	var tips_grid := GridContainer.new()
	tips_grid.columns = 2
	tips_grid.add_theme_constant_override("h_separation", 16)
	tips_grid.add_theme_constant_override("v_separation", 6)
	tips_card.add_child(tips_grid)
	var PrefsRef = preload("res://player/player_preferences.gd")
	for pair in [[PrefsRef.key_label("cam_orbit_left") + " / " + PrefsRef.key_label("cam_orbit_right"), "Girar cámara"], [PrefsRef.key_label("cam_tilt_up") + " / " + PrefsRef.key_label("cam_tilt_down"), "Subir / bajar cámara"], ["Rueda", "Zoom ortográfico"], [PrefsRef.key_label("cam_center"), "Centrar en héroe"], [PrefsRef.key_label("cam_overview"), "Vista conjunto"], [PrefsRef.key_label("cam_projection"), "Perspectiva / Ortogonal"], [PrefsRef.key_label("cam_follow"), "Encuadre de grupo"], [PrefsRef.key_label("cam_detail"), "Detalle héroe"], [PrefsRef.key_label("cam_reset"), "Restablecer cámara"]]:
		var trow := HBoxContainer.new()
		trow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trow.add_theme_constant_override("separation", 8)
		tips_grid.add_child(trow)
		var kb := UiStyle.make_keycap_badge(pair[0])
		kb.custom_minimum_size.x = 68
		trow.add_child(kb)
		trow.add_child(UiStyle.make_label(pair[1], 13, UiStyle.INK))

	var tab_defs := [
		["wheel", "Rosa y Controles", "wheel", panel_wheel],
		["display", "Mapa y HUD", "grid", panel_display],
		["keys", "Mapeo de Teclas", "keyboard", panel_keys],
		["camera", "Cámara", "camera", panel_cam],
	]
	var tab_buttons: Array[Button] = []
	var switch_tab := func(target_id: String):
		if target_id != "keys":
			ui.preferences.cancel_keybind_capture()
		scroll.scroll_vertical = 0
		for i in range(tab_defs.size()):
			var td: Array = tab_defs[i]
			var active: bool = td[0] == target_id
			td[3].visible = active
			UiStyle.style_tab(tab_buttons[i], active, td[2])
		if target_id == "camera":
			_sync_camera_follow_buttons()
	for td in tab_defs:
		var tb := Button.new()
		tb.name = "SettingsTab_" + td[0]
		tb.text = td[1]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_tab(tb, td[0] == "wheel", td[2])
		var tid: String = td[0]
		tb.pressed.connect(func(): switch_tab.call(tid))
		tabs_row.add_child(tb)
		tab_buttons.append(tb)

func open_modal(kind: String) -> void:
	if kind=="inventory" and sheet_modal.visible:
		sheet_modal._release_inventory(); sheet_modal.hide()
		modal_backdrop.color=Color(0.015,0.035,0.045,0.68); modal_backdrop.show()
		if not ui.inventory_bridge.session.is_open: ui.inventory_bridge.begin()
		inventory_modal.refresh_view(); inventory_modal.show(); return
	if kind=="sheet" and inventory_modal.visible:
		inventory_modal.hide(); modal_backdrop.color=Color.TRANSPARENT
		_rebuild_sheet_body(); sheet_modal.show(); return
	if kind == "sheet" and sheet_modal.visible:
		sheet_modal.call("select_tab", "summary")
		return
	close_modals()
	modal_backdrop.color = Color.TRANSPARENT if kind == "sheet" else Color(0.015, 0.035, 0.045, 0.68)
	modal_backdrop.visible = true
	if kind == "join":
		_pending_join_id = ui.selected_actor_id
		_rebuild_join_cards()
		join_modal.visible = true
	elif kind == "hp":
		var a: Dictionary = ui.get_active_actor()
		hp_modal_title.text = "Puntos de golpe · %s" % a["name"]
		hp_modal_current_lbl.text = "Actuales: %d / %d PG" % [a["hp"], a["hp_max"]]
		if is_instance_valid(hp_modal_bar):
			UiStyle.style_hp_bar(hp_modal_bar, float(a["hp"]), float(a["hp_max"]))
		hp_modal.visible = true
	elif kind == "sheet":
		_rebuild_sheet_body()
		sheet_modal.visible = true
	elif kind == "inventory":
		ui.inventory_bridge.begin()
		inventory_modal.refresh_view()
		inventory_modal.visible = true
	elif kind == "settings":
		ui.preferences.sync_controls()
		_sync_camera_follow_buttons()
		settings_modal.visible = true

func close_modals() -> void:
	if ui and ui.preferences and ui.preferences.has_method("cancel_keybind_capture"):
		ui.preferences.cancel_keybind_capture()
	modal_backdrop.visible = false
	join_modal.visible = false
	hp_modal.visible = false
	sheet_modal.visible = false
	inventory_modal.visible = false
	settings_modal.visible = false
	ui.inventory_bridge.finish()

func toggle_exploration_menu(show: bool) -> void:
	exploration_open = show
	exploration_menu.visible = show
	if show:
		_rebuild_exploration_menu()

func _rebuild_join_cards() -> void:
	for c in join_cards_row.get_children():
		c.queue_free()
	for actor in ui.actors:
		var aid: String = actor["id"]
		var is_sel := aid == _pending_join_id
		var card := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = UiStyle.BG_HOVER if is_sel else UiStyle.BG_CARD
		csb.border_color = actor["color"] if is_sel else UiStyle.EDGE_SOFT
		csb.set_border_width_all(2 if is_sel else 1)
		csb.set_corner_radius_all(10)
		csb.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", csb)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		join_cards_row.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 7)
		card.add_child(vb)
		var portrait := preload("res://character_sheet/presentation.gd").Medallion.new()
		portrait.texture = preload("res://character_sheet/presentation.gd").portrait(actor, ui.tokens_by_node.get(actor.get("node_name", "")))
		portrait.custom_minimum_size = Vector2(82, 82)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(portrait)
		var nm := ThemeKit.make_label(actor["name"], 18, actor["color"])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm)
		var arch := UiStyle.make_label(actor["archetype"], 13, UiStyle.INK)
		arch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(arch)
		var jbar := ProgressBar.new()
		UiStyle.style_hp_bar(jbar, float(actor["hp"]), float(actor["hp_max"]))
		vb.add_child(jbar)
		var stats := UiStyle.make_label("PG %d/%d · CA %d · Vel %.1f m" % [actor["hp"], actor["hp_max"], actor["ac"], actor["speed"]], 13, UiStyle.MUTED)
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(stats)
		var pick_btn := Button.new()
		pick_btn.text = "Seleccionado" if is_sel else "Elegir"
		UiStyle.style_button(pick_btn, "primary" if is_sel else "secondary", "check" if is_sel else "")
		pick_btn.pressed.connect(func():
			_pending_join_id = aid
			_rebuild_join_cards()
		)
		vb.add_child(pick_btn)

func _rebuild_exploration_menu() -> void:
	for c in exploration_list.get_children():
		c.queue_free()
	var actor: Dictionary = ui.get_active_actor()
	if not actor.is_empty():
		exploration_list.add_child(ThemeKit.make_eyebrow("ATAQUES"))
		for atk in actor.get("attacks", []):
			var b := Button.new()
			b.text = "%s (%s · %s)" % [atk["name"], atk["bonus"], atk["damage"]]
			b.icon = UiStyle.icon("sword")
			b.add_theme_constant_override("icon_max_width", 14)
			b.clip_text = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ThemeKit.style_button(b, "secondary", 8, 10, 5)
			b.pressed.connect(func():
				ui.perform_player_combat_action(atk["name"], "attack")
				toggle_exploration_menu(false)
			)
			exploration_list.add_child(b)
		var spells: Array = actor.get("spells", [])
		if not spells.is_empty():
			exploration_list.add_child(ThemeKit.make_eyebrow("CONJUROS"))
			for sp in spells:
				var sb := Button.new()
				sb.text = "%s · %s" % [sp["name"], sp["detail"]]
				sb.icon = UiStyle.icon("sun")
				sb.add_theme_constant_override("icon_max_width", 14)
				sb.clip_text = true
				sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
				ThemeKit.style_button(sb, "secondary", 8, 10, 5)
				sb.pressed.connect(func():
					ui.perform_player_combat_action(sp["name"], "cast")
					toggle_exploration_menu(false)
				)
				exploration_list.add_child(sb)
	exploration_list.add_child(ThemeKit.make_eyebrow("POSES Y GESTOS ANIMADOS"))
	var PrefsEx = preload("res://player/player_preferences.gd")
	var quick_poses := [
		["Sentarse / Levantarse [%s]" % PrefsEx.key_label("sit"), "stance", "sit", "compass"],
		["Tumbarse / Incorporarse [%s]" % PrefsEx.key_label("prone"), "stance", "prone", "compass"],
		["Encender / Apagar antorcha [%s]" % PrefsEx.key_label("torch"), "torch", "", "sun"],
		["Saltar [%s]" % PrefsEx.key_label("jump"), "anim", "jump", "compass"],
		["Sigilo [%s]" % PrefsEx.key_label("stealth"), "stance", "stealth", "eye"],
	]
	for qp in quick_poses:
		var qb := Button.new()
		qb.text = qp[0]
		qb.icon = UiStyle.icon(qp[3])
		qb.add_theme_constant_override("icon_max_width", 14)
		qb.clip_text = true
		qb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ThemeKit.style_button(qb, "secondary", 8, 10, 5)
		var q_kind: String = qp[1]
		var q_arg: String = qp[2]
		qb.pressed.connect(func():
			if q_kind == "torch":
				ui.toggle_torch()
			elif q_kind == "anim" and q_arg == "jump" and ui.has_method("trigger_jump_action"):
				ui.call("trigger_jump_action")
			else:
				var t = ui.get_active_token_node()
				if t and q_kind == "stance" and t.has_method("set_stance"):
					t.set_stance(q_arg)
				elif t and q_kind == "anim" and t.has_method("play_action_animation"):
					t.play_action_animation(q_arg)
			toggle_exploration_menu(false)
		)
		exploration_list.add_child(qb)
	exploration_list.add_child(ThemeKit.make_eyebrow("ACCIONES DE EXPLORACIÓN"))
	for act in CampaignData.get_basic_exploration_actions():
		var ab := Button.new()
		ab.text = "%s — %s" % [act["label"], act["detail"]]
		ab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ThemeKit.style_button(ab, "ghost", 8, 10, 5)
		ab.pressed.connect(func():
			ui.perform_player_exploration_action(act)
			toggle_exploration_menu(false)
		)
		exploration_list.add_child(ab)

func _rebuild_sheet_body() -> void:
	if not sheet_modal.visible:
		sheet_modal.set("tab", "combat" if _sheet_tab == "full" else "summary")
	sheet_modal.call("refresh_view")

func _rebuild_inventory_list() -> void:
	inventory_modal.refresh_view()

func _update_inventory_detail() -> void:
	inventory_modal.refresh_view()

func show_toast(msg: String) -> void:
	if msg == "":
		toast_panel.visible = false
	else:
		toast_lbl.text = msg
		toast_panel.visible = true

func set_interaction_prompt(text: String, enabled: bool) -> void:
	if enabled and text != "":
		_has_active_interactable = true
		interact_btn.text = to_one_word_action(text)
		interact_btn.tooltip_text = text
		interact_btn.disabled = false
		interact_btn.visible = true
		ThemeKit.style_button(interact_btn, "gold_solid", 999, 16, 9)
		if dive_btn:
			dive_btn.visible = false
	else:
		_has_active_interactable = false
		interact_btn.text = ""
		interact_btn.tooltip_text = ""
		interact_btn.disabled = true
		interact_btn.visible = false
		if ui and ui.has_method("get_active_token_node"):
			refresh_aquatic_status(ui.get_active_token_node())

func refresh() -> void:
	var a: Dictionary = ui.get_active_actor()
	if not a.is_empty():
		identity_btn.text = "%s ⌄" % a["name"]
		hp_btn.text = "♥ PG %d/%d" % [a["hp"], a["hp_max"]]
		if hp_modal.visible:
			hp_modal_current_lbl.text = "Actuales: %d / %d PG" % [a["hp"], a["hp_max"]]
			if is_instance_valid(hp_modal_bar):
				UiStyle.style_hp_bar(hp_modal_bar, float(a["hp"]), float(a["hp_max"]))
	var torch_lit: bool = ui.is_torch_lit()
	torch_chip.text = "Antorcha viva" if torch_lit else "Sin antorcha"
	torch_chip.add_theme_color_override("font_color", ThemeKit.COL_GOLD_BRIGHT if torch_lit else ThemeKit.COL_MUTED)
	if is_instance_valid(_inv_menu_btn):
		var PrefsRef = preload("res://player/player_preferences.gd")
		_inv_menu_btn.text = "Mochila y equipo [%s]" % PrefsRef.key_label("inventory")

	var clock_info := CampaignData.format_clock_day_time(ui.clock_seconds)
	clock_time_lbl.text = clock_info["day_label"]
	var mode_str := "Combate" if ui.combat_active else ("Pausado" if not ui.clock_running else "Exploración")
	clock_sub_lbl.text = "%s · %s · %s" % [
		CampaignData.get_time_label_es(ui.get_env_time()),
		CampaignData.get_weather_label_es(ui.get_env_weather()),
		mode_str
	]

	scene_notice_panel.visible = ui.show_scene_notice
	scene_notice_lbl.text = ui.get_current_zone_display()

	combat_notice_panel.visible = ui.combat_active
	combat_strip.visible = ui.combat_active
	end_turn_btn.visible = ui.combat_active
	if ui.combat_active:
		var turn: Dictionary = ui.get_current_combatant()
		var is_my_turn: bool = not turn.is_empty() and turn.get("id", "") == ui.selected_actor_id
		status_chip.text = "¡Tu turno!" if is_my_turn else "En combate"
		combat_notice_lbl.text = "Ronda %d · Turno de %s" % [ui.combat_round, turn.get("name", "—")]
		combat_hero_lbl.text = "%s · Mov. %.1f m · CA %d · Inic. +%d" % [
			a.get("name", "Héroe"),
			float(a.get("speed", 7.5)),
			int(a.get("ac", 14)),
			int(a.get("initiative_bonus", 0))
		]
		for ch in combat_init_row.get_children():
			ch.queue_free()
		for i in range(ui.combat_order.size()):
			var entry: Dictionary = ui.combat_order[i]
			var pill := ThemeKit.make_pill_panel(
				ThemeKit.COL_GOLD_BRIGHT if i == ui.combat_turn_idx else ThemeKit.COL_BORDER,
				Color(0.32, 0.23, 0.09, 0.94) if i == ui.combat_turn_idx else ThemeKit.COL_SURFACE
			)
			pill.add_child(ThemeKit.make_label("%s (%d)" % [entry["name"], entry["init"]], 13, ThemeKit.COL_HEADING if i == ui.combat_turn_idx else ThemeKit.COL_INK))
			combat_init_row.add_child(pill)
	else:
		status_chip.text = "Exploración"
