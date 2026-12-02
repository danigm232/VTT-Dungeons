extends SceneTree
## Travel System 2D V3 Bloque 2/4 — Full 1920x1080 Forward+ Gallery Capture.
## Produces exact 1:1 V2-comparable shots (qa_seg_*, qa_state_*, qa_dir_*, qa_tide_*, qa_enc_*, qa_ui_*, qa_pecio_*, qa_retiro_*)
## PLUS multiple interior shots per P1 segment and clean no-HUD showcases.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var qa_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b2/qa")
	DirAccess.make_dir_recursive_absolute(qa_dir)

	var pres: TravelPresentation = ctrl.get("presentation")
	var enc: TravelEncounter = ctrl.get("encounter_ctrl")
	var pers: TravelPersistence = ctrl.get("persistence")
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")

	var capture := func(fname: String, hide_ui: bool = false, show_dm: bool = false) -> void:
		if ui:
			ui.visible = not hide_ui
		if dm:
			dm.visible = show_dm
		for _f in range(14):
			ctrl._process(0.05)
			await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		root.get_texture().get_image().save_png(qa_dir.path_join(fname))
		print("V3_QA_SAVED=", fname)

	# 1. All 16 segments (EXACT V2 camera km, hour, weather, tide for 1:1 click-to-overlay V2->V3 comparison!)
	var seg_shots := [
		["qa_seg_P1_1.png", "P1", "outbound", 0.50, 9.5,  "clear",  "auto"],
		["qa_seg_P1_2.png", "P1", "outbound", 2.90, 11.0, "breeze", "auto"],
		["qa_seg_P1_3.png", "P1", "outbound", 6.00, 13.0, "clear",  "auto"],
		["qa_seg_P1_4.png", "P1", "outbound", 9.60, 17.8, "clear",  "auto"],
		["qa_seg_P2_1.png", "P2", "outbound", 0.70, 13.5, "clear",  "low"],
		["qa_seg_P2_2.png", "P2", "outbound", 2.90, 14.2, "breeze", "low"],
		["qa_seg_P2_3.png", "P2", "outbound", 6.00, 15.0, "clear",  "low"],
		["qa_seg_P2_4.png", "P2", "outbound", 9.80, 16.0, "mist",   "low"],
		["qa_seg_P3_1.png", "P3", "outbound", 0.45, 9.0,  "clear",  "low"],
		["qa_seg_P3_2.png", "P3", "outbound", 2.60, 11.5, "breeze", "low"],
		["qa_seg_P3_3.png", "P3", "outbound", 4.90, 14.5, "clear",  "low"],
		["qa_seg_P3_4.png", "P3", "outbound", 7.10, 18.8, "mist",   "low"],
		["qa_seg_R1_1.png", "R1", "outbound", 0.40, 15.5, "breeze", "auto"],
		["qa_seg_R1_2.png", "R1", "outbound", 1.50, 16.2, "mist",   "auto"],
		["qa_seg_R1_3.png", "R1", "outbound", 2.75, 16.8, "mist",   "auto"],
		["qa_seg_R1_4.png", "R1", "outbound", 3.68, 17.2, "mist",   "auto"],
	]
	for s in seg_shots:
		pers.set_rowboat_location("retiro_pier", "")
		pers.set_pecio_narrative_state("discovered_intact", 1)
		ctrl.call("setup_session", {
			"route_id": s[1], "direction": s[2], "resume_km": float(s[3]),
			"clock_seconds": int(float(s[4]) * 3600.0), "weather": s[5], "tide_override": s[6],
			"world_state": pers.to_dict(),
		})
		if pres: pres.skip_active()
		await capture.call(String(s[0]), false, false)

	# 2. Comparable state pairs (Dawn, Night+Storm, Return Climb on P1.4 stairs, High Tide P2.4)
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 6.0, "clock_seconds": int(6.2 * 3600.0), "weather": "clear"})
	if pres: pres.skip_active()
	await capture.call("qa_state_p1_dawn.png")

	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 6.0, "clock_seconds": int(22.5 * 3600.0), "weather": "storm"})
	if pres: pres.skip_active()
	await capture.call("qa_state_p1_night_storm.png")

	ctrl.call("setup_session", {"route_id": "P1", "direction": "return", "resume_km": 9.6, "clock_seconds": int(17.8 * 3600.0), "weather": "clear"})
	if pres: pres.skip_active()
	await capture.call("qa_dir_p1_return_stairs.png")

	ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "resume_km": 9.8, "clock_seconds": int(19.0 * 3600.0), "weather": "mist", "tide_override": "high"})
	if pres: pres.skip_active()
	await capture.call("qa_tide_p2_b1_high.png")

	# 3. Multiple interior shots & pure No-HUD scenic views across P1.1..P1.4
	var extra_shots := [
		["v3_nohud_P1_1.png",        "P1", "outbound", 0.50, 9.5,  "clear",  true],
		["v3_p1_1_exit_woods.png",   "P1", "outbound", 1.25, 10.2, "clear",  true],
		["v3_p1_2_deep_forest.png",  "P1", "outbound", 2.05, 11.2, "breeze", true],
		["v3_nohud_P1_2_camp.png",   "P1", "outbound", 2.95, 11.6, "breeze", true],
		["v3_nohud_P1_3_vista.png",  "P1", "outbound", 6.00, 13.0, "clear",  true],
		["v3_p1_3_arch_lantern.png", "P1", "outbound", 7.05, 16.5, "breeze", true],
		["v3_p1_4_stairs_upper.png", "P1", "outbound", 8.35, 17.2, "clear",  true],
		["v3_nohud_P1_4_b1.png",     "P1", "outbound", 9.65, 17.8, "clear",  true],
	]
	for es in extra_shots:
		ctrl.call("setup_session", {
			"route_id": es[1], "direction": es[2], "resume_km": float(es[3]),
			"clock_seconds": int(float(es[4]) * 3600.0), "weather": es[5], "tide_override": "auto",
		})
		if pres: pres.skip_active()
		await capture.call(String(es[0]), bool(es[6]), false)

	# 4. Official encounters with real grounded monster sprites
	ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "resume_km": 6.0, "clock_seconds": 14 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	enc.trigger_event(ctrl, "enc_hot_springs_stir")
	enc.resolve_action(ctrl, "spot_perception", 18)
	await capture.call("qa_enc_fume_drakes.png")
	enc.clear_active_encounter()

	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 3.0, "clock_seconds": 12 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	enc.trigger_event(ctrl, "enc_renegade_kobolds")
	await capture.call("qa_enc_kobolds.png")
	enc.clear_active_encounter()

	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 5.2, "clock_seconds": 15 * 3600, "weather": "breeze"})
	if pres: pres.skip_active()
	enc.trigger_event(ctrl, "enc_owlbear_skirmish")
	await capture.call("qa_enc_owlbear.png")
	enc.clear_active_encounter()

	# 5. Projector clean mode vs DM Panel, Pecio curse mist & Retiro night homecoming
	ctrl.call("setup_session", {"route_id": "R1", "direction": "outbound", "resume_km": 3.68, "clock_seconds": 17 * 3600, "weather": "mist"})
	if pres: pres.skip_active()
	ui.set_projector_clean_mode(true)
	await capture.call("qa_ui_projector_clean.png", false, false)
	ui.set_projector_clean_mode(false)
	await capture.call("qa_ui_dm_panel.png", false, true)

	pers.set_pecio_narrative_state("curse_broken_mist", 4)
	ctrl.call("setup_session", {"route_id": "R1", "direction": "return", "resume_km": 3.68, "clock_seconds": 17 * 3600, "weather": "mist", "world_state": pers.to_dict()})
	if pres: pres.skip_active()
	await capture.call("qa_pecio_curse_mist.png")

	ctrl.call("setup_session", {"route_id": "P3", "direction": "return", "resume_km": 0.45, "clock_seconds": 22 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	await capture.call("qa_retiro_night_homecoming.png")

	print("V3_B2_GALLERY_COMPLETE")
	quit(0)
