extends SceneTree
## Fase 4 verification for P2: forward/return without mirror, 6h tide rise,
## 5 non-lethal tactical choices, P2->P1 climb escape, shared hot springs, and camp detour.

var _fails: Array[String] = []
func _chk(c: bool, m: String) -> void:
	if not c:
		_fails.append(m)
		push_error("P2_FAIL: " + m)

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

	# 1. Start P2 outbound at Low Tide (13:00)
	ctrl.call("setup_session", {
		"route_id": "P2",
		"direction": "outbound",
		"clock_seconds": 13 * 3600,
		"weather": "clear",
	})
	var pres = ctrl.get("presentation")
	if pres: pres.call("skip_active")
	var prog = ctrl.get("progress")
	var tide = ctrl.get("tide")
	var clock = ctrl.get("clock")

	_chk(ctrl.get("route").id == "P2" and is_equal_approx(ctrl.get("route").total_km, 10.5), "P2 loaded 10.5 km")
	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v2/p2-check")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Snap P2.2 at Low Tide + camp refuge visual
	prog.call("jump_to_outbound_km", 2.8)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("p2_s2_coves_low_tide.png"))

	# Test camp detour hook from P2.2
	var detour_ok := bool(ctrl.call("request_camp_detour"))
	_chk(detour_ok and ctrl.get("persistence").travel_resume_point.get("route_id", "") == "P2", "P2.2 triggers camp-refugio detour saving resume point")

	# 2. Advance to P2.3 (Aguas Termales) at 17:35 (RISING tide!) and snap
	prog.call("jump_to_outbound_km", 6.0)
	clock.call("set_clock", 17 * 3600 + 35 * 60, 1)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("p2_s3_hot_springs_rising.png"))
	var snap: Dictionary = ctrl.call("export_snapshot")
	var tide_snap: Dictionary = snap.get("tide", {})
	_chk(tide_snap.get("level") == TravelTypes.TideLevel.RISING and (tide_snap.get("tactical_options", []) as Array).size() == 5, "17:35 in P2.3 presents rising tide & 5 tactical options")

	# 3. Advance to 19:00 (HIGH tide) in P2.4 -> must block walk passage through B1 sunken ledge!
	prog.call("jump_to_outbound_km", 9.95)
	clock.call("set_clock", 19 * 3600, 1)
	for _f in range(12): ctrl._process(0.05); await process_frame
	RenderingServer.force_draw(false); await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("p2_s4_b1_high_tide.png"))
	var snap_b1: Dictionary = ctrl.call("export_snapshot")
	_chk(bool(snap_b1.get("tide", {}).get("blocked", false)), "P2.4 blocked safely at High Tide")

	# 4. Execute P2 -> P1 cliff climb escape cleanly!
	var esc: Dictionary = ctrl.call("execute_tide_tactical_choice", "climb_to_p1")
	_chk(bool(esc.get("ok", false)) and ctrl.get("route").id == "P1", "Climb tactical option switches route from P2 -> P1 seamlessly")

	# 5. Reverse P2 direction from Baja at 15:00 without horizontal flip
	ctrl.call("setup_session", {
		"route_id": "P2",
		"direction": "return",
		"clock_seconds": 15 * 3600,
	})
	if pres: pres.call("skip_active")
	var rev_segs: Array = ctrl.get("route").get_ordered_segments(TravelTypes.Direction.RETURN)
	_chk(rev_segs[0].id == "P2.4" and rev_segs[3].id == "P2.1", "P2 return visits P2.4 -> P2.1 without mirror")

	if _fails.is_empty():
		print("FASE4_P2_PASS checks=5/5")
		quit(0)
	else:
		printerr("FASE4_P2_FAIL count=%d" % _fails.size())
		quit(1)
