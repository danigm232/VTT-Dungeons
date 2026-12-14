extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if value:
		print("PASS ", label)
	else:
		failures += 1
		printerr("FAIL ", label)

func go(table: Node, destination: String) -> bool:
	if not table.switch_map(destination):
		check(false, "requested map " + destination)
		return false
	var deadline := Time.get_ticks_msec() + 190000
	while table.scene_id != destination and Time.get_ticks_msec() < deadline:
		await process_frame
	var ready: bool = table.scene_id == destination and is_instance_valid(table.ui)
	check(ready, "entered " + destination)
	return ready

func send_test(table: Node, body: Dictionary) -> Array:
	var request := HTTPRequest.new()
	request.timeout = 10
	root.add_child(request)
	request.request("http://127.0.0.1:%d/control" % table.lan.port,
		["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	var result: Array = await request.request_completed
	request.queue_free()
	var wire: String = result[3].get_string_from_utf8()
	return [result[1], JSON.parse_string(wire) if not wire.is_empty() else null]

func resume_seat(table: Node, token: String) -> Array:
	var result: Array
	for attempt in range(3):
		result = await send_test(table, {"event": "state", "token": token})
		if result[0] != 0:
			break
		print("LAN transport interrupted during scene activation, retry ", attempt + 1)
		await create_timer(0.3).timeout
	return result

func run() -> void:
	var table := root.get_node_or_null("StormwreckTable")
	check(table != null, "single persistent table")
	if "--table-dm-smoke" in OS.get_cmdline_user_args() or "--table-dm-integration" in OS.get_cmdline_user_args():
		if table: await test_dm(table)
		print("TABLE CHECKS=", checks, " FAILURES=", failures)
		quit(int(failures > 0))
		return
	if "--table-lan-smoke" in OS.get_cmdline_user_args():
		if table: await smoke_lan(table)
		print("TABLE CHECKS=", checks, " FAILURES=", failures)
		quit(int(failures > 0))
		return
	if not table or not await go(table, "retiro"):
		quit(1)
		return
	table.ui.clock_running = false
	table.ui.clock_seconds = 44802
	table.ui.apply_hp_delta("mia", -3)
	table.ui.inventory_bridge.items_for_actor("mia")["test-coin"] = {"name": "Moneda de prueba", "count": 2}
	var maria_stock: Dictionary = table.ui.inventory_bridge.items_for_actor("maria")
	check(maria_stock.get("dagas", {}).get("name", "") == "Dagas" and maria_stock.get("flechas", {}).get("name", "") == "Flechas", "Trinity inventory keeps capitalized display names")
	table.ui.inventory_bridge.held["maria"] = "dagas"
	var maria_payload: Dictionary = table.mobile._inventory_payload(table.ui, "maria")
	check(maria_payload.get("held_name", "") == "Dagas" and maria_payload.get("items", []).any(func(it): return it.get("key") == "dagas" and it.get("name") == "Dagas"), "mobile bridge serves capitalized item and held names")
	table.ui.inventory_bridge.held.erase("maria")
	var first_door: Node = null
	for door in table.active_map.find_children("*", "Node3D", true, false):
		if door.has_method("set_open") and "is_open" in door:
			first_door = door
			break
	check(first_door != null, "Retiro door found")
	var door_path: NodePath
	var door_open := false
	if first_door:
		door_path = table.active_map.get_path_to(first_door)
		door_open = not first_door.is_open
		first_door.set_open(door_open, false)
	var mike: Dictionary = {}
	if table.lan.available:
		var deny: Array = await send_test(table, {"event": "move", "actor": "mike", "epoch": table.epoch})
		check(deny[0] == 401, "movement requires a seat token")
		var join: Array = await send_test(table, {"event": "join", "actor": "mike"})
		check(join[0] == 200, "Mike joins without an invitation")
		mike = join[1] if join[1] is Dictionary else {}
		var duplicate: Array = await send_test(table, {"event": "join", "actor": "mike"})
		check(duplicate[0] == 409, "second device cannot claim Mike")
		var wrong: Array = await send_test(table, {"event": "move", "actor": "mia", "token": mike.get("token", ""), "epoch": table.epoch, "x": 1, "y": 0})
		check(wrong[0] == 403, "Mike cannot control Mia")
		var roll: Array = await send_test(table, {"event": "roll", "token": mike.get("token", ""), "epoch": table.epoch, "sides": 20, "value": 13, "command_id": "physical-1"})
		check(roll[0] == 200 and table.rolls.size() == 1, "physical roll reaches DM once")
		table._resolve_roll(true)
		var resume: Array = await send_test(table, {"event": "state", "token": mike.get("token", "")})
		check(resume[0] == 200 and resume[1].state.rolls[0].status == "accepted", "same seat sees DM result after reconnect")
	var destinations := [] if "--table-retreat-only" in OS.get_cmdline_user_args() else ["camp-a1", "pecio", "retiro"]
	for destination in destinations:
		if not await go(table, destination):
			quit(1)
			return
		check(table.ui.clock_seconds == 44802, "clock preserved in " + destination)
		check(table.ui.combat_controller.rules.actors.mia.hp == 8, "Mia's HP preserved in " + destination)
		check(table.ui.inventory_bridge.items_for_actor("mia").get("test-coin", {}).get("count", 0) == 2, "Mia's backpack preserved in " + destination)
		check(not table.ui.inventory_bridge.items_for_actor("mike").has("test-coin"), "Mike has separate backpack")
		if not mike.is_empty():
			var presence: Array = await resume_seat(table, mike.token)
			check(presence[0] == 200, "mobile seat retained in " + destination)
	if not destinations.is_empty() and not door_path.is_empty():
		var restored: Node = table.active_map.get_node_or_null(door_path)
		check(is_instance_valid(restored) and restored.is_open == door_open, "door state restored on return")
	if not mike.is_empty():
		var resumed: Array = await resume_seat(table, mike.token)
		check(resumed[0] == 200 and resumed[1].state.epoch == table.epoch,
			"connection uses the current map epoch")
		var body: Node3D = table.ui.tokens_by_node.get("WizardToken")
		var before := body.global_position
		var movement: Array = await send_test(table, {"event": "move", "token": mike.token, "epoch": table.epoch, "x": 1, "y": 0, "seq": 1})
		check(movement[0] == 200 and table.movement.has("mike"), "mobile movement reaches correct token")
		await create_timer(0.6).timeout
		check(not table.movement.has("mike"), "motion expires when traffic stops")
		var offset := body.global_position - before
		check(Vector2(offset.x, offset.z).length() > 0.02, "native token translates with mobile input")
	print("TABLE CHECKS=", checks, " FAILURES=", failures)
	quit(int(failures > 0))

func smoke_lan(table: Node) -> void:
	check(table.lan.available, "LAN listener available")
	if not table.lan.available: return
	var denied := await send_test(table, {"event": "move", "actor": "mike"})
	check(denied[0] == 401, "movement requires a seat token")
	var admitted := await send_test(table, {"event": "join", "actor": "mike"})
	check(admitted[0] == 200, "seat acquired without invitation")
	if admitted[0] != 200: return
	var token: String = admitted[1].token
	var occupied := await send_test(table, {"event": "join", "actor": "mike"})
	check(occupied[0] == 409, "seat cannot be reprovisioned concurrently")
	var foreign := await send_test(table, {"event": "move", "token": token, "actor": "mia"})
	check(foreign[0] == 403, "cannot send actions for another hero")
	var snapshot := await send_test(table, {"event": "state", "token": token})
	check(snapshot[0] == 200 and snapshot[1].state.actor == "mike", "seat reconnects by token")
	check(not snapshot[1].state.ready, "controller sees loading state")
	var stale := await send_test(table, {"event": "move", "token": token, "x": 1, "seq": 1})
	check(stale[0] == 409, "movement waits for a loaded map")
	var released := await send_test(table, {"event": "leave", "token": token})
	check(released[0] == 200, "seat released explicitly")

func dm_request(table: Node, route: String, token: String, data: Dictionary = {}) -> Array:
	var client := HTTPRequest.new()
	client.timeout = 12
	root.add_child(client)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not token.is_empty(): headers.append("Authorization: Bearer " + token)
	var post := route == "/api/dm/command"
	var base := str(table.lan.url()) if "--table-dm-relay" in OS.get_cmdline_user_args() else "http://127.0.0.1:%d" % table.lan.port
	client.request(base + route, headers,
		HTTPClient.METHOD_POST if post else HTTPClient.METHOD_GET, JSON.stringify(data) if post else "")
	var result: Array = await client.request_completed
	client.queue_free()
	return [result[1], result[3].get_string_from_utf8()]

func test_dm(table: Node) -> void:
	check(table.qr_texture != null and table.dm_qr_texture != null, "two live QR textures")
	var token: String = table.lan.dm_token
	for route in ["/api/dm/state", "/api/dm/command"]:
		check((await dm_request(table, route, ""))[0] == 401, route + " denies absent token")
		check((await dm_request(table, route, "invalid"))[0] == 403, route + " denies invalid token")
	for route in ["/", "/dm-mobile", "/dm", "/dm-manifest.json", "/health", "/api/travel/state"]:
		var response: Array = await dm_request(table, route, "")
		check(response[0] == 200 and not token in response[1], route + " has no DM token")
	table.regenerate_dm_token()
	check((await dm_request(table, "/api/dm/state", token))[0] == 403, "old QR revoked")
	token = table.lan.dm_token
	var allowed: Array = await dm_request(table, "/api/dm/state", token)
	check(allowed[0] == 200 and not token in allowed[1], "authenticated DM state without echoed key")
	check((await dm_request(table, "/api/travel/not-allowed", token))[0] == 404, "unknown travel endpoint rejected")
	for command in [{"action":"audio_channel","id":"music","value":{"playing":true,"volume":0.21}},
			{"action":"audio_channel","id":"ocean","value":{"playing":true,"volume":0.16,"loop":false,"repeats":2,"rate":0.9}},
			{"action":"sfx","id":"sfx-temple-bell"}]:
		check((await dm_request(table, "/api/dm/command", token, command))[0] == 200, str(command.action) + " reaches director")
	check(is_equal_approx(table.audio_director.layer_states.ocean.volume, 0.16), "ambient mix updates canonical volume")
	if "--table-dm-smoke" in OS.get_cmdline_user_args() or not await go(table, "retiro"): return
	table.add_roll("mike", 20, 13)
	var clock_before: int = table.ui.clock_seconds
	check((await dm_request(table, "/api/dm/command", token, {"action":"clock_add","value":600,"epoch":table.epoch - 1}))[0] == 409, "stale scene command rejected")
	for command in [{"action":"weather","id":"rain"}, {"action":"clock_add","value":600}, {"action":"lightning"},
			{"action":"camera","id":"share","value":false},
			{"action":"roll","id":table.get_pending_roll().id,"value":true},
			{"action":"combat","id":"start"}, {"action":"combat","id":"end"}]:
		command["epoch"] = table.epoch
		var response := await dm_request(table, "/api/dm/command", token, command)
		check(response[0] == 200, "%s reaches native UI (%s)" % [str(command.action), response[0]])
	check(table.ui.get_env_weather() == "rain", "native weather changed")
	check(table.ui.clock_seconds >= clock_before + 600, "native clock advanced ten minutes")
	check(not table.projector_camera_shared, "remote camera sharing suspended")
	check(table.get_pending_roll().is_empty(), "remote request resolved")
	check((await dm_request(table, "/api/dm/command", token, {"action":"map", "id":"camp-a1"}))[0] == 200, "remote map change accepted")
	var deadline := Time.get_ticks_msec() + 180000
	while table.scene_id != "camp-a1" and Time.get_ticks_msec() < deadline:
		await process_frame
	check(table.scene_id == "camp-a1" and is_instance_valid(table.ui), "remote map change loaded")
	if table.scene_id == "camp-a1" and is_instance_valid(table.ui):
		var camp_clock: int = table.ui.clock_seconds
		var rest := await dm_request(table, "/api/dm/command", token, {"action":"camp","id":"short-rest","epoch":table.epoch})
		check(rest[0] == 200, "short rest reaches camp")
		check(table.ui.clock_seconds >= camp_clock + 3600, "camp clock advanced one hour")
	if not await go(table, "pecio"):
		return
	await process_frame
	for fixture in [
		["NavalBallista_C2", "BallistaCarriageJoinery"],
		["ForemastStump_C2", "SparFracture"],
		["FallenForemast_C2", "SparFracture"],
	]:
		var owner: Node = table.active_map.find_child(fixture[0], true, false)
		check(owner != null and owner.has_node(fixture[1]), "Pecio joinery attached to " + fixture[0])
	var audio: Node = table.audio_director
	var wood: Dictionary = audio._find_entry(audio.AMBIENCE_LIBRARY, audio.layer_states.wood.asset_id)
	var hull: AudioStream = audio._load_stream_for_files(wood.get("files", []), true)
	check(audio.layer_states.wood.playing and hull is AudioStreamOggVorbis and hull.loop and hull.get_length() > 55.0,
		"Pecio loops the recorded hull creaks")
	var boards: Dictionary = audio._find_entry(audio.SFX_LIBRARY, "sfx-deck-boards")
	var stream: AudioStream = audio._load_stream_for_files(boards.get("files", []))
	check(stream != null and stream.get_length() > 2.0 and stream.get_length() < 3.0, "recorded deck footsteps load")
	for sound_id in ["sfx-boat-creak", "sfx-deck-boards"]:
		check((await dm_request(table, "/api/dm/command", token, {"action":"sfx","id":sound_id}))[0] == 200,
			"DM can trigger " + sound_id)
	check(audio.get_state().layers.ocean.asset_id == "pecio-loop-breakers", "wreck starts with the deck surf")
	check((await dm_request(table, "/api/dm/command", token, {"action":"audio_preset","id":"pecio_hold"}))[0] == 200, "DM selects the hold preset")
	check(audio.get_state().layers.ocean.asset_id == "pecio-loop-hold", "hold replaces surf in the same layer")
	check((await dm_request(table, "/api/dm/command", token, {"action":"audio_preset","id":"boat"}))[0] == 200, "DM can return to the deck mix")
	for id in ["sfx-pecio-harpy-screech", "sfx-pecio-zombie-moaning", "sfx-pecio-zombie-bite", "sfx-pecio-ghoul-snarl", "sfx-pecio-wave-splash"]:
		check(id in audio.get_state().recommended_sfx, "wreck recommendation: " + id)
		check((await dm_request(table, "/api/dm/command", token, {"action":"sfx","id":id}))[0] == 200, "DM plays " + id)
	table.ui.set_role("dm")
	var hud: RefCounted = table.ui.dm_hud
	hud.drawer_tab = "audio"
	hud.drawer_open = true
	hud._rebuild_drawer()
	var effects_tab := hud.drawer_body.find_child("DmAudioEffects", true, false) as Button
	var effect_search := hud.drawer_body.find_child("DmAudioEffectSearch", true, false) as LineEdit
	check(effects_tab != null and effect_search != null, "native DM can open the audio drawer")
	if effects_tab and effect_search:
		effects_tab.pressed.emit()
		check(effect_search.is_visible_in_tree(), "native effects view shows the search field")
