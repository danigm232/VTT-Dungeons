extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var table = root.get_node("StormwreckTable")
	table.sync_active_role("dm")
	if not table.switch_map("retiro"):
		quit(1)
		return
	var started := Time.get_ticks_msec()
	while not is_instance_valid(table.ui) and Time.get_ticks_msec()-started<240000:
		await process_frame
	if not is_instance_valid(table.ui):
		quit(1)
		return
	var ui = table.ui
	ui.set_role("dm")
	var hud = ui.dm_hud
	hud.drawer_tab = "connection"
	hud.drawer_open = true
	hud._rebuild_drawer()
	var button = hud.drawer_body.find_child("CombatLab",true,false)
	if button==null:
		printerr("No DM entry")
		quit(1)
		return
	var before: Vector3 = ui.tokens_by_node.RogueToken.global_position
	button.pressed.emit()
	await process_frame
	if table.lab==null or table.active_map.process_mode!=Node.PROCESS_MODE_DISABLED:
		printerr("Map not suspended")
		quit(1)
		return
	table.close_lab()
	await process_frame
	var ctrl = ui.combat_controller
	if not before.is_equal_approx(ui.tokens_by_node.RogueToken.global_position) or not ctrl.rules.sight_check.is_valid():
		printerr("Map changed or missing targeting")
		quit(1)
		return
	var ids := ["maria","zombie","zombie-2","zombie-3"]
	for id in ids+["mia","mike"]:
		if not ctrl.rules.actors.has(id) or not is_instance_valid(ctrl.token(id)):
			printerr("Missing encounter token ",id)
			quit(1)
			return
		# Reveal only in this isolated test, exercising the native lazy-loading path.
		if ctrl.token(id).char_profile.is_empty():
			ctrl.token(id).show()
			await process_frame
		var profile: Dictionary = ctrl.token(id).char_profile
		if not profile.get("idle_hd",false) or profile.clips.combat_idle.frames.size()!=48 or profile.dir_states.idle.se.frames.size()!=48:
			printerr("No HD stance ",id)
			quit(1)
			return
		if id in ["mia","mike"]:
			var token = ctrl.token(id)
			for key in ["spell","hit"]:
				if token._pick_clip_from_profile(key,"se").frames.size()!=12:
					printerr("No campaign animation ",id," ",key)
					quit(1)
					return
	ctrl.rules.start(ids)
	for i in ids.size(): ctrl.rules.submit_initiative(ids[i],20-i)
	ctrl.armed = ctrl.rules.action_for("maria","shortbow")
	ctrl.dialog.hide()
	ctrl.update_preview_point(ctrl.token("zombie").global_position,"zombie")
	await create_timer(.4).timeout
	var bridge = ctrl.rules.sight_check.get_object()
	if not is_instance_valid(bridge.paint.mesh) or not bridge.paint.visible:
		printerr("No floor projection")
		quit(1)
		return
	var rogue = ctrl.token("maria")
	if not rogue.char_profile.get("combat_gestures",false):
		printerr("No campaign gestures")
		quit(1)
		return
	if not ctrl.rules.request_basic("maria","drink-potion","Poción") or not ctrl.rules.submit(1,"maria","test-potion"):
		printerr("Cannot confirm gesture ",ctrl.rules.last_error)
		quit(1)
		return
	if rogue.action_anim_name!="drink_potion" or rogue.active_clip_frames.size()!=8:
		printerr("Wrong map clip ",rogue.action_anim_name)
		quit(1)
		return
	print("PASS map, DM drawer, suspension, return, 3 sailors, world projection, 8 frames in campaign, verified cells=",ui.grid_node.verified_cells.size())
	quit()
