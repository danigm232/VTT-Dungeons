extends SceneTree

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var table = root.get_node("StormwreckTable")
	table.show_start_screen()
	var button = table.start_screen.find_child("DioramaP1", true, false)
	button.pressed.emit()
	await process_frame
	if not is_instance_valid(table.diorama) or table.diorama.walkers.size() != 3 or table.start_screen.visible:
		quit(1)
		return
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F5
	table.diorama._unhandled_input(key)
	await process_frame
	print("P1 ", table.diorama.points)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../../tmp/diorama-mesa.png")
	key.keycode = KEY_ESCAPE
	table.diorama._unhandled_input(key)
	await process_frame
	if is_instance_valid(table.diorama) or not table.start_screen.visible or table.loader.map_pending:
		quit(1)
		return
	print("PASS P1 menu, three walkers, F5, Esc")
	quit()
