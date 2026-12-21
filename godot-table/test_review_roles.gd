extends SceneTree

var failures := 0
var out: String

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)

func exercise(review,role,click_button):
	var view: Viewport = review.get_viewport()
	await process_frame
	await RenderingServer.frame_post_draw
	var rect: Rect2 = review.launch.get_global_rect()
	check(review.launch.is_visible_in_tree() and view.get_visible_rect().encloses(rect) and "F8" in review.launch.text,"button "+role)
	view.get_texture().get_image().save_jpg(out+role+".jpg",.9)
	if click_button:
		var motion := InputEventMouseMotion.new()
		motion.position = rect.get_center()
		motion.global_position = motion.position
		view.push_input(motion,true)
		await process_frame
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = rect.get_center()
		mouse.global_position = mouse.position
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
		mouse.pressed = true
		view.push_input(mouse,true)
		await process_frame
		mouse.button_mask = 0
		mouse.pressed = false
		view.push_input(mouse,true)
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_F8
		key.pressed = true
		view.push_input(key,true)
		key.pressed = false
		view.push_input(key,true)
	await RenderingServer.frame_post_draw
	await process_frame
	await process_frame
	check(is_instance_valid(review.screen),"open "+role)
	if not is_instance_valid(review.screen): return
	var id = review.item.id
	var pin := InputEventMouseButton.new()
	pin.position = view.get_visible_rect().size*.5
	if not review.second_window:
		check(review.item.characters.size()==1,"actor captured "+role)
		if review.item.characters.size():
			var box = review.item.characters[0].bounds
			pin.position = view.get_visible_rect().size*Vector2(box[0]+box[2]/2,box[1]+box[3]/2)
	pin.button_index = MOUSE_BUTTON_LEFT
	pin.pressed = true
	view.push_input(pin,true)
	pin.pressed = false
	view.push_input(pin,true)
	review.input.text = "Prueba "+role
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_jpg(out+role+"-edit.jpg",.9)
	await review.commit()
	var data = review.store.read(id)
	check(data.get("role")==review.role and data.has("loading") and data.marks.size()==1,"save "+role)
	if not review.second_window:
		check(data.marks[0].get("target",{}).get("character")==review.table.loader.local_character,"identified actor "+role)
	else: check(data.characters.is_empty(),"no private actor from other viewport")
	await process_frame

func run():
	var table = root.get_node("StormwreckTable")
	var review = table.review
	out = ProjectSettings.globalize_path("res://../../tmp/review-roles").simplify_path()+"/"
	DirAccess.make_dir_recursive_absolute(out)
	review.store.root = out+review.store.new_id()
	table.show_start_screen()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out+"start.jpg",.9)
	check(review.launch.is_visible_in_tree(),"start")
	table.start_screen.hide()
	var loader = table.loader
	loader.session.join("desktop",loader.local_character)
	loader.session.begin("performance","Campamento · Playa")
	loader.stage.load_art()
	loader.map_pending = true
	loader.loading_path = table.MAPS["camp-playa"][1]
	loader.panel.show()
	for role in ["dm","player","projector"]:
		table.sync_active_role(role)
		await exercise(review,role,role=="player")
		if role=="player":
			await exercise(review,"player-key",false)
			check(review.records().size()==2,"isolation "+role)
			continue
		check(review.records().size()==1,"isolation "+role)
	table.sync_active_role("dm")
	check(review.records().size()==4,"DM overview")
	table.open_projector_window()
	await create_timer(.5).timeout
	var other = table.projector.get_node("ProjectorReview")
	other.store.root = review.store.root
	await exercise(other,"window",false)
	check(other.records().size()==2 and not is_instance_valid(review.screen),"projector viewport")
	table.close_projector_window()
	loader.panel.hide()
	loader.map_pending = false
	await process_frame
	print("ROLE FAILURES=",failures)
	quit(int(failures>0))
