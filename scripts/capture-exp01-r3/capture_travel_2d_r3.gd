extends SceneTree
## EXP01-R3 FASE 13.2 (2D), 13.3 (Nav Sequences), 13.4 (Pecio 2D + Return), 13.5 (Motion Frames)
## + Real D3D12 1280x720 FPS Benchmark (Normal + Projector-Clean) for Travel 2D R1!

func _arg(prefix: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _initialize() -> void:
	call_deferred("_run")

func _set_state(ctrl: Node, km: float, dir_str: String, hour_f: float, weather_s: String, dest_id: String, heading_deg: float, depth_ratio: float, rowing: bool = false) -> void:
	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": dir_str,
		"resume_km": km,
		"clock_seconds": int(hour_f * 3600.0),
		"weather": weather_s,
		"role": "player",
		"projector_ready": true,
		"expedition_manual": true,
		"maritime_pose": {
			"dest_id": dest_id,
			"heading_deg": heading_deg,
			"depth_ratio": depth_ratio,
		},
	})
	# Keep HUD clean and readable (hide DM panel on player/projector shots)
	var dm = ctrl.get("dm_panel")
	if dm != null:
		dm.visible = false
	for _i in range(6):
		await process_frame
	if rowing:
		var veh = ctrl.get("vehicle_node")
		var nav = ctrl.get("maritime_nav")
		var env = ctrl.get("environment")
		if veh != null and nav != null:
			var anchor: Vector2 = ctrl.call("_current_world_anchor")
			var bproj: Dictionary = nav.compute_boat_projection(anchor.x, 0.25)
			if env != null and env.has_method("update_maritime_25d_projections"):
				env.call("update_maritime_25d_projections", nav, anchor.x)
			veh.call("update_vessel", anchor, 1 if dir_str == "outbound" else -1, ctrl.get("weather"), ctrl.get("clock"), ctrl.get("tide"), true, 0.08, {}, 0.0, bproj)
			await process_frame

func _snap(path: String) -> void:
	for _i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(path)
		print("CAPTURED_TRAVEL_2D=", path)

func _bench_mode(ctrl: Node, label: String, hide_hud: bool) -> Dictionary:
	var ui = ctrl.get("ui_node")
	if ui != null and ui.has_method("set_hud_visible"):
		ui.call("set_hud_visible", not hide_hud)
	await _set_state(ctrl, 1.88, "outbound", 13.0, "clear", "camp_playa", 45.0, 0.25, true)
	for _w in range(24):
		await process_frame
	var times_ms: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for fidx in range(120):
		var t_km := lerpf(0.25, 3.74, float(fidx) / 119.0)
		ctrl.get("progress").call("jump_to_outbound_km", t_km)
		await process_frame
		var now_us := Time.get_ticks_usec()
		times_ms.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
	var total_ms := 0.0
	for ms in times_ms:
		total_ms += ms
	times_ms.sort()
	var avg_ms := total_ms / maxf(1.0, float(times_ms.size()))
	var p95_ms := times_ms[mini(times_ms.size() - 1, int(floor(float(times_ms.size()) * 0.95)))]
	return {
		"mode": label,
		"resolution": "1280x720",
		"driver": "d3d12_forward_plus",
		"frames": times_ms.size(),
		"avg_fps": snappedf(1000.0 / maxf(0.1, avg_ms), 0.1),
		"avg_ms": snappedf(avg_ms, 2),
		"p95_ms": snappedf(p95_ms, 2),
	}

func _run() -> void:
	var out_dir := _arg("--out-dir=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/captures")
	var motion_dir := _arg("--motion-dir=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/motion_seq")
	var bench_path := _arg("--bench-out=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/bench_travel_2d.json")
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(motion_dir)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(6):
		await process_frame

	# ------------------------------------------------------------------
	# 1. FASE 13.2: Retiro 2D (Dia, Atardecer, Noche)
	# ------------------------------------------------------------------
	await _set_state(ctrl, 0.22, "outbound", 13.0, "clear", "retiro_pier", 0.0, 0.0, false)
	await _snap(out_dir.path_join("retiro_11_2d_dia.png"))

	await _set_state(ctrl, 0.22, "outbound", 18.2, "clear", "retiro_pier", 0.0, 0.0, false)
	await _snap(out_dir.path_join("retiro_12_2d_atardecer.png"))

	await _set_state(ctrl, 0.22, "outbound", 22.5, "clear", "retiro_pier", 0.0, 0.0, false)
	await _snap(out_dir.path_join("retiro_13_2d_noche.png"))

	# ------------------------------------------------------------------
	# 2. FASE 13.3: Secuencia Campamento Playa (8 etapas 2D)
	# ------------------------------------------------------------------
	var playa_steps := [
		["playa_seq_01_lateral.png",      1.18, "",           0.0,  0.0],
		["playa_seq_02_avistamiento.png", 1.54, "camp_playa", 0.0,  0.0],
		["playa_seq_03_giro_22.png",      1.88, "camp_playa", 22.5, 0.0],
		["playa_seq_04_giro_45.png",      1.88, "camp_playa", 45.0, 0.0],
		["playa_seq_05_giro_67.png",      1.88, "camp_playa", 67.5, 0.0],
		["playa_seq_06_giro_90.png",      1.88, "camp_playa", 90.0, 0.06],
		["playa_seq_07_aproximacion.png", 1.88, "camp_playa", 90.0, 0.54],
		["playa_seq_08_amarre.png",       1.88, "camp_playa", 90.0, 0.94],
	]
	for st in playa_steps:
		await _set_state(ctrl, float(st[1]), "outbound", 13.0, "clear", String(st[2]), float(st[3]), float(st[4]), true)
		await _snap(out_dir.path_join(String(st[0])))

	# Also capture Campamento Playa in marine fog (direct before/after comparison against user's foggy annotated shot!)
	await _set_state(ctrl, 1.88, "outbound", 12.2, "fog", "camp_playa", 0.0, 0.0, true)
	await _snap(out_dir.path_join("playa_2d_niebla_comparativa.png"))

	# ------------------------------------------------------------------
	# 3. FASE 13.3 + 13.4: Secuencia Pecio + Escala Monumental + Regreso
	# ------------------------------------------------------------------
	var pecio_steps := [
		["pecio_seq_01_lateral.png",      2.62, "",            0.0,  0.0,  ""],
		["pecio_seq_02_avistamiento.png", 3.16, "pecio_south", 0.0,  0.0,  "pecio_02_2d_lejos.png"],
		["pecio_seq_03_giro_22.png",      3.74, "pecio_south", 22.5, 0.0,  ""],
		["pecio_seq_04_giro_45.png",      3.74, "pecio_south", 45.0, 0.0,  ""],
		["pecio_seq_05_giro_67.png",      3.74, "pecio_south", 67.5, 0.0,  ""],
		["pecio_seq_06_giro_90.png",      3.74, "pecio_south", 90.0, 0.06, ""],
		["pecio_seq_07_aproximacion.png", 3.74, "pecio_south", 90.0, 0.54, "pecio_03_2d_aproximacion.png"],
		["pecio_seq_08_amarre.png",       3.74, "pecio_south", 90.0, 0.96, "pecio_04_2d_proximo_barca.png"],
	]
	for st in pecio_steps:
		await _set_state(ctrl, float(st[1]), "outbound", 13.5, "clear", String(st[2]), float(st[3]), float(st[4]), true)
		await _snap(out_dir.path_join(String(st[0])))
		if not String(st[5]).is_empty():
			await _snap(out_dir.path_join(String(st[5])))

	# Return sailing (westward toward Retiro, opaque continuous coastline, zero cutoffs)
	await _set_state(ctrl, 2.25, "return", 15.0, "clear", "", 0.0, 0.0, true)
	await _snap(out_dir.path_join("pecio_09_regreso.png"))

	# ------------------------------------------------------------------
	# 4. FASE 13.3: Secuencia Regreso y Atraque en Retiro (8 etapas 2D)
	# ------------------------------------------------------------------
	var retiro_steps := [
		["retiro_seq_01_lateral.png",      1.05, "",            0.0,  0.0],
		["retiro_seq_02_avistamiento.png", 0.68, "retiro_pier", 0.0,  0.0],
		["retiro_seq_03_giro_22.png",      0.22, "retiro_pier", 22.5, 0.0],
		["retiro_seq_04_giro_45.png",      0.22, "retiro_pier", 45.0, 0.0],
		["retiro_seq_05_giro_67.png",      0.22, "retiro_pier", 67.5, 0.0],
		["retiro_seq_06_giro_90.png",      0.22, "retiro_pier", 90.0, 0.08],
		["retiro_seq_07_aproximacion.png", 0.22, "retiro_pier", 90.0, 0.54],
		["retiro_seq_08_amarre.png",       0.22, "retiro_pier", 90.0, 0.94],
	]
	for st in retiro_steps:
		await _set_state(ctrl, float(st[1]), "return", 16.0, "clear", String(st[2]), float(st[3]), float(st[4]), true)
		await _snap(out_dir.path_join(String(st[0])))

	# ------------------------------------------------------------------
	# 5. FASE 13.5: Secuencia Animada de Movimiento (16 frames continuos)
	# ------------------------------------------------------------------
	var motion_frames := [
		[0.35, "outbound", "",            0.0,  0.0],
		[0.95, "outbound", "",            0.0,  0.0],
		[1.55, "outbound", "camp_playa",  0.0,  0.0],
		[1.88, "outbound", "camp_playa",  0.0,  0.0],
		[2.35, "outbound", "",            0.0,  0.0],
		[2.85, "outbound", "",            0.0,  0.0],
		[3.35, "outbound", "pecio_south", 0.0,  0.0],
		[3.74, "outbound", "pecio_south", 0.0,  0.0],
		[3.74, "outbound", "pecio_south", 22.5, 0.0],
		[3.74, "outbound", "pecio_south", 45.0, 0.0],
		[3.74, "outbound", "pecio_south", 67.5, 0.0],
		[3.74, "outbound", "pecio_south", 90.0, 0.10],
		[3.74, "outbound", "pecio_south", 90.0, 0.35],
		[3.74, "outbound", "pecio_south", 90.0, 0.60],
		[3.74, "outbound", "pecio_south", 90.0, 0.80],
		[3.74, "outbound", "pecio_south", 90.0, 0.96],
	]
	for i in range(motion_frames.size()):
		var mf: Array = motion_frames[i]
		await _set_state(ctrl, float(mf[0]), String(mf[1]), 13.5, "clear", String(mf[2]), float(mf[3]), float(mf[4]), true)
		await _snap(motion_dir.path_join("m_%02d.png" % i))

	# ------------------------------------------------------------------
	# 6. FASE 12.2: Real D3D12 1280x720 FPS Benchmarks (Normal + Projector)
	# ------------------------------------------------------------------
	var b_normal := await _bench_mode(ctrl, "travel_2d_r1_normal", false)
	var b_proj := await _bench_mode(ctrl, "travel_2d_r1_projector_clean", true)
	var bench_all := {"normal": b_normal, "projector_clean": b_proj}
	var bf := FileAccess.open(bench_path, FileAccess.WRITE)
	if bf:
		bf.store_string(JSON.stringify(bench_all, "  "))
		bf.close()
	print("BENCH_TRAVEL_2D=", JSON.stringify(bench_all))
	quit(0)
