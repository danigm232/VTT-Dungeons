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
var only_validate_btn: Button
var archive_btn: Button
var archived_view_btn: Button
var batch_clear_btn: Button
var only_validate := false
var showing_archived := false
var batch_filter := ""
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
	info.clip_text = true
	info.add_theme_font_size_override("font_size",20)
	top.add_child(info)
	only_validate = bool(review._val_only_validate)
	archive_btn = review.button(top,"Archivar aprobados",archive_approved,"Mover fichas aprobadas a .dungeons-review/_archived/ sin borrar nada")
	archive_btn.hide()
	archived_view_btn = review.button(top,"Archivadas",toggle_archived_view,"Ver y restaurar fichas archivadas en .dungeons-review/_archived/")
	archived_view_btn.hide()
	batch_clear_btn = review.button(top,"✕ Lote",func(): batch_filter = ""; refresh(),"Quitar filtro de lote de escena",true)
	batch_clear_btn.hide()
	only_validate_btn = review.button(top,"",toggle_only_validate,"Mostrar solo fichas en estado Para validar",only_validate)
	_sync_only_validate_label()
	review.button(top,"Galería / Lista",func(): cards = not cards; refresh())
	review.button(top,"Cerrar  ×",review.close)
	var row := HBoxContainer.new()
	stack.add_child(row)
	query = LineEdit.new()
	query.placeholder_text = "Buscar comentario, nodo o ID…"
	query.custom_minimum_size.x = 180
	query.size_flags_horizontal = SIZE_EXPAND_FILL
	query.text_changed.connect(func(_value): refresh())
	row.add_child(query)
	var maps := []
	for data in review.records():
		if not data.map in maps: maps.append(data.map)
	for values in [["Mapa"]+maps,["Categoría"]+review.Store.CATEGORIES,["Prioridad"]+review.Store.PRIORITIES,["Estado"]+review.Store.STATES]:
		var filter = review.options(row,values)
		filter.fit_to_longest_item = false
		filter.clip_text = true
		filter.custom_minimum_size.x = 112
		filter.item_selected.connect(func(_i): refresh())
		filters.append(filter)
	body = ScrollContainer.new()
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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

func _sync_only_validate_label() -> void:
	if is_instance_valid(only_validate_btn):
		only_validate_btn.text = "Solo validar ✓" if only_validate else "Solo validar"
		only_validate_btn.add_theme_stylebox_override("normal",review.style("6651cb" if only_validate else "252836"))

func toggle_only_validate() -> void:
	showing_archived = false
	only_validate = not only_validate
	review._val_only_validate = only_validate
	_sync_only_validate_label()
	refresh()

func toggle_archived_view() -> void:
	showing_archived = not showing_archived
	refresh()

func _scene_tag(data: Dictionary) -> String:
	if bool(data.get("scene_general", false)): return "General"
	var idx := int(data.get("scene_index", 0))
	return ("#%d" % idx) if idx > 0 else ""

func _batch_count(batch_id: String) -> int:
	if batch_id.is_empty(): return 0
	var n := 0
	for it in review.records():
		if str(it.get("scene_batch", "")) == batch_id: n += 1
	return n

func archive_approved() -> void:
	var res: Dictionary = review.store.archive_approved()
	refresh()
	if int(res.get("failed", 0)) > 0:
		info.text = review.store.error
	elif int(res.get("moved", 0)) > 0:
		info.text = "Archivadas %d fichas aprobadas en _archived/" % int(res.get("moved", 0))
	else:
		info.text = "No hay fichas aprobadas para archivar."

func _queue_ids() -> Array[String]:
	var ids: Array[String] = []
	for item in results: ids.append(str(item.id))
	return ids

func _validation_queue_ids() -> Array[String]:
	var ids: Array[String] = []
	for item in results:
		if review.Store.is_ready_to_validate(item, review.store.root):
			ids.append(str(item.id))
	return ids

func refresh():
	clear()
	var sections := VBoxContainer.new()
	sections.size_flags_horizontal = SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation",18)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right",14)
	pad.add_child(sections)
	body.add_child(pad)
	results.clear()
	current = 0
	var count := 0
	var to_validate := 0
	var approved_count := 0
	var filtered := []
	var maps_dict: Dictionary = review._maps_dict()
	var cur_map := str(review.table.scene_id)
	var archived_items: Array = review.store.archived_all()
	if is_instance_valid(archived_view_btn):
		archived_view_btn.visible = archived_items.size() > 0 or showing_archived
		archived_view_btn.text = "← Activas" if showing_archived else ("Archivadas (%d)" % archived_items.size())
		archived_view_btn.add_theme_stylebox_override("normal", review.style("6651cb" if showing_archived else "252836"))
	if is_instance_valid(batch_clear_btn):
		batch_clear_btn.visible = (not batch_filter.is_empty()) and not showing_archived
	if showing_archived:
		if is_instance_valid(archive_btn): archive_btn.hide()
		info.text = "Archivadas (%d) · pulsa Restaurar para devolver a la galería activa" % archived_items.size()
		if archived_items.is_empty():
			var empty_a := Label.new()
			empty_a.text = "No hay fichas archivadas en .dungeons-review/_archived/."
			sections.add_child(empty_a)
			return
		for item in archived_items:
			var arow := HBoxContainer.new()
			arow.add_theme_constant_override("separation", 10)
			sections.add_child(arow)
			var albl := Label.new()
			var mname: String = review.Store.map_label(str(item.get("map", "")), maps_dict)
			albl.text = "%s  ·  %s  ·  %s  /  %s" % [mname, str(item.get("priority", "P2")), str(item.get("state", "Aprobado")), str(item.get("comment", "")).left(72)]
			albl.size_flags_horizontal = SIZE_EXPAND_FILL
			albl.clip_text = true
			arow.add_child(albl)
			var folder := str(item.get("_archive_folder", ""))
			review.button(arow, "Restaurar", func():
				if review.store.unarchive(folder):
					refresh()
				else:
					info.text = review.store.error
			, "Devolver esta ficha a .dungeons-review/", true)
		return
	for data in review.records():
		if data.state in ["Pendiente","Reabierto"] and not data.draft: count += 1
		var is_ready: bool = review.Store.is_ready_to_validate(data, review.store.root)
		if is_ready: to_validate += 1
		if data.state == "Aprobado" and not data.draft: approved_count += 1
		if not batch_filter.is_empty() and str(data.get("scene_batch", "")) != batch_filter: continue
		if only_validate and not is_ready: continue
		if not query.text.is_empty() and not (data.comment+data.id+str(data.marks)+str(data.get("loading",{}))+str(data.location)+str(data.get("travel",{}))+str(data.get("scene_note",""))).to_lower().contains(query.text.to_lower()): continue
		var include := true
		for i in filters.size():
			if filters[i].selected and filters[i].text!=data[["map","category","priority","state"][i]]: include = false
		if not include: continue
		filtered.append(data)
	review.Store.sort_by_map(filtered,cur_map,maps_dict)
	results.assign(filtered)
	var groups := {}
	var order := []
	for i in results.size():
		var data = results[i]
		var mid := str(data.map)
		if not groups.has(mid):
			groups[mid] = []
			order.append(mid)
		groups[mid].append(i)
	for mid in order:
		var indices: Array = groups[mid]
		var val_indices := indices.filter(func(idx): return review.Store.is_ready_to_validate(results[idx], review.store.root))
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation",10)
		sections.add_child(hdr)
		var m_lbl := Label.new()
		var suffix := " · Aquí" if mid == cur_map else ""
		var v_txt := (" · %d para validar" % val_indices.size()) if val_indices.size() > 0 else ""
		m_lbl.text = "%s%s%s  (%d)" % [review.Store.map_label(mid,maps_dict),suffix,v_txt,indices.size()]
		m_lbl.size_flags_horizontal = SIZE_EXPAND_FILL
		m_lbl.clip_text = true
		m_lbl.add_theme_font_size_override("font_size",18)
		m_lbl.add_theme_color_override("font_color",Color("d7cfff" if mid == cur_map else "b8b5d0"))
		hdr.add_child(m_lbl)
		var can_jump: bool = review.role == "dm" or mid == cur_map or mid == "Carga"
		if val_indices.size() > 0 and can_jump:
			var first_idx: int = val_indices[0]
			var start_map := func():
				if not review.start_validation(results[first_idx],_validation_queue_ids()):
					var reason := str(review.table.message.text) if ("message" in review.table and is_instance_valid(review.table.message)) else ""
					info.text = reason if not reason.is_empty() else "Viaje bloqueado por la mesa"
			review.button(hdr,"Probar mapa (%d)" % val_indices.size(),start_map,"Ir al mapa y probar solo las fichas ya tratadas/listas para validar",true)
		var sep := HSeparator.new()
		sections.add_child(sep)
		var grid := GridContainer.new()
		grid.columns = maxi(1,int((size.x-90)/358)) if cards else 1
		grid.add_theme_constant_override("h_separation",14)
		grid.add_theme_constant_override("v_separation",14)
		sections.add_child(grid)
		for idx in indices:
			var data = results[idx]
			var tsum: String = review._travel_summary(data)
			var stag := _scene_tag(data)
			var head := "%s  ·  %s" % [data.priority,"Borrador" if data.draft else data.state]
			if not stag.is_empty(): head += "  ·  " + stag
			if not tsum.is_empty(): head += "  ·  " + tsum
			var label := "%s\n%s" % [head,data.comment.left(68)]
			var card = review.button(grid,label,detail.bind(idx),data.id)
			card.alignment = HORIZONTAL_ALIGNMENT_LEFT
			card.custom_minimum_size = Vector2(344,260) if cards else Vector2(size.x-110,84)
			card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if cards:
				card.icon = texture(data.id,"thumb.jpg" if not data.draft else "original.jpg")
				card.expand_icon = true
				card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	if is_instance_valid(archive_btn):
		archive_btn.visible = approved_count > 0
		archive_btn.text = "Archivar (%d)" % approved_count
	var used_mb := int(round(float(review.store.usage()) / 1048576.0))
	var lim_mb := maxi(1, int(round(float(review.store.limit) / 1048576.0)))
	var mb_txt := (" · %d/%d MB" % [used_mb, lim_mb]) if used_mb > 0 else ""
	info.text = "Review / %d validar · %d pend. · %d%s" % [to_validate,count,results.size(),mb_txt]
	if not results.size():
		var empty := Label.new()
		empty.text = "Sin revisiones en 'Para validar'." if only_validate else "Sin revisiones. Pulsa F8 y señala una zona de la mesa."
		sections.add_child(empty)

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
	var ready_to_validate: bool = review.Store.is_ready_to_validate(data, review.store.root)
	if data.has("loading") or review.role=="dm" or review._canonical_map_id(str(data.map))==review._canonical_map_id(str(review.table.scene_id)):
		var jump_label := ("Validar con barra" if ready_to_validate else "Abrir panel") if data.has("loading") else ("Probar en vivo" if ready_to_validate else "Ir al lugar")
		var start_one := func():
			var q: Array[String] = _validation_queue_ids() if ready_to_validate else [str(data.id)]
			if not review.start_validation(data,q):
				var reason := str(review.table.message.text) if ("message" in review.table and is_instance_valid(review.table.message)) else ""
				info.text = reason if not reason.is_empty() else "Viaje bloqueado por la mesa"
		review.button(row,jump_label,start_one,"Trasladarse al lugar" + (" y validar las fichas ya tratadas" if ready_to_validate else " (aún sin tratar por un agente)"),ready_to_validate)
	var batch_id := str(data.get("scene_batch", ""))
	var bcount := _batch_count(batch_id)
	if bcount >= 2:
		review.button(row,"Ver lote (%d)" % bcount,func():
			batch_filter = batch_id
			only_validate = false
			review._val_only_validate = false
			_sync_only_validate_label()
			refresh()
		,"Ver todas las notas tomadas en la misma captura")
	if data.state in ["Pendiente","Reabierto"] and data.get("role","dm")==review.role:
		review.button(row,"Editar",func():
			var original = texture(data.id,"original.jpg")
			if original:
				dismiss()
				review.edit(data,original.get_image()))
	var note := LineEdit.new()
	note.visible = ready_to_validate or data.state == "Aprobado"
	note.placeholder_text = "Observaciones…"
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(note)
	if ready_to_validate:
		review.button(row,"Aprobar",func(): decide(data,true,note.text),"Aprobación definitiva del usuario",true)
	if ready_to_validate or data.state == "Aprobado":
		review.button(row,"Reabrir",func(): decide(data,false,note.text))
	var title := Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var m_lbl_d: String = review.Store.map_label(str(data.map),review._maps_dict())
	var tsum_d: String = review._travel_summary(data)
	var stag_d := _scene_tag(data)
	title.text = "%s%s%s  ·  %s  ·  %s  /  %s\n%s" % [m_lbl_d,(" · "+stag_d) if not stag_d.is_empty() else "",(" · "+tsum_d) if not tsum_d.is_empty() else "",data.priority,data.state,data.comment,data.get("result","")]
	if not str(data.get("scene_note", "")).is_empty():
		title.text += "\nNota general: " + str(data.scene_note)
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
	if not review.store.decide(data,approve,note):
		info.text = review.store.error
		return
	if current >= 0 and current < results.size() and str(results[current].get("id","")) == str(data.get("id","")):
		results[current] = data
	if approve and results.size() > 1:
		for step in range(1, results.size()):
			var idx := posmod(current + step, results.size())
			var cand: Dictionary = review.store.read(str(results[idx].get("id","")))
			if review.Store.is_ready_to_validate(cand, review.store.root):
				detail(idx)
				return
	refresh()
	if approve:
		info.text = "Aprobado · No quedan más fichas en 'Para validar'."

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
