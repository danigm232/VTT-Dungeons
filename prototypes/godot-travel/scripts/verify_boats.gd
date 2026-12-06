extends SceneTree
## Fases 5-7 verification for TravelVehicle (retiro_rowboat_01 singleton),
## P3 (Retiro <-> Pleamar boat 7.5km/200min) & R1 (Retiro <-> Pecio boat 4.0km/100min + 8 narrative states).

var _fails: Array[String] = []
var _checks := 0
func _chk(c: bool, m: String) -> void:
	_checks += 1
	if not c:
		_fails.append(m)
		push_error("BOAT_FAIL: " + m)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v2/boats-check")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. P3 Outbound: 7.5 km / 200 min, Retiro harbor, Hot Springs coast, B1 iridescent sea cave
	ctrl.call("setup_session", {
		"route_id": "P3",
		"direction": "outbound",
		"clock_seconds": 10 * 3600,
		"weather": "breeze",
	})
	var pres = ctrl.get("presentation")
	var prog = ctrl.get("progress")
	var pers = ctrl.get("persistence")
	if pres: pres.call("skip_active")

	_chk(ctrl.get("route").id == "P3" and is_equal_approx(ctrl.get("route").total_km, 7.5), "P3 total_km = 7.5")
	_chk(is_equal_approx(ctrl.get("route").base_minutes, 200.0), "P3 base_minutes = 200")
	_chk(not ctrl.get("party_node").visible and ctrl.get("vehicle_node").visible, "Boat route hides walk TravelParty and activates TravelVehicle")
	_chk(pers.rowboat_state["location_id"] == "in_transit", "Singleton boat marks in_transit during P3")
	var vehicle := ctrl.get("vehicle_node") as TravelVehicle
	for entry in vehicle.seated_nodes:
		var frames: SpriteFrames = entry["sprite_frames"]
		for bearing in ["e", "w"]:
			var animation := "row_" + str(bearing)
			_chk(frames.has_animation(animation) and frames.get_frame_count(animation) == 8,
				"%s has a full clip in %s" % [entry["id"], bearing])
	var rower: AnimatedSprite2D
	for entry in vehicle.seated_nodes:
		if entry["is_rower"]:
			rower = entry["sprite"]
	vehicle.row_phase = PI
	vehicle.row_strength = 1.0
	vehicle.update_vessel(Vector2.ZERO, TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.0)
	_chk(rower != null and rower.animation == "row_w" and rower.frame == 4, "outbound rower faces the stern and follows the phase")
	for entry in vehicle.seated_nodes:
		if not entry["is_rower"]:
			_chk(entry["sprite"].animation == "seat_e", "passenger stays seated")
	vehicle.update_vessel(Vector2.ZERO, TravelTypes.Direction.RETURN, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.0)
	_chk(rower != null and rower.animation == "row_e" and rower.frame == 4, "return selects the opposite clip without resetting phase")
	vehicle.update_vessel(Vector2.ZERO, TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, false, 0.3)
	_chk(rower != null and rower.animation == "seat_w" and is_equal_approx(vehicle.row_phase, PI), "pause freezes the oars and returns the rower to the bench")

	prog.call("jump_to_outbound_km", 0.35)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("p3_s1_retiro_pier_boat.png"))

	prog.call("jump_to_outbound_km", 7.1)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("p3_s4_pleamar_b1_sea.png"))

	# P3 Return at night (lantern return)
	ctrl.call("setup_session", {
		"route_id": "P3",
		"direction": "return",
		"resume_km": 0.45,
		"clock_seconds": 22 * 3600,
		"weather": "clear",
	})
	if pres: pres.call("skip_active")
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("p3_return_night_lanterns.png"))

	# 2. R1 Outbound: 4.0 km / 100 min -> Dragon Bones -> Compass Rose intact (no harpy on arrival!)
	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"clock_seconds": 15 * 3600,
		"weather": "mist",
		"world_state": pers.to_dict(),
	})
	if pres: pres.call("skip_active")
	_chk(ctrl.get("route").id == "R1" and is_equal_approx(ctrl.get("route").total_km, 4.0) and is_equal_approx(ctrl.get("route").base_minutes, 100.0), "R1 = 4.0km / 100min")
	_chk(pers.pecio_state["harpy_state"] == "absent", "No forced harpy battle on first arrival at Pecio")

	prog.call("jump_to_outbound_km", 2.75)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("r1_s3_dragon_bones.png"))

	prog.call("jump_to_outbound_km", 3.68)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("r1_s4_compass_rose_intact.png"))

	# 3. Verify all 8 Pecio narrative states incl. curse_broken_mist & vanished_forever
	for st_id in TravelTypes.PECIO_NARRATIVE_STATES:
		pers.set_pecio_narrative_state(st_id, 4)
		_chk(pers.pecio_state["narrative_state"] == st_id, "Pecio state supports %s" % st_id)
	pers.set_pecio_narrative_state("curse_broken_mist", 4)
	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "return",
		"resume_km": 3.68,
		"clock_seconds": 17 * 3600,
		"weather": "mist",
		"world_state": pers.to_dict(),
	})
	if pres: pres.call("skip_active")
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("r1_s4_curse_mist_return.png"))

	pers.set_pecio_narrative_state("vanished_forever", 5)
	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"resume_km": 3.68,
		"clock_seconds": 11 * 3600,
		"world_state": pers.to_dict(),
	})
	var wreck_missing = ctrl.get("environment").find_child("CompassRoseWreckSprite", true, false)
	_chk(wreck_missing == null and bool(pers.pecio_state["brastos_tomb_hook_unlocked"]), "Curse vanished forever removes wreck visual & keeps Brastos tomb hook")

	if _fails.is_empty():
		print("FASE5_7_BOATS_PASS checks=%d/%d" % [_checks, _checks])
		quit(0)
	else:
		printerr("FASE5_7_BOATS_FAIL count=%d" % _fails.size())
		quit(1)
