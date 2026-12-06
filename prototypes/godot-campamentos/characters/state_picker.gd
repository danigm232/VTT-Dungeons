extends RefCounted
const Registry = preload("res://characters/registry.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

static func open(controller: Node) -> void:
	if controller == null or controller.ui.current_role != "dm":
		return
	controller._clear(controller.dialog)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	controller.dialog.add_child(list)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	list.add_child(hdr)
	var heading := Label.new()
	heading.text = "Aspecto de los estados"
	heading.add_theme_font_size_override("font_size", 19)
	heading.set_meta("dm_heading", true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(heading)
	var x_btn := Button.new()
	x_btn.text = "✕"
	x_btn.set_meta("dm_ghost", true)
	x_btn.pressed.connect(controller.dialog.hide)
	hdr.add_child(x_btn)

	list.add_child(HSeparator.new())

	var hint := Label.new()
	hint.text = "Los efectos siguen la silueta y animación real. Estos ajustes cambian el acabado visual sin alterar las reglas ni las condiciones."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 440
	hint.add_theme_color_override("font_color", ThemeKit.COL_MUTED)
	list.add_child(hint)

	var card := PanelContainer.new()
	card.set_meta("dm_card", true)
	list.add_child(card)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 8)
	card.add_child(cvb)

	var who_lbl := ThemeKit.make_eyebrow("MINIATURA VISIBLE")
	cvb.add_child(who_lbl)
	var who := OptionButton.new()
	who.name = "ConditionActorChoice"
	cvb.add_child(who)
	var ids: Array = []
	for id in controller.rules.actors:
		var body: Node3D = controller.token(id)
		if body and body.is_visible_in_tree():
			ids.append(id)
			who.add_item(str(controller.rules.actors[id].name))

	var service = controller.get_node("CharacterAppearanceService")

	var int_row := HBoxContainer.new()
	cvb.add_child(int_row)
	var label := Label.new()
	label.text = "Intensidad visual"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	int_row.add_child(label)
	var val_lbl := Label.new()
	val_lbl.text = "70 %"
	val_lbl.set_meta("dm_tone", "accent")
	val_lbl.set_meta("dm_bold", true)
	int_row.add_child(val_lbl)

	var amount := HSlider.new()
	amount.min_value = 0
	amount.max_value = 1
	amount.step = 0.05
	amount.custom_minimum_size.x = 400
	cvb.add_child(amount)

	cvb.add_child(ThemeKit.make_eyebrow("TRATAMIENTO Y CAUSA"))
	var choice := OptionButton.new()
	choice.name = "ConditionStyleChoice"
	for title in ["Contorno sutil", "Material sobre el cuerpo", "Material y contorno"]:
		choice.add_item(title)
	cvb.add_child(choice)

	var binding := OptionButton.new()
	binding.add_item("Causa visual de la restricción…")
	binding.set_item_metadata(0, "")
	for key in Registry.data().bindings:
		binding.add_item(str(Registry.data().bindings[key].name))
		binding.set_item_metadata(binding.item_count - 1, key)
	cvb.add_child(binding)

	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(420, 32)
	note.add_theme_color_override("font_color", ThemeKit.COL_MUTED)
	cvb.add_child(note)

	var refresh := func():
		if ids.is_empty():
			amount.editable = false
			choice.disabled = true
			note.text = "No hay miniaturas visibles en este mapa."
			return
		var visual = service.actor(str(ids[who.selected]))
		amount.set_value_no_signal(visual.intensity)
		val_lbl.text = "%d %%" % roundi(float(visual.intensity) * 100.0)
		choice.select(visual.treatment)
		note.text = "Estados actuales: " + (", ".join(controller.rules.actors[ids[who.selected]].conditions) if not controller.rules.actors[ids[who.selected]].conditions.is_empty() else "ninguno")

	who.item_selected.connect(func(_index): refresh.call())
	amount.value_changed.connect(func(value):
		val_lbl.text = "%d %%" % roundi(float(value) * 100.0)
		if not ids.is_empty():
			service.appearance_preferences(str(ids[who.selected]), {"intensity": value})
	)
	choice.item_selected.connect(func(index):
		if not ids.is_empty():
			service.appearance_preferences(str(ids[who.selected]), {"treatment": index})
	)
	binding.item_selected.connect(func(index):
		if index > 0 and not ids.is_empty():
			service.set_cause(str(ids[who.selected]), str(binding.get_item_metadata(index)))
			refresh.call()
	)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	list.add_child(footer)
	var edit := Button.new()
	edit.text = "Editar condiciones de esta ficha"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.set_meta("dm_primary", true)
	edit.set_meta("dm_icon", "sliders")
	edit.pressed.connect(func():
		if not ids.is_empty():
			controller.edit_combatant(str(ids[who.selected]))
	)
	footer.add_child(edit)
	var close := Button.new()
	close.text = "Cerrar"
	close.pressed.connect(controller.dialog.hide)
	footer.add_child(close)

	refresh.call()
	controller.dialog.show()
