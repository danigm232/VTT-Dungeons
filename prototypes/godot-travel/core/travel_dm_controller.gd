class_name TravelDMController
extends CanvasLayer
## Reorganized 8-Section Dungeon Master Control Panel for Dungeons Travel System 2D V3.
## Strictly isolated on CanvasLayer 25 (never drawn into projector SubViewport world_2d).
## Sections:
##   1. Viaje  2. Grupo  3. Tiempo  4. Entorno
##   5. Encuentros  6. Descanso  7. Cinematografía  8. Guardado
## Frequent table controls remain immediately accessible; advanced controls live inside
## clean collapsible drawers to reduce visual clutter during tabletop play.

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

var panel: PanelContainer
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

var _controller: Node = null
var _title_font: Font = null
var _body_font: Font = null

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

func set_drawer_open(drawer_id: String, is_open: bool) -> void:
	if advanced_drawers.has(drawer_id):
		var d: VBoxContainer = advanced_drawers[drawer_id]
		if is_instance_valid(d):
			d.visible = is_open

func _make_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.95)
	sb.border_color = Color(0.84, 0.66, 0.34, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	return sb

func _make_section_card() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.14, 0.88)
	sb.border_color = Color(0.42, 0.48, 0.56, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	return sb

func _build_panel() -> void:
	section_headers.clear()
	advanced_drawers.clear()

	panel = PanelContainer.new()
	panel.position = Vector2(1060, 48)
	panel.custom_minimum_size = Vector2(520, 822)
	panel.add_theme_stylebox_override("panel", _make_style())
	add_child(panel)

	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(494, 796)
	panel.add_child(scroll)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(476, 0)
	scroll.add_child(v)

	# Panel Header + Live DM Context Banner
	var head := Label.new()
	head.text = "DIRECTOR DE JUEGO · VIAJES 2D (Tab)"
	if _title_font:
		head.add_theme_font_override("font", _title_font)
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Color("#f7d89c"))
	v.add_child(head)

	dm_notes_lbl = Label.new()
	dm_notes_lbl.text = "Sin encuentro activo."
	dm_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	dm_notes_lbl.custom_minimum_size = Vector2(468, 0)
	if _body_font:
		dm_notes_lbl.add_theme_font_override("font", _body_font)
	dm_notes_lbl.add_theme_font_size_override("font_size", 14)
	dm_notes_lbl.add_theme_color_override("font_color", Color("#ffd090"))
	v.add_child(dm_notes_lbl)

	# ==========================================================================
	# 1. VIAJE
	# ==========================================================================
	var s1 := _add_section(v, "1. Viaje")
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
	go_route.text = "Enviar"
	go_route.pressed.connect(func():
		var rid := String(route_opt.get_item_metadata(route_opt.selected))
		var rdir := String(dir_opt.get_item_metadata(dir_opt.selected))
		_send({"action": "switch_route", "route_id": rid, "direction": rdir})
	)
	rsel.add_child(go_route)

	var vrow := _hbox(s1)
	_btn(vrow, "Pausa / Seguir", {"action": "toggle_pause"})
	_btn(vrow, "Invertir sentido", {"action": "reverse"})
	_btn(vrow, "Resumir tramo", {"action": "summarize_segment"})
	_btn(vrow, "Llegar ahora", {"action": "complete_arrival"})

	var adv_viaje := _add_collapsible(s1, "adv_viaje", "Avanzado: Bote único y estado del Pecio")
	var brow := _hbox(adv_viaje)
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

	var prow := _hbox(adv_viaje)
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

	var erow_p := _hbox(adv_viaje)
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

	# ==========================================================================
	# 2. GRUPO
	# ==========================================================================
	var s2 := _add_section(v, "2. Grupo")
	var rp := _hbox(s2)
	_btn(rp, "Sigiloso", {"action": "set_pace", "value": "slow"})
	_btn(rp, "Normal", {"action": "set_pace", "value": "normal"})
	_btn(rp, "Rápido (-5 PP)", {"action": "set_pace", "value": "fast"})
	var g2 := _hbox(s2)
	_btn(g2, "Antorcha On/Off", {"action": "toggle_torch"})
	_btn(g2, "Rotar Vanguardia", {"action": "rotate_vanguard"})

	var adv_dice := _add_collapsible(s2, "adv_dice", "Avanzado: Dados de mesa física vs digital")
	var drow := _hbox(adv_dice)
	_btn(drow, "Modo Digital", {"action": "set_dice_mode", "value": "digital"})
	_btn(drow, "Modo Físico", {"action": "set_dice_mode", "value": "physical"})
	physical_die_spin = SpinBox.new()
	physical_die_spin.min_value = 1
	physical_die_spin.max_value = 20
	physical_die_spin.value = 15
	drow.add_child(physical_die_spin)
	var push_btn := Button.new()
	push_btn.text = "Fijar d20"
	push_btn.pressed.connect(func():
		_send({"action": "push_physical_die", "value": int(physical_die_spin.value)})
	)
	drow.add_child(push_btn)

	# ==========================================================================
	# 3. TIEMPO
	# ==========================================================================
	var s3 := _add_section(v, "3. Tiempo")
	var srow := _hbox(s3)
	for sp in [0.5, 1.0, 2.0, 4.0]:
		_btn(srow, "%sx" % str(sp), {"action": "set_speed", "value": sp})
	_btn(srow, "+15 min", {"action": "advance_minutes", "value": 15.0})
	_btn(srow, "Esperar 30m", {"action": "wait_minutes", "value": 30.0})
	var trow := _hbox(s3)
	_btn(trow, "Amanecer", {"action": "set_hour", "value": 6.2})
	_btn(trow, "Día", {"action": "set_hour", "value": 13.0})
	_btn(trow, "Atardecer", {"action": "set_hour", "value": 19.0})
	_btn(trow, "Noche", {"action": "set_hour", "value": 22.5})

	# ==========================================================================
	# 4. ENTORNO
	# ==========================================================================
	var s4 := _add_section(v, "4. Entorno")
	var wrow := _hbox(s4)
	for wb in WEATHER_BUTTONS:
		_btn(wrow, wb[1], {"action": "set_weather", "value": wb[0]})
	var mrow := _hbox(s4)
	for mb in TIDE_BUTTONS:
		_btn(mrow, "Marea: " + mb[1], {"action": "set_tide", "value": mb[0]})

	var adv_fx := _add_collapsible(s4, "adv_env_fx", "Avanzado: Clima dinámico y microeventos")
	var fxrow := _hbox(adv_fx)
	_btn(fxrow, "Efectos reducidos", {"action": "toggle_reduced_effects"})
	_btn(fxrow, "Relámpago", {"action": "trigger_lightning"})
	var micro_opt := OptionButton.new()
	for mpair in MICRO_EVENTS_ES:
		micro_opt.add_item(mpair[1])
		micro_opt.set_item_metadata(micro_opt.item_count - 1, mpair[0])
	fxrow.add_child(micro_opt)
	var fire_micro := Button.new()
	fire_micro.text = "Lanzar"
	fire_micro.pressed.connect(func():
		_send({"action": "trigger_micro_event", "value": String(micro_opt.get_item_metadata(micro_opt.selected))})
	)
	fxrow.add_child(fire_micro)

	# ==========================================================================
	# 5. ENCUENTROS
	# ==========================================================================
	var s5 := _add_section(v, "5. Encuentros")
	var erow := _hbox(s5)
	_btn(erow, "Aguas Termales", {"action": "trigger_event", "value": "enc_hot_springs_stir"})
	_btn(erow, "Kobolds", {"action": "trigger_event", "value": "enc_renegade_kobolds"})
	_btn(erow, "Oso Lechuza", {"action": "trigger_event", "value": "enc_owlbear_skirmish"})

	var crow := _hbox(s5)
	_btn(crow, "Victoria", {"action": "resolve_combat", "value": "victory"})
	_btn(crow, "Derrota (Rescate)", {"action": "resolve_combat", "value": "defeat"})
	_btn(crow, "Huida", {"action": "resolve_combat", "value": "flee"})
	_btn(crow, "Negociación", {"action": "resolve_combat", "value": "negotiated"})
	_btn(crow, "Rendición", {"action": "resolve_combat", "value": "surrender"})
	_btn(crow, "Inconcluso", {"action": "resolve_combat", "value": "inconclusive"})

	var adv_ev := _add_collapsible(s5, "adv_events", "Avanzado: Catálogo completo de eventos (21)")
	var ev_sel_row := _hbox(adv_ev)
	event_pick_opt = OptionButton.new()
	event_pick_opt.custom_minimum_size = Vector2(340, 0)
	event_pick_opt.clip_text = true
	var defs := StormwreckEncounters.get_all_definitions()
	for k in defs.keys():
		event_pick_opt.add_item(String(defs[k]["title"]))
		event_pick_opt.set_item_metadata(event_pick_opt.item_count - 1, k)
	ev_sel_row.add_child(event_pick_opt)
	var fire_ev := Button.new()
	fire_ev.text = "Lanzar"
	fire_ev.pressed.connect(func():
		var key := String(event_pick_opt.get_item_metadata(event_pick_opt.selected))
		_send({"action": "trigger_event", "value": key})
	)
	ev_sel_row.add_child(fire_ev)

	# ==========================================================================
	# 6. DESCANSO
	# ==========================================================================
	var s6 := _add_section(v, "6. Descanso")
	var dsc_row := _hbox(s6)
	_btn(dsc_row, "Descanso corto (1h)", {"action": "short_rest"})
	_btn(dsc_row, "Descanso largo (8h)", {"action": "long_rest"})
	_btn(dsc_row, "Desvío a Campamento", {"action": "camp_detour"})

	# ==========================================================================
	# 7. CINEMATOGRAFÍA
	# ==========================================================================
	var s7 := _add_section(v, "7. Cinematografía")
	var cquick := _hbox(s7)
	var pause_cin := Button.new()
	pause_cin.text = "Pausar escena"
	pause_cin.pressed.connect(func():
		if _controller and _controller.get("presentation"):
			_controller.get("presentation").call("toggle_pause")
	)
	cquick.add_child(pause_cin)
	var skip_cin := Button.new()
	skip_cin.text = "Saltar escena"
	skip_cin.pressed.connect(func():
		if _controller and _controller.get("presentation"):
			_controller.get("presentation").call("skip_active")
	)
	cquick.add_child(skip_cin)
	var toggle_ui_btn := Button.new()
	toggle_ui_btn.text = "HUD Jugador [H]"
	toggle_ui_btn.pressed.connect(func():
		if _controller and _controller.get("ui_node"):
			_controller.get("ui_node").call("toggle_hud")
	)
	cquick.add_child(toggle_ui_btn)

	var adv_cin := _add_collapsible(s7, "adv_cinematics", "Avanzado: Lanzar secuencia cinematográfica")
	var cin_row := _hbox(adv_cin)
	cin_pick_opt = OptionButton.new()
	cin_pick_opt.custom_minimum_size = Vector2(320, 0)
	cin_pick_opt.clip_text = true
	for cid in TravelTypes.CINEMATICS:
		var cmeta: Dictionary = TravelTypes.CINEMATICS[cid] if typeof(TravelTypes.CINEMATICS) == TYPE_DICTIONARY else {}
		var cname := String(cmeta.get("title", cid))
		cin_pick_opt.add_item(cname)
		cin_pick_opt.set_item_metadata(cin_pick_opt.item_count - 1, cid)
	cin_row.add_child(cin_pick_opt)
	var fire_cin := Button.new()
	fire_cin.text = "Reproducir"
	fire_cin.pressed.connect(func():
		_send({"action": "trigger_cinematic", "value": String(cin_pick_opt.get_item_metadata(cin_pick_opt.selected))})
	)
	cin_row.add_child(fire_cin)

	# ==========================================================================
	# 8. GUARDADO
	# ==========================================================================
	var s8 := _add_section(v, "8. Guardado")
	var sv_row := _hbox(s8)
	var save_btn := Button.new()
	save_btn.text = "Guardar estado ahora"
	save_btn.pressed.connect(func():
		var res := _send_ret({"action": "save_state"})
		if save_status_lbl:
			save_status_lbl.text = "Estado guardado atómicamente." if bool(res.get("ok", false)) else "Error al guardar estado."
	)
	sv_row.add_child(save_btn)
	var load_btn := Button.new()
	load_btn.text = "Recargar guardado"
	load_btn.pressed.connect(func():
		var res := _send_ret({"action": "load_state"})
		if save_status_lbl:
			save_status_lbl.text = "Guardado restaurado." if bool(res.get("ok", false)) else "Sin archivo de guardado previo."
	)
	sv_row.add_child(load_btn)
	save_status_lbl = Label.new()
	save_status_lbl.text = "Guardado atómico disponible (sin afectar datos de mesa)."
	save_status_lbl.add_theme_font_size_override("font_size", 12)
	save_status_lbl.add_theme_color_override("font_color", Color("#9ec4cf"))
	s8.add_child(save_status_lbl)

func _add_section(parent: Control, title: String) -> VBoxContainer:
	section_headers.append(title)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_section_card())
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)
	var l := Label.new()
	l.text = title
	if _title_font:
		l.add_theme_font_override("font", _title_font)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color("#a9d2de"))
	vb.add_child(l)
	return vb

func _add_collapsible(parent: Control, drawer_id: String, label_txt: String) -> VBoxContainer:
	var btn := Button.new()
	btn.text = "▸ " + label_txt
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.flat = true
	btn.add_theme_color_override("font_color", Color("#c2b38f"))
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
	hb.custom_minimum_size = Vector2(452, 0)
	parent.add_child(hb)
	return hb

func _btn(parent: Control, label: String, cmd: Dictionary) -> Button:
	var b := Button.new()
	b.text = label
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

func update_from_snapshot(snap: Dictionary) -> void:
	var ev: Dictionary = snap.get("active_event", {})
	var enc_info: Dictionary = snap.get("encounter", {})
	if not ev.is_empty():
		var note := "DM SECRET [%s]: %s" % [String(enc_info.get("state", "active")), String(ev.get("dm_notes", ""))]
		if ev.has("ambush_stealth_total"):
			note += "\nSorpresa kobolds=%d | Sorprendidos: %s" % [
				int(ev.get("ambush_stealth_total", 0)),
				str(ev.get("surprised_actor_ids", [])),
			]
		if bool(enc_info.get("combat_pending", false)):
			note += "\n⏳ COMBATE SUSPENDIDO — elige resultado en 5. Encuentros o desde el sistema táctico."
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
