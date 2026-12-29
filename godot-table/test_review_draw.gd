extends SceneTree
var r
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func click(p,down):
	var e := InputEventMouseButton.new()
	e.position = p*root.get_visible_rect().size
	e.button_index = 1
	e.pressed = down
	root.push_input(e,true)

func stroke(tool,path):
	r.choose(tool)
	click(path[0],true)
	for p in path.slice(1):
		var e := InputEventMouseMotion.new()
		e.button_mask = 1
		e.position = p*root.get_visible_rect().size
		root.push_input(e,true)
	click(path[-1],false)

func run():
	var table = root.get_node("StormwreckTable")
	table.sync_active_role("player")
	var loader = table.loader
	loader.session.join("desktop",loader.local_character)
	loader.session.begin("performance","Campamento · Playa")
	loader.stage.load_art()
	loader.map_pending = true
	loader.panel.show()
	r = table.review
	var out = ProjectSettings.globalize_path("res://../../tmp/review-draw").simplify_path()+"/"
	r.store.root = out+r.store.new_id()
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	await r.toggle()
	await process_frame
	var id = r.item.id
	stroke(0,[Vector2(.6,.5)])
	await create_timer(.9).timeout
	check(r.store.read(id).get("draft",false),"autosave")
	r.select_color(1)
	stroke(2,[Vector2(.25,.36),Vector2(.37,.51),Vector2(.42,.55)])
	check(r.item.marks[-1].has("target"),"arrow tip selects actor")
	r.select_color(2)
	var arc := []
	for i in 65:
		arc.append(Vector2(.43,.56)+Vector2(cos(i*.098),sin(i*.098))*Vector2(.06,.115))
	stroke(3,arc)
	check(r.surface.marks.size()==3,"visible after autosave")
	r.undo()
	check(r.surface.marks.size()==2,"undo")
	r.again()
	check(r.surface.marks.size()==3,"redo")
	r.erase_at(Vector2(.49,.56)*r.surface.size)
	check(r.item.marks.size()==2,"erase stroke at midpoint")
	r.undo()
	r.clear_marks()
	check(r.surface.marks.is_empty(),"clear")
	r.undo()
	r.toggle_marks()
	check(not r.surface.visible,"hide")
	r.toggle_marks()
	stroke(2,[Vector2(.8,.3)])
	check(r.item.marks[-1].points[0]!=r.item.marks[-1].points[1],"single-click arrow")
	r.undo()
	r.choose(3)
	r.input.text = "Revisar el movimiento de las manos"
	r.toggle_extra()
	await process_frame
	check(r.extra.visible and r.bar.get_global_rect().end.y<=r.screen.size.y,"expanded tools")
	r.toggle_extra()
	await create_timer(.8).timeout
	check(r.surface.marks.size()==3,"second autosave")
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out+id+".jpg",.95)
	print("SHOT ",id)
	await r.commit()
	check(r.store.read(id).marks.size()==3,"saved")
	var saved = r.store.read(id)
	check(saved.marks[1].ink=="ff596c" and saved.marks[2].ink=="49e5eb","saved colors")
	var image := Image.load_from_file(r.store.path(id)+"/annotated.jpg")
	var color := image.get_pixel(int(image.get_width()*.49),int(image.get_height()*.56))
	check(color.g>0.6 and color.b>0.6,"exported stroke")
	loader.map_pending = false
	loader.panel.hide()
	quit(int(failures>0))
