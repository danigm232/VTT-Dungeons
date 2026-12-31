extends RefCounted

var review
var frame: Image
var data := {}
var key := ""
var saving := false

func _init(owner_node):
	review = owner_node

func reset():
	frame = null
	data = {}
	key = ""

func serve(socket,method,path,body,auth):
	var lan = review.table.lan
	if not review.visible or review.role!="dm" or auth!="Bearer "+lan.dm_token or lan.dm_token.is_empty():
		lan._reply(socket,403,{})
		return
	var route: String = path.trim_prefix("/api/dm/review/")
	if method=="GET" and route=="app":
		lan._reply(socket,200,FileAccess.get_file_as_string("res://table/review_mobile.html"),"text/html; charset=utf-8")
		return
	if method=="GET" and route=="list":
		var maps_dict: Dictionary = review.table.MAPS if "MAPS" in review.table else {}
		var items := []
		for item in review.store.all():
			if item.draft: continue
			items.append({"id":item.id,"map":item.map,"map_label":review.Store.map_label(str(item.map),maps_dict),
				"priority":item.priority,"category":item.category,
				"comment":item.comment,"state":item.state,"revision":item.revision,"updated":item.get("updated",""),
				"result":item.get("result",""),
				"ready_to_validate":review.Store.is_ready_to_validate(item,review.store.root),
				"after":FileAccess.file_exists(review.store.path(item.id).path_join("after.jpg"))})
		review.Store.sort_by_map(items,str(review.table.scene_id),maps_dict)
		lan._reply(socket,200,{"items":items})
		return
	if method=="GET" and route=="frame":
		if review.ctx.loading():
			lan._reply(socket,409,{})
			return
		var image = await review.capture()
		if not image or auth!="Bearer "+lan.dm_token or review.role!="dm" or not review.visible or review.ctx.loading():
			lan._reply(socket,409,{})
			return
		frame = image
		data = review.snapshot()
		key = lan.dm_token
		lan._reply(socket,200,{"id":data.id,"jpg":Marshalls.raw_to_base64(image.save_jpg_to_buffer(.85))})
		return
	var id: String = route.get_slice("/",1)
	var action: String = route.get_slice("/",0)
	if not review.store.valid(id):
		lan._reply(socket,400,{})
		return
	var item: Dictionary = review.store.read(id)
	if method=="GET" and item and action in ["original","annotated","after","thumb"]:
		var bytes := FileAccess.get_file_as_bytes(review.store.path(id).path_join(action+".jpg"))
		lan._reply(socket,200 if bytes.size() else 404,bytes,"image/jpeg")
		return
	var payload = JSON.parse_string(body)
	if method!="POST" or not payload is Dictionary:
		lan._reply(socket,400,{})
		return
	var ok := false
	if action=="save" and not saving and frame and key==lan.dm_token and id==data.id and data.epoch==review.table.epoch and data.camera==review.ctx.snapshot().camera:
		var marks = payload.get("marks")
		if not valid_marks(marks):
			lan._reply(socket,400,{})
			return
		var copy := data.duplicate(true)
		copy.comment = str(payload.get("comment","")).left(2000)
		copy.draft = false
		for m in marks:
			var mark := {"kind":m.kind,"points":m.points}
			review.ctx.anchor(mark,"Auto")
			copy.marks.append(mark)
		var bytes := frame.save_jpg_to_buffer(.9)
		copy.original_sha256 = review.hash_bytes(bytes)
		saving = true
		ok = await review.render_save(copy,ImageTexture.create_from_image(frame),{"original.jpg":bytes})
		saving = false
		if ok and data.get("id")==id: reset()
	elif item and payload.get("revision")==item.revision:
		if action in ["approve","reopen"]:
			ok = review.store.decide(item,action=="approve",str(payload.get("note","")))
		elif action=="visit": ok = review.visit(item)
	lan._reply(socket,200 if ok else 409,{"ok":ok})

func valid_marks(marks) -> bool:
	if not marks is Array or marks.size()>80: return false
	for m in marks:
		if not m is Dictionary or not m.get("kind") in review.TOOLS: return false
		if not m.get("points") is Array or not m.points.size(): return false
		for xy in m.points:
			if not xy is Array or xy.size()!=2: return false
			for n in xy:
				if not (n is float or n is int) or not is_finite(n) or n<0 or n>1: return false
	return true
