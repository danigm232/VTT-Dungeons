extends ColorRect

var review
var stack: VBoxContainer
var body: ScrollContainer
var query: LineEdit
var filters := []
var cards := true
var results := []
var current := 0
var info: Label
var movie: FileAccess
var index := 0
var start := 0
var player: TextureRect
var frames := []

func setup(owner_node):
	review = owner_node
	color = Color("10121bf9")
	var margin := MarginContainer.new()
	review.full(margin,self)
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+side,32)
	stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",16)
	margin.add_child(stack)
	var top := HBoxContainer.new()
	stack.add_child(top)
	info = Label.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_font_size_override("font_size",24)
	top.add_child(info)
	review.button(top,"Galería / Lista",func(): cards = not cards; refresh())
	review.button(top,"Cerrar  ×",review.close)
	var row := HBoxContainer.new()
	stack.add_child(row)
	query = LineEdit.new()
	query.placeholder_text = "Buscar comentario, nodo o ID…"
	query.size_flags_horizontal = SIZE_EXPAND_FILL
	query.text_changed.connect(func(_value): refresh())
	row.add_child(query)
	var maps := []
	for data in review.records():
		if not data.map in maps: maps.append(data.map)
	for values in [["Mapa"]+maps,["Categoría"]+review.Store.CATEGORIES,["Prioridad"]+review.Store.PRIORITIES,["Estado"]+review.Store.STATES]:
		var filter = review.options(row,values)
		filter.item_selected.connect(func(_i): refresh())
		filters.append(filter)
	body = ScrollContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(body)
	refresh()

func dismiss():
	review.gallery = null
	review.launch.show()
	queue_free()

func clear():
	set_process(false)
	movie = null
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.scroll_vertical = 0

func texture(id,file):
	var path: String = review.store.path(id).path_join(file)
	if not FileAccess.file_exists(path): return null
	var image := Image.load_from_file(path)
	return ImageTexture.create_from_image(image) if image else null

func refresh():
	clear()
	var grid := GridContainer.new()
	grid.columns = maxi(1,int((size.x-90)/358)) if cards else 1
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	body.add_child(grid)
	results.clear()
	var count := 0
	for data in review.records():
		if data.state in ["Pendiente","Reabierto"] and not data.draft: count += 1
		if not query.text.is_empty() and not (data.comment+data.id+str(data.marks)+str(data.get("loading",{}))+str(data.location)).to_lower().contains(query.text.to_lower()): continue
		var include := true
		for i in filters.size():
			if filters[i].selected and filters[i].text!=data[["map","category","priority","state"][i]]: include = false
		if not include: continue
		var label := "%s  ·  %s  ·  %s\n%s" % [data.priority,data.map,"Borrador" if data.draft else data.state,data.comment.left(68)]
		var card = review.button(grid,label,detail.bind(results.size()),data.id)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.custom_minimum_size = Vector2(344,260) if cards else Vector2(size.x-110,84)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if cards:
			card.icon = texture(data.id,"thumb.jpg" if not data.draft else "original.jpg")
			card.expand_icon = true
			card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		results.append(data)
	info.text = "Dungeons Review     /     %d pendientes     ·     %d resultados" % [count,results.size()]
	if not results.size():
		var empty := Label.new()
		empty.text = "Sin revisiones. Pulsa F8 y señala una zona de la mesa."
		grid.add_child(empty)

func detail(i: int):
	if results.is_empty(): return
	clear()
	current = posmod(i,results.size())
	var data: Dictionary = review.store.read(results[current].id)
	if not data or not review.can_read(data): return
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	review.button(row,"‹ Volver",refresh)
	review.button(row,"←",detail.bind(current-1),"Anterior")
	review.button(row,"→",detail.bind(current+1),"Siguiente")
	if not data.has("loading") and (review.role=="dm" or data.map==review.table.scene_id):
		review.button(row,"Visitar",func():
			if not review.visit(data): info.text = "Viaje bloqueado por la mesa")
	if data.state in ["Pendiente","Reabierto"] and data.get("role","dm")==review.role:
		review.button(row,"Editar",func():
			var original = texture(data.id,"original.jpg")
			if original:
				dismiss()
				review.edit(data,original.get_image()))
	var note := LineEdit.new()
	note.visible = data.state in ["Para validar","Aprobado"]
	note.placeholder_text = "Observaciones…"
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(note)
	if data.state=="Para validar":
		review.button(row,"Aprobar",func(): decide(data,true,note.text),"Aprobación definitiva del usuario",true)
	if data.state in ["Para validar","Aprobado"]:
		review.button(row,"Reabrir",func(): decide(data,false,note.text))
	var title := Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text = "%s  ·  %s  ·  %s  /  %s\n%s" % [data.map,data.priority,data.state,data.comment,data.get("result","")]
	if data.has("loading"):
		title.text += "Carga · %s · %s · %.1f s" % [data.loading.get("name",data.loading.skill),data.location,data.loading.elapsed_ms/1000.0]
	col.add_child(title)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size.y = size.y*.52
	image.texture = texture(data.id,"original.jpg")
	col.add_child(image)
	var overlay := Control.new()
	overlay.clip_contents = true
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	image.add_child(overlay)
	var divider := ColorRect.new()
	divider.color = Color("efeaff")
	divider.mouse_filter = MOUSE_FILTER_IGNORE
	image.add_child(divider)
	var after := TextureRect.new()
	after.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	after.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	after.mouse_filter = MOUSE_FILTER_IGNORE
	after.texture = texture(data.id,"after.jpg")
	var comparison := after.texture != null
	var result_texture := after.texture
	if not comparison: after.texture = texture(data.id,"annotated.jpg")
	overlay.add_child(after)
	var slider := HSlider.new()
	slider.value = 50 if comparison else 100
	slider.custom_minimum_size.y = 34
	col.add_child(slider)
	var update := func(_value = 0):
		after.size = image.size
		var width := image.size.x
		if image.texture: width = minf(width,image.size.y*image.texture.get_size().aspect())
		overlay.size = Vector2((image.size.x-width)*.5+width*slider.value/100.0,image.size.y)
		divider.visible = slider.value>0 and slider.value<100
		divider.position.x = overlay.size.x
		divider.size = Vector2(2,image.size.y)
		info.text = ("Resultado" if comparison and after.texture==result_texture else "Anotaciones")+"   "+str(int(slider.value))+" %    /    Original"
	image.resized.connect(update)
	slider.value_changed.connect(update)
	image.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index==1: slider.value = 0 if slider.value else 100)
	var tools := HBoxContainer.new()
	col.add_child(tools)
	review.button(tools,"Alternar",func(): slider.value = 0 if slider.value else 100)
	if comparison:
		review.button(tools,"Ver marcas",func():
			after.texture = texture(data.id,"annotated.jpg")
			slider.value = 100
			info.text = "Anotaciones")
		review.button(tools,"Comparar",func():
			after.texture = result_texture
			slider.value = 50
			update.call())
	review.button(tools,"Ampliar",func(): image.custom_minimum_size.y = size.y*(.52 if image.custom_minimum_size.y>size.y else 1.4))
	if data.has("frames") and data.frames.size():
		review.button(tools,"▶ Clip",func():
			movie = FileAccess.open(review.store.path(data.id).path_join("clip.mjpeg"),FileAccess.READ)
			if not movie: return
			player = image
			frames = data.frames
			index = 0
			start = Time.get_ticks_msec()
			slider.value = 0
			set_process(true))
	var history := Label.new()
	history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	history.text = data.id+"   ·   "+data.created+"   ·   "+str(data.files)
	for h in data.history: history.text += "\n"+h.at+"   "+h.state+"   "+h.note
	col.add_child(history)

func decide(data,approve,note):
	if review.store.decide(data,approve,note): refresh()
	else: info.text = review.store.error

func _process(_delta):
	if not movie: return
	var frame = frames[index]
	if Time.get_ticks_msec()-start < frame[2]: return
	movie.seek(int(frame[0]))
	var img := Image.new()
	if img.load_jpg_from_buffer(movie.get_buffer(int(frame[1])))==OK: player.texture = ImageTexture.create_from_image(img)
	index += 1
	if index==frames.size():
		movie = null
		set_process(false)
		var source = texture(results[current].id,"original.jpg")
		if source: player.texture = source
