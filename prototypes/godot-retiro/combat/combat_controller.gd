extends Node
const Rules = preload("res://combat/combat_rules.gd")
const Catalogue = preload("res://combat/combat_catalogue.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")
const Targeting = preload("res://combat/action_targeting.gd")
var ui: Node
var rules = Rules.new()
var armed: Dictionary={}
var target_id := ""
var trigger := ""
var wheel_open := false
var category := ""
var page := 0
var scroll_offset := 0
var _wheel_rot_dir := 0
var _wheel_radius := 324.0
var _wheel_slots := 5
var _wheel_items_count := 0
var _wheel_last_items: Array = []
var _wheel_exiting_item: Dictionary = {}

class WheelCurvedLabel extends Control:
	var text := ""
	var center_angle := -PI * 0.5
	var arc_radius := 33.5
	var wheel_style := "filigree"
	var is_selected := false
	var is_disabled := false
	var max_half_angle := 0.74
	var _font: Font

	func _ready() -> void:
		custom_minimum_size = Vector2(108, 108)
		size = Vector2(108, 108)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = VttUiTheme.get_body_font(true)

	func _draw() -> void:
		if text.is_empty():
			return
		var font := _font if _font else ThemeDB.fallback_font
		var c := size * 0.5
		var font_size := 11
		var chars := text.split("")
		if chars.is_empty():
			return
		var widths: Array[float] = []
		var total_px := 0.0
		for i in range(chars.size()):
			var w := font.get_string_size(chars[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			w = maxf(3.6, w + 0.8)
			widths.append(w)
			total_px += w
		var raw_span := total_px / arc_radius
		var half_span := minf(raw_span * 0.5, max_half_angle)
		var compress := (half_span * 2.0) / maxf(0.01, raw_span)
		var bottom_mode := sin(center_angle) > 0.30
		var eff_center := clampf(center_angle, PI + 0.14 + half_span, TAU - 0.14 - half_span) if not bottom_mode else clampf(center_angle, 0.14 + half_span, PI - 0.14 - half_span)
		var a_start := eff_center - half_span
		var a_end := eff_center + half_span

		var bg_col := Color(0.03, 0.07, 0.09, 0.88)
		var rim_col := Color(0.84, 0.68, 0.36, 0.62 if not is_selected else 0.90)
		var txt_col := VttUiTheme.COL_GOLD_BRIGHT if is_selected else VttUiTheme.COL_HEADING
		var out_col := Color(0.01, 0.03, 0.04, 0.96)
		var out_px := 2
		match wheel_style:
			"vellum":
				bg_col = Color(0.85, 0.76, 0.56, 0.94)
				rim_col = Color("6b4922")
				txt_col = Color("2a1a0c") if not is_selected else Color("7c2d08")
				out_col = Color(0.96, 0.92, 0.80, 0.72)
				out_px = 1
			"minimal":
				bg_col = Color(0.03, 0.07, 0.09, 0.70)
				rim_col = Color("8ee8ff", 0.55)
				txt_col = Color("dff9ff")
			"compass":
				bg_col = Color(0.04, 0.13, 0.15, 0.92)
				rim_col = Color("c98653", 0.76)
				txt_col = Color("a7f3f5") if is_selected else Color("eedbb2")
			"bg3":
				bg_col = Color(0.09, 0.07, 0.06, 0.94)
				rim_col = Color("e0b354", 0.78)
		if is_disabled:
			txt_col.a *= 0.74
			rim_col.a *= 0.62

		draw_arc(c, arc_radius + 1.4, a_start - 0.12, a_end + 0.12, 24, bg_col, 13.0, true)
		draw_arc(c, arc_radius + 7.8, a_start - 0.10, a_end + 0.10, 24, rim_col, 1.0, true)
		draw_arc(c, arc_radius - 5.0, a_start - 0.08, a_end + 0.08, 24, Color(rim_col.r, rim_col.g, rim_col.b, rim_col.a * 0.45), 0.8, true)

		var asc := font.get_ascent(font_size)
		var cursor_a := eff_center - half_span if not bottom_mode else eff_center + half_span
		for i in range(chars.size()):
			var d_ang := (widths[i] / arc_radius) * compress
			var char_a := (cursor_a + d_ang * 0.5) if not bottom_mode else (cursor_a - d_ang * 0.5)
			cursor_a = (cursor_a + d_ang) if not bottom_mode else (cursor_a - d_ang)
			var pos := c + Vector2(cos(char_a), sin(char_a)) * arc_radius
			var rot := (char_a + PI * 0.5) if not bottom_mode else (char_a - PI * 0.5)
			var baseline_y := 2.6 if not bottom_mode else asc * 0.65
			draw_set_transform(pos, rot, Vector2.ONE)
			var glyph_w := widths[i] * compress
			draw_string_outline(font, Vector2(-glyph_w * 0.5, baseline_y), chars[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, out_px, out_col)
			draw_string(font, Vector2(-glyph_w * 0.5, baseline_y), chars[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, txt_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class ActionMedallionBtn extends Button:
	var wheel_style := "filigree"
	var cat_id := "weapons"
	var is_selected := false
	var icon_tex: Texture2D
	var _icon_rect: TextureRect
	var _hovered := false

	func _ready() -> void:
		custom_minimum_size = Vector2(54, 54)
		size = Vector2(54, 54)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, empty)
		_icon_rect = TextureRect.new()
		_icon_rect.texture = icon_tex
		_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon_rect.position = Vector2(13, 13)
		_icon_rect.size = Vector2(28, 28)
		_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_apply_icon_tint()
		add_child(_icon_rect)
		mouse_entered.connect(func(): _hovered = true; queue_redraw())
		mouse_exited.connect(func(): _hovered = false; queue_redraw())
		focus_entered.connect(func(): _hovered = true; queue_redraw())
		focus_exited.connect(func(): _hovered = false; queue_redraw())

	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size * 0.5) <= 27.0

	func _apply_icon_tint() -> void:
		if not is_instance_valid(_icon_rect):
			return
		if wheel_style == "vellum":
			_icon_rect.modulate = Color(0.22, 0.13, 0.06, 0.62 if disabled else 1.0)
		elif wheel_style == "minimal":
			_icon_rect.modulate = Color(0.86, 0.96, 1.0, 0.56 if disabled else 1.0)
		else:
			_icon_rect.modulate = Color(1, 1, 1, 0.55 if disabled else 1.0)

	func _bg_and_rim() -> Array:
		var accent := Color("d6ad5c")
		var bg := Color(0.04, 0.09, 0.11, 0.90)
		var ring2 := Color(0.95, 0.85, 0.56, 0.44)
		match wheel_style:
			"bg3":
				bg = Color(0.11, 0.09, 0.07, 0.94)
				accent = Color("d96b52") if cat_id == "weapons" else (Color("6ab6e8") if cat_id in ["spells", "cantrips"] else (Color("70c994") if cat_id == "explore" else Color("e0b354")))
				ring2 = Color(accent.r, accent.g, accent.b, 0.38)
			"minimal":
				bg = Color(0.03, 0.07, 0.09, 0.78 if (_hovered or is_selected) else 0.60)
				accent = Color("8ee8ff") if (_hovered or is_selected) else Color(0.72, 0.85, 0.84, 0.65)
				ring2 = Color(accent.r, accent.g, accent.b, 0.25)
			"vellum":
				bg = Color("ceb27e") if not disabled else Color("9e8860")
				accent = Color("5c3f1c")
				ring2 = Color(1.0, 0.96, 0.86, 0.55)
			"compass":
				bg = Color(0.04, 0.14, 0.16, 0.92)
				accent = Color("c98653")
				ring2 = Color(0.40, 0.76, 0.78, 0.55)
		if is_selected:
			accent = Color("ffe6a1") if wheel_style != "vellum" else Color("8a3e10")
			if wheel_style != "vellum" and wheel_style != "minimal":
				bg = Color(0.24, 0.18, 0.08, 0.96)
		elif disabled:
			accent = Color(accent.r, accent.g, accent.b, 0.48)
		elif _hovered:
			accent = accent.lightened(0.22)
		return [bg, accent, ring2]

	func _draw() -> void:
		_apply_icon_tint()
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		var cols := _bg_and_rim()
		var bg: Color = cols[0]
		var rim: Color = cols[1]
		var ring2: Color = cols[2]
		draw_circle(c + Vector2(0, 2.5), r + 1.5, Color(0, 0, 0, 0.45))
		if is_selected or (_hovered and not disabled):
			draw_arc(c, r + 3.0, 0.0, TAU, 36, Color(rim.r, rim.g, rim.b, 0.42), 3.0, true)
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 40, rim, 2.2 if wheel_style != "minimal" else 1.5, true)
		if wheel_style == "filigree":
			draw_arc(c, r - 3.0, 0.0, TAU, 36, ring2, 0.9, true)
			if not disabled:
				for k in range(8):
					var a := float(k) / 8.0 * TAU
					draw_circle(c + Vector2(cos(a), sin(a)) * r, 1.5 if k % 2 == 0 else 1.0, Color("fff0ba", 0.85 if k % 2 == 0 else 0.55))
		elif wheel_style == "vellum":
			draw_arc(c, r - 3.0, 0.0, TAU, 36, ring2, 1.1, true)
		elif wheel_style == "compass" and not disabled:
			for k in range(4):
				var a := float(k) * PI * 0.5
				var pdir := Vector2(cos(a), sin(a))
				draw_line(c + pdir * (r - 2.0), c + pdir * (r + 3.0), ring2, 1.5, true)

class WheelArcArrowBtn extends Button:
	var wheel_style := "filigree"
	var tangent_angle := 0.0
	var _hovered := false

	func _ready() -> void:
		custom_minimum_size = Vector2(30, 30)
		size = Vector2(30, 30)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, empty)
		mouse_entered.connect(func(): _hovered = true; queue_redraw())
		mouse_exited.connect(func(): _hovered = false; queue_redraw())

	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size * 0.5) <= 15.0

	func _draw() -> void:
		var c := size * 0.5
		var r := 13.0
		var bg := Color(0.04, 0.09, 0.11, 0.88)
		var rim := Color("d6ad5c")
		var fg := Color("f6e4b4")
		match wheel_style:
			"minimal":
				bg = Color(0.03, 0.07, 0.09, 0.72 if _hovered else 0.55)
				rim = Color("8ee8ff") if _hovered else Color(0.72, 0.85, 0.84, 0.65)
				fg = Color("dcf8ff")
			"vellum":
				bg = Color("cdb17c")
				rim = Color("5c3f1c")
				fg = Color("2a1a0c")
			"compass":
				bg = Color(0.04, 0.14, 0.16, 0.90)
				rim = Color("c98653")
				fg = Color("8be6e8")
			"bg3":
				bg = Color(0.11, 0.09, 0.07, 0.94)
				rim = Color("e0b354")
		if _hovered:
			rim = rim.lightened(0.22)
		draw_circle(c + Vector2(0, 1.5), r + 1.0, Color(0, 0, 0, 0.4))
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 28, rim, 1.6, true)
		var fwd := Vector2(cos(tangent_angle), sin(tangent_angle))
		var side := Vector2(-fwd.y, fwd.x)
		var tip := c + fwd * 4.2
		var p1 := c - fwd * 3.2 + side * 4.5
		var p2 := c - fwd * 3.2 - side * 4.5
		draw_polyline(PackedVector2Array([p1, tip, p2]), fg, 2.1, true)

class WheelBackBtn extends Button:
	var wheel_style := "filigree"
	var label_text := "← Categorías"
	var _hovered := false
	var _font: Font
	var _sb := StyleBoxFlat.new()

	func _ready() -> void:
		custom_minimum_size = Vector2(114, 28)
		size = Vector2(114, 28)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_font = VttUiTheme.get_body_font(true)
		_sb.set_corner_radius_all(14)
		_sb.shadow_color = Color(0, 0, 0, 0.45)
		_sb.shadow_size = 4
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, empty)
		mouse_entered.connect(func(): _hovered = true; queue_redraw())
		mouse_exited.connect(func(): _hovered = false; queue_redraw())
		focus_entered.connect(func(): _hovered = true; queue_redraw())
		focus_exited.connect(func(): _hovered = false; queue_redraw())

	func _draw() -> void:
		var bg := Color(0.04, 0.09, 0.11, 0.94)
		var rim := Color("d6ad5c")
		var fg := Color("f6e4b4")
		match wheel_style:
			"minimal":
				bg = Color(0.03, 0.07, 0.09, 0.80 if _hovered else 0.64)
				rim = Color("8ee8ff") if _hovered else Color(0.72, 0.85, 0.84, 0.72)
				fg = Color("dcf8ff")
			"vellum":
				bg = Color("d4ba88")
				rim = Color("5c3f1c")
				fg = Color("2a1a0c")
			"compass":
				bg = Color(0.04, 0.14, 0.16, 0.94)
				rim = Color("c98653")
				fg = Color("9af2f4")
			"bg3":
				bg = Color(0.11, 0.09, 0.07, 0.95)
				rim = Color("e0b354")
		if _hovered:
			rim = rim.lightened(0.24)
			bg = bg.lightened(0.08)
		var rect := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		_sb.bg_color = bg
		_sb.border_color = rim
		_sb.set_border_width_all(1 if wheel_style == "minimal" else 2)
		draw_style_box(_sb, rect)
		var font := _font if _font else ThemeDB.fallback_font
		var fsize := 11
		var tsz := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var ty := (size.y + font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5 - 1.0
		draw_string(font, Vector2((size.x - tsz.x) * 0.5, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fg)

static func _short_wheel_caption(raw: String) -> String:
	var base := raw.split("·")[0].strip_edges()
	var short_map := {
		"Hablar / Interactuar": "Hablar",
		"Forzar cerradura": "Cerradura",
		"Desarmar trampa": "Desarmar",
		"Recuperación arcana": "Rec. arcana",
		"Manos ardientes": "Manos ard.",
		"Detectar magia": "Det. magia",
		"Misil mágico": "Misil mág.",
		"Rayo de escarcha": "Rayo hielo",
		"Palabra de curación": "Curación",
		"Escudo de fe": "Escudo fe",
		"Preservar vida": "Preservar",
		"Llama sagrada": "Llama sag.",
		"Lanzar hacha de mano": "Lanzar hacha",
		"Hacha de mano": "Hacha mano",
		"Espada corta": "Espada",
		"Terminar turno": "Fin turno",
		"Terminar concentración": "Fin conc.",
		"Descanso corto": "Descanso",
		"Beber poción": "Poción",
		"Apuntar con calma": "Apuntar",
		"Empujar / Derribar": "Empujar",
		"Usar objeto": "Usar obj.",
	}
	if short_map.has(base):
		return str(short_map[base])
	if base.length() > 12:
		return base.substr(0, 11) + "."
	return base
var layer: Control
var timeline: BoxContainer
var wheel: Control
var prompt: PanelContainer
var dialog: PanelContainer
var hint: Label
var budget: Label
var action_tray: VBoxContainer
var preview_point:=Vector3.ZERO
var preview_valid:=false
var _aim_in_air:=false
var preview_target: String=""
var _wheel_origin:=Vector2.INF
var _last_touch_msec: int=-1000
var target_menu: OptionButton
var amount: SpinBox
var input_owner := ""
var initiative_position := "top"
var visuals: Node3D
var clock_accum := 0.0
var positions: Dictionary={}
var portraits: Dictionary={}
var _opening: Dictionary={}
var _dm_history: Array[String]=[]
var _refreshing := false
var _acting_override := ""
var _movement_waivers: Dictionary={}
var action_options: Dictionary={}
var _layout_viewport:=Vector2.ZERO
var _continuation_key: String=""

func setup(owner_ui: Node) -> void:
	ui=owner_ui
	rules.sight_check=_map_sight
	name="CombatController"
	preload("res://sprites/npc_encounter_variants.gd").install(ui)
	if ui.tokens_by_node.has("ZombieToken") and not ui.enemies.any(func(enemy): return enemy.id=="zombie"):
		var zombie: Dictionary=preload("res://scripts/vtt_campaign_data.gd").create_default_enemies(false)[1].duplicate(true)
		zombie.zone=ui.get_current_zone_display(); ui.enemies.append(zombie)
	for source in ui.actors:
		var a: Dictionary=source.duplicate(true); a.kind="player"
		a["saves"]={"dex":5,"int":3} if a.id=="maria" else {"wis":5,"cha":3} if a.id=="mia" else {"int":5,"wis":3}
		a["ammunition"]={"arrow":20,"dagger":2} if a.id=="maria" else {}
		var p:=Catalogue.profile(str(a.id))
		if a.id in ["mia","mike"]: p["resources"]={"spell-slot-1":{"label":"Espacios nivel 1","current":2,"max":2}}
		rules.register(a,Catalogue.actions(str(a.id)),p)
	for source in ui.enemies:
		var a: Dictionary=source.duplicate(true); a.kind="enemy"
		var npc: Node3D = ui.tokens_by_node.get(a.get("node_name",""))
		if is_instance_valid(npc) and npc.name == &"NPC_B1_SporeOctopus":
			_ensure_pleamar_npc_registered(npc)
			continue
		rules.register(a,Catalogue.actions(str(a.id)),Catalogue.profile(str(a.id)))
	for id in rules.actors:
		var body:=token(id)
		if body: body.set_meta("combat_id",id); body.set_meta("combat_controller",self)
	var appearance=preload("res://characters/character_service.gd").new(); add_child(appearance); appearance.setup(self)
	_build()
	visuals=preload("res://combat/combat_visuals.gd").new(); visuals.controller=self; ui.main_ctrl.add_child(visuals)
	var overlay:=preload("res://combat/combat_overlay.gd").new(); overlay.controller=self; layer.add_child(overlay); layer.move_child(overlay,0)
	rules.changed.connect(refresh)
	rules.round_elapsed.connect(_round_elapsed)
	rules.resolved.connect(_resolved)
	if rules.has_signal("turn_ending"):
		rules.turn_ending.connect(func(id: String):
			var body := token(id)
			if is_instance_valid(body) and body.has_method("_update_aquatic_breath"):
				body._update_aquatic_breath(6.0, true)
		)
	ui.role_changed.connect(func(_role):
		dialog.hide()
		_clear(dialog)
		armed.clear()
		action_options.clear()
		preview_target=""
		preview_valid=false
		_continuation_key=""
		refresh()
	)
	var button: Button=ui.player_hud.action_toggle_btn
	for container in [button.get_parent().get_parent(),ui.player_hud.toast_panel.get_parent()]: container.minimum_size_changed.connect(func(): _layout.call_deferred())
	for connection in button.pressed.get_connections(): button.pressed.disconnect(connection.callable)
	button.pressed.connect(func(): wheel_open=not wheel_open; refresh())
	_sync_positions(); refresh()

func _map_sight(source_id: String, victim_id: String, previous: Vector3=Vector3.INF) -> Dictionary:
	if not is_instance_valid(ui) or not is_instance_valid(ui.main_ctrl): return {}
	var cave: Node3D=ui.main_ctrl.get_node_or_null("PleamarNpcsBuilder")
	if not cave or not cave.has_method("combat_sight"): return {}
	var source:=token(source_id)
	var victim:=token(victim_id)
	if not is_instance_valid(source) or not is_instance_valid(victim): return {}
	var point:=previous if previous.is_finite() else victim.global_position
	return cave.call("combat_sight",cave.to_local(source.global_position),cave.to_local(point))

func token(id: String) -> Node3D:
	var a: Dictionary=rules.actors.get(id,{})
	return ui.tokens_by_node.get(a.get("node_name",""),null) if ui else null

func acting_id() -> String:
	if ui.current_role=="dm" and not rules.sequence.is_empty(): return str(rules.sequence.actor)
	if ui.current_role=="dm" and rules.active and not rules.current_id().is_empty(): return rules.current_id()
	if ui.current_role=="dm" and not _acting_override.is_empty(): return _acting_override
	return str(ui.selected_actor_id)

func legacy_action(label: String) -> void:
	_acting_override=""
	for action in rules.actors.get(acting_id(),{}).get("actions",[]):
		if str(action.get("label","")).split("·")[0].strip_edges().to_lower()==label.to_lower(): choose_action(str(action.id)); return
	wheel_open=true; category="spells" if label.to_lower() in ["conjurar","magia"] else "weapons"; page=0; refresh()

func enemy_action(id: String) -> void:
	if ui.current_role!="dm" or not rules.actors.has(id): return
	if rules.active and rules.current_id()!=id: ui.notify_mesa("Espera al turno de esa criatura o declara su reacción."); return
	_acting_override=id; wheel_open=true; category="weapons"; page=0; refresh()

func _build() -> void:
	layer=Control.new(); layer.name="NativeCombatUi"; layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.ui_root.add_child(layer)
	timeline=preload("res://combat/combat_turn_line.gd").new(); timeline.name="CombatTurnLine"; timeline.mouse_filter=Control.MOUSE_FILTER_IGNORE; timeline.add_theme_constant_override("separation",18)
	layer.add_child(timeline)
	hint=ThemeKit.make_label("",13,ThemeKit.COL_HEADING); hint.set_anchors_preset(Control.PRESET_CENTER_TOP); hint.position=Vector2(-290,180); hint.custom_minimum_size=Vector2(580,0); hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; hint.mouse_filter=Control.MOUSE_FILTER_IGNORE; layer.add_child(hint)
	budget=ThemeKit.make_label("",13,ThemeKit.COL_HEADING); budget.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); budget.position=Vector2(-300,-54); budget.custom_minimum_size=Vector2(600,0); budget.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; budget.mouse_filter=Control.MOUSE_FILTER_IGNORE; layer.add_child(budget)
	wheel=Control.new(); wheel.name="CombatActionWheel"; wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); wheel.mouse_filter=Control.MOUSE_FILTER_IGNORE; layer.add_child(wheel)
	action_tray=VBoxContainer.new(); action_tray.name="InlineActionControls"; action_tray.mouse_filter=Control.MOUSE_FILTER_IGNORE; action_tray.add_theme_constant_override("separation",5); layer.add_child(action_tray)
	prompt=ThemeKit.make_window_panel(ThemeKit.COL_GOLD,12); prompt.name="PhysicalDicePrompt"; prompt.set_anchors_preset(Control.PRESET_CENTER); prompt.position=Vector2(-260,-120); prompt.custom_minimum_size=Vector2(520,0); layer.add_child(prompt)
	dialog=ThemeKit.make_window_panel(ThemeKit.COL_GOLD,12); dialog.name="CombatRosterDialog"; dialog.set_anchors_preset(Control.PRESET_CENTER); dialog.position=Vector2(-260,-210); dialog.custom_minimum_size=Vector2(520,0); dialog.hide(); layer.add_child(dialog)
	var settings:=OptionButton.new(); settings.name="InitiativePositionSetting"; settings.add_item("Turnos: arriba",0); settings.add_item("Turnos: derecha",1); settings.add_item("Turnos: izquierda",2)
	settings.position=Vector2(10,160); layer.add_child(settings)
	var preferences:=ConfigFile.new()
	if preferences.load("user://combat-ui.cfg")==OK: initiative_position=str(preferences.get_value("ui","turn_line","top"))
	if initiative_position not in ["top","right","left"]: initiative_position="top"
	settings.select(["top","right","left"].find(initiative_position))
	settings.item_selected.connect(func(index):
		initiative_position=["top","right","left"][index]
		preferences.set_value("ui","turn_line",initiative_position); preferences.save("user://combat-ui.cfg"); refresh()
	)
	settings.visible=false; settings.set_meta("combat_setting",true)
	var dm_tools:=HFlowContainer.new(); dm_tools.name="CombatDmTools"; dm_tools.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); dm_tools.position=Vector2(220,-88); dm_tools.size=Vector2(620,80); layer.add_child(dm_tools)
	_button(dm_tools,"Añadir Silverfarben",func(): add_silverfarben())
	_button(dm_tools,"Añadir Anteros",func(): add_anteros())
	_button(dm_tools,"Concentración",func(): concentration_menu())
	_button(dm_tools,"Reacción",func(): reaction_menu())
	_button(dm_tools,"Registro",_show_dm_history)
	_button(dm_tools,"Conocimiento",func(): knowledge_menu())
	_button(dm_tools,"Ficha combate",func(): edit_combatant())
	_button(dm_tools,"Guardar mesa local",func(): save_local())
	_button(dm_tools,"Cargar mesa local",func(): restore_local())
	dm_tools.set_meta("dm_only",true)

func _button(parent: Node,label: String,action: Callable) -> Button:
	var button:=Button.new(); button.text=label; ThemeKit.style_button(button,"secondary",8,9,6); button.pressed.connect(action); parent.add_child(button); return button

func _clear(node: Node) -> void:
	for child in node.get_children(): node.remove_child(child); child.queue_free()

func refresh() -> void:
	if ui==null or layer==null or _refreshing: return
	_refreshing=true
	_sync_ui_state()
	var projector: bool=ui.current_role=="projector"
	_offer_opening()
	for child in layer.get_children():
		if child.get_meta("dm_only",false): child.visible=ui.current_role=="dm"
		if child.get_meta("combat_setting",false): child.visible=false
	ui.player_hud.combat_strip.hide(); ui.player_hud.combat_notice_panel.hide()
	ui.player_hud.exploration_menu.hide()
	ui.player_hud.scene_notice_panel.visible=not rules.active and ui.show_scene_notice
	ui.player_hud.end_turn_btn.visible=rules.active
	if not rules.active: ui.player_hud.status_chip.text="Exploración"
	elif rules.initiative_pending: ui.player_hud.status_chip.text="Iniciativa pendiente"
	var selected: Dictionary=rules.actors.get(str(ui.selected_actor_id),{})
	if not selected.is_empty():
		ui.player_hud.hp_btn.text="♥ PG %d/%d" % [selected.hp,selected.hp_max]
		if selected.dead: ui.player_hud.status_chip.text="Muerto"
		elif selected.defeated: ui.player_hud.status_chip.text="Estable" if selected.stable else "Inconsciente"
		elif rules.active and not rules.initiative_pending: ui.player_hud.status_chip.text="¡Tu turno!" if rules.current_id()==str(ui.selected_actor_id) else "En combate"
	if rules.sequence.is_empty(): _continuation_key=""
	elif rules.pending.is_empty() and str(rules.sequence.actor)==acting_id():
		var key: String=str(rules.sequence.actor)+":"+str(rules.sequence.action)+":"+str(rules.sequence.remaining)
		if key!=_continuation_key:
			_continuation_key=key; armed=rules.action_for(acting_id(),str(rules.sequence.action)).duplicate(true); wheel_open=false
	timeline.visible=rules.active; prompt.visible=false
	_refresh_timeline()
	budget.visible=rules.active and not projector
	budget.text=_turn_budget()
	if not rules.active: _movement_waivers.clear()
	if rules.initiative_pending:
		hint.text="Esperando iniciativas físicas · sin tiradas automáticas"
		if not projector: _initiative_prompt()
	elif not rules.pending.is_empty():
		hint.text=""
		if not projector and rules.pending.get("kind","") not in ["guided","basic","withdraw","prop"]: _roll_prompt()
	else:
		hint.text=""
		if not projector and not rules.active and not _opening.is_empty(): _opening_prompt()
	_refresh_action_tray()
	_refresh_wheel()
	for panel in [prompt,dialog]:
		for label in panel.find_children("*","Label",true,false):
			label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x=minf(110 if label.get_parent() is HBoxContainer else 460,layer.size.x-64)
		panel.custom_minimum_size.x=minf(520,layer.size.x-32)
		panel.position.x=-panel.custom_minimum_size.x*.5
	if dialog.visible or ui.current_role=="player" and ui.player_hud.modal_backdrop.visible: prompt.hide(); wheel.hide(); action_tray.hide()
	_layout.call_deferred()
	ui.player_hud.end_turn_btn.disabled=rules.initiative_pending or not rules.pending.is_empty() or rules.current_id()!=str(ui.selected_actor_id)
	_refreshing=false

func _layout() -> void:
	if layer==null: return
	var viewport:=layer.get_viewport_rect().size
	_layout_viewport=viewport
	var margin:=57.0
	var min_line:=timeline.get_combined_minimum_size()
	timeline.set_anchors_preset(Control.PRESET_TOP_LEFT)
	timeline.position=Vector2((viewport.x-min_line.x)*.5,margin) if initiative_position=="top" else Vector2(viewport.x-margin-min_line.x if initiative_position=="right" else margin,maxf(margin,(viewport.y-min_line.y)*.5))
	for panel in [prompt,dialog]:
		panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		panel.size=panel.get_combined_minimum_size()
		panel.position=Vector2(maxf(16,(viewport.x-panel.size.x)*.5),maxf(150,(viewport.y-panel.size.y)*.5))
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT); hint.position=Vector2((viewport.x-580)*.5,185)
	var notices: Control=ui.player_hud.toast_panel.get_parent()
	notices.set_anchors_preset(Control.PRESET_TOP_LEFT); notices.size=notices.get_combined_minimum_size()
	notices.position=Vector2((viewport.x-notices.size.x)*.5,140 if rules.active else 60)
	budget.set_anchors_preset(Control.PRESET_TOP_LEFT); budget.position=Vector2((viewport.x-600)*.5,viewport.y-56)
	action_tray.position=Vector2(maxf(16,(viewport.x-560)*.5),viewport.y-170); action_tray.size=Vector2(minf(560,viewport.x-32),0)
	var tools:=layer.get_node_or_null("CombatDmTools")
	if tools:
		tools.set_anchors_preset(Control.PRESET_TOP_LEFT)
		tools.position=Vector2(maxf(12,(viewport.x-tools.size.x)*.5),viewport.y-(262 if action_tray.visible else 145))
	# Containers own their children's coordinates. Position the whole dock;
	# placing a child at viewport coordinates would move it off screen.
	var actions: Control=ui.player_hud.action_toggle_btn.get_parent().get_parent()
	actions.set_anchors_preset(Control.PRESET_TOP_LEFT); actions.size=actions.get_combined_minimum_size()
	actions.position=Vector2(maxf(16,viewport.x-actions.size.x-22),viewport.y-actions.size.y-22)
	if ui.preferences: ui.preferences._layout_key=""; ui.preferences._layout_controls()

func _sync_ui_state() -> void:
	ui.combat_active=rules.active; ui.combat_round=rules.round_number; ui.combat_turn_idx=rules.turn_index
	ui.combat_order.clear()
	for id in rules.order:
		var a: Dictionary=rules.actors[id]
		ui.combat_order.append({"id":id,"name":a.name,"kind":a.kind,"init":int(a.init) if a.init!=null else 0,"color":a.get("color",Color.WHITE)})
	for list in [ui.actors,ui.enemies]:
		for actor in list:
			if rules.actors.has(actor.id): actor.hp=rules.actors[actor.id].hp

func _portrait(id: String) -> Texture2D:
	if portraits.has(id): return portraits[id]
	var body:=token(id)
	if body==null or body.get("sprite")==null or body.sprite.texture==null: return Catalogue.icon("actions")
	var texture: Texture2D=body.sprite.texture
	var atlas:=AtlasTexture.new(); atlas.atlas=texture; atlas.region=Rect2(0,0,texture.get_width(),texture.get_height()*.52); portraits[id]=atlas; return atlas

func _refresh_timeline() -> void:
	_clear(timeline)
	var vertical: bool=initiative_position!="top"
	timeline.vertical=vertical
	for entry in rules.timeline():
		var actor: Dictionary=rules.actors[entry.id]
		var box:=VBoxContainer.new(); timeline.add_child(box)
		var portrait:=TextureRect.new(); portrait.texture=_portrait(str(entry.id)); portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; portrait.custom_minimum_size=Vector2(54,54) if entry.offset==0 else Vector2(42,42)
		box.add_child(portrait)
		portrait.modulate=Color(1,1,1,.45) if entry.offset>3 else Color.WHITE
		var caption: String=("Por tirar" if entry.init==null else "Inic. %d" % int(entry.init)) if rules.initiative_pending else "Ahora" if entry.offset==0 else "+%d · R%d" % [entry.offset,entry.round]
		box.add_child(ThemeKit.make_label(caption,11,ThemeKit.COL_HEADING))
		portrait.tooltip_text=_knowledge(str(entry.id)); portrait.mouse_filter=Control.MOUSE_FILTER_STOP
		portrait.gui_input.connect(func(event):
			if event is InputEventScreenTouch:
				portrait.set_meta("pressed",event.pressed)
				if event.pressed:
					get_tree().create_timer(.55).timeout.connect(func():
						if is_instance_valid(portrait) and portrait.get_meta("pressed",false): _show_knowledge(str(entry.id))
					)
		)

func _knowledge(id: String) -> String:
	var actor: Dictionary=rules.actors[id]
	if _is_known(id): return "%s\nPG %d/%d · CA %d · Vel. %.1f m\n%s" % [actor.name,actor.hp,actor.hp_max,actor.ac,actor.speed,", ".join(actor.conditions)]
	return str(actor.name)+"\nInformación no investigada"

func _is_known(id: String) -> bool:
	var actor: Dictionary=rules.actors.get(id,{})
	return actor.get("kind","")=="player" or ui.current_role=="dm" or actor.get("known",false) or ui.current_role=="player" and str(ui.selected_actor_id) in actor.get("known_by",[])

func _show_knowledge(id: String) -> void:
	if not rules.pending.is_empty() or rules.initiative_pending: return
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label(_knowledge(id),15,ThemeKit.COL_HEADING))
	_button(list,"Cerrar",func(): dialog.hide()); dialog.show(); refresh()

func knowledge_menu(viewer: String="") -> void:
	if ui.current_role!="dm": return
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Información investigada · decide el DM según la ficción",15,ThemeKit.COL_HEADING))
	var viewers: Array[String]=[""]; var choice:=OptionButton.new(); choice.add_item("Conocimiento compartido con todo el grupo"); list.add_child(choice)
	for actor in ui.actors: viewers.append(str(actor.id)); choice.add_item(str(actor.name))
	choice.select(maxi(0,viewers.find(viewer))); choice.item_selected.connect(func(index): knowledge_menu(viewers[index]))
	for id in rules.actors:
		if rules.actors[id].kind!="enemy": continue
		var check:=CheckBox.new(); check.text=rules.actors[id].name; check.button_pressed=rules.actors[id].get("known",false) if viewer.is_empty() else viewer in rules.actors[id].known_by; list.add_child(check)
		check.toggled.connect(func(value):
			if viewer.is_empty(): rules.actors[id].known=value
			elif value and viewer not in rules.actors[id].known_by: rules.actors[id].known_by.append(viewer)
			elif not value: rules.actors[id].known_by.erase(viewer)
			refresh()
		)
	_button(list,"Cerrar",func(): dialog.hide()); dialog.show(); refresh()

func edit_combatant(selected: String="") -> void:
	if ui.current_role!="dm": return
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Ajustes de combate · resolución del DM",16,ThemeKit.COL_HEADING))
	var who:=OptionButton.new(); var ids: Array=[]; list.add_child(who)
	for id in rules.actors: ids.append(id); who.add_item(str(rules.actors[id].name))
	if selected.is_empty(): selected=acting_id()
	who.select(maxi(0,ids.find(selected)))
	who.item_selected.connect(func(index): edit_combatant(str(ids[index])))
	var actor: Dictionary=rules.actors[selected]
	var armor:=_number_field(list,"CA efectiva",actor.ac,0,50)
	var temporary_hp:=_number_field(list,"PG temporales",actor.get("temp_hp",0),0,9999)
	var movement:=_number_field(list,"Movimiento restante (m)",actor.movement,0,300)
	movement.step=.1
	var conditions:=LineEdit.new(); conditions.text=", ".join(actor.conditions); conditions.placeholder_text="Condiciones separadas por comas"; list.add_child(conditions)
	var resources: Dictionary={}
	for id in actor.resources:
		resources[id]=_number_field(list,str(actor.resources[id].get("label",id)),actor.resources[id].current,0,actor.resources[id].get("max",99))
	var ammunition: Dictionary={}
	for id in actor.get("ammunition",{}): ammunition[id]=_number_field(list,"Munición · "+str(id),actor.ammunition[id],0,10000)
	_button(list,"Aplicar resolución",func():
		actor.ac=int(armor.value); actor.movement=float(movement.value)
		actor.temp_hp=int(temporary_hp.value)
		actor.conditions.clear()
		for entry in conditions.text.split(","):
			var value:=entry.strip_edges().to_lower()
			if not value.is_empty(): rules.add_condition(selected,value)
		for id in resources: actor.resources[id].current=int(resources[id].value)
		for id in ammunition: actor.ammunition[id]=int(ammunition[id].value)
		dialog.hide(); rules.changed.emit(); refresh()
	)
	_button(list,"Cancelar",func(): dialog.hide()); dialog.show(); refresh()

func _number_field(parent: Node,label: String,value: float,minimum: float,maximum: float) -> SpinBox:
	var row:=HBoxContainer.new(); parent.add_child(row); row.add_child(ThemeKit.make_label(label,13,ThemeKit.COL_INK))
	var input:=SpinBox.new(); input.min_value=minimum; input.max_value=maximum; input.value=value; row.add_child(input); return input

func concentration_menu() -> void:
	if ui.current_role!="dm": return
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Finalizar concentración · no consume acción",15,ThemeKit.COL_HEADING))
	for id in rules.actors:
		if not str(rules.actors[id].concentration).is_empty(): _button(list,str(rules.actors[id].name)+" · "+str(rules.actors[id].concentration),func(): rules.end_concentration(id); dialog.hide(); refresh())
	_button(list,"Cerrar",func(): dialog.hide()); dialog.show(); refresh()

func _initiative_prompt() -> void:
	_clear(prompt); var list:=VBoxContainer.new(); prompt.add_child(list)
	list.add_child(ThemeKit.make_label("Iniciativa · introduce el total físico",17,ThemeKit.COL_HEADING))
	for id in rules.order:
		var a: Dictionary=rules.actors[id]
		if a.init!=null: continue
		if ui.current_role!="dm" and id!=str(ui.selected_actor_id): continue
		if ui.current_role=="dm" and a.kind=="player": continue
		var row:=HBoxContainer.new(); list.add_child(row); row.add_child(ThemeKit.make_label(str(a.name),14,ThemeKit.COL_INK))
		if a.get("sunlight",false): row.add_child(ThemeKit.make_label("Sol · menor de 2d20",12,ThemeKit.COL_MUTED))
		var input:=SpinBox.new(); input.min_value=-20; input.max_value=100; input.value=10; row.add_child(input)
		_button(row,"Registrar",func():
			if not rules.submit_initiative(id,int(input.value)): ui.notify_mesa(rules.last_error)
			_after_start()
		)
	list.add_child(ThemeKit.make_label("Cada jugador registra su iniciativa; el DM registra PNJ.\nLos empates conservan el orden de participantes elegido por el DM.",11,ThemeKit.COL_MUTED))
	if ui.current_role=="dm":
		_button(list,"Tirar solo las iniciativas pendientes de PNJ",_roll_enemy_initiatives)
	if ui.current_role=="dm": _button(list,"Cancelar combate",func(): end_combat())
	prompt.show()

func _ability_die(rng: RandomNumberGenerator, id: String) -> int:
	var first := rng.randi_range(1,20)
	return mini(first,rng.randi_range(1,20)) if rules.actors.get(id,{}).get("sunlight",false) else first

func _roll_prompt() -> void:
	_clear(prompt); var list:=VBoxContainer.new(); prompt.add_child(list)
	var p: Dictionary=rules.pending; var owner: Dictionary=rules.actors.get(p.owner,{})
	var roll_label: String=str(p.get("label","Tirada física"))
	if owner.get("kind","")=="enemy" and not _is_known(str(p.owner)): roll_label="El DM resuelve los dados de "+str(owner.name)
	elif p.kind=="attack" and rules.actors[p.target].kind=="enemy" and not _is_known(str(p.target)): roll_label=roll_label.split("contra CA")[0]+"· defensa no investigada"
	if ui.current_role=="dm" and owner.get("sunlight",false) and p.kind in ["save","concentration","death","fortitude"] and not p.get("sun_checked",false):
		roll_label+=" · sol, menor de 2d20"
	list.add_child(ThemeKit.make_label(roll_label,14,ThemeKit.COL_HEADING))
	list.add_child(ThemeKit.make_label("Tira: "+str(owner.get("name","DM")),13,ThemeKit.COL_INK))
	if p.kind=="death": list.add_child(ThemeKit.make_label("Éxitos %d/3 · Fallos %d/3" % [owner.death_success,owner.death_failure],13,ThemeKit.COL_HEADING))
	if p.kind=="opportunity":
		var allowed: bool=ui.current_role=="dm" if owner.get("kind","")=="enemy" else ui.current_role=="player" and str(ui.selected_actor_id)==str(p.owner)
		if allowed:
			_button(list,"Usar reacción · ataque de oportunidad",func():
				var previous: Dictionary=rules.pending.duplicate(true); rules.pending.clear()
				if not rules.react(str(previous.owner),str(previous.action_id),str(previous.target),"opportunity"): ui.notify_mesa(rules.last_error)
				refresh()
			)
			_button(list,"No usar reacción",func(): rules.pending.clear(); refresh())
		prompt.show(); return
	var can_submit: bool=ui.current_role=="dm" if p.kind in ["guided","basic","withdraw"] else (ui.current_role=="dm" if owner.get("kind","")=="enemy" else ui.current_role=="player" and str(ui.selected_actor_id)==str(p.owner))
	if can_submit:
		amount=SpinBox.new(); amount.min_value=0 if p.kind=="damage" else 1; amount.max_value=10000 if p.kind=="damage" else 20; amount.value=1 if p.kind in ["guided","basic","withdraw"] else 10; list.add_child(amount)
		if p.get("save_uses_total",false): amount.min_value=-20; amount.max_value=100
		if p.kind=="blocked": amount.min_value=1; amount.max_value=1; amount.value=1
		_button(list,"Confirmar bloqueo" if p.kind=="blocked" else "Confirmar efecto del DM" if p.kind in ["guided","basic","withdraw"] else "Confirmar dado físico",func():
			var ok: bool=rules.submit(int(amount.value),str(p.owner),str(Time.get_ticks_usec()))
			if not ok: ui.notify_mesa(rules.last_error)
			refresh()
		)
	else: list.add_child(ThemeKit.make_label("Esperando a quien tiene este dado. F1/F2 cambia la vista local.",12,ThemeKit.COL_MUTED))
	if not p.get("committed",false) and (ui.current_role=="dm" or str(ui.selected_actor_id)==str(p.get("actor",""))): _button(list,"Cancelar",func(): rules.cancel(); armed.clear(); refresh())
	prompt.show()

func selected_action_id() -> String:
	if not armed.is_empty(): return str(armed.id)
	if rules.pending.get("actor","")==acting_id() and not rules.pending.get("committed",false): return str(rules.pending.get("action",{}).get("id",rules.pending.get("basic","withdraw" if rules.pending.get("kind","")=="withdraw" else "")))
	return ""

func cancel_selection() -> void:
	if not rules.pending.is_empty():
		if (ui.current_role!="dm" and rules.pending.get("actor","")!=acting_id()) or not rules.cancel(): ui.notify_mesa("Termina de resolver el resultado confirmado."); return
	armed.clear(); action_options.clear(); preview_valid=false; preview_target=""; wheel_open=true; refresh()

func _dm_decide(p: Dictionary,value: int) -> void:
	if ui.current_role!="dm" or not is_same(rules.pending,p): return
	if p.kind=="prop":
		var core:=_tactical_core()
		if not core or not core.call("is_prop_active_target",p.options.prop_id):
			ui.notify_mesa("El objeto ya no está disponible.")
			cancel_selection()
			return
	if not rules.submit(value,str(p.owner),str(Time.get_ticks_usec())): ui.notify_mesa(rules.last_error)
	refresh()

func _refresh_action_tray() -> void:
	_clear(action_tray)
	action_tray.visible=ui.current_role!="projector" and not rules.initiative_pending and (not armed.is_empty() or rules.pending.get("kind","") in ["guided","basic","withdraw","prop"])
	if not action_tray.visible: return
	if not rules.pending.is_empty():
		var p: Dictionary=rules.pending
		if ui.current_role!="dm":
			action_tray.add_child(ThemeKit.make_label("Esperando la resolución del DM",13,ThemeKit.COL_HEADING))
			return
		var title:=str(p.get("action",{}).get("label",Catalogue.BASIC.get(p.get("basic",""),"Retirada"))).split("·")[0]
		var target:=str(p.get("context",{}).get("target",p.get("target","")))
		var caption:=ThemeKit.make_label("%s · %s"%[rules.actors[p.owner].name,title],14,ThemeKit.COL_HEADING)
		if rules.actors.has(target) and target!=p.owner: caption.text+=" → "+str(rules.actors[target].name)
		caption.tooltip_text=str(p.get("label",""))
		action_tray.add_child(caption)
		var row:=HBoxContainer.new()
		action_tray.add_child(row)
		if p.kind=="prop":
			var total:=SpinBox.new()
			total.min_value=0
			total.max_value=10000
			total.prefix="Daño"
			row.add_child(total)
			var apply_button:=_button(row,"Aplicar daño",func(): _dm_decide(p,int(total.value)))
			apply_button.disabled=true
			total.value_changed.connect(func(v): apply_button.disabled=v<=0)
			_button(row,"Fallo",func(): _dm_decide(p,0))
		elif p.kind=="basic" and p.basic in Rules.CHECK_ACTIONS:
			_button(row,"Éxito",func(): _dm_decide(p,1))
			_button(row,"Fallo · gasta acción",func(): _dm_decide(p,0))
		else: _button(row,"Aplicar resolución",func(): _dm_decide(p,1))
		_button(row,"Cancelar",cancel_selection)
		return
	var mode:=Targeting.mode(armed); var geometry:=Targeting.geometry(armed)
	var instruction: String="Marca la dirección del cono" if geometry.get("placement","")=="direction" else "Marca la zona en el terreno" if mode=="point" else "Toca el objeto en el mapa" if mode=="object" else "Toca una criatura en el mapa"
	if _can_cast_freely():
		instruction="Señala una criatura, un objeto o el suelo"
		_button(action_tray,"Al aire",_cast_upward)
	if str(armed.get("id",""))=="jump":
		var jm: Dictionary=Targeting.jump_metrics(_actor_profile_dict(acting_id()))
		instruction="Saltar (FUE %d) · Elige destino: en parado ≤ %.1f m · carrerilla auto ≤ %.1f m" % [int(jm.fue),float(jm.standing_m),float(jm.running_m)]
	var label:=ThemeKit.make_label(instruction,14,ThemeKit.COL_HEADING); label.add_theme_constant_override("outline_size",3); label.add_theme_color_override("font_outline_color",Color.BLACK); action_tray.add_child(label)
	if mode=="object":
		var field:=LineEdit.new(); field.name="ObjectDescription"; field.placeholder_text="Objeto al alcance (o tócalo en el mapa)"; field.text=action_options.get("object_label",""); field.custom_minimum_size=Vector2(330,36); action_tray.add_child(field); field.text_changed.connect(func(value): action_options.object_label=value)
	if _can_cast_freely() or armed.get("basic",false) or armed.get("resolution","")=="guided" or armed.get("healing",false): return
	var options:=HBoxContainer.new(); action_tray.add_child(options)
	for option in [["advantage","Ventaja"],["disadvantage","Desventaja"],["knockout","No letal"],["sneak","Furtivo"]]:
		if option[0]=="knockout" and armed.get("range",{}).get("kind","")!="melee": continue
		if option[0]=="sneak" and not rules.actors[acting_id()].traits.has("sneakAttackDice"): continue
		var box:=CheckBox.new(); box.text=option[1]; box.button_pressed=action_options.get(option[0],false); options.add_child(box); box.toggled.connect(func(value): action_options[option[0]]=value)

func _refresh_wheel() -> void:
	var old_focus:=get_viewport().gui_get_focus_owner()
	var restore_focus: bool=old_focus!=null and wheel.is_ancestor_of(old_focus)
	var focus_name: String=old_focus.name if restore_focus else ""
	var focus_candidates: Array[Button]=[]
	_clear(wheel)
	wheel.visible=wheel_open and ui.current_role!="projector" and not rules.initiative_pending and (rules.pending.is_empty() or not selected_action_id().is_empty())
	if not wheel.visible: return
	var id:=acting_id(); var actor: Dictionary=rules.actors.get(id,{})
	if actor.is_empty(): return
	var w_style := str(ui.preferences.values.get("wheelStyle", "filigree")) if ui.preferences else "filigree"
	var slots_val := int(ui.preferences.values.get("wheelSlots", 5)) if ui.preferences else 5
	_wheel_slots = 3 if slots_val <= 3 else (7 if slots_val >= 7 else 5)
	var items: Array=[]
	var tactical_basic := ["dash","disengage","dodge","help","hide","grapple","shove","drink-potion","stabilize","short-rest","ready","influence","improvise"]
	for unavailable in actor.traits.get("excludedActions",[]): tactical_basic.erase(unavailable)
	var explore_basic := ["search","study","use-object"]
	var explore_list: Array = Catalogue.explore_actions_for(id)
	var inv_tactical: Array = _tactical_inventory_actions(id)
	if category.is_empty():
		var counts := {"weapons": 0, "cantrips": 0, "spells": 0, "other": 0, "explore": explore_list.size() + explore_basic.size() + inv_tactical.size()}
		for action in actor.actions:
			var cat := _action_category(action)
			counts[cat] = int(counts.get(cat, 0)) + 1
		counts["other"] += tactical_basic.size() + inv_tactical.size() + (1 if rules.active else 0)
		for group in [["weapons","Ataques"],["cantrips","Trucos"],["spells","Conjuros"],["other","Tácticas"],["explore","Exploración"]]:
			if int(counts[group[0]]) == 0: continue
			if group[0]=="weapons" and actor.kind=="enemy" and actor.actions.size()==1:
				items.append(actor.actions[0])
			else:
				items.append({"id":group[0],"label":group[1],"category":true,"count":int(counts.get(group[0],0))})
	else:
		for action in actor.actions:
			if _action_category(action)==category: items.append(action)
		if category=="other":
			for key in tactical_basic:
				if Catalogue.BASIC.has(key): items.append({"id":key,"label":Catalogue.BASIC[key],"basic":true})
			for inv_act in inv_tactical:
				items.append(inv_act)
			if rules.active: items.append({"id":"end-turn","label":"Terminar turno","basic":true,"instant":"end-turn"})
			if rules.active: items.append({"id":"withdraw","label":"Huir","basic":true})
			if not str(actor.concentration).is_empty(): items.append({"id":"end-concentration","label":"Terminar concentración","basic":true})
		elif category=="explore":
			for ex in explore_list:
				if ex.id=="torch": items.push_front(ex)
				elif ex.id=="search" and rules.active: items.append({"id":"search","label":Catalogue.BASIC.search,"basic":true})
				else: items.append(ex)
			for inv_act in inv_tactical: items.append(inv_act)
			for key in explore_basic:
				if Catalogue.BASIC.has(key) and key != "search": items.append({"id":key,"label":Catalogue.BASIC[key],"basic":true})
	_wheel_items_count = items.size()
	var viewport:=layer.get_viewport_rect().size
	var origin: Vector2=ui.player_hud.action_toggle_btn.get_global_rect().get_center()
	_wheel_origin=origin
	var capacity: int = _wheel_slots
	var visible_count := mini(items.size(), capacity)
	var visible_items: Array=[]
	if items.size() <= capacity:
		scroll_offset = 0
		visible_items = items.duplicate()
	else:
		scroll_offset = wrapi(scroll_offset, 0, items.size())
		for s in range(visible_count):
			visible_items.append(items[wrapi(scroll_offset + s, 0, items.size())])
	var captions: Array=visible_items.map(func(item): return _short_wheel_caption(str(item.label)))
	var reserved: Array[Rect2]=[ui.player_hud.action_toggle_btn.get_parent().get_parent().get_global_rect().grow(8),ui.player_hud.joystick.get_parent().get_global_rect().grow(8)]
	if ui.player_hud.combat_strip and ui.player_hud.combat_strip.visible:
		reserved.append(ui.player_hud.combat_strip.get_global_rect().grow(6))
	var Radial := preload("res://combat/radial_layout.gd")
	var reach_id := str(ui.preferences.values.get("wheelReach", "medium")) if ui.preferences else "medium"
	var pref_r: float = Radial.reach_radius(reach_id)
	var layout: Dictionary = Radial.arrange(origin, viewport, captions, 54, reserved, pref_r, _wheel_slots)
	_wheel_radius = float(layout.get("radius", pref_r))
	var rose := preload("res://combat/action_rose.gd").new(); rose.name = "FloatingActionRose"; rose.reduced_motion = ui.preferences.values.get("reducedMotion", false) if ui.preferences else false; rose.wheel_style = w_style; rose.size = viewport; rose.origin = origin; rose.arc_span = layout.arc; rose.effective_arc = layout.get("effective_arc", layout.arc); rose.radius = _wheel_radius; rose.angles.assign(layout.get("angles", [])); rose.rot_dir = _wheel_rot_dir; rose.points.assign(layout.points)

	# Clean floating feedback pill only when hovering/focusing an item, placed clear of HUD/combat tray
	var fb_pill := PanelContainer.new(); fb_pill.name = "WheelFeedbackPill"; fb_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE; fb_pill.visible = false
	fb_pill.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.03,0.07,0.09,0.92), Color(ThemeKit.COL_GOLD.r,ThemeKit.COL_GOLD.g,ThemeKit.COL_GOLD.b,0.65), 999, 14, 5, 1))
	var feedback:=ThemeKit.make_label("",12,ThemeKit.COL_GOLD_BRIGHT); feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; feedback.mouse_filter=Control.MOUSE_FILTER_IGNORE; fb_pill.add_child(feedback); rose.add_child(fb_pill)
	var set_feedback := func(txt: String):
		feedback.text = txt
		fb_pill.visible = not txt.is_empty()
		if fb_pill.visible:
			fb_pill.size = fb_pill.get_combined_minimum_size()
			var fb_y := viewport.y - (104.0 if rules.active else 54.0) - fb_pill.size.y * 0.5
			fb_pill.position = Vector2(clampf((viewport.x - fb_pill.size.x) * 0.5, 190.0, maxf(190.0, reserved[0].position.x - fb_pill.size.x - 16.0)), fb_y)

	var selected:=selected_action_id()
	var current_rot_dir := _wheel_rot_dir
	var exiting_spec := _wheel_exiting_item.duplicate(true)
	_wheel_exiting_item.clear()
	_wheel_rot_dir = 0
	_wheel_last_items = visible_items.duplicate()
	var arc_angs: Array = layout.get("angles", [])
	for index in range(visible_items.size()):
		var item: Dictionary=visible_items[index]; var point: Vector2=layout.points[index]
		var button:=ActionMedallionBtn.new(); button.name="CombatIcon_"+str(item.id)
		button.size = Vector2(54, 54)
		button.wheel_style = w_style
		button.cat_id = str(item.id) if item.get("category",false) else (_action_category(item) if not item.get("explore",false) else "explore")
		button.icon_tex = Catalogue.icon(str(item.id))
		var is_selected: bool=str(item.id)==selected
		button.is_selected = is_selected
		button.position=point-Vector2(27,27)
		button.tooltip_text=str(item.label)
		rose.add_child(button)
		var detail: String=str(item.get("detail","")) if item.has("detail") else Targeting.label(item)
		if item.get("category",false): button.disabled=int(item.count)==0; detail="%d opciones" % int(item.count)
		elif item.get("explore",false): button.disabled=false
		elif not is_selected and item.id not in ["withdraw","end-concentration","end-turn"]:
			var issue: String=rules.availability(id,item); button.disabled=not issue.is_empty()
			if not issue.is_empty(): detail=issue
		if is_selected: detail="Seleccionada · pulsa para quitarla"
		button.tooltip_text+="\n"+detail
		var pt_angle: float = float(arc_angs[index]) if index < arc_angs.size() else atan2(point.y - origin.y, point.x - origin.x)
		var curved_lbl := WheelCurvedLabel.new()
		curved_lbl.name = "WheelCurvedLabel"
		curved_lbl.text = str(captions[index]) if layout.captions else ""
		curved_lbl.center_angle = pt_angle
		curved_lbl.wheel_style = w_style
		curved_lbl.is_selected = is_selected
		curved_lbl.is_disabled = button.disabled
		curved_lbl.max_half_angle = 0.72 if _wheel_slots >= 7 else 0.80
		curved_lbl.position = Vector2(27, 27) - Vector2(54, 54)
		button.add_child(curved_lbl)
		if current_rot_dir != 0:
			rose.rot_dir = current_rot_dir
			rose.register_orbital_item(button, curved_lbl, index, visible_items.size())
		var full_hint: String=str(item.label).split("·")[0].strip_edges()+" · "+detail
		button.mouse_entered.connect(func(): set_feedback.call(full_hint)); button.mouse_exited.connect(func(): set_feedback.call("")); button.focus_entered.connect(func(): set_feedback.call(full_hint)); button.focus_exited.connect(func(): set_feedback.call(""))
		if not button.disabled: focus_candidates.append(button)
		button.pressed.connect(func():
			if item.get("category",false): category=item.id; page=0; scroll_offset=0; _wheel_rot_dir=0; _wheel_exiting_item.clear(); refresh()
			elif item.get("explore",false): _explore_action(str(item.id))
			elif str(item.get("instant",""))=="end-turn": next_turn()
			elif item.get("basic",false): _basic(str(item.id))
			else: choose_action(str(item.id))
		)

	# Outgoing medallion animating cleanly off the far rim during orbital rotation
	if current_rot_dir != 0 and not exiting_spec.is_empty() and arc_angs.size() >= 2:
		var exit_step := float(arc_angs[1] - arc_angs[0])
		var edge_a := float(arc_angs[0]) if current_rot_dir > 0 else float(arc_angs[-1])
		var exit_end := edge_a - float(current_rot_dir) * exit_step
		var exit_btn := ActionMedallionBtn.new(); exit_btn.name = "CombatExitingGhost"
		exit_btn.size = Vector2(54, 54)
		exit_btn.position = origin + Vector2(cos(edge_a), sin(edge_a)) * _wheel_radius - Vector2(27, 27)
		exit_btn.wheel_style = w_style
		exit_btn.cat_id = str(exiting_spec.id) if exiting_spec.get("category",false) else (_action_category(exiting_spec) if not exiting_spec.get("explore",false) else "explore")
		exit_btn.icon_tex = Catalogue.icon(str(exiting_spec.id))
		exit_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exit_btn.focus_mode = Control.FOCUS_NONE
		var e_lbl := WheelCurvedLabel.new()
		e_lbl.text = _short_wheel_caption(str(exiting_spec.get("label","")))
		e_lbl.center_angle = edge_a
		e_lbl.wheel_style = w_style
		e_lbl.max_half_angle = 0.72 if _wheel_slots >= 7 else 0.80
		e_lbl.position = Vector2(27, 27) - Vector2(54, 54)
		exit_btn.add_child(e_lbl)
		rose.add_child(exit_btn)
		rose.register_exiting_item(exit_btn, e_lbl, edge_a, exit_end)

	# Clearly labeled "← Categorías" pill anchored neatly above the Acciones dock
	var arc_angles: Array = layout.get("angles", [])
	if not category.is_empty():
		var back_btn := WheelBackBtn.new(); back_btn.name = "WheelBackButton"; back_btn.wheel_style = w_style
		back_btn.size = Vector2(114, 28)
		back_btn.tooltip_text = "Volver a las categorías de acciones"
		var dock_rect: Rect2 = ui.player_hud.action_toggle_btn.get_parent().get_parent().get_global_rect()
		var btn_center_x: float = ui.player_hud.action_toggle_btn.get_global_rect().get_center().x
		var bw := 114.0
		var bh := 28.0
		var back_x := clampf(btn_center_x - bw * 0.5, 10.0, viewport.x - bw - 10.0)
		var back_y := (dock_rect.position.y - bh - 8.0) if origin.y >= viewport.y * 0.45 else (dock_rect.end.y + 8.0)
		back_btn.position = Vector2(back_x, clampf(back_y, 68.0, viewport.y - bh - 8.0))
		back_btn.pressed.connect(func(): category=""; page=0; scroll_offset=0; _wheel_rot_dir=0; _wheel_exiting_item.clear(); refresh())
		rose.add_child(back_btn)

	if items.size() > visible_count and arc_angles.size() >= 2:
		var a_first: float = arc_angles[0]
		var a_last: float = arc_angles[-1]
		var a_prev := a_first - 0.19
		var a_next := a_last + 0.19
		var p_prev := origin + Vector2(cos(a_prev), sin(a_prev)) * _wheel_radius
		var p_next := origin + Vector2(cos(a_next), sin(a_next)) * _wheel_radius
		p_prev.x = clampf(p_prev.x, 18.0, viewport.x - 18.0)
		p_prev.y = minf(p_prev.y, reserved[0].position.y - 16.0)
		p_next.x = clampf(p_next.x, 18.0, viewport.x - 18.0)
		p_next.y = maxf(p_next.y, 84.0)

		var prev_arrow := WheelArcArrowBtn.new(); prev_arrow.name = "WheelRotatePrev"; prev_arrow.wheel_style = w_style
		prev_arrow.tangent_angle = a_first - PI * 0.5
		prev_arrow.tooltip_text = "Girar rueda hacia atrás (Rueda ↑)"
		prev_arrow.position = p_prev - Vector2(15, 15)
		prev_arrow.pressed.connect(func(): _rotate_wheel(-1))
		rose.add_child(prev_arrow)

		var next_arrow := WheelArcArrowBtn.new(); next_arrow.name = "WheelRotateNext"; next_arrow.wheel_style = w_style
		next_arrow.tangent_angle = a_last + PI * 0.5
		next_arrow.tooltip_text = "Girar rueda hacia delante (Rueda ↓)"
		next_arrow.position = p_next - Vector2(15, 15)
		next_arrow.pressed.connect(func(): _rotate_wheel(1))
		rose.add_child(next_arrow)

	wheel.add_child(rose)

	if restore_focus and not focus_candidates.is_empty():
		var next_focus: Button=focus_candidates[0]
		for button in focus_candidates:
			if button.name==focus_name: next_focus=button
		next_focus.grab_focus.call_deferred()

func _rotate_wheel(dir: int) -> void:
	if _wheel_items_count <= _wheel_slots: return
	if not _wheel_last_items.is_empty():
		_wheel_exiting_item = (_wheel_last_items[0] if dir > 0 else _wheel_last_items[-1]).duplicate(true)
	scroll_offset = wrapi(scroll_offset + dir, 0, _wheel_items_count)
	_wheel_rot_dir = dir
	refresh()

func _explore_action(kind: String) -> void:
	var aid := acting_id()
	var tok := token(aid)
	var actor_d := _actor_profile_dict(aid)
	var hero_name := str(actor_d.get("name", aid.capitalize()))
	match kind:
		"talk":
			wheel_open = false; category = ""; refresh()
			if ui.has_method("trigger_nearby_interaction"):
				var found: Dictionary = ui._find_best_nearby_interactable() if ui.has_method("_find_best_nearby_interactable") else {}
				if str(found.get("kind","none")) != "none" or not ui.has_method("_find_best_nearby_interactable"): ui.trigger_nearby_interaction()
				elif ui.get("retreat_life") and ui.retreat_life.has_method("open_party_dialogue"): ui.retreat_life.open_party_dialogue()
			elif ui.has_method("perform_player_exploration_action"):
				ui.perform_player_exploration_action("interact")
		"torch":
			if ui.has_method("toggle_torch"): ui.toggle_torch()
			if is_instance_valid(visuals): visuals.play_basic_sfx("torch")
			refresh()
		"stealth", "sit", "prone":
			if tok and tok.has_method("set_stance"): tok.set_stance(kind)
			if kind == "stealth" and tok and is_instance_valid(visuals):
				visuals.play_explore_cue("stealth", tok.global_position)
			wheel_open = false; refresh()
		"jump", "shove", "throw-object", "mage-hand":
			_basic(kind)
		"dip-weapon":
			_execute_bg3_dip(aid, tok, hero_name)
			wheel_open = false; refresh()
		"search":
			_execute_bg3_search(aid, tok, hero_name)
			wheel_open = false; refresh()
		"light-cantrip":
			_execute_bg3_light_cantrip(tok, hero_name)
			wheel_open = false; refresh()
		"guidance":
			if tok:
				tok.set_meta("guidance_bonus_active", true)
				if tok.has_method("play_action_animation"): tok.play_action_animation("pray", 0.65)
				if is_instance_valid(visuals): visuals.play_explore_cue("guidance", tok.global_position)
			ui.notify_mesa("✨ %s lanza Guía (Truco): +1d4 a la siguiente prueba de característica." % hero_name)
			wheel_open = false; refresh()
		"thaumaturgy":
			if tok:
				if tok.has_method("play_action_animation"): tok.play_action_animation("spell", 0.72)
				if is_instance_valid(visuals): visuals.play_explore_cue("thaumaturgy", tok.global_position)
				_disturb_pleamar_creatures_by_noise(tok.global_position, 9.5, "Taumaturgia")
			ui.notify_mesa("⚡ %s usa Taumaturgia (9 m): su voz retumba y las llamas tiemblan." % hero_name)
			wheel_open = false; refresh()
		"prestidigitation":
			if tok:
				if tok.has_method("play_action_animation"): tok.play_action_animation("spell", 0.58)
				if is_instance_valid(visuals): visuals.play_explore_cue("prestidigitation", tok.global_position)
				if tok.has_method("set_torch_mode"):
					tok.set_torch_mode(not bool(tok.get("is_torch_lit")), false)
			ui.notify_mesa("✨ %s usa Prestidigitación: chispas arcanas encienden/apagan llamas cercanas." % hero_name)
			wheel_open = false; refresh()
		"detect-magic":
			_execute_bg3_detect_magic(tok, hero_name)
			wheel_open = false; refresh()
		"pick-lock", "disarm-trap", "sleight-of-hand":
			_execute_bg3_rogue_skill(aid, tok, hero_name, kind)
			wheel_open = false; refresh()
		"dash", "cunning-dash":
			if rules.active:
				_basic("dash")
			else:
				if tok:
					tok.set_meta("bg3_sprint_until_msec", Time.get_ticks_msec() + 6000)
					if tok.has_method("play_action_animation"): tok.play_action_animation("run", 0.45)
					if is_instance_valid(visuals): visuals.play_explore_cue(kind, tok.global_position)
				ui.notify_mesa("💨 %s esprinta a máxima velocidad (Acción Correr · 6 s)." % hero_name)
				wheel_open = false; refresh()
		"short-rest":
			_execute_bg3_short_rest(aid, tok, hero_name)
			wheel_open = false; refresh()
		"swim":
			if tok and tok.has_method("toggle_dive") and bool(tok.get("in_water")):
				tok.toggle_dive()
				ui.notify_mesa("🌊 %s cambia entre superficie y buceo." % hero_name)
			else:
				ui.notify_mesa("Entra en aguas profundas para nadar o bucear [U].")
			wheel_open = false; refresh()

func _action_category(action: Dictionary) -> String:
	if str(action.get("resource",{}).get("id","")).begins_with("spell-slot") or action.get("kind","")=="spell": return "spells"
	if action.get("kind","")=="cantrip" or action.get("id","") in ["fire-bolt","ray-of-frost","sacred-flame"]: return "cantrips"
	if action.get("id","")=="detect-magic" or str(action.get("id","")).ends_with("-exploration"): return "explore"
	if action.get("resolution","")=="guided": return "other"
	return "weapons"

func choose_action(action_id: String) -> void:
	if selected_action_id()==action_id: cancel_selection(); return
	if not rules.pending.is_empty(): ui.notify_mesa("Termina la resolución pendiente."); return
	armed=rules.action_for(acting_id(),action_id).duplicate(true)
	if armed.is_empty(): return
	wheel_open=true; target_id=""; action_options.clear(); preview_valid=false; preview_target=""
	if category.is_empty(): category=_action_category(armed)
	var body:=token(acting_id()); var shape:=Targeting.geometry(armed)
	if body and not shape.is_empty(): update_preview_point(body.global_position+body.get_parent().global_basis*Vector3.FORWARD*float(shape.radius))
	ui.player_hud.close_modals(); refresh()
	if Targeting.mode(armed) in ["none","self"]: declare_target(acting_id(),token(acting_id()).global_position if token(acting_id()) else Vector3.ZERO)

func _actor_profile_dict(actor_id: String) -> Dictionary:
	for a in ui.actors:
		if str(a.get("id", "")) == actor_id:
			return a
	return rules.actors.get(actor_id, {})

func _can_cast_freely() -> bool:
	return not rules.active and rules.sequence.is_empty() and Targeting.allows_free_cast(armed)

func _cast_upward() -> void:
	var caster:=token(acting_id())
	if not caster or not _can_cast_freely(): return
	var height:=minf(4.5,float(armed.get("range",{}).get("normalMeters",1.5)))
	declare_target("",caster.global_position+caster.get_parent().global_basis*Vector3.UP*height,"air")

func _tactical_env() -> Node:
	if ui == null or ui.get("main_ctrl") == null:
		return null
	var mc: Node = ui.main_ctrl
	if mc.has_method("get_tactical_environment"):
		return mc.call("get_tactical_environment")
	return mc.get_node_or_null("TacticalEnvironment")

func _tactical_core() -> Node:
	var env := _tactical_env()
	if is_instance_valid(env) and "core" in env and is_instance_valid(env.get("core")):
		return env.get("core")
	return env if (is_instance_valid(env) and env.has_method("apply_damage_to_prop")) else null

func _find_inv_item_key(actor_id: String, substr: String) -> String:
	if ui == null or ui.get("inventory_bridge") == null:
		return ""
	var stock: Dictionary = ui.inventory_bridge.items_for_actor(actor_id)
	for k in stock:
		if str(k).contains(substr) and int(stock[k].get("count", 0)) > 0:
			return str(k)
	return ""

func _consume_inv_item(actor_id: String, substr: String) -> bool:
	var k := _find_inv_item_key(actor_id, substr)
	if k.is_empty():
		return false
	var stock: Dictionary = ui.inventory_bridge.items_for_actor(actor_id)
	var cnt := int(stock[k].get("count", 0)) - 1
	if cnt <= 0:
		stock.erase(k)
	else:
		stock[k]["count"] = cnt
	return true

func _tactical_inventory_actions(actor_id: String) -> Array:
	var out: Array = []
	if _tactical_core() == null:
		return out
	if not _find_inv_item_key(actor_id, "aceite").is_empty():
		out.append({"id":"throw-oil","label":"Lanzar aceite","basic":true,"target_mode":"point","range":{"normalMeters":6.0,"longMeters":6.0},"detail":"Estrella un frasco de aceite inflamable (6 m)"})
	if not _find_inv_item_key(actor_id, "bolas_de_metal").is_empty():
		out.append({"id":"throw-ball-bearings","label":"Bolas de metal","basic":true,"target_mode":"point","range":{"normalMeters":1.8,"longMeters":1.8},"detail":"Esparce 1.000 bolas de metal (Salv. DES CD 10 o Derribado)"})
	return out

func declare_target(id: String,point:=Vector3.ZERO,free_cast: String="") -> void:
	if armed.is_empty(): return
	var actor_id:=acting_id()
	var aid_now:=str(armed.get("id",""))
	if aid_now == "throw-object":
		var tok_th := token(actor_id)
		var tcore_th := _tactical_core()
		if tok_th == null:
			return
		var th_dist := tok_th.global_position.distance_to(point)
		var max_th := float(armed.get("range", {}).get("longMeters", 9.0)) + 0.35
		if th_dist > max_th:
			ui.notify_mesa("Demasiado lejos para lanzar (máx. %.1f m)." % max_th); return
		var dir_th := point - tok_th.global_position
		if Vector2(dir_th.x, dir_th.z).length_squared() > 0.01:
			tok_th.facing_dir = tok_th._dir_from_vector(Vector2(dir_th.x, dir_th.z))
		if tok_th.has_method("play_action_animation"):
			tok_th.play_action_animation("attack_throw", 0.58)
		if is_instance_valid(visuals):
			visuals.play_basic_sfx("throw-object")
		if tcore_th:
			tcore_th.call("launch_projectile", {
				"kind": "boulder",
				"from": tok_th.global_position + Vector3(0.0, 1.05, 0.0),
				"to": point,
				"duration": clampf(0.24 + th_dist * 0.04, 0.28, 0.58),
				"arc_height": clampf(0.95 + th_dist * 0.14, 1.0, 2.2),
				"radius": 1.15,
				"damage": 4,
				"damage_type": "bludgeoning",
				"source_actor": actor_id,
			})
		_disturb_pleamar_creatures_by_noise(point, 6.5, "Lanzar objeto")
		ui.notify_mesa("🪨 %s lanza una piedra/objeto del entorno (%.1f m · 1d4 contundente)." % [rules.actors.get(actor_id,{}).get("name",actor_id), th_dist])
		armed.clear(); wheel_open=false; preview_valid=false; refresh(); return
	if aid_now == "mage-hand":
		var tok_mh := token(actor_id)
		var tcore_mh := _tactical_core()
		if tok_mh == null:
			return
		var mh_dist := tok_mh.global_position.distance_to(point)
		if mh_dist > 9.35:
			ui.notify_mesa("Mano de mago alcanza hasta 9,0 m."); return
		if tok_mh.has_method("play_action_animation"):
			tok_mh.play_action_animation("spell", 0.65)
		if is_instance_valid(visuals):
			visuals.play_explore_cue("mage-hand", tok_mh.global_position, point)
		var handled_mh := false
		if tcore_mh:
			var p_mh: Dictionary = tcore_mh.call("find_nearest_prop", point, 1.65, true)
			if not p_mh.is_empty():
				tcore_mh.call("apply_damage_to_prop", str(p_mh["id"]), "force", 4, actor_id, "mage-hand")
				handled_mh = true
		ui.notify_mesa("🖐️ %s manipula el objetivo con Mano de mago a %.1f m%s." % [rules.actors.get(actor_id,{}).get("name",actor_id), mh_dist, " (objeto desplazado/activado)" if handled_mh else ""])
		armed.clear(); wheel_open=false; preview_valid=false; refresh(); return
	if aid_now in ["throw-oil", "throw-ball-bearings"]:
		var tcore := _tactical_core()
		var tok_o := token(actor_id)
		var sub_key := "aceite" if aid_now == "throw-oil" else "bolas_de_metal"
		if tcore == null or tok_o == null or not _consume_inv_item(actor_id, sub_key):
			ui.notify_mesa("No te queda ese objeto en la mochila."); return
		tcore.call("launch_projectile", {
			"kind": "oil_flask" if aid_now == "throw-oil" else "ball_bearings",
			"from": tok_o.global_position + Vector3(0.0, 1.0, 0.0),
			"to": point,
			"duration": 0.36,
			"arc_height": 1.35,
			"radius": 1.65 if aid_now == "throw-oil" else 1.5,
			"source_actor": actor_id,
		})
		if tok_o.has_method("play_action_animation"): tok_o.play_action_animation("interact", 0.5)
		if is_instance_valid(visuals): visuals.play_basic_sfx(aid_now)
		armed.clear(); wheel_open=false; preview_valid=false; ui.refresh_all(); refresh(); return
	if str(armed.get("id",""))=="jump":
		var tok:=token(actor_id)
		var jm:=Targeting.jump_metrics(_actor_profile_dict(actor_id))
		var err:=Targeting.start_jump_to(tok, point, jm, self, actor_id)
		if not err.is_empty(): ui.notify_mesa(err); return
		if is_instance_valid(visuals): visuals.play_basic_sfx("jump")
		var dist:=Vector2(point.x - tok.global_position.x, point.z - tok.global_position.z).length() if tok else 0.0
		ui.notify_mesa("%s salta (%.1f m%s)" % [rules.actors.get(actor_id,{}).get("name",actor_id), dist, " · carrerilla automática" if dist > float(jm.standing_m) + 0.08 else " · en parado"])
		armed.clear(); wheel_open=false; preview_valid=false; refresh(); return
	if armed.get("basic",false):
		var context:=action_options.duplicate(true); context["target"]=id; context["point"]=point
		if rules.request_basic(actor_id,str(armed.id),str(armed.label),"",context): armed.clear()
		else: ui.notify_mesa(rules.last_error)
		refresh(); return
	if free_cast.is_empty() and not rules.active and Targeting.mode(armed)=="enemy" and not armed.get("healing",false):
		if not rules.actors.has(id) or rules.actors[id].dead: ui.notify_mesa("Elige una criatura válida."); return
		var range_data: Dictionary=armed.get("range",{})
		var max_rng := float(range_data.get("longMeters",range_data.get("normalMeters",1.5)))
		if rules.distance(actor_id,id) > max_rng + 0.15: ui.notify_mesa("Objetivo fuera de alcance (máx. %.1f m)." % max_rng); return
		if _map_sight(actor_id,id).get("blocked",false):
			ui.notify_mesa("La roca bloquea la línea de visión.")
			return
		_request_opening(actor_id,id)
		return
	var origin:=token(actor_id)
	var options: Dictionary={"point":point,"range_point":origin.get_parent().to_local(point) if origin else point,"trigger":trigger}
	options.merge(action_options,true)
	if not free_cast.is_empty(): options.free_cast=free_cast
	if rules.declare(actor_id,str(armed.id),id,options): armed.clear()
	else: ui.notify_mesa(rules.last_error)
	refresh()

func _basic(kind: String) -> void:
	if selected_action_id()==kind: cancel_selection(); return
	if not rules.pending.is_empty(): ui.notify_mesa("Termina la resolución pendiente."); return
	armed.clear(); preview_valid=false; preview_target=""; action_options.clear()
	if kind=="end-concentration": rules.end_concentration(acting_id()); refresh(); return
	if kind=="ready": _choose_ready(); return
	if kind=="withdraw": rules.request_withdraw(acting_id()); wheel_open=false; refresh(); return
	if kind in ["throw-oil", "throw-ball-bearings"]:
		for ta in _tactical_inventory_actions(acting_id()):
			if str(ta.id) == kind:
				armed = ta.duplicate(true)
				action_options.clear(); preview_valid=false; wheel_open=true; refresh(); return
	if kind in ["help","influence","use-object","search","grapple","shove","stabilize","pick-lock","disarm-trap","climb","swim","jump","throw-object","mage-hand"]:
		var lbl_txt := str(Catalogue.BASIC.get(kind, kind))
		for ex in Catalogue.explore_actions_for(acting_id()):
			if str(ex.id) == kind:
				lbl_txt = str(ex.label)
				break
		armed={"id":kind,"label":lbl_txt,"basic":true,"target_mode":Targeting.mode({"id":kind})}
		if kind == "jump":
			var jm := Targeting.jump_metrics(_actor_profile_dict(acting_id()))
			armed["range"] = {"normalMeters": float(jm.standing_m), "longMeters": float(jm.running_m)}
		elif kind == "throw-object":
			var fue_t := int(_actor_profile_dict(acting_id()).get("abilities", {}).get("FUE", 10))
			var rng_t := clampf(5.0 + float(fue_t - 8) * 0.65, 5.0, 12.0)
			armed["range"] = {"normalMeters": rng_t * 0.65, "longMeters": rng_t}
		elif kind == "mage-hand":
			armed["range"] = {"normalMeters": 9.0, "longMeters": 9.0}
		action_options.clear(); preview_valid=false; wheel_open=true; refresh(); return
	if kind == "drink-potion":
		if not rules.request_basic(acting_id(),kind,Catalogue.BASIC[kind],"",{"target":acting_id()}): ui.notify_mesa(rules.last_error)
		wheel_open=false; refresh(); return
	if kind in ["dash","dodge","disengage"]:
		if not rules.basic(acting_id(),kind): ui.notify_mesa(rules.last_error)
		refresh(); return
	if not rules.request_basic(acting_id(),kind,Catalogue.BASIC[kind]): ui.notify_mesa(rules.last_error)
	wheel_open=false; refresh()

func _choose_ready() -> void:
	var id:=acting_id()
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Preparar · elige acción y declara un desencadenante al DM",15,ThemeKit.COL_HEADING))
	var choices:=OptionButton.new(); var ids: Array[String]=[]; list.add_child(choices)
	for action in rules.actors[id].actions:
		if action.get("actionCost","action")!="action" or not str(action.get("castingTime","")).is_empty(): continue
		if not rules.availability(id,action).is_empty(): continue
		choices.add_item(str(action.label)); ids.append(str(action.id))
	list.add_child(ThemeKit.make_label("Un conjuro gasta el espacio al prepararlo y exige concentración hasta liberarlo. El ataque y el daño se tiran cuando ocurre el desencadenante.",12,ThemeKit.COL_MUTED))
	_button(list,"Preparar con el DM",func():
		if choices.selected<0: return
		if rules.request_basic(id,"ready","Preparar "+str(rules.action_for(id,ids[choices.selected]).label),ids[choices.selected]): dialog.hide(); wheel_open=false
		else: ui.notify_mesa(rules.last_error)
		refresh()
	)
	_button(list,"Cancelar",func(): dialog.hide(); refresh()); dialog.show(); refresh()

func _start_encounter(ids: Array) -> bool:
	if not rules.active and rules.pending.is_empty() and ids.size()>=2 and ui.main_ctrl.has_method("encounter_reinforcements"):
		for id in ids:
			if not rules.actors.has(id) or rules.actors[id].dead or ids.count(id)>1: return rules.start(ids)
		for body in ui.main_ctrl.call("encounter_reinforcements",ids):
			var extra := _ensure_pleamar_npc_registered(body)
			if extra not in ids and rules.actors.has(extra) and not rules.actors[extra].defeated:
				ids.append(extra)
	var started: bool=rules.start(ids)
	if started:
		_dm_history.clear()
		_movement_waivers.clear()
	return started

func show_roster(preselected: Array=[]) -> void:
	if ui.current_role!="dm": return
	if rules.active: ui.notify_mesa("Termina el encuentro actual antes de elegir otro."); return
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Implicados · iniciativa con dados físicos",16,ThemeKit.COL_HEADING))
	if not _opening.is_empty() and preselected.is_empty(): preselected=_opening.involved
	var checks: Dictionary={}
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(0,minf(260.0,layer.size.y*.36))
	list.add_child(scroll)
	var participants:=VBoxContainer.new()
	scroll.add_child(participants)
	for id in rules.actors:
		var body:=token(id)
		if body==null or not body.is_visible_in_tree(): continue
		var box:=CheckBox.new(); box.text=str(rules.actors[id].name); box.button_pressed=id in preselected or preselected.is_empty() and not rules.actors[id].defeated; participants.add_child(box); checks[id]=box
		box.disabled=rules.actors[id].dead
	_button(list,"Pedir iniciativas",func():
		var ids: Array=[]
		for id in checks:
			if checks[id].button_pressed: ids.append(id)
		if ui.current_role!="dm": return
		if _start_encounter(ids): dialog.hide(); wheel_open=true; category=""; _fit_encounter(); ui.refresh_all(); refresh()
		else: ui.notify_mesa(rules.last_error)
	)
	_button(list,"Volver",func(): dialog.hide(); refresh()); dialog.show(); refresh()

func _after_start() -> void:
	if not rules.initiative_pending:
		wheel_open=true
	ui.refresh_all(); refresh()

func _round_elapsed() -> void:
	ui.advance_clock_seconds(6)
	var tcore := _tactical_core()
	if tcore and tcore.has_method("advance_round"): tcore.call("advance_round",1)

func next_turn() -> void:
	if not rules.next_turn(str(ui.selected_actor_id),ui.current_role=="dm"):
		ui.notify_mesa(rules.last_error)
		return
	armed.clear(); wheel_open=true; page=0; ui.refresh_all(); refresh()

func end_combat() -> void:
	if ui.current_role!="dm": return
	rules.finish("Combate cancelado/finalizado por el DM"); armed.clear(); wheel_open=false; ui.refresh_all(); refresh()

func _remember_result(event: Dictionary) -> void:
	if event.get("type","") not in ["action","basic"]: return
	var source: Dictionary=rules.actors.get(event.get("actor",""),{})
	var target: Dictionary=rules.actors.get(event.get("target",""),{})
	var action: Dictionary=event.get("action",{})
	var title:=str(Catalogue.BASIC.get(action.get("id",""),action.get("label","Acción"))).split("·")[0]
	var destination:=str(target.get("name",""))
	if event.get("kind","")=="prop": destination="Objeto del mapa"
	var line: String=("R%d"%rules.round_number if rules.active else "Exploración")+"   "+str(source.get("name","—"))+"  ·  "+title
	if not destination.is_empty(): line+="  →  "+destination
	if event.has("natural"): line+="  ·  d20 %d"%event.natural
	if event.get("cover",0)>0: line+="  ·  cobertura +%d"%event.cover
	if event.type=="basic":
		line+="  ·  "+("Aplicada" if event.get("success",true) else "Prueba fallida")
	else:
		line+="  ·  "+str({"hit":"Impacto","critical":"Crítico","miss":"Fallo","saved":"Salvación superada","blocked":"Bloqueo","heal":"Curación","absorbed":"Sin daño"}.get(event.get("outcome",""),"Resuelto"))
		if event.get("amount",0)>0: line+="  ·  %d"%event.amount
	_dm_history.push_front(line)
	if _dm_history.size()>80: _dm_history.pop_back()

func _show_dm_history() -> void:
	if ui.current_role!="dm": return
	_clear(dialog)
	var list:=VBoxContainer.new()
	dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Registro del encuentro · solo DM",17,ThemeKit.COL_HEADING))
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(0,minf(320,layer.size.y*.42))
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.add_child(scroll)
	var rows:=VBoxContainer.new()
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	if _dm_history.is_empty(): rows.add_child(ThemeKit.make_label("Aún no se ha resuelto ninguna acción.",14,ThemeKit.COL_MUTED))
	for line in _dm_history:
		rows.add_child(ThemeKit.make_label(line,14,ThemeKit.COL_INK))
		rows.add_child(HSeparator.new())
	_button(list,"Volver al mapa",func(): dialog.hide();refresh())
	dialog.show()
	refresh()

func _resolved(event: Dictionary) -> void:
	_remember_result(event)
	_sync_ui_state()
	if event.get("type","")=="end":
		_opening.clear()
		if ui.camera: ui.camera.end_combat_framing()
		armed.clear(); wheel_open=false
		ui.notify_mesa(str(event.label))
	elif event.get("type","")=="action":
		visuals.play(event)
		wheel_open=true; category=""; page=0
		var result: String = event.get("outcome",rules.presentation_result(event))
		var label: String = {"hit":"Impacto","critical":"Crítico","blocked":"Bloqueo","heal":"Curación","miss":"Fallo","saved":"Salvación superada","absorbed":"Sin daño"}.get(result,"")
		if event.get("saved",false) and int(event.amount)>0: label = "Salvación · Daño reducido"
		var summary := str(rules.actors[event.actor].name)+" · "+str(event.action.label).split("·")[0]
		if not label.is_empty(): summary += " · "+label
		if int(event.amount)>0: summary += " · %d" % event.amount
		ui.notify_mesa(summary)
		var tcore_a := _tactical_core()
		var victim: Dictionary=rules.actors.get(event.get("target",""),{})
		if rules.active and rules.actors[event.actor].kind=="player" and victim.get("kind","")=="enemy" and Targeting.mode(event.action)=="enemy":
			var body_hit:=token(str(event.target))
			if body_hit: _disturb_pleamar_creatures_by_noise(body_hit.global_position,10.0,str(event.action.label))
			if tcore_a and tcore_a.has_method("adjust_faction_attitude") and victim.get("faction","") in ["myconid","meld","sinensa"]:
				tcore_a.call("adjust_faction_attitude","myconid_colony",-35,"%s atacó a %s"%[rules.actors[event.actor].name,victim.name])
		if tcore_a:
			var act_d: Dictionary = event.get("action", {})
			var pt_a: Vector3 = event.get("point", Vector3.INF)
			if not pt_a.is_finite() and event.has("target") and token(str(event.target)):
				pt_a = token(str(event.target)).global_position
			if event.get("kind","")=="prop" and rules.causes_impact(event):
				tcore_a.call("apply_damage_to_prop",str(event.options.prop_id),str(act_d.get("damageType","")),int(event.amount),str(event.actor),str(act_d.id))
			elif pt_a.is_finite() and rules.causes_impact(event):
				var rad_a := 2.4 if str(act_d.get("id","")) == "burning-hands" else 1.25
				tcore_a.call("apply_element_at_point", pt_a, str(act_d.get("damageType","")), rad_a, int(event.amount), str(event.actor), str(act_d.get("id","")))
	elif event.get("type","")=="basic":
		if not event.get("success",true): ui.notify_mesa("Prueba fallida · sin efecto")
		if event.get("success",true) and str(event.get("action",{}).get("id","")) == "shove":
			var tcore_s := _tactical_core()
			var att_b := token(str(event.actor))
			var tgt_b := token(str(event.get("target","")))
			if tcore_s and att_b and tgt_b:
				tcore_s.call("execute_tactical_shove", att_b, tgt_b, 1.65, false, false)
		var body:=token(str(event.actor))
		if body:
			if body.get("char_key") == "sw-ghoul" and event.action.id == "dash":
				body.set_meta("ghoul_dash_turn", rules.turn_serial)
			var poses: Dictionary = body.char_profile.get("combat_basic",{})
			var key: String = poses.get(event.action.id,{"ready":"combat_idle","dash":"run","hide":"stealth","disengage":"disengage","dodge":"dodge","help":"help","influence":"influence","use-object":"interact"}.get(event.action.id,"interact"))
			var other := token(str(event.get("target","")))
			var goal: Vector3 = other.global_position if other else event.get("point",body.global_position)
			var delta: Vector3 = goal-body.global_position
			if not poses.is_empty() and event.action.id in ["help","stabilize","grapple","shove","influence","search","pick-lock","disarm-trap","climb","swim","use-object"] and delta.length_squared()>.001:
				body.facing_dir = body._dir_from_vector(Vector2(delta.x,delta.z))
			if event.action.id in ["search","study"] and ui and ui.main_ctrl and not (ui.preferences and ui.preferences.values.get("reducedMotion",false)):
				var cave: Node = ui.main_ctrl.get_node_or_null("PleamarNpcsBuilder")
				if cave and cave.has_method("party_action_clip"):
					var specific: String = cave.call("party_action_clip",body,"sample" if event.action.id=="search" else "study")
					if not specific.is_empty(): key=specific
			var clip: Dictionary = body.char_profile.clips.get(key,{})
			var duration := .65 if clip.is_empty() or (poses.is_empty() and not key.begins_with("pleamar_")) else clampf(clip.frames.size()/float(clip.fps),.42,1.2)
			body.play_action_animation(key,duration)
			if is_instance_valid(visuals):
				visuals.play_explore_cue(str(event.action.id), body.global_position, goal)
	ui.refresh_all(); refresh()

func ghoul_motion_for_turn(body: Node3D) -> String:
	var id := str(body.get_meta("combat_id", ""))
	if not rules.active or rules.current_id() != id:
		return ""
	if int(body.get_meta("ghoul_dash_turn", -1)) == rules.turn_serial:
		return "run"
	if rules.actors[id].get("stance", "") == "hide":
		return "stealth"
	return ""

func _process(delta: float) -> void:
	if ui==null: return
	var focus:=get_viewport().gui_get_focus_owner()
	var typing: bool=focus!=null and action_tray.is_ancestor_of(focus) and (focus is LineEdit or focus is TextEdit)
	for body in ui.tokens_by_node.values(): body.set_meta("combat_text_input",typing)
	_sync_positions()
	if wheel_open and not _wheel_origin.is_equal_approx(ui.player_hud.action_toggle_btn.get_global_rect().get_center()): _refresh_wheel()
	if not _layout_viewport.is_equal_approx(layer.get_viewport_rect().size): _layout()
	clock_accum+=delta
	if clock_accum>.3:
		clock_accum=0; budget.text=_turn_budget()
		if rules.active and not armed.is_empty(): _ensure_target_visible()

func _turn_budget() -> String:
	var id:=acting_id()
	if not rules.active or ui.current_role=="projector" or not rules.actors.has(id): return ""
	var text:="Movimiento %.1f m · Acción %s · Adicional %s · Reacción %s" % _budget_values()
	if id!=rules.current_id() or not rules.pending.is_empty(): return text
	var a: Dictionary=rules.actors[id]
	var factor: float=rules.movement_factor(id,a.get("difficult",false))
	var notes:=PackedStringArray()
	if not rules.can_step(id,0.0): return text+"\nMovimiento bloqueado"
	if factor>1: notes.append("Avance en este terreno %.1f m"%(float(a.movement)/factor))
	if a.get("stance","")=="disengage":
		notes.append("Retirada sin ataque de oportunidad")
	else:
		for enemy in rules.order:
			if enemy==id or not _is_known(enemy): continue
			var other:=token(enemy)
			if not is_instance_valid(other) or not other.is_visible_in_tree(): continue
			var dist: float=rules.distance(id,enemy)
			if not rules.opportunity_weapon(enemy,id,dist,INF).is_empty():
				notes.append("Salir de alcance puede provocar un ataque")
				break
	return text if notes.is_empty() else text+"\n"+" · ".join(notes)

func _budget_values() -> Array:
	var a: Dictionary=rules.actors.get(acting_id(),{})
	return [float(a.get("movement",0)),"—" if a.get("action_used",false) else "●","—" if a.get("bonus_used",false) else "●","—" if a.get("reaction_used",false) else "●"]

func _sync_positions() -> void:
	for id in rules.actors:
		var body:=token(id)
		if body:
			rules.actors[id].position=body.get_parent().to_local(body.global_position)
			if body.has_meta("combat_swimming"):
				rules.actors[id].swimming = body.get_meta("combat_swimming")

func _fit_encounter() -> void:
	if not ui.camera: return
	var points: Array[Vector3]=[]
	for id in rules.order:
		var body:=token(id)
		if body and body.is_visible_in_tree(): points.append(body.global_position)
	if points.is_empty(): return
	if not ui.camera.is_combat_group_mode: ui.camera.toggle_combat_group_view()
	var frame: Dictionary=ui.camera.calculate_encounter_frame(points,4.5)
	if ui.camera.projection==Camera3D.PROJECTION_ORTHOGONAL:
		var extent:=Vector2.ZERO
		for point in points:
			for height in [0.0,2.2]:
				var difference: Vector3=point+Vector3.UP*height-frame.target
				extent=extent.max(Vector2(absf(difference.dot(ui.camera.global_basis.x)),absf(difference.dot(ui.camera.global_basis.y))))
		var viewport:=layer.get_viewport_rect().size
		var aspect:=maxf(.25,viewport.x/maxf(1,viewport.y))
		var view_height:=maxf((extent.y+1.2)*2/.62,(extent.x+1.2)*2/(aspect*.85))
		frame.distance=clampf(view_height/(2*tan(deg_to_rad(ui.camera.fov*.5))),ui.camera.min_distance,ui.camera.max_distance)
	ui.camera.target_focus=frame.target; ui.camera.target_distance=frame.distance

func _ensure_target_visible() -> void:
	var rect:=Rect2(Vector2(40,170),layer.get_viewport_rect().size-Vector2(80,300))
	for id in rules.order:
		var body:=token(id)
		if body and not rules.actors[id].defeated and not rect.has_point(ui.camera.unproject_position(body.global_position+Vector3.UP)):
			_fit_encounter(); return

func can_move(body: Node3D) -> bool:
	if not rules.active: return true
	var id:=str(body.get_meta("combat_id",""))
	if rules.sequence.get("actor","")==id and rules.sequence.get("action","")=="magic-missile": return false
	return rules.can_step(id,0.0) and float(rules.actors[id].movement)>.001

func moved(body: Node3D,before: Vector3) -> void:
	if not rules.active: return
	var id:=str(body.get_meta("combat_id",""))
	if not rules.actors.has(id): return
	var from: Vector3=body.get_parent().to_local(before); var to: Vector3=body.get_parent().to_local(body.global_position)
	var meters:=maxf(absf(to.x-from.x),absf(to.z-from.z))
	var difficult:=bool(rules.actors[id].get("difficult",false))
	if not rules.can_step(id,meters,difficult):
		body.global_position=before; body.velocity.x=0; body.velocity.z=0
		return
	var consumed: Array[String]=[]
	if rules.pending.is_empty() and rules.actors[id].get("stance","")!="disengage":
		for other in rules.order:
			var enemy: Dictionary=rules.actors[other]
			if enemy.kind==rules.actors[id].kind or enemy.defeated or enemy.reaction_used: continue
			var key: String=other+":"+id+":"+str(rules.turn_serial)
			var old_distance:=maxf(maxf(absf(from.x-enemy.position.x),absf(from.z-enemy.position.z)),absf(from.y-enemy.position.y))
			var new_distance:=maxf(maxf(absf(to.x-enemy.position.x),absf(to.z-enemy.position.z)),absf(to.y-enemy.position.y))
			var action: Dictionary=rules.opportunity_weapon(other,id,old_distance,new_distance,_map_sight.bind(before))
			if action.is_empty(): continue
			if _movement_waivers.get(key,"")==action.id:
				consumed.append(key)
				continue
			_movement_waivers[key]=action.id
			body.global_position=before; body.velocity=Vector3.ZERO
			rules.actors[id].position=from
			rules.pending={"kind":"opportunity","owner":other,"target":id,"action_id":action.id,"label":"Sale de tu alcance · ¿usas tu reacción?","committed":true}
			refresh()
			return
	for key in consumed: _movement_waivers.erase(key)
	rules.spend_movement(id,meters,difficult)

func reaction_menu() -> void:
	if ui.current_role!="dm": return
	_clear(dialog); var list:=VBoxContainer.new(); dialog.add_child(list)
	list.add_child(ThemeKit.make_label("Desencadenante de reacción · confirma el DM",16,ThemeKit.COL_HEADING))
	var who:=OptionButton.new(); var ids: Array[String]=[]
	for id in rules.actors:
		if not rules.actors[id].defeated: ids.append(id); who.add_item(str(rules.actors[id].name))
	list.add_child(who)
	var event:=OptionButton.new(); list.add_child(event)
	for label in ["Impacto sobre el lanzador","Caída visible","Acción preparada"]: event.add_item(label)
	var target_choice:=OptionButton.new(); var target_ids: Array[String]=[]; list.add_child(target_choice)
	for id in rules.actors:
		if token(id) and token(id).is_visible_in_tree(): target_ids.append(id); target_choice.add_item(str(rules.actors[id].name))
	var spells:=OptionButton.new(); list.add_child(spells)
	var action_ids: Array[String]=[]
	var rebuild:=func():
		spells.clear(); action_ids.clear()
		if who.selected<0: return
		for action in rules.actors[ids[who.selected]].actions:
			if event.selected==2 and action.id==rules.actors[ids[who.selected]].readied_action or event.selected!=2 and action.get("actionCost","")=="reaction":
				spells.add_item(str(action.label)); action_ids.append(str(action.id))
	who.item_selected.connect(func(_index): rebuild.call()); event.item_selected.connect(func(_index): rebuild.call()); rebuild.call()
	_button(list,"Confirmar desencadenante",func():
		if who.selected<0 or spells.selected<0: return
		var reactor: String=ids[who.selected]
		var selected_action: String=action_ids[spells.selected]
		var target: String=reactor if event.selected==0 or target_choice.selected<0 else target_ids[target_choice.selected]
		var options: Dictionary={}
		if token(target) and token(reactor): options={"point":token(target).global_position,"range_point":token(reactor).get_parent().to_local(token(target).global_position)}
		if rules.react(reactor,selected_action,target,["impact","fall","ready"][event.selected],options): dialog.hide()
		else: ui.notify_mesa(rules.last_error)
		refresh()
	)
	_button(list,"Cerrar",func(): dialog.hide()); dialog.show()

func update_preview_point(point: Vector3,hovered_id: String="") -> void:
	preview_point=point; preview_target=hovered_id; preview_valid=false
	if armed.is_empty(): return
	var origin:=token(acting_id())
	if not origin: return
	var mode:=Targeting.mode(armed); var geometry:=Targeting.geometry(armed)
	var range_data: Dictionary=armed.get("range",{})
	var local_point: Vector3=origin.get_parent().to_local(point)
	var difference: Vector3=local_point-rules.actors[acting_id()].position
	if str(armed.get("id",""))=="jump":
		var hdist := Vector2(difference.x, difference.z).length()
		preview_valid = hdist >= 0.25 and hdist <= float(range_data.get("longMeters", 3.0)) + 0.15
	else:
		var meters:=maxf(maxf(absf(difference.x),absf(difference.z)),absf(difference.y))
		preview_valid=range_data.is_empty() or meters<=float(range_data.get("longMeters",range_data.get("normalMeters",1.5)))+.15
	if geometry.get("placement","")=="direction": preview_valid=Vector2(difference.x,difference.z).length()>.01
	if hovered_id.is_empty() and _can_cast_freely(): return
	if mode in ["enemy","ally","creature"]: preview_valid=preview_valid and Targeting.accepts(armed,rules.actors[acting_id()],rules.actors.get(hovered_id,{})) and not rules.actors.get(hovered_id,{}).get("dead",true)

func _preview_at(screen: Vector2) -> void:
	_aim_in_air=false
	var body: Node3D=ui.map_interaction._token_at(screen)
	if body and body.has_meta("combat_id"):
		update_preview_point(body.global_position,str(body.get_meta("combat_id"))); return
	var hit: Dictionary=ui.map_interaction._pick(screen)
	if hit.is_empty() and _can_cast_freely():
		# Intersect the cursor ray with a vertical plane through the caster.
		var camera: Camera3D=ui.camera
		var caster:=token(acting_id())
		if not caster:
			preview_valid=false
			preview_target=""
			return
		var normal:=camera.global_basis.z.slide(Vector3.UP).normalized()
		if normal.is_zero_approx(): normal=Vector3.UP
		var aim=Plane(normal,caster.global_position).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
		if aim!=null:
			_aim_in_air=true
			update_preview_point(aim)
			return
	if hit.is_empty(): preview_valid=false; preview_target=""
	else: update_preview_point(hit.position)

func _input(event: InputEvent) -> void:
	if ui==null or ui.current_role=="projector": return
	if wheel_open and wheel.visible and not dialog.visible and not ui.player_hud.modal_backdrop.visible:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _is_pointer_over_wheel(mb.position):
				if mb.is_pressed() and _wheel_items_count > _wheel_slots:
					_rotate_wheel(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventPanGesture and _is_pointer_over_wheel(wheel.get_local_mouse_position()):
			var pg := event as InputEventPanGesture
			if _wheel_items_count > _wheel_slots and absf(pg.delta.y) > 0.2:
				_rotate_wheel(-1 if pg.delta.y < 0.0 else 1)
			get_viewport().set_input_as_handled()
			return
	if armed.is_empty() or dialog.visible or ui.player_hud.modal_backdrop.visible or not rules.pending.is_empty(): return
	if event is InputEventMouseMotion:
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered and (wheel.is_ancestor_of(hovered) or action_tray.is_ancestor_of(hovered)): return
		_preview_at(event.position)

func _is_pointer_over_wheel(event_pos: Vector2 = Vector2.INF) -> bool:
	if not wheel_open or not is_instance_valid(wheel) or not wheel.visible:
		return false
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered and (hovered == wheel or wheel.is_ancestor_of(hovered)):
		return true
	var mpos := wheel.get_local_mouse_position()
	if _wheel_origin.distance_to(mpos) <= _wheel_radius + 88.0:
		return true
	if event_pos.is_finite():
		var local_ev: Vector2 = wheel.get_global_transform_with_canvas().affine_inverse() * event_pos
		if _wheel_origin.distance_to(event_pos) <= _wheel_radius + 88.0 or _wheel_origin.distance_to(local_ev) <= _wheel_radius + 88.0:
			return true
	return false

func _select_map_point(screen: Vector2) -> void:
	_preview_at(screen)
	var mode:=Targeting.mode(armed)
	if mode in ["enemy","ally","creature"]:
		if preview_target.is_empty():
			# 1. Detectar PNJ / criaturas de Pleamar bajo el cursor y registrarlas en combate D&D 5e al instante (a43f3417)
			var act_tok := token(acting_id())
			var aid := str(armed.get("id",""))
			var range_d: Dictionary = armed.get("range", {})
			var max_r := float(range_d.get("longMeters", range_d.get("normalMeters", 1.8))) + 0.35
			var pleamar_npc := _pick_pleamar_npc_at_screen(screen)
			if is_instance_valid(pleamar_npc) and act_tok:
				var cid := _ensure_pleamar_npc_registered(pleamar_npc)
				if not cid.is_empty():
					declare_target(cid, pleamar_npc.global_position)
					return
			# 2. Interacción estilo BG3: disparar armas/conjuros contra props destructibles, superficies o empujar PNJs del mapa
			var tcore := _tactical_core()
			var tenv := _tactical_env()
			if tcore and act_tok:
				if aid == "shove" and tenv and tenv.has_method("find_pleamar_npc_at_point"):
					var npc_n: Node3D = tenv.call("find_pleamar_npc_at_point", preview_point, 1.75)
					if is_instance_valid(npc_n):
						var npc_id:=_ensure_pleamar_npc_registered(npc_n)
						if not npc_id.is_empty(): declare_target(npc_id,npc_n.global_position)
					return
				var prop_hit: Dictionary = tcore.call("pick_prop_at_screen", ui.camera, screen, 56.0)
				if prop_hit.is_empty() and preview_point.is_finite():
					prop_hit = tcore.call("find_nearest_prop", preview_point, 1.55, true)
				if not prop_hit.is_empty():
					var ppos: Vector3 = prop_hit["pos"]
					var cave: Node3D=ui.main_ctrl.get_node_or_null("PleamarNpcsBuilder")
					if cave and cave.has_method("combat_sight") and cave.call("combat_sight",cave.to_local(act_tok.global_position),cave.to_local(ppos)).get("blocked",false):
						ui.notify_mesa("La roca bloquea la línea de visión.")
						return
					if rules.request_prop_attack(acting_id(),aid,str(prop_hit.id),ppos,act_tok.global_position.distance_to(ppos)):
						armed.clear()
						wheel_open=false
						refresh()
					else: ui.notify_mesa(rules.last_error)
					return
			# 3. Ataque o lanzamiento libre sobre el entorno / aire fuera de combate (incl. lanzar hacha, arco, cuerpo a cuerpo, trucos · a43f3417)
			if _can_cast_freely() and act_tok:
				if preview_valid and preview_point.is_finite():
					visuals.play({"type":"action","actor":acting_id(),"target":"","action":armed.duplicate(true),"point":preview_point,"amount":0,"options":{"free_cast":"air" if _aim_in_air else "surface"}})
					if tcore and not _aim_in_air:
						var dtype := str(armed.get("damageType",""))
						tcore.call("apply_element_at_point", preview_point, dtype, 1.45, 6, acting_id(), aid)
						if not str(act_tok.get_meta("dipped_element","")).is_empty():
							tcore.call("apply_element_at_point", preview_point, str(act_tok.get_meta("dipped_element","")), 1.45, 4, acting_id(), aid)
					_disturb_pleamar_creatures_by_noise(preview_point, 7.0, str(armed.get("label","Ataque")))
					var dist_f := act_tok.global_position.distance_to(preview_point)
					var lbl_f := str(armed.get("label","Ataque")).split("·")[0].strip_edges()
					ui.notify_mesa("⚔️ %s ejecuta %s sobre el entorno (%.1f m)." % [rules.actors.get(acting_id(),{}).get("name",acting_id()), lbl_f, dist_f])
					armed.clear(); wheel_open=false; preview_valid=false; refresh()
				else:
					ui.notify_mesa("Objetivo fuera de alcance (máx. %.1f m)." % max_r)
			return
		declare_target(preview_target,preview_point)
	elif mode in ["point","object"]:
		if not preview_valid: ui.notify_mesa("Zona fuera de alcance o sin superficie válida."); return
		if not rules.active and str(armed.get("id","")) == "burning-hands" and _tactical_core() != null:
			_tactical_core().call("apply_element_at_point", preview_point, "fuego", 2.8, 10, acting_id(), "burning-hands")
		if mode=="object" and str(action_options.get("object_label","")).strip_edges().is_empty():
			var hit: Dictionary=ui.map_interaction._pick(screen)
			var node: Node=hit.get("collider")
			while node and str(node.name).begins_with("@"): node=node.get_parent()
			action_options["object_label"]=str(node.name).replace("_"," ") if node else "Objeto señalado a la mesa"
		declare_target("",preview_point)

func _unhandled_input(event: InputEvent) -> void:
	if ui==null or ui.current_role=="projector" or dialog.visible: return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		if not selected_action_id().is_empty(): cancel_selection()
		elif wheel_open: wheel_open=false; category=""; refresh()
		get_viewport().set_input_as_handled(); return
	if armed.is_empty() or not rules.pending.is_empty() or ui.player_hud.modal_backdrop.visible: return
	if event is InputEventScreenTouch and event.pressed:
		_last_touch_msec=Time.get_ticks_msec(); _select_map_point(event.position); get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if Time.get_ticks_msec()-_last_touch_msec<250: return
		_select_map_point(event.position); get_viewport().set_input_as_handled()

func shortcut(body: Node3D,key: int) -> bool:
	var Prefs = preload("res://player/player_preferences.gd")
	var is_act: bool = Prefs.matches_key("actions_wheel", key)
	var is_sp: bool = Prefs.matches_key("spells_wheel", key)
	var is_hit: bool = Prefs.matches_key("hit_anim", key)
	if not (is_act or is_sp or is_hit): return false
	if not is_hit and body.has_meta("combat_id"):
		wheel_open=true; category="spells" if is_sp else "weapons"; page=0; scroll_offset=0; _wheel_rot_dir=0; refresh()
	return true

func add_silverfarben() -> void:
	if ui.current_role!="dm" or rules.actors.has("aoife"): return
	var origin: Node3D=ui.get_active_token_node()
	if origin==null: return
	var body: Node3D=load("res://scenes/player_token.tscn").instantiate(); body.name="SilverfarbenToken"; body.token_name="Silverfarben Hotel"; body.target_height=1.37; body.is_active_player=false; body.has_carried_light=false
	if "camera" in body: body.camera=ui.camera
	origin.get_parent().add_child(body)
	if not _place_new_token(body,origin,1.5): body.queue_free(); return
	var p:=Catalogue.profile("aoife")
	var actor: Dictionary={"id":"aoife","node_name":"SilverfarbenToken","name":"Silverfarben Hotel","kind":"player","color":Color("c6ccd9"),"archetype":"Maga enana","class_line":"Maga enana","short_desc":"Maga enana · nivel 1","level":1,"hp":p.get("maxHp",7),"hp_max":p.get("maxHp",7),"ac":p.get("armorClass",12),"speed":p.get("speedMeters",7.5),"initiative_bonus":p.get("initiativeBonus",2),"attacks":[],"spells":[],"features":[],"gear":[],"notes":"Perfil canónico de D8","abilities":{"FUE":10,"DES":14,"CON":14,"INT":14,"SAB":10,"CAR":10}}
	actor["saves"]={"int":4,"wis":2}
	actor.gear=p.get("inventory",[]).duplicate(); actor.features=p.get("sheet",{}).get("features",[]).duplicate()
	for action in Catalogue.actions("aoife"):
		var label:=str(action.label).split("·")[0].strip_edges()
		if _action_category(action) in ["spells","cantrips"]: actor.spells.append({"name":label,"detail":action.label})
		else: actor.attacks.append({"name":label,"bonus":"%+d" % int(action.get("attackBonus",0)),"damage":str(action.get("damageDice","")),"range":"%.1f m" % float(action.get("range",{}).get("normalMeters",1.5))})
	body.set_meta("inventory_input_managed",ui.ui_active)
	ui.actors.append(actor); ui.tokens_by_node[body.name]=body; ui.main_ctrl.party.append(body); rules.register(actor,Catalogue.actions("aoife"),p); body.set_meta("combat_id","aoife"); body.set_meta("combat_controller",self)
	_sync_positions(); ui.refresh_all(); refresh()

func save_local(path: String="user://combat-local.v1.save") -> void:
	if ui.current_role!="dm": return
	if ui.inventory_bridge and (ui.inventory_bridge.playing or not ui.inventory_bridge.playback.is_empty() or not ui.inventory_bridge.session.pending.is_empty()):
		ui.notify_mesa("Termina las acciones preparadas de mochila antes de guardar.")
		return
	_sync_positions()
	var state: Dictionary={"version":1,"scene":get_tree().current_scene.scene_file_path if get_tree().current_scene else "","actors":rules.actors,"order":rules.order,"active":rules.active,"initiative":rules.initiative_pending,"round":rules.round_number,"turn":rules.turn_index,"turn_serial":rules.turn_serial,"pending":rules.pending,"effects":rules.effects,"sequence":rules.sequence,"followups":rules.followups,"interrupted":rules.interrupted,"serial":rules.serial,"completed":rules.completed}
	state["visual_queue"]=rules.visual_queue
	state["character_appearance"]=get_node("CharacterAppearanceService").export_state()
	if ui.inventory_bridge: state["inventory"]=ui.inventory_bridge.export_state()
	var sheet_records: Dictionary={}
	for actor in ui.actors:
		var record: Dictionary={"ac":actor.get("ac",10),"speed":actor.get("speed",9)}
		for key in ["history","motivations","personal_notes","class_line","subclass","rules_edition"]:
			if actor.has(key): record[key]=str(actor[key])
		for key in ["level","hp","hp_max","proficiency_bonus","initiative_bonus"]:
			if actor.has(key): record[key]=int(actor[key])
		for key in ["abilities","classes","features","spells","feats","skills","skill_proficiencies","spellcasting","level_history"]:
			if actor.has(key): record[key]=actor[key].duplicate(true) if actor[key] is Dictionary or actor[key] is Array else actor[key]
		sheet_records[str(actor.id)]=record
	state["sheet_records"]=sheet_records
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_var(state,false)
		if file.get_error()==OK: ui.notify_mesa("Mesa local guardada")
		else: ui.notify_mesa("Error al escribir la mesa local")
	else: ui.notify_mesa("No se pudo abrir el guardado local")

func add_anteros() -> void:
	if ui.current_role!="dm" or rules.actors.has("anteros-temple"): return
	var origin: Node3D=ui.get_active_token_node()
	if origin==null: return
	var body: Node3D=load("res://scenes/player_token.tscn").instantiate(); body.name="AnterosToken"; body.token_name="Anteros"; body.target_height=2.1; body.is_npc=true; body.is_active_player=false; body.has_carried_light=false
	if "camera" in body: body.camera=ui.camera
	origin.get_parent().add_child(body)
	if not _place_new_token(body,origin,4.5): body.queue_free(); return
	var p:=Catalogue.profile("anteros-temple")
	var actor: Dictionary={"id":"anteros-temple","node_name":"AnterosToken","name":"Anteros","kind":"enemy","color":Color("dcad7c"),"hp":p.get("maxHp",71),"hp_max":p.get("maxHp",71),"ac":p.get("armorClass",16),"speed":p.get("speedMeters",9),"initiative_bonus":p.get("initiativeBonus",4),"revealed":true,"traits":[],"actions":[],"zone":ui.get_current_zone_display(),"summary":"Miniatura añadida explícitamente por el DM; no cambia la historia de este mapa."}
	actor.traits=p.get("traits",[]).duplicate()
	for action in Catalogue.actions("anteros-temple"): actor.actions.append(str(action.label))
	ui.enemies.append(actor); ui.tokens_by_node[body.name]=body; rules.register(actor,Catalogue.actions("anteros-temple"),p); body.set_meta("combat_id","anteros-temple"); body.set_meta("combat_controller",self)
	_sync_positions(); ui.refresh_all(); refresh()

func _place_new_token(body: CharacterBody3D,origin: Node3D,spacing: float) -> bool:
	var previous: Node3D=ui.map_interaction.selected
	ui.map_interaction.selected=body
	var offsets: Array[Vector3]=[]
	for radius in [1,2]:
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if maxi(absi(x),absi(z))==radius: offsets.append(Vector3(x,0,z)*(spacing if radius==1 else (spacing+1.5)/2.0))
	offsets.sort_custom(func(a,b): return a.length_squared()<b.length_squared())
	for step in offsets:
		var candidate: Vector3=origin.global_position+origin.get_parent().global_basis*step
		var up: Vector3=origin.get_parent().global_basis*Vector3.UP
		var query:=PhysicsRayQueryParameters3D.create(candidate+up*1.5,candidate-up*2.0,1,[body.get_rid()])
		var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.normal.dot(up.normalized())<.65: continue
		var destination: Vector3=ui.map_interaction.resolve_surface_point(hit.position,.8,1.0)
		if absf(destination.y-origin.global_position.y)>1.0 or not ui.map_interaction.can_place(body,destination): continue
		if ui.map_interaction.place_selected(hit.position):
			ui.map_interaction.selected=previous; return true
	ui.map_interaction.selected=previous; ui.notify_mesa("No hay espacio libre cercano. Sitúa al personaje activo en una zona despejada y vuelve a añadir la miniatura."); return false

func restore_local(path: String="user://combat-local.v1.save") -> void:
	if ui.current_role!="dm": return
	if ui.inventory_bridge and ui.inventory_bridge.playing:
		ui.notify_mesa("Espera a que termine la animación de mochila antes de cargar.")
		return
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>4000000: return
	var value=file.get_var(false)
	if not value is Dictionary or value.get("version",0)!=1: ui.notify_mesa("Guardado de combate no válido"); return
	if get_tree().current_scene and value.get("scene","")!=get_tree().current_scene.scene_file_path: ui.notify_mesa("Ese combate pertenece a otra escena"); return
	for id in value.actors:
		if not rules.actors.has(id): ui.notify_mesa("Falta una ficha de esta sesión; no se ha restaurado"); return
	if value.has("inventory") and (not ui.inventory_bridge or not ui.inventory_bridge.supports_state(value.inventory)):
		ui.notify_mesa("El inventario guardado no corresponde a esta mesa.")
		return
	rules.actors=value.actors; rules.order.assign(value.order); rules.active=value.active; rules.initiative_pending=value.initiative; rules.round_number=value.round; rules.turn_index=value.turn; rules.turn_serial=value.turn_serial; rules.pending=value.pending; rules.effects.assign(value.effects); rules.sequence=value.sequence; rules.followups.assign(value.followups); rules.serial=value.serial; rules.completed=value.completed
	_opening.clear()
	_movement_waivers.clear()
	_dm_history.clear()
	rules.interrupted=value.get("interrupted",{})
	rules.visual_queue.assign(value.get("visual_queue",[]))
	for id in rules.actors:
		var body:=token(id)
		if body: body.position=rules.actors[id].position; body.velocity=Vector3.ZERO
	if value.has("character_appearance"): get_node("CharacterAppearanceService").restore_state(value.get("character_appearance",{}))
	if value.has("inventory"): ui.inventory_bridge.restore_state(value.inventory)
	var records: Dictionary=value.get("sheet_records",{})
	for actor in ui.actors:
		var id=str(actor.id)
		if not records.get(id) is Dictionary: continue
		var record: Dictionary=records[id]
		if record.get("ac") is int: actor.ac=record.ac
		if record.get("speed") is float or record.get("speed") is int: actor.speed=record.speed
		for key in ["history","motivations","personal_notes","class_line","subclass","rules_edition"]:
			if record.has(key): actor[key]=str(record[key])
			elif key in ["history","motivations","personal_notes","subclass","rules_edition"]: actor.erase(key)
		for key in ["level","hp","hp_max","proficiency_bonus","initiative_bonus"]:
			if record.has(key): actor[key]=int(record[key])
		for key in ["abilities","classes","features","spells","feats","skills","skill_proficiencies","spellcasting","level_history"]:
			if record.has(key): actor[key]=record[key].duplicate(true) if record[key] is Dictionary or record[key] is Array else record[key]
			elif key in ["classes","feats","skill_proficiencies","spellcasting","level_history"]: actor.erase(key)
	ui.refresh_all(); refresh(); ui.notify_mesa("Mesa local restaurada")

# ==============================================================================
# REGLAS D&D 5e DE ATAQUE FUERA DE COMBATE / SORPRESA + ACCIONES BG3 (a43f3417 / 080951fc)
# ==============================================================================

func _pick_pleamar_npc_at_screen(screen: Vector2) -> Node3D:
	if ui == null or ui.main_ctrl == null or ui.camera == null:
		return null
	var npcs_b: Node = ui.main_ctrl.get_node_or_null("PleamarNpcsBuilder")
	if not is_instance_valid(npcs_b):
		return null
	var spawned_v = npcs_b.get("spawned_npcs")
	if not (spawned_v is Dictionary):
		return null
	var best_n: Node3D = null
	var best_px := 72.0
	for k in (spawned_v as Dictionary):
		var entry: Dictionary = (spawned_v as Dictionary)[k]
		var node := entry.get("node") as Node3D
		if not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var h_m := clampf(float(entry.get("height_m", 1.2)), 0.45, 2.8)
		var center := node.global_position + Vector3(0.0, h_m * 0.52, 0.0)
		if ui.camera.is_position_behind(center):
			continue
		var sp: Vector2 = ui.camera.unproject_position(center)
		var px: float = sp.distance_to(screen)
		if px < best_px:
			best_px = px
			best_n = node
	return best_n

func _pleamar_npc_statblock(npc_name: String, label: String, faction: String) -> Dictionary:
	var nlow := (npc_name + " " + label).to_lower()
	if nlow.contains("octopus") or nlow.contains("pulpo"):
		var blow := Catalogue.weapon("octo-tentacle","Tentáculos",5,"1d8",3,"contundente",4.5)
		blow.range.kind = "melee"
		blow["presentation"] = "tentacle"
		return {"ac":11,"hp":52,"speed":1.5,"init":1,"pp":8,"atk":[blow],
			"abilities":{"FUE":17,"DES":13,"CON":13,"INT":2,"SAB":6,"CAR":1},
			"conditionImmunities":["asustada","cegada","hechizada","paralizada","asustado","cegado","hechizado","paralizado"],
			"ruleTraits":{"swimSpeedMeters":15.0,"blindsightMeters":9.0,"blindBeyond":true,
				"waterBreathing":true,"holdBreathSeconds":3600,"excludedActions":["grapple","drink-potion","stabilize","influence"]}}
	if nlow.contains("violet") or nlow.contains("violeta"):
		return {"ac": 5, "hp": 18, "speed": 1.5, "init": -5, "pp": 6, "atk": [Catalogue.weapon("violet-touch","Toque putrefacto",2,"1d8",0,"necrótico",3.0)]}
	if nlow.contains("stirge") or nlow.contains("estirge"):
		return {"ac": 14, "hp": 2, "speed": 12.0, "init": 3, "pp": 9, "atk": [Catalogue.weapon("stirge-drain","Drenar sangre",5,"1d4",3,"perforante",1.5)]}
	if nlow.contains("fumedrake") or nlow.contains("draco"):
		return {"ac": 12, "hp": 22, "speed": 9.0, "init": 2, "pp": 10, "atk": [Catalogue.weapon("drake-bite","Mordisco sulfúrico",4,"1d4",2,"fuego",1.5)]}
	if nlow.contains("firesnake") or nlow.contains("serpiente"):
		return {"ac": 14, "hp": 22, "speed": 9.0, "init": 2, "pp": 10, "atk": [Catalogue.weapon("snake-bite","Mordisco ardiente",3,"1d4",1,"fuego",1.5)]}
	var king := nlow.contains("sinensa")
	var sprout := nlow.contains("sprout") or nlow.contains("brote")
	var fist := Catalogue.weapon("sprout-fist" if sprout else "myconid-fist","Puñetazo",3 if king else (1 if sprout else 2),"3d4" if king else ("1d4" if sprout else "2d4"),1 if king else (-1 if sprout else 0),"contundente",1.5)
	fist.secondaryDamage={"damageDice":"1d4" if sprout else "2d4","damageType":"veneno"}
	var radius := 9 if king else (3 if sprout else 6)
	var rapport := {"radius":radius,"id":"myconid-rapport","label":"Esporas de la comprensión · %d m" % radius,"resolution":"guided","target_mode":"self","guidance":"Radio %d m, incluso tras esquinas. INT 2 o más, salvo autómatas, elementales y muertos vivientes. Telepatía entre afectados a 9 m durante 1 h." % radius}
	var actions := [fist,rapport]
	var resources := {}
	if sprout:
		rapport.resource={"id":"rapport"}
		resources.rapport={"current":3,"max":3}
	else:
		var spores := {"id":"myconid-hallucination" if king else "myconid-pacify","label":"Esporas alucinógenas" if king else "Esporas pacificadoras","target_mode":"creature","range":{"kind":"melee","normalMeters":1.5},"save":{"ability":"con","dc":12 if king else 11,"turnConditions":["envenenada","incapacitada"] if king else ["aturdida"]},"requiresSight":true}
		actions.append(spores)
		if king:
			var multi := fist.duplicate(true)
			multi.merge({"id":"sinensa-multi","label":"Ataque múltiple · puñetazo y esporas","attackCount":2,"followUpActionId":spores.id},true)
			actions.push_front(multi)
		else:
			spores.resource={"id":"pacify"}
			resources.pacify={"current":3,"max":3}
	var stats := [12,10,14,13,15,10] if king else ([8,10,10,8,11,5] if sprout else [10,10,12,10,13,7])
	return {"ac":13 if king else (10 if sprout else 12),"hp":60 if king else (7 if sprout else 22),"speed":9.0 if king else (3.0 if sprout else 6.0),"init":0,"pp":12 if king else (10 if sprout else 11),"atk":actions,"resources":resources,
		"abilities":{"FUE":stats[0],"DES":stats[1],"CON":stats[2],"INT":stats[3],"SAB":stats[4],"CAR":stats[5]},
		"ruleTraits":{"myconid":true,"darkvisionMeters":36,"distressMeters":72}}


func _ensure_pleamar_npc_registered(npc_node: Node3D) -> String:
	if not is_instance_valid(npc_node):
		return ""
	var cid := str(npc_node.get_meta("combat_id", ""))
	if not cid.is_empty() and rules.actors.has(cid):
		return cid
	cid = "pleamar_" + str(npc_node.name).to_lower()
	var label := str(npc_node.get_meta("display_name", str(npc_node.name)))
	var faction := str(npc_node.get_meta("faction", "hostile"))
	var sb := _pleamar_npc_statblock(str(npc_node.name), label, faction)
	var hp := int(sb.hp)
	if npc_node.name == &"NPC_B1_SporeOctopus":
		for entry in ui.enemies:
			if entry.get("node_name","") == str(npc_node.name):
				cid = entry.id
				hp = sb.hp if entry.hp == entry.hp_max else mini(entry.hp,sb.hp)
				break
	var actor := {
		"id": cid,
		"node_name": str(npc_node.name),
		"name": label,
		"kind": "enemy",
		"faction": faction,
		"color": Color("#d87858") if faction in ["hostile", "elemental"] else Color("#72c8a2"),
		"hp": hp,
		"hp_max": int(sb["hp"]),
		"ac": int(sb["ac"]),
		"speed": float(sb["speed"]),
		"initiative_bonus": int(sb["init"]),
		"passive_perception": int(sb["pp"]),
		"revealed": true,
		"position": npc_node.get_parent().to_local(npc_node.global_position) if npc_node.get_parent() else npc_node.global_position,
	}
	ui.tokens_by_node[str(npc_node.name)] = npc_node
	npc_node.set_meta("combat_id", cid)
	npc_node.set_meta("combat_controller", self)
	actor["abilities"] = sb.get("abilities",{})
	actor["swimming"] = npc_node.get_meta("combat_swimming",false)
	if sb.get("ruleTraits",{}).get("myconid",false):
		if faction=="sinensa" and label.to_lower().contains("inconsciente"): actor["conditions"]=["inconsciente"]
	actor["sunlight"]=npc_node.get_meta("sunlight",false)
	rules.register(actor, sb["atk"], sb)
	return cid

func _roll_enemy_initiatives() -> void:
	if ui.current_role!="dm" or not rules.initiative_pending: return
	var rng:=RandomNumberGenerator.new()
	rng.randomize()
	for pid in rules.order.duplicate():
		var a: Dictionary=rules.actors[pid]
		if a.kind=="enemy" and a.init==null:
			rules.submit_initiative(pid,_ability_die(rng,pid)+int(a.get("initiative_bonus",0)))
	_after_start()

func _request_opening(actor_id: String, victim_id: String) -> void:
	if ui.current_role=="projector" or not rules.pending.is_empty() or rules.active: return
	if not _opening.is_empty():
		ui.notify_mesa("Ya hay una propuesta de combate pendiente.")
		return
	var source:=token(actor_id)
	var victim:=token(victim_id)
	if not source or not victim or not victim.is_visible_in_tree(): return
	if not Targeting.accepts(armed,rules.actors[actor_id],rules.actors[victim_id]):
		ui.notify_mesa("Elige un objetivo válido.")
		return
	var issue: String=rules.availability(actor_id,armed)
	if not issue.is_empty():
		ui.notify_mesa(issue)
		return
	var involved: Array=[actor_id,victim_id]
	for member in ui.actors:
		var pid:=str(member.id)
		if pid in involved or not rules.actors.has(pid) or rules.actors[pid].dead: continue
		var body:=token(pid)
		if body and body.is_visible_in_tree() and body.global_position.distance_to(source.global_position)<=18.0:
			involved.append(pid)
	_opening={"actor":actor_id,"action":str(armed.id),"target":victim_id,"involved":involved,"options":action_options.duplicate(true)}
	armed.clear()
	action_options.clear()
	wheel_open=false
	preview_valid=false
	preview_target=""
	refresh()
	if ui.current_role=="dm": show_roster(involved)

func _opening_prompt() -> void:
	if _opening.is_empty() or rules.active or ui.current_role=="projector": return
	_clear(prompt)
	var list:=VBoxContainer.new()
	prompt.add_child(list)
	var dm: bool=ui.current_role=="dm"
	var own: bool=str(ui.selected_actor_id)==_opening.actor
	list.add_child(ThemeKit.make_label("Propuesta de combate" if dm else "Esperando al DM",16,ThemeKit.COL_HEADING))
	if dm or own:
		var attack: Dictionary=rules.action_for(_opening.actor,_opening.action)
		var victim: String=rules.actors[_opening.target].name if _is_known(_opening.target) else "Objetivo sin identificar"
		list.add_child(ThemeKit.make_label("%s  →  %s  ·  %s"%[rules.actors[_opening.actor].name,victim,attack.get("label","Ataque")],14,ThemeKit.COL_INK))
		list.add_child(ThemeKit.make_label("Sin gasto ni daño. Primero se decide la iniciativa.",12,ThemeKit.COL_MUTED))
	if dm: _button(list,"Elegir participantes",func(): show_roster(_opening.involved))
	if dm or own:
		_button(list,"Descartar" if dm else "Retirar propuesta",func():
			_opening.clear()
			wheel_open=true
			refresh()
		)
	prompt.show()

func _offer_opening() -> void:
	if _opening.is_empty() or not rules.active or rules.initiative_pending: return
	if rules.round_number!=1 or _opening.actor not in rules.order or _opening.target not in rules.order:
		_opening.clear()
		return
	if rules.current_id()!=_opening.actor or acting_id()!=_opening.actor or ui.current_role=="projector": return
	if rules.actors[_opening.actor].kind=="player" and ui.current_role!="player": return
	if not armed.is_empty() or not rules.pending.is_empty(): return
	var victim:=token(_opening.target)
	if not victim or not victim.is_visible_in_tree() or rules.actors[_opening.target].defeated:
		_opening.clear()
		return
	var attack: Dictionary=rules.action_for(_opening.actor,_opening.action)
	if attack.is_empty() or not rules.availability(_opening.actor,attack).is_empty():
		_opening.clear()
		return
	armed=attack.duplicate(true)
	action_options=_opening.options.duplicate(true)
	update_preview_point(victim.global_position,_opening.target)
	_opening.clear()
	wheel_open=true

func _spawn_bg3_pulse_ring(center: Vector3, max_radius: float, col: Color) -> void:
	if ui == null or ui.main_ctrl == null:
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.88
	tm.outer_radius = 1.0
	tm.rings = 28
	tm.ring_segments = 6
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = center + Vector3(0.0, 0.14, 0.0)
	ring.scale = Vector3(0.35, 0.08, 0.35)
	ui.main_ctrl.add_child(ring)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(max_radius, 0.08, max_radius), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.72)
	tw.chain().tween_callback(ring.queue_free)

func _disturb_pleamar_creatures_by_noise(world_pos: Vector3, radius_m: float, source_label: String) -> void:
	if ui == null or ui.main_ctrl == null:
		return
	var npcs_b: Node = ui.main_ctrl.get_node_or_null("PleamarNpcsBuilder")
	if is_instance_valid(npcs_b) and npcs_b.has_method("disturb_stirges_near"):
		npcs_b.call("disturb_stirges_near", world_pos, radius_m, source_label)

func _execute_bg3_dip(actor_id: String, tok: Node3D, hero_name: String) -> void:
	if not is_instance_valid(tok):
		return
	var element := ""
	var label_es := ""
	if bool(tok.get("is_torch_lit")):
		element = "fire"
		label_es = "fuego (antorcha · +1d4 fuego · 3 turnos)"
	var tcore := _tactical_core()
	if element.is_empty() and tcore and tcore.has_method("find_surfaces_near"):
		var surfs: Array = tcore.call("find_surfaces_near", tok.global_position, 2.8)
		for s_d in surfs:
			var sk := str(s_d.get("kind", ""))
			if sk in ["fire", "embers"]:
				element = "fire"; label_es = "fuego (superficie · +1d4 fuego · 3 turnos)"; break
			elif sk in ["spore_cloud", "blight_spores", "web_slime"]:
				element = "poison"; label_es = "esporas tóxicas (+1d4 veneno · 3 turnos)"; break
	if element.is_empty():
		ui.notify_mesa("🔥 Imbuir arma (BG3): acércate a fuego/esporas o enciende tu antorcha [V] primero.")
		return
	tok.set_meta("dipped_element", element)
	tok.set_meta("dipped_until_msec", Time.get_ticks_msec() + 18000)
	if tok.has_method("play_action_animation"):
		tok.play_action_animation("crouch_work", 0.55)
	if is_instance_valid(visuals):
		visuals.play_explore_cue("dip-weapon", tok.global_position, Vector3.INF, Color(1.0, 0.45, 0.12, 0.95) if element == "fire" else Color(0.55, 0.95, 0.25, 0.95))
	ui.notify_mesa("🔥 %s imbuye su arma en %s." % [hero_name, label_es])

func _execute_bg3_search(actor_id: String, tok: Node3D, hero_name: String) -> void:
	if not is_instance_valid(tok):
		return
	if tok.has_method("play_action_animation"):
		tok.play_action_animation("interact", 0.55)
	if is_instance_valid(visuals):
		visuals.play_explore_cue("search", tok.global_position)
	var rng_s := RandomNumberGenerator.new()
	rng_s.randomize()
	var sab := int(_actor_profile_dict(actor_id).get("abilities", {}).get("SAB", 12))
	var mod := floori(float(sab - 10) / 2.0) + (2 if actor_id in ["mia", "mike"] else 0)
	var d20 := _ability_die(rng_s, actor_id)
	var total := d20 + mod
	var findings: Array[String] = []
	if ui.main_ctrl:
		var inter: Node = ui.main_ctrl.get_node_or_null("PleamarInteractablesController")
		if is_instance_valid(inter) and inter.get("interactables") is Dictionary:
			var imap: Dictionary = inter.get("interactables")
			for iid in imap:
				var it: Dictionary = imap[iid]
				var ip: Vector3 = it.get("pos", Vector3.INF)
				if ip.is_finite() and ip.distance_to(tok.global_position) <= 8.5:
					findings.append(str(it.get("title", iid)))
	var found_txt := " · Detecta: %s" % ", ".join(findings.slice(0, 3)) if not findings.is_empty() else " · Sin mecanismos ni trampas ocultas a 7,5 m."
	ui.notify_mesa("👁️ %s inspecciona el entorno (Percepción %d%+d = %d)%s" % [hero_name, d20, mod, total, found_txt])

func _execute_bg3_light_cantrip(tok: Node3D, hero_name: String) -> void:
	if not is_instance_valid(tok):
		return
	var active_now := not bool(tok.get_meta("light_cantrip_active", false))
	tok.set_meta("light_cantrip_active", active_now)
	var lamp := tok.get_node_or_null("LightCantripOmni") as OmniLight3D
	if active_now:
		if not is_instance_valid(lamp):
			lamp = OmniLight3D.new()
			lamp.name = "LightCantripOmni"
			lamp.light_color = Color(1.0, 0.94, 0.78)
			lamp.omni_range = 12.0
			lamp.omni_attenuation = 1.15
			lamp.light_energy = 2.4
			lamp.shadow_enabled = false
			lamp.position = Vector3(0.0, 1.55, 0.0)
			tok.add_child(lamp)
		lamp.visible = true
		if tok.has_method("play_action_animation"): tok.play_action_animation("spell", 0.62)
		if is_instance_valid(visuals): visuals.play_explore_cue("light-cantrip", tok.global_position)
		ui.notify_mesa("☀️ %s lanza Luz (Truco): 6 m luz brillante + 6 m penumbra (sin gastar antorcha)." % hero_name)
	else:
		if is_instance_valid(lamp):
			lamp.visible = false
		if is_instance_valid(visuals): visuals.play_basic_sfx("prestidigitation")
		ui.notify_mesa("🌑 %s extingue el truco Luz." % hero_name)

func _execute_bg3_detect_magic(tok: Node3D, hero_name: String) -> void:
	if not is_instance_valid(tok):
		return
	if tok.has_method("play_action_animation"):
		tok.play_action_animation("spell", 0.72)
	if is_instance_valid(visuals):
		visuals.play_explore_cue("detect-magic", tok.global_position)
	ui.notify_mesa("🔮 %s concentra Detectar magia (9 m): resuenan auras elementales, bioluminiscencia y cristales volcánicos." % hero_name)

func _execute_bg3_rogue_skill(actor_id: String, tok: Node3D, hero_name: String, kind: String) -> void:
	if not is_instance_valid(tok):
		return
	if tok.has_method("play_action_animation"):
		tok.play_action_animation("crouch_work" if kind != "sleight-of-hand" else "interact", 0.6)
	if is_instance_valid(visuals):
		visuals.play_explore_cue(kind, tok.global_position)
	var rng_r := RandomNumberGenerator.new()
	rng_r.randomize()
	var des := int(_actor_profile_dict(actor_id).get("abilities", {}).get("DES", 14))
	var mod := floori(float(des - 10) / 2.0) + (4 if actor_id in ["maria", "trinity"] else 0)
	var d20 := _ability_die(rng_r, actor_id)
	var verb := "Herramientas de ladrón (Forzar cerradura)" if kind == "pick-lock" else ("Desarmar trampa" if kind == "disarm-trap" else "Juego de manos")
	ui.notify_mesa("🗝️ %s realiza %s: %d%+d = %d." % [hero_name, verb, d20, mod, d20 + mod])

func _execute_bg3_short_rest(actor_id: String, tok: Node3D, hero_name: String) -> void:
	if rules.active:
		ui.notify_mesa("No puedes hacer un Descanso corto en pleno combate.")
		return
	var a: Dictionary = rules.actors.get(actor_id, {})
	if a.is_empty():
		return
	var con_s := int(_actor_profile_dict(actor_id).get("abilities", {}).get("CON", 12))
	var heal := maxi(2, 5 + floori(float(con_s - 10) / 2.0))
	a["hp"] = mini(int(a.get("hp_max", 10)), int(a.get("hp", 10)) + heal)
	if actor_id == "mike" and a.get("resources", {}).has("spell-slot-1"):
		var slot: Dictionary = a["resources"]["spell-slot-1"]
		slot["current"] = mini(int(slot.get("max", 2)), int(slot.get("current", 0)) + 1)
	if ui.has_method("advance_clock_seconds"):
		ui.advance_clock_seconds(3600)
	if is_instance_valid(tok) and is_instance_valid(visuals):
		visuals.play_explore_cue("short-rest", tok.global_position)
	_sync_ui_state()
	ui.refresh_all()
	ui.notify_mesa("⛺ %s completa un Descanso corto (1 h): recupera +%d PG%s." % [hero_name, heal, " y 1 espacio de conjuro (Recuperación arcana)" if actor_id == "mike" else ""])
