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

func press_f8():
	var key := InputEventKey.new()
	key.keycode = KEY_F8
	key.pressed = true
	root.push_input(key,true)
	key.pressed = false
	root.push_input(key,true)
	await RenderingServer.frame_post_draw
	await process_frame
	await process_frame

func pin():
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = root.get_visible_rect().size*Vector2(.51,.52)
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)

func shot(name):
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(out+name+".jpg",.9)==OK,name)

func run():
	table = root.get_node("StormwreckTable")
	review = table.review
	out = ProjectSettings.globalize_path("res://../../tmp/review-camps").simplify_path()+"/"
	DirAccess.make_dir_recursive_absolute(out)
	review.store.root = out+review.store.new_id()
	if "--review-player" in OS.get_cmdline_user_args():
		table.show_start_screen()
		table.start_screen.destination.select(table.MAPS.keys().find("camp-bosque"))
		table.start_screen.enter.pressed.emit()
	else:
		table.sync_active_role("dm")
	for dest in ["camp-bosque","camp-playa","camp-acantilado","camp-refugio","camp-a1"]:
		var player := "--review-player" in OS.get_cmdline_user_args()
		if not player and not table.switch_map(dest):
			check(false,"switch "+dest)
			break
		await create_timer(.45).timeout
		check(table.loader.map_pending,"loading "+dest)
		if player:
			check(review.role=="player" and review.launch.is_visible_in_tree(),"player default")
			await shot("player-loading")
		if dest=="camp-playa":
			review.launch.pressed.emit()
			await RenderingServer.frame_post_draw
			await process_frame
		else:
			await press_f8()
		if not is_instance_valid(review.screen):
			check(false,"F8 during load")
			break
		var id: String = review.item.id
		check(review.item.has("loading") and review.item.loading.destination==table.MAPS[dest][1],"destination "+dest)
		check(not review.item.loading.get("name","").is_empty(),"skill name "+dest)
		check(review.item.camera.is_empty() and review.scope.disabled,"UI only")
		pin()
		check(review.item.marks.size()==1 and review.item.marks[0].space=="UI","loading pin")
		review.input.text = "Revisar el encuadre de la habilidad"
		review.changed()
		await shot("loading-"+dest)
		var deadline := Time.get_ticks_msec()+360000
		while table.scene_id!=dest and Time.get_ticks_msec()<deadline: await process_frame
		check(table.scene_id==dest and is_instance_valid(review.screen),"transition while editing "+dest)
		check(review.locked_map==table.active_map,"protect map input "+dest)
		await review.commit()
		check(table.active_map.process_mode!=Node.PROCESS_MODE_DISABLED,"restore input "+dest)
		var saved = review.store.read(id)
		check(saved.get("map")=="Carga" and not saved.draft and saved.comment!="","save loading "+dest)
		await process_frame
		await create_timer(.5).timeout
		await press_f8()
		if not is_instance_valid(review.screen):
			check(false,"F8 "+dest)
			break
		id = review.item.id
		review.scope.select(2)
		pin()
		check(review.item.marks.size()==1 and review.item.marks[0].space=="3D","camp pin "+dest)
		review.input.text = "Revisar el campamento"
		await shot(dest)
		await review.commit()
		check(review.store.read(id).get("map")==dest,"save "+dest)
		await process_frame
		if player or "--one-camp" in OS.get_cmdline_user_args(): break
	review.browse()
	review.gallery.query.text = "habilidad"
	review.gallery.refresh()
	check(review.gallery.results.size()>0,"filter")
	if review.gallery.results.size():
		review.gallery.detail(0)
		await shot("loading-detail")
	print("CAMP REVIEW FAILURES=",failures)
	quit(int(failures>0))
