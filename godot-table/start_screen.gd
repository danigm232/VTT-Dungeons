extends ColorRect

const Kit = preload("res://scripts/vtt_ui_theme.gd")
var destination := OptionButton.new()
var role := OptionButton.new()
var enter := Button.new()
var status := Label.new()

func setup(table: Node) -> void:
	name = "TableStart"
	color = Kit.COL_BG.darkened(0.25)
	color.a = 1.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Kit.make_panel_style(Kit.COL_PANEL, Kit.COL_GOLD, 16, 32, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(Kit.make_label("D U N G E O N S", 15, Kit.COL_GOLD))
	box.add_child(Kit.make_label("Isla de las Tempestades", 27, Kit.COL_HEADING, true))
	box.add_child(HSeparator.new())
	box.add_child(Kit.make_label("Mapa de inicio", 18))
	for id in table.MAPS:
		destination.add_item(table.MAPS[id][0])
		destination.set_item_metadata(destination.item_count - 1, id)
	box.add_child(destination)
	box.add_child(Kit.make_label("Entrar como", 18))
	role.add_item("Jugador")
	role.add_item("DM · Director de juego")
	role.item_selected.connect(func(index): table.sync_active_role("dm" if index == 1 else "player"))
	box.add_child(role)
	for control in [destination, role, enter]:
		control.custom_minimum_size = Vector2(420, 50)
		Kit.style_button(control, "primary" if control == enter else "secondary", 8, 14, 8)
		control.add_theme_font_size_override("font_size", 20)
	enter.text = "Entrar en la mesa"
	box.add_child(enter)
	var demo := Button.new()
	demo.name = "DioramaP1"
	demo.text = "Probar diorama 2D · Retiro → Pleamar"
	demo.tooltip_text = "Recorrido local independiente · Esc para volver al inicio"
	Kit.style_button(demo, "secondary", 8, 14, 8)
	demo.add_theme_font_size_override("font_size", 18)
	demo.pressed.connect(table.open_diorama)
	box.add_child(demo)
	table.add_lab_button(box)
	status.add_theme_color_override("font_color", Kit.COL_DANGER_TEXT)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.hide()
	box.add_child(status)
	enter.pressed.connect(func():
		if not visible or enter.disabled: return
		enter.disabled = true
		table.sync_active_role("dm" if role.selected == 1 else "player")
		var loader = table.loader
		if role.selected == 0 and loader.session.join("desktop", loader.local_character):
			loader.session.clients.desktop.ready = true
		else:
			loader.session.leave("desktop")
		if table.switch_map(destination.get_item_metadata(destination.selected)):
			hide()
		else:
			retry()
	)
	destination.grab_focus()

func retry() -> void:
	enter.disabled = false
	status.text = "No se pudo abrir el mapa. Elige otro o vuelve a intentarlo."
	status.show()
	show()
	destination.grab_focus()
