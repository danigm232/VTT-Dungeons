extends SceneTree
## Fase 10 Forward+ (1920x1080) Visual QA Capture & GPU Performance Benchmark.
## Captures all 16 reference segments, time/weather/tide/direction pairs, official encounters,
## Player HUD vs DM Panel, Pecio narrative states, and records real FPS/frametime/drawcalls/RAM.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var t_start_ms := Time.get_ticks_msec()
	root.size = Vector2i(1920, 1080)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame
	var load_time_ms := Time.get_ticks_msec() - t_start_ms

	var qa_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v2/qa")
	DirAccess.make_dir_recursive_absolute(qa_dir)

	var pres: TravelPresentation = ctrl.get("presentation")
	var prog: TravelProgress = ctrl.get("progress")
	var enc: TravelEncounter = ctrl.get("encounter_ctrl")
	var pers: TravelPersistence = ctrl.get("persistence")
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")

	# Helper to settle & save PNG cleanly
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
		print("QA_SAVED=", fname)

	# 1. Capture all 16 segments (clean HUD on top!)
	var seg_shots := [
		["qa_seg_P1_1.png", "P1", "outbound", 0.5, 9.5, "clear", "auto"],
		["qa_seg_P1_2.png", "P1", "outbound", 2.9, 11.0, "breeze", "auto"],
		["qa_seg_P1_3.png", "P1", "outbound", 6.0, 13.0, "clear", "auto"],
		["qa_seg_P1_4.png", "P1", "outbound", 9.6, 17.8, "clear", "auto"],
		["qa_seg_P2_1.png", "P2", "outbound", 0.7, 13.5, "clear", "low"],
		["qa_seg_P2_2.png", "P2", "outbound", 2.9, 14.2, "breeze", "low"],
		["qa_seg_P2_3.png", "P2", "outbound", 6.0, 15.0, "clear", "low"],
		["qa_seg_P2_4.png", "P2", "outbound", 9.8, 16.0, "mist", "low"],
		["qa_seg_P3_1.png", "P3", "outbound", 0.45, 9.0, "clear", "low"],
		["qa_seg_P3_2.png", "P3", "outbound", 2.6, 11.5, "breeze", "low"],
		["qa_seg_P3_3.png", "P3", "outbound", 4.9, 14.5, "clear", "low"],
		["qa_seg_P3_4.png", "P3", "outbound", 7.1, 18.8, "mist", "low"],
		["qa_seg_R1_1.png", "R1", "outbound", 0.4, 15.5, "breeze", "auto"],
		["qa_seg_R1_2.png", "R1", "outbound", 1.5, 16.2, "mist", "auto"],
		["qa_seg_R1_3.png", "R1", "outbound", 2.75, 16.8, "mist", "auto"],
		["qa_seg_R1_4.png", "R1", "outbound", 3.68, 17.2, "mist", "auto"],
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
		await capture.call(s[0], false, false)

	# 2. Comparable state pairs (Dawn/Day/Sunset/Night, Storm, Tide High, Return Direction, HUD Player vs DM)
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

	# 3. Official encounters with real monster sprites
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

	# 4. Player HUD vs DM Panel comparison (exact same scene!)
	ctrl.call("setup_session", {"route_id": "R1", "direction": "outbound", "resume_km": 3.68, "clock_seconds": 17 * 3600, "weather": "mist"})
	if pres: pres.skip_active()
	ui.set_projector_clean_mode(true)
	await capture.call("qa_ui_projector_clean.png", false, false)
	ui.set_projector_clean_mode(false)
	await capture.call("qa_ui_dm_panel.png", false, true)

	# 5. Pecio curse mist & Retiro night homecoming
	pers.set_pecio_narrative_state("curse_broken_mist", 4)
	ctrl.call("setup_session", {"route_id": "R1", "direction": "return", "resume_km": 3.68, "clock_seconds": 17 * 3600, "weather": "mist", "world_state": pers.to_dict()})
	if pres: pres.skip_active()
	await capture.call("qa_pecio_curse_mist.png")

	ctrl.call("setup_session", {"route_id": "P3", "direction": "return", "resume_km": 0.45, "clock_seconds": 22 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	await capture.call("qa_retiro_night_homecoming.png")

	# 6. Real Forward+ GPU Frame-Time Benchmark (120 live frames scrolling across P1 & P3)
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 1.0, "clock_seconds": 13 * 3600, "weather": "rain"})
	if pres: pres.skip_active()
	prog.paused = false
	prog.playback_speed = 4.0
	var frame_times_ms: Array[float] = []
	var draw_calls_samples: Array[float] = []
	for _i in range(120):
		var t0 := Time.get_ticks_usec()
		await process_frame
		var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if _i >= 10:
			frame_times_ms.append(elapsed_ms)
			draw_calls_samples.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

	var sorted_ft := frame_times_ms.duplicate()
	sorted_ft.sort()
	var sum_ft := 0.0
	for v in frame_times_ms: sum_ft += v
	var avg_ft := sum_ft / maxf(1.0, float(frame_times_ms.size()))
	var p99_idx: int = mini(sorted_ft.size() - 1, int(float(sorted_ft.size()) * 0.99))
	var p99_ft: float = float(sorted_ft[p99_idx]) if not sorted_ft.is_empty() else avg_ft
	var dc_sum := 0.0
	for d in draw_calls_samples: dc_sum += d
	var avg_dc := dc_sum / maxf(1.0, float(draw_calls_samples.size()))
	var ram_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)

	var metrics := {
		"resolution": "1920x1080",
		"renderer": "Forward+",
		"gpu": RenderingServer.get_video_adapter_name(),
		"load_time_ms": load_time_ms,
		"frames_measured": frame_times_ms.size(),
		"frame_time_avg_ms": snappedf(avg_ft, 0.01),
		"frame_time_p99_ms": snappedf(p99_ft, 0.01),
		"fps_avg": snappedf(1000.0 / maxf(0.1, avg_ft), 0.1),
		"fps_p1": snappedf(1000.0 / maxf(0.1, p99_ft), 0.1),
		"draw_calls_avg": snappedf(avg_dc, 0.1),
		"ram_static_mb": snappedf(ram_mb, 0.2),
		"captured_images": seg_shots.size() + 11,
	}
	var mf := FileAccess.open(qa_dir.path_join("metrics.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify(metrics, "\t"))
	mf.close()
	print("QA_METRICS=", JSON.stringify(metrics))
	quit(0)
