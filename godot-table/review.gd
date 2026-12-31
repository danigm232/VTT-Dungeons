extends CanvasLayer

const Store = preload("res://table/review_store.gd")
const Marks = preload("res://table/review_marks.gd")
const Context = preload("res://table/review_context.gd")
const Gallery = preload("res://table/review_gallery.gd")
const Remote = preload("res://table/review_remote.gd")
const TOOLS = ["Pin","Zona","Flecha","Trazo","Luz","Objeto","Borrar"]
const COLORS = ["ffce58","ff596c","49e5eb","f7f8ff"]
var ink := "ffce58"
var thickness := 6
var swatches := []
var eye: Button
var extra: HBoxContainer
var counter: Label
var undo_button: Button
var redo_button: Button
var store := Store.new()
var logbook = preload("res://table/review_log.gd").new()
var table
var ctx
var remote
var launch: Button
var screen: Control
var surface
var bar: PanelContainer
var input: LineEdit
var status: Label
var scope: OptionButton
var gallery
var live
var val_bar: PanelContainer
var val_compare: ColorRect
var val_body: VBoxContainer
var val_scroll: ScrollContainer
var val_pip: PanelContainer
var val_pip_img: TextureRect
var val_pip_after_img: TextureRect
var val_pip_after_box: VBoxContainer
var val_pip_after_lbl: Label
var val_pip_lbl: Label
var val_pip_mode := "dual"
var val_pip_open := true
var val_note: LineEdit
var val_title: Label
var val_info: Label
var val_collapse_btn: Button
var val_side_btn: Button
var val_marks_btn: Button
var val_antes_btn: Button
var val_side := "right"
var val_drag := false
var val_pip_drag := false
var val_collapsed := false
var val_vp_connected := false
var _val_cam_panning := false
var _val_cam_offset_active := false
var _val_cam_pan := Vector2.ZERO
var _val_cam_zoom := 1.0
var _val_cam_base_offset := Vector2.ZERO
var _val_cam_base_zoom := Vector2.ONE
var _val_cam_base_pos := Vector2.ZERO
var _val_cam_hold_2d := false
var _val_travel_was_paused := false
var _val_travel_map_ref: Node = null
var val_queue: Array[String] = []
var val_index := -1
var val_item := {}
var pending_validate := false
var _val_only_validate := false
var item := {}
var redo := []
var undo_stack := []
var tool := 0
var drawing := false
var drag := false
var busy := false
var dirty := false
var original := PackedByteArray()
var session_original := PackedByteArray()
var session_snapshot := {}
var session_batch := ""
var session_saved := []
var session_marks
var session_strip: HFlowContainer
var session_highlight := 0
var general_btn: Button
var general_row: HBoxContainer
var general_input: LineEdit
var editing_saved_id := ""
var editor_bar_bottom := false
var editor_bar_custom_pos := Vector2(-1, -1)
var dictate_target_general := false
var cat_select: OptionButton
var priority_select: OptionButton
var next_note_btn: Button
var locked_map
var previous_mode := 0
var timer: Timer
var recording := false
var buffering := false
var frames := []
var last := 0
var clip := []
var speech := {}
var pending := {}
var logger_active := false
const LAUNCH_TEXT := "F8 · Revisar"
var role := ""
var second_window := false
var role_epoch := 0
var captured_actors := []

func _ready():
	second_window = get_parent() is Window
	table = get_parent().get_parent() if second_window else get_parent()
	layer = 1200
	process_mode = Node.PROCESS_MODE_ALWAYS
	ctx = Context.new(table,self)
	if table.loader is Node:
		table.loader.map_entered.connect(_after_load)
	remote = Remote.new(self)
	launch = button(self,LAUNCH_TEXT,toggle,"Dungeons Review · F8",true)
	launch.reset_size()
	launch.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	launch.position.x -= 14
	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = .65
	timer.timeout.connect(autosave)
	add_child(timer)
	role_changed()

func role_changed():
	var next_role: String = "projector" if second_window else table.active_role
	if role != next_role:
		role_epoch += 1
		close()
		stop_live()
		frames.clear()
		clip.clear()
		pending.clear()
		pending_validate = false
		val_queue.clear()
		val_index = -1
		val_item.clear()
		remote.reset()
		recording = false
		buffering = false
		role = next_role
	visible = role in ["dm","player","projector"]
	set_process(recording or buffering or is_instance_valid(live) or not speech.is_empty())
	set_process_input(visible)
	if visible and not logger_active:
		OS.add_logger(logbook)
		logger_active = true
	elif not visible and logger_active:
		OS.remove_logger(logbook)
		logger_active = false

func _exit_tree():
	if is_instance_valid(screen): autosave()
	if logger_active: OS.remove_logger(logbook)

func can_read(data: Dictionary) -> bool:
	return role=="dm" or data.get("role","dm")==role

func records() -> Array:
	return store.all().filter(can_read)

func style(color: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.set_corner_radius_all(10)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box

func button(parent,title,action,tip := "",primary := false) -> Button:
	var b := Button.new()
	b.text = title
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(42,42)
	b.add_theme_stylebox_override("normal",style("6651cb" if primary else "252836"))
	b.add_theme_stylebox_override("hover",style("494661"))
	b.add_theme_stylebox_override("pressed",style("604ace"))
	b.add_theme_color_override("font_color",Color("f6f5ff"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func options(parent,values,index := 0) -> OptionButton:
	var select := OptionButton.new()
	for value in values: select.add_item(value)
	select.select(index)
	parent.add_child(select)
	return select

func full(node,parent):
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

func safe_frame() -> bool:
	if not visible or (not second_window and table.active_role!=role): return false
	if ctx.loading() and not second_window and table.loader.role!=role: return false
	for node in get_viewport().find_children("*","TextureRect",true,false):
		if node.texture and node.texture==table.dm_qr_texture and node.is_visible_in_tree(): return false
	# A regenerated QR may still have the previous texture for one frame.
	for node in get_viewport().find_children("*","Button",true,false):
		if node.text=="Copiar enlace DM" and node.is_visible_in_tree(): return false
	return true

func snapshot() -> Dictionary:
	var data: Dictionary = ctx.snapshot()
	if data.has("loading"):
		data.characters = captured_actors.duplicate(true)
		data.loading.renderer = "res://loading/loading_stage.gd"
	data.role = role
	data.errors = logbook.snapshot()
	data.merge({"id":store.new_id(),"comment":"","history":[],"state":"Pendiente","draft":true,
		"priority":"P2","category":"General","marks":[],"files":[],"attachments":[]})
	return data

func capture() -> Image:
	if not safe_frame() or is_instance_valid(screen) or is_instance_valid(gallery) or busy: return null
	busy = true
	var epoch := role_epoch
	captured_actors = []
	var stage = table.loader.stage if ctx.loading() and not second_window else null
	if is_instance_valid(stage):
		stage.set_meta("review_actors",captured_actors)
		stage.queue_redraw()
	launch.hide()
	if is_instance_valid(live): live.hide()
	await RenderingServer.frame_post_draw
	if is_instance_valid(stage): stage.remove_meta("review_actors")
	var image: Image
	if epoch==role_epoch and safe_frame() and DisplayServer.get_name()!="headless":
		image = get_viewport().get_texture().get_image()
		if image and image.get_width()>1920: image.resize(1920,roundi(image.get_height()*1920.0/image.get_width()))
	launch.show()
	if is_instance_valid(live): live.show()
	busy = false
	return image

func toggle():
	if busy or not visible: return
	if is_instance_valid(gallery):
		close()
		return
	if is_instance_valid(screen):
		close()
		return
	if is_instance_valid(live) or is_instance_valid(val_bar):
		stop_live()
		return
	if recording or buffering:
		clip = frames.duplicate()
		frames.clear()
		recording = false
		buffering = false
		launch.text = LAUNCH_TEXT
	var image = await capture()
	if image: edit(snapshot(),image)
	elif visible: launch.text = "F8 · Cierra QR privado"

func edit(data: Dictionary,image: Image):
	lock_map()
	item = data
	session_saved.clear()
	session_highlight = 0
	session_batch = ""
	session_original.clear()
	session_snapshot.clear()
	var can_multi: bool = bool(data.get("draft", false)) and not data.has("revision")
	if can_multi:
		session_original = image.save_jpg_to_buffer(.9)
		original = session_original
		item.original_sha256 = hash_bytes(original)
		session_snapshot = data.duplicate(true)
		session_snapshot.marks = []
		session_snapshot.comment = ""
		session_snapshot.category = "General"
		session_snapshot.priority = "P2"
		session_snapshot.attachments = []
		session_snapshot.erase("frames")
		session_snapshot.original_sha256 = item.original_sha256
	launch.hide()
	screen = full(Control.new(),self)
	var bg: TextureRect = full(TextureRect.new(),screen)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.texture = ImageTexture.create_from_image(image)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	session_marks = full(Marks.new(),screen)
	session_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface = full(Marks.new(),screen)
	surface.marks = item.marks
	surface.badge = 1 if can_multi else int(data.get("scene_index", 0))
	for i in item.marks.size(): undo_stack.append(item.marks.slice(0,i))
	surface.gui_input.connect(pointer)
	bar = PanelContainer.new()
	var panel := style("131621fc")
	panel.shadow_color = Color(0,0,0,.4)
	panel.shadow_size = 12
	panel.set_border_width_all(1)
	panel.border_color = Color("494960")
	bar.add_theme_stylebox_override("panel",panel)
	screen.add_child(bar)
	var stack := VBoxContainer.new()
	bar.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	var handle := Label.new()
	handle.text = " ⠿  REVIEW "
	handle.add_theme_color_override("font_color",Color("c4b8ff"))
	handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.tooltip_text = "Arrastrar barra"
	handle.gui_input.connect(move_bar)
	row.add_child(handle)
	for i in TOOLS.size():
		var b := button(row,["● Pin","▣ Zona","↗ Flecha","✎ Pintar","◩ Resaltar","◎ Objeto","Borrar"][i],choose.bind(i),TOOLS[i]+" · "+str(i+1))
		b.name = "Tool"+str(i)
	row.add_child(VSeparator.new())
	undo_button = button(row,"↶",undo,"Deshacer · Ctrl+Z")
	redo_button = button(row,"↷",again,"Rehacer · Ctrl+Y")
	eye = button(row,"Ocultar",toggle_marks,"Mostrar u ocultar marcas · H")
	var flip_btn := button(row,"↕",_flip_editor_bar,"Mover barra arriba o abajo")
	flip_btn.custom_minimum_size = Vector2(36, 42)
	button(row,"Galería",browse,"Todas las revisiones · G")
	button(row,"×",close,"Cerrar · Esc")
	var bottom := HBoxContainer.new()
	stack.add_child(bottom)
	swatches.clear()
	for i in COLORS.size():
		var swatch := button(bottom,"●",select_color.bind(i),["Ámbar","Coral","Turquesa","Blanco"][i])
		swatch.custom_minimum_size.x = 34
		swatch.add_theme_font_size_override("font_size",19)
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			swatch.add_theme_color_override(state,Color(COLORS[i]))
		swatches.append(swatch)
	select_color(COLORS.find(ink))
	var width := options(bottom,["Fino","Medio","Grueso"],[3,6,10].find(thickness))
	width.tooltip_text = "Grosor del trazo"
	width.item_selected.connect(func(i): thickness = [3,6,10][i])
	input = LineEdit.new()
	input.placeholder_text = "Nota #1 · ¿Qué cambiarías aquí?" if can_multi else "¿Qué cambiarías aquí?"
	input.text = data.comment
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.add_theme_stylebox_override("normal",style("222534"))
	input.text_submitted.connect(func(_value):
		if can_multi: save_and_next()
		else: commit())
	input.text_changed.connect(func(_value): changed())
	bottom.add_child(input)
	button(bottom,"Más…",toggle_extra,"Categoría, prioridad, coordenadas, voz y vídeo")
	if can_multi:
		general_btn = button(bottom,"General",toggle_general,"Añadir una nota general a toda la escena (se adjunta como contexto a cada nota y como ficha aparte)")
		next_note_btn = button(bottom,"+ Nota  ↵",save_and_next,"Guardar esta nota como independiente y añadir otra en la misma escena · Intro / Ctrl+Intro")
		button(bottom,"Finalizar",commit,"Guardar la nota actual / general y salir de Revisión",true)
	else:
		general_btn = null
		general_row = null
		general_input = null
		next_note_btn = null
		button(bottom,"Guardar  ↵",commit,"Guardar · Intro",true)
	extra = HBoxContainer.new()
	stack.add_child(extra)
	extra.hide()
	scope = options(extra,["Auto","UI","Mundo"])
	if item.has("loading"):
		scope.select(1)
		scope.disabled = true
		scope.tooltip_text = "Carga · "+str(item.loading.get("name",item.loading.skill))+" · "+str(item.location)
	cat_select = options(extra,Store.CATEGORIES,Store.CATEGORIES.find(item.category))
	cat_select.item_selected.connect(func(i): item.category = Store.CATEGORIES[i]; changed())
	priority_select = options(extra,Store.PRIORITIES,Store.PRIORITIES.find(item.priority))
	priority_select.item_selected.connect(func(i): item.priority = Store.PRIORITIES[i]; changed())
	button(extra,"Dictar",func(): dictate(false),"Reconocimiento local de Windows")
	button(extra,"Clip",record.bind(false),"Grabar hasta 30 s · F8 para terminar")
	button(extra,"Últimos 10 s",record.bind(true),"Activar búfer hasta pulsar F8")
	button(extra,"Limpiar",clear_marks,"Quitar todas las marcas de la nota actual · se puede deshacer")
	button(extra,"Descartar",discard_current,"Descartar borrador actual y salir sin guardarlo")
	if can_multi:
		general_row = HBoxContainer.new()
		general_row.add_theme_constant_override("separation", 6)
		general_row.hide()
		var g_lbl := Label.new()
		g_lbl.text = "General:"
		g_lbl.add_theme_font_size_override("font_size", 13)
		g_lbl.add_theme_color_override("font_color", Color("c4b8ff"))
		general_row.add_child(g_lbl)
		general_input = LineEdit.new()
		general_input.placeholder_text = "Nota general para toda la escena (opcional · contexto común + ficha aparte)…"
		general_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		general_input.add_theme_stylebox_override("normal", style("222534"))
		general_input.text_changed.connect(func(_v): _sync_general_btn())
		general_input.text_submitted.connect(func(_v): general_input.release_focus())
		general_row.add_child(general_input)
		var g_mic := button(general_row, "🎤", func(): dictate(true), "Dictar nota general por voz")
		g_mic.custom_minimum_size = Vector2(32, 32)
		var g_clr := button(general_row, "×", func():
			general_input.text = ""
			_sync_general_btn()
		, "Limpiar nota general")
		g_clr.custom_minimum_size = Vector2(32, 32)
		stack.add_child(general_row)
	session_strip = HFlowContainer.new()
	session_strip.add_theme_constant_override("h_separation", 6)
	session_strip.add_theme_constant_override("v_separation", 4)
	session_strip.hide()
	stack.add_child(session_strip)
	var footer := HBoxContainer.new()
	stack.add_child(footer)
	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.clip_text = true
	status.add_theme_color_override("font_color",Color("c4bfdc"))
	footer.add_child(status)
	counter = Label.new()
	counter.add_theme_color_override("font_color",Color("b8adff"))
	footer.add_child(counter)
	update_history()
	choose(0)
	if clip.size(): status.text = "Clip adjunto · %d fotogramas" % clip.size()
	bar.reset_size()
	screen.resized.connect(fit_bar)
	fit_bar()
	if data.has("loading"):
		bar.position = Vector2((screen.size.x - bar.size.x * bar.scale.x) * 0.5, maxf(0.0, screen.size.y - bar.size.y * bar.scale.y - 74.0)).max(Vector2.ZERO)
	elif editor_bar_custom_pos.x >= 0.0 and editor_bar_custom_pos.y >= 0.0:
		bar.position = editor_bar_custom_pos
	elif editor_bar_bottom:
		bar.position = Vector2((screen.size.x - bar.size.x * bar.scale.x) * 0.5, maxf(0.0, screen.size.y - bar.size.y * bar.scale.y - 22.0)).max(Vector2.ZERO)
	else:
		bar.position = Vector2((screen.size.x - bar.size.x * bar.scale.x) * 0.5, 22.0).max(Vector2.ZERO)
	fit_bar()
	if not clip.is_empty(): changed()

func _flip_editor_bar() -> void:
	if not is_instance_valid(bar) or not is_instance_valid(screen): return
	editor_bar_bottom = not editor_bar_bottom
	editor_bar_custom_pos = Vector2(-1, -1)
	var bh := bar.size.y * bar.scale.y
	bar.position.y = maxf(0.0, screen.size.y - bh - 22.0) if editor_bar_bottom else 22.0
	fit_bar()

func fit_bar():
	bar.scale = Vector2.ONE*minf(1.0,(screen.size.x-16)/maxf(bar.size.x,1))
	bar.position = bar.position.clamp(Vector2.ZERO,(screen.size-bar.size*bar.scale).max(Vector2.ZERO))

func toggle_extra():
	extra.visible = not extra.visible
	bar.reset_size()
	fit_bar()

func _general_text() -> String:
	return general_input.text.strip_edges() if is_instance_valid(general_input) else ""

func _sync_general_btn() -> void:
	if not is_instance_valid(general_btn): return
	var has_text := not _general_text().is_empty()
	general_btn.text = "General ✓" if has_text else "General"
	general_btn.add_theme_stylebox_override("normal", style("6651cb" if has_text else "252836"))

func toggle_general() -> void:
	if not is_instance_valid(general_row): return
	general_row.visible = not general_row.visible
	bar.reset_size()
	fit_bar()
	if general_row.visible and is_instance_valid(general_input):
		general_input.grab_focus()

func select_color(i):
	ink = COLORS[i]
	for j in swatches.size():
		var box := style("3c4054" if i==j else "212433")
		box.set_content_margin_all(5)
		box.set_border_width_all(2 if i==j else 0)
		box.border_color = Color(ink)
		swatches[j].add_theme_stylebox_override("normal",box)

func toggle_marks():
	if drawing: return
	surface.visible = not surface.visible
	if is_instance_valid(session_marks): session_marks.visible = surface.visible
	eye.text = "Ocultar" if surface.visible else "Mostrar"

func update_history():
	undo_button.disabled = undo_stack.is_empty()
	redo_button.disabled = redo.is_empty()
	var m_txt := "1 marca" if item.marks.size()==1 else "%d marcas" % item.marks.size()
	if not session_saved.is_empty():
		counter.text = "Nota #%d · %s (%d guard.)" % [session_saved.size() + 1, m_txt, session_saved.size()]
	else:
		counter.text = m_txt

func clear_marks():
	if item.marks.is_empty(): return
	undo_stack.append(item.marks.duplicate())
	item.marks.clear()
	redo.clear()
	changed()

func hash_bytes(bytes: PackedByteArray) -> String:
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(bytes)
	return hash_ctx.finish().hex_encode()

func move_bar(e):
	if e is InputEventMouseButton:
		drag = e.pressed
		if not e.pressed and is_instance_valid(bar):
			editor_bar_custom_pos = bar.position
	if drag and e is InputEventMouseMotion:
		bar.position += e.relative*bar.scale
		fit_bar()

func choose(i):
	if not surface.visible: toggle_marks()
	surface.mouse_default_cursor_shape = Control.CURSOR_CROSS
	tool = i
	for index in TOOLS.size():
		var b = bar.find_child("Tool"+str(index),true,false)
		b.add_theme_stylebox_override("normal",style("6651cb" if index==tool else "252836"))
	status.text = ["Haz clic para colocar un pin y escribe tu comentario","Arrastra para delimitar una zona","Arrastra hacia el objetivo · Mayús para ajustar la dirección","Mantén pulsado y mueve el ratón para pintar","Arrastra para resaltar una zona","Haz clic en el objeto que quieres revisar","Haz clic en una marca para quitarla · Ctrl+Z para recuperar"][i]
	input.release_focus()

func erase_at(p: Vector2):
	for i in range(item.marks.size()-1,-1,-1):
		var m = item.marks[i]
		var start: Vector2 = ctx.v2(m.points[0])*surface.size
		var end: Vector2 = ctx.v2(m.points[-1])*surface.size
		var hit := p.distance_to(start)<20
		if m.kind in ["Zona","Luz"]:
			hit = Rect2(start,end-start).abs().grow(8).has_point(p)
		elif m.kind in ["Flecha","Trazo"]:
			var prev := start
			for xy in m.points:
				var next: Vector2 = ctx.v2(xy)*surface.size
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p,prev,next))<12:
					hit = true
					break
				prev = next
		if hit:
			remove_mark(i)
			return

func anchor_mark(m):
	var xy = m.points[-1] if m.kind=="Flecha" else m.points[0]
	if m.kind=="Flecha": m.tip_anchor = true
	if item.has("loading"):
		var matches := []
		for actor in item.characters:
			if not actor.has("bounds"): continue
			var box = actor.bounds
			if Rect2(box[0],box[1],box[2],box[3]).has_point(ctx.v2(xy)): matches.append(actor)
		if matches.size()==1: m.target = matches[0]
		elif matches.size()>1: m.candidates = matches
	else:
		var anchor := {"points":[xy],"kind":m.kind}
		ctx.anchor(anchor,scope.text)
		anchor.erase("points")
		m.merge(anchor,true)
	status.text = str(m.space)+"  ·  "+str(m.get("node",m.get("world","Pantalla"))).left(90)
	if m.has("target"):
		status.text = "%s  ·  %s  ·  fotograma %d" % [m.target.label,m.target.animation,m.target.frame+1]
	elif m.has("candidates"): status.text = "Personajes superpuestos · indica a cuál te refieres"

func pointer(e):
	if not surface.visible or busy: return
	if not (e is InputEventMouseButton or e is InputEventMouseMotion): return
	var p: Vector2 = e.position.clamp(Vector2.ZERO,surface.size)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT or (tool==6 and e.button_index==1):
			if not drawing: erase_at(p)
			return
		if e.button_index!=1: return
		timer.stop()
		input.release_focus()
		drawing = true
		undo_stack.append(item.marks.duplicate())
		item.marks.append({"points":[ctx.array2(p/surface.size)],"kind":TOOLS[tool],"ink":ink,"width":thickness,"space":"UI"})
		redo.clear()
		surface.queue_redraw()
		return
	if not drawing or item.marks.is_empty(): return
	if e is InputEventMouseButton and e.button_index!=1: return
	var m = item.marks[-1]
	var points: Array = m.points
	if m.kind=="Trazo":
		if p.distance_to(ctx.v2(points[-1])*surface.size)>=1: points.append(ctx.array2(p/surface.size))
	elif m.kind in ["Zona","Flecha","Luz"]:
		if m.kind=="Flecha" and e.shift_pressed:
			var start: Vector2 = ctx.v2(points[0])*surface.size
			var offset := p-start
			p = (start+Vector2.from_angle(snappedf(offset.angle(),PI/4))*offset.length()).clamp(Vector2.ZERO,surface.size)
		if points.size()>1: points.pop_back()
		points.append(ctx.array2(p/surface.size))
	surface.queue_redraw()
	if e is InputEventMouseButton:
		drawing = false
		if m.kind=="Flecha" and p.distance_to(ctx.v2(points[0])*surface.size)<5:
			var tail := p+Vector2(100 if p.x<120 else -100,70 if p.y<90 else -70)
			points[0] = ctx.array2(tail/surface.size)
		anchor_mark(m)
		changed()
		if tool in [0,5]: input.grab_focus()

func remove_mark(index := -1):
	if item.marks.size():
		undo_stack.append(item.marks.duplicate())
		item.marks.remove_at(index if index>=0 else item.marks.size()-1)
		redo.clear()
		changed()

func undo():
	if drawing: return
	if undo_stack.size():
		redo.append(item.marks.duplicate())
		item.marks.assign(undo_stack.pop_back())
		changed()

func again():
	if redo.size():
		undo_stack.append(item.marks.duplicate())
		item.marks.assign(redo.pop_back())
		changed()

func changed():
	dirty = true
	update_history()
	surface.queue_redraw()
	timer.start()

func _is_current_note_empty() -> bool:
	var txt := input.text.strip_edges() if is_instance_valid(input) else str(item.get("comment", "")).strip_edges()
	var marks_arr: Array = item.get("marks", []) if item.get("marks") is Array else []
	return marks_arr.is_empty() and txt.is_empty()

func _refresh_session_ui() -> void:
	if is_instance_valid(session_marks):
		var groups := []
		for entry in session_saved:
			if not editing_saved_id.is_empty() and str(entry.id) == editing_saved_id: continue
			groups.append({"badge": int(entry.index), "marks": entry.marks})
		session_marks.saved_groups = groups
		session_marks.highlight_badge = session_highlight
		session_marks.queue_redraw()
	if is_instance_valid(session_strip):
		for ch in session_strip.get_children():
			session_strip.remove_child(ch)
			ch.queue_free()
		if session_saved.is_empty():
			session_strip.hide()
		else:
			var lead := Label.new()
			lead.text = "Notas en esta escena:"
			lead.add_theme_font_size_override("font_size", 12)
			lead.add_theme_color_override("font_color", Color("b8b0de"))
			session_strip.add_child(lead)
			for entry in session_saved:
				var idx := int(entry.index)
				var eid := str(entry.id)
				var short_txt := str(entry.comment).strip_edges().left(18)
				if short_txt.is_empty(): short_txt = "Sin texto"
				var pill := HBoxContainer.new()
				pill.add_theme_constant_override("separation", 2)
				var chip := Button.new()
				chip.text = "%d · %s" % [idx, short_txt]
				chip.tooltip_text = "Nota #%d · %s · %s\n%s\n(Clic para resaltar en pantalla)" % [idx, str(entry.priority), str(entry.category), str(entry.comment)]
				chip.focus_mode = Control.FOCUS_NONE
				var active_chip: bool = (session_highlight == idx or editing_saved_id == eid)
				var cst := style("6651cb" if active_chip else "232636")
				cst.content_margin_left = 8
				cst.content_margin_right = 6
				cst.content_margin_top = 3
				cst.content_margin_bottom = 3
				cst.set_corner_radius_all(8)
				chip.add_theme_stylebox_override("normal", cst)
				chip.add_theme_font_size_override("font_size", 12)
				chip.add_theme_color_override("font_color", Color("f6f5ff"))
				chip.pressed.connect(func():
					session_highlight = 0 if session_highlight == idx else idx
					_refresh_session_ui()
					if is_instance_valid(status):
						status.text = "Nota #%d: %s" % [idx, str(entry.comment)] if session_highlight > 0 else "Dibuja la nota #%d o pulsa Finalizar" % _next_scene_index())
				pill.add_child(chip)
				var edit_b := Button.new()
				edit_b.text = "✎"
				edit_b.tooltip_text = "Editar nota #%d" % idx
				edit_b.focus_mode = Control.FOCUS_NONE
				var est := cst.duplicate()
				est.bg_color = Color("2b2f44")
				est.content_margin_left = 5
				est.content_margin_right = 5
				edit_b.add_theme_stylebox_override("normal", est)
				edit_b.add_theme_font_size_override("font_size", 11)
				edit_b.add_theme_color_override("font_color", Color("dcd6ff"))
				edit_b.pressed.connect(func(): edit_saved_note(eid))
				pill.add_child(edit_b)
				var del_b := Button.new()
				del_b.text = "×"
				del_b.tooltip_text = "Eliminar nota #%d" % idx
				del_b.focus_mode = Control.FOCUS_NONE
				var dst := est.duplicate()
				dst.bg_color = Color("3a222b")
				del_b.add_theme_stylebox_override("normal", dst)
				del_b.add_theme_font_size_override("font_size", 11)
				del_b.add_theme_color_override("font_color", Color("ffc2c9"))
				del_b.pressed.connect(func(): delete_saved_note(eid))
				pill.add_child(del_b)
				session_strip.add_child(pill)
			session_strip.show()
	if is_instance_valid(bar) and is_instance_valid(screen):
		bar.reset_size()
		fit_bar()

func _next_scene_index() -> int:
	var max_idx := 0
	for entry in session_saved:
		max_idx = maxi(max_idx, int(entry.index))
	return max_idx + 1

func _reset_to_fresh_note() -> void:
	editing_saved_id = ""
	var next_idx := _next_scene_index()
	var next_note := session_snapshot.duplicate(true)
	next_note.id = store.new_id()
	next_note.draft = true
	next_note.marks = []
	next_note.comment = ""
	next_note.category = "General"
	next_note.priority = "P2"
	next_note.history = []
	next_note.revision = 0
	if not session_batch.is_empty():
		next_note.scene_batch = session_batch
	next_note.scene_index = next_idx
	item = next_note
	original = session_original
	undo_stack.clear()
	redo.clear()
	dirty = false
	drawing = false
	session_highlight = 0
	surface.marks = item.marks
	surface.badge = next_idx
	surface.visible = true
	surface.queue_redraw()
	if is_instance_valid(session_marks): session_marks.visible = true
	input.text = ""
	input.placeholder_text = "Nota #%d · ¿Qué cambiarías aquí?" % next_idx
	if is_instance_valid(next_note_btn):
		next_note_btn.text = "+ Nota  ↵"
	if is_instance_valid(cat_select): cat_select.select(maxi(0, Store.CATEGORIES.find("General")))
	if is_instance_valid(priority_select): priority_select.select(maxi(0, Store.PRIORITIES.find("P2")))
	update_history()
	_refresh_session_ui()

func edit_saved_note(note_id: String) -> bool:
	if busy or drawing or not is_instance_valid(screen): return false
	var fresh: Dictionary = store.read(note_id)
	if fresh.is_empty(): return false
	editing_saved_id = note_id
	item = fresh
	undo_stack.clear()
	redo.clear()
	for i in item.marks.size(): undo_stack.append(item.marks.slice(0, i))
	dirty = false
	session_highlight = int(fresh.get("scene_index", 0))
	surface.marks = item.marks
	surface.badge = session_highlight
	surface.queue_redraw()
	input.text = str(fresh.get("comment", ""))
	input.placeholder_text = "Editando nota #%d…" % session_highlight
	if is_instance_valid(next_note_btn):
		next_note_btn.text = "Actualizar #%d  ↵" % session_highlight
	if is_instance_valid(cat_select): cat_select.select(maxi(0, Store.CATEGORIES.find(str(fresh.get("category", "General")))))
	if is_instance_valid(priority_select): priority_select.select(maxi(0, Store.PRIORITIES.find(str(fresh.get("priority", "P2")))))
	update_history()
	_refresh_session_ui()
	status.text = "Editando nota #%d · pulsa Actualizar o Finalizar" % session_highlight
	return true

func delete_saved_note(note_id: String) -> bool:
	if busy or drawing or not is_instance_valid(screen): return false
	if not store.delete_record(note_id):
		status.text = store.error
		return false
	var removed_idx := 0
	for i in range(session_saved.size() - 1, -1, -1):
		if str(session_saved[i].id) == note_id:
			removed_idx = int(session_saved[i].index)
			session_saved.remove_at(i)
			break
	if editing_saved_id == note_id:
		_reset_to_fresh_note()
	else:
		if session_highlight == removed_idx: session_highlight = 0
		surface.badge = _next_scene_index()
		input.placeholder_text = "Nota #%d · ¿Qué cambiarías aquí?" % _next_scene_index()
		update_history()
		_refresh_session_ui()
	status.text = "Nota #%d eliminada de esta escena" % removed_idx
	return true

func discard_current() -> void:
	if busy or not is_instance_valid(screen): return
	timer.stop()
	if not item.is_empty() and bool(item.get("draft", false)) and int(item.get("revision", 0)) > 0:
		store.delete_record(str(item.id))
	dirty = false
	close()

func _save_current_note_to_store(assign_scene_meta: bool) -> Dictionary:
	var bg = screen.get_child(0)
	var media := {}
	if not FileAccess.file_exists(store.path(item.id).path_join("original.jpg")):
		var orig_bytes := session_original if not session_original.is_empty() else original
		if not orig_bytes.is_empty():
			media["original.jpg"] = orig_bytes
	if not clip.is_empty(): attach_clip(media)
	var data := item.duplicate(true)
	data.draft = false
	var note_idx := 0
	if assign_scene_meta:
		if session_batch.is_empty():
			session_batch = store.new_id()
		if not editing_saved_id.is_empty() and data.has("scene_index"):
			note_idx = int(data.scene_index)
		else:
			note_idx = _next_scene_index()
		data.scene_batch = session_batch
		data.scene_index = note_idx
	elif data.has("scene_index"):
		note_idx = int(data.scene_index)
	var gtxt := _general_text()
	if not gtxt.is_empty() and not session_original.is_empty():
		data.scene_note = gtxt
	var ok = await render_save(data, bg.texture, media, note_idx)
	return {"ok": ok, "data": data, "index": note_idx}

func _sync_general_note_to_saved(gtxt: String) -> void:
	if gtxt.is_empty(): return
	for entry in session_saved:
		var fresh: Dictionary = store.read(str(entry.id))
		if fresh.is_empty(): continue
		if str(fresh.get("scene_note", "")) == gtxt: continue
		fresh.scene_note = gtxt
		store.save(fresh, {}, "")

func _save_general_scene_note(gtxt: String) -> bool:
	if gtxt.is_empty() or session_original.is_empty() or not is_instance_valid(screen): return true
	if session_batch.is_empty():
		session_batch = store.new_id()
	var gdata := session_snapshot.duplicate(true)
	gdata.id = store.new_id()
	gdata.draft = false
	gdata.comment = gtxt
	gdata.category = "General"
	gdata.priority = "P2"
	gdata.marks = []
	gdata.history = []
	gdata.revision = 0
	gdata.scene_batch = session_batch
	gdata.scene_index = 0
	gdata.scene_general = true
	gdata.original_sha256 = hash_bytes(session_original)
	var media := {"original.jpg": session_original}
	var groups := []
	for entry in session_saved:
		groups.append({"badge": int(entry.index), "marks": entry.marks})
	var bg = screen.get_child(0)
	return await render_save(gdata, bg.texture, media, 0, groups)

func save_and_next() -> bool:
	if busy or drawing or not is_instance_valid(screen) or session_original.is_empty(): return false
	if _is_current_note_empty():
		status.text = "Añade una marca o escribe un comentario antes de guardar esta nota."
		return false
	timer.stop()
	item.comment = input.text
	busy = true
	var res := await _save_current_note_to_store(true)
	busy = false
	if not is_instance_valid(screen): return false
	if not bool(res.ok):
		status.text = store.error
		return false
	var saved_data: Dictionary = res.data
	var saved_idx := int(res.index)
	clip.clear()
	var updated_existing := false
	for i in session_saved.size():
		if str(session_saved[i].id) == str(saved_data.id):
			session_saved[i] = {
				"id": str(saved_data.id),
				"index": saved_idx,
				"comment": str(saved_data.comment),
				"priority": str(saved_data.priority),
				"category": str(saved_data.category),
				"marks": saved_data.marks.duplicate(true),
			}
			updated_existing = true
			break
	if not updated_existing:
		session_saved.append({
			"id": str(saved_data.id),
			"index": saved_idx,
			"comment": str(saved_data.comment),
			"priority": str(saved_data.priority),
			"category": str(saved_data.category),
			"marks": saved_data.marks.duplicate(true),
		})
	_reset_to_fresh_note()
	status.text = ("Nota #%d actualizada · Dibuja la #%d o pulsa Finalizar" if updated_existing else "Nota #%d guardada independiente · Dibuja la #%d o pulsa Finalizar") % [saved_idx, _next_scene_index()]
	return true

func autosave():
	if not dirty or not is_instance_valid(screen): return
	if not session_saved.is_empty() and _is_current_note_empty():
		dirty = false
		return
	item.comment = input.text
	if not item.draft: return
	var media := {}
	if not original.is_empty(): media["original.jpg"] = original
	if not clip.is_empty(): attach_clip(media)
	if store.save(item,media):
		dirty = false
		original.clear()
		clip.clear()
		status.text = "Borrador local guardado"
	else: status.text = store.error

func commit():
	if busy or drawing or not is_instance_valid(screen): return
	timer.stop()
	var gtxt := _general_text()
	var cur_empty := _is_current_note_empty()
	if cur_empty and (not session_saved.is_empty() or not gtxt.is_empty()):
		if gtxt.is_empty():
			dirty = false
			close()
			return
		busy = true
		_sync_general_note_to_saved(gtxt)
		var g_ok := await _save_general_scene_note(gtxt)
		busy = false
		if not is_instance_valid(screen): return
		if g_ok:
			dirty = false
			close()
		else:
			status.text = store.error
		return
	item.comment = input.text
	busy = true
	var assign_meta: bool = not session_saved.is_empty() or not gtxt.is_empty()
	var res := await _save_current_note_to_store(assign_meta)
	if not is_instance_valid(screen):
		busy = false
		return
	if not bool(res.ok):
		busy = false
		status.text = store.error
		return
	if not gtxt.is_empty() and not session_original.is_empty():
		var saved_data: Dictionary = res.data
		var replaced := false
		for i in session_saved.size():
			if str(session_saved[i].id) == str(saved_data.id):
				session_saved[i] = {
					"id": str(saved_data.id),
					"index": int(res.index),
					"comment": str(saved_data.comment),
					"priority": str(saved_data.priority),
					"category": str(saved_data.category),
					"marks": saved_data.marks.duplicate(true),
				}
				replaced = true
				break
		if not replaced:
			session_saved.append({
				"id": str(saved_data.id),
				"index": int(res.index),
				"comment": str(saved_data.comment),
				"priority": str(saved_data.priority),
				"category": str(saved_data.category),
				"marks": saved_data.marks.duplicate(true),
			})
		_sync_general_note_to_saved(gtxt)
		var g_ok2 := await _save_general_scene_note(gtxt)
		busy = false
		if not is_instance_valid(screen): return
		if not g_ok2:
			status.text = store.error
			return
	else:
		busy = false
	dirty = false
	close()

func render_save(data: Dictionary,texture: Texture2D,media: Dictionary,note_badge: int = 0,context_groups: Array = []) -> bool:
	var canvas := SubViewport.new()
	canvas.size = texture.get_size()
	canvas.disable_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(canvas)
	var bg: TextureRect = full(TextureRect.new(),canvas)
	bg.texture = texture
	var ink = full(Marks.new(),canvas)
	ink.saved_groups = context_groups
	ink.marks = data.marks
	ink.badge = note_badge
	if data.has("viewport"):
		ink.set_anchors_preset(Control.PRESET_TOP_LEFT)
		ink.size = ctx.v2(data.viewport)
		ink.scale = Vector2(canvas.size)/ink.size
	await RenderingServer.frame_post_draw
	var image := canvas.get_texture().get_image()
	canvas.queue_free()
	if not image or not visible: return false
	media["annotated.jpg"] = image.save_jpg_to_buffer(.90)
	data.annotated_sha256 = hash_bytes(media["annotated.jpg"])
	image.resize(320,maxi(1,roundi(image.get_height()*320.0/image.get_width())))
	media["thumb.jpg"] = image.save_jpg_to_buffer(.78)
	return store.save(data,media,"Guardado · "+str(data.get("role","dm")))

func _after_load(_path):
	if is_instance_valid(screen) or is_instance_valid(gallery):
		lock_map()

func lock_map():
	if second_window or ctx.loading(): return
	if is_instance_valid(table.active_map) and not is_instance_valid(locked_map):
		locked_map = table.active_map
		previous_mode = locked_map.process_mode
		locked_map.process_mode = Node.PROCESS_MODE_DISABLED

func close():
	if is_instance_valid(locked_map):
		var loading_now: bool = is_instance_valid(table) and "loader" in table and is_instance_valid(table.loader) and table.loader.map_pending
		if not loading_now:
			locked_map.process_mode = previous_mode
	locked_map = null
	if is_instance_valid(screen):
		autosave()
		screen.queue_free()
		screen = null
	if is_instance_valid(gallery): gallery.dismiss()
	timer.stop()
	if speech:
		OS.kill(speech.pid)
		speech.clear()
	redo.clear()
	undo_stack.clear()
	original.clear()
	session_original.clear()
	session_snapshot.clear()
	session_saved.clear()
	session_batch = ""
	session_marks = null
	session_strip = null
	session_highlight = 0
	editing_saved_id = ""
	dictate_target_general = false
	general_btn = null
	general_row = null
	general_input = null
	cat_select = null
	priority_select = null
	next_note_btn = null
	clip.clear()
	drawing = false
	dirty = false
	item = {}
	launch.show()

func browse():
	stop_live()
	close()
	lock_map()
	launch.hide()
	gallery = Gallery.new()
	full(gallery,self)
	gallery.setup(self)

func _input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if launch.is_visible_in_tree() and launch.get_global_rect().has_point(e.position):
			get_viewport().set_input_as_handled()
			toggle()
			return
	if is_instance_valid(val_bar) and not is_instance_valid(screen) and not is_instance_valid(gallery):
		if not is_instance_valid(val_compare) and _handle_val_camera_input(e):
			get_viewport().set_input_as_handled()
			return
	if not visible or not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode==KEY_F8 and not e.shift_pressed:
		get_viewport().set_input_as_handled()
		toggle()
	elif is_instance_valid(val_compare) and e.keycode in [KEY_ESCAPE, KEY_SPACE]:
		_close_val_compare()
		get_viewport().set_input_as_handled()
	elif is_instance_valid(val_note) and val_note.has_focus() and e.keycode==KEY_ESCAPE:
		val_note.release_focus()
		get_viewport().set_input_as_handled()
	elif is_instance_valid(val_bar) and not is_instance_valid(screen) and not is_instance_valid(gallery) and not (is_instance_valid(val_note) and val_note.has_focus()):
		if e.keycode == KEY_SPACE:
			_open_val_compare()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_H and is_instance_valid(live):
			_toggle_live_marks()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_C and is_instance_valid(live):
			_apply_arrived_context(val_item)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_BRACKETLEFT or (e.alt_pressed and e.keycode == KEY_LEFT):
			_val_step(-1)
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_BRACKETRIGHT or (e.alt_pressed and e.keycode == KEY_RIGHT):
			_val_step(1)
			get_viewport().set_input_as_handled()
		elif e.ctrl_pressed and e.keycode == KEY_ENTER and Store.is_ready_to_validate(val_item, store.root):
			_val_decide(true)
			get_viewport().set_input_as_handled()
	elif is_instance_valid(screen) or is_instance_valid(gallery):
		if busy: return
		if e.keycode==KEY_ESCAPE: close()
		elif not is_instance_valid(screen): return
		elif e.ctrl_pressed and e.keycode==KEY_Z and e.shift_pressed: again()
		elif e.ctrl_pressed and e.keycode==KEY_Z: undo()
		elif e.ctrl_pressed and e.keycode==KEY_Y: again()
		elif e.ctrl_pressed and e.keycode==KEY_ENTER and not session_original.is_empty(): save_and_next()
		elif input.has_focus() or (is_instance_valid(general_input) and general_input.has_focus()): return
		elif e.keycode>=KEY_1 and e.keycode<=KEY_7: choose(e.keycode-KEY_1)
		elif e.keycode==KEY_G: browse()
		elif e.keycode==KEY_H: toggle_marks()
		elif e.keycode==KEY_DELETE: remove_mark()
		elif e.keycode==KEY_ENTER:
			if not session_original.is_empty(): save_and_next()
			else: commit()
		else: return
		get_viewport().set_input_as_handled()

func record(loop: bool):
	if not is_instance_valid(screen): return
	if not item.draft or item.marks.size() or input.text!="":
		status.text = "Guarda primero el comentario. Inicia el clip desde una captura nueva."
		return
	close()
	buffering = loop
	recording = not loop
	launch.text = "●  Detener · F8"
	set_process(true)

func attach_clip(media: Dictionary):
	var bytes := PackedByteArray()
	item.frames = []
	for frame in clip:
		item.frames.append([bytes.size(),frame.data.size(),frame.ms-clip[0].ms])
		bytes.append_array(frame.data)
	media["clip.mjpeg"] = bytes
	item.attachments = ["clip.mjpeg"]

func dictate(for_general: bool = false):
	dictate_target_general = for_general and is_instance_valid(general_input)
	if dictate_target_general:
		if is_instance_valid(general_row) and not general_row.visible: toggle_general()
		general_input.grab_focus()
	else:
		input.grab_focus()
	if speech: return
	if OS.get_name()!="Windows":
		status.text = "Usa el dictado del teclado del sistema."
		return
	var code := "Add-Type -AssemblyName System.Speech; $r=New-Object System.Speech.Recognition.SpeechRecognitionEngine; $r.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar)); $r.SetInputToDefaultAudioDevice(); $s=$r.Recognize([TimeSpan]::FromSeconds(10)); [Console]::Write([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s.Text)))"
	speech = OS.execute_with_pipe("powershell.exe",["-NoProfile","-NonInteractive","-Command",code],false)
	status.text = ("Escuchando (nota general)…" if dictate_target_general else "Escuchando…") if speech else "Dictado no disponible. Usa Win+H."
	set_process(true)

func _maps_dict() -> Dictionary:
	return table.MAPS if "MAPS" in table and table.MAPS is Dictionary else {}

func _resolve_loading_map(destination: String) -> String:
	if destination.is_empty(): return ""
	var maps := _maps_dict()
	for id in maps:
		var entry = maps[id]
		if entry is Array and entry.size() > 1 and str(entry[1]) == destination:
			return str(id)
	return ""

func _role_label(r: String) -> String:
	match r:
		"dm": return "DM"
		"player": return "Jugador"
		"projector": return "Proyector"
	return r

const MAP_ALIASES := {
	"retiro_main": "retiro",
	"pleamar_coves": "pleamar",
	"pecio_main": "pecio",
	"camp-a1-rooms": "camp-a1",
	"camp-forest-pleamar": "camp-bosque",
	"camp-wreck-beach": "camp-playa",
	"camp-cliffs-observatory": "camp-acantilado",
	"camp-coastal-refuge": "camp-refugio",
}

func _canonical_map_id(map_id: String) -> String:
	return str(MAP_ALIASES.get(map_id, map_id))

func _extract_route_token(text: String) -> String:
	if text.is_empty(): return ""
	var rx := RegEx.new()
	if rx.compile("(?i)\\b(P1|P2|P3|R1)\\b") != OK: return ""
	var m := rx.search(text)
	return m.get_string(1).to_upper() if m != null else ""

func _km_for_route_x(route_id: String, cam_x: float) -> float:
	match route_id:
		"R1": return clampf(4.0 - (cam_x / 1440.0), 0.0, 4.0)
		"P3": return clampf(cam_x / 960.0, 0.0, 7.5)
		_: return clampf(cam_x / 960.0, 0.0, 10.5)

func _resolve_travel_target(data: Dictionary) -> Dictionary:
	var fallback_clock: int = int(table.clock) if "clock" in table else 43200
	var fallback_weather: String = str(table.env_weather) if "env_weather" in table else "clear"
	if data.has("travel") and data.travel is Dictionary and not data.travel.is_empty():
		var t: Dictionary = data.travel
		var rid := str(t.get("route_id", "P1"))
		return {
			"route_id": rid,
			"direction": str(t.get("direction", "outbound")),
			"resume_km": float(t.get("outbound_km", -1.0)),
			"clock_seconds": int(t.get("clock_seconds", fallback_clock)),
			"weather": str(t.get("weather", fallback_weather)),
			"expedition_manual": bool(t.get("expedition_manual", rid == "R1")),
			"inferred": false,
		}
	# Legacy 2D travel notes lack data.travel; recover route & km from explicit hints + camera geometry.
	var res_txt := str(data.get("result", ""))
	var com_txt := str(data.get("comment", ""))
	var files_txt := " ".join(PackedStringArray(data.get("files", []))) if data.get("files") is Array else ""
	var rid := _extract_route_token(res_txt)
	if rid.is_empty(): rid = _extract_route_token(com_txt)
	if rid.is_empty(): rid = _extract_route_token(files_txt)
	var cam: Dictionary = data.get("camera", {}) if data.get("camera") is Dictionary else {}
	var has_pos: bool = cam.get("position") is Array and (cam.position as Array).size() >= 1
	var cam_x: float = float(cam.position[0]) if has_pos else 0.0
	var has_zoom: bool = cam.get("zoom") is Array and (cam.zoom as Array).size() >= 1
	var zoom_x: float = float(cam.zoom[0]) if has_zoom else 1.0
	if rid.is_empty():
		var combined := (res_txt + " " + com_txt).to_lower()
		var is_boat_zoom := has_zoom and absf(zoom_x - 0.96) < 0.005
		if is_boat_zoom:
			if cam_x > 5800.0:
				rid = "P3"
			elif combined.contains("pecio") or combined.contains("rosa") or combined.contains("clyssavar") or combined.contains("hueso") or combined.contains("arrecife") or combined.contains("popa") or combined.contains("proa") or combined.contains("obenque") or combined.contains("jarcia"):
				rid = "R1"
			elif combined.contains("pleamar") or combined.contains("b1") or combined.contains("iridiscent") or combined.contains("cueva") or combined.contains("gruta"):
				rid = "P3"
			else:
				rid = "P3"
		else:
			if combined.contains("cala") or combined.contains("marea") or combined.contains("termal") or combined.contains("pasarela") or combined.contains("poza"):
				rid = "P2"
			else:
				rid = "P1"
	var resume_km: float = _km_for_route_x(rid, cam_x) if has_pos else -1.0
	return {
		"route_id": rid,
		"direction": "outbound",
		"resume_km": resume_km,
		"clock_seconds": int(data.get("clock", fallback_clock)),
		"weather": str(data.get("weather", fallback_weather)),
		"expedition_manual": (rid == "R1"),
		"inferred": true,
	}

func _travel_summary(data: Dictionary) -> String:
	if data.has("travel") and data.travel is Dictionary and not data.travel.is_empty():
		var t: Dictionary = data.travel
		var rid := str(t.get("route_id", ""))
		var dir_lbl := "vuelta" if str(t.get("direction", "outbound")) == "return" else "ida"
		var km := "%.2f km" % float(t.get("outbound_km", 0.0))
		var seg := str(t.get("segment_name", t.get("segment_id", "")))
		return " · ".join([rid, dir_lbl, km] + ([seg] if not seg.is_empty() else []))
	if _canonical_map_id(str(data.get("map", ""))) == "travel":
		var tr := _resolve_travel_target(data)
		var parts := [str(tr.route_id)]
		if float(tr.resume_km) >= 0.0:
			parts.append("%.2f km" % float(tr.resume_km))
		return " · ".join(parts) + (" (aprox.)" if bool(tr.inferred) else "")
	return ""

func _sync_travel_presentation_cam(cam: Camera2D) -> void:
	if not is_instance_valid(table.active_map) or not ("presentation" in table.active_map): return
	var pres = table.active_map.presentation
	if pres == null: return
	if "smooth_cam_x" in pres: pres.smooth_cam_x = cam.global_position.x
	if "smooth_base_y" in pres: pres.smooth_base_y = cam.global_position.y
	if "current_zoom" in pres: pres.current_zoom = cam.zoom.x
	if "_maritime_cam_locked" in pres: pres._maritime_cam_locked = false

func _reset_val_camera_offset() -> void:
	_val_cam_panning = false
	if is_instance_valid(_val_travel_map_ref) and "progress" in _val_travel_map_ref and _val_travel_map_ref.progress != null:
		_val_travel_map_ref.progress.paused = _val_travel_was_paused
	_val_travel_map_ref = null
	_val_travel_was_paused = false
	if _val_cam_offset_active or _val_cam_hold_2d:
		var cam = ctx.camera()
		if cam is Camera2D:
			if cam.has_meta("review_hold_cam"):
				cam.remove_meta("review_hold_cam")
			if _val_cam_hold_2d:
				cam.global_position = _val_cam_base_pos
			cam.offset = _val_cam_base_offset
			cam.zoom = _val_cam_base_zoom
			_sync_travel_presentation_cam(cam)
	_val_cam_hold_2d = false
	_val_cam_offset_active = false
	_val_cam_pan = Vector2.ZERO
	_val_cam_zoom = 1.0

func _handle_val_camera_input(e) -> bool:
	if val_item.has("loading"): return false
	var over_panel: bool = is_instance_valid(val_bar) and e is InputEventMouse and val_bar.get_global_rect().has_point(e.position)
	if e is InputEventMouseButton and e.pressed and not over_panel:
		if is_instance_valid(val_note) and val_note.has_focus():
			val_note.release_focus()
	var cam = ctx.camera()
	if cam is Camera2D:
		if e is InputEventMouseButton:
			if e.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
				if e.pressed and not over_panel:
					if not _val_cam_offset_active:
						_val_cam_base_offset = cam.offset
						_val_cam_base_zoom = cam.zoom
						_val_cam_offset_active = true
					_val_cam_panning = true
					return true
				elif not e.pressed and _val_cam_panning:
					_val_cam_panning = false
					return true
			elif e.pressed and not over_panel and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				if not _val_cam_offset_active:
					_val_cam_base_offset = cam.offset
					_val_cam_base_zoom = cam.zoom
					_val_cam_offset_active = true
				var factor := 1.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else (1.0 / 1.12)
				_val_cam_zoom = clampf(_val_cam_zoom * factor, 0.45, 2.5)
				cam.zoom = _val_cam_base_zoom * _val_cam_zoom
				return true
		elif e is InputEventMouseMotion and _val_cam_panning:
			_val_cam_pan -= e.relative / Vector2(maxf(0.05, cam.zoom.x), maxf(0.05, cam.zoom.y))
			cam.offset = _val_cam_base_offset + _val_cam_pan
			return true
	elif cam is Camera3D and "camera_role" in cam and str(cam.camera_role) == "projector":
		if e is InputEventMouseButton:
			if e.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
				if e.pressed and not over_panel:
					_val_cam_panning = true
					return true
				elif not e.pressed and _val_cam_panning:
					_val_cam_panning = false
					return true
			elif e.pressed and not over_panel and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and cam.has_method("zoom_camera_step"):
				cam.zoom_camera_step(-2.4 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 2.4)
				return true
		elif e is InputEventMouseMotion and _val_cam_panning and cam.has_method("pan_pixels"):
			cam.is_following = false
			cam.is_overview = false
			cam.is_combat_group_mode = false
			cam.pan_pixels(e.relative)
			return true
	return false

func _apply_arrived_context(data: Dictionary) -> void:
	_reset_val_camera_offset()
	if data.has("loading"): return
	if _canonical_map_id(str(data.get("map", ""))) == "travel" and is_instance_valid(table.active_map):
		var map: Node = table.active_map
		var t: Dictionary = data.get("travel", {}) if data.get("travel") is Dictionary else {}
		if t.has("maritime_pose") and t.maritime_pose is Dictionary and "maritime_nav" in map and map.maritime_nav != null and map.maritime_nav.has_method("set_explicit_pose"):
			var mp: Dictionary = t.maritime_pose
			map.maritime_nav.set_explicit_pose(str(mp.get("dest_id", "")), float(mp.get("heading_deg", 0.0)), float(mp.get("depth_ratio", 0.0)))
		var actor_id := str(t.get("active_actor_id", data.get("actor", "")))
		if not actor_id.is_empty() and map.has_method("apply_dm_command"):
			map.apply_dm_command({"action": "set_active_actor", "value": actor_id})
		if "progress" in map and map.progress != null and not second_window:
			_val_travel_map_ref = map
			_val_travel_was_paused = bool(map.progress.paused)
			map.progress.paused = true
		if data.has("camera") and data.camera is Dictionary and not data.camera.is_empty() and not second_window:
			ctx.restore(data.camera)
			var cam2d = ctx.camera()
			if cam2d is Camera2D and data.camera.get("type") == "2D":
				_val_cam_base_pos = cam2d.global_position
				_val_cam_base_offset = cam2d.offset
				_val_cam_base_zoom = cam2d.zoom
				_val_cam_pan = Vector2.ZERO
				_val_cam_zoom = 1.0
				_val_cam_hold_2d = true
				_val_cam_offset_active = true
				cam2d.set_meta("review_hold_cam", true)
				_sync_travel_presentation_cam(cam2d)
		return
	var ui = table.ui if "ui" in table else null
	if is_instance_valid(ui):
		var zone_id := str(data.get("zone", data.get("camera", {}).get("state", {}).get("zone", "")))
		if not zone_id.is_empty() and ui.has_method("get_zones_list"):
			for z in ui.get_zones_list():
				if str(z.get("id", "")) == zone_id:
					ui.selected_zone_id = zone_id
					if "roof_ctrl" in ui and is_instance_valid(ui.roof_ctrl) and ui.roof_ctrl.has_method("set_interior_mode") and z.has("cutout"):
						var cutout := str(z.get("cutout", "exterior"))
						ui.roof_ctrl.lock_override_mode = (cutout != "exterior")
						ui.roof_ctrl.set_interior_mode(cutout, cutout != "exterior")
					break
		var actor_id := str(data.get("actor", ""))
		if not actor_id.is_empty() and "actors" in ui and ui.has_method("select_player_character"):
			for a in ui.actors:
				if str(a.get("id", "")) == actor_id:
					ui.select_player_character(actor_id)
					break
		if role == "dm" and "map_interaction" in ui and is_instance_valid(ui.map_interaction) and "selected" in ui.map_interaction:
			ui.map_interaction.selected = null
	var vp := get_viewport()
	if vp:
		var fo := vp.gui_get_focus_owner()
		if fo is LineEdit or fo is TextEdit:
			fo.release_focus()
	if data.has("camera") and not data.camera.is_empty() and not second_window:
		ctx.restore(data.camera)
		var cam = ctx.camera()
		if cam is Camera3D:
			if "is_following" in cam: cam.is_following = false
			if "is_overview" in cam: cam.is_overview = false
			if "is_combat_group_mode" in cam: cam.is_combat_group_mode = false

func _env_differs(data: Dictionary) -> bool:
	if data.has("loading"): return false
	if _canonical_map_id(str(data.get("map", ""))) == "travel":
		if not is_instance_valid(table.active_map) or not table.active_map.has_method("export_snapshot"): return false
		var snap: Dictionary = table.active_map.export_snapshot()
		var t: Dictionary = data.get("travel", {}) if data.get("travel") is Dictionary else {}
		var want_w := str(t.get("weather", data.get("weather", "")))
		var cur_w := str(snap.get("weather", {}).get("weather_str", ""))
		if not want_w.is_empty() and not cur_w.is_empty() and want_w != cur_w:
			return true
		var want_c := int(t.get("clock_seconds", data.get("clock", -1)))
		var cur_c := int(snap.get("clock", {}).get("clock_seconds", -1))
		if want_c >= 0 and cur_c >= 0 and absi(cur_c - want_c) >= 60:
			return true
		return false
	if not ("ui" in table) or not is_instance_valid(table.ui): return false
	var ui = table.ui
	if data.has("weather") and ui.has_method("get_env_weather") and str(ui.get_env_weather()) != str(data.weather):
		return true
	if data.has("clock") and "clock_seconds" in ui and absi(int(ui.clock_seconds) - int(data.clock)) >= 60:
		return true
	return false

func _match_3d_env(data: Dictionary) -> void:
	if _canonical_map_id(str(data.get("map", ""))) == "travel":
		if is_instance_valid(table.active_map) and table.active_map.has_method("apply_dm_command"):
			var t: Dictionary = data.get("travel", {}) if data.get("travel") is Dictionary else {}
			var want_w := str(t.get("weather", data.get("weather", "")))
			if not want_w.is_empty():
				table.active_map.apply_dm_command({"action": "set_weather", "value": want_w})
			var want_c := int(t.get("clock_seconds", data.get("clock", -1)))
			if want_c >= 0:
				table.active_map.apply_dm_command({"action": "set_hour", "value": float(want_c) / 3600.0})
		if is_instance_valid(val_bar): _build_val_bar(val_item)
		return
	if not ("ui" in table) or not is_instance_valid(table.ui): return
	var ui = table.ui
	if data.has("env_time") and ui.has_method("set_env_time"):
		ui.set_env_time(str(data.env_time))
	if data.has("clock") and "clock_seconds" in ui:
		ui.clock_seconds = int(data.clock)
	if data.has("weather") and ui.has_method("set_env_weather"):
		ui.set_env_weather(str(data.weather))
	if ui.has_method("refresh_all"): ui.refresh_all()
	if is_instance_valid(val_bar): _build_val_bar(val_item)

func _switch_legacy_travel_route(route_id: String) -> void:
	if val_item.is_empty() or role != "dm" or not table.has_method("start_travel_route"): return
	var cam: Dictionary = val_item.get("camera", {}) if val_item.get("camera") is Dictionary else {}
	var has_pos: bool = cam.get("position") is Array and (cam.position as Array).size() >= 1
	var cam_x: float = float(cam.position[0]) if has_pos else 0.0
	var opts := {
		"dm_override": true,
		"resume_km": _km_for_route_x(route_id, cam_x) if has_pos else -1.0,
		"clock_seconds": int(table.clock) if "clock" in table else 43200,
		"weather": str(table.env_weather) if "env_weather" in table else "clear",
		"expedition_manual": (route_id == "R1"),
	}
	if bool(table.start_travel_route(route_id, "outbound", opts)):
		_finish_local_arrival(val_item, true)

func start_validation(data: Dictionary, queue_ids: Array = []) -> bool:
	var fresh: Dictionary = store.read(str(data.get("id", "")))
	var target: Dictionary = fresh if not fresh.is_empty() else data
	if not visible or not can_read(target): return false
	var copied_queue := queue_ids.duplicate()
	val_queue.clear()
	if not copied_queue.is_empty():
		for qid in copied_queue: val_queue.append(str(qid))
	else:
		var all_items := records().filter(func(it): return Store.is_ready_to_validate(it, store.root))
		Store.sort_by_map(all_items, str(table.scene_id), _maps_dict())
		for it in all_items: val_queue.append(str(it.id))
	var tid := str(target.id)
	if Store.is_ready_to_validate(target, store.root):
		val_index = val_queue.find(tid)
		if val_index < 0:
			val_queue.append(tid)
			val_index = val_queue.size() - 1
	else:
		val_index = val_queue.find(tid)
		if val_index < 0:
			val_queue = [tid]
			val_index = 0
	val_item = target
	val_pip_mode = "dual"
	return visit(target, true)

func visit(data: Dictionary, for_validation: bool = false) -> bool:
	if not visible or not can_read(data) or ctx.loading(): return false
	if data.has("loading"):
		if for_validation:
			show_live(data, true)
			return true
		return false
	var target_map := _canonical_map_id(str(data.get("map", "")))
	var current_map := _canonical_map_id(str(table.scene_id))
	if target_map == "travel" and role == "dm" and table.has_method("start_travel_route"):
		var tr := _resolve_travel_target(data)
		var opts := {
			"dm_override": true,
			"resume_km": float(tr.resume_km),
			"clock_seconds": int(tr.clock_seconds),
			"weather": str(tr.weather),
			"expedition_manual": bool(tr.expedition_manual),
		}
		var was_on_travel: bool = (current_map == "travel")
		var ok := bool(table.start_travel_route(str(tr.route_id), str(tr.direction), opts))
		if not ok: return false
		close()
		if was_on_travel:
			_finish_local_arrival(data, for_validation)
		else:
			pending = data
			pending_validate = for_validation
			if not table.loader.map_entered.is_connected(arrived):
				table.loader.map_entered.connect(arrived, CONNECT_ONE_SHOT)
			if for_validation: _show_traveling_bar(data)
		return true
	if target_map != current_map:
		if role != "dm": return false
		if not table.switch_map(target_map): return false
		close()
		pending = data
		pending_validate = for_validation
		if not table.loader.map_entered.is_connected(arrived):
			table.loader.map_entered.connect(arrived, CONNECT_ONE_SHOT)
		if for_validation: _show_traveling_bar(data)
	else:
		show_live(data, for_validation)
	return true

func _finish_local_arrival(data: Dictionary, for_validation: bool) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var target_map := _canonical_map_id(str(data.get("map", "")))
	if visible and _canonical_map_id(str(table.scene_id)) == target_map:
		show_live(data, for_validation)

func arrived(_path):
	var target_map := _canonical_map_id(str(pending.get("map", "")))
	for _i in 10:
		await get_tree().process_frame
		if not visible or pending.is_empty(): break
		if target_map == "travel":
			if is_instance_valid(table.active_map) and (not ("initialized" in table.active_map) or bool(table.active_map.initialized)):
				if _i >= 1: break
		elif _i >= 1:
			break
	if visible and not pending.is_empty() and _canonical_map_id(str(pending.get("map", ""))) == _canonical_map_id(str(table.scene_id)):
		var data := pending
		var validate := pending_validate
		pending = {}
		pending_validate = false
		show_live(data, validate)
	else:
		pending = {}
		pending_validate = false

func show_live(data: Dictionary, for_validation: bool = false):
	close()
	var saved_queue := val_queue.duplicate()
	var saved_index := val_index
	var saved_collapsed := val_collapsed
	var saved_pip_mode := val_pip_mode
	var was_pip_open := val_pip_open or is_instance_valid(val_pip)
	var saved_side := val_side
	stop_live()
	val_queue = saved_queue
	val_index = saved_index
	val_collapsed = saved_collapsed
	val_pip_mode = saved_pip_mode
	val_pip_open = was_pip_open
	val_side = saved_side
	val_item = data
	_apply_arrived_context(data)
	if not data.has("loading"):
		live = full(Marks.new(),self)
		live.mouse_filter = Control.MOUSE_FILTER_IGNORE
		live.marks = data.marks
		live.badge = int(data.get("scene_index", 0))
		live.project = ctx.project
		live.set_meta("map", _canonical_map_id(str(data.map)))
		launch.text = "Ocultar · F8"
	if for_validation:
		launch.hide()
		_build_val_bar(data)
	set_process(true)

func _show_traveling_bar(data: Dictionary) -> void:
	_clear_val_ui()
	val_item = data
	val_bar = _make_val_panel()
	var row := HBoxContainer.new()
	val_bar.add_child(row)
	var mlabel := Store.map_label(str(data.map), _maps_dict())
	var tsum := _travel_summary(data)
	var txt := Label.new()
	txt.text = "Trasladándote a %s%s…" % [mlabel, (" · " + tsum) if not tsum.is_empty() else ""]
	txt.add_theme_color_override("font_color", Color("e7e0ff"))
	row.add_child(txt)
	button(row, "×", stop_live, "Cancelar")
	_position_val_bar()

func _side_button(parent, title, action, tip := "", primary := false) -> Button:
	var b := Button.new()
	b.text = title
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 32)
	var st := style("6651cb" if primary else "252836")
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	st.set_corner_radius_all(8)
	var h := st.duplicate()
	h.bg_color = Color("494661")
	var p := st.duplicate()
	p.bg_color = Color("604ace")
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_color_override("font_color", Color("f6f5ff"))
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _make_val_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var panel_style := style("131621ee")
	panel_style.shadow_color = Color(0, 0, 0, .45)
	panel_style.shadow_size = 10
	panel_style.set_border_width_all(1)
	panel_style.border_color = Color("5a5280")
	panel_style.content_margin_left = 10
	panel_style.content_margin_right = 10
	panel_style.content_margin_top = 6
	panel_style.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", panel_style)
	add_child(p)
	return p

func _clear_val_ui() -> void:
	_close_val_compare()
	var vp := get_viewport()
	if val_vp_connected and vp and vp.size_changed.is_connected(_on_val_vp_resized):
		vp.size_changed.disconnect(_on_val_vp_resized)
	val_vp_connected = false
	if is_instance_valid(val_bar):
		val_bar.queue_free()
		val_bar = null
	if is_instance_valid(val_pip):
		val_pip.queue_free()
		val_pip = null
	val_body = null
	val_scroll = null
	val_note = null
	val_title = null
	val_info = null
	val_collapse_btn = null
	val_side_btn = null
	val_marks_btn = null
	val_antes_btn = null
	val_pip_img = null
	val_pip_after_img = null
	val_pip_after_box = null
	val_pip_after_lbl = null
	val_pip_lbl = null
	val_drag = false
	val_pip_drag = false

func _on_val_vp_resized() -> void:
	_position_val_bar()

func _val_panel_width() -> float:
	var vp_size := get_viewport().get_visible_rect().size
	if val_collapsed:
		return minf(268.0, maxf(210.0, vp_size.x - 16.0))
	return clampf(vp_size.x * 0.27, 296.0, 368.0)

func _next_queue_label() -> String:
	if val_queue.size() <= 1 or val_index < 0: return ""
	var next_data: Dictionary = store.read(val_queue[posmod(val_index + 1, val_queue.size())])
	if next_data.is_empty(): return "Sig. →"
	if str(next_data.map) != str(val_item.get("map", "")):
		return "Sig. mapa →"
	return "Sig. →"

func _build_val_bar(data: Dictionary) -> void:
	var keep_pip_open := val_pip_open
	_clear_val_ui()
	val_pip_open = keep_pip_open
	val_item = data
	var panel_w := _val_panel_width()
	val_bar = _make_val_panel()
	val_bar.custom_minimum_size.x = panel_w
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	val_bar.add_child(stack)

	# Compact snap-pane header (always visible even when collapsed)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	stack.add_child(top)
	var handle := Label.new()
	handle.text = "⠿"
	handle.add_theme_color_override("font_color", Color("c4b8ff"))
	handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.tooltip_text = "Arrastra hacia izquierda o derecha para acoplar"
	handle.gui_input.connect(_move_val_bar)
	top.add_child(handle)
	var mlabel := Store.map_label(str(data.map), _maps_dict())
	var pos_txt := ("%d/%d" % [val_index + 1, val_queue.size()]) if val_queue.size() > 0 and val_index >= 0 else ""
	val_title = Label.new()
	val_title.text = "%s%s" % [mlabel, (" (" + pos_txt + ")") if not pos_txt.is_empty() else ""]
	val_title.tooltip_text = "%s · %s · %s" % [mlabel, str(data.get("priority", "P2")), str(data.get("state", ""))]
	val_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_title.clip_text = true
	val_title.add_theme_font_size_override("font_size", 14)
	val_title.add_theme_color_override("font_color", Color("f6f5ff"))
	top.add_child(val_title)
	val_side_btn = _side_button(top, "⇤" if val_side == "right" else "⇥", _toggle_val_side, "Acoplar al lado izquierdo o derecho")
	val_collapse_btn = _side_button(top, "▾" if val_collapsed else "▴", _toggle_val_collapse, "Plegar o desplegar panel")
	_side_button(top, "×", stop_live, "Salir del modo Probar en vivo")

	val_body = VBoxContainer.new()
	val_body.add_theme_constant_override("separation", 6)
	val_body.visible = not val_collapsed
	stack.add_child(val_body)

	# State / route subtitle
	var sub_parts := [str(data.get("priority", "P2")), str(data.get("state", ""))]
	var tsum := _travel_summary(data)
	if not tsum.is_empty(): sub_parts.append(tsum)
	if str(data.get("role", role)) != role: sub_parts.append("Rol orig.: " + _role_label(str(data.get("role", "dm"))))
	if data.has("loading"): sub_parts.append("Carga (sin repetir tirada)")
	var sub_lbl := Label.new()
	sub_lbl.text = " · ".join(sub_parts)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color("b8b0de"))
	val_body.add_child(sub_lbl)

	# Compact tool buttons row
	var tools_row := HFlowContainer.new()
	tools_row.add_theme_constant_override("h_separation", 4)
	tools_row.add_theme_constant_override("v_separation", 4)
	val_body.add_child(tools_row)
	val_antes_btn = _side_button(tools_row, "Ocultar fotos" if val_pip_open else "Fotos", _toggle_val_pip, "Mostrar u ocultar las imágenes Antes y Después dentro del panel")
	if is_instance_valid(live):
		val_marks_btn = _side_button(tools_row, "Marcas" if live.visible else "Ver marcas", _toggle_live_marks, "Mostrar u ocultar marcas sobre el escenario")
		_side_button(tools_row, "Cámara", func(): _apply_arrived_context(val_item), "Volver al encuadre exacto de la captura")
	_side_button(tools_row, "Galería", _return_to_gallery, "Volver a la galería")
	if _env_differs(data):
		_side_button(tools_row, "Clima/hora", func(): _match_3d_env(data), "Igualar clima y hora de la captura en esta escena")
	if _canonical_map_id(str(data.get("map", ""))) == "travel" and (not data.has("travel") or not (data.travel is Dictionary) or data.travel.is_empty()) and role == "dm" and table.has_method("start_travel_route"):
		var cur_rid := str(_resolve_travel_target(data).route_id)
		var r_sel := OptionButton.new()
		r_sel.focus_mode = Control.FOCUS_NONE
		r_sel.tooltip_text = "Nota 2D heredada: cambia la ruta si la estimada no coincide"
		var rlist := ["P1", "P2", "P3", "R1"]
		for rid in rlist: r_sel.add_item("Ruta " + rid)
		r_sel.select(maxi(0, rlist.find(cur_rid)))
		r_sel.item_selected.connect(func(idx): _switch_legacy_travel_route(rlist[idx]))
		tools_row.add_child(r_sel)
	if data.has("loading") and role == "dm":
		var dest_id := _resolve_loading_map(str(data.loading.get("destination", "")))
		if not dest_id.is_empty():
			_side_button(tools_row, "Ir al destino", func(): table.switch_map(dest_id), "Ir a " + Store.map_label(dest_id, _maps_dict()))

	# Embedded Antes + Después preview inside the side panel (never covers the center map!)
	val_pip = PanelContainer.new()
	var pip_style := style("0d1018")
	pip_style.content_margin_left = 6
	pip_style.content_margin_right = 6
	pip_style.content_margin_top = 6
	pip_style.content_margin_bottom = 6
	pip_style.set_border_width_all(1)
	pip_style.border_color = Color("3c3f58")
	pip_style.set_corner_radius_all(8)
	val_pip.add_theme_stylebox_override("panel", pip_style)
	val_pip.visible = val_pip_open
	val_body.add_child(val_pip)
	var pip_stack := VBoxContainer.new()
	pip_stack.add_theme_constant_override("separation", 4)
	val_pip.add_child(pip_stack)
	var pip_hdr := HBoxContainer.new()
	pip_hdr.add_theme_constant_override("separation", 4)
	pip_stack.add_child(pip_hdr)
	val_pip_lbl = Label.new()
	val_pip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_pip_lbl.clip_text = true
	val_pip_lbl.add_theme_font_size_override("font_size", 11)
	val_pip_lbl.add_theme_color_override("font_color", Color("c4b8ff"))
	pip_hdr.add_child(val_pip_lbl)
	_side_button(pip_hdr, "◫ / ⇄", _cycle_val_pip_mode, "Alternar: Antes + Después juntos / Solo Antes / Marcas / Solo Después")
	_side_button(pip_hdr, "⤢", _open_val_compare, "Abrir comparativa Antes / Después a pantalla completa · Espacio")
	var pair_row := HBoxContainer.new()
	pair_row.add_theme_constant_override("separation", 6)
	pip_stack.add_child(pair_row)
	var left_box := VBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_theme_constant_override("separation", 2)
	pair_row.add_child(left_box)
	var left_tag := Label.new()
	left_tag.name = "LeftTag"
	left_tag.text = "ANTES"
	left_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_tag.add_theme_font_size_override("font_size", 10)
	left_tag.add_theme_color_override("font_color", Color("d2ccef"))
	left_box.add_child(left_tag)
	val_pip_img = TextureRect.new()
	val_pip_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	val_pip_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	val_pip_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_pip_img.mouse_filter = Control.MOUSE_FILTER_STOP
	val_pip_img.tooltip_text = "Clic para ampliar o alternar vista"
	val_pip_img.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if val_pip_mode == "dual": val_pip_mode = "original"
			else: _cycle_val_pip_mode()
			_update_val_pip_image()
			_position_val_bar())
	left_box.add_child(val_pip_img)

	val_pip_after_box = VBoxContainer.new()
	val_pip_after_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_pip_after_box.add_theme_constant_override("separation", 2)
	pair_row.add_child(val_pip_after_box)
	val_pip_after_lbl = Label.new()
	val_pip_after_lbl.text = "DESPUÉS"
	val_pip_after_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_pip_after_lbl.add_theme_font_size_override("font_size", 10)
	val_pip_after_lbl.add_theme_color_override("font_color", Color("b8ffcf"))
	val_pip_after_box.add_child(val_pip_after_lbl)
	val_pip_after_img = TextureRect.new()
	val_pip_after_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	val_pip_after_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	val_pip_after_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_pip_after_img.mouse_filter = Control.MOUSE_FILTER_STOP
	val_pip_after_img.tooltip_text = "Clic para ampliar o alternar vista"
	val_pip_after_img.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var has_after := FileAccess.file_exists(store.path(str(val_item.get("id", ""))).path_join("after.jpg"))
			val_pip_mode = "after" if has_after else "annotated"
			_update_val_pip_image()
			_position_val_bar())
	val_pip_after_box.add_child(val_pip_after_img)
	if val_pip_open: _update_val_pip_image()

	# Scrollable comment & change summary so long text never balloons the window
	var detail_parts := []
	if not str(data.get("comment", "")).is_empty(): detail_parts.append(str(data.comment))
	if not str(data.get("scene_note", "")).is_empty(): detail_parts.append("General: " + str(data.scene_note))
	if not str(data.get("result", "")).is_empty(): detail_parts.append("Cambio: " + str(data.result))
	val_scroll = ScrollContainer.new()
	val_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	val_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vp_size := get_viewport().get_visible_rect().size
	var max_scroll_h := clampf(vp_size.y * (0.16 if val_pip_open else 0.25), 72.0, 180.0)
	val_scroll.custom_minimum_size.y = max_scroll_h
	val_body.add_child(val_scroll)
	var txt_pad := MarginContainer.new()
	txt_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_pad.add_theme_constant_override("margin_right", 10)
	val_scroll.add_child(txt_pad)
	val_info = Label.new()
	val_info.text = "\n".join(detail_parts)
	val_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	val_info.add_theme_font_size_override("font_size", 12)
	val_info.add_theme_color_override("font_color", Color("dad4f2"))
	txt_pad.add_child(val_info)

	# Decision controls stacked cleanly inside the slim side pane
	var ready_to_validate := Store.is_ready_to_validate(data, store.root)
	var can_reopen: bool = ready_to_validate or str(data.get("state", "")) == "Aprobado"
	if ready_to_validate or can_reopen:
		val_note = LineEdit.new()
		val_note.placeholder_text = "Observaciones (opcional al aprobar)…"
		val_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var note_st := style("222534")
		note_st.content_margin_left = 8
		note_st.content_margin_right = 8
		note_st.content_margin_top = 6
		note_st.content_margin_bottom = 6
		note_st.set_corner_radius_all(8)
		val_note.add_theme_stylebox_override("normal", note_st)
		val_note.add_theme_font_size_override("font_size", 12)
		val_note.text_submitted.connect(func(_t): val_note.release_focus())
		val_body.add_child(val_note)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	val_body.add_child(actions)
	if val_queue.size() > 1:
		_side_button(actions, "←", func(): _val_step(-1), "Ficha anterior")
	if ready_to_validate:
		var ok_btn := _side_button(actions, "Aprobar", func(): _val_decide(true), "Aprobar y pasar automáticamente a la siguiente", true)
		ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if can_reopen:
		_side_button(actions, "Reabrir", func(): _val_decide(false), "Devolver a Reabierto para corregir")
	if not ready_to_validate and not can_reopen:
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(spacer)
	var next_lbl := _next_queue_label()
	if not next_lbl.is_empty():
		_side_button(actions, next_lbl, func(): _val_step(1), "Siguiente ficha ordenada por mapa")

	var vp := get_viewport()
	if not val_vp_connected and vp:
		vp.size_changed.connect(_on_val_vp_resized)
		val_vp_connected = true
	_position_val_bar()

func _position_val_bar() -> void:
	if not is_instance_valid(val_bar): return
	var vp_size := get_viewport().get_visible_rect().size
	var panel_w := _val_panel_width()
	val_bar.custom_minimum_size.x = panel_w
	if is_instance_valid(val_scroll):
		var max_scroll_h := clampf(vp_size.y * (0.16 if val_pip_open else 0.25), 72.0, 180.0)
		val_scroll.custom_minimum_size.y = max_scroll_h
	if is_instance_valid(val_pip_img):
		var iw := maxf(200.0, panel_w - 36.0)
		if val_pip_mode == "dual":
			var half_w := maxf(100.0, (iw - 6.0) * 0.5)
			var half_h := maxf(68.0, half_w * 0.5625)
			val_pip_img.custom_minimum_size = Vector2(half_w, half_h)
			if is_instance_valid(val_pip_after_img):
				val_pip_after_img.custom_minimum_size = Vector2(half_w, half_h)
		else:
			val_pip_img.custom_minimum_size = Vector2(iw, maxf(112.0, iw * 0.5625))
	val_bar.size = Vector2(panel_w, 0.0)
	val_bar.reset_size()
	var max_h := maxf(120.0, vp_size.y - 120.0)
	if val_bar.size.y > max_h:
		val_bar.size.y = max_h
	var margin := 8.0
	var top_y := 58.0
	var x := (vp_size.x - val_bar.size.x - margin) if val_side == "right" else margin
	val_bar.position = Vector2(maxf(margin, x), minf(top_y, maxf(margin, vp_size.y - val_bar.size.y - margin)))
	_fit_val_bar()
	call_deferred("_refit_val_bar")

func _refit_val_bar() -> void:
	if not is_instance_valid(val_bar): return
	var vp_size := get_viewport().get_visible_rect().size
	var panel_w := _val_panel_width()
	val_bar.custom_minimum_size.x = panel_w
	val_bar.size = Vector2(panel_w, 0.0)
	val_bar.reset_size()
	var max_h := maxf(120.0, vp_size.y - 120.0)
	if val_bar.size.y > max_h:
		val_bar.size.y = max_h
	var margin := 8.0
	var top_y := 58.0
	var x := (vp_size.x - val_bar.size.x - margin) if val_side == "right" else margin
	val_bar.position = Vector2(maxf(margin, x), minf(top_y, maxf(margin, vp_size.y - val_bar.size.y - margin)))
	_fit_val_bar()

func _fit_val_bar() -> void:
	if not is_instance_valid(val_bar): return
	var vp_size := get_viewport().get_visible_rect().size
	val_bar.position = val_bar.position.clamp(Vector2.ZERO, (vp_size - val_bar.size).max(Vector2.ZERO))

func _toggle_val_side() -> void:
	val_side = "left" if val_side == "right" else "right"
	if is_instance_valid(val_side_btn):
		val_side_btn.text = "⇤" if val_side == "right" else "⇥"
	_position_val_bar()

func _move_val_bar(e) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		val_drag = e.pressed
		if not e.pressed and is_instance_valid(val_bar):
			var vp_size := get_viewport().get_visible_rect().size
			val_side = "left" if (val_bar.position.x + val_bar.size.x * 0.5) < vp_size.x * 0.5 else "right"
			if is_instance_valid(val_side_btn):
				val_side_btn.text = "⇤" if val_side == "right" else "⇥"
			_position_val_bar()
	if val_drag and e is InputEventMouseMotion and is_instance_valid(val_bar):
		val_bar.position += e.relative
		_fit_val_bar()

func _toggle_val_collapse() -> void:
	val_collapsed = not val_collapsed
	if is_instance_valid(val_body): val_body.visible = not val_collapsed
	if is_instance_valid(val_collapse_btn): val_collapse_btn.text = "▾" if val_collapsed else "▴"
	_position_val_bar()

func _toggle_live_marks() -> void:
	if not is_instance_valid(live): return
	live.visible = not live.visible
	if is_instance_valid(val_marks_btn):
		val_marks_btn.text = "Marcas" if live.visible else "Ver marcas"

func _load_val_tex(mode: String) -> ImageTexture:
	if val_item.is_empty(): return null
	var fname := "original.jpg" if mode == "original" else ("annotated.jpg" if mode == "annotated" else "after.jpg")
	var path: String = store.path(str(val_item.id)).path_join(fname)
	if not FileAccess.file_exists(path): return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img else null

func _update_val_pip_image() -> void:
	if not is_instance_valid(val_pip_img) or val_item.is_empty(): return
	var has_after := FileAccess.file_exists(store.path(str(val_item.get("id", ""))).path_join("after.jpg"))
	var left_tag: Label = val_pip.find_child("LeftTag", true, false) as Label if is_instance_valid(val_pip) else null
	if val_pip_mode == "dual":
		var orig_tex := _load_val_tex("original")
		var right_mode := "after" if has_after else "annotated"
		var right_tex := _load_val_tex(right_mode)
		val_pip_img.texture = orig_tex
		if is_instance_valid(val_pip_after_img): val_pip_after_img.texture = right_tex
		if is_instance_valid(val_pip_after_box): val_pip_after_box.visible = (right_tex != null)
		if is_instance_valid(val_pip_after_lbl): val_pip_after_lbl.text = "DESPUÉS" if has_after else "MARCAS"
		if is_instance_valid(left_tag):
			left_tag.visible = true
			left_tag.text = "ANTES"
		if is_instance_valid(val_pip_lbl):
			val_pip_lbl.text = "Antes / Después · clic para ampliar" if has_after else "Antes / Marcas · clic para ampliar"
		return
	if is_instance_valid(val_pip_after_box): val_pip_after_box.visible = false
	if is_instance_valid(left_tag): left_tag.visible = false
	var tex := _load_val_tex(val_pip_mode)
	if tex == null:
		val_pip_mode = "original"
		tex = _load_val_tex("original")
	val_pip_img.texture = tex
	var label := "Antes (original)" if val_pip_mode == "original" else ("Marcas" if val_pip_mode == "annotated" else "Después (resultado)")
	if is_instance_valid(val_pip_lbl): val_pip_lbl.text = label + " · clic para alternar"

func _cycle_val_pip_mode() -> void:
	var modes := ["dual", "original", "annotated"]
	if FileAccess.file_exists(store.path(str(val_item.get("id", ""))).path_join("after.jpg")):
		modes.append("after")
	var cur := modes.find(val_pip_mode)
	val_pip_mode = modes[posmod(cur + 1, modes.size())]
	_update_val_pip_image()
	_position_val_bar()

func _close_val_compare() -> void:
	if is_instance_valid(val_compare):
		val_compare.queue_free()
		val_compare = null

func _open_val_compare() -> void:
	if val_item.is_empty(): return
	if is_instance_valid(val_compare):
		_close_val_compare()
		return
	var orig_tex := _load_val_tex("original")
	if orig_tex == null: return
	var after_tex := _load_val_tex("after")
	var ann_tex := _load_val_tex("annotated")
	var has_after := after_tex != null
	val_compare = ColorRect.new()
	val_compare.color = Color("0c0e17f2")
	full(val_compare, self)
	var margin := MarginContainer.new()
	full(margin, val_compare)
	for side in ["top", "bottom", "left", "right"]: margin.add_theme_constant_override("margin_" + side, 22)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	col.add_child(hdr)
	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color("efeaff"))
	hdr.add_child(lbl)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.texture = orig_tex
	col.add_child(image)
	var overlay := Control.new()
	overlay.clip_contents = true
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.add_child(overlay)
	var divider := ColorRect.new()
	divider.color = Color("efeaff")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.add_child(divider)
	var top_tex := TextureRect.new()
	top_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_tex.texture = after_tex if has_after else ann_tex
	overlay.add_child(top_tex)
	var slider := HSlider.new()
	slider.value = 50 if has_after else 100
	slider.custom_minimum_size.y = 30
	col.add_child(slider)
	var update := func(_v = 0):
		top_tex.size = image.size
		var w := image.size.x
		if image.texture: w = minf(w, image.size.y * image.texture.get_size().aspect())
		overlay.size = Vector2((image.size.x - w) * 0.5 + w * slider.value / 100.0, image.size.y)
		divider.visible = slider.value > 0 and slider.value < 100
		divider.position.x = overlay.size.x
		divider.size = Vector2(2, image.size.y)
		var tag := "DESPUÉS" if has_after and top_tex.texture == after_tex else "MARCAS"
		lbl.text = "%s  %d %%   /   ANTES (original) · clic para alternar · Espacio/Esc cerrar" % [tag, int(slider.value)]
	image.resized.connect(update)
	slider.value_changed.connect(update)
	image.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			slider.value = 0 if slider.value > 0 else 100)
	_side_button(hdr, "Alternar", func(): slider.value = 0 if slider.value > 0 else 100, "Alternar 0 % / 100 %")
	if has_after and ann_tex != null:
		_side_button(hdr, "Marcas", func():
			top_tex.texture = ann_tex
			slider.value = 100
			update.call()
		, "Ver captura con marcas")
		_side_button(hdr, "Después", func():
			top_tex.texture = after_tex
			slider.value = 50
			update.call()
		, "Comparar Antes y Después")
	_side_button(hdr, "Cerrar ×", _close_val_compare, "Cerrar lupa · Espacio / Esc", true)
	update.call_deferred()

func _toggle_val_pip() -> void:
	val_pip_open = not val_pip_open
	if is_instance_valid(val_pip):
		val_pip.visible = val_pip_open
	if val_pip_open:
		_update_val_pip_image()
	if is_instance_valid(val_antes_btn):
		val_antes_btn.text = "Ocultar fotos" if val_pip_open else "Fotos"
	_position_val_bar()

func _val_decide(approve: bool) -> void:
	if val_item.is_empty(): return
	var note := val_note.text if is_instance_valid(val_note) else ""
	var fresh: Dictionary = store.read(str(val_item.id))
	if not fresh.is_empty(): val_item = fresh
	if not store.decide(val_item, approve, note):
		if is_instance_valid(val_title): val_title.text = store.error
		return
	var next_idx := -1
	if val_queue.size() > 1 and val_index >= 0:
		for step in range(1, val_queue.size()):
			var idx := posmod(val_index + step, val_queue.size())
			var cand: Dictionary = store.read(val_queue[idx])
			if Store.is_ready_to_validate(cand, store.root):
				next_idx = idx
				break
	if next_idx >= 0:
		var next_data: Dictionary = store.read(val_queue[next_idx])
		val_index = next_idx
		start_validation(next_data, val_queue)
	else:
		_build_val_bar(val_item)
		if is_instance_valid(val_info):
			val_info.text = ("Aprobado · " if approve else "Reabierto · ") + "No quedan más fichas en 'Para validar' en esta cola.\n" + val_info.text

func _val_step(dir: int) -> void:
	if val_queue.size() <= 1 or val_index < 0: return
	var next_idx := posmod(val_index + dir, val_queue.size())
	var next_data: Dictionary = store.read(val_queue[next_idx])
	if next_data.is_empty(): return
	val_index = next_idx
	start_validation(next_data, val_queue)

func _return_to_gallery() -> void:
	var target_id := str(val_item.get("id", ""))
	browse()
	if is_instance_valid(gallery) and not target_id.is_empty():
		for i in gallery.results.size():
			if str(gallery.results[i].id) == target_id:
				gallery.detail(i)
				break

func stop_live():
	_reset_val_camera_offset()
	if is_instance_valid(live):
		live.queue_free()
		live = null
	_clear_val_ui()
	launch.text = LAUNCH_TEXT
	if visible and not is_instance_valid(screen) and not is_instance_valid(gallery):
		launch.show()

func _process(_delta):
	if speech and not OS.is_process_running(speech.pid):
		var encoded: String = speech.stdio.get_as_text().strip_edges()
		speech.clear()
		if encoded:
			var spoken := Marshalls.base64_to_utf8(encoded)
			if dictate_target_general and is_instance_valid(general_input):
				general_input.text += spoken
				_sync_general_btn()
			elif is_instance_valid(input):
				input.text += spoken
				changed()
		else: status.text = "Sin reconocimiento local. Prueba Win+H."
		dictate_target_general = false
	if (_val_cam_offset_active or _val_cam_hold_2d) and (is_instance_valid(val_bar) or is_instance_valid(live)):
		var cam = ctx.camera()
		if cam is Camera2D:
			if _val_cam_hold_2d:
				cam.global_position = _val_cam_base_pos
			cam.offset = _val_cam_base_offset + _val_cam_pan
			cam.zoom = _val_cam_base_zoom * _val_cam_zoom
			_sync_travel_presentation_cam(cam)
	if is_instance_valid(live):
		if _canonical_map_id(str(live.get_meta("map"))) != _canonical_map_id(str(table.scene_id)): stop_live()
		else: live.queue_redraw()
	if not recording and not buffering:
		if not is_instance_valid(live) and not speech: set_process(false)
		return
	var now := Time.get_ticks_msec()
	if now-last<200 or busy: return
	last = now
	if not safe_frame():
		if buffering: frames.clear()
		return
	var image := get_viewport().get_texture().get_image()
	if not image: return
	image.resize(800,roundi(800.0*image.get_height()/image.get_width()))
	frames.append({"ms":now,"data":image.save_jpg_to_buffer(.72)})
	if buffering:
		while frames.size() and now-frames[0].ms>10000: frames.pop_front()
	elif now-frames[0].ms>=30000: toggle()
