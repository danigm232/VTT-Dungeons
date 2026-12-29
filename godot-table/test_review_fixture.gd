extends SceneTree

class Fixture extends Node:
	var active_role = "dm"
	var active_map
	var ui
	var scene_id = "travel"
	var dm_qr_texture
	var last_arrival_spawn_id = "fixture"
	var selected_actor = "test"
	var clock = 0
	var epoch = 0
	var lan = {"review_version":"test"}
	var review
	var lab
	var loader = {"map_pending":false}

func _initialize():
	run.call_deferred()

func run():
	var table = Fixture.new()
	root.add_child(table)
	var world := Node2D.new()
	table.add_child(world)
	table.active_map = world
	var bg := ColorRect.new()
	bg.color = Color("20444d")
	bg.size = Vector2(3000,3000)
	bg.position = Vector2(-1500,-1500)
	world.add_child(bg)
	var cam := Camera2D.new()
	world.add_child(cam)
	var label := Button.new()
	label.position = Vector2(-300,0)
	label.text = "Inventario"
	world.add_child(label)
	var review = preload("res://table/review.gd").new()
	table.add_child(review)
	table.review = review
	review.store.root = ProjectSettings.globalize_path("res://proof/"+review.store.new_id())
	await process_frame
	var shortcut := InputEventKey.new()
	shortcut.keycode = KEY_F8
	shortcut.pressed = true
	root.push_input(shortcut,true)
	await RenderingServer.frame_post_draw
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = root.get_visible_rect().size*Vector2(.4,.4)
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)
	if review.item.marks.size()!=1 or not review.input.has_focus():
		printerr("FAIL F8 + pointer + focus")
		quit(1)
		return
	print("PASS F8 + pointer + focus")
	var m = review.item.marks[0]
	var ui_mark = {"kind":"Objeto","points":[review.ctx.array2((label.get_global_transform_with_canvas()*Vector2(5,5))/root.get_visible_rect().size)]}
	review.ctx.anchor(ui_mark,"UI")
	print("UI anchor ",ui_mark)
	review.item.marks.append({"kind":"Flecha","points":[[.5,.5],[.6,.6]],"space":"UI"})
	review.input.text = "Revisar el contraste"
	review.changed()
	review.autosave()
	var id = review.item.id
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://edit.jpg")
	await review.commit()
	await process_frame
	review.browse()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://gallery.jpg")
	review.gallery.detail(0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://detail.jpg")
	review.close()
	var data = review.store.read(id)
	print("PASS comparison data ",data.original_sha256!=data.annotated_sha256)
	review.store.limit = 1
	print("PASS quota ",not review.store.save(data))
	review.store.limit = 512*1048576
	cam.position = Vector2(123,245)
	cam.zoom = Vector2(2,2)
	review.visit(data)
	print("2D ",cam.position," ",cam.zoom," ",review.ctx.project(m)," ",data.draft)
	review.stop_live()
	await process_frame
	var qr := TextureRect.new()
	qr.texture = ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	table.dm_qr_texture = qr.texture
	table.add_child(qr)
	print("PASS blocked QR ",not review.safe_frame())
	qr.hide()
	table.scene_id = "indoor"
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0,5,5)
	camera.look_at(Vector3.ZERO)
	await process_frame
	var other = {"kind":"Pin","points":[[.5,.5]]}
	review.ctx.anchor(other,"Mundo")
	var view = review.ctx.snapshot().camera
	camera.global_position += Vector3.RIGHT
	print("3D ",other," ",review.ctx.project(other))
	review.ctx.restore(view)
	print("restored ",review.ctx.project(other))
	review.stop_live()
	await review.toggle()
	review.record(true)
	await create_timer(11.5 if "--review-buffer" in OS.get_cmdline_user_args() else 1.3).timeout
	await review.toggle()
	var clip_id = review.item.id
	await review.commit()
	await process_frame
	var saved = review.store.read(clip_id)
	if saved.get("frames",[]).size()<2:
		printerr("FAIL video")
		quit(1)
		return
	review.browse()
	review.gallery.detail(0)
	for b in review.gallery.body.find_children("*","Button",true,false):
		if b.text=="▶ Clip": b.pressed.emit()
	await create_timer(.5).timeout
	print("PASS MJPEG frames ",saved.frames.size()," playback ",review.gallery.index)
	if "--review-buffer" in OS.get_cmdline_user_args():
		print("Buffer ms ",saved.frames[-1][2])
		if saved.frames[-1][2]>10000 or saved.frames[-1][2]<9000:
			quit(1)
			return
	review.close()
	await process_frame
	var path: String = review.store.path(clip_id)
	DirAccess.copy_absolute(path+"/annotated.jpg",path+"/after.jpg")
	saved.state = "Para validar"
	review.store.save(saved,{},"Resultado sintético")
	review.browse()
	review.gallery.detail(0)
	await process_frame
	var slider = review.gallery.body.find_children("*","HSlider",true,false)[0]
	slider.value = 25
	print("Comparison ",review.gallery.info.text)
	review.close()
	await process_frame
	if not "--review-browser-test" in OS.get_cmdline_user_args():
		print("Approval ",review.store.decide(saved,true,"prueba"))
		print("Reopen ",review.store.decide(saved,false,"prueba"))
	if "--review-browser-test" in OS.get_cmdline_user_args():
		table.lan = load("res://table/lan.gd").new()
		table.add_child(table.lan)
		table.lan.table = table
		table.lan.dm_token = "a".repeat(48)
		table.scene_id = "travel"
		assert(table.lan.start(null,49723,"127.0.0.1")==OK)
		print("REVIEW BROWSER READY")
		await create_timer(90).timeout
	quit()
