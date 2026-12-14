extends Control

const Assets = preload("res://assets.gd")
const Rig = preload("res://rig.gd")
const Motion = preload("res://motions.gd")
const Exporter = preload("res://exporter.gd")

const SURFACE := Color("17212a")
const INK := Color("e5ebee")
const MUTED := Color("9aacbc")
const ACCENT := Color("83e0d1")

var source := Assets.new()
var exporter := Exporter.new()
var rigs: Array[Node2D] = []
var cards: Array[PanelContainer] = []
var stage_labels: Array[Label] = []
var status: Label
var sample_label: Label
var transport: Button
var timeline: HSlider
var frame_count: SpinBox
var speed: SpinBox
var method: OptionButton
var export_button: Button
var pngs: CheckBox
var sheet: CheckBox
var mesh: CheckBox
var guides: CheckBox
var anchors: CheckBox
var parts: OptionButton
var directory: FileDialog
var clip := "walk"
var playhead := 0.0
var playing := false
var frame := 0
var attachment: Texture2D
var selected_part := ""

class Preview extends Control:
	var rig: Node2D
	var canvas := Rect2()
	var cell_size: Vector2i

	func arrange() -> void:
		var available := (size - Vector2(18, 18)).max(Vector2.ONE)
		var scale_factor := minf(available.x / cell_size.x, available.y / cell_size.y)
		var resolution := Vector2(cell_size) * scale_factor
		canvas = Rect2((size - resolution) * 0.5, resolution)
		rig.position = canvas.position
		rig.scale = Vector2.ONE * scale_factor
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0e151d"))
		var checker := 15.0
		for y in ceili(canvas.size.y / checker):
			for x in ceili(canvas.size.x / checker):
				var cell := Rect2(canvas.position + Vector2(x, y) * checker, Vector2.ONE * checker)
				draw_rect(cell.intersection(canvas), Color("263644") if (x + y) % 2 == 0 else Color("2b3d4c"))
		draw_rect(canvas, Color("465766"), false, 1)

func _ready() -> void:
	theme = _studio_theme()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	var header := HBoxContainer.new()
	var title := _label("Dungeons Sprite Studio", 30, INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_label("TRINITY  /  PRODUCCIÓN DE SPRITES", 13, ACCENT))
	layout.add_child(header)
	var repo := Assets.option("--repo")
	if repo.is_empty():
		repo = ProjectSettings.globalize_path("res://../../").simplify_path()
	if not source.load_profile(repo):
		var error := _label(source.problem, 18, Color("ffc36e"))
		error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		layout.add_child(error)
		if not Assets.option("--demo-out").is_empty():
			push_error(source.problem)
			get_tree().quit(1)
		return
	_make_selectors(layout)
	_make_previews(layout)
	_make_transport(layout)
	_make_export(layout)
	add_child(exporter)
	exporter.setup(source)
	_select_clip("walk")
	_set_frame(4)
	var out := Assets.option("--demo-out")
	if not out.is_empty():
		call_deferred("_demo", out)

func _make_selectors(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	layout.add_child(row)
	var character := OptionButton.new()
	character.add_item(source.profile.name)
	_field(row, "Personaje", character)
	var perspective := OptionButton.new()
	perspective.add_item(source.profile.perspective)
	_field(row, "Perspectiva", perspective)
	var animations := OptionButton.new()
	var keys := Motion.CLIPS.keys()
	for id in keys:
		animations.add_item(Motion.CLIPS[id][0])
	animations.select(keys.find(clip))
	animations.item_selected.connect(func(index: int): _select_clip(keys[index]))
	_field(row, "Animación", animations)
	parts = OptionButton.new()
	parts.add_item("Todas las piezas")
	for item: Dictionary in source.profile.pieces:
		parts.add_item(item.id.replace("_", " ").capitalize())
	parts.item_selected.connect(func(index: int):
		selected_part = "" if index == 0 else source.profile.pieces[index - 1].id
		_show_frame())
	_field(row, "Inspeccionar", parts)
	var comparison := OptionButton.new()
	for label in ["A / B / C", "A · Original", "B · Esqueleto", "C · Híbrido"]:
		comparison.add_item(label)
	comparison.item_selected.connect(func(index: int):
		for i in cards.size():
			cards[i].visible = index == 0 or i == index - 1)
	_field(row, "Comparación", comparison)

func _make_previews(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	layout.add_child(row)
	var labels := ["A   Original", "B   Esqueleto", "C   Híbrido"]
	for i in labels.size():
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _box(SURFACE, Color("31414f"), 8, 11))
		row.add_child(card)
		cards.append(card)
		var column := VBoxContainer.new()
		card.add_child(column)
		column.add_child(_label(labels[i], 18, ACCENT if i == 2 else INK))
		var view := Preview.new()
		view.clip_contents = true
		view.cell_size = source.size
		view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		view.custom_minimum_size = Vector2(100, 260)
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(view)
		var rig := Rig.new()
		view.rig = rig
		view.add_child(rig)
		rig.build(source)
		view.resized.connect(view.arrange)
		view.call_deferred("arrange")
		rigs.append(rig)
		var note := _label("", 13, MUTED)
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		column.add_child(note)
		stage_labels.append(note)

func _make_transport(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	layout.add_child(row)
	transport = _button(row, "Reproducir", _toggle_play)
	_button(row, "◀", func(): _step(-1)).tooltip_text = "Fotograma anterior"
	_button(row, "▶", func(): _step(1)).tooltip_text = "Fotograma siguiente"
	timeline = HSlider.new()
	timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline.step = 1
	timeline.value_changed.connect(func(value: float):
		_pause()
		_set_frame(int(value)))
	row.add_child(timeline)
	sample_label = _label("", 14, INK)
	sample_label.custom_minimum_size.x = 78
	row.add_child(sample_label)
	speed = _spin(0.25, 3.0, 0.25, 1.0, "×")
	speed.tooltip_text = "Velocidad de reproducción"
	row.add_child(speed)
	guides = _toggle(row, "Esqueleto", false)
	anchors = _toggle(row, "Anclajes", false)
	mesh = _toggle(row, "Malla", true)
	for toggle in [guides, anchors, mesh]:
		toggle.toggled.connect(func(_value: bool): _show_frame())

func _make_export(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	layout.add_child(row)
	frame_count = _spin(1, 64, 1, 16, "")
	frame_count.value_changed.connect(func(_value: float): _sync_timeline())
	_field(row, "Fotogramas", frame_count, false)
	method = OptionButton.new()
	for text in ["A · Original", "B · Esqueleto", "C · Híbrido"]:
		method.add_item(text)
	method.select(2)
	_field(row, "Método de exportación", method, false)
	pngs = _toggle(row, "PNG individuales", true)
	sheet = _toggle(row, "Lámina", true)
	var prop_dialog := FileDialog.new()
	prop_dialog.title = "Cargar utilería PNG independiente"
	prop_dialog.access = FileDialog.ACCESS_FILESYSTEM
	prop_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	prop_dialog.filters = PackedStringArray(["*.png ; PNG"])
	add_child(prop_dialog)
	prop_dialog.file_selected.connect(_load_prop)
	_button(row, "Cargar objeto…", func(): prop_dialog.popup_centered_ratio(0.72))
	_button(row, "Quitar", func():
		attachment = null
		status.text = "Objeto retirado."
		_show_frame())
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	directory = FileDialog.new()
	directory.title = "Carpeta para la exportación"
	directory.access = FileDialog.ACCESS_FILESYSTEM
	directory.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	directory.dir_selected.connect(_export)
	add_child(directory)
	export_button = _button(row, "Exportar…", func():
		_pause()
		directory.popup_centered_ratio(0.72))
	export_button.add_theme_color_override("font_color", ACCENT)
	status = _label("", 14, MUTED)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	layout.add_child(status)

func _load_prop(path: String) -> void:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty() or image.get_width() > 1024 or image.get_height() > 1024:
		status.text = "Usa un PNG de utilería de hasta 1024 × 1024 px."
		return
	attachment = ImageTexture.create_from_image(image)
	status.text = "Objeto cargado · el origen del PNG se fija a la mano cercana."
	_show_frame()

func _select_clip(id: String) -> void:
	_pause()
	clip = id
	frame = 0
	frame_count.set_value_no_signal(Motion.CLIPS[id][1])
	method.set_item_disabled(0, not source.originals.has(clip))
	if method.is_item_disabled(method.selected):
		method.select(2)
	status.text = "%d × %d px  ·  Perfil izquierdo  ·  Candidata de producción" % [source.size.x, source.size.y]
	_sync_timeline()

func _sync_timeline() -> void:
	timeline.max_value = frame_count.value - 1
	_set_frame(clampi(frame, 0, int(frame_count.value) - 1))

func _set_frame(index: int) -> void:
	frame = index
	playhead = Motion.phase_for(frame, int(frame_count.value), Motion.CLIPS[clip][3])
	_show_frame()

func _show_frame() -> void:
	var phase := Motion.phase_for(frame, int(frame_count.value), Motion.CLIPS[clip][3])
	for i in rigs.size():
		var rig := rigs[i]
		rig.guides.show_bones = guides.button_pressed and i != 0
		rig.guides.show_anchors = anchors.button_pressed and (i != 0 or source.originals.has(clip))
		rig.solo = selected_part
		rig.use_mesh = mesh.button_pressed
		rig.prop.texture = attachment
		rig.show_pose(clip, phase, i)
	stage_labels[0].text = "Pose original %02d" % (rigs[0].current_source + 1) if rigs[0].current_source >= 0 else "Sin original de perfil catalogado"
	stage_labels[1].text = "Piezas rígidas · 16 huesos"
	stage_labels[2].text = "Corrección original %02d" % (rigs[2].current_source + 1) if rigs[2].current_source >= 0 else "Piezas intercambiables" + (" y malla textil" if mesh.button_pressed else "")
	timeline.set_value_no_signal(frame)
	sample_label.text = "%02d / %02d" % [frame + 1, int(frame_count.value)]

func _pause() -> void:
	playing = false
	transport.text = "Reproducir"

func _toggle_play() -> void:
	if playing:
		_pause()
	else:
		if not Motion.CLIPS[clip][3] and frame == int(frame_count.value) - 1:
			_set_frame(0)
		playing = true
		transport.text = "Pausar"

func _step(offset: int) -> void:
	_pause()
	var count := int(frame_count.value)
	var index := frame + offset
	_set_frame(posmod(index, count) if Motion.CLIPS[clip][3] else clampi(index, 0, count - 1))

func _process(delta: float) -> void:
	if not playing:
		return
	var count := int(frame_count.value)
	var loop: bool = Motion.CLIPS[clip][3]
	playhead += delta * speed.value / float(Motion.CLIPS[clip][2])
	if loop:
		playhead = fposmod(playhead, 1.0)
	elif playhead >= 1.0:
		playhead = 1.0
		_pause()
	var next_frame := mini(floori(playhead * (count if loop else count - 1) + 0.00001), count - 1)
	if next_frame != frame:
		frame = next_frame
		_show_frame()

func _export(folder: String) -> void:
	if exporter.active:
		return
	export_button.disabled = true
	status.text = "Exportando…"
	var result := await exporter.sequence(folder, clip, method.selected, int(frame_count.value),
		pngs.button_pressed, sheet.button_pressed, mesh.button_pressed, attachment)
	status.text = str(result.get("error", "Exportación terminada · " + str(result.get("folder", ""))))
	status.tooltip_text = status.text
	export_button.disabled = false

func _demo(out: String) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("La demostración requiere ejecutar Godot con su ventana.")
		get_tree().quit(1)
		return
	var library_result := source.save_library(out.path_join("biblioteca-trinity-w"))
	if library_result != OK:
		push_error("No se pudo guardar la biblioteca: " + error_string(library_result))
		get_tree().quit(1)
		return
	await RenderingServer.frame_post_draw
	_set_frame(4)
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png(out.path_join("studio.png")) != OK:
		push_error("No se pudo guardar la captura de Studio.")
		get_tree().quit(1)
		return
	for i in 3:
		var result := await exporter.sequence(out, "walk", i, 16, true, true, true)
		print(JSON.stringify(result))
		if result.has("error"):
			get_tree().quit(1)
			return
	for id in Motion.CLIPS:
		if id == "walk":
			continue
		var result := await exporter.sequence(out, id, 2, Motion.CLIPS[id][1], false, true, true)
		print(JSON.stringify(result))
		if result.has("error"):
			get_tree().quit(1)
			return
	get_tree().quit()

func _field(row: HBoxContainer, text: String, input: Control, expand := true) -> void:
	var column := VBoxContainer.new()
	if expand:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_label(text, 13, MUTED))
	column.add_child(input)
	row.add_child(column)

func _button(row: HBoxContainer, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	row.add_child(button)
	return button

func _toggle(row: HBoxContainer, text: String, pressed: bool) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = pressed
	row.add_child(check)
	return check

func _spin(minimum: float, maximum: float, step: float, value: float, suffix: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.value = value
	spin.suffix = suffix
	return spin

static func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

static func _box(color: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, padding)
	return box

static func _studio_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 15
	for type in ["Button", "OptionButton", "LineEdit"]:
		result.set_color("font_color", type, INK)
		result.set_stylebox("normal", type, _box(SURFACE, Color("34495a"), 6, 8))
		result.set_stylebox("hover", type, _box(Color("253946"), Color("577484"), 6, 8))
		result.set_stylebox("pressed", type, _box(Color("27444d"), ACCENT, 6, 8))
	return result
