extends SceneTree
## EXP01-R1 Reproducible Visual Capture & Forward+ Performance Benchmark Runner.
## Modes (--mode=...):
##   retiro_coast : Fixed-camera Day/Dusk/Night captures of Retiro 3D pier, east flank & maritime vista.
##   r1_2d        : Fixed-camera Day/Dusk/Night captures of Travel 2D R1.1..R1.4.
##   pecio_views  : Fixed-camera captures of Pecio starboard moored boat, C1 shrouds & C9 stern breach.
##   camp_playa   : Fixed-camera capture of Camp Wreck Beach (Playa) lateral cove.
##   bench        : Forward+ performance certification across Retiro, R1.1-R1.4, Pecio, Camp Playa & Projector.

func _initialize() -> void:
	_run.call_deferred()

func _get_arg(prefix: String, default_val: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return default_val

func _has_flag(flag: String) -> bool:
	return flag in OS.get_cmdline_user_args()

func _run() -> void:
	var mode := _get_arg("--mode=", "retiro_coast")
	var out_dir := _get_arg("--out-dir=", ProjectSettings.globalize_path("res://../../output/exp01-r1/captures"))
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	print("EXP01_CAPTURE_START mode=", mode, " driver=", RenderingServer.get_current_rendering_method(), " device=", RenderingServer.get_video_adapter_name())
	match mode:
		"retiro_coast":
			await _run_retiro_coast(out_dir)
		"r1_2d":
			await _run_r1_2d(out_dir)
		"pecio_views":
			await _run_pecio_views(out_dir)
		"camp_playa":
			await _run_camp_playa(out_dir)
		"bench":
			await _run_bench(out_dir)
		_:
			printerr("Unknown mode: ", mode)
			quit(1)
			return
	print("EXP01_CAPTURE_DONE mode=", mode)
	quit(0)

func _snap_png(path: String) -> Dictionary:
	for _i in range(6):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	var bytes := FileAccess.get_file_as_bytes(path) if err == OK else PackedByteArray()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	var sha := h.finish().hex_encode()
	print("EXP01_SNAP path=", path, " err=", err, " size=", img.get_size(), " sha256=", sha)
	return {"path": path, "err": err, "width": img.get_width(), "height": img.get_height(), "sha256": sha}

func _hide_all_ui(node: Node) -> void:
	for n in node.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	for n in node.find_children("*", "Control", true, false):
		n.visible = false
	var tbl := root.get_node_or_null("StormwreckTable")
	if tbl:
		tbl.visible = false

func _run_retiro_coast(out_dir: String) -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate() as Node3D
	var tcam := scene.find_child("TacticalCamera", true, false)
	if tcam:
		if "persist_preferences" in tcam:
			tcam.set("persist_preferences", false)
		tcam.set_process(false)
		tcam.set_physics_process(false)
	root.add_child(scene)
	current_scene = scene
	for tok in scene.find_children("*", "CharacterBody3D", true, false):
		tok.set_physics_process(false)
	for _i in range(6):
		await process_frame
	_hide_all_ui(scene)

	var layout := scene.find_child("RetreatLayoutBuilder", true, false)
	var ui := scene.find_child("VttRoleUi", true, false)
	for roof_name in ["A1_RoofCutawayGroup", "A2_RoofCutawayGroup", "A3_RoofCutawayGroup", "A4_RoofCutawayGroup", "TempleRoofCutawayGroup"]:
		var rn := scene.find_child(roof_name, true, false)
		if rn is Node3D:
			(rn as Node3D).visible = true

	var cam := Camera3D.new()
	cam.name = "Exp01FixedCam"
	cam.near = 0.3
	cam.far = 900.0
	scene.add_child(cam)
	cam.make_current()

	var manifest: Array = []
	var shots := [
		{"id": "muelle", "pos": Vector3(44.0, 5.2, 128.5), "look": Vector3(8.5, 4.0, 86.0), "fov": 44.0, "times": ["day", "dusk", "night"]},
		{"id": "retiro-maritime-3d", "pos": Vector3(92.0, 21.0, 238.0), "look": Vector3(92.0, 14.5, 76.0), "fov": 38.0, "times": ["day", "dusk", "night"]},
		{"id": "retiro-east-a2", "pos": Vector3(196.0, 15.5, 136.0), "look": Vector3(168.0, 10.5, 74.0), "fov": 44.0, "times": ["day"]},
		{"id": "retiro-west-overview", "pos": Vector3(24.0, 32.0, 154.0), "look": Vector3(-12.0, 6.0, 82.0), "fov": 46.0, "times": ["day"]},
		{"id": "retiro-inland", "pos": Vector3(88.0, 56.0, 132.0), "look": Vector3(88.0, 22.0, -45.0), "fov": 48.0, "times": ["day"]},
	]
	for sh in shots:
		cam.fov = float(sh["fov"])
		cam.position = sh["pos"]
		cam.look_at(sh["look"], Vector3.UP)
		for tod in sh["times"]:
			if ui and ui.has_method("set_env_time"):
				ui.call("set_env_time", tod)
			elif layout and layout.has_method("set_time_of_day"):
				layout.call("set_time_of_day", tod)
			var fname := "%s-%s.png" % [sh["id"], tod]
			var rec := await _snap_png(out_dir.path_join(fname))
			rec["shot_id"] = sh["id"]
			rec["time_of_day"] = tod
			rec["camera_pos"] = str(sh["pos"])
			rec["camera_look"] = str(sh["look"])
			rec["fov"] = sh["fov"]
			manifest.append(rec)

	var mf := FileAccess.open(out_dir.path_join("manifest_retiro_coast.json"), FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify(manifest, "\t"))

func _run_r1_2d(out_dir: String) -> void:
	var stage_path := "res://travel/scenes/travel_stage.tscn"
	if not ResourceLoader.exists(stage_path):
		stage_path = "res://scenes/travel_stage.tscn"
	var packed := load(stage_path) as PackedScene
	var ctrl := packed.instantiate()
	var tbl := root.get_node_or_null("StormwreckTable")
	if tbl:
		tbl.visible = false
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var manifest: Array = []
	var shots := [
		{"id": "r1-01-ida-dia", "km": 0.12, "hour": 11.0, "weather": "clear", "role": "projector", "dir": "outbound"},
		{"id": "r1-01-ida-atardecer", "km": 0.12, "hour": 18.7, "weather": "clear", "role": "projector", "dir": "outbound"},
		{"id": "r1-01-ida-noche", "km": 0.12, "hour": 23.0, "weather": "clear", "role": "projector", "dir": "outbound"},
		{"id": "r1-01-ida-dia-player", "km": 0.12, "hour": 11.0, "weather": "clear", "role": "player", "dir": "outbound"},
		{"id": "r1-02-cala-dia", "km": 1.65, "hour": 12.2, "weather": "mist", "role": "projector", "dir": "outbound"},
		{"id": "r1-03-huesos-dia", "km": 2.65, "hour": 13.0, "weather": "mist", "role": "projector", "dir": "outbound"},
		{"id": "r1-04-pecio-dia", "km": 3.75, "hour": 14.0, "weather": "mist", "role": "projector", "dir": "outbound"},
		{"id": "r1-04-pecio-clear", "km": 3.75, "hour": 11.5, "weather": "clear", "role": "projector", "dir": "outbound"},
		{"id": "r1-04-pecio-noche", "km": 3.75, "hour": 23.0, "weather": "clear", "role": "projector", "dir": "outbound"},
		{"id": "r1-05-vuelta-atardecer", "km": 0.32, "hour": 18.8, "weather": "clear", "role": "projector", "dir": "return"},
	]
	for sh in shots:
		ctrl.call("setup_session", {
			"route_id": "R1",
			"direction": String(sh.get("dir", "outbound")),
			"resume_km": float(sh["km"]),
			"clock_seconds": int(float(sh["hour"]) * 3600.0),
			"weather": String(sh["weather"]),
			"role": String(sh["role"]),
			"projector_ready": String(sh["role"]) == "projector",
			"default_auto_march": false,
		})
		ctrl.progress.paused = true
		for _f in range(6):
			await process_frame
		var rec := await _snap_png(out_dir.path_join(String(sh["id"]) + ".png"))
		rec["shot_id"] = sh["id"]
		rec["km"] = sh["km"]
		rec["hour"] = sh["hour"]
		rec["weather"] = sh["weather"]
		rec["role"] = sh["role"]
		manifest.append(rec)

	# EXP01-R2 Fase 12: 6-frame dynamic animation sequence (active rowing, oar stroke, wake, parallax & reverse turn)
	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"resume_km": 0.25,
		"clock_seconds": int(11.0 * 3600.0),
		"weather": "clear",
		"role": "projector",
		"projector_ready": true,
		"default_auto_march": false,
	})
	ctrl.progress.paused = false
	for step_idx in range(6):
		var vec := Vector2(-1.0, 0.0) if step_idx >= 4 else Vector2(1.0, 0.0)
		if ctrl.has_method("set_actor_manual_input"):
			ctrl.call("set_actor_manual_input", "mia", vec, false, "")
		for _pf in range(18):
			await process_frame
		var arec := await _snap_png(out_dir.path_join("r1-anim-%02d.png" % (step_idx + 1)))
		arec["shot_id"] = "r1-anim-%02d" % (step_idx + 1)
		arec["anim_dir"] = "reverse" if step_idx >= 4 else "forward"
		arec["km"] = snappedf(float(ctrl.progress.outbound_km), 0.001)
		manifest.append(arec)

	var mf := FileAccess.open(out_dir.path_join("manifest_r1_2d.json"), FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify(manifest, "\t"))

func _run_pecio_views(out_dir: String) -> void:
	var pecio_path := "res://pecio/scenes/main.tscn"
	if not ResourceLoader.exists(pecio_path):
		pecio_path = "res://scenes/main.tscn"
	var packed := load(pecio_path) as PackedScene
	var scene := packed.instantiate() as Node3D
	var tcam := scene.find_child("TacticalCamera", true, false)
	if tcam:
		if "persist_preferences" in tcam:
			tcam.set("persist_preferences", false)
		tcam.set_process(false)
		tcam.set_physics_process(false)
	root.add_child(scene)
	current_scene = scene
	for _i in range(6):
		await process_frame
	_hide_all_ui(scene)

	var cam := Camera3D.new()
	cam.name = "Exp01PecioCam"
	cam.near = 0.2
	cam.far = 500.0
	scene.add_child(cam)
	cam.make_current()

	var boat := scene.find_child("Rowboat", true, false) as Node3D
	var p1 := scene.find_child("PlayerToken", true, false) as Node3D
	var p2 := scene.find_child("RogueToken", true, false) as Node3D
	var p3 := scene.find_child("WizardToken", true, false) as Node3D
	if boat and boat.has_method("board"):
		for tok in [p1, p2, p3]:
			if tok and not bool(tok.get("in_boat")):
				tok.global_position = boat.global_position + Vector3(0.0, 0.3, 0.0)
				boat.call("board", tok)
		for _f in range(18):
			boat.call("_process", 0.05)

	var manifest: Array = []
	cam.fov = 40.0
	cam.position = Vector3(11.5, 4.2, 23.5)
	cam.look_at(Vector3(3.0, -0.8, 11.2), Vector3.UP)
	manifest.append(await _snap_png(out_dir.path_join("pecio-starboard-mooring-c1.png")))

	# Stern breach C9 exterior view
	var cutout := scene.find_child("RoofCutout", true, false)
	if cutout and cutout.has_method("set_interior_mode"):
		cutout.call("set_interior_mode", "exterior", true)
	cam.fov = 44.0
	cam.position = Vector3(-41.5, 4.0, 8.5)
	cam.look_at(Vector3(-29.5, -2.8, 0.5), Vector3.UP)
	manifest.append(await _snap_png(out_dir.path_join("pecio-stern-breach-c9-approach.png")))

	var mf := FileAccess.open(out_dir.path_join("manifest_pecio.json"), FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify(manifest, "\t"))

func _run_camp_playa(out_dir: String) -> void:
	var camp_path := "res://campamentos/scenes/camp_wreck_beach.tscn"
	if not ResourceLoader.exists(camp_path):
		camp_path = "res://scenes/camp_wreck_beach.tscn"
	var packed := load(camp_path) as PackedScene
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	for _i in range(8):
		await process_frame
	_hide_all_ui(scene)
	var manifest := [await _snap_png(out_dir.path_join("camp-playa-cove.png"))]
	var mf := FileAccess.open(out_dir.path_join("manifest_camp_playa.json"), FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify(manifest, "\t"))

func _sample_perf(label: String, frames: int = 90) -> Dictionary:
	var vp_rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	# Warmup 12 frames
	for _w in range(12):
		await process_frame
	var frame_ms: Array[float] = []
	var cpu_ms: Array[float] = []
	var gpu_ms: Array[float] = []
	var draw_calls: Array[int] = []
	var prims: Array[int] = []
	var prev_us := Time.get_ticks_usec()
	for _i in range(frames):
		await process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us
		frame_ms.append(dt_ms)
		cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var sorted_ms := frame_ms.duplicate()
	sorted_ms.sort()
	var sum_ms := 0.0
	var over_33 := 0
	for v in frame_ms:
		sum_ms += v
		if v > 33.33:
			over_33 += 1
	var avg_ms := sum_ms / maxf(1.0, float(frame_ms.size()))
	var avg_fps := 1000.0 / maxf(0.01, avg_ms)
	# Worst 1-second sliding window
	var worst_1s_fps := avg_fps
	var win_sum := 0.0
	var win_start := 0
	for i in range(frame_ms.size()):
		win_sum += frame_ms[i]
		while win_sum > 1000.0 and win_start < i:
			var cnt := i - win_start + 1
			var w_fps := float(cnt) * 1000.0 / maxf(1.0, win_sum)
			worst_1s_fps = minf(worst_1s_fps, w_fps)
			win_sum -= frame_ms[win_start]
			win_start += 1
	var p95: float = float(sorted_ms[mini(sorted_ms.size() - 1, int(floorf(float(sorted_ms.size()) * 0.95)))])
	var p99: float = float(sorted_ms[mini(sorted_ms.size() - 1, int(floorf(float(sorted_ms.size()) * 0.99)))])
	var avg_cpu := 0.0
	var avg_gpu := 0.0
	var avg_dc := 0
	var avg_pr := 0
	for i in range(frames):
		avg_cpu += cpu_ms[i]
		avg_gpu += gpu_ms[i]
		avg_dc += draw_calls[i]
		avg_pr += prims[i]
	avg_cpu /= float(frames)
	avg_gpu /= float(frames)
	avg_dc = int(round(float(avg_dc) / float(frames)))
	avg_pr = int(round(float(avg_pr) / float(frames)))
	var ram_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var out := {
		"label": label,
		"frames": frames,
		"avg_ms": snappedf(avg_ms, 0.01),
		"avg_fps": snappedf(avg_fps, 0.1),
		"worst_1s_fps": snappedf(worst_1s_fps, 0.1),
		"frames_over_33_33ms": over_33,
		"p95_ms": snappedf(p95, 0.01),
		"p99_ms": snappedf(p99, 0.01),
		"avg_cpu_render_ms": snappedf(avg_cpu, 0.01),
		"avg_gpu_render_ms": snappedf(avg_gpu, 0.01),
		"avg_draw_calls": avg_dc,
		"avg_primitives": avg_pr,
		"ram_static_mb": snappedf(ram_mb, 0.1),
		"vram_mb": snappedf(vram_mb, 0.1),
	}
	print("EXP01_BENCH ", JSON.stringify(out))
	return out

func _wait_scene_id(tbl: Node, target: String, timeout_ms: int = 120000) -> float:
	var t0 := Time.get_ticks_msec()
	while tbl.scene_id != target and (Time.get_ticks_msec() - t0) < timeout_ms:
		await process_frame
	return float(Time.get_ticks_msec() - t0)

func _run_bench(out_dir: String) -> void:
	var tbl := root.get_node_or_null("StormwreckTable")
	if tbl == null:
		printerr("Bench requires StormwreckTable autoload (run against runtime/godot-table)")
		return
	var report := {
		"driver": RenderingServer.get_current_rendering_method(),
		"graphics_api": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"resolution": "1280x720",
		"segments": [],
		"transitions_ms": {},
	}

	# 1. Cold load Retiro
	tbl.switch_map("retiro")
	report["transitions_ms"]["retiro_cold_ms"] = await _wait_scene_id(tbl, "retiro")
	(report["segments"] as Array).append(await _sample_perf("retiro_desktop", 90))

	# 2. Transition Retiro -> Travel R1 (cold)
	tbl.start_travel_route("R1", "outbound", {"dm_override": true})
	report["transitions_ms"]["r1_cold_ms"] = await _wait_scene_id(tbl, "travel")
	for seg_spec in [["r1_1", 0.15], ["r1_2", 1.50], ["r1_3", 2.65], ["r1_4", 3.70]]:
		tbl.active_map.progress.jump_to_outbound_km(float(seg_spec[1]))
		tbl.active_map._sync_actor_world_positions()
		(report["segments"] as Array).append(await _sample_perf(String(seg_spec[0]) + "_desktop", 90))

	# 3. Projector open during R1.1 & R1.4
	tbl.open_projector_window()
	for _i in range(6):
		await process_frame
	tbl.active_map.progress.jump_to_outbound_km(0.20)
	(report["segments"] as Array).append(await _sample_perf("r1_1_projector", 90))
	tbl.active_map.progress.jump_to_outbound_km(3.70)
	(report["segments"] as Array).append(await _sample_perf("r1_4_projector", 90))
	tbl.close_projector_window()

	# 4. Camp Playa detour
	tbl.active_map.progress.jump_to_outbound_km(1.50)
	tbl.active_map.request_camp_detour()
	report["transitions_ms"]["camp_playa_cold_ms"] = await _wait_scene_id(tbl, "camp-playa")
	(report["segments"] as Array).append(await _sample_perf("camp_playa_desktop", 75))

	# 5. Resume R1 warm -> Pecio
	tbl.resume_travel_from_camp()
	report["transitions_ms"]["r1_warm_resume_ms"] = await _wait_scene_id(tbl, "travel")
	tbl.apply_travel_dm_command({"action": "complete_arrival"})
	report["transitions_ms"]["pecio_cold_ms"] = await _wait_scene_id(tbl, "pecio")
	if tbl.scene_id == "pecio":
		(report["segments"] as Array).append(await _sample_perf("pecio_desktop", 75))

	# 6. Return Retiro warm
	tbl.switch_map("retiro")
	report["transitions_ms"]["retiro_warm_ms"] = await _wait_scene_id(tbl, "retiro")
	(report["segments"] as Array).append(await _sample_perf("retiro_warm_desktop", 75))

	var f := FileAccess.open(out_dir.path_join("bench_forward_plus.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
