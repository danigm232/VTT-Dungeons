extends SceneTree
var failures := 0
var table
var review
var out: String

func _initialize():
	run.call_deferred()

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1

func shot(name):
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(out+name+".jpg",.9)==OK,name)

func request(route,key,body = null):
	var req := HTTPRequest.new()
	root.add_child(req)
	req.timeout = 12
	req.request("http://127.0.0.1:%d/api/dm/review/"%table.lan.port+route,
		["Content-Type: application/json","Authorization: Bearer "+key],
		HTTPClient.METHOD_GET if body==null else HTTPClient.METHOD_POST,
		"" if body==null else JSON.stringify(body))
	var response = await req.request_completed
	req.queue_free()
	return [response[1],JSON.parse_string(response[3].get_string_from_utf8())]

func run():
	table = root.get_node("StormwreckTable")
	review = table.review
	out = ProjectSettings.globalize_path("res://../../tmp/review-proof/").simplify_path()+"/"
	DirAccess.make_dir_recursive_absolute(out)
	review.store.root = out+review.store.new_id()+"/"
	table.sync_active_role("projector")
	check(review.visible and review.role=="projector" and not review.is_processing(),"projector")
	table.sync_active_role("player")
	check(review.visible and review.role=="player","player")
	table.sync_active_role("dm")
	check(not review.is_processing(),"idle")
	if table.lan.available:
		check((await request("list","invalid"))[0]==403,"invalid bearer")
		check((await request("list",table.lan.dm_token))[0]==200,"DM bearer")
	for dest in ["camp-a1","travel","retiro"]:
		if dest!="camp-a1" and "--review-camp" in OS.get_cmdline_user_args(): break
		if not table.switch_map(dest):
			check(false,"switch "+dest)
			continue
		var deadline := Time.get_ticks_msec()+360000
		while table.scene_id!=dest and Time.get_ticks_msec()<deadline: await process_frame
		check(table.scene_id==dest,"map "+dest)
		await create_timer(1).timeout
		print("ROLE ",table.active_role," camera ",review.ctx.camera())
		if dest=="camp-a1":
			await review.toggle()
			review.record(true)
			await create_timer(1.8).timeout
		await review.toggle()
		check(is_instance_valid(review.screen),"activation")
		if not is_instance_valid(review.screen): continue
		var id: String = review.item.id
		review.scope.select(2)
		for xy in [Vector2(.44,.55),Vector2(.62,.42)]:
			var e := InputEventMouseButton.new()
			e.position = xy*review.surface.size
			e.button_index = 1
			e.pressed = true
			review.pointer(e)
			e.pressed = false
			review.pointer(e)
		review.undo()
		check(review.item.marks.size()==1,"undo")
		review.again()
		check(review.item.marks.size()==2,"redo")
		var m = review.item.marks[0]
		print("ANCHOR ",m)
		var expected: Vector2 = Vector2(.44,.55)*review.surface.size
		var projected = review.ctx.project(m)
		check(m.space!="UI" and projected!=null and projected.distance_to(expected)<2,"project")
		review.input.text = "Revisar el contraste de la zona señalada"
		review.autosave()
		check(review.store.read(id).draft,"draft")
		await shot(dest)
		await review.commit()
		var data = review.store.read(id)
		check(not data.draft and data.marks.size()==2 and data.comment!="","persist")
		check(FileAccess.get_sha256(review.store.path(id)+"/annotated.jpg")==data.annotated_sha256,"hash")
		if dest=="camp-a1":
			check(data.get("frames",[]).size()>1,"video frames")
			var path: String = review.store.path(id)
			check(DirAccess.copy_absolute(path+"/annotated.jpg",path+"/after.jpg")==OK,"comparison fixture")
		await process_frame
		review.browse()
		check(review.gallery.results.size()>0,"gallery populated")
		await shot(dest+"-gallery")
		review.gallery.detail(0)
		await shot(dest+"-detail")
		check(review.gallery.body.find_children("*","HSlider",true,false).size()==1,"slider")
		if dest=="camp-a1":
			for b in review.gallery.body.find_children("*","Button",true,false):
				if b.text=="▶ Clip": b.pressed.emit()
			await process_frame
			await process_frame
			check(review.gallery.index>0,"clip playback")
		review.close()
		await process_frame
		var cam = review.ctx.camera()
		if cam:
			if cam is Camera3D: cam.global_position += Vector3.RIGHT
			else:
				cam.global_position += Vector2.RIGHT*100
				cam.force_update_scroll()
			check(review.ctx.project(m).distance_to(expected)>1,"movement")
			review.visit(data)
			check(review.ctx.project(m).distance_to(expected)<3,"restore")
			review.stop_live()
		data.state = "Para validar"
		check(review.store.save(data,{},"prueba"),"agent")
		check(review.store.decide(data,true,""),"approve")
		check(review.store.decide(data,false,"ajustar"),"reopen")
		if table.lan.available and dest=="camp-a1":
			var key = table.lan.dm_token
			var response = await request("frame",key)
			check(response[0]==200,"remote screenshot")
			if response[0]==200:
				var result = await request("save/"+response[1].id,key,{"marks":[{"kind":"Pin","points":[[.4,.4]]}],"comment":"Móvil"})
				check(result[0]==200,"remote annotation")
		if dest=="camp-a1":
			var ctrl = table.ui.combat_controller
			var ids := ["mia","mike","maria"]
			if ctrl.rules.start(ids):
				for i in ids.size(): ctrl.rules.submit_initiative(ids[i],19-i)
				await create_timer(.5).timeout
				await review.toggle()
				check(review.item.get("combat",false),"combat snapshot")
				check(review.item.get("characters",[]).size()>=3,"character frames")
				await shot("combat")
				review.close()
				ctrl.end_combat()
			else: check(false,"combat start")
	print("REVIEW FAILURES=",failures)
	quit(int(failures>0))
