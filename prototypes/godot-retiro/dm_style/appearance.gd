extends Node
const Palette = preload("res://dm_style/palette.gd")
const Icons = preload("res://inventory/item_catalogue.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

var hud
var ui
var style_id := "obsidian"
var heading_font: Font
var body_font: Font
var bold_font: Font
var _scheduled := false
var _force := false
var _originals: Dictionary = {}
var _generation := 0
var _icons: Dictionary = {}
var _workspace_arranged := false
var _themes: Dictionary = {}
var _style_cache: Dictionary = {}
var _sep_cache: Dictionary = {}
var _vellum_tex: Texture2D

class Backdrop extends Node2D:
	var header_bg: Color = Color("#0d1418")
	var header_h: float = 0.0
	var is_light: bool = false
	var vellum: Texture2D = null

	func _draw() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var s := p.size
		if s.x < 4.0 or s.y < 4.0:
			return
		var rect := Rect2(Vector2.ZERO, s)
		if is_light and vellum != null:
			draw_texture_rect(vellum, rect.grow(-2.0), false, Color(1.0, 0.98, 0.92, 0.30))
		if header_h > 4.0 and header_h < s.y - 4.0:
			draw_rect(Rect2(Vector2(2, 2), Vector2(maxf(2.0, s.x - 4), header_h)), Color(header_bg.r, header_bg.g, header_bg.b, 0.88 if not is_light else 0.72), true)

class Engraving extends Node2D:
	var box: StyleBoxTexture
	var mode: String = "window" # "window", "header", "dock", "rail"
	var accent: Color = Color("#e2bf79")
	var edge: Color = Color("#7f6a4a")
	var header_h: float = 0.0
	var is_light: bool = false

	func _draw() -> void:
		var p := get_parent() as Control
		if p == null:
			return
		var s := p.size
		if s.x < 4.0 or s.y < 4.0:
			return
		var rect := Rect2(Vector2.ZERO, s)
		if mode == "header":
			# Subtle top highlight & refined brass bottom molding + drop shadow
			draw_line(Vector2(0, 1), Vector2(s.x, 1), Color(accent.r, accent.g, accent.b, 0.22), 1.0)
			draw_line(Vector2(0, s.y - 2), Vector2(s.x, s.y - 2), Color(edge.r, edge.g, edge.b, 0.82), 1.2)
			draw_line(Vector2(0, s.y - 1), Vector2(s.x, s.y - 1), Color(accent.r, accent.g, accent.b, 0.48), 1.0)
			for i in range(1, 5):
				draw_line(Vector2(0, s.y + float(i)), Vector2(s.x, s.y + float(i)), Color(0, 0, 0, 0.14 * (1.0 - float(i - 1) / 4.0)), 1.0)
			# Left accent bar
			draw_rect(Rect2(Vector2(0, 4), Vector2(3, maxf(4.0, s.y - 8))), Color(accent.r, accent.g, accent.b, 0.78), true)
			return
		if mode == "rail":
			draw_line(Vector2(s.x - 1, 0), Vector2(s.x - 1, s.y), Color(edge.r, edge.g, edge.b, 0.72), 1.2)
			draw_line(Vector2(s.x - 2, 0), Vector2(s.x - 2, s.y), Color(accent.r, accent.g, accent.b, 0.16), 1.0)
			return
		if mode == "dock":
			# Sculpted pill capsule trim with side diamond accents outside button margins
			draw_line(Vector2(20, 1.5), Vector2(s.x - 20, 1.5), Color(accent.r, accent.g, accent.b, 0.34), 1.0, true)
			draw_line(Vector2(20, s.y - 1.5), Vector2(s.x - 20, s.y - 1.5), Color(accent.r, accent.g, accent.b, 0.22), 1.0, true)
			for dx in [10.0, s.x - 10.0]:
				var c := Vector2(dx, s.y * 0.5)
				var pts := PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)])
				draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.85))
			return
		# Default: "window" — hollow gold header hairline + corner filigree (never fills over content)
		if header_h > 4.0 and header_h < s.y - 4.0:
			draw_line(Vector2(14, header_h + 2.0), Vector2(s.x - 14, header_h + 2.0), Color(accent.r, accent.g, accent.b, 0.48), 1.1, true)
			draw_line(Vector2(14, header_h + 3.2), Vector2(s.x - 14, header_h + 3.2), Color(0, 0, 0, 0.22 if not is_light else 0.10), 1.0, true)
		if box:
			draw_style_box(box, rect)

func _load_fonts() -> void:
	heading_font = ThemeKit.get_title_font()
	var cp_path := "res://character_sheet/fonts/CrimsonPro.ttf"
	if FileAccess.file_exists(cp_path):
		var bytes := FileAccess.get_file_as_bytes(cp_path)
		if not bytes.is_empty():
			var base_f := FontFile.new()
			base_f.data = bytes
			var reg := FontVariation.new()
			reg.base_font = base_f
			reg.variation_opentype = {1936486004: 540} # wght 540 crisp reading weight
			var bld := FontVariation.new()
			bld.base_font = base_f
			bld.variation_opentype = {1936486004: 720} # wght 720 crisp bold
			body_font = reg
			bold_font = bld
			return
	body_font = ThemeKit.get_body_font(false)
	bold_font = ThemeKit.get_body_font(true)

func _load_vellum() -> void:
	var path := "res://character_sheet/art/foundation/vellum.jpg"
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img and not img.is_empty():
			_vellum_tex = ImageTexture.create_from_image(img)

func setup(owner_hud) -> void:
	hud = owner_hud
	ui = hud.ui
	_load_fonts()
	_load_vellum()
	var preferences := ConfigFile.new()
	if preferences.load("user://dm-appearance.cfg") == OK:
		style_id = str(preferences.get_value("appearance", "style", "obsidian"))
	if style_id not in Palette.IDS:
		style_id = "obsidian"
	ui.role_changed.connect(_on_role_changed)
	ui.get_tree().node_added.connect(_on_node_added)
	ui.get_viewport().size_changed.connect(_responsive)
	schedule_refresh(true)

func select_style(id: String, persist: bool = true) -> void:
	if id not in Palette.IDS:
		return
	style_id = id
	_style_cache.clear()
	_sep_cache.clear()
	if persist:
		var preferences := ConfigFile.new()
		preferences.set_value("appearance", "style", style_id)
		preferences.save("user://dm-appearance.cfg")
	_generation += 1
	schedule_refresh(true)
	if hud.drawer_open and hud.drawer_tab == "settings":
		hud._rebuild_drawer()

func _on_role_changed(role: String) -> void:
	if role != "dm":
		_restore_combat()
	else:
		schedule_refresh(true)

func _on_node_added(node: Node) -> void:
	if ui.current_role != "dm" or not node is Control or not is_instance_valid(hud.root):
		return
	if hud.root.is_ancestor_of(node):
		schedule_refresh()
	elif ui.combat_controller and ui.combat_controller.layer.is_ancestor_of(node):
		schedule_refresh()

func schedule_refresh(force: bool = false) -> void:
	_force = _force or force
	if _scheduled:
		return
	_scheduled = true
	_apply.call_deferred()

func _apply() -> void:
	_scheduled = false
	if not is_instance_valid(hud.root):
		return
	if not _force and ui.current_role != "dm":
		return
	var selected_theme := menu_theme()
	if ui.map_interaction and ui.map_interaction.menu:
		if ui.map_interaction.menu.theme != selected_theme:
			ui.map_interaction.menu.theme = selected_theme
	if not _workspace_arranged and is_instance_valid(hud.win_combat):
		hud.win_combat.reparent(hud.win_exploration.get_parent(), false)
		hud.win_exploration.get_parent().move_child(hud.win_combat, 1)
		_workspace_arranged = true
	_attach_combat_tools()
	_responsive()
	_walk(hud.root, false)
	if ui.current_role == "dm" and ui.combat_controller:
		_walk(ui.combat_controller.layer, true)
	if ui.current_role == "dm" and ui.role_switcher_panel:
		_walk(ui.role_switcher_panel, true)
	_force = false
	_responsive.call_deferred()
	_redraw_controls.call_deferred()
	for key in _originals.keys():
		if not is_instance_valid(_originals[key].node.get_ref()):
			_originals.erase(key)

func _redraw_controls() -> void:
	if not is_instance_valid(hud.root):
		return
	for control in hud.root.find_children("*", "Control", true, false):
		control.queue_redraw()
	hud.root.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(hud) or not is_instance_valid(hud.root) or not hud.root.visible:
		return
	if ui == null or ui.current_role != "dm":
		return
	if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and event.keycode == KEY_H:
		var focused := get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
		if hud.has_method("toggle_hud_hidden"):
			hud.toggle_hud_hidden()
			get_viewport().set_input_as_handled()

func _responsive() -> void:
	if not is_instance_valid(hud.hdr_proj_chip):
		return
	var vp: Vector2 = ui.get_viewport().get_visible_rect().size
	var width: float = vp.x
	# Keep central DmHeader band completely clear for RoleSwitcher (JUGADOR·F1 | DM·F2 | PROYECTOR·F3)
	hud.hdr_proj_chip.get_parent().visible = width >= 1560
	hud.hdr_sub_lbl.visible = width >= 1520
	hud.hdr_sub_lbl.get_parent().tooltip_text = hud.hdr_sub_lbl.text + " · " + hud.hdr_proj_chip.text
	if is_instance_valid(hud.hdr_req_chip) and is_instance_valid(hud.hdr_req_chip.get_parent()):
		hud.hdr_req_chip.get_parent().visible = width >= 1460
	if "_hdr_hide_btn" in hud and is_instance_valid(hud._hdr_hide_btn):
		hud._hdr_hide_btn.text = "Ocultar [H]" if width >= 1420 else "[H]"
	if ui.current_role == "dm" and is_instance_valid(ui.role_switcher_panel):
		ui.role_switcher_panel.offset_top = 8
	var rail := hud.root.find_child("DmSideRail", true, false) as Control
	var rail_w := 86.0
	if rail:
		rail.offset_right = rail_w
	var left_x := rail_w + 10.0
	var left_w: float = clampf(width * 0.24, 316.0, 384.0)
	var right_w: float = clampf(width * 0.295, 398.0, 464.0)
	var left_scroll := hud.root.find_child("DmLeftScroll", true, false) as Control
	if left_scroll:
		left_scroll.offset_left = left_x
		left_scroll.offset_right = left_x + left_w
		left_scroll.offset_top = 112.0
		left_scroll.offset_bottom = -78.0
	var map_wrap := hud.root.find_child("DmMapToolsWrap", true, false) as Control
	if map_wrap:
		map_wrap.offset_left = left_x
		map_wrap.offset_right = left_x + left_w
	var right_scroll := hud.root.find_child("DmRightScroll", true, false) as Control
	if right_scroll:
		right_scroll.offset_left = -(14.0 + right_w)
		right_scroll.offset_right = -14.0
		right_scroll.offset_top = 64.0
		right_scroll.offset_bottom = -78.0
	var drawer := hud.root.find_child("DmSideDrawer", true, false) as Control
	if drawer:
		drawer.offset_left = left_x
		drawer.offset_right = left_x + clampf(width * 0.255, 356.0, 412.0)
		drawer.offset_top = 64.0
		drawer.offset_bottom = -78.0
	var dock := hud.root.find_child("DmBottomDock", true, false) as Control
	if dock:
		var half: float = clampf(dock.get_combined_minimum_size().x * 0.5, 220.0, maxf(220.0, (width - 40.0) * 0.5))
		dock.offset_left = -half
		dock.offset_right = half
		dock.offset_bottom = -16.0
		dock.offset_top = -62.0

func _attach_combat_tools() -> void:
	if not ui.combat_controller:
		return
	var tools = ui.combat_controller.layer.get_node_or_null("CombatDmTools")
	if tools == null:
		return
	var parent: Control = hud.win_combat.find_child("WindowBody", true, false)
	var toggle := Button.new()
	toggle.name = "DmCombatToolsToggle"
	toggle.text = "Gestión del combate"
	toggle.set_meta("dm_icon", "sliders")
	parent.add_child(toggle)
	var shelf := VBoxContainer.new()
	shelf.name = "DmCombatToolShelf"
	parent.add_child(shelf)
	tools.reparent(shelf, false)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tools.position = Vector2.ZERO
	tools.custom_minimum_size = Vector2.ZERO
	tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.visible = true
	shelf.visible = false
	toggle.pressed.connect(func():
		shelf.visible = not shelf.visible
		toggle.set_meta("dm_active", shelf.visible)
		schedule_refresh()
	)

func _walk(node: Node, shared: bool) -> void:
	if node.is_queued_for_deletion():
		return
	if node is Control:
		if not _force and not node.visible:
			return
		if shared:
			_remember(node)
		var changed := false
		var bstate := ""
		if node is Button:
			bstate = "%s|%d|%d|%d" % [node.text, int(node.button_pressed), int(bool(node.get_meta("dm_active", false))), int(node.disabled)]
			changed = not node.has_meta("dm_normal_style") or node.get_theme_stylebox("normal") != node.get_meta("dm_normal_style") or str(node.get_meta("dm_button_state", "")) != bstate
		if _force or str(node.get_meta("dm_skin", "")) != style_id or changed:
			_style(node)
			node.set_meta("dm_skin", style_id)
			if node is Button:
				node.set_meta("dm_normal_style", node.get_theme_stylebox("normal"))
				node.set_meta("dm_button_state", bstate)
	for child in node.get_children():
		_walk(child, shared)

func _cached_flat(bg_role: String, border_role: String, pad_x: int, pad_y: int, radius: int = 6) -> StyleBoxFlat:
	var key := "%s|%s|%s|%d|%d|%d" % [style_id, bg_role, border_role, pad_x, pad_y, radius]
	if not _style_cache.has(key):
		_style_cache[key] = Palette.flat(style_id, bg_role, border_role, pad_x, pad_y, radius)
	return _style_cache[key]

func _toggle_icon(checked: bool) -> Texture2D:
	var key := "chk-%s-%s" % [style_id, "on" if checked else "off"]
	if _icons.has(key):
		return _icons[key]
	var d := Palette.data(style_id)
	var track: String = str(d.active if checked else d.header)
	var border: String = str(d.accent if checked else d.edge)
	var knob: String = str(d.accent_hi if checked else d.muted)
	var kx := "29" if checked else "11"
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="22" viewBox="0 0 40 22">' + \
		'<rect x="1" y="2" width="38" height="18" rx="9" fill="%s" stroke="%s" stroke-width="1.4"/>' % [track, border] + \
		'<circle cx="%s" cy="11" r="6.2" fill="%s"/>' % [kx, knob] + \
		'</svg>'
	var img := Image.new()
	img.load_svg_from_string(svg)
	_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]

func _chevron_icon() -> Texture2D:
	var key := "chev-" + style_id
	if _icons.has(key):
		return _icons[key]
	var col: String = str(Palette.data(style_id).accent)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path d="m4 6 4 4 4-4" fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % col
	var img := Image.new()
	img.load_svg_from_string(svg)
	_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]

func _style(control: Control) -> void:
	if control is Label or control is BaseButton or control is LineEdit:
		control.add_theme_font_override("font", body_font)

	if control is PanelContainer:
		if bool(control.get_meta("dm_preserve_panel", false)):
			return
		var old: StyleBox = control.get_theme_stylebox("panel")
		var is_win := str(control.name).begins_with("DmWin_")
		var is_header := control.name == "DmHeader"
		var is_rail := control.name == "DmSideRail"
		var is_dock := control.name == "DmBottomDock"
		var is_drawer := control.name == "DmSideDrawer"
		var is_pop := control.name == "DmMapToolsPopover"
		var is_modal := control.name in ["PhysicalDicePrompt", "CombatRosterDialog"]
		var is_card := str(control.name).begins_with("DmActorCard_") or bool(control.get_meta("dm_card", false))
		var major := is_win or is_header or is_drawer or is_pop or is_dock or is_modal

		var bg_role := "header" if (is_header or is_rail or is_dock) else ("base" if major else ("surface_alt" if is_card else "surface"))
		var border_role := "accent" if (is_drawer or is_pop or is_modal) else ("edge_soft" if is_card else "edge")
		var radius := 22 if is_dock else (0 if (is_header or is_rail) else (8 if major else 6))
		var frame := Palette.flat(style_id, bg_role, border_role, 10, 8, radius)

		if major or is_rail:
			frame.shadow_color = Color(0, 0, 0, 0.42 if not Palette.is_light(style_id) else 0.22)
			frame.shadow_size = 10 if (is_win or is_drawer or is_pop or is_modal) else 6
			frame.shadow_offset = Vector2(0, 3)

		if major or is_rail:
			var mode_str := "header" if is_header else ("dock" if is_dock else ("rail" if is_rail else "window"))
			var hh := 44.0 if is_win else (46.0 if is_drawer else 0.0)
			if mode_str == "window":
				var backdrop := control.get_node_or_null("_DmBackdrop") as Backdrop
				if backdrop == null:
					backdrop = Backdrop.new()
					backdrop.name = "_DmBackdrop"
					backdrop.z_index = 0
					control.add_child(backdrop)
					control.resized.connect(backdrop.queue_redraw)
				control.move_child(backdrop, 0)
				backdrop.header_bg = Palette.color(style_id, "header")
				backdrop.is_light = Palette.is_light(style_id)
				backdrop.vellum = _vellum_tex
				backdrop.header_h = hh
				backdrop.queue_redraw()
			var engraving := control.get_node_or_null("_DmEngraving") as Engraving
			if engraving == null:
				engraving = Engraving.new()
				engraving.name = "_DmEngraving"
				engraving.z_index = 0
				control.add_child(engraving)
				control.resized.connect(engraving.queue_redraw)
			control.move_child(engraving, control.get_child_count() - 1)
			engraving.z_index = 0
			engraving.mode = mode_str
			engraving.box = Palette.trim(style_id) if engraving.mode == "window" else null
			engraving.accent = Palette.color(style_id, "accent")
			engraving.edge = Palette.color(style_id, "edge")
			engraving.is_light = Palette.is_light(style_id)
			engraving.header_h = hh
			engraving.queue_redraw()

		if is_win:
			frame.content_margin_left = 18
			frame.content_margin_right = 18
			frame.content_margin_top = 13
			frame.content_margin_bottom = 14
		elif is_drawer:
			frame.content_margin_left = 20
			frame.content_margin_right = 20
			frame.content_margin_top = 14
			frame.content_margin_bottom = 16
		elif is_pop:
			frame.content_margin_left = 20
			frame.content_margin_right = 20
			frame.content_margin_top = 18
			frame.content_margin_bottom = 16
		elif is_modal:
			frame.content_margin_left = 22
			frame.content_margin_right = 22
			frame.content_margin_top = 18
			frame.content_margin_bottom = 18
		elif is_header:
			frame.content_margin_left = 18
			frame.content_margin_right = 18
			frame.content_margin_top = 8
			frame.content_margin_bottom = 8
		elif is_rail:
			frame.content_margin_left = 7
			frame.content_margin_right = 7
			frame.content_margin_top = 10
			frame.content_margin_bottom = 10
		elif is_dock:
			frame.content_margin_left = 22
			frame.content_margin_right = 22
			frame.content_margin_top = 6
			frame.content_margin_bottom = 6
		elif is_card:
			frame.content_margin_left = 10
			frame.content_margin_right = 10
			frame.content_margin_top = 7
			frame.content_margin_bottom = 7
		elif old:
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				frame.set_content_margin(side, old.get_content_margin(side))

		if is_card and bool(control.get_meta("dm_selected_card", false)):
			frame.border_color = Palette.color(style_id, "accent")
			frame.set_border_width_all(2)

		control.add_theme_stylebox_override("panel", frame)

	elif control is Label:
		var size: int = control.get_theme_font_size("font_size")
		if not control.has_meta("dm_font_boosted"):
			control.set_meta("dm_font_boosted", true)
			if size > 0 and size < 14:
				var boosted: int = 12 if size <= 10 else (13 if size == 11 else 14)
				control.add_theme_font_size_override("font_size", boosted)
				size = boosted
		var old_color: Color = control.get_theme_color("font_color")
		var tone := str(control.get_meta("dm_tone", ""))
		if tone.is_empty():
			tone = "muted" if old_color.is_equal_approx(ThemeKit.COL_MUTED) else "ink"
			if old_color.r > 0.7 and old_color.g < 0.55:
				tone = "danger"
			elif old_color.is_equal_approx(ThemeKit.COL_GREEN):
				tone = "success"
			elif old_color.is_equal_approx(ThemeKit.COL_GOLD) or old_color.is_equal_approx(ThemeKit.COL_GOLD_BRIGHT):
				tone = "accent"
			control.set_meta("dm_tone", tone)
		control.add_theme_color_override("font_color", Palette.color(style_id, tone))
		if size >= 15 or bool(control.get_meta("dm_heading", false)):
			control.add_theme_font_override("font", heading_font)
			control.add_theme_color_override("font_color", Palette.color(style_id, "accent"))
		elif bool(control.get_meta("dm_bold", false)):
			control.add_theme_font_override("font", bold_font)

	elif control is Button:
		_style_button(control)

	elif control is LineEdit:
		var nbox := Palette.flat(style_id, "header", "edge", 10, 6, 5)
		var fbox := Palette.flat(style_id, "header", "accent", 10, 6, 5)
		fbox.set_border_width_all(2)
		control.add_theme_stylebox_override("normal", nbox)
		control.add_theme_stylebox_override("focus", fbox)
		control.add_theme_font_override("font", body_font)
		control.add_theme_font_size_override("font_size", 14)
		control.add_theme_color_override("font_color", Palette.color(style_id, "ink"))
		control.add_theme_color_override("font_placeholder_color", Palette.color(style_id, "muted"))

	elif control is SpinBox:
		var le: LineEdit = control.get_line_edit()
		if le:
			_style(le)

	elif control is ProgressBar:
		control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, 13.0)
		var bg_bar := Palette.flat(style_id, "header", "edge", 0, 0, 5)
		bg_bar.set_border_width_all(1)
		control.add_theme_stylebox_override("background", bg_bar)
		var ratio: float = control.value / maxf(1.0, control.max_value)
		var fill := Palette.flat(style_id, "success", "success", 0, 0, 4)
		fill.set_border_width_all(0)
		fill.bg_color = Palette.color(style_id, "success") if ratio > 0.55 else (Color("#d49e46") if ratio > 0.25 else Palette.color(style_id, "danger"))
		control.add_theme_stylebox_override("fill", fill)

	elif control is HSeparator:
		if not _sep_cache.has(style_id):
			var line := StyleBoxLine.new()
			line.color = Color(Palette.color(style_id, "edge").r, Palette.color(style_id, "edge").g, Palette.color(style_id, "edge").b, 0.55)
			line.thickness = 1
			_sep_cache[style_id] = line
		control.add_theme_stylebox_override("separator", _sep_cache[style_id])

	elif control is TextureRect and bool(control.get_meta("dm_glyph", false)):
		control.modulate = Palette.color(style_id, "accent")

	elif control is ScrollBar:
		control.custom_minimum_size.x = 7.0
		control.add_theme_stylebox_override("scroll", Palette.flat(style_id, "header", "header", 2, 2, 4))
		for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var g := Palette.flat(style_id, "accent" if key != "grabber" else "edge", "edge", 2, 2, 4)
			control.add_theme_stylebox_override(key, g)

	elif control is HSlider:
		var track := Palette.flat(style_id, "header", "edge", 0, 3, 4)
		var fill := Palette.flat(style_id, "accent", "accent", 0, 3, 4)
		control.add_theme_stylebox_override("slider", track)
		control.add_theme_stylebox_override("grabber_area", fill)
		control.add_theme_stylebox_override("grabber_area_highlight", fill)
		var key := "slider-" + style_id
		if not _icons.has(key):
			var image := Image.new()
			var d := Palette.data(style_id)
			image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="22" viewBox="0 0 18 22"><path d="M9 1 17 7v8l-8 6-8-6V7Z" fill="%s" stroke="%s" stroke-width="1.3"/><path d="m9 5 4 6-4 6-4-6 4-6Z" fill="%s"/></svg>' % [d.header, d.accent, d.accent_hi])
			_icons[key] = ImageTexture.create_from_image(image)
		for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
			control.add_theme_icon_override(state, _icons[key])

func _style_button(button: Button) -> void:
	var fsize := int(button.get_meta("dm_font_size", 14))
	button.add_theme_font_size_override("font_size", fsize)

	var text := button.text.strip_edges()
	var keep_text_exact := text in ["↓ F", "↑ R", "Fija", "Por zonas", "Seguir"]
	var current: StyleBox = button.get_theme_stylebox("normal")
	if not button.has_meta("dm_primary"):
		var primary: bool = current is StyleBoxFlat and (current.border_color.is_equal_approx(ThemeKit.COL_GOLD_BRIGHT) or current.border_color.is_equal_approx(ThemeKit.COL_COMBAT))
		button.set_meta("dm_primary", primary)

	var is_ghost := bool(button.get_meta("dm_ghost", false)) or text in ["✕", "−", "+"]
	var is_primary := bool(button.get_meta("dm_primary", false))
	var active := bool(button.get_meta("dm_active", is_primary)) or button.button_pressed
	if str(button.name).begins_with("RoleBtn_"):
		active = str(button.name).trim_prefix("RoleBtn_") == ui.current_role
	var destructive: bool = text.begins_with("-") or "Fin combate" in text or "Finalizar combate" in text or "Falla" in text or "Descartar" in text or "Cerrar ventana" in text

	var old: StyleBox = button.get_theme_stylebox("normal")
	var x: float = maxf(5.0 if is_ghost else 10.0, float(old.get_content_margin(SIDE_LEFT))) if old else (5.0 if is_ghost else 10.0)
	var y: float = maxf(3.0 if is_ghost else 6.0, float(old.get_content_margin(SIDE_TOP))) if old else (3.0 if is_ghost else 6.0)
	var radius := 16 if (button.get_parent() and button.get_parent().get_parent() and button.get_parent().get_parent().name == "DmBottomDock") else 6

	if button is CheckButton:
		for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			var on_state := button.button_pressed
			var bg := "surface_alt" if not on_state else "surface"
			var brd := "accent" if (on_state or state in ["hover", "focus"]) else "edge_soft"
			var box := Palette.flat(style_id, bg, brd, 10, 6, 6)
			if on_state:
				box.border_width_left = 3
			button.add_theme_stylebox_override(state, box)
		for col_k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(col_k, Palette.color(style_id, "ink"))
		button.add_theme_color_override("font_disabled_color", Palette.color(style_id, "muted"))
		button.add_theme_icon_override("checked", _toggle_icon(true))
		button.add_theme_icon_override("unchecked", _toggle_icon(false))
		button.add_theme_icon_override("checked_disabled", _toggle_icon(true))
		button.add_theme_icon_override("unchecked_disabled", _toggle_icon(false))
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		return

	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var fill := "header" if is_ghost and state == "normal" else ("active" if active or state == "pressed" else ("hover" if state in ["hover", "focus"] else "surface"))
		var border := "accent" if active or state in ["hover", "focus", "pressed"] else "edge"
		var box := Palette.flat(style_id, fill, border, x, y, radius)
		if destructive:
			var dcol := Palette.color(style_id, "danger")
			box.border_color = dcol
			box.bg_color = Palette.color(style_id, "danger_bg") if state == "normal" else dcol.darkened(0.55)
		elif (is_primary or active) and state in ["normal", "hover", "pressed"]:
			box.set_border_width_all(2)
			box.border_color = Palette.color(style_id, "accent_hi") if state == "hover" else Palette.color(style_id, "accent")
		if state == "normal" and not is_ghost:
			box.shadow_color = Color(0, 0, 0, 0.22 if not Palette.is_light(style_id) else 0.10)
			box.shadow_size = 2
			box.shadow_offset = Vector2(0, 1)
		button.add_theme_stylebox_override(state, box)

	var use_bold := active or is_primary or destructive
	button.add_theme_font_override("font", bold_font if use_bold else body_font)
	for color_k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_k, Palette.color(style_id, "danger" if destructive else ("muted" if is_ghost and not active else "ink")))
	button.add_theme_color_override("font_disabled_color", Palette.color(style_id, "muted"))
	button.add_theme_color_override("icon_normal_color", Palette.color(style_id, "danger" if destructive else "accent"))
	button.add_theme_color_override("icon_hover_color", Palette.color(style_id, "accent_hi"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if button is OptionButton:
		button.add_theme_icon_override("arrow", _chevron_icon())
		if button.get_popup().theme != menu_theme():
			button.get_popup().theme = menu_theme()
		return

	if not keep_text_exact and not button.has_meta("dm_icon_processed"):
		button.set_meta("dm_icon_processed", true)
		var icon_id := str(button.get_meta("dm_icon", ""))
		var prefix_map := [
			["☀", "sun"], ["🌇", "sunset"], ["☾", "moon"], ["⚙", "settings"], ["⚔", "sword"],
			["♪", "sound"], ["👥", "party"], ["🗺", "map"], ["⌖", "map"], ["◉", "camera"],
			["◇", "diamond"], ["♙", "party"], ["♟", "skull"], ["⊞", "layout"], ["◎", "compass"],
			["☰", "book"], ["✕", "close"], ["👁", "eye"], ["📺", "screen"], ["🖥", "screen"],
			["▶", "play"], ["⏸", "pause"], ["🔥", "flame"], ["💨", "wind"], ["⛺", "tent"],
			["📖", "scroll"], ["↺", "refresh"], ["✓", "check"], ["⇢", "arrow_right"],
			["⚠", "alert"], ["🦅", "compass"], ["🕊", "book"], ["🪶", "wind"], ["🧯", "wind"],
			["🌅", "sunset"], ["❄", "fog"],
			["🎣", "skull"], ["🐉", "diamond"], ["🍲", "flame"], ["🧪", "diamond"], ["🔑", "diamond"]
		]
		for pair in prefix_map:
			if text.begins_with(pair[0]):
				if icon_id.is_empty():
					icon_id = pair[1]
				button.text = text.trim_prefix(pair[0]).strip_edges()
				text = button.text
				break
		if icon_id.is_empty():
			icon_id = {
				"Despejado": "sun", "Lluvia": "rain", "Tormenta": "storm", "Bruma": "fog",
				"Guardar mesa": "save", "Copiar enlace": "link", "Copiar enlace móvil": "link"
			}.get(text, "")
		if not icon_id.is_empty():
			button.icon = icon(icon_id)
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 16)
			button.custom_minimum_size.y = maxf(30, button.custom_minimum_size.y)

	if button.icon != null and bool(button.get_meta("dm_icon_processed", false)):
		var width: float = (bold_font if use_bold else body_font).get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, width + x * 2 + 24)

func icon(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var path := "res://dm_style/icons/" + id + ".svg"
	if not FileAccess.file_exists(path):
		return Icons.icon(id)
	var image := Image.new()
	image.load_svg_from_string(FileAccess.get_file_as_string(path))
	_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]

func menu_theme() -> Theme:
	if _themes.has(style_id):
		return _themes[style_id]
	var theme := Theme.new()
	theme.default_font = body_font
	theme.default_font_size = 14
	for type in ["PopupMenu", "TooltipPanel"]:
		var sb := Palette.flat(style_id, "base", "accent", 12, 8, 6)
		sb.shadow_color = Color(0, 0, 0, 0.42)
		sb.shadow_size = 8
		theme.set_stylebox("panel", type, sb)
	theme.set_stylebox("hover", "PopupMenu", Palette.flat(style_id, "active", "accent", 8, 4, 4))
	theme.set_color("font_color", "PopupMenu", Palette.color(style_id, "ink"))
	theme.set_color("font_hover_color", "PopupMenu", Palette.color(style_id, "accent_hi"))
	theme.set_color("font_disabled_color", "PopupMenu", Palette.color(style_id, "muted"))
	theme.set_color("font_color", "TooltipLabel", Palette.color(style_id, "ink"))
	theme.set_font_size("font_size", "TooltipLabel", 13)
	_themes[style_id] = theme
	return theme

func make_section_card(parent: Control, eyebrow_text: String = "") -> VBoxContainer:
	var card := PanelContainer.new()
	card.set_meta("dm_card", true)
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	if not eyebrow_text.is_empty():
		var eye := ThemeKit.make_eyebrow(eyebrow_text)
		eye.set_meta("dm_tone", "accent")
		eye.set_meta("dm_bold", true)
		vb.add_child(eye)
	return vb

func add_style_picker(parent: Control) -> void:
	var card_vb := make_section_card(parent, "ASPECTO DE LA CONSOLA")
	for id in Palette.IDS:
		var definition: Dictionary = Palette.data(id)
		var is_cur: bool = id == style_id
		var button := Button.new()
		button.name = "DmStyle_" + id
		button.custom_minimum_size = Vector2(0, 88)
		button.set_meta("dm_active", is_cur)
		button.set_meta("dm_icon_processed", true)
		button.tooltip_text = definition.description
		button.pressed.connect(func(): select_style(id))
		card_vb.add_child(button)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -10
		row.offset_top = 8
		row.offset_bottom = -8
		row.add_theme_constant_override("separation", 10)
		button.add_child(row)
		var preview := TextureRect.new()
		var image := Image.new()
		image.load_svg_from_string(FileAccess.get_file_as_string("res://dm_style/art/" + id + "-preview.svg"))
		preview.texture = ImageTexture.create_from_image(image)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.custom_minimum_size = Vector2(82, 62)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(preview)
		var labels := VBoxContainer.new()
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		labels.add_theme_constant_override("separation", 2)
		row.add_child(labels)
		var title_row := HBoxContainer.new()
		title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_row.add_theme_constant_override("separation", 6)
		labels.add_child(title_row)
		var title := Label.new()
		title.text = definition.name
		title.add_theme_font_size_override("font_size", 15)
		title.set_meta("dm_heading", true)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(title)
		if is_cur:
			var badge := Label.new()
			badge.text = "ACTIVO"
			badge.add_theme_font_size_override("font_size", 10)
			badge.set_meta("dm_tone", "accent")
			badge.set_meta("dm_bold", true)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_row.add_child(badge)
		var detail := Label.new()
		detail.text = definition.description
		detail.add_theme_font_size_override("font_size", 12)
		detail.set_meta("dm_tone", "muted")
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.add_child(detail)

	if ui and "combat_controller" in ui and ui.combat_controller:
		var states_vb := make_section_card(parent, "EFECTOS VISUALES EN MINIATURAS")
		var states := Button.new()
		states.name = "DmConditionStyles"
		states.text = "Estados de personajes · 3 acabados"
		states.set_meta("dm_icon", "sliders")
		states.custom_minimum_size = Vector2(0, 40)
		states_vb.add_child(states)
		states.pressed.connect(func(): preload("res://sprites/condition_overlay_picker.gd").open(ui.combat_controller))

func portrait(actor: Dictionary, pixels: int = 42) -> Control:
	var presentation = load("res://character_sheet/presentation.gd")
	var live_token = ui.tokens_by_node.get(actor.get("node_name", ""))
	if presentation.PROFILES.has(str(actor.get("id", ""))) or live_token and live_token.has_meta("appearance_portrait"):
		var medallion = presentation.Medallion.new()
		medallion.name = "DmActorPortrait_" + str(actor.get("id", ""))
		medallion.texture = presentation.portrait(actor, live_token)
		medallion.custom_minimum_size = Vector2(pixels, pixels)
		return medallion
	var view := TextureRect.new()
	view.name = "DmActorPortrait_" + str(actor.get("id", ""))
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2(pixels, pixels)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var token = ui.tokens_by_node.get(actor.get("node_name", ""))
	if is_instance_valid(token) and "char_profile" in token:
		var profile: Dictionary = token.char_profile
		var frames: Array = profile.get("dir_idle", {}).get("s", {}).get("frames", [])
		if not frames.is_empty():
			var original: Texture2D = frames[0].tex
			var bust := AtlasTexture.new()
			bust.atlas = original
			bust.region = Rect2(original.get_width() * 0.16, original.get_height() * 0.14, original.get_width() * 0.68, original.get_height() * 0.56)
			view.texture = bust
	return view

func glyph(id: String, pixels: int = 20) -> TextureRect:
	var view := TextureRect.new()
	view.texture = icon(id)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2(pixels, pixels)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_meta("dm_glyph", true)
	return view

func rail_button(button: Button, text: String, icon_id: String) -> void:
	button.text = ""
	button.set_meta("dm_icon_processed", true)
	button.tooltip_text = text
	button.custom_minimum_size = Vector2(70, 58)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 2
	column.offset_right = -2
	column.offset_top = 7
	column.offset_bottom = -5
	column.add_theme_constant_override("separation", 3)
	button.add_child(column)
	var picture := glyph(icon_id, 22)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(picture)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)

func _remember(control: Control) -> void:
	var key := control.get_instance_id()
	if _originals.has(key):
		return
	var saved := {"node": weakref(control), "styles": {}, "colors": {}, "fonts": {}, "icons": {}}
	for property in ["grabber", "grabber_highlight", "grabber_disabled", "arrow", "checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		saved.icons[property] = control.get_theme_icon(property) if control.has_theme_icon_override(property) else null
	saved["font_size"] = control.get_theme_font_size("font_size") if control.has_theme_font_size_override("font_size") else null
	if control is Button:
		saved["button"] = {"text": control.text, "icon": control.icon, "expand": control.expand_icon, "minimum": control.custom_minimum_size}
		if control is OptionButton:
			saved["popup_theme"] = control.get_popup().theme
	for type in ["styles", "colors", "fonts"]:
		var keys: Array = ["panel", "normal", "hover", "pressed", "focus", "disabled", "hover_pressed", "separator", "slider", "grabber_area", "grabber_area_highlight"] if type == "styles" else ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color"] if type == "colors" else ["font"]
		for property in keys:
			if type == "styles":
				saved[type][property] = control.get_theme_stylebox(property) if control.has_theme_stylebox_override(property) else null
			elif type == "colors":
				saved[type][property] = control.get_theme_color(property) if control.has_theme_color_override(property) else null
			else:
				saved[type][property] = control.get_theme_font(property) if control.has_theme_font_override(property) else null
	_originals[key] = saved

func _restore_combat() -> void:
	for saved in _originals.values():
		var control = saved.node.get_ref()
		if not is_instance_valid(control):
			continue
		var engraving = control.get_node_or_null("_DmEngraving")
		if engraving is Engraving:
			control.remove_child(engraving)
			engraving.queue_free()
		var backdrop = control.get_node_or_null("_DmBackdrop")
		if backdrop is Backdrop:
			control.remove_child(backdrop)
			backdrop.queue_free()
		if saved.font_size == null:
			control.remove_theme_font_size_override("font_size")
		else:
			control.add_theme_font_size_override("font_size", saved.font_size)
		if saved.has("button"):
			control.text = saved.button.text
			control.icon = saved.button.icon
			control.expand_icon = saved.button.expand
			control.custom_minimum_size = saved.button.minimum
			if control.has_meta("dm_icon_processed"):
				control.remove_meta("dm_icon_processed")
		if saved.has("popup_theme"):
			control.get_popup().theme = saved.popup_theme
		for property in saved.styles:
			if saved.styles[property] == null:
				control.remove_theme_stylebox_override(property)
			else:
				control.add_theme_stylebox_override(property, saved.styles[property])
		for property in saved.colors:
			if saved.colors[property] == null:
				control.remove_theme_color_override(property)
			else:
				control.add_theme_color_override(property, saved.colors[property])
		for property in saved.fonts:
			if saved.fonts[property] == null:
				control.remove_theme_font_override(property)
			else:
				control.add_theme_font_override(property, saved.fonts[property])
		for property in saved.icons:
			if saved.icons[property] == null:
				control.remove_theme_icon_override(property)
			else:
				control.add_theme_icon_override(property, saved.icons[property])
		control.remove_meta("dm_skin")
	_originals.clear()
	for role in ui.role_buttons:
		ThemeKit.style_button(ui.role_buttons[role], "pill_active" if role == ui.current_role else "pill", 999, 10, 4)

var _conn_timer: Timer
var _last_conn_version: int = -999
var _last_remote_audio_version: int = -1
var _audio_show_effects := false

func start_connection_poll(on_change: Callable) -> void:
	if is_instance_valid(_conn_timer):
		return
	_conn_timer = Timer.new()
	_conn_timer.wait_time = 0.65
	_conn_timer.timeout.connect(func():
		if not is_instance_valid(hud.root) or not hud.root.visible:
			return
		if not hud.drawer_open:
			return
		var tbl: Node = ui.get_node_or_null("/root/StormwreckTable")
		if tbl == null or not tbl.has_method("get_connection_version"):
			return
		if hud.drawer_tab == "audio" and "remote_audio_version" in tbl:
			if int(tbl.remote_audio_version) != _last_remote_audio_version:
				on_change.call()
			return
		if hud.drawer_tab != "connection":
			return
		var ver := int(tbl.call("get_connection_version"))
		if ver != _last_conn_version:
			_last_conn_version = ver
			on_change.call()
	)
	add_child(_conn_timer)
	_conn_timer.start()

func build_unified_audio(body: Control) -> bool:
	var table := ui.get_node_or_null("/root/StormwreckTable") as Node
	if table == null or not "audio_director" in table: return false
	var director: Node = table.audio_director
	_last_remote_audio_version = int(table.remote_audio_version)
	var state: Dictionary = director.get_state()
	var scene_title := str(table.MAPS.get(table.scene_id, [table.scene_id])[0])
	var scene := make_section_card(body, scene_title)
	var status := ThemeKit.make_label("", 12, ThemeKit.COL_MUTED)
	status.hide()
	scene.add_child(status)
	var report := func(result: Dictionary):
		status.text = str(result.get("error", ""))
		status.visible = not status.text.is_empty()
	var presets := OptionButton.new()
	presets.add_item("Cargar mezcla…")
	presets.fit_to_longest_item = false
	for preset in state.catalog.presets:
		presets.add_item(preset.label)
		presets.set_item_metadata(presets.item_count - 1, preset.id)
	presets.item_selected.connect(func(index: int):
		if index == 0: return
		var result: Dictionary = director.apply_preset(presets.get_item_metadata(index), ui.get_env_weather())
		if result.get("ok", false): hud.call_deferred("_rebuild_drawer")
		else: report.call(result)
	)
	scene.add_child(presets)
	var mute := CheckButton.new()
	mute.text = "Silenciar mesa"
	mute.button_pressed = state.muted
	mute.toggled.connect(director.set_muted)
	scene.add_child(mute)
	var switcher := HBoxContainer.new()
	body.add_child(switcher)
	var mix_button := Button.new()
	var effects_button := Button.new()
	mix_button.name = "DmAudioMix"
	effects_button.name = "DmAudioEffects"
	for button in [mix_button, effects_button]:
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		switcher.add_child(button)
	mix_button.text = "Mezcla"
	effects_button.text = "Efectos"
	var mix := VBoxContainer.new()
	var effects := VBoxContainer.new()
	body.add_child(mix)
	body.add_child(effects)
	var switch_view := func(show_effects: bool):
		_audio_show_effects = show_effects
		mix.visible = not show_effects
		effects.visible = show_effects
		mix_button.set_pressed_no_signal(not show_effects)
		effects_button.set_pressed_no_signal(show_effects)
	mix_button.pressed.connect(func(): switch_view.call(false))
	effects_button.pressed.connect(func(): switch_view.call(true))
	switch_view.call(_audio_show_effects)
	var music := make_section_card(mix, "Música")
	_build_audio_channel(music, director, "music", "Música", state.music, state.catalog.music, report)
	var ambience := make_section_card(mix, "Capas de ambiente")
	var channel_labels := {"ocean":"Oleaje", "wind":"Viento", "wood":"Madera", "rain":"Lluvia"}
	for channel in channel_labels:
		_build_audio_channel(ambience, director, channel, channel_labels[channel],
			state.layers[channel], state.catalog.ambience, report)
	var library := make_section_card(effects, "Biblioteca de efectos")
	var search := LineEdit.new()
	search.name = "DmAudioEffectSearch"
	search.placeholder_text = "Buscar efectos"
	library.add_child(search)
	var show_catalog := CheckButton.new()
	show_catalog.text = "Todos los efectos"
	library.add_child(show_catalog)
	var tiles := GridContainer.new()
	tiles.columns = 2
	library.add_child(tiles)
	for effect in state.catalog.sfx:
		var button := Button.new()
		button.text = effect.label
		button.tooltip_text = effect.description
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_meta("recommended", effect.id in state.recommended_sfx)
		button.visible = button.get_meta("recommended")
		button.pressed.connect(func():
			report.call(director.play_sfx(effect.id, table))
		)
		tiles.add_child(button)
	var filter := func():
		var query := search.text.strip_edges().to_lower()
		for button in tiles.get_children():
			button.visible = (show_catalog.button_pressed or button.get_meta("recommended")) and (
				query.is_empty() or query in (button.text + " " + button.tooltip_text).to_lower())
	search.text_changed.connect(func(_value: String): filter.call())
	show_catalog.toggled.connect(func(_value: bool): filter.call())
	return true

func _build_audio_channel(parent: VBoxContainer, director: Node, channel: String, label: String,
		config: Dictionary, catalog: Array, report: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var toggle := CheckButton.new()
	toggle.text = label
	toggle.button_pressed = config.playing
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.toggled.connect(func(on: bool):
		var result: Dictionary = director.set_channel(channel, {"playing": on})
		report.call(result)
		if not result.get("ok", false): toggle.set_pressed_no_signal(not on)
	)
	row.add_child(toggle)
	var percent := ThemeKit.make_label("%d%%" % roundi(config.volume * 100), 13, ThemeKit.COL_MUTED)
	row.add_child(percent)
	var slider := HSlider.new()
	slider.accessibility_name = "Volumen de " + label
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = config.volume
	slider.value_changed.connect(func(level: float):
		report.call(director.set_channel(channel, {"volume": level}))
		percent.text = "%d%%" % roundi(level * 100)
	)
	parent.add_child(slider)
	var tracks := OptionButton.new()
	tracks.fit_to_longest_item = false
	for track in catalog:
		tracks.add_item(track.label)
		tracks.set_item_metadata(tracks.item_count - 1, track.id)
		if track.id == config.asset_id: tracks.select(tracks.item_count - 1)
	tracks.item_selected.connect(func(index: int):
		report.call(director.set_channel(channel, {"asset_id": tracks.get_item_metadata(index)}))
	)
	parent.add_child(tracks)

func bind_camera_sharing(toggle: CheckButton) -> void:
	var table: Node = ui.get_node_or_null("/root/StormwreckTable")
	if table and table.has_method("set_projector_camera_shared"):
		toggle.button_pressed = table.projector_camera_shared
		toggle.toggled.connect(table.set_projector_camera_shared)
	else:
		toggle.button_pressed = bool(ui.camera.get("share_camera"))
		toggle.toggled.connect(func(enabled): ui.camera.set("share_camera", enabled))

func build_connection_drawer(body: Control, on_refresh: Callable) -> void:
	var tbl: Node = ui.get_node_or_null("/root/StormwreckTable")
	if tbl and tbl.has_method("get_dm_connection") and ui.current_role == "dm":
		var remote: Dictionary = tbl.get_dm_connection()
		if not remote.is_empty():
			var dm_card := make_section_card(body, "CONSOLA PRIVADA DEL DM")
			var qr := TextureRect.new()
			qr.texture = remote.get("qr")
			qr.custom_minimum_size = Vector2(188, 188)
			qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			dm_card.add_child(qr)
			dm_card.add_child(ThemeKit.make_label("Comparte este QR solo con el DM", 13, ThemeKit.COL_INK))
			var copy := Button.new()
			copy.text = "Copiar enlace DM"
			copy.pressed.connect(func(): DisplayServer.clipboard_set(str(tbl.get_dm_connection().get("url", ""))))
			dm_card.add_child(copy)
			var rotate := Button.new()
			rotate.text = "Regenerar clave DM"
			rotate.pressed.connect(func():
				tbl.regenerate_dm_token()
				on_refresh.call_deferred()
			)
			dm_card.add_child(rotate)
	var lan_vb := make_section_card(body, "CONEXIÓN CON JUGADORES (MÓVIL Y QR)")
	if tbl and tbl.has_method("get_connection_state"):
		var st: Dictionary = tbl.call("get_connection_state")
		_last_conn_version = int(st.get("version", 0))
		var avail := bool(st.get("available", false))
		var url_str := str(st.get("url", ""))
		var status_lbl := ThemeKit.make_label(
			("● Servidor LAN activo · Puerto %d" % int(st.get("port", 47930))) if avail else ("○ Servidor móvil no disponible (puerto %d)" % int(st.get("port", 47930))),
			13, ThemeKit.COL_GREEN if avail else ThemeKit.COL_MUTED)
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lan_vb.add_child(status_lbl)

		if bool(st.get("ip_mismatch", false)):
			var mismatch := ThemeKit.make_label(
				"IP local actual (%s) distinta del QR (%s). Comparte el enlace inferior o relanza JUGAR-MESA-GODOT." % [str(st.get("address", "")), str(st.get("baked_address", ""))],
				12, ThemeKit.COL_GOLD_BRIGHT)
			mismatch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lan_vb.add_child(mismatch)

		var qr_tex: Variant = st.get("qr_texture", null)
		if avail and qr_tex != null:
			var qr_frame := PanelContainer.new()
			qr_frame.set_meta("dm_preserve_panel", true)
			var qr_sb := StyleBoxFlat.new()
			qr_sb.bg_color = Color(0.97, 0.96, 0.94, 1.0)
			qr_sb.border_color = Palette.color(style_id, "accent")
			qr_sb.set_border_width_all(2)
			qr_sb.set_corner_radius_all(8)
			qr_sb.set_content_margin_all(10)
			qr_frame.add_theme_stylebox_override("panel", qr_sb)
			qr_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			lan_vb.add_child(qr_frame)
			var qr_rect := TextureRect.new()
			qr_rect.texture = qr_tex
			qr_rect.custom_minimum_size = Vector2(180, 180)
			qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			qr_frame.add_child(qr_rect)

		if avail and not url_str.is_empty():
			var url_row := HBoxContainer.new()
			url_row.add_theme_constant_override("separation", 6)
			lan_vb.add_child(url_row)
			var url_lbl := ThemeKit.make_label(url_str, 13, ThemeKit.COL_INK)
			url_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			url_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			url_row.add_child(url_lbl)
			var copy_btn := Button.new()
			copy_btn.name = "DmCopyMobileUrlBtn"
			copy_btn.text = "Copiar enlace"
			copy_btn.set_meta("dm_icon", "link")
			ThemeKit.style_button(copy_btn, "secondary", 8, 10, 5)
			copy_btn.pressed.connect(func():
				DisplayServer.clipboard_set(url_str)
				copy_btn.text = "Copiado"
			)
			url_row.add_child(copy_btn)

		var fw_tip := ThemeKit.make_label(
			"Conecta el móvil a la misma Wi-Fi y mantén abierta la mesa.",
			12, ThemeKit.COL_MUTED)
		fw_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lan_vb.add_child(fw_tip)

		var occupants: Array = st.get("occupants", [])
		var occ_lbl := ThemeKit.make_label(
			"En la mesa: " + (" · ".join(occupants) if not occupants.is_empty() else "sin móviles conectados"),
			13, ThemeKit.COL_INK)
		occ_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lan_vb.add_child(occ_lbl)

		var occupied_ids: Array = st.get("occupied_ids", [])
		var actors_map: Dictionary = st.get("actors", {})
		if not occupied_ids.is_empty():
			var rel_row := HBoxContainer.new()
			rel_row.add_theme_constant_override("separation", 6)
			lan_vb.add_child(rel_row)
			for aid in occupied_ids:
				var rb := Button.new()
				rb.text = "Liberar " + str(actors_map.get(aid, aid))
				rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ThemeKit.style_button(rb, "secondary", 6, 8, 4)
				rb.pressed.connect(func():
					tbl.call("release_seat", str(aid))
					on_refresh.call()
				)
				rel_row.add_child(rb)

		var pend: Dictionary = st.get("pending_roll", {})
		if not pend.is_empty():
			var rvb := make_section_card(lan_vb, "SOLICITUD MÓVIL PENDIENTE")
			var aname := str(actors_map.get(pend.get("actor", ""), pend.get("actor", "")))
			var desc := "%s · Interactuar cerca" % aname if str(pend.get("kind", "")) == "interact" else "%s · d%d = %d" % [aname, int(pend.get("sides", 20)), int(pend.get("value", 1))]
			rvb.add_child(ThemeKit.make_label(desc, 13, ThemeKit.COL_HEADING))
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 6)
			rvb.add_child(brow)
			var ok_b := Button.new()
			ok_b.text = "Aprobar" if str(pend.get("kind", "")) == "interact" else "Registrar"
			ok_b.set_meta("dm_icon", "check")
			ok_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(ok_b, "primary", 6, 8, 4)
			ok_b.pressed.connect(func():
				tbl.call("resolve_pending_roll", true)
				on_refresh.call()
			)
			brow.add_child(ok_b)
			var no_b := Button.new()
			no_b.text = "Descartar"
			no_b.set_meta("dm_icon", "close")
			no_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(no_b, "danger", 6, 8, 4)
			no_b.pressed.connect(func():
				tbl.call("resolve_pending_roll", false)
				on_refresh.call()
			)
			brow.add_child(no_b)
	else:
		var solo := ThemeKit.make_label("Escena ejecutada sin servidor StormwreckTable. Inicia JUGAR-MESA-GODOT para habilitar QR y móviles en red local.", 13, ThemeKit.COL_MUTED)
		solo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lan_vb.add_child(solo)

	var proj_vb := make_section_card(body, "PROYECTOR Y SEGUNDA PANTALLA")
	var proj_open := bool(tbl.call("is_projector_window_open")) if (tbl and tbl.has_method("is_projector_window_open")) else false
	var pstate := ThemeKit.make_label(
		"Ventana proyector: %s · Pantalla actual: %s" % ["Abierta" if proj_open else "Cerrada", "Proyector [F3]" if ui.current_role == "projector" else "DM"],
		13, ThemeKit.COL_INK)
	pstate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	proj_vb.add_child(pstate)

	if tbl and tbl.has_method("toggle_projector_window"):
		var win_btn := Button.new()
		win_btn.name = "DmConnectionProjectorWinBtn"
		win_btn.text = "Cerrar ventana de proyector" if proj_open else "Abrir ventana de proyector"
		win_btn.set_meta("dm_icon", "close" if proj_open else "screen")
		ThemeKit.style_button(win_btn, "danger" if proj_open else "primary", 8, 10, 6)
		win_btn.pressed.connect(func():
			tbl.call("toggle_projector_window")
			on_refresh.call()
		)
		proj_vb.add_child(win_btn)

	var view_btn := Button.new()
	view_btn.name = "DmConnectionSwitchProjRoleBtn"
	view_btn.text = "Cambiar esta ventana a Proyector [F3]"
	view_btn.set_meta("dm_icon", "screen")
	ThemeKit.style_button(view_btn, "secondary", 8, 10, 6)
	view_btn.pressed.connect(func(): ui.set_role("projector"))
	proj_vb.add_child(view_btn)

	if ui.camera:
		var share := CheckButton.new()
		share.text = "Compartir cámara DM con proyector"
		share.button_pressed = bool(ui.camera.get("share_camera"))
		share.toggled.connect(func(enabled): ui.camera.set("share_camera", enabled))
		proj_vb.add_child(share)
