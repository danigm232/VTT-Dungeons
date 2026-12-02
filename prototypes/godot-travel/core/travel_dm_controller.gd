class_name TravelDMController
extends CanvasLayer
## Full Dungeon Master control panel for Dungeons Travel System 2D V2.
## Lives in its own CanvasLayer (never drawn into projector SubViewport world_2d).
## Controls time compression/pause/manual/skip/summarize/reverse, 5e pace & marching order,
## weather/clock/tide overrides, digital vs physical manual dice input, official/custom events,
## cinematics, camp detours, singleton rowboat location, and 8 Pecio narrative states.

var panel: PanelContainer
var scroll: ScrollContainer
var dm_notes_lbl: Label
var physical_die_spin: SpinBox
var pecio_state_opt: OptionButton
var pecio_entry_opt: OptionButton
var boat_loc_opt: OptionButton
var event_pick_opt: OptionButton
var cin_pick_opt: OptionButton

var _controller: Node = null

func _ready() -> void:
	layer = 25
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_panel()

func bind_controller(ctrl: Node) -> void:
	_controller = ctrl

func toggle_panel() -> void:
	visible = not visible

func _make_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.94)
	sb.border_color = Color(0.84, 0.66, 0.34, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	return sb

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(1070, 56)
	panel.custom_minimum_size = Vector2(510, 810)
	panel.add_theme_stylebox_override("panel", _make_style())
	add_child(panel)

	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(486, 788)
	panel.add_child(scroll)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(470, 0)
	scroll.add_child(v)

	var head := Label.new()
	head.text = "DIRECTOR DE JUEGO · VIAJES 2D (Tab)"
	head.add_theme_color_override("font_color", Color("#f7d89c"))
	v.add_child(head)

	dm_notes_lbl = Label.new()
	dm_notes_lbl.text = "Sin encuentro activo."
	dm_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	dm_notes_lbl.custom_minimum_size = Vector2(465, 0)
	dm_notes_lbl.add_theme_color_override("font_color", Color("#ffd090"))
	v.add_child(dm_notes_lbl)

	# 1. Playback & direction
	_add_sec_label(v, "Flujo, Ruta y Sentido")
	var rsel := _hbox(v)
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
	var row1 := _hbox(v)
	_btn(row1, "Pausa/Seguir", {"action": "toggle_pause"})
	_btn(row1, "Invertir Ida/Vuelta", {"action": "reverse"})
	_btn(row1, "Resumir tramo", {"action": "summarize_segment"})
	var row2 := _hbox(v)
	for sp in [0.5, 1.0, 2.0, 4.0]:
		_btn(row2, "%sx" % str(sp), {"action": "set_speed", "value": sp})
	_btn(row2, "+15 min", {"action": "advance_minutes", "value": 15.0})

	# 2. D&D 5e Pace, Order, Torches, Rests
	_add_sec_label(v, "Reglas D&D 5e 2014")
	var rp := _hbox(v)
	_btn(rp, "Lento", {"action": "set_pace", "value": "slow"})
	_btn(rp, "Normal", {"action": "set_pace", "value": "normal"})
	_btn(rp, "Rápido (-5 PP)", {"action": "set_pace", "value": "fast"})
	var r2 := _hbox(v)
	_btn(r2, "Antorcha On/Off", {"action": "toggle_torch"})
	_btn(r2, "Descanso 1h", {"action": "short_rest"})
	_btn(r2, "Largo 8h", {"action": "long_rest"})
	_btn(r2, "Ir a Campamento", {"action": "camp_detour"})

	var ord_row := _hbox(v)
	_btn(ord_row, "Rotar Vanguardia", {"action": "rotate_vanguard"})
	_btn(ord_row, "Completar Llegada", {"action": "complete_arrival"})

	# 3. Dice mode: Digital vs Physical Tabletop Manual
	_add_sec_label(v, "Dados (Mesa física vs Digital)")
	var drow := _hbox(v)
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

	# 4. Environment: Time, Weather, Tide
	_add_sec_label(v, "Reloj, Clima y Marea")
	var trow := _hbox(v)
	_btn(trow, "Amanecer", {"action": "set_hour", "value": 6.2})
	_btn(trow, "Día", {"action": "set_hour", "value": 13.0})
	_btn(trow, "Atardecer", {"action": "set_hour", "value": 19.0})
	_btn(trow, "Noche", {"action": "set_hour", "value": 22.5})

	var wrow := _hbox(v)
	for w in ["clear", "breeze", "mist", "rain", "storm"]:
		_btn(wrow, w.capitalize(), {"action": "set_weather", "value": w})

	var mrow := _hbox(v)
	for m in ["auto", "low", "rising", "high"]:
		_btn(mrow, "Marea:" + m, {"action": "set_tide", "value": m})

	var fxrow := _hbox(v)
	_btn(fxrow, "Efectos reducidos", {"action": "toggle_reduced_effects"})
	_btn(fxrow, "Relámpago", {"action": "trigger_lightning"})
	var micro_opt := OptionButton.new()
	for mid in ["micro_bird_flock", "micro_wind_gust", "micro_sea_creature", "micro_pebble_fall", "micro_shy_critter", "micro_mist_parting", "micro_rainbow"]:
		micro_opt.add_item(mid)
	fxrow.add_child(micro_opt)
	var fire_micro := Button.new()
	fire_micro.text = "Micro"
	fire_micro.pressed.connect(func():
		_send({"action": "trigger_micro_event", "value": micro_opt.get_item_text(micro_opt.selected)})
	)
	fxrow.add_child(fire_micro)

	# 5. Encounters & Cinematics
	_add_sec_label(v, "Encuentros Oficiales, Eventos y Cine")
	var erow := _hbox(v)
	_btn(erow, "Aguas Termales", {"action": "trigger_event", "value": "enc_hot_springs_stir"})
	_btn(erow, "Kobolds", {"action": "trigger_event", "value": "enc_renegade_kobolds"})
	_btn(erow, "Oso Lechuza", {"action": "trigger_event", "value": "enc_owlbear_skirmish"})

	_add_sec_label(v, "Resolución de Combate Táctico (Pendiente DM)")
	var crow := _hbox(v)
	_btn(crow, "Victoria", {"action": "resolve_combat", "value": "victory"})
	_btn(crow, "Derrota (Rescate p.13)", {"action": "resolve_combat", "value": "defeat"})
	_btn(crow, "Huida", {"action": "resolve_combat", "value": "flee"})
	_btn(crow, "Negociación", {"action": "resolve_combat", "value": "negotiated"})
	_btn(crow, "Rendición", {"action": "resolve_combat", "value": "surrender"})
	_btn(crow, "Inconcluso", {"action": "resolve_combat", "value": "inconclusive"})

	var ev_sel_row := _hbox(v)
	event_pick_opt = OptionButton.new()
	event_pick_opt.custom_minimum_size = Vector2(360, 0)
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

	var cin_row := _hbox(v)
	cin_pick_opt = OptionButton.new()
	for cid in TravelTypes.CINEMATICS:
		cin_pick_opt.add_item(cid)
	cin_row.add_child(cin_pick_opt)
	var fire_cin := Button.new()
	fire_cin.text = "Cine"
	fire_cin.pressed.connect(func():
		_send({"action": "trigger_cinematic", "value": cin_pick_opt.get_item_text(cin_pick_opt.selected)})
	)
	cin_row.add_child(fire_cin)

	# 6. Singleton Rowboat & 8 Pecio states
	_add_sec_label(v, "Bote Único y Estados Rosa de los Vientos")
	var brow := _hbox(v)
	boat_loc_opt = OptionButton.new()
	for loc in ["retiro_pier", "pleamar_b1", "pecio_south", "hot_springs", "in_transit"]:
		boat_loc_opt.add_item(loc)
	brow.add_child(boat_loc_opt)
	var set_boat := Button.new()
	set_boat.text = "Mover bote"
	set_boat.pressed.connect(func():
		_send({"action": "set_rowboat_location", "value": boat_loc_opt.get_item_text(boat_loc_opt.selected)})
	)
	brow.add_child(set_boat)

	var prow := _hbox(v)
	pecio_state_opt = OptionButton.new()
	pecio_state_opt.custom_minimum_size = Vector2(315, 0)
	pecio_state_opt.clip_text = true
	for ps in TravelTypes.PECIO_NARRATIVE_STATES:
		pecio_state_opt.add_item(ps)
	prow.add_child(pecio_state_opt)
	var set_pecio := Button.new()
	set_pecio.text = "Estado Pecio"
	set_pecio.pressed.connect(func():
		_send({"action": "set_pecio_state", "value": pecio_state_opt.get_item_text(pecio_state_opt.selected)})
	)
	prow.add_child(set_pecio)

	var erow_p := _hbox(v)
	pecio_entry_opt = OptionButton.new()
	pecio_entry_opt.add_item("c1_shrouds")
	pecio_entry_opt.add_item("c9_hull_breach")
	erow_p.add_child(pecio_entry_opt)
	var set_ep := Button.new()
	set_ep.text = "Entrada Pecio"
	set_ep.pressed.connect(func():
		_send({"action": "set_pecio_entry", "value": pecio_entry_opt.get_item_text(pecio_entry_opt.selected)})
	)
	erow_p.add_child(set_ep)

func _add_sec_label(parent: Control, txt: String) -> void:
	var l := Label.new()
	l.text = "— %s —" % txt
	l.add_theme_color_override("font_color", Color("#9ec4cf"))
	parent.add_child(l)

func _hbox(parent: Control) -> Control:
	var hb := HFlowContainer.new()
	hb.add_theme_constant_override("h_separation", 4)
	hb.add_theme_constant_override("v_separation", 4)
	hb.custom_minimum_size = Vector2(465, 0)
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
			note += "\n⏳ COMBATE SUSPENDIDO — elige resultado arriba o desde sistema táctico."
		dm_notes_lbl.text = note
	else:
		dm_notes_lbl.text = "Bote actual: %s | Pecio: %s (%s) | Entrada: %s" % [
			String(snap.get("world_state", {}).get("rowboat_state", {}).get("location_id", "")),
			String(snap.get("world_state", {}).get("pecio_state", {}).get("narrative_state", "")),
			String(snap.get("world_state", {}).get("pecio_state", {}).get("harpy_state", "")),
			String(snap.get("world_state", {}).get("pecio_state", {}).get("entry_choice", "")),
		]
