extends SceneTree
## EXP01-R1 Complete Automated End-to-End Verification Suite (Fases 1, 3, 4 & 5).
## Validates genuine manual gameplay (NO QA jump shortcuts on main round-trip),
## single canonical rowboat authority, physical C1 climb, submerged C9 split-party access,
## Playa lateral cove camp detour/resume, DM encounter pause/resume, and optional fast travel.

const TravelTypes = preload("res://travel/core/travel_types.gd")

var checks := 0
var failures := 0

func check(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("[PASS] EXP01: ", label)
	else:
		failures += 1
		printerr("[FAIL] EXP01: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _wait_scene(tbl: Node, target: String, timeout_ms: int = 120000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while tbl.scene_id != target and Time.get_ticks_msec() < deadline:
		await process_frame
	for _i in range(4):
		await process_frame
	return tbl.scene_id == target

func _row_manual_to_km(ctrl: Node, dir_x: float, target_km: float, max_steps: int = 400, dt: float = 0.20) -> void:
	var helm_id: String = ctrl.formation.get_boat_helm_actor_id()
	for _i in range(max_steps):
		if ctrl.progress.has_arrived:
			break
		if dir_x > 0.0 and float(ctrl.progress.outbound_km) >= target_km:
			break
		if dir_x < 0.0 and float(ctrl.progress.outbound_km) <= target_km:
			break
		ctrl.set_actor_manual_input(helm_id, Vector2(dir_x, 0.0), true, "")
		ctrl.step_individual_gameplay(dt)

func _run() -> void:
	var tbl := root.get_node_or_null("StormwreckTable")
	check(tbl != null, "StormwreckTable autoload active")
	if tbl == null:
		quit(1)
		return

	# 1. Boot Retiro 3D & verify retreat-terrain-v2.json + TacticalGridOverlay + single boat at pier
	check(tbl.switch_map("retiro") and await _wait_scene(tbl, "retiro"), "F0/F1: Loaded Retiro 3D cleanly")
	var terrain_ok := FileAccess.file_exists("res://assets/data/retreat-terrain-v2.json")
	var grid: Node = tbl.active_map.find_child("TacticalGridOverlay", true, false)
	check(terrain_ok and is_instance_valid(grid), "F0: retreat-terrain-v2.json present and TacticalGridOverlay instantiated")
	check(tbl.get_rowboat_location() == "retiro_pier", "F1: Single canonical rowboat starts at retiro_pier")
	tbl.ui.clock_running = false
	tbl.ui.clock_seconds = 36000 # 10:00

	# 2. Embark R1 outbound manually -> verify starts STOPPED and zero auto-advance
	check(tbl.start_travel_route("R1", "outbound", {"expedition_manual": true}), "F1: Launched R1 outbound in manual expedition mode")
	check(await _wait_scene(tbl, "travel"), "F1: Entered Travel 2D R1 scene")
	var ctrl: Node = tbl.active_map
	check(bool(ctrl.get("expedition_manual")) == true and bool(ctrl.get("boat_auto_sail")) == false, "F1: R1 expedition_manual=true & boat_auto_sail=false at start")
	var km0: float = float(ctrl.progress.outbound_km)
	for _idle in range(25):
		ctrl.step_individual_gameplay(0.05)
	check(is_equal_approx(float(ctrl.progress.outbound_km), km0), "F1: Boat stays completely stopped with zero input (no auto-advance)")

	# Attempting auto-sail or DM normal commands must NOT start auto-advance
	var auto_res: Dictionary = ctrl.set_actor_auto_march("cleric", true, "", true)
	ctrl.apply_dm_command({"action": "set_speed", "value": 2.0})
	ctrl.apply_dm_command({"action": "toggle_pause"})
	ctrl.apply_dm_command({"action": "toggle_pause"})
	ctrl.apply_dm_command({"action": "set_weather", "value": "mist"})
	ctrl.on_player_disconnected("cleric")
	ctrl.on_player_reconnected("cleric", "seat-test")
	for _idle2 in range(15):
		ctrl.step_individual_gameplay(0.05)
	check(not bool(auto_res.get("ok", true)) and not bool(ctrl.get("boat_auto_sail")) and is_equal_approx(float(ctrl.progress.outbound_km), km0), "F1: Auto-sail blocked & pause/speed/weather/reconnect never trigger auto-advance")

	# 3. Manual forward -> expiry stop -> manual reverse & heading turn -> cancel/return to Retiro pier
	var clk_before: int = int(ctrl.clock.clock_seconds)
	_row_manual_to_km(ctrl, 1.0, 0.25, 250, 0.20)
	var km_fwd: float = float(ctrl.progress.outbound_km)
	check(km_fwd >= 0.24 and int(ctrl.get("boat_facing")) == TravelTypes.Direction.OUTBOUND and int(ctrl.clock.clock_seconds) > clk_before, "F1: Manual forward rowing advances km (%.2f), sets OUTBOUND heading & advances global clock" % km_fwd)

	# Expire manual input -> must stop completely
	ctrl.boat_manual_until_ms = Time.get_ticks_msec() - 10
	ctrl.step_individual_gameplay(0.05)
	var km_after_exp: float = float(ctrl.progress.outbound_km)
	ctrl.step_individual_gameplay(0.05)
	check(is_equal_approx(float(ctrl.progress.outbound_km), km_after_exp) and not bool((ctrl.actor_states["cleric"] as Dictionary).get("is_moving", true)), "F1: Boat stops immediately upon manual input expiry")

	# Reverse all the way back to pier (clean cancel/return to origin!)
	_row_manual_to_km(ctrl, -1.0, km_after_exp - 0.02, 20, 0.20)
	check(int(ctrl.get("boat_facing")) == TravelTypes.Direction.RETURN and float(ctrl.progress.outbound_km) < km_after_exp, "F1: Manual reverse turns boat heading to RETURN and rows back")
	_row_manual_to_km(ctrl, -1.0, -1.0, 260, 0.20)
	check(await _wait_scene(tbl, "retiro", 90000) and tbl.get_rowboat_location() == "retiro_pier", "F1: Reversing back to 0.0 km cleanly returns party & single boat to Retiro pier Z1")

	# 4. Repeatable embarkation -> manual row to R1.2 -> Fase 4 Playa cove camp detour & exact resume!
	check(tbl.start_travel_route("R1", "outbound", {"expedition_manual": true}), "F1: Repeatable re-embarkation from Retiro pier succeeds")
	check(await _wait_scene(tbl, "travel", 90000), "F4: Re-entered Travel 2D R1")
	ctrl = tbl.active_map
	ctrl.apply_dm_command({"action": "set_speed", "value": 4.0})
	_row_manual_to_km(ctrl, 1.0, 1.50, 300, 0.20) # Row manually into R1.2 (~1.50 km)
	check(ctrl.progress.current_segment != null and ctrl.progress.current_segment.id == "R1.2", "F4: Manual rowing reached segment R1.2 (km=%.2f)" % ctrl.progress.outbound_km)
	var km_before_camp: float = float(ctrl.progress.outbound_km)
	var inter_r12: Array = ctrl.get_nearby_interactables("cleric")
	var has_camp_inter := false
	for it in inter_r12:
		if String(it.get("id", "")) == "camp_detour":
			has_camp_inter = true
			break
	check(has_camp_inter and ctrl.persistence.has_discovered_waypoint("camp_playa"), "F4: Playa lateral cove interactable & waypoint discovery active in R1.2")
	var camp_res: Dictionary = ctrl.interact_near("cleric", "camp_detour")
	var entered_camp := bool(camp_res.get("ok", false)) and await _wait_scene(tbl, "camp-playa", 90000)
	check(entered_camp, "F4: Detoured into optional lateral cove Campamento Playa (camp_wreck_beach.tscn)")
	check(tbl.get_rowboat_location() == "camp_playa" and tbl.has_travel_resume_point(), "F4: Single rowboat moored at camp_playa with exact resume snapshot stored")
	if not entered_camp:
		print("EXP01_ROUNDTRIP_CHECKS: %d PASSED, %d FAILED" % [checks - failures, failures])
		quit(1)
		return
	var camp_ctrl: Node = tbl.active_map
	var rest_out: Dictionary = camp_ctrl.perform_camp_rest("short-rest")
	check(String(rest_out.get("rest_kind", "")) == "short-rest" and camp_ctrl.can_return_to_travel(), "F4: Short rest completed in Playa camp & return_to_travel available")
	var back_travel: bool = bool(camp_ctrl.return_to_travel_expedition()) and await _wait_scene(tbl, "travel", 90000)
	check(back_travel, "F4: Returned cleanly from Playa camp back to R1 travel")
	if not back_travel:
		print("EXP01_ROUNDTRIP_CHECKS: %d PASSED, %d FAILED" % [checks - failures, failures])
		quit(1)
		return
	ctrl = tbl.active_map
	check(absf(float(ctrl.progress.outbound_km) - km_before_camp) < 0.02 and tbl.get_rowboat_location() == "in_transit" and not bool(ctrl.get("boat_auto_sail")), "F4: Resumed at exact R1 outbound_km (%.2f) with boat in_transit and stopped" % ctrl.progress.outbound_km)

	# 5. Fase 5 DM encounter pause/resume without re-enabling auto-advance
	ctrl.apply_dm_command({"action": "trigger_event", "value": "ev_wreck_flotsam"})
	var km_enc: float = float(ctrl.progress.outbound_km)
	_row_manual_to_km(ctrl, 1.0, km_enc + 0.50, 8, 0.15)
	check(ctrl.encounter_ctrl.is_active() and is_equal_approx(float(ctrl.progress.outbound_km), km_enc), "F5: Active DM encounter pauses manual R1 boat movement cleanly")
	ctrl.apply_dm_command({"action": "clear_encounter"})
	for _idle3 in range(10):
		ctrl.step_individual_gameplay(0.05)
	check(not ctrl.encounter_ctrl.is_active() and is_equal_approx(float(ctrl.progress.outbound_km), km_enc) and not bool(ctrl.get("boat_auto_sail")), "F5: Resuming after DM encounter keeps boat stopped (zero auto-advance)")

	# 6. Manual row all the way to R1.4 Pecio starboard mooring -> physical C1 climb & descend!
	ctrl.apply_dm_command({"action": "set_speed", "value": 6.0})
	_row_manual_to_km(ctrl, 1.0, 5.0, 400, 0.20)
	var entered_pecio := await _wait_scene(tbl, "pecio", 90000)
	check(entered_pecio, "F1: Manual rowing through R1.3-R1.4 arrived at Pecio (3D)")
	if not entered_pecio:
		print("EXP01_ROUNDTRIP_CHECKS: %d PASSED, %d FAILED" % [checks - failures, failures])
		quit(1)
		return
	check(tbl.last_arrival_spawn_id == "from_travel_c1" and tbl.get_rowboat_location() == "pecio_south", "F1: Arrived with canonical from_travel_c1 spawn and single boat at pecio_south")
	var pecio: Node = tbl.active_map
	var boat := pecio.find_child("Rowboat", true, false) as Node3D
	var all_boats: Array[Node] = pecio.find_children("*Rowboat*", "Node3D", true, false)
	var boat_controllers := 0
	for b in all_boats:
		if b.has_method("board") and b.has_method("disembark"):
			boat_controllers += 1
	check(is_instance_valid(boat) and boat_controllers == 1 and bool(pecio.player_token.get("in_boat")), "F1: Single authoritative Rowboat present & party arrives seated aboard at starboard mooring")

	# Physical shrouds climb from moored boat up to C1 deck!
	var trans_up: Node = pecio.find_child("Trans_P01_Board_C1", true, false)
	check(is_instance_valid(trans_up), "F1: Physical starboard shrouds climb transition Trans_P01_Board_C1 present")
	if is_instance_valid(trans_up):
		trans_up.call("_sync_nearby_state", true)
		trans_up.call("execute_transition")
		await create_timer(1.25).timeout
		check(not bool(pecio.player_token.get("in_boat")) and not bool(pecio.player_token.get("in_water")) and pecio.player_token.position.y > -1.0, "F1: Physical C1 shrouds climb disembarks hero from boat onto Deck C1 (y=%.2f)" % pecio.player_token.position.y)

	# Physical descent from C1 deck back down to moored boat!
	var trans_down: Node = pecio.find_child("Trans_P01_Descend_Boat", true, false)
	check(is_instance_valid(trans_down), "F1: Physical descent transition Trans_P01_Descend_Boat present")
	if is_instance_valid(trans_down):
		pecio.player_token.global_position = trans_down.global_position + Vector3(0.0, 0.1, 0.0)
		for _f in range(3):
			await process_frame
		trans_down.call("_sync_nearby_state", true)
		trans_down.call("execute_transition")
		await create_timer(1.25).timeout
		check(bool(pecio.player_token.get("in_boat")), "F1: Descending shrouds cleanly returns hero aboard moored Rowboat")

	# 7. Fase 3 Submerged Stern Breach C9 access + Split-party handling + return to boat!
	boat.call("disembark", pecio.player_token)
	var trans_c9_in: Node = pecio.find_child("Trans_P16_In", true, false)
	var trans_c9_out: Node = pecio.find_child("Trans_P16_Out", true, false)
	check(is_instance_valid(trans_c9_in) and is_instance_valid(trans_c9_out), "F3: Bidirectional stern breach transitions Trans_P16_In & Trans_P16_Out present")
	if is_instance_valid(trans_c9_in):
		pecio.player_token.global_position = trans_c9_in.global_position + Vector3(0.0, 0.2, 0.0)
		pecio.player_token.set("in_water", true)
		pecio.player_token.set("in_open_ocean", true)
		for _f in range(3):
			await process_frame
		trans_c9_in.call("_sync_nearby_state", true)
		trans_c9_in.call("execute_transition")
		await create_timer(1.25).timeout
		var zones: Dictionary = pecio.get_party_zone_summary()
		check(String(zones.get("PlayerToken", "")) == "c9_hold" and String(zones.get("RogueToken", "")) == "boat" and bool(pecio.player_token.get("in_water")), "F3: Swimmer enters submerged hold C9 while companions stay in moored boat (zones=%s)" % str(zones))
		var split_dep: Dictionary = boat.call("request_return_to_retiro", false)
		check(not bool(split_dep.get("ok", true)) and bool(split_dep.get("split_blocked", false)), "F3: Departing while party is split (hero inside C9) is blocked under require_regroup policy")
		# Swim back out to sea via Trans_P16_Out and re-board boat!
		pecio.player_token.global_position = trans_c9_out.global_position + Vector3(0.0, 0.1, 0.0)
		for _f in range(3):
			await process_frame
		trans_c9_out.call("_sync_nearby_state", true)
		trans_c9_out.call("execute_transition")
		await create_timer(1.25).timeout
		check(pecio.player_token.position.x < -31.0 and bool(pecio.player_token.get("in_water")), "F3: Swimmer exits C9 back to open sea via stern breach (x=%.1f)" % pecio.player_token.position.x)
		pecio.player_token.global_position = boat.global_position + Vector3(0.0, 0.2, 0.0)
		boat.call("board", pecio.player_token)
		boat.call("seat_party_immediately", [pecio.player_token])

	# 8. Fase 1 Full Manual Return R1 -> Same Retiro Pier Z1!
	var dep_ok: Dictionary = boat.call("request_return_to_retiro", false)
	check(bool(dep_ok.get("ok", false)) and await _wait_scene(tbl, "travel"), "F1: Regrouped party departs Pecio on manual R1 return")
	ctrl = tbl.active_map
	check(bool(ctrl.get("expedition_manual")) == true and is_equal_approx(float(ctrl.progress.outbound_km), 4.0) and not bool(ctrl.get("boat_auto_sail")), "F1: R1 return starts stopped at 4.0 km in manual mode")
	ctrl.apply_dm_command({"action": "set_speed", "value": 6.0})
	_row_manual_to_km(ctrl, -1.0, -1.0, 400, 0.20)
	check(await _wait_scene(tbl, "retiro", 90000) and tbl.last_arrival_spawn_id == "from_retreat_boat" and tbl.get_rowboat_location() == "retiro_pier", "F1: Manual R1 return arrives at exact Retiro pier Z1 with single boat restored at retiro_pier")

	# 9. Fase 5 Optional Fast Travel between discovered waypoints
	var unauth_ft: Dictionary = tbl.fast_travel_to_waypoint("camp_playa", false, false)
	check(not bool(unauth_ft.get("ok", true)), "F5: Unauthorized player fast travel blocked")
	var ft_playa: Dictionary = tbl.fast_travel_to_waypoint("camp_playa", true, false)
	check(bool(ft_playa.get("ok", false)) and await _wait_scene(tbl, "camp-playa") and tbl.get_rowboat_location() == "camp_playa", "F5: DM fast travel to discovered camp_playa works & relocates single boat cleanly")
	var ft_back: Dictionary = tbl.fast_travel_to_waypoint("retiro_pier", true, false)
	check(bool(ft_back.get("ok", false)) and await _wait_scene(tbl, "retiro") and tbl.get_rowboat_location() == "retiro_pier", "F5: DM fast travel back to discovered retiro_pier restores pier cleanly")

	print("==================================================")
	print("EXP01_ROUNDTRIP_CHECKS: %d PASSED, %d FAILED" % [checks - failures, failures])
	print("==================================================")
	quit(int(failures > 0))
