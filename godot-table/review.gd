extends CanvasLayer

const Store = preload("res://table/review_store.gd")
const Marks = preload("res://table/review_marks.gd")
const Context = preload("res://table/review_context.gd")
const Gallery = preload("res://table/review_gallery.gd")
const Remote = preload("res://table/review_remote.gd")
const TOOLS = ["Pin","Zona","Flecha","Trazo","Luz","Objeto"]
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
	bar.add_theme_stylebox_override("panel",style("151723fa"))
	screen.add_child(bar)
	var stack := VBoxContainer.new()
	bar.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	var handle := Label.new()
	handle.text = " ⠿  REVIEW  "
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.tooltip_text = "Arrastrar barra"
	handle.gui_input.connect(move_bar)
	row.add_child(handle)
	for i in TOOLS.size():
		var b := button(row,["● Pin","▣ Zona","↗ Flecha","✎ Trazo","◩ Luz","◎ Objeto"][i],choose.bind(i),TOOLS[i]+" · "+str(i+1))
		b.name = "Tool"+str(i)
	scope = options(row,["Auto","UI","Mundo"])
	if item.has("loading"):
		scope.select(1)
		scope.disabled = true
		scope.tooltip_text = "Carga · "+str(item.loading.get("name",item.loading.skill))+" · "+str(item.location)
	button(row,"−",remove_mark,"Eliminar última marca · clic derecho elimina la más cercana")
	button(row,"↶",undo,"Deshacer · Ctrl+Z")
	button(row,"↷",again,"Rehacer · Ctrl+Y")
	button(row,"◉",func(): surface.visible = not surface.visible,"Mostrar u ocultar marcas · H")
	button(row,"Galería",browse,"Todas las revisiones · G")
	button(row,"×",close,"Cerrar · Esc")
	var bottom := HBoxContainer.new()
	stack.add_child(bottom)
	input = LineEdit.new()
	input.placeholder_text = "¿Qué ves y qué cambiarías?"
	input.text = data.comment
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(func(_value): commit())
	input.text_changed.connect(func(_value): changed())
	bottom.add_child(input)
	button(bottom,"Dictar",dictate,"Reconocimiento local de Windows")
	var cat := options(bottom,Store.CATEGORIES,Store.CATEGORIES.find(item.category))
	cat.item_selected.connect(func(i): item.category = Store.CATEGORIES[i]; changed())
	var priority := options(bottom,Store.PRIORITIES,Store.PRIORITIES.find(item.priority))
	priority.item_selected.connect(func(i): item.priority = Store.PRIORITIES[i]; changed())
	button(bottom,"Clip",record.bind(false),"Grabar hasta 30 s · F8 para terminar")
	button(bottom,"Últimos 10 s",record.bind(true),"Activar búfer hasta pulsar F8")
	button(bottom,"Guardar",commit,"Guardar · Intro",true)
	status = Label.new()
	status.add_theme_color_override("font_color",Color("c4bfdc"))
	stack.add_child(status)
	choose(0)
	if clip.size(): status.text = "Clip adjunto · %d fotogramas" % clip.size()
	bar.reset_size()
	bar.position = Vector2((screen.size.x-bar.size.x)/2,22).max(Vector2.ZERO)
	if data.has("loading"):
		bar.position.y = maxf(0,screen.size.y-bar.size.y-74)
	if data.draft and not data.has("revision"):
		original = image.save_jpg_to_buffer(.9)
		item.original_sha256 = hash_bytes(original)
	if not clip.is_empty(): changed()

func hash_bytes(bytes: PackedByteArray) -> String:
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(bytes)
	return hash_ctx.finish().hex_encode()

func move_bar(e):
	if e is InputEventMouseButton: drag = e.pressed
	if drag and e is InputEventMouseMotion:
		bar.position = (bar.position+e.relative).clamp(Vector2.ZERO,(screen.size-bar.size).max(Vector2.ZERO))

func choose(i):
	tool = i
	for index in TOOLS.size():
		var b = bar.find_child("Tool"+str(index),true,false)
		b.add_theme_stylebox_override("normal",style("6651cb" if index==tool else "252836"))
	status.text = TOOLS[i]+"  ·  Señala en la imagen y escribe   /   1–6 herramientas   ·   Ctrl+Z deshacer   ·   Esc cerrar"
	input.release_focus()

func pointer(e):
	if not surface.visible or busy: return
	if not (e is InputEventMouseButton or e is InputEventMouseMotion): return
	var xy: Array = ctx.array2((e.position/surface.size).clamp(Vector2.ZERO,Vector2.ONE))
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		var nearest := 36.0
		var index := -1
		for i in item.marks.size():
			var distance: float = e.position.distance_to(ctx.v2(item.marks[i].points[0])*surface.size)
			if distance < nearest:
				nearest = distance
				index = i
		if index >= 0: remove_mark(index)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		drawing = e.pressed
		if drawing:
			undo_stack.append(item.marks.duplicate())
			var m := {"points":[xy],"kind":TOOLS[tool]}
			if item.has("loading"):
				m.space = "UI"
				var matches := []
				for actor in item.characters:
					var box = actor.bounds
					if Rect2(box[0],box[1],box[2],box[3]).has_point(ctx.v2(xy)):
						matches.append(actor)
				if matches.size()==1:
					m.target = matches[0]
				elif matches.size()>1:
					m.candidates = matches
			else:
				ctx.anchor(m,scope.text)
			item.marks.append(m)
			redo.clear()
			status.text = str(m.space)+"  ·  "+str(m.get("node",m.get("world","Pantalla"))).left(90)
			if m.has("target"):
				status.text = "%s  ·  %s  ·  fotograma %d" % [m.target.label,m.target.animation,m.target.frame+1]
			elif m.has("candidates"):
				status.text = "Personajes superpuestos · indica a cuál te refieres"
		elif item.marks.size():
			changed()
			input.grab_focus()
	elif drawing and e is InputEventMouseMotion and item.marks.size() and tool in [1,2,3,4]:
		var points: Array = item.marks[-1].points
		if tool!=3 and points.size()>1: points.pop_back()
		points.append(xy)
	surface.queue_redraw()

func remove_mark(index := -1):
	if item.marks.size():
		undo_stack.append(item.marks.duplicate())
		item.marks.remove_at(index if index>=0 else item.marks.size()-1)
		redo.clear()
		changed()

func undo():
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
	if busy or not is_instance_valid(screen): return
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
		elif e.ctrl_pressed and e.keycode==KEY_Z: undo()
		elif e.ctrl_pressed and e.keycode==KEY_Y: again()
		elif input.has_focus(): return
		elif e.keycode>=KEY_1 and e.keycode<=KEY_6: choose(e.keycode-KEY_1)
		elif e.keycode==KEY_G: browse()
		elif e.keycode==KEY_H: surface.visible = not surface.visible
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
