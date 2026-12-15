extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func run() -> void:
	var table = root.get_node("StormwreckTable")
	table.show_start_screen()
	var screen = table.start_screen
	check(table.scene_id == "" and not table.loader.map_pending, "menu before map")
	var player := "--test-player" in OS.get_cmdline_user_args()
	var target := "camp-playa" if player else "retiro"
	if "--test-pecio" in OS.get_cmdline_user_args(): target = "pecio"
	screen.destination.select(table.MAPS.keys().find(target))
	screen.role.select(0 if player else 1)
	screen.enter.pressed.emit()
	check(table.active_role == ("player" if player else "dm") and not screen.visible, "role requested")
	var deadline := Time.get_ticks_msec() + 420000
	while table.scene_id != target and Time.get_ticks_msec() < deadline:
		await process_frame
		if Engine.get_process_frames() % 600 == 0: print(table.loader.status.text)
	if not is_instance_valid(table.ui):
		check(false, "timeout " + table.loader.status.text)
		quit(1)
		return
	await physics_frame
	var ui = table.ui
	if player:
		check(ui.current_role == "player" and not ui.dm_root.visible, "player entered camp")
		ui.set_role("dm")
	check(ui.current_role == "dm", "DM entered")
	var library = ui.map_interaction.get_node("NpcLibrary")
	library.filter("arpia")
	check(library.choices.item_count == 1, "accent-free search")
	library.arm()
	check(library.pending == "harpy", "harpy armed")
	var origin: Vector3 = ui.get_active_token_node().global_position
	var found := false
	for i in range(24):
		var aim := origin + Vector3.RIGHT.rotated(Vector3.UP, i * 0.63) * (3.0 + floori(i / 10.0) * 2.0)
		var ray := PhysicsRayQueryParameters3D.create(aim + Vector3.UP * 2, aim - Vector3.UP * 4, 1)
		var hit = ui.camera.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.6 or hit.collider is CharacterBody3D: continue
		var point: Vector3 = hit.position + Vector3.UP * 0.12
		if not ui.map_interaction.can_place(ui.get_active_token_node(), point): continue
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = ui.camera.unproject_position(hit.position)
		library._input(click)
		if library.pending.is_empty() and library.snapshot().size() == 1:
			found = true
			break
		print("Blocked ", point, " ", library.hint.text)
	check(found, "click placement")
	if found:
		await physics_frame
		var token = ui.map_interaction.selected
		if token:
			check(token.char_key == "harpy" and token.sprite.texture != null, "sprite")
			check(ui.combat_controller.rules.actors[ui.selected_enemy_id].hp == 38, "combat")
			ui.map_interaction._choose(5)
			await process_frame
			check(not token.visible and not ui.get_selected_enemy().revealed and token.collision.disabled, "visibility")
			ui.toggle_enemy_revealed(ui.selected_enemy_id)
			await physics_frame
			check(token.visible and ui.get_selected_enemy().revealed, "reveal")
			check(library.snapshot().size() == 1, "snapshot")
			check(not library.spawn("harpy", token.global_position), "reject occupied target")
			var added := false
			for step in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				if library.spawn("sw-runara", token.global_position + step * 3):
					added = true
					break
			check(added, "registered NPC")
			check(ui.map_interaction.selected.char_key == "sw-runara", "NPC profile")
	library.filter("not-a-character")
	check(library.place.disabled, "empty search")
	library.filter("arpía")
	library.arm()
	ui.set_role("player")
	check(library.pending.is_empty() and not library.spawn("harpy", origin), "player cannot add")
	quit(failures)
