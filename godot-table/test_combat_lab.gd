extends SceneTree

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var table = root.get_node("StormwreckTable")
	table.show_start_screen()
	table.start_screen.find_child("CombatLab",true,false).pressed.emit()
	var lab = table.lab
	await process_frame
	await process_frame
	if lab==null or lab.actors.cast.size()!=4 or table.start_screen.visible:
		quit(1)
		return
	lab.issue("initiative",30)
	lab.issue("all")
	lab.change_tab(3)
	await process_frame
	var viewer = lab.tools.find_child("SpriteViewer",true,false)
	if viewer==null:
		printerr("Missing viewer")
		quit(1)
		return
	for i in viewer.menu.item_count:
		viewer.frame.texture = null
		viewer.menu.select(i)
		viewer.reset(i)
		if viewer.frame.texture==null:
			printerr("No clip ",viewer.menu.get_item_text(i))
			quit(1)
			return
	print("PASS private viewer ",viewer.menu.item_count)
	viewer.menu.select(0)
	viewer.reset(0)
	viewer.pause.button_pressed = true
	viewer.index = 4
	viewer.render()
	lab.tools.get_parent().scroll_vertical = 1500
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://gestures.png")
	lab.issue("aim",Vector2i(3,5))
	lab.issue("maneuver","pick-lock")
	lab.issue("roll",1)
	if lab.actors.cast.maria.pose!="thieves_tools":
		printerr("No tool gesture")
		quit(1)
		return
	lab.change_tab(0)
	lab.restart()
	lab.issue("initiative",30)
	lab.issue("all")
	lab.issue("select","shortbow")
	lab.issue("aim",Vector2i(8,5))
	var board = lab.board
	var pixel: Vector2 = lab.view.global_position+board.camera.unproject_position(lab.actors.cast.zombie.sprite.position)
	var mouse := InputEventMouseButton.new()
	mouse.position = pixel
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	lab.issue("aim",Vector2i(1,1))
	root.push_input(mouse,true)
	mouse.pressed = false
	root.push_input(mouse,true)
	await process_frame
	if lab.e.aim!=Vector2i(8,5):
		printerr("FAIL click at ",pixel," gave ",lab.e.aim)
		quit(1)
		return
	var frames := 0
	for yaw in [-30,-17.5,0,13.2,30]:
		for pitch in [5,14.4,25]:
			board.yaw = yaw
			board.pitch = pitch
			board.orbit()
			await process_frame
			var c := Vector2i(6,8)
			if board.pick(board.camera.unproject_position(lab.e.grid.cells[c]))!=c:
				printerr("PICK ",yaw," ",pitch)
				quit(1)
				return
			frames += 1
	board.yaw = -18
	board.pitch = 22
	board.orbit()
	lab.project()
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://lab.png")
		lab.projection.get_texture().get_image().save_png("user://public.png")
		print("RENDER ",OS.get_user_data_dir()," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		lab.change_tab(2)
		lab.issue("select","cone")
		lab.adjust(10.5,"radius")
		lab.issue("aim",Vector2i(6,5))
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://area.png")
		lab.change_tab(0)
		lab.issue("select","shortbow")
		lab.issue("aim",Vector2i(8,5))
		var since := Time.get_ticks_msec()
		for i in 120: await process_frame
		print("LAB frames=120 avg_fps=",120000.0/maxi(1,Time.get_ticks_msec()-since)," VRAM_MiB=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0)
	lab.issue("confirm")
	lab.issue("roll",20)
	lab.issue("roll",9)
	await create_timer(1.5).timeout
	if lab.e.rules.actors.zombie.hp!=10 or lab.actors.busy>0:
		quit(1)
		return
	lab.issue("undo")
	lab.restart()
	lab.issue("initiative",30)
	lab.issue("all")
	lab.issue("aim",Vector2i(3,5))
	lab.issue("confirm")
	await create_timer(.48).timeout
	if not lab.actors.cast.maria.feet.is_equal_approx(lab.e.current().position):
		printerr("Feet did not follow path")
		quit(1)
		return
	lab.e.rules.actors.zombie.position = lab.e.grid.cells[Vector2i(4,5)]
	lab.actors.cast.zombie.feet = lab.e.rules.actors.zombie.position
	lab.issue("select","dagger")
	lab.issue("aim",Vector2i(4,5))
	lab.issue("confirm")
	lab.issue("roll",1)
	await create_timer(1.3).timeout
	if not lab.e.current().action_used:
		printerr("No melee resolution")
		quit(1)
		return
	await process_frame
	table.close_lab()
	await process_frame
	await process_frame
	if not table.start_screen.visible or is_instance_valid(table.lab):
		quit(1)
		return
	print("PASS menu, ",frames," cameras, projector, shot, undo, restart, return")
	quit()
