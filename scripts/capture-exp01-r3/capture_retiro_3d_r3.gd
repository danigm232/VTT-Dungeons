extends SceneTree
## EXP01-R3 FASE 13.2 + FASE 1 Physics/Audio Audit + D3D12 1280x720 FPS Benchmark for Retiro del Dragon 3D.

func _arg(prefix: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _initialize() -> void:
	call_deferred("_run")

func _snap(path: String) -> void:
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(path)
		print("CAPTURED_RETIRO_3D=", path)

func _run() -> void:
	var out_dir := _arg("--out-dir=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/captures")
	var bench_path := _arg("--bench-out=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/bench_retiro_3d.json")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var packed := load("res://scenes/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	current_scene = main
	for _i in range(18):
		await process_frame

	# Hide HUD/UI overlays cleanly for unobstructed 3D architectural/art inspection
	for child in main.get_children():
		if child is CanvasLayer or child is Control:
			child.visible = false
	for ui_node in main.find_children("*", "CanvasLayer", true, false):
		(ui_node as CanvasLayer).visible = false

	# --- FASE 1 REAL 3D PHYSICS / AUDIO / SUNSHAFT AUDIT ---
	var audit := {
		"sunshaft_count": 0,
		"waterfall_audio_3d": main.find_child("WaterfallAmbientAudio3D", true, false) != null,
		"river_audio_3d": main.find_child("MountainRiverAudio3D", true, false) != null,
		"lagoon_footbridge": main.find_child("LagoonOutletFootbridge", true, false) != null,
		"west_trail_mesh": main.find_child("WestCoastalTrailRibbon", true, false) != null,
		"west_trail_hits": 0,
		"footbridge_hits": 0,
	}
	for n in main.find_children("SunShaft*", "Node", true, false):
		audit["sunshaft_count"] = int(audit["sunshaft_count"]) + 1
	var space: PhysicsDirectSpaceState3D = (main as Node3D).get_world_3d().direct_space_state
	for x_test_v in [-24.0, -34.0, -44.0, -54.0]:
		var x_test: float = float(x_test_v)
		var z_test: float = 112.0 + (x_test + 24.0) * 0.25
		var q := PhysicsRayQueryParameters3D.create(Vector3(x_test, 35.0, z_test), Vector3(x_test, -5.0, z_test))
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			audit["west_trail_hits"] = int(audit["west_trail_hits"]) + 1
	for bx_v in [28.6, 29.9, 31.2]:
		var bx: float = float(bx_v)
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(bx, 6.0, 108.8), Vector3(bx, -2.0, 108.8))
		var hit2 := space.intersect_ray(q2)
		if not hit2.is_empty() and (hit2["position"] as Vector3).y > 0.10:
			audit["footbridge_hits"] = int(audit["footbridge_hits"]) + 1
	print("RETIRO_3D_AUDIT=", JSON.stringify(audit))

	var cam := Camera3D.new()
	cam.name = "Exp01R3CaptureCam"
	cam.fov = 42.0
	cam.near = 0.2
	cam.far = 900.0
	main.add_child(cam)
	cam.current = true

	var shots := [
		["retiro_01_cenital.png",       Vector3(62.0, 148.0, 96.0),   Vector3(62.0, 4.0, 74.0),   52.0],
		["retiro_02_senda_costera.png", Vector3(-18.0, 18.0, 138.0),  Vector3(-42.0, 6.0, 104.0), 44.0],
		["retiro_03_general_oeste.png", Vector3(26.0, 22.0, 136.0),   Vector3(8.0, 7.5, 76.0),    46.0],
		["retiro_04_general_este.png",  Vector3(156.0, 26.0, 138.0),  Vector3(96.0, 12.0, 82.0),  44.0],
		["retiro_05_cascada.png",       Vector3(24.0, 14.0, 92.0),    Vector3(18.0, 10.0, 56.0),  44.0],
		["retiro_06_rio.png",           Vector3(12.0, 42.0, 68.0),    Vector3(16.0, 20.0, 26.0),  48.0],
		["retiro_07_laguna.png",        Vector3(22.0, 13.5, 118.0),   Vector3(26.0, 1.2, 92.0),   46.0],
		["retiro_08_playa_ampliada.png",Vector3(16.0, 16.0, 132.0),   Vector3(20.0, 1.0, 106.0),  46.0],
		["retiro_09_desde_muelle.png",  Vector3(34.5, 4.2, 124.5),    Vector3(46.0, 11.0, 72.0),  48.0],
		["retiro_10_desde_mar.png",     Vector3(78.0, 18.0, 198.0),   Vector3(74.0, 14.0, 78.0),  40.0],
	]
	for sh in shots:
		cam.fov = float(sh[3])
		cam.look_at_from_position(sh[1] as Vector3, sh[2] as Vector3, Vector3.UP)
		await _snap(out_dir.path_join(String(sh[0])))

	# --- REAL D3D12 1280x720 FPS BENCHMARK (90 frames) ---
	cam.fov = 44.0
	cam.look_at_from_position(Vector3(78.0, 22.0, 162.0), Vector3(68.0, 10.0, 82.0), Vector3.UP)
	for _w in range(20):
		await process_frame
	var times_ms: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for _f in range(90):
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
	var bench := {
		"scene": "Retiro del Dragon 3D",
		"resolution": "1280x720",
		"driver": "d3d12_forward_plus",
		"frames": times_ms.size(),
		"avg_fps": snappedf(1000.0 / maxf(0.1, avg_ms), 0.1),
		"avg_ms": snappedf(avg_ms, 2),
		"p95_ms": snappedf(p95_ms, 2),
		"audit": audit,
	}
	var f := FileAccess.open(bench_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(bench, "  "))
		f.close()
	print("BENCH_RETIRO_3D=", JSON.stringify(bench))
	quit(0)
