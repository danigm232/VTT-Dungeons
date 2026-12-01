extends Node
const Palette = preload("res://dm_style/palette.gd")
const Icons = preload("res://inventory/item_catalogue.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")
var hud
var ui
var style_id := "obsidian"
var heading_font: Font
var body_font: Font
var _scheduled := false
var _force := false
var _originals: Dictionary = {}
var _generation := 0
var _icons: Dictionary = {}
var _workspace_arranged := false
var _themes: Dictionary = {}
var _style_cache: Dictionary = {}
var _sep_cache: Dictionary = {}
class Engraving extends Node2D:
	var box: StyleBoxTexture
	func _draw() -> void:
		if box and get_parent() is Control: draw_style_box(box, Rect2(Vector2.ZERO, get_parent().size))

func setup(owner_hud) -> void:
	hud = owner_hud; ui = hud.ui
	heading_font = ThemeKit.get_title_font()
	body_font = ThemeKit.get_body_font()
	var preferences := ConfigFile.new()
	if preferences.load("user://dm-appearance.cfg") == OK:
		style_id = str(preferences.get_value("appearance", "style", "obsidian"))
	if style_id not in Palette.IDS: style_id = "obsidian"
	ui.role_changed.connect(_on_role_changed)
	ui.get_tree().node_added.connect(_on_node_added)
	ui.get_viewport().size_changed.connect(_responsive)
	schedule_refresh(true)

func select_style(id: String, persist: bool = true) -> void:
	if id not in Palette.IDS: return
	style_id = id
	_style_cache.clear()
	_sep_cache.clear()
	if persist:
		var preferences := ConfigFile.new()
		preferences.set_value("appearance", "style", style_id)
		preferences.save("user://dm-appearance.cfg")
	_generation += 1
	schedule_refresh(true)
	if hud.drawer_open and hud.drawer_tab == "settings": hud._rebuild_drawer()

func _on_role_changed(role: String) -> void:
	if role != "dm": _restore_combat()
	else: schedule_refresh(true)

func _on_node_added(node: Node) -> void:
	if ui.current_role != "dm" or not node is Control or not is_instance_valid(hud.root): return
	if hud.root.is_ancestor_of(node): schedule_refresh()
	elif ui.combat_controller and ui.combat_controller.layer.is_ancestor_of(node): schedule_refresh()

func schedule_refresh(force: bool = false) -> void:
	_force = _force or force
	if _scheduled: return
	_scheduled = true
	_apply.call_deferred()

func _apply() -> void:
	_scheduled = false
	if not is_instance_valid(hud.root): return
	if not _force and ui.current_role != "dm": return
	var selected_theme := menu_theme()
	if ui.map_interaction and ui.map_interaction.menu:
		if ui.map_interaction.menu.theme != selected_theme: ui.map_interaction.menu.theme = selected_theme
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
		if not is_instance_valid(_originals[key].node.get_ref()): _originals.erase(key)

func _redraw_controls() -> void:
	# Styles and container sorting settle at the end of the frame. Rebuild the
	# retained draw commands afterwards, including portraits and inherited fonts.
	if not is_instance_valid(hud.root): return
	for control in hud.root.find_children("*", "Control", true, false): control.queue_redraw()
	hud.root.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(hud) or not is_instance_valid(hud.root) or not hud.root.visible: return
	if ui == null or ui.current_role != "dm": return
	if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and event.keycode == KEY_H:
		var focused := get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit: return
		if hud.has_method("toggle_hud_hidden"):
			hud.toggle_hud_hidden()
			get_viewport().set_input_as_handled()

func _responsive() -> void:
	if not is_instance_valid(hud.hdr_proj_chip): return
	var vp: Vector2 = ui.get_viewport().get_visible_rect().size
	var width: float = vp.x
	hud.hdr_proj_chip.get_parent().visible = width >= 1500
	hud.hdr_sub_lbl.visible = width >= 1400
	hud.hdr_sub_lbl.get_parent().tooltip_text = hud.hdr_sub_lbl.text + " · " + hud.hdr_proj_chip.text
	if is_instance_valid(hud.hdr_req_chip) and is_instance_valid(hud.hdr_req_chip.get_parent()):
		hud.hdr_req_chip.get_parent().visible = width >= 1420
	if "_hdr_hide_btn" in hud and is_instance_valid(hud._hdr_hide_btn):
		hud._hdr_hide_btn.text = "👁 Ocultar [H]" if width >= 1420 else "👁 [H]"
	var left_w: float = clampf(width * 0.245, 316.0, 380.0)
	var right_w: float = clampf(width * 0.30, 404.0, 464.0)
	var left_scroll = hud.root.find_child("DmLeftScroll", true, false)
	if left_scroll:
		left_scroll.offset_left = 88.0
		left_scroll.offset_right = 88.0 + left_w
		left_scroll.offset_top = 112.0
		left_scroll.offset_bottom = -78.0
	var map_wrap = hud.root.find_child("DmMapToolsWrap", true, false)
	if map_wrap:
		map_wrap.offset_left = 88.0
		map_wrap.offset_right = 88.0 + left_w
	var right_scroll = hud.root.find_child("DmRightScroll", true, false)
	if right_scroll:
		right_scroll.offset_left = -(14.0 + right_w)
		right_scroll.offset_right = -14.0
		right_scroll.offset_top = 64.0
		right_scroll.offset_bottom = -78.0
	var drawer = hud.root.find_child("DmSideDrawer", true, false)
	if drawer:
		drawer.offset_bottom = -78.0
	var dock = hud.root.find_child("DmBottomDock", true, false)
	if dock:
		var half: float = clampf(dock.get_combined_minimum_size().x * .5, 180.0, maxf(180.0, (width - 40.0) * 0.5))
		dock.offset_left = -half; dock.offset_right = half
		dock.offset_bottom = -20.0
		dock.offset_top = -64.0

func _attach_combat_tools() -> void:
	if not ui.combat_controller: return
	var tools = ui.combat_controller.layer.get_node_or_null("CombatDmTools")
	if tools == null: return
	var parent: Control = hud.win_combat.find_child("WindowBody", true, false)
	var toggle := Button.new(); toggle.name = "DmCombatToolsToggle"; toggle.text = "Gestión del combate"; toggle.set_meta("dm_icon", "more")
	parent.add_child(toggle)
	var shelf := VBoxContainer.new(); shelf.name = "DmCombatToolShelf"; parent.add_child(shelf)
	tools.reparent(shelf, false)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tools.position = Vector2.ZERO; tools.custom_minimum_size = Vector2.ZERO; tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.visible = true; shelf.visible = false
	toggle.pressed.connect(func(): shelf.visible = not shelf.visible; toggle.set_meta("dm_active", shelf.visible); schedule_refresh())

func _walk(node: Node, shared: bool) -> void:
	if node.is_queued_for_deletion(): return
	if node is Control:
		if not _force and not node.visible: return
		if shared: _remember(node)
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
	for child in node.get_children(): _walk(child, shared)

func _cached_flat(bg_role: String, border_role: String, radius: int, margin: int) -> StyleBoxFlat:
	var key := "%s|%s|%s|%d|%d" % [style_id, bg_role, border_role, radius, margin]
	if not _style_cache.has(key):
		_style_cache[key] = Palette.flat(style_id, bg_role, border_role, radius, margin)
	return _style_cache[key]

func _style(control: Control) -> void:
	if control is Label or control is BaseButton or control is LineEdit:
		control.add_theme_font_override("font", body_font)
	if control is PanelContainer:
		var old: StyleBox = control.get_theme_stylebox("panel")
		var major: bool = str(control.name).begins_with("DmWin_") or control.name in ["DmHeader", "DmSideDrawer", "DmMapToolsPopover", "DmBottomDock", "PhysicalDicePrompt", "CombatRosterDialog"]
		var bg_role := "base" if major else "surface"
		var frame: StyleBox = _cached_flat(bg_role, "edge", 9, 8)
		if major:
			var engraving = control.get_node_or_null("_DmEngraving")
			if engraving == null:
				engraving = Engraving.new(); engraving.name = "_DmEngraving"
				control.add_child(engraving); control.resized.connect(engraving.queue_redraw)
			engraving.box = Palette.trim(style_id); engraving.queue_redraw()
		var need_dup := str(control.name).begins_with("DmWin_") or control.name == "DmHeader"
		if not need_dup and old:
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				if int(old.get_content_margin(side)) != 8:
					need_dup = true; break
		if need_dup:
			frame = frame.duplicate()
			if old:
				for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: frame.set_content_margin(side, old.get_content_margin(side))
			if str(control.name).begins_with("DmWin_"):
				frame.content_margin_left = 18; frame.content_margin_right = 18
				frame.content_margin_top = 16; frame.content_margin_bottom = 14
			if control.name == "DmHeader": frame.content_margin_left = 26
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
			if old_color.r > .7 and old_color.g < .55: tone = "danger"
			control.set_meta("dm_tone", tone)
		control.add_theme_color_override("font_color", Palette.color(style_id, tone))
		if size >= 14 or bool(control.get_meta("dm_heading", false)):
			control.add_theme_font_override("font", heading_font)
			control.add_theme_color_override("font_color", Palette.color(style_id, "accent"))
	elif control is Button:
		_style_button(control)
	elif control is LineEdit:
		control.add_theme_stylebox_override("normal", Palette.flat(style_id, "base", "edge"))
		control.add_theme_stylebox_override("focus", Palette.flat(style_id, "base", "accent"))
		control.add_theme_color_override("font_color", Palette.color(style_id, "ink"))
		control.add_theme_color_override("font_placeholder_color", Palette.color(style_id, "muted"))
	elif control is ProgressBar:
		control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, 12.0)
		var bg_bar := Palette.flat(style_id, "base", "edge", 0, 0)
		bg_bar.set_corner_radius_all(4)
		bg_bar.set_border_width_all(1)
		control.add_theme_stylebox_override("background", bg_bar)
		var ratio: float = control.value / maxf(1.0, control.max_value)
		var fill := Palette.flat(style_id, "accent", "accent", 0, 0)
		fill.set_corner_radius_all(3)
		fill.set_border_width_all(0)
		fill.bg_color = Color("#6da882") if ratio > 0.30 else Color("#c96b5b")
		control.add_theme_stylebox_override("fill", fill)
	elif control is HSeparator:
		if not _sep_cache.has(style_id):
			var line := StyleBoxLine.new(); line.color = Palette.color(style_id, "edge"); line.thickness = 1
			_sep_cache[style_id] = line
		control.add_theme_stylebox_override("separator", _sep_cache[style_id])
	elif control is TextureRect and bool(control.get_meta("dm_glyph", false)):
		control.modulate = Palette.color(style_id, "accent")
	elif control is ScrollBar:
		control.add_theme_stylebox_override("scroll", Palette.flat(style_id, "base", "base", 2, 2))
		for key in ["grabber", "grabber_highlight", "grabber_pressed"]: control.add_theme_stylebox_override(key, Palette.flat(style_id, "edge", "edge", 3, 3))
	elif control is HSlider:
		control.add_theme_stylebox_override("slider", Palette.flat(style_id, "base", "edge", 2, 2))
		control.add_theme_stylebox_override("grabber_area", Palette.flat(style_id, "accent", "accent", 2, 2))
		control.add_theme_stylebox_override("grabber_area_highlight", Palette.flat(style_id, "accent", "accent", 2, 2))
		var key := "slider-" + style_id
		if not _icons.has(key):
			var image := Image.new()
			image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="22"><path d="M9 1 17 7v8l-8 6-8-6V7Z" fill="%s" stroke="%s"/><path d="m9 5 4 6-4 6-4-6 4-6Z" fill="%s"/></svg>' % [Palette.data(style_id).base, Palette.data(style_id).accent, Palette.data(style_id).accent])
			_icons[key] = ImageTexture.create_from_image(image)
		for state in ["grabber", "grabber_highlight", "grabber_disabled"]: control.add_theme_icon_override(state, _icons[key])

func _style_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 14)
	var text := button.text.strip_edges()
	for prefix in ["☀", "🌇", "☾", "⚙", "⚔", "♪", "👥", "🗺", "⌖", "◉", "◇", "♙", "♟", "⊞", "◎", "☰", "✕"]:
		if button.text.begins_with(prefix): button.text = button.text.trim_prefix(prefix).strip_edges(); break
	var current: StyleBox = button.get_theme_stylebox("normal")
	if not button.has_meta("dm_primary"):
		var primary: bool = current is StyleBoxFlat and (current.border_color.is_equal_approx(ThemeKit.COL_GOLD_BRIGHT) or current.border_color.is_equal_approx(ThemeKit.COL_COMBAT))
		button.set_meta("dm_primary", primary)
	var is_ghost := bool(button.get_meta("dm_ghost", false)) or text in ["✕", "−", "+"]
	var is_primary := bool(button.get_meta("dm_primary", false))
	var active := bool(button.get_meta("dm_active", is_primary)) or button.button_pressed
	if str(button.name).begins_with("RoleBtn_"): active = str(button.name).trim_prefix("RoleBtn_") == ui.current_role
	var destructive: bool = text.begins_with("-") or "Fin combate" in text or "Finalizar combate" in text or "Falla" in text
	var old: StyleBox = button.get_theme_stylebox("normal")
	var x := maxf(4 if is_ghost else 8, old.get_content_margin(SIDE_LEFT))
	var y := maxf(3 if is_ghost else 6, old.get_content_margin(SIDE_TOP))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var fill := "base" if is_ghost and state == "normal" else ("active" if active or state == "pressed" else ("hover" if state in ["hover", "focus"] else "surface"))
		var border := "accent" if active or state in ["hover", "focus", "pressed"] else "edge"
		var box := Palette.flat(style_id, fill, border, x, y)
		if destructive:
			var dcol := Palette.color(style_id, "danger")
			box.border_color = dcol
			if state == "normal":
				box.bg_color = Color(dcol.r, dcol.g, dcol.b, 0.14)
		elif (is_primary or active) and state in ["normal", "hover", "pressed"]:
			box.set_border_width_all(2)
		button.add_theme_stylebox_override(state, box)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color, Palette.color(style_id, "danger" if destructive else ("muted" if is_ghost and not active else "ink")))
	button.add_theme_color_override("font_disabled_color", Palette.color(style_id, "muted"))
	button.add_theme_color_override("icon_normal_color", Palette.color(style_id, "accent"))
	button.add_theme_color_override("icon_hover_color", Palette.color(style_id, "ink"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if button is OptionButton:
		if button.get_popup().theme != menu_theme(): button.get_popup().theme = menu_theme()
		return
	if button is CheckButton: return
	if not button.has_meta("dm_icon_processed"):
		button.set_meta("dm_icon_processed", true)
		var icon_id := str(button.get_meta("dm_icon", ""))
		if icon_id.is_empty():
			for pair in [["☀", "sun"], ["🌇", "sunset"], ["☾", "moon"], ["⚙", "settings"], ["⚔", "sword"], ["♪", "sound"], ["👥", "party"], ["🗺", "map"], ["⌖", "map"], ["◉", "camera"], ["◇", "diamond"], ["♙", "party"], ["♟", "skull"], ["⊞", "layout"], ["◎", "compass"], ["☰", "book"], ["✕", "close"]]:
				if text.begins_with(pair[0]):
					icon_id = pair[1]; button.text = text.trim_prefix(pair[0]).strip_edges(); break
		if icon_id.is_empty(): icon_id = {"Despejado":"sun", "Lluvia":"rain", "Tormenta":"storm", "Bruma":"fog"}.get(text, "")
		if not icon_id.is_empty():
			button.icon = icon(icon_id)
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 18)
			button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, button.text.length() * 6.0 + 40)
			button.custom_minimum_size.y = maxf(30, button.custom_minimum_size.y)
	if button.icon != null and bool(button.get_meta("dm_icon_processed", false)):
		var width: float = body_font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, width + x * 2 + 24)

func icon(id: String) -> Texture2D:
	if _icons.has(id): return _icons[id]
	var path := "res://dm_style/icons/" + id + ".svg"
	if not FileAccess.file_exists(path): return Icons.icon(id)
	var image := Image.new(); image.load_svg_from_string(FileAccess.get_file_as_string(path))
	_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]

func menu_theme() -> Theme:
	if _themes.has(style_id): return _themes[style_id]
	var theme := Theme.new(); theme.default_font = body_font; theme.default_font_size = 13
	for type in ["PopupMenu", "TooltipPanel"]: theme.set_stylebox("panel", type, Palette.flat(style_id, "base", "edge", 14, 10))
	theme.set_stylebox("hover", "PopupMenu", Palette.flat(style_id, "active", "accent"))
	theme.set_color("font_color", "PopupMenu", Palette.color(style_id, "ink"))
	theme.set_color("font_hover_color", "PopupMenu", Palette.color(style_id, "ink"))
	theme.set_color("font_disabled_color", "PopupMenu", Palette.color(style_id, "muted"))
	theme.set_color("font_color", "TooltipLabel", Palette.color(style_id, "ink"))
	theme.set_font_size("font_size", "TooltipLabel", 12)
	_themes[style_id] = theme
	return theme

func add_style_picker(parent: Control) -> void:
	var heading := Label.new(); heading.text = "ASPECTO DE LA CONSOLA"; heading.add_theme_font_size_override("font_size", 11); parent.add_child(heading)
	for id in Palette.IDS:
		var definition: Dictionary = Palette.data(id)
		var button := Button.new(); button.name = "DmStyle_" + id
		button.custom_minimum_size = Vector2(0, 92)
		button.set_meta("dm_active", id == style_id)
		button.tooltip_text = definition.description
		button.pressed.connect(func(): select_style(id))
		parent.add_child(button)
		var row := HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10; row.offset_right = -10; row.offset_top = 10; row.offset_bottom = -10
		row.add_theme_constant_override("separation", 10); button.add_child(row)
		var preview := TextureRect.new()
		var image := Image.new(); image.load_svg_from_string(FileAccess.get_file_as_string("res://dm_style/art/" + id + "-preview.svg"))
		preview.texture = ImageTexture.create_from_image(image); preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; preview.custom_minimum_size = Vector2(64, 60)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(preview)
		var labels := VBoxContainer.new(); labels.mouse_filter = Control.MOUSE_FILTER_IGNORE; labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(labels)
		var title := Label.new(); title.text = definition.name; title.add_theme_font_size_override("font_size", 15); title.set_meta("dm_heading", true); labels.add_child(title)
		var detail := Label.new(); detail.text = definition.description; detail.add_theme_font_size_override("font_size", 11); detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; labels.add_child(detail)
		for label in [title, detail]: label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(HSeparator.new())

	var states:=Button.new(); states.name="DmConditionStyles"; states.text="Estados de personajes · 3 acabados"
	states.custom_minimum_size=Vector2(0,48); parent.add_child(states)
	states.pressed.connect(func(): preload("res://sprites/condition_overlay_picker.gd").open(ui.combat_controller))

func portrait(actor: Dictionary, pixels: int = 42) -> Control:
	var presentation=load("res://character_sheet/presentation.gd")
	var live_token=ui.tokens_by_node.get(actor.get("node_name",""))
	if presentation.PROFILES.has(str(actor.get("id",""))) or live_token and live_token.has_meta("appearance_portrait"):
		var medallion=presentation.Medallion.new(); medallion.name="DmActorPortrait_"+str(actor.get("id","")); medallion.texture=presentation.portrait(actor,live_token); medallion.custom_minimum_size=Vector2(pixels,pixels); return medallion
	var view := TextureRect.new(); view.name = "DmActorPortrait_" + str(actor.get("id", ""))
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2(pixels, pixels); view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var token = ui.tokens_by_node.get(actor.get("node_name", ""))
	if token:
		var profile: Dictionary = token.char_profile
		var frames: Array = profile.get("dir_idle", {}).get("s", {}).get("frames", [])
		if not frames.is_empty():
			var original: Texture2D = frames[0].tex
			var bust := AtlasTexture.new(); bust.atlas = original
			bust.region = Rect2(original.get_width() * .15, 0, original.get_width() * .7, original.get_height() * .52)
			view.texture = bust
	return view

func glyph(id: String, pixels: int = 20) -> TextureRect:
	var view := TextureRect.new(); view.texture = icon(id)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2(pixels, pixels); view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_meta("dm_glyph", true)
	return view

func rail_button(button: Button, text: String, icon_id: String) -> void:
	button.text = ""
	button.set_meta("dm_icon_processed", true)
	button.tooltip_text = text
	button.custom_minimum_size = Vector2(56, 64)
	var column := VBoxContainer.new(); column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 8; column.offset_bottom = -6
	column.add_theme_constant_override("separation", 3); button.add_child(column)
	var picture := glyph(icon_id, 24); picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL; column.add_child(picture)
	var label := Label.new(); label.text = text; label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12); label.mouse_filter = Control.MOUSE_FILTER_IGNORE; column.add_child(label)

func _remember(control: Control) -> void:
	var key := control.get_instance_id()
	if _originals.has(key): return
	var saved := {"node":weakref(control), "styles":{}, "colors":{}, "fonts":{}, "icons":{}}
	for property in ["grabber", "grabber_highlight", "grabber_disabled"]:
		saved.icons[property] = control.get_theme_icon(property) if control.has_theme_icon_override(property) else null
	saved["font_size"] = control.get_theme_font_size("font_size") if control.has_theme_font_size_override("font_size") else null
	if control is Button:
		saved["button"] = {"text":control.text, "icon":control.icon, "expand":control.expand_icon, "minimum":control.custom_minimum_size}
		if control is OptionButton: saved["popup_theme"] = control.get_popup().theme
	for type in ["styles", "colors", "fonts"]:
		var keys: Array = ["panel", "normal", "hover", "pressed", "focus", "disabled", "separator", "slider", "grabber_area", "grabber_area_highlight"] if type == "styles" else ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "icon_normal_color", "icon_hover_color"] if type == "colors" else ["font"]
		for property in keys:
			if type == "styles": saved[type][property] = control.get_theme_stylebox(property) if control.has_theme_stylebox_override(property) else null
			elif type == "colors": saved[type][property] = control.get_theme_color(property) if control.has_theme_color_override(property) else null
			else: saved[type][property] = control.get_theme_font(property) if control.has_theme_font_override(property) else null
	_originals[key] = saved

func _restore_combat() -> void:
	for saved in _originals.values():
		var control = saved.node.get_ref()
		if not is_instance_valid(control): continue
		var engraving = control.get_node_or_null("_DmEngraving")
		if engraving is Engraving:
			control.remove_child(engraving); engraving.queue_free()
		if saved.font_size == null: control.remove_theme_font_size_override("font_size")
		else: control.add_theme_font_size_override("font_size", saved.font_size)
		if saved.has("button"):
			control.text = saved.button.text; control.icon = saved.button.icon
			control.expand_icon = saved.button.expand; control.custom_minimum_size = saved.button.minimum
			if control.has_meta("dm_icon_processed"): control.remove_meta("dm_icon_processed")
		if saved.has("popup_theme"): control.get_popup().theme = saved.popup_theme
		for property in saved.styles:
			if saved.styles[property] == null: control.remove_theme_stylebox_override(property)
			else: control.add_theme_stylebox_override(property, saved.styles[property])
		for property in saved.colors:
			if saved.colors[property] == null: control.remove_theme_color_override(property)
			else: control.add_theme_color_override(property, saved.colors[property])
		for property in saved.fonts:
			if saved.fonts[property] == null: control.remove_theme_font_override(property)
			else: control.add_theme_font_override(property, saved.fonts[property])
		for property in saved.icons:
			if saved.icons[property] == null: control.remove_theme_icon_override(property)
			else: control.add_theme_icon_override(property, saved.icons[property])
		control.remove_meta("dm_skin")
	_originals.clear()
	# set_role updates selection before emitting role_changed. Restoring the old
	# material must preserve the new selection, rather than highlight the DM.
	for role in ui.role_buttons:
		ThemeKit.style_button(ui.role_buttons[role], "pill_active" if role == ui.current_role else "pill", 999, 10, 4)

var _conn_timer: Timer
var _last_conn_version: int = -999

func start_connection_poll(on_change: Callable) -> void:
	if is_instance_valid(_conn_timer): return
	_conn_timer = Timer.new()
	_conn_timer.wait_time = 0.65
	_conn_timer.timeout.connect(func():
		if not is_instance_valid(hud.root) or not hud.root.visible: return
		if not hud.drawer_open or hud.drawer_tab != "connection": return
		var tbl: Node = ui.get_node_or_null("/root/StormwreckTable")
		if tbl == null or not tbl.has_method("get_connection_version"): return
		var ver := int(tbl.call("get_connection_version"))
		if ver != _last_conn_version:
			_last_conn_version = ver
			on_change.call()
	)
	add_child(_conn_timer)
	_conn_timer.start()

func build_connection_drawer(body: Control, on_refresh: Callable) -> void:
	var tbl: Node = ui.get_node_or_null("/root/StormwreckTable")
	body.add_child(ThemeKit.make_eyebrow("CONEXIÓN CON JUGADORES (MÓVIL Y QR)"))
	if tbl and tbl.has_method("get_connection_state"):
		var st: Dictionary = tbl.call("get_connection_state")
		_last_conn_version = int(st.get("version", 0))
		var avail := bool(st.get("available", false))
		var url_str := str(st.get("url", ""))
		var status_lbl := ThemeKit.make_label(
			("Servidor LAN activo · Puerto %d" % int(st.get("port", 47930))) if avail else ("Servidor móvil no disponible (puerto %d)" % int(st.get("port", 47930))),
			12, ThemeKit.COL_HEADING if avail else ThemeKit.COL_MUTED)
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(status_lbl)

		if bool(st.get("ip_mismatch", false)):
			var mismatch := ThemeKit.make_label(
				"⚠ IP local actual (%s) distinta del QR (%s). Comparte el enlace inferior o relanza JUGAR-MESA-GODOT." % [str(st.get("address", "")), str(st.get("baked_address", ""))],
				11, Color(0.95, 0.72, 0.36))
			mismatch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_child(mismatch)

		var qr_tex: Variant = st.get("qr_texture", null)
		if avail and qr_tex != null:
			var qr_frame := PanelContainer.new()
			var qr_sb := StyleBoxFlat.new()
			qr_sb.bg_color = Color(0.97, 0.96, 0.94, 1.0)
			qr_sb.set_corner_radius_all(8)
			qr_sb.set_content_margin_all(10)
			qr_frame.add_theme_stylebox_override("panel", qr_sb)
			qr_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			body.add_child(qr_frame)
			var qr_rect := TextureRect.new()
			qr_rect.texture = qr_tex
			qr_rect.custom_minimum_size = Vector2(180, 180)
			qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			qr_frame.add_child(qr_rect)

		if avail and not url_str.is_empty():
			var url_row := HBoxContainer.new()
			url_row.add_theme_constant_override("separation", 6)
			body.add_child(url_row)
			var url_lbl := ThemeKit.make_label(url_str, 12, ThemeKit.COL_INK)
			url_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			url_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			url_row.add_child(url_lbl)
			var copy_btn := Button.new()
			copy_btn.name = "DmCopyMobileUrlBtn"
			copy_btn.text = "Copiar enlace"
			ThemeKit.style_button(copy_btn, "secondary", 8, 10, 5)
			copy_btn.pressed.connect(func():
				DisplayServer.clipboard_set(url_str)
				copy_btn.text = "✓ Copiado"
			)
			url_row.add_child(copy_btn)

		var fw_tip := ThemeKit.make_label(
			"Si el móvil se queda cargando sin abrir, verifica en Windows que el Wi-Fi esté en perfil Privado (no Público) o permite Godot en Firewall.",
			11, ThemeKit.COL_MUTED)
		fw_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(fw_tip)

		var occupants: Array = st.get("occupants", [])
		var occ_lbl := ThemeKit.make_label(
			"En la mesa: " + (" · ".join(occupants) if not occupants.is_empty() else "sin móviles conectados"),
			12, ThemeKit.COL_INK)
		occ_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(occ_lbl)

		var occupied_ids: Array = st.get("occupied_ids", [])
		var actors_map: Dictionary = st.get("actors", {})
		if not occupied_ids.is_empty():
			var rel_row := HBoxContainer.new()
			rel_row.add_theme_constant_override("separation", 6)
			body.add_child(rel_row)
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
			var req_card := ThemeKit.make_window_panel(ThemeKit.COL_GOLD, 8)
			body.add_child(req_card)
			var rvb := VBoxContainer.new()
			rvb.add_theme_constant_override("separation", 6)
			req_card.add_child(rvb)
			var aname := str(actors_map.get(pend.get("actor", ""), pend.get("actor", "")))
			var desc := "%s · Interactuar cerca" % aname if str(pend.get("kind", "")) == "interact" else "%s · d%d = %d" % [aname, int(pend.get("sides", 20)), int(pend.get("value", 1))]
			rvb.add_child(ThemeKit.make_label("Móvil: " + desc, 12, ThemeKit.COL_HEADING))
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 6)
			rvb.add_child(brow)
			var ok_b := Button.new()
			ok_b.text = "✓ Aprobar" if str(pend.get("kind", "")) == "interact" else "✓ Registrar"
			ok_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(ok_b, "primary", 6, 8, 4)
			ok_b.pressed.connect(func():
				tbl.call("resolve_pending_roll", true)
				on_refresh.call()
			)
			brow.add_child(ok_b)
			var no_b := Button.new()
			no_b.text = "✕ Descartar"
			no_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeKit.style_button(no_b, "danger", 6, 8, 4)
			no_b.pressed.connect(func():
				tbl.call("resolve_pending_roll", false)
				on_refresh.call()
			)
			brow.add_child(no_b)
	else:
		var solo := ThemeKit.make_label("Escena ejecutada sin servidor StormwreckTable. Inicia JUGAR-MESA-GODOT para habilitar QR y móviles.", 12, ThemeKit.COL_MUTED)
		solo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(solo)

	body.add_child(HSeparator.new())
	body.add_child(ThemeKit.make_eyebrow("PROYECTOR Y SEGUNDA PANTALLA"))
	var proj_open := bool(tbl.call("is_projector_window_open")) if (tbl and tbl.has_method("is_projector_window_open")) else false
	var pstate := ThemeKit.make_label(
		"Ventana proyector: %s · Pantalla actual: %s" % ["Abierta" if proj_open else "Cerrada", "Proyector [F3]" if ui.current_role == "projector" else "DM"],
		12, ThemeKit.COL_INK)
	pstate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(pstate)

	if tbl and tbl.has_method("toggle_projector_window"):
		var win_btn := Button.new()
		win_btn.name = "DmConnectionProjectorWinBtn"
		win_btn.text = "✕ Cerrar ventana de proyector" if proj_open else "🖥 Abrir ventana de proyector"
		ThemeKit.style_button(win_btn, "danger" if proj_open else "primary", 8, 10, 6)
		win_btn.pressed.connect(func():
			tbl.call("toggle_projector_window")
			on_refresh.call()
		)
		body.add_child(win_btn)

	var view_btn := Button.new()
	view_btn.name = "DmConnectionSwitchProjRoleBtn"
	view_btn.text = "📺 Cambiar esta ventana a Proyector [F3]"
	ThemeKit.style_button(view_btn, "secondary", 8, 10, 6)
	view_btn.pressed.connect(func(): ui.set_role("projector"))
	body.add_child(view_btn)

	if ui.camera:
		var share := CheckButton.new()
		share.text = "Compartir cámara DM con proyector"
		share.button_pressed = bool(ui.camera.get("share_camera"))
		share.toggled.connect(func(enabled): ui.camera.set("share_camera", enabled))
		body.add_child(share)
