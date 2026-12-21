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
var item := {}
var redo := []
var undo_stack := []
var tool := 0
var drawing := false
var drag := false
var busy := false
var dirty := false
var original := PackedByteArray()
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
	if is_instance_valid(live):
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
	launch.hide()
	screen = full(Control.new(),self)
	var bg: TextureRect = full(TextureRect.new(),screen)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.texture = ImageTexture.create_from_image(image)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface = full(Marks.new(),screen)
	surface.marks = item.marks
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
	input.placeholder_text = "¿Qué cambiarías aquí?"
	input.text = data.comment
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.add_theme_stylebox_override("normal",style("222534"))
	input.text_submitted.connect(func(_value): commit())
	input.text_changed.connect(func(_value): changed())
	bottom.add_child(input)
	button(bottom,"Más…",toggle_extra,"Categoría, prioridad, coordenadas, voz y vídeo")
	button(bottom,"Guardar  ↵",commit,"Guardar · Intro",true)
	extra = HBoxContainer.new()
	stack.add_child(extra)
	extra.hide()
	scope = options(extra,["Auto","UI","Mundo"])
	if item.has("loading"):
		scope.select(1)
		scope.disabled = true
		scope.tooltip_text = "Carga · "+str(item.loading.get("name",item.loading.skill))+" · "+str(item.location)
	var cat := options(extra,Store.CATEGORIES,Store.CATEGORIES.find(item.category))
	cat.item_selected.connect(func(i): item.category = Store.CATEGORIES[i]; changed())
	var priority := options(extra,Store.PRIORITIES,Store.PRIORITIES.find(item.priority))
	priority.item_selected.connect(func(i): item.priority = Store.PRIORITIES[i]; changed())
	button(extra,"Dictar",dictate,"Reconocimiento local de Windows")
	button(extra,"Clip",record.bind(false),"Grabar hasta 30 s · F8 para terminar")
	button(extra,"Últimos 10 s",record.bind(true),"Activar búfer hasta pulsar F8")
	button(extra,"Limpiar",clear_marks,"Quitar todas las marcas · se puede deshacer")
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
	bar.position = Vector2((screen.size.x-bar.size.x*bar.scale.x)/2,22).max(Vector2.ZERO)
	if data.has("loading"):
		bar.position.y = maxf(0,screen.size.y-bar.size.y*bar.scale.y-74)
	if data.draft and not data.has("revision"):
		original = image.save_jpg_to_buffer(.9)
		item.original_sha256 = hash_bytes(original)
	if not clip.is_empty(): changed()

func fit_bar():
	bar.scale = Vector2.ONE*minf(1.0,(screen.size.x-16)/maxf(bar.size.x,1))
	bar.position = bar.position.clamp(Vector2.ZERO,(screen.size-bar.size*bar.scale).max(Vector2.ZERO))

func toggle_extra():
	extra.visible = not extra.visible
	bar.reset_size()
	fit_bar()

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
	eye.text = "Ocultar" if surface.visible else "Mostrar"

func update_history():
	undo_button.disabled = undo_stack.is_empty()
	redo_button.disabled = redo.is_empty()
	counter.text = "1 marca" if item.marks.size()==1 else "%d marcas" % item.marks.size()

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
	if e is InputEventMouseButton: drag = e.pressed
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

func autosave():
	if not dirty or not is_instance_valid(screen): return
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
	item.comment = input.text
	busy = true
	var bg = screen.get_child(0)
	var media := {}
	if not FileAccess.file_exists(store.path(item.id).path_join("original.jpg")):
		media["original.jpg"] = original
	if not clip.is_empty(): attach_clip(media)
	var data := item.duplicate(true)
	data.draft = false
	var ok = await render_save(data,bg.texture,media)
	busy = false
	if not is_instance_valid(screen): return
	if ok:
		dirty = false
		close()
	else: status.text = store.error

func render_save(data: Dictionary,texture: Texture2D,media: Dictionary) -> bool:
	var canvas := SubViewport.new()
	canvas.size = texture.get_size()
	canvas.disable_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(canvas)
	var bg: TextureRect = full(TextureRect.new(),canvas)
	bg.texture = texture
	var ink = full(Marks.new(),canvas)
	ink.marks = data.marks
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
	clip.clear()
	drawing = false
	dirty = false
	item = {}
	launch.show()

func browse():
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
	if not visible or not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode==KEY_F8 and not e.shift_pressed:
		get_viewport().set_input_as_handled()
		toggle()
	elif is_instance_valid(screen) or is_instance_valid(gallery):
		if busy: return
		if e.keycode==KEY_ESCAPE: close()
		elif not is_instance_valid(screen): return
		elif e.ctrl_pressed and e.keycode==KEY_Z and e.shift_pressed: again()
		elif e.ctrl_pressed and e.keycode==KEY_Z: undo()
		elif e.ctrl_pressed and e.keycode==KEY_Y: again()
		elif input.has_focus(): return
		elif e.keycode>=KEY_1 and e.keycode<=KEY_7: choose(e.keycode-KEY_1)
		elif e.keycode==KEY_G: browse()
		elif e.keycode==KEY_H: toggle_marks()
		elif e.keycode==KEY_DELETE: remove_mark()
		elif e.keycode==KEY_ENTER: commit()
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

func dictate():
	input.grab_focus()
	if speech: return
	if OS.get_name()!="Windows":
		status.text = "Usa el dictado del teclado del sistema."
		return
	var code := "Add-Type -AssemblyName System.Speech; $r=New-Object System.Speech.Recognition.SpeechRecognitionEngine; $r.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar)); $r.SetInputToDefaultAudioDevice(); $s=$r.Recognize([TimeSpan]::FromSeconds(10)); [Console]::Write([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s.Text)))"
	speech = OS.execute_with_pipe("powershell.exe",["-NoProfile","-NonInteractive","-Command",code],false)
	status.text = "Escuchando…" if speech else "Dictado no disponible. Usa Win+H."
	set_process(true)

func visit(data: Dictionary) -> bool:
	if not visible or not can_read(data) or data.has("loading") or ctx.loading(): return false
	if data.map != table.scene_id:
		if role!="dm": return false
		if not table.switch_map(data.map): return false
		close()
		pending = data
		if not table.loader.map_entered.is_connected(arrived):
			table.loader.map_entered.connect(arrived,CONNECT_ONE_SHOT)
	else: show_live(data)
	return true

func arrived(_path):
	await get_tree().process_frame
	if visible and pending.get("map")==table.scene_id: show_live(pending)
	pending = {}

func show_live(data):
	close()
	stop_live()
	if not second_window: ctx.restore(data.camera)
	live = full(Marks.new(),self)
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live.marks = data.marks
	live.project = ctx.project
	live.set_meta("map",data.map)
	launch.text = "Ocultar · F8"
	set_process(true)

func stop_live():
	if is_instance_valid(live):
		live.queue_free()
		live = null
	launch.text = LAUNCH_TEXT

func _process(_delta):
	if speech and not OS.is_process_running(speech.pid):
		var encoded: String = speech.stdio.get_as_text().strip_edges()
		speech.clear()
		if encoded:
			input.text += Marshalls.base64_to_utf8(encoded)
			changed()
		else: status.text = "Sin reconocimiento local. Prueba Win+H."
	if is_instance_valid(live):
		if live.get_meta("map")!=table.scene_id: stop_live()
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
