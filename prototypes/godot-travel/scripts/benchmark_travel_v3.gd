extends SceneTree
## Fase 4 — Reliable Multi-Route Forward+ (1920x1080) Performance Benchmark.
## Separates cold scene load from warm route switches, measures 8 realistic
## travel scenarios over 120 frames each (CPU/GPU/RAM/VRAM/DrawCalls/p95/p99),
## and exports structured JSON to output/travel-2d-v3-b1/benchmark_1080p.json.

func _initialize() -> void:
	_run.call_deferred()

func _sample_frames(ctrl: TravelController, warm_frames: int = 12, measure_frames: int = 120) -> Dictionary:
	for _w in range(warm_frames):
		ctrl._process(0.016)
		await process_frame

	var dt_samples: Array[float] = []
	var draw_calls_max := 0
	var objs_max := 0
	var vram_max := 0.0
	var ram_max := 0.0
	var t_prev := Time.get_ticks_usec()
	var t_begin := t_prev

	for _f in range(measure_frames):
		ctrl._process(0.0167)
		await process_frame
		var t_now := Time.get_ticks_usec()
		var ft_ms := float(t_now - t_prev) / 1000.0
		t_prev = t_now
		dt_samples.append(ft_ms)
		draw_calls_max = maxi(draw_calls_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objs_max = maxi(objs_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		vram_max = maxf(vram_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0))
		ram_max = maxf(ram_max, Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0))

	var total_sec := maxf(0.001, float(t_prev - t_begin) / 1000000.0)
	dt_samples.sort()
	var n := dt_samples.size()
	var sum_ft := 0.0
	for v in dt_samples:
		sum_ft += v
	var avg_ft := sum_ft / float(maxi(1, n))
	var p95_ft := dt_samples[mini(n - 1, int(floor(float(n) * 0.95)))]
	var p99_ft := dt_samples[mini(n - 1, int(floor(float(n) * 0.99)))]
	var max_ft := dt_samples[n - 1]
	var min_ft := dt_samples[0]

	return {
		"samples": n,
		"duration_sec": snappedf(total_sec, 0.001),
		"fps_avg": snappedf(float(n) / total_sec, 0.2),
		"fps_1pct_low": snappedf(1000.0 / maxf(0.1, p99_ft), 0.2),
		"fps_min": snappedf(1000.0 / maxf(0.1, max_ft), 0.2),
		"frametime_avg_ms": snappedf(avg_ft, 0.02),
		"frametime_min_ms": snappedf(min_ft, 0.02),
		"frametime_p95_ms": snappedf(p95_ft, 0.02),
		"frametime_p99_ms": snappedf(p99_ft, 0.02),
		"frametime_max_ms": snappedf(max_ft, 0.02),
		"draw_calls_max": draw_calls_max,
		"objects_max": objs_max,
		"vram_mb_peak": snappedf(vram_max, 0.2),
		"static_ram_mb_peak": snappedf(ram_max, 0.2),
	}

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)

	# 1. Cold scene load measurement (ResourceLoader + instantiate + first setup_session + first 1st rendered frame)
	var t_cold_0 := Time.get_ticks_usec()
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var t_load_only := float(Time.get_ticks_usec() - t_cold_0) / 1000.0
	var ctrl := packed.instantiate() as TravelController
	root.add_child(ctrl)
	current_scene = ctrl
	var t_inst_ready := float(Time.get_ticks_usec() - t_cold_0) / 1000.0
	await process_frame
	var t_first_frame := float(Time.get_ticks_usec() - t_cold_0) / 1000.0
	for _i in range(4):
		await process_frame
	var t_cold_settled := float(Time.get_ticks_usec() - t_cold_0) / 1000.0

	var pres: TravelPresentation = ctrl.presentation
	var enc: TravelEncounter = ctrl.encounter_ctrl
	var dm: TravelDMController = ctrl.dm_panel
	var ui: TravelUI = ctrl.ui_node

	# 2. Warm route switches (average across all 4 Delivery 1 routes)
	var warm_switches := {}
	for rid in ["P2", "P3", "R1", "P1"]:
		var sw0 := Time.get_ticks_usec()
		ctrl.setup_session({"route_id": rid, "direction": "outbound", "clock_seconds": 14 * 3600, "weather": "clear"})
		if pres: pres.skip_active()
		await process_frame
		warm_switches[rid] = snappedf(float(Time.get_ticks_usec() - sw0) / 1000.0, 0.02)

	var scenarios := {}

	# S1: P1 Normal Day
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 3.0, "clock_seconds": 12 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	if ui: ui.visible = true
	if dm: dm.visible = false
	scenarios["S1_P1_normal_day"] = await _sample_frames(ctrl)

	# S2: P2 Rising Tide + Mist
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "resume_km": 9.8, "clock_seconds": int(17.5 * 3600), "weather": "mist", "tide_override": "rising"})
	if pres: pres.skip_active()
	scenarios["S2_P2_tide_rising_mist"] = await _sample_frames(ctrl)

	# S3: P3 Boat Calm Sea
	ctrl.setup_session({"route_id": "P3", "direction": "outbound", "resume_km": 2.6, "clock_seconds": 11 * 3600, "weather": "breeze", "tide_override": "low", "world_state": {"rowboat_state": {"location_id": "in_transit", "route_id": "P3"}}})
	if pres: pres.skip_active()
	scenarios["S3_P3_boat_calm"] = await _sample_frames(ctrl)

	# S4: R1 Storm + Compass Rose + Rain/Flash
	ctrl.setup_session({"route_id": "R1", "direction": "outbound", "resume_km": 3.68, "clock_seconds": int(21.5 * 3600), "weather": "storm", "world_state": {"rowboat_state": {"location_id": "in_transit", "route_id": "R1"}, "pecio_state": {"narrative_state": "discovered_intact"}}})
	if pres: pres.skip_active()
	scenarios["S4_R1_storm_night"] = await _sample_frames(ctrl)

	# S5: Active Encounter + 3 Creatures + HUD
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "resume_km": 6.0, "clock_seconds": 14 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	enc.trigger_event(ctrl, "enc_hot_springs_stir")
	enc.resolve_action(ctrl, "spot_perception", 18, "cleric")
	scenarios["S5_encounter_hot_springs_hud"] = await _sample_frames(ctrl)
	enc.clear_active_encounter()
	ctrl.progress.paused = false

	# S6: Segment boundary crossing & cinematic trigger
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 4.45, "clock_seconds": 13 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	ctrl.advance_simulation_minutes(3.0, false, false) # Crosses P1.2 -> P1.3!
	scenarios["S6_segment_transition_cinematic"] = await _sample_frames(ctrl)
	if pres: pres.skip_active()

	# S7: DM Panel visible & live updates
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 5.5, "clock_seconds": 13 * 3600, "weather": "clear"})
	if pres: pres.skip_active()
	if dm: dm.visible = true
	scenarios["S7_dm_panel_open"] = await _sample_frames(ctrl)
	if dm: dm.visible = false

	# S8: Secondary Projector SubViewport mirroring world_2d (matching StormwreckTable projector workload)
	var proj_vp := SubViewport.new()
	proj_vp.size = Vector2i(1920, 1080)
	proj_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	proj_vp.world_2d = root.find_world_2d()
	var proj_cam := Camera2D.new()
	proj_cam.position = ctrl.main_camera.global_position
	proj_cam.zoom = ctrl.main_camera.zoom
	proj_vp.add_child(proj_cam)
	root.add_child(proj_vp)
	proj_cam.make_current()
	scenarios["S8_dual_projector_viewport"] = await _sample_frames(ctrl)
	proj_vp.queue_free()

	var report := {
		"timestamp_iso": Time.get_datetime_string_from_system(true),
		"resolution": "%dx%d" % [root.size.x, root.size.y],
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus")),
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"cpu_name": OS.get_processor_name(),
		"cpu_threads": OS.get_processor_count(),
		"vsync_mode": int(DisplayServer.window_get_vsync_mode()),
		"engine_max_fps": Engine.max_fps,
		"cold_load_breakdown_ms": {
			"packed_load_ms": snappedf(t_load_only, 0.02),
			"instantiate_ready_ms": snappedf(t_inst_ready, 0.02),
			"first_frame_rendered_ms": snappedf(t_first_frame, 0.02),
			"cold_settled_4_frames_ms": snappedf(t_cold_settled, 0.02),
		},
		"warm_route_switch_ms": warm_switches,
		"scenarios": scenarios,
	}

	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b1")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f := FileAccess.open(out_dir.path_join("benchmark_1080p.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()

	print("BENCHMARK_V3_JSON=", JSON.stringify(report))
	quit(0)
