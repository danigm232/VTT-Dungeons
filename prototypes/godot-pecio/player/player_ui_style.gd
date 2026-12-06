extends RefCounted
## Unified artisanal RPG UI styling for Player Settings and Player Control Modals.
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

const BG_DEEP := Color("#081318")
const BG_PANEL := Color("#0c1a20")
const BG_HEADER := Color("#071015")
const BG_CARD := Color("#11232a")
const BG_CARD_ALT := Color("#0e1e24")
const BG_INPUT := Color("#09161b")
const BG_HOVER := Color("#1a323b")
const BG_ACTIVE := Color("#47371b")
const EDGE_SOFT := Color("#294148")
const EDGE_MAIN := Color("#42616a")
const GOLD := Color("#d8b468")
const GOLD_HI := Color("#f5dd9b")
const INK := Color("#f0e9db")
const MUTED := Color("#9fb0ab")
const SUCCESS := Color("#63be89")
const DANGER := Color("#e47c74")
const DANGER_BG := Color("#3a181a")

static var _cache: Dictionary = {}

static func title_font() -> Font:
	return ThemeKit.get_title_font()

static func body_font(bold: bool = false) -> Font:
	var key := "cp_bold" if bold else "cp_reg"
	if _cache.has(key):
		return _cache[key]
	var cp_path := "res://character_sheet/fonts/CrimsonPro.ttf"
	if FileAccess.file_exists(cp_path):
		var bytes := FileAccess.get_file_as_bytes(cp_path)
		if not bytes.is_empty():
			var base_f := FontFile.new()
			base_f.data = bytes
			var reg := FontVariation.new()
			reg.base_font = base_f
			reg.variation_opentype = {1936486004: 540}
			var bld := FontVariation.new()
			bld.base_font = base_f
			bld.variation_opentype = {1936486004: 720}
			_cache["cp_reg"] = reg
			_cache["cp_bold"] = bld
			return _cache[key]
	return ThemeKit.get_body_font(bold)

static func icon(id: String) -> Texture2D:
	var key := "ico_" + id
	if _cache.has(key):
		return _cache[key]
	var path := "res://dm_style/icons/" + id + ".svg"
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	img.load_svg_from_string(FileAccess.get_file_as_string(path))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

static func glyph(id: String, pixels: int = 18, tint: Color = GOLD) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(pixels, pixels)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = tint
	return tr

static func _flat(bg: Color, border: Color, px: int = 10, py: int = 6, r: int = 7, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb

static func _toggle_icon(checked: bool) -> Texture2D:
	var key := "ptog_" + ("on" if checked else "off")
	if _cache.has(key):
		return _cache[key]
	var track := "#47371b" if checked else "#071015"
	var border := "#e2bf79" if checked else "#3b565e"
	var knob := "#f7e3ab" if checked else "#809490"
	var kx := "29" if checked else "11"
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="22" viewBox="0 0 40 22">' + \
		'<rect x="1" y="2" width="38" height="18" rx="9" fill="%s" stroke="%s" stroke-width="1.4"/>' % [track, border] + \
		'<circle cx="%s" cy="11" r="6.2" fill="%s"/>' % [kx, knob] + \
		'</svg>'
	var img := Image.new()
	img.load_svg_from_string(svg)
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

static func _slider_grabber() -> Texture2D:
	if _cache.has("pslider"):
		return _cache["pslider"]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="22" viewBox="0 0 18 22">' + \
		'<path d="M9 1 17 7v8l-8 6-8-6V7Z" fill="#09161b" stroke="#e2bf79" stroke-width="1.4"/>' + \
		'<path d="m9 5 4 6-4 6-4-6 4-6Z" fill="#f5dd9b"/></svg>'
	var img := Image.new()
	img.load_svg_from_string(svg)
	_cache["pslider"] = ImageTexture.create_from_image(img)
	return _cache["pslider"]

static func _chevron() -> Texture2D:
	if _cache.has("pchev"):
		return _cache["pchev"]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">' + \
		'<path d="m4 6 4 4 4-4" fill="none" stroke="#e2bf79" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	var img := Image.new()
	img.load_svg_from_string(svg)
	_cache["pchev"] = ImageTexture.create_from_image(img)
	return _cache["pchev"]

static func popup_theme() -> Theme:
	if _cache.has("ppopup"):
		return _cache["ppopup"]
	var t := Theme.new()
	t.default_font = body_font(false)
	t.default_font_size = 14
	var panel := _flat(BG_PANEL, GOLD, 10, 8, 7, 1)
	panel.shadow_color = Color(0, 0, 0, 0.48)
	panel.shadow_size = 10
	t.set_stylebox("panel", "PopupMenu", panel)
	t.set_stylebox("hover", "PopupMenu", _flat(BG_ACTIVE, GOLD, 8, 5, 5, 1))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", GOLD_HI)
	t.set_color("font_disabled_color", "PopupMenu", MUTED)
	_cache["ppopup"] = t
	return t

class BackdropFrame extends Node2D:
	var header_h: float = 0.0

	func _draw() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var s := p.size
		if s.x < 16.0 or s.y < 16.0:
			return
		if header_h > 4.0 and header_h < s.y - 6.0:
			draw_rect(Rect2(Vector2(2, 2), Vector2(s.x - 4, header_h)), Color(BG_HEADER.r, BG_HEADER.g, BG_HEADER.b, 0.94), true)

class OrnamentFrame extends Node2D:
	var header_h: float = 0.0
	var compact_corners: bool = false

	func _draw() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var s := p.size
		if s.x < 16.0 or s.y < 16.0:
			return
		var r := Rect2(Vector2.ZERO, s)
		if header_h > 4.0 and header_h < s.y - 6.0:
			draw_line(Vector2(14, header_h + 1.5), Vector2(s.x - 14, header_h + 1.5), Color(GOLD.r, GOLD.g, GOLD.b, 0.48), 1.2, true)
			draw_line(Vector2(14, header_h + 3.0), Vector2(s.x - 14, header_h + 3.0), Color(0, 0, 0, 0.32), 1.0, true)
		# Inner golden hairline
		draw_rect(r.grow(-4.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.22), false, 1.0)
		# Refined 13px brass corner filigree
		var L := 11.0 if compact_corners else 14.0
		for entry in [[Vector2(3, 3), Vector2(1, 1)], [Vector2(s.x - 3, 3), Vector2(-1, 1)], [Vector2(3, s.y - 3), Vector2(1, -1)], [Vector2(s.x - 3, s.y - 3), Vector2(-1, -1)]]:
			var pt: Vector2 = entry[0]
			var d: Vector2 = entry[1]
			draw_polyline(PackedVector2Array([pt + Vector2(0, L) * d, pt, pt + Vector2(L, 0) * d]), Color(GOLD.r, GOLD.g, GOLD.b, 0.85), 1.5, true)
			var c := pt + Vector2(4.5, 4.5) * d
			var dm := PackedVector2Array([c + Vector2(0, -2.5), c + Vector2(2.5, 0), c + Vector2(0, 2.5), c + Vector2(-2.5, 0)])
			draw_colored_polygon(dm, Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.78))

static func decorate_modal(panel: PanelContainer, header_h: float = 52.0, pad_x: int = 20, pad_y: int = 16, compact_corners: bool = false) -> void:
	var sb := _flat(BG_PANEL, GOLD, pad_x, pad_y, 10, 1)
	sb.shadow_color = Color(0, 0, 0, 0.56)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", sb)
	var bg := panel.get_node_or_null("_PlayerBackdrop") as BackdropFrame
	if bg == null:
		bg = BackdropFrame.new()
		bg.name = "_PlayerBackdrop"
		bg.z_index = 0
		panel.add_child(bg)
		panel.resized.connect(bg.queue_redraw)
	panel.move_child(bg, 0)
	bg.header_h = header_h
	bg.queue_redraw()
	var old := panel.get_node_or_null("_PlayerOrnament") as OrnamentFrame
	if old == null:
		old = OrnamentFrame.new()
		old.name = "_PlayerOrnament"
		old.z_index = 0
		panel.add_child(old)
		panel.resized.connect(old.queue_redraw)
	panel.move_child(old, panel.get_child_count() - 1)
	old.header_h = header_h
	old.compact_corners = compact_corners
	old.queue_redraw()

static func make_section_card(parent: Control, title: String, icon_id: String = "", subtitle: String = "") -> VBoxContainer:
	var card := PanelContainer.new()
	var sb := _flat(BG_CARD, EDGE_SOFT, 14, 11, 8, 1)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	card.add_theme_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	card.add_child(vb)
	if not title.is_empty():
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 7)
		vb.add_child(hrow)
		if not icon_id.is_empty():
			hrow.add_child(glyph(icon_id, 16, GOLD))
		var lbl := Label.new()
		lbl.text = title.to_upper()
		lbl.add_theme_font_override("font", title_font())
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", GOLD)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(lbl)
		var sep := HSeparator.new()
		var sl := StyleBoxLine.new()
		sl.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.24)
		sl.thickness = 1
		sep.add_theme_stylebox_override("separator", sl)
		vb.add_child(sep)
	if not subtitle.is_empty():
		var sub := make_label(subtitle, 13, MUTED)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sub)
	return vb

static func make_label(text: String, size_px: int = 14, col: Color = INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", body_font(bold))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l

static func make_value_pill(text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_override("font", body_font(true))
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", GOLD_HI)
	return l

static func style_option(opt: OptionButton) -> OptionButton:
	opt.custom_minimum_size.y = 36
	opt.add_theme_font_override("font", body_font(false))
	opt.add_theme_font_size_override("font_size", 14)
	opt.add_theme_stylebox_override("normal", _flat(BG_INPUT, EDGE_MAIN, 12, 6, 7, 1))
	opt.add_theme_stylebox_override("hover", _flat(BG_HOVER, GOLD, 12, 6, 7, 1))
	opt.add_theme_stylebox_override("pressed", _flat(BG_ACTIVE, GOLD_HI, 12, 6, 7, 1))
	opt.add_theme_stylebox_override("focus", _flat(BG_HOVER, GOLD_HI, 12, 6, 7, 2))
	opt.add_theme_stylebox_override("disabled", _flat(BG_DEEP, EDGE_SOFT, 12, 6, 7, 1))
	for ck in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		opt.add_theme_color_override(ck, INK)
	opt.add_theme_color_override("font_disabled_color", MUTED)
	opt.add_theme_icon_override("arrow", _chevron())
	opt.get_popup().theme = popup_theme()
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return opt

static func style_slider(slider: HSlider) -> HSlider:
	slider.custom_minimum_size.y = maxf(slider.custom_minimum_size.y, 24.0)
	slider.add_theme_stylebox_override("slider", _flat(BG_DEEP, EDGE_MAIN, 0, 3, 4, 1))
	slider.add_theme_stylebox_override("grabber_area", _flat(GOLD, GOLD, 0, 3, 4, 0))
	slider.add_theme_stylebox_override("grabber_area_highlight", _flat(GOLD_HI, GOLD_HI, 0, 3, 4, 0))
	var g := _slider_grabber()
	for st in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(st, g)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return slider

static func style_check(chk: CheckButton) -> CheckButton:
	chk.custom_minimum_size.y = 38
	chk.add_theme_font_override("font", body_font(false))
	chk.add_theme_font_size_override("font_size", 14)
	var off_box := _flat(BG_CARD_ALT, EDGE_SOFT, 12, 6, 7, 1)
	var on_box := _flat(BG_HOVER, GOLD, 12, 6, 7, 1)
	on_box.border_width_left = 3
	chk.add_theme_stylebox_override("normal", off_box)
	chk.add_theme_stylebox_override("hover", _flat(BG_HOVER, EDGE_MAIN, 12, 6, 7, 1))
	chk.add_theme_stylebox_override("pressed", on_box)
	chk.add_theme_stylebox_override("hover_pressed", on_box)
	chk.add_theme_stylebox_override("focus", _flat(BG_HOVER, GOLD_HI, 12, 6, 7, 2))
	chk.add_theme_stylebox_override("disabled", _flat(BG_DEEP, EDGE_SOFT, 12, 6, 7, 1))
	for ck in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		chk.add_theme_color_override(ck, INK)
	chk.add_theme_color_override("font_disabled_color", MUTED)
	chk.add_theme_icon_override("checked", _toggle_icon(true))
	chk.add_theme_icon_override("unchecked", _toggle_icon(false))
	chk.add_theme_icon_override("checked_disabled", _toggle_icon(true))
	chk.add_theme_icon_override("unchecked_disabled", _toggle_icon(false))
	chk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return chk

static func style_color_picker(cpb: ColorPickerButton) -> ColorPickerButton:
	cpb.custom_minimum_size = Vector2(104, 32)
	cpb.add_theme_stylebox_override("normal", _flat(BG_INPUT, GOLD, 4, 4, 6, 1))
	cpb.add_theme_stylebox_override("hover", _flat(BG_HOVER, GOLD_HI, 4, 4, 6, 2))
	cpb.add_theme_stylebox_override("pressed", _flat(BG_ACTIVE, GOLD_HI, 4, 4, 6, 2))
	cpb.add_theme_stylebox_override("disabled", _flat(BG_DEEP, EDGE_SOFT, 4, 4, 6, 1))
	cpb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return cpb

static func style_line_edit(le: LineEdit) -> LineEdit:
	le.custom_minimum_size.y = 34
	le.add_theme_font_override("font", body_font(false))
	le.add_theme_font_size_override("font_size", 14)
	le.add_theme_stylebox_override("normal", _flat(BG_INPUT, EDGE_MAIN, 10, 6, 7, 1))
	le.add_theme_stylebox_override("focus", _flat(BG_INPUT, GOLD_HI, 10, 6, 7, 2))
	le.add_theme_color_override("font_color", INK)
	le.add_theme_color_override("font_placeholder_color", MUTED)
	return le

static func style_spinbox(spin: SpinBox) -> SpinBox:
	spin.custom_minimum_size.y = 36
	var le := spin.get_line_edit()
	if le:
		style_line_edit(le)
		le.alignment = HORIZONTAL_ALIGNMENT_CENTER
		le.add_theme_font_override("font", body_font(true))
		le.add_theme_font_size_override("font_size", 16)
	return spin

static func style_button(btn: Button, kind: String = "secondary", icon_id: String = "") -> Button:
	btn.add_theme_font_override("font", body_font(kind in ["primary", "active", "gold_solid", "danger"]))
	btn.add_theme_font_size_override("font_size", 14)
	var bg := BG_CARD
	var hov := BG_HOVER
	var brd := EDGE_MAIN
	var fg := INK
	var bw := 1
	match kind:
		"primary", "active":
			bg = BG_ACTIVE
			hov = Color("#5d4822")
			brd = GOLD
			fg = GOLD_HI
			bw = 2
		"gold_solid":
			bg = Color("#d8b468")
			hov = Color("#f0cf82")
			brd = GOLD_HI
			fg = Color("#121a1e")
			bw = 1
		"danger":
			bg = DANGER_BG
			hov = Color("#522124")
			brd = DANGER
			fg = Color("#ffd5d2")
			bw = 1
		"ghost":
			bg = BG_HEADER
			hov = BG_HOVER
			brd = EDGE_SOFT
			fg = MUTED
	var nb := _flat(bg, brd, 12, 7, 7, bw)
	nb.shadow_color = Color(0, 0, 0, 0.22)
	nb.shadow_size = 2
	nb.shadow_offset = Vector2(0, 1)
	btn.add_theme_stylebox_override("normal", nb)
	btn.add_theme_stylebox_override("hover", _flat(hov, GOLD_HI if kind != "danger" else DANGER, 12, 7, 7, bw))
	btn.add_theme_stylebox_override("pressed", _flat(BG_ACTIVE, GOLD_HI, 12, 7, 7, bw))
	btn.add_theme_stylebox_override("focus", _flat(hov, GOLD_HI, 12, 7, 7, 2))
	btn.add_theme_stylebox_override("disabled", _flat(BG_DEEP, EDGE_SOFT, 12, 7, 7, 1))
	for ck in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(ck, fg)
	btn.add_theme_color_override("font_disabled_color", MUTED)
	btn.add_theme_color_override("icon_normal_color", fg if kind == "gold_solid" else GOLD)
	btn.add_theme_color_override("icon_hover_color", fg if kind == "gold_solid" else GOLD_HI)
	if not icon_id.is_empty():
		var tex := icon(icon_id)
		if tex:
			btn.icon = tex
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 16)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return btn

static func style_tab(btn: Button, active: bool, icon_id: String = "") -> Button:
	btn.add_theme_font_override("font", body_font(active))
	btn.add_theme_font_size_override("font_size", 14)
	var nb := _flat(BG_ACTIVE if active else BG_HEADER, GOLD if active else EDGE_SOFT, 10, 7, 7, 1)
	if active:
		nb.border_width_bottom = 3
		nb.border_color = GOLD_HI
	btn.add_theme_stylebox_override("normal", nb)
	btn.add_theme_stylebox_override("hover", _flat(BG_ACTIVE if active else BG_HOVER, GOLD, 10, 7, 7, 1))
	btn.add_theme_stylebox_override("pressed", _flat(BG_ACTIVE, GOLD_HI, 10, 7, 7, 1))
	btn.add_theme_stylebox_override("focus", _flat(BG_HOVER, GOLD_HI, 10, 7, 7, 2))
	for ck in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(ck, GOLD_HI if active else INK)
	btn.add_theme_color_override("icon_normal_color", GOLD_HI if active else MUTED)
	btn.add_theme_color_override("icon_hover_color", GOLD_HI)
	if not icon_id.is_empty() and btn.icon == null:
		var tex := icon(icon_id)
		if tex:
			btn.icon = tex
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 16)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return btn

static func style_keycap(btn: Button, capturing: bool = false) -> Button:
	btn.add_theme_font_override("font", body_font(true))
	btn.add_theme_font_size_override("font_size", 13)
	var nb := _flat(BG_ACTIVE if capturing else BG_HEADER, GOLD_HI if capturing else EDGE_MAIN, 10, 4, 6, 1)
	nb.border_width_bottom = 3
	nb.shadow_color = Color(0, 0, 0, 0.30)
	nb.shadow_size = 2
	nb.shadow_offset = Vector2(0, 1)
	var hb := _flat(BG_ACTIVE if capturing else BG_HOVER, GOLD_HI, 10, 4, 6, 1)
	hb.border_width_bottom = 3
	btn.add_theme_stylebox_override("normal", nb)
	btn.add_theme_stylebox_override("hover", hb)
	btn.add_theme_stylebox_override("pressed", _flat(BG_ACTIVE, GOLD_HI, 10, 5, 6, 1))
	btn.add_theme_stylebox_override("focus", hb)
	for ck in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(ck, GOLD_HI if capturing else INK)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return btn

static func make_keycap_badge(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _flat(BG_HEADER, EDGE_MAIN, 8, 2, 5, 1)
	sb.border_width_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := make_label(text, 12, GOLD_HI, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

static func style_hp_bar(bar: ProgressBar, current: float, maximum: float) -> ProgressBar:
	bar.min_value = 0.0
	bar.max_value = 100.0
	var ratio := current / maxf(1.0, maximum)
	bar.value = clampf(ratio * 100.0, 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12.0
	bar.add_theme_stylebox_override("background", _flat(BG_DEEP, EDGE_MAIN, 0, 0, 5, 1))
	var fill_col := SUCCESS if ratio > 0.55 else (GOLD if ratio > 0.25 else DANGER)
	bar.add_theme_stylebox_override("fill", _flat(fill_col, fill_col, 0, 0, 4, 0))
	return bar
