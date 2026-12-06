extends SceneTree
## GPU Forward+ 1080p Performance & Cold-Load Benchmark for Travel System 2D V3.1.
## Runs the exact same 5 Bloque 4 benchmark scenarios for apples-to-apples comparison
## PLUS a 6th V3.1 stress case (5-participant party + strong wind shader + General DM UI + adaptive camera).

func _initialize() -> void:
	_run.call_deferred()

func _count_3d(n: Node) -> int:
	var c := 1 if n is Node3D else 0
	for ch in n.get_children():
		c += _count_3d(ch)
	return c

func _measure_case(ctrl: Node, label: String, cfg: Dictionary, frames: int = 90) -> Dictionary:
	var t_setup0 := Time.get_ticks_usec()
	ctrl.call("setup_session", cfg)
	var pres = ctrl.get("presentation")
	if pres:
		pres.skip_active()
	for _w in range(12):
		await process_frame
	var setup_ms := float(Time.get_ticks_usec() - t_setup0) / 1000.0

	var frame_times: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for _i in range(frames):
		await process_frame
		var now_us := Time.get_ticks_usec()
		frame_times.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us

	frame_times.sort()
	var sum_ms := 0.0
	for ft in frame_times:
		sum_ms += ft
	var avg_ms := sum_ms / maxf(1.0, float(frame_times.size()))
	var p95_ms := frame_times[mini(frame_times.size() - 1, int(float(frame_times.size()) * 0.95))]
	var fps := 1000.0 / maxf(0.01, avg_ms)
	return {
		"label": label,
		"setup_ms": snappedf(setup_ms, 0.1),
		"avg_fps": snappedf(fps, 0.1),
		"avg_ms": snappedf(avg_ms, 0.01),
		"p95_ms": snappedf(p95_ms, 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"ram_mb": snappedf(float(OS.get_static_memory_usage()) / (1024.0 * 1024.0), 0.1),
		"vram_mb": snappedf(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.1),
		"nodes_3d": _count_3d(ctrl),
	}

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1920, 1080)

	var t0 := Time.get_ticks_usec()
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var t_load_ms := float(Time.get_ticks_usec() - t0) / 1000.0

	var t1 := Time.get_ticks_usec()
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	var t_inst_ms := float(Time.get_ticks_usec() - t1) / 1000.0

	var t2 := Time.get_ticks_usec()
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 0.35, "clock_seconds": 13 * 3600, "weather": "clear"})
	await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var t_first_frame_ms := float(Time.get_ticks_usec() - t2) / 1000.0
	var cold_total_ms := float(Time.get_ticks_usec() - t0) / 1000.0

	var ui = ctrl.get("ui_node")
	if ui:
		ui.call("set_projector_clean_mode", true)

	var cases: Array[Dictionary] = []
	cases.append(await _measure_case(ctrl, "Retiro Terrestrial Day (P1.1)", {"route_id": "P1", "direction": "outbound", "resume_km": 0.35, "clock_seconds": 13 * 3600, "weather": "clear"}))
	cases.append(await _measure_case(ctrl, "Retiro Maritime Night + Emissive (P3.1)", {"route_id": "P3", "direction": "outbound", "resume_km": 0.25, "clock_seconds": 22 * 3600 + 1800, "weather": "clear"}))
	cases.append(await _measure_case(ctrl, "Pecio + Clyssavar Bones Clear (R1.4)", {"route_id": "R1", "direction": "outbound", "resume_km": 3.55, "clock_seconds": 13 * 3600, "weather": "clear"}))
	cases.append(await _measure_case(ctrl, "Pleamar B1 + Tidal Walkway High Tide Storm (P2.4)", {"route_id": "P2", "direction": "outbound", "resume_km": 9.55, "clock_seconds": 22 * 3600, "weather": "storm", "tide_override": "high"}))
	cases.append(await _measure_case(ctrl, "Aguas Termales Shared Lagoon (P2.3)", {"route_id": "P2", "direction": "outbound", "resume_km": 6.15, "clock_seconds": 16 * 3600, "weather": "breeze"}))

	# 6th V3.1 stress case: 5-participant party + strong wind + General DM panel open
	ctrl.call("apply_dm_command", {"action": "dm_add_participant", "participant": {"id": "npc_blepp", "name": "Blepp", "role": "Kobold guía", "control_kind": "ally_npc", "sprite_id": "sw-kobold"}})
	ctrl.call("apply_dm_command", {"action": "dm_add_participant", "participant": {"id": "comp_scout", "name": "Explorador", "role": "Compañero", "control_kind": "companion", "sprite_id": "rogue"}})
	ctrl.call("apply_dm_command", {"action": "dm_set_wind", "value": "strong"})
	if ui:
		ui.call("set_projector_clean_mode", false)
		ui.call("set_player_controls_visible", true)
	var dm = ctrl.get("dm_panel")
	if dm:
		dm.visible = true
	cases.append(await _measure_case(ctrl, "V3.1 Stress: 5-Party + Wind Strong + General DM UI (P1.2)", {"route_id": "P1", "direction": "outbound", "resume_km": 2.46, "clock_seconds": 13 * 3600, "weather": "breeze"}))

	var out := {
		"resolution": "1920x1080",
		"renderer": "Forward+ Vulkan",
		"gpu": RenderingServer.get_video_adapter_name(),
		"cold_load": {
			"load_scene_ms": snappedf(t_load_ms, 0.1),
			"instantiate_ms": snappedf(t_inst_ms, 0.1),
			"first_frame_ms": snappedf(t_first_frame_ms, 0.1),
			"total_cold_ms": snappedf(cold_total_ms, 0.1),
		},
		"cases": cases,
	}
	var out_path := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-1/gpu_benchmark_v3_1.json")
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("GPU_BENCHMARK_V3_1_JSON=", JSON.stringify(out))
	quit(0)
