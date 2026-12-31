class_name PecioDestructionHud
extends CanvasLayer

# Overlay pasivo (sin botones extra ni atajos propios) integrado con la Rueda de Acciones:
# - TargetAimPill: solo aparece al apuntar con una acción armada de la rueda hacia una
#   estructura del barco (puerta, mástil, obenques, tablón débil, claraboya, velas, fuego).
# - DiceRollBanner: muestra la tirada d20 + mod vs CD y el resultado físico de la acción.
# - 100% MOUSE_FILTER_IGNORE para no interferir jamás con la interfaz ni la rueda.

const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

var _aim_panel: PanelContainer
var _title_lbl: Label
var _state_chip: Label
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _effect_lbl: Label
var _hint_lbl: Label

var _roll_panel: PanelContainer
var _roll_die_lbl: Label
var _roll_title_lbl: Label
var _roll_math_lbl: Label
var _roll_outcome_lbl: Label
var _roll_verdict_lbl: Label
var _roll_tween: Tween
var _roll_timer: float = 0.0
var _current_ctx_key: String = ""

func _ready() -> void:
	name = "PecioDestructionHud"
	layer = 14
	_build_aim_pill()
	_build_roll_banner()

func _build_aim_pill() -> void:
	_aim_panel = PanelContainer.new()
	_aim_panel.name = "TargetAimPill"
	_aim_panel.visible = false
	_aim_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(
		Color(0.032, 0.072, 0.088, 0.92),
		Color(0.824, 0.678, 0.388, 0.86),
		11, 14, 9, 1
	))
	_aim_panel.anchor_left = 0.5
	_aim_panel.anchor_right = 0.5
	_aim_panel.anchor_top = 1.0
	_aim_panel.anchor_bottom = 1.0
	_aim_panel.offset_left = -215.0
	_aim_panel.offset_right = 215.0
	_aim_panel.offset_top = -176.0
	_aim_panel.offset_bottom = -78.0
	add_child(_aim_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 5)
	_aim_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_override("font", ThemeKit.get_title_font())
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", ThemeKit.COL_GOLD_BRIGHT)
	_title_lbl.clip_text = true
	header.add_child(_title_lbl)

	var chip_box := PanelContainer.new()
	chip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_box.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(
		Color(0.08, 0.17, 0.20, 0.95), ThemeKit.COL_BORDER, 7, 8, 2, 1
	))
	header.add_child(chip_box)
	_state_chip = Label.new()
	_state_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_chip.add_theme_font_override("font", ThemeKit.get_body_font(true))
	_state_chip.add_theme_font_size_override("font_size", 11)
	_state_chip.add_theme_color_override("font_color", ThemeKit.COL_INK)
	chip_box.add_child(_state_chip)

	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	vbox.add_child(hp_row)

	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 8)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.04, 0.08, 0.10, 0.95)
	bg_sb.border_color = ThemeKit.COL_BORDER_SOFT
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("background", bg_sb)
	var fg_sb := StyleBoxFlat.new()
	fg_sb.bg_color = ThemeKit.COL_GREEN
	fg_sb.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("fill", fg_sb)
	hp_row.add_child(_hp_bar)

	_hp_lbl = Label.new()
	_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_lbl.add_theme_font_override("font", ThemeKit.get_body_font(true))
	_hp_lbl.add_theme_font_size_override("font_size", 12)
	_hp_lbl.add_theme_color_override("font_color", ThemeKit.COL_MUTED)
	hp_row.add_child(_hp_lbl)

	_effect_lbl = Label.new()
	_effect_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect_lbl.add_theme_font_override("font", ThemeKit.get_body_font(true))
	_effect_lbl.add_theme_font_size_override("font_size", 12)
	_effect_lbl.add_theme_color_override("font_color", ThemeKit.COL_HEADING)
	_effect_lbl.clip_text = true
	vbox.add_child(_effect_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl.add_theme_font_override("font", ThemeKit.get_body_font(false, false))
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	_hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.82, 0.94))
	_hint_lbl.clip_text = true
	vbox.add_child(_hint_lbl)

func _build_roll_banner() -> void:
	_roll_panel = PanelContainer.new()
	_roll_panel.name = "DiceRollBanner"
	_roll_panel.visible = false
	_roll_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(
		Color(0.035, 0.075, 0.095, 0.96),
		ThemeKit.COL_GOLD,
		12, 16, 10, 2
	))
	_roll_panel.anchor_left = 0.5
	_roll_panel.anchor_right = 0.5
	_roll_panel.anchor_top = 0.0
	_roll_panel.anchor_bottom = 0.0
	_roll_panel.offset_left = -228.0
	_roll_panel.offset_right = 228.0
	_roll_panel.offset_top = 88.0
	_roll_panel.offset_bottom = 166.0
	add_child(_roll_panel)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 14)
	_roll_panel.add_child(hbox)

	var die_box := PanelContainer.new()
	die_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	die_box.custom_minimum_size = Vector2(54, 54)
	die_box.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(
		Color(0.16, 0.12, 0.06, 0.98), ThemeKit.COL_GOLD_BRIGHT, 10, 6, 4, 2
	))
	hbox.add_child(die_box)

	_roll_die_lbl = Label.new()
	_roll_die_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_die_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roll_die_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_roll_die_lbl.add_theme_font_override("font", ThemeKit.get_title_font())
	_roll_die_lbl.add_theme_font_size_override("font_size", 22)
	_roll_die_lbl.add_theme_color_override("font_color", ThemeKit.COL_GOLD_BRIGHT)
	die_box.add_child(_roll_die_lbl)

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	hbox.add_child(text_col)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_theme_constant_override("separation", 8)
	text_col.add_child(top_r)

	_roll_title_lbl = Label.new()
	_roll_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roll_title_lbl.add_theme_font_override("font", ThemeKit.get_title_font())
	_roll_title_lbl.add_theme_font_size_override("font_size", 13)
	_roll_title_lbl.add_theme_color_override("font_color", ThemeKit.COL_HEADING)
	top_r.add_child(_roll_title_lbl)

	_roll_verdict_lbl = Label.new()
	_roll_verdict_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_verdict_lbl.add_theme_font_override("font", ThemeKit.get_body_font(true))
	_roll_verdict_lbl.add_theme_font_size_override("font_size", 12)
	top_r.add_child(_roll_verdict_lbl)

	_roll_math_lbl = Label.new()
	_roll_math_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_math_lbl.add_theme_font_override("font", ThemeKit.get_body_font(true))
	_roll_math_lbl.add_theme_font_size_override("font_size", 13)
	_roll_math_lbl.add_theme_color_override("font_color", ThemeKit.COL_GOLD_BRIGHT)
	text_col.add_child(_roll_math_lbl)

	_roll_outcome_lbl = Label.new()
	_roll_outcome_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_outcome_lbl.add_theme_font_override("font", ThemeKit.get_body_font(false, false))
	_roll_outcome_lbl.add_theme_font_size_override("font_size", 12)
	_roll_outcome_lbl.add_theme_color_override("font_color", ThemeKit.COL_INK)
	text_col.add_child(_roll_outcome_lbl)

func update_context(ctx: Dictionary) -> void:
	if ctx.is_empty():
		if _aim_panel.visible:
			_aim_panel.visible = false
		_current_ctx_key = ""
		return

	_aim_panel.visible = true
	var title := str(ctx.get("title", ""))
	var state_txt := str(ctx.get("state", "Intacto"))
	var hp := int(ctx.get("hp", 0))
	var max_hp := int(ctx.get("max_hp", 0))
	var effect_txt := str(ctx.get("effect_label", ""))
	var hint := str(ctx.get("hint", ""))
	var accent: Color = ctx.get("ring_color", ThemeKit.COL_GOLD)

	var key := "%s|%s|%d|%d|%s|%s" % [title, state_txt, hp, max_hp, effect_txt, hint]
	if key == _current_ctx_key:
		return
	_current_ctx_key = key

	_title_lbl.text = title
	_state_chip.text = state_txt
	var pstyle := _aim_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if pstyle:
		pstyle.border_color = accent
	if max_hp > 0:
		_hp_bar.visible = true
		_hp_lbl.visible = true
		_hp_bar.max_value = float(max_hp)
		_hp_bar.value = float(clampi(hp, 0, max_hp))
		_hp_lbl.text = "%d/%d PG" % [maxi(0, hp), max_hp]
		var ratio := float(hp) / float(max_hp)
		var fg := _hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if fg:
			fg.bg_color = ThemeKit.COL_GREEN if ratio > 0.55 else (ThemeKit.COL_GOLD if ratio > 0.28 else ThemeKit.COL_DANGER)
	else:
		_hp_bar.visible = false
		_hp_lbl.visible = false

	_effect_lbl.visible = not effect_txt.is_empty()
	_effect_lbl.text = effect_txt
	_hint_lbl.visible = not hint.is_empty()
	_hint_lbl.text = hint

func show_roll_result(roll: Dictionary) -> void:
	if roll.is_empty():
		return
	var d20 := int(roll.get("d20", 1))
	var mod := int(roll.get("mod", 0))
	var total := int(roll.get("total", d20 + mod))
	var dc := int(roll.get("dc", 10))
	var crit := bool(roll.get("crit", false))
	var fumble := bool(roll.get("fumble", false))
	var success := bool(roll.get("success", total >= dc))
	var actor_name := str(roll.get("actor", "Héroe"))
	var action_name := str(roll.get("action", "Acción"))
	var skill := str(roll.get("skill", "Atletismo"))
	var outcome := str(roll.get("outcome", ""))
	var auto_hit := bool(roll.get("auto", false))

	_roll_die_lbl.text = "✦" if auto_hit else str(d20)
	_roll_title_lbl.text = "%s · %s" % [actor_name, action_name]
	if auto_hit:
		_roll_math_lbl.text = "Efecto directo (%s)" % skill
	else:
		var mod_str := ("+%d" % mod) if mod >= 0 else str(mod)
		var guid := int(roll.get("guidance", 0))
		var guid_str := (" + Guía(%d)" % guid) if guid > 0 else ""
		_roll_math_lbl.text = "d20(%d) %s%s = %d  vs  CD %d (%s)" % [d20, mod_str, guid_str, total, dc, skill]
	_roll_outcome_lbl.text = outcome

	var accent := ThemeKit.COL_GREEN if success else ThemeKit.COL_DANGER_TEXT
	var verdict := "¡ÉXITO!" if success else "FALLO"
	if auto_hit:
		accent = ThemeKit.COL_GOLD_BRIGHT
		verdict = "IMPACTO"
	elif crit:
		accent = ThemeKit.COL_GOLD_BRIGHT
		verdict = "¡CRÍTICO!"
	elif fumble:
		accent = Color(1.0, 0.36, 0.36, 1.0)
		verdict = "¡PIFIA!"

	_roll_verdict_lbl.text = verdict
	_roll_verdict_lbl.add_theme_color_override("font_color", accent)
	var pstyle := _roll_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if pstyle:
		pstyle.border_color = accent

	_roll_panel.visible = true
	_roll_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_roll_panel.position.y = 78.0
	_roll_timer = 4.0
	if _roll_tween and _roll_tween.is_valid():
		_roll_tween.kill()
	_roll_tween = create_tween()
	_roll_tween.set_parallel(true)
	_roll_tween.tween_property(_roll_panel, "modulate:a", 1.0, 0.16)
	_roll_tween.tween_property(_roll_panel, "position:y", 88.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if _roll_timer > 0.0:
		_roll_timer -= delta
		if _roll_timer <= 0.0:
			if _roll_tween and _roll_tween.is_valid():
				_roll_tween.kill()
			_roll_tween = create_tween()
			_roll_tween.tween_property(_roll_panel, "modulate:a", 0.0, 0.28)
			_roll_tween.tween_callback(func(): _roll_panel.visible = false)
