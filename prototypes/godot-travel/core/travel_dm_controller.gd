class_name TravelDMController
extends CanvasLayer
## Unified General Dungeon Master Interface adapted for Travel System 2D V3.1.
## Preserves the continuous `MESA DE DIRECCIÓN · PRIVADA` header and workspace structure
## of Dungeons' VttDmHud so the DM never leaves their habitual interface when entering 2D travel.
## Strictly isolated on CanvasLayer 25 + visibility_layer = 2 (NEVER drawn into Projector Window).

const GENERAL_DM_AREAS := [
	["scene", "Escena y viaje"],
	["time", "Tiempo"],
	["env", "Entorno"],
	["party", "Personajes y grupo"],
	["encounters", "Encuentros"],
	["presentation", "Presentación"],
	["save", "Guardado"],
]

const WEATHER_BUTTONS := [
	["clear", "Despejado"],
	["breeze", "Brisa"],
	["overcast", "Nublado"],
	["mist", "Niebla"],
	["rain", "Lluvia"],
	["storm", "Tormenta"],
]

const WIND_BUTTONS := [
	["auto", "Auto"],
	["calm", "Calma"],
	["breeze", "Brisa"],
	["moderate", "Moderado"],
	["strong", "Fuerte"],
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

const TABLE_MAPS_25D := [
	["retiro", "Retiro del Dragón (2.5D)"],
	["pleamar", "Cuevas de Pleamar (2.5D)"],
	["camp-bosque", "Campamento · Bosque"],
	["camp-refugio", "Campamento · Refugio costero"],
	["pecio", "Pecio Rosa de los Vientos (2.5D)"],
]

var dm_root: Control
var header_bar: PanelContainer
var hdr_title_lbl: Label
var hdr_sub_lbl: Label
var hdr_mode_chip: Label
var hdr_proj_chip: Label

var panel: PanelContainer
var scroll: ScrollContainer
var dm_notes_lbl: Label
var save_status_lbl: Label
var formation_summary_lbl: Label
var sep_status_lbl: Label
var physical_die_spin: SpinBox
var separation_spin: SpinBox
var wide_split_chk: CheckButton
var proj_hud_chk: CheckButton
var cam_focus_opt: OptionButton
var pecio_state_opt: OptionButton
var pecio_entry_opt: OptionButton
var boat_loc_opt: OptionButton
var event_pick_opt: OptionButton
var cin_pick_opt: OptionButton
var companion_pick_opt: OptionButton
var map_25d_opt: OptionButton

var area_tabs_bar: HBoxContainer
var area_containers: Dictionary = {} ## area_id -> VBoxContainer
var active_area: String = "all" ## "all" | one of GENERAL_DM_AREAS keys
var general_dm_areas: Array[String] = []
var section_headers: Array[String] = []
var advanced_drawers: Dictionary = {} ## drawer_id -> VBoxContainer

var _controller: Node = null
var _title_font: Font = null
var _body_font: Font = null
var _last_focus_sig: String = ""

func _ready() -> void:
	layer = 25
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_title_font = TravelResourceResolver.resolve_ui_font("Metamorphous-Regular.ttf")
	_body_font = TravelResourceResolver.resolve_ui_font("Almendra-Regular.ttf")
	_build_panel()

func bind_controller(ctrl: Node) -> void:
	_controller = ctrl

func toggle_panel() -> void:
	visible = not visible

func set_active_area(area_id: String) -> void:
	active_area = area_id
	for k in area_containers.keys():
		var c: Control = area_containers[k]
		if is_instance_valid(c):
			c.visible = (area_id == "all" or k == area_id)

func set_drawer_open(drawer_id: String, is_open: bool) -> void:
	if advanced_drawers.has(drawer_id):
		var d: VBoxContainer = advanced_drawers[drawer_id]
		if is_instance_valid(d):
			d.visible = is_open

func _make_style(bg: Color = Color(0.03, 0.06, 0.08, 0.95), border: Color = Color(0.78, 0.63, 0.34, 0.92), pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(pad)
	return sb

func _make_section_card() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.10, 0.13, 0.90)
	sb.border_color = Color(0.36, 0.50, 0.54, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	return sb

func _build_panel() -> void:
	section_headers.clear()
	general_dm_areas.clear()
	advanced_drawers.clear()
	area_containers.clear()

	dm_root = Control.new()
	dm_root.name = "GeneralDmInterfaceTravelRoot"
	dm_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	dm_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dm_root.visibility_layer = 2
	add_child(dm_root)

	# Continuous Top Header matching VttDmHud ("MESA DE DIRECCIÓN · PRIVADA")
	header_bar = PanelContainer.new()
	header_bar.name = "DmGeneralHeaderBar"
	header_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header_bar.offset_bottom = 54
	header_bar.visibility_layer = 2
	header_bar.add_theme_stylebox_override("panel", _make_style(Color(0.025, 0.06, 0.072, 0.95), Color(0.76, 0.62, 0.34, 0.85), 8))
	dm_root.add_child(header_bar)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	header_bar.add_child(hrow)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 1)
	hrow.add_child(title_box)
	var eyebrow := Label.new()
	eyebrow.text = "MESA DE DIRECCIÓN · PRIVADA"
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", Color("#d9b466"))
	title_box.add_child(eyebrow)

	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	title_box.add_child(trow)
	hdr_title_lbl = Label.new()
	hdr_title_lbl.text = "Isla de las Tempestades"
	if _title_font:
		hdr_title_lbl.add_theme_font_override("font", _title_font)
	hdr_title_lbl.add_theme_font_size_override("font_size", 17)
	hdr_title_lbl.add_theme_color_override("font_color", Color("#f7dfac"))
	trow.add_child(hdr_title_lbl)

	hdr_sub_lbl = Label.new()
	hdr_sub_lbl.text = "Viaje 2D"
	hdr_sub_lbl.add_theme_font_size_override("font_size", 12)
	hdr_sub_lbl.add_theme_color_override("font_color", Color("#9eb9bf"))
	trow.add_child(hdr_sub_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_child(spacer)

	hdr_mode_chip = Label.new()
	hdr_mode_chip.text = "● Viaje 2D activo"
	hdr_mode_chip.add_theme_font_size_override("font_size", 12)
	hdr_mode_chip.add_theme_color_override("font_color", Color("#6fe0a4"))
	hrow.add_child(hdr_mode_chip)

	hdr_proj_chip = Label.new()
	hdr_proj_chip.text = "Proyector [F3]"
	hdr_proj_chip.add_theme_font_size_override("font_size", 12)
	hdr_proj_chip.add_theme_color_override("font_color", Color("#f2d085"))
	hrow.add_child(hdr_proj_chip)

	var proj_btn := Button.new()
	proj_btn.text = "Proyector"
	proj_btn.pressed.connect(func():
		var tbl := get_node_or_null("/root/StormwreckTable")
		if tbl and tbl.has_method("toggle_projector_window"):
			tbl.call("toggle_projector_window")
	)
	hrow.add_child(proj_btn)

	var save_hdr_btn := Button.new()
	save_hdr_btn.text = "Guardar mesa"
	save_hdr_btn.pressed.connect(func(): _send({"action": "save_state"}))
	hrow.add_child(save_hdr_btn)

	var hide_hdr_btn := Button.new()
	hide_hdr_btn.text = "Ocultar [Tab]"
	hide_hdr_btn.pressed.connect(func(): toggle_panel())
	hrow.add_child(hide_hdr_btn)

	# Docked Right DM Workspace Drawer (organized into the 7 General DM Areas, zero duplicate panels!)
	panel = PanelContainer.new()
	panel.name = "DmGeneralWorkspacePanel"
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -548
	panel.offset_right = -12
	panel.offset_top = 60
	panel.offset_bottom = -14
	panel.visibility_layer = 2
	panel.add_theme_stylebox_override("panel", _make_style())
	dm_root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	# Area selector tabs matching General DM Interface categories
	var tabs_flow := HFlowContainer.new()
	tabs_flow.add_theme_constant_override("h_separation", 4)
	tabs_flow.add_theme_constant_override("v_separation", 4)
	outer.add_child(tabs_flow)
	var all_btn := Button.new()
	all_btn.text = "Vista completa"
	all_btn.pressed.connect(func(): set_active_area("all"))
	tabs_flow.add_child(all_btn)
	for area in GENERAL_DM_AREAS:
		var aid := String(area[0])
		var albl := String(area[1])
		general_dm_areas.append(albl)
		var ab := Button.new()
		ab.text = albl
		ab.pressed.connect(func(): set_active_area(aid))
		tabs_flow.add_child(ab)

	dm_notes_lbl = Label.new()
	dm_notes_lbl.text = "Sin encuentro activo."
	dm_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	dm_notes_lbl.add_theme_font_size_override("font_size", 13)
	dm_notes_lbl.add_theme_color_override("font_color", Color("#ffd090"))
	outer.add_child(dm_notes_lbl)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)

	# ==========================================================================
	# AREA 1 · ESCENA Y VIAJE (1. Viaje)
	# ==========================================================================
	var area_scene := _make_area_box(v, "scene")
	var s1 := _add_section(area_scene, "1. Viaje")
	var rsel := _hbox(s1)
	var route_opt := OptionButton.new()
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
	go_route.text = "Cambiar ruta"
	go_route.pressed.connect(func():
		_send({"action": "switch_route", "route_id": String(route_opt.get_item_metadata(route_opt.selected)), "direction": String(dir_opt.get_item_metadata(dir_opt.selected))})
	)
	rsel.add_child(go_route)

	var vrow := _hbox(s1)
	_btn(vrow, "Pausa / Seguir", {"action": "toggle_pause"})
	_btn(vrow, "Invertir sentido", {"action": "reverse"})
	_btn(vrow, "Llegar ahora", {"action": "complete_arrival"})

	var map25_row := _hbox(s1)
	map_25d_opt = OptionButton.new()
	for m25 in TABLE_MAPS_25D:
		map_25d_opt.add_item(m25[1])
		map_25d_opt.set_item_metadata(map_25d_opt.item_count - 1, m25[0])
	map25_row.add_child(map_25d_opt)
	var go_map25 := Button.new()
	go_map25.text = "Ir a escena 2.5D"
	go_map25.pressed.connect(func():
		var tbl := get_node_or_null("/root/StormwreckTable")
		if tbl and tbl.has_method("switch_map"):
			tbl.call("switch_map", String(map_25d_opt.get_item_metadata(map_25d_opt.selected)))
	)
	map25_row.add_child(go_map25)

	# ==========================================================================
	# AREA 4 · PERSONAJES Y GRUPO (2. Grupo)
	# ==========================================================================
	var area_party := _make_area_box(v, "party")
	var s2 := _add_section(area_party, "2. Grupo")
	formation_summary_lbl = Label.new()
	formation_summary_lbl.text = "Formación activa"
	formation_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	formation_summary_lbl.add_theme_font_size_override("font_size", 12)
	formation_summary_lbl.add_theme_color_override("font_color", Color("#cde6ea"))
	s2.add_child(formation_summary_lbl)

	var g_prep := _hbox(s2)
	_btn(g_prep, "Preparación", {"action": "dm_reopen_preparation"})
	_btn(g_prep, "Confirmar salida", {"action": "dm_confirm_preparation"})
	_btn(g_prep, "Rotar Vanguardia", {"action": "rotate_vanguard"})
	_btn(g_prep, "Reagrupar todos", {"action": "dm_regroup_all"})

	var g_auto := _hbox(s2)
	_btn(g_auto, "Auto-marcha todos ON", {"action": "dm_set_auto_march_all", "value": true})
	_btn(g_auto, "Detener todos", {"action": "dm_set_auto_march_all", "value": false})
	_btn(g_auto, "Antorcha On/Off", {"action": "toggle_torch"})

	var sep_row := _hbox(s2)
	var sep_lbl := Label.new()
	sep_lbl.text = "Separación máx (m):"
	sep_row.add_child(sep_lbl)
	separation_spin = SpinBox.new()
	separation_spin.min_value = 4
	separation_spin.max_value = 120
	separation_spin.value = 15
	separation_spin.value_changed.connect(func(val: float): _send({"action": "dm_set_max_separation", "value": val}))
	sep_row.add_child(separation_spin)
	wide_split_chk = CheckButton.new()
	wide_split_chk.text = "Separación amplia"
	wide_split_chk.toggled.connect(func(on: bool): _send({"action": "dm_set_allow_wide_split", "value": on}))
	sep_row.add_child(wide_split_chk)

	sep_status_lbl = Label.new()
	sep_status_lbl.add_theme_font_size_override("font_size", 12)
	sep_status_lbl.add_theme_color_override("font_color", Color("#ffd494"))
	s2.add_child(sep_status_lbl)

	var adv_party := _add_collapsible(s2, "adv_party_members", "Avanzado: Compañeros, PNJ aliados y dados")
	var comp_row := _hbox(adv_party)
	companion_pick_opt = OptionButton.new()
	companion_pick_opt.add_item("Blepp (PNJ aliado · Kobold)")
	companion_pick_opt.set_item_metadata(0, {"id": "npc_blepp", "name": "Blepp", "role": "Kobold guía", "control_kind": "ally_npc", "sprite_id": "sw-kobold"})
	companion_pick_opt.add_item("Tarak (PNJ aliado)")
	companion_pick_opt.set_item_metadata(1, {"id": "npc_tarak", "name": "Tarak", "role": "Herbolario", "control_kind": "ally_npc", "sprite_id": "wizard"})
	companion_pick_opt.add_item("Explorador compañero")
	companion_pick_opt.set_item_metadata(2, {"id": "comp_scout", "name": "Explorador", "role": "Compañero", "control_kind": "companion", "sprite_id": "rogue"})
	companion_pick_opt.add_item("Draco acompañante")
	companion_pick_opt.set_item_metadata(3, {"id": "comp_drake", "name": "Draco", "role": "Criatura", "control_kind": "creature", "sprite_id": "sw-fume-drake"})
	comp_row.add_child(companion_pick_opt)
	var add_comp_btn := Button.new()
	add_comp_btn.text = "+ Añadir al viaje"
	add_comp_btn.pressed.connect(func():
		var spec: Dictionary = companion_pick_opt.get_item_metadata(companion_pick_opt.selected)
		_send({"action": "dm_add_participant", "participant": spec})
	)
	comp_row.add_child(add_comp_btn)

	var drow := _hbox(adv_party)
	_btn(drow, "Dados Digital", {"action": "set_dice_mode", "value": "digital"})
	_btn(drow, "Dados Físico", {"action": "set_dice_mode", "value": "physical"})
	physical_die_spin = SpinBox.new()
	physical_die_spin.min_value = 1
	physical_die_spin.max_value = 20
	physical_die_spin.value = 15
	drow.add_child(physical_die_spin)
	var push_btn := Button.new()
	push_btn.text = "Fijar d20"
	push_btn.pressed.connect(func(): _send({"action": "push_physical_die", "value": int(physical_die_spin.value)}))
	drow.add_child(push_btn)

	# ==========================================================================
	# AREA 2 · TIEMPO Y DESCANSO (3. Tiempo + 6. Descanso)
	# ==========================================================================
	var area_time := _make_area_box(v, "time")
	var s3 := _add_section(area_time, "3. Tiempo")
	var rp := _hbox(s3)
	_btn(rp, "Ritmo Sigiloso", {"action": "set_pace", "value": "slow"})
	_btn(rp, "Normal", {"action": "set_pace", "value": "normal"})
	_btn(rp, "Rápido (-5 PP)", {"action": "set_pace", "value": "fast"})
	var srow := _hbox(s3)
	for sp in [[1.0, "1x"], [2.0, "2x"], [4.0, "4x"], [8.0, "8x"]]:
		_btn(srow, sp[1], {"action": "set_speed", "value": sp[0]})
	_btn(srow, "Resumir tramo", {"action": "summarize_segment"})
	var trow_dm := _hbox(s3)
	for hr in [[6.0, "Amanecer"], [12.0, "Mediodía"], [18.5, "Atardecer"], [22.5, "Noche"]]:
		_btn(trow_dm, hr[1], {"action": "set_hour", "value": hr[0]})
	var wrow_t := _hbox(s3)
	_btn(wrow_t, "+15 min", {"action": "advance_minutes", "value": 15.0})
	_btn(wrow_t, "Esperar 30 min", {"action": "wait_minutes", "value": 30.0})
	_btn(wrow_t, "Esperar 1 h", {"action": "wait_minutes", "value": 60.0})

	var s6 := _add_section(area_time, "6. Descanso")
	var rest_row := _hbox(s6)
	_btn(rest_row, "Descanso corto (1 h)", {"action": "short_rest"})
	_btn(rest_row, "Descanso largo (8 h)", {"action": "long_rest"})
	_btn(rest_row, "Entrar a campamento", {"action": "camp_detour"})

	# ==========================================================================
	# AREA 3 · ENTORNO (4. Entorno)
	# ==========================================================================
	var area_env := _make_area_box(v, "env")
	var s4 := _add_section(area_env, "4. Entorno")
	var wx_row := _hbox(s4)
	for wb in WEATHER_BUTTONS:
		_btn(wx_row, wb[1], {"action": "set_weather", "value": wb[0]})
	var wind_row := _hbox(s4)
	var w_lbl := Label.new()
	w_lbl.text = "Viento:"
	wind_row.add_child(w_lbl)
	for wib in WIND_BUTTONS:
		_btn(wind_row, wib[1], {"action": "dm_set_wind", "value": wib[0]})
	var tide_row := _hbox(s4)
	for tb in TIDE_BUTTONS:
		_btn(tide_row, tb[1], {"action": "set_tide", "value": tb[0]})
	var adv_env := _add_collapsible(s4, "adv_env", "Avanzado: Relámpago y accesibilidad")
	var env_ax := _hbox(adv_env)
	_btn(env_ax, "Lanzar relámpago", {"action": "trigger_lightning"})
	_btn(env_ax, "Efectos reducidos On/Off", {"action": "toggle_reduced_effects"})

	# ==========================================================================
	# AREA 5 · ENCUENTROS (5. Encuentros)
	# ==========================================================================
	var area_enc := _make_area_box(v, "encounters")
	var s5 := _add_section(area_enc, "5. Encuentros")
	var ev_row := _hbox(s5)
	event_pick_opt = OptionButton.new()
	event_pick_opt.custom_minimum_size = Vector2(290, 0)
	event_pick_opt.clip_text = true
	var defs := StormwreckEncounters.get_all_definitions()
	for eid in defs.keys():
		event_pick_opt.add_item(String(defs[eid].get("title", eid)))
		event_pick_opt.set_item_metadata(event_pick_opt.item_count - 1, eid)
	ev_row.add_child(event_pick_opt)
	var trig_ev := Button.new()
	trig_ev.text = "Disparar"
	trig_ev.pressed.connect(func():
		_send({"action": "trigger_event", "value": String(event_pick_opt.get_item_metadata(event_pick_opt.selected))})
	)
	ev_row.add_child(trig_ev)

	var adv_combat := _add_collapsible(s5, "adv_combat", "Avanzado: Resolución de combate (6 estados)")
	var crow1 := _hbox(adv_combat)
	_btn(crow1, "Victoria", {"action": "resolve_combat", "value": "victory"})
	_btn(crow1, "Derrota", {"action": "resolve_combat", "value": "defeat"})
	_btn(crow1, "Huida", {"action": "resolve_combat", "value": "flee"})
	var crow2 := _hbox(adv_combat)
	_btn(crow2, "Negociado", {"action": "resolve_combat", "value": "negotiated"})
	_btn(crow2, "Rendición", {"action": "resolve_combat", "value": "surrender"})
	_btn(crow2, "Inconcluso", {"action": "resolve_combat", "value": "inconclusive"})

	# ==========================================================================
	# AREA 6 · PRESENTACIÓN (7. Cinematografía)
	# ==========================================================================
	var area_pres := _make_area_box(v, "presentation")
	var s7 := _add_section(area_pres, "7. Cinematografía")
	var cam_row := _hbox(s7)
	var cam_lbl := Label.new()
	cam_lbl.text = "Foco cámara:"
	cam_row.add_child(cam_lbl)
	cam_focus_opt = OptionButton.new()
	cam_focus_opt.add_item("Grupo (automático)")
	cam_focus_opt.set_item_metadata(0, "group")
	cam_focus_opt.item_selected.connect(func(idx: int):
		_send({"action": "dm_set_camera_focus", "value": String(cam_focus_opt.get_item_metadata(idx))})
	)
	cam_row.add_child(cam_focus_opt)
	proj_hud_chk = CheckButton.new()
	proj_hud_chk.text = "HUD Proyector"
	proj_hud_chk.button_pressed = true
	proj_hud_chk.toggled.connect(func(on: bool): _send({"action": "dm_toggle_projector_hud", "value": on}))
	cam_row.add_child(proj_hud_chk)

	var cin_row := _hbox(s7)
	cin_pick_opt = OptionButton.new()
	cin_pick_opt.custom_minimum_size = Vector2(290, 0)
	cin_pick_opt.clip_text = true
	for cid in TravelTypes.CINEMATICS:
		var ctitle := String(TravelPresentation.CINEMATIC_CATALOG.get(cid, {}).get("title", cid))
		cin_pick_opt.add_item(ctitle)
		cin_pick_opt.set_item_metadata(cin_pick_opt.item_count - 1, cid)
	cin_row.add_child(cin_pick_opt)
	var trig_cin := Button.new()
	trig_cin.text = "Lanzar"
	trig_cin.pressed.connect(func():
		_send({"action": "trigger_cinematic", "value": String(cin_pick_opt.get_item_metadata(cin_pick_opt.selected))})
	)
	cin_row.add_child(trig_cin)

	var adv_micro := _add_collapsible(s7, "adv_micro", "Avanzado: Micro-eventos ambientales contemplativos")
	var mrow := _hbox(adv_micro)
	for me in MICRO_EVENTS_ES:
		_btn(mrow, me[1], {"action": "trigger_micro_event", "value": me[0]})

	# ==========================================================================
	# AREA 7 · GUARDADO Y CONTINUIDAD (8. Guardado)
	# ==========================================================================
	var area_save := _make_area_box(v, "save")
	var s8 := _add_section(area_save, "8. Guardado")
	var sv_row := _hbox(s8)
	_btn(sv_row, "Guardar estado de viaje", {"action": "save_state"})
	_btn(sv_row, "Cargar último guardado", {"action": "load_state"})
	save_status_lbl = Label.new()
	save_status_lbl.text = "Persistencia atómica lista (estado de ruta, posiciones individuales y mundo)."
	save_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	save_status_lbl.add_theme_font_size_override("font_size", 12)
	save_status_lbl.add_theme_color_override("font_color", Color("#9ec4d0"))
	s8.add_child(save_status_lbl)

	var adv_world := _add_collapsible(s8, "adv_viaje", "Avanzado: Bote único y estado del Pecio")
	var brow := _hbox(adv_world)
	boat_loc_opt = OptionButton.new()
	for loc in BOAT_LOCATIONS_ES:
		boat_loc_opt.add_item(loc[1])
		boat_loc_opt.set_item_metadata(boat_loc_opt.item_count - 1, loc[0])
	brow.add_child(boat_loc_opt)
	var set_boat := Button.new()
	set_boat.text = "Reubicar bote"
	set_boat.pressed.connect(func():
		_send({"action": "set_rowboat_location", "value": String(boat_loc_opt.get_item_metadata(boat_loc_opt.selected))})
	)
	brow.add_child(set_boat)

	var prow := _hbox(adv_world)
	pecio_state_opt = OptionButton.new()
	pecio_state_opt.custom_minimum_size = Vector2(290, 0)
	pecio_state_opt.clip_text = true
	for ps in TravelTypes.PECIO_NARRATIVE_STATES:
		pecio_state_opt.add_item(String(PECIO_STATES_ES.get(ps, ps)))
		pecio_state_opt.set_item_metadata(pecio_state_opt.item_count - 1, ps)
	prow.add_child(pecio_state_opt)
	var set_pecio := Button.new()
	set_pecio.text = "Fijar Pecio"
	set_pecio.pressed.connect(func():
		_send({"action": "set_pecio_state", "value": String(pecio_state_opt.get_item_metadata(pecio_state_opt.selected))})
	)
	prow.add_child(set_pecio)

	var erow_p := _hbox(adv_world)
	pecio_entry_opt = OptionButton.new()
	pecio_entry_opt.add_item("C1 · Jarcia y cubierta")
	pecio_entry_opt.set_item_metadata(0, "c1_shrouds")
	pecio_entry_opt.add_item("C9 · Brecha de popa")
	pecio_entry_opt.set_item_metadata(1, "c9_hull_breach")
	erow_p.add_child(pecio_entry_opt)
	var set_ep := Button.new()
	set_ep.text = "Fijar acceso"
	set_ep.pressed.connect(func():
		_send({"action": "set_pecio_entry", "value": String(pecio_entry_opt.get_item_metadata(pecio_entry_opt.selected))})
	)
	erow_p.add_child(set_ep)

func _make_area_box(parent: VBoxContainer, area_id: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Area_" + area_id
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)
	area_containers[area_id] = box
	return box

func _add_section(parent: VBoxContainer, title_txt: String) -> VBoxContainer:
	section_headers.append(title_txt)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_section_card())
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	card.add_child(box)
	var lbl := Label.new()
	lbl.text = title_txt
	if _title_font:
		lbl.add_theme_font_override("font", _title_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#f2d085"))
	box.add_child(lbl)
	return box

func _add_collapsible(parent: VBoxContainer, drawer_id: String, label_txt: String) -> VBoxContainer:
	var btn := Button.new()
	btn.text = "▸ " + label_txt
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(btn)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 5)
	inner.visible = false
	parent.add_child(inner)
	advanced_drawers[drawer_id] = inner
	btn.pressed.connect(func():
		inner.visible = not inner.visible
		btn.text = ("▾ " if inner.visible else "▸ ") + label_txt
	)
	return inner

func _hbox(parent: VBoxContainer) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 4)
	parent.add_child(h)
	return h

func _btn(parent: Control, label: String, cmd: Dictionary) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(func(): _send(cmd))
	parent.add_child(b)
	return b

func _send(cmd: Dictionary) -> void:
	if _controller and _controller.has_method("apply_dm_command"):
		var res = _controller.call("apply_dm_command", cmd)
		var act := String(cmd.get("action", ""))
		if act in ["save_state", "load_state"] and is_instance_valid(save_status_lbl):
			var ok := typeof(res) == TYPE_DICTIONARY and bool(res.get("ok", false))
			save_status_lbl.text = ("Estado guardado correctamente." if act == "save_state" else "Estado cargado correctamente.") if ok else "No se pudo completar la operación."

func update_from_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	if is_instance_valid(hdr_title_lbl):
		hdr_title_lbl.text = String(snap.get("route_name", "Viaje 2D"))
	if is_instance_valid(hdr_sub_lbl):
		hdr_sub_lbl.text = "%s · %s · %.2f/%.2f km" % [
			String(snap.get("segment_name", "")),
			String(snap.get("clock_hhmm", "08:00")),
			float(snap.get("traveled_km", 0.0)),
			float(snap.get("total_km", 0.0)),
		]
	var form: Dictionary = snap.get("formation", {})
	var sep: Dictionary = snap.get("separation", {})
	if is_instance_valid(hdr_mode_chip):
		hdr_mode_chip.text = "● Preparando formación" if bool(form.get("prep_active", false)) else "● Viaje 2D en curso"
	if is_instance_valid(formation_summary_lbl):
		var names: Array[String] = []
		for p in form.get("participants", []):
			if typeof(p) == TYPE_DICTIONARY and bool(p.get("active_in_travel", true)):
				names.append("[%s] %s" % [String(p.get("slot_label", "")), String(p.get("name", ""))])
		formation_summary_lbl.text = "Orden (%d): %s" % [names.size(), " → ".join(names)]
	if is_instance_valid(sep_status_lbl):
		sep_status_lbl.text = "Dispersión: %.1f m (máx consecutivo %.1f / %.0f m) · Cámara: %s" % [
			float(sep.get("total_spread_m", 0.0)),
			float(sep.get("max_consecutive_m", 0.0)),
			float(sep.get("limit_m", 15.0)),
			String(snap.get("camera_framing", "compact")),
		]

	# Sync camera focus dropdown options dynamically with 1..N participants
	if is_instance_valid(cam_focus_opt):
		var fsig := ""
		var parts: Array = form.get("participants", [])
		for p in parts:
			if typeof(p) == TYPE_DICTIONARY and bool(p.get("active_in_travel", true)):
				fsig += String(p.get("id", "")) + ";"
		if fsig != _last_focus_sig:
			_last_focus_sig = fsig
			cam_focus_opt.clear()
			cam_focus_opt.add_item("Grupo (automático)")
			cam_focus_opt.set_item_metadata(0, "group")
			for p in parts:
				if typeof(p) == TYPE_DICTIONARY and bool(p.get("active_in_travel", true)):
					cam_focus_opt.add_item("Seguir a %s" % String(p.get("name", p.get("id", ""))))
					cam_focus_opt.set_item_metadata(cam_focus_opt.item_count - 1, String(p.get("id", "")))

	var ev: Dictionary = snap.get("active_event", {})
	var enc: Dictionary = snap.get("encounter", {})
	var boat_loc := String(snap.get("world_state", {}).get("rowboat_state", {}).get("location_id", "retiro_pier"))
	var p_state := String(snap.get("world_state", {}).get("pecio_state", {}).get("narrative_state", "undiscovered"))
	var p_state_es := String(PECIO_STATES_ES.get(p_state, p_state))
	if ev.is_empty():
		dm_notes_lbl.text = "Sin encuentro activo. Bote: %s | Pecio: %s" % [boat_loc, p_state_es]
	else:
		var amb := ""
		if ev.has("ambush_stealth_total"):
			amb = " | Sigilo=%d vs PP=%d" % [int(ev["ambush_stealth_total"]), int(ev.get("party_best_pp", 0))]
		var cstate := " | Estado: %s" % String(enc.get("state", "active"))
		var tact := ""
		if ev.has("vanguard_actual_id"):
			tact = " | Vanguardia real: %s (sep %.1f m)" % [String(ev["vanguard_actual_id"]), float(ev.get("spread_m", 0.0))]
		dm_notes_lbl.text = "DM [%s]: %s%s%s%s" % [String(ev.get("title", "")), String(ev.get("dm_notes", "")), amb, tact, cstate]
