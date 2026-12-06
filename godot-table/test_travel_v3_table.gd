extends SceneTree
## Fase 2 — Unified StormwreckTable + Travel 2D V3 + LAN Security Integration Suite.

var checks := 0
var failures := 0

func check(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("[PASS] TI: ", label)
	else:
		failures += 1
		printerr("[FAIL] TI: ", label)

func _initialize() -> void:
	run.call_deferred()

func http_post(port: int, path: String, body: Dictionary) -> Array:
	var req := HTTPRequest.new()
	req.timeout = 10
	root.add_child(req)
	req.request("http://127.0.0.1:%d%s" % [port, path], ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	var res: Array = await req.request_completed
	req.queue_free()
	var wire: String = res[3].get_string_from_utf8()
	return [res[1], JSON.parse_string(wire) if not wire.is_empty() else {}]

func http_get(port: int, path: String) -> Array:
	var req := HTTPRequest.new()
	req.timeout = 10
	root.add_child(req)
	req.request("http://127.0.0.1:%d%s" % [port, path], [], HTTPClient.METHOD_GET)
	var res: Array = await req.request_completed
	req.queue_free()
	var wire: String = res[3].get_string_from_utf8()
	return [res[1], JSON.parse_string(wire) if not wire.is_empty() else {}]

func go(table: Node, dest: String) -> bool:
	if not table.switch_map(dest):
		return false
	var deadline := Time.get_ticks_msec() + 150000
	while table.scene_id != dest and Time.get_ticks_msec() < deadline:
		await process_frame
	return table.scene_id == dest

func run() -> void:
	var table := root.get_node_or_null("StormwreckTable")
	check(table != null, "StormwreckTable autoload available")
	if table == null:
		quit(1)
		return

	# Boot Retiro 2.5D -> sync clock/actors -> Launch Travel P1 outbound -> arrive Pleamar
	check(await go(table, "retiro"), "Entered Retiro 2.5D")
	table.ui.clock_running = false
	table.ui.clock_seconds = 32400 # 09:00
	check(table.start_travel_route("P1", "outbound"), "Started P1 outbound from Retiro")
	var dl := Time.get_ticks_msec() + 60000
	while table.scene_id != "travel" and Time.get_ticks_msec() < dl:
		await process_frame
	check(table.scene_id == "travel" and is_instance_valid(table.active_map), "Entered Travel 2D P1 scene")
	for _i in range(4):
		await process_frame

	# TI-Security: LAN state sanitization & DM auth enforcement
	if table.lan.available:
		var port: int = table.lan.port
		# Trigger kobolds ambush (has secret ambush_stealth_total & dm_notes)
		table.apply_travel_dm_command({"action": "trigger_event", "value": "enc_renegade_kobolds"})
		await create_timer(0.1).timeout
		var st_res: Array = await http_get(port, "/api/travel/state")
		var tr_pub: Dictionary = st_res[1].get("travel", {}) if st_res[1] is Dictionary else {}
		var ev_pub: Dictionary = tr_pub.get("active_event", {})
		check(st_res[0] == 200 and not ev_pub.has("dm_notes") and not ev_pub.has("ambush_stealth_total") and not ev_pub.has("party_surprised") and not ev_pub.has("surprised_actor_ids") and not tr_pub.has("encounter_data"), "LAN /api/travel/state strips all DM notes, ambush rolls & encounter internals")

		# Unauthenticated DM POST blocked
		var dm_unauth: Array = await http_post(port, "/api/travel/dm", {"action": "set_weather", "value": "storm"})
		check(dm_unauth[0] == 403, "POST /api/travel/dm without DM token rejected with 403")

		# Player seat token trying DM endpoint blocked (privilege escalation!)
		var seat_join: Array = await http_post(port, "/control", {"event": "join", "actor": "mia"})
		var mia_tok: String = str(seat_join[1].get("token", ""))
		var dm_escal: Array = await http_post(port, "/api/travel/dm", {"token": mia_tok, "action": "complete_arrival"})
		check(dm_escal[0] == 403, "Mobile player seat token cannot invoke /api/travel/dm (403)")

		# Player trying dm_override via /control blocked
		var pl_override: Array = await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "ta-1", "kind": "tide_choice", "choice": "dm_override"})
		check(pl_override[0] != 200, "Player seat cannot force dm_override on tide choice")

		# Player executing allowed travel event action succeeds for own actor
		var pl_bribe: Array = await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "ta-2", "kind": "resolve_event", "action_id": "check_ambush"})
		check(pl_bribe[0] == 200, "Authenticated player seat can execute allowed travel action")

		# Malformed / non-whitelisted DM command rejected with 400
		var dm_bad: Array = await http_post(port, "/api/travel/dm", {"dm_token": table.lan.dm_token, "action": "arbitrary_evil_exec"})
		check(dm_bad[0] == 400, "Disallowed/malformed DM action rejected with 400")

		# Authorized DM POST succeeds
		var dm_ok: Array = await http_post(port, "/api/travel/dm", {"dm_token": table.lan.dm_token, "action": "set_weather", "value": "storm"})
		check(dm_ok[0] == 200 and table.env_weather == "storm", "Authorized DM token applies weather command (200)")

		# V3.1 LAN Mobile Integration: full player state during travel, joystick move, auto-march, formation & safe disconnect/reconnect
		table.apply_travel_dm_command({"action": "clear_encounter"})
		table.active_map.progress.paused = false
		table.apply_travel_dm_command({"action": "set_weather", "value": "clear"})
		table.apply_travel_dm_command({"action": "dm_confirm_preparation"})
		await process_frame
		var m_state: Dictionary = table.mobile.actor_full_state(table, "mia", [])
		check(bool(m_state.get("ready", false)) and String(m_state.get("mode", "")) == "travel" and m_state.has("travel") and not (m_state["travel"] as Dictionary).has("encounter_data"), "V3.1 Mobile bridge returns ready=true, mode=travel & sanitized state during 2D travel")
		table.apply_travel_dm_command({"action": "dm_stop_all"})
		var mia_x_before: float = float(table.active_map.actor_states["cleric"]["world_x"])
		var mike_x_before: float = float(table.active_map.actor_states["wizard"]["world_x"])
		var mv_res: Array = await http_post(port, "/control", {"event": "move", "token": mia_tok, "epoch": table.epoch, "seq": 1, "x": 1.0, "y": 0.0})
		for _mv in range(12):
			table.active_map.step_individual_gameplay(0.05)
		var mia_moved_only: bool = float(table.active_map.actor_states["cleric"]["world_x"]) > mia_x_before + 5.0 and absf(float(table.active_map.actor_states["wizard"]["world_x"]) - mike_x_before) < 0.01
		check(mv_res[0] == 200 and mia_moved_only, "V3.1 Mobile joystick /control move steers ONLY owning player character in 2D travel")
		var am_res: Array = await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "v31-am", "kind": "set_auto_march", "enabled": true})
		var stp_res: Array = await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "v31-stp", "kind": "stop"})
		var rg_res: Array = await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "v31-rg", "kind": "request_regroup"})
		var cf_res: Array = await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "v31-cf", "kind": "confirm_formation", "ready": true})
		check(am_res[0] == 200 and stp_res[0] == 200 and rg_res[0] == 200 and cf_res[0] == 200, "V3.1 Mobile travel_action (auto_march/stop/regroup/confirm_formation) all succeed")
		var dm_sep: Array = await http_post(port, "/api/travel/dm", {"dm_token": table.lan.dm_token, "action": "dm_set_max_separation", "value": 20.0})
		var dm_wind: Array = await http_post(port, "/api/travel/dm", {"dm_token": table.lan.dm_token, "action": "dm_set_wind", "value": "breeze"})
		check(dm_sep[0] == 200 and dm_wind[0] == 200 and is_equal_approx(table.active_map.max_separation_m, 20.0), "V3.1 Authorized DM LAN commands (max_separation & wind) succeed")

		# Leave seat cleanly -> halts hero safely; re-join restores without reset!
		await http_post(port, "/control", {"event": "travel_action", "token": mia_tok, "epoch": table.epoch, "command_id": "v31-am2", "kind": "set_auto_march", "enabled": true})
		await http_post(port, "/control", {"event": "leave", "token": mia_tok})
		var halted_on_leave: bool = bool(table.active_map.actor_states["cleric"]["disconnected"]) and not bool(table.active_map.actor_states["cleric"]["auto_march"])
		var rejoin: Array = await http_post(port, "/control", {"event": "join", "actor": "mia"})
		var rejoined_ok: bool = rejoin[0] == 200 and not bool(table.active_map.actor_states["cleric"]["disconnected"]) and table.scene_id == "travel"
		check(halted_on_leave and rejoined_ok, "V3.1 LAN disconnect halts character safely & reconnect restores travel session intact")
		await http_post(port, "/control", {"event": "leave", "token": str(rejoin[1].get("token", ""))})

	# TI-Camp detour & resume mid-route
	table.active_map.progress.jump_to_outbound_km(2.8) # P1.2 has camp-bosque
	var camp_started: bool = table.active_map.request_camp_detour()
	var camp_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "camp-bosque" and Time.get_ticks_msec() < camp_dl:
		await process_frame
	check(camp_started and table.scene_id == "camp-bosque" and table.has_travel_resume_point(), "Camp detour switches to camp-bosque & preserves exact resume snapshot")
	check(table.resume_travel_from_camp(), "Resumed travel from camp detour")
	var ret_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "travel" and Time.get_ticks_msec() < ret_dl:
		await process_frame
	check(is_equal_approx(table.active_map.progress.outbound_km, 2.8), "Travel resumed at exact outbound_km 2.8")

	# TI-Boat out -> Pleamar arrival -> walk back P1 -> block P3 outbound from Retiro without DM override
	check(table.start_travel_route("P3", "outbound"), "Sail P3 boat out from Retiro pier")
	for _i in range(4):
		await process_frame
	table.apply_travel_dm_command({"action": "complete_arrival"})
	var pl_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "pleamar" and Time.get_ticks_msec() < pl_dl:
		await process_frame
	check(table.scene_id == "pleamar" and table.get_rowboat_location() == "pleamar_b1", "Boat anchored cleanly at pleamar_b1 upon P3 arrival")
	check(table.start_travel_route("P1", "return"), "Walk back P1 return on foot leaving boat at Pleamar")
	var t_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "travel" and Time.get_ticks_msec() < t_dl:
		await process_frame
	for _i in range(4):
		await process_frame
	table.apply_travel_dm_command({"action": "complete_arrival"})
	var rt_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "retiro" and Time.get_ticks_msec() < rt_dl:
		await process_frame
	var blocked_boat: bool = not table.start_travel_route("P3", "outbound", {"dm_override": false})
	check(table.scene_id == "retiro" and blocked_boat, "Boat left at Pleamar prevents P3 departure from Retiro without DM override")

	# TI-Pecio C9 hull breach spawn & projector / DM layer isolation
	check(table.start_travel_route("R1", "outbound", {"dm_override": true}), "Launch R1 to Pecio with DM override")
	var r1_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "travel" and Time.get_ticks_msec() < r1_dl:
		await process_frame
	for _i in range(4):
		await process_frame
	var dm_layer_iso: bool = table.active_map.dm_panel.layer == 25 and table.active_map.ui_node.layer == 10
	check(dm_layer_iso, "DM panel layer 25 strictly separated from Player HUD layer 10")
	table.apply_travel_dm_command({"action": "set_pecio_entry", "value": "c9_hull_breach"})
	table.apply_travel_dm_command({"action": "complete_arrival"})
	var pc_dl := Time.get_ticks_msec() + 90000
	while table.scene_id != "pecio" and Time.get_ticks_msec() < pc_dl:
		await process_frame
	check(table.scene_id == "pecio" and table.last_arrival_spawn_id == "from_travel_c9", "R1 arrival enters Pecio with exact C9 hull breach spawn")

	if table.scene_id == "pecio":
		check(table.get_rowboat_location() == "pecio_south" and is_instance_valid(table.active_map.find_child("Rowboat", true, false)), "R1 moors the only boat at Pecio")
		var return_started: bool = table.start_travel_route("R1", "return")
		check(return_started, "R1 can sail back without DM override")
		if return_started:
			var boat_return_deadline := Time.get_ticks_msec() + 90000
			while table.scene_id != "travel" and Time.get_ticks_msec() < boat_return_deadline:
				await process_frame
			check(table.scene_id == "travel", "R1 return opens the travel scene")
			if table.scene_id == "travel":
				table.apply_travel_dm_command({"action": "complete_arrival"})
				var pier_deadline := Time.get_ticks_msec() + 90000
				while table.scene_id != "retiro" and Time.get_ticks_msec() < pier_deadline:
					await process_frame
				check(table.scene_id == "retiro" and table.last_arrival_spawn_id == "from_retreat_boat" and table.get_rowboat_location() == "retiro_pier", "R1 return restores the party and the boat at the Retiro pier")

	print("==================================================")
	print("TABLE_TRAVEL_V3_CHECKS: %d PASSED, %d FAILED" % [checks - failures, failures])
	print("==================================================")
	quit(int(failures > 0))
