extends SceneTree
## EXP01-R3 FASE 13.3 + 13.4 + D3D12 1280x720 FPS Benchmark for Pecio 3D & Campamento Playa 3D.
## Pass --target=pecio or --target=camp_playa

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
		print("CAPTURED_3D=", path)

func _run() -> void:
	var target := _arg("--target=", "pecio")
	var out_dir := _arg("--out-dir=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/captures")
	var bench_path := _arg("--bench-out=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/bench_pecio_3d.json")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var scene_path := "res://scenes/main.tscn" if target == "pecio" else "res://scenes/camp_wreck_beach.tscn"
	var packed := load(scene_path) as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	current_scene = main
	for _i in range(20):
		await process_frame

	for child in main.get_children():
		if child is CanvasLayer or child is Control:
			child.visible = false
	for ui_node in main.find_children("*", "CanvasLayer", true, false):
		(ui_node as CanvasLayer).visible = false

	var cam := Camera3D.new()
	cam.name = "Exp01R3CaptureCam"
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 900.0
	main.add_child(cam)
	cam.current = true

	if target == "pecio":
		# 1. Pecio 3D desde el mar (vista maritima heroica)
		cam.fov = 36.0
		cam.look_at_from_position(Vector3(10.0, 12.0, 96.0), Vector3(0.0, 6.5, 4.0), Vector3.UP)
		await _snap(out_dir.path_join("pecio_01_3d_desde_mar.png"))

		# 2. Cráneo del dragón reorientado y perfectamente reconocible (anotación roja!)
		cam.fov = 34.0
		cam.look_at_from_position(Vector3(-20.0, 7.2, 34.0), Vector3(-23.0, 3.8, 15.0), Vector3.UP)
		await _snap(out_dir.path_join("pecio_06_craneo_dragon.png"))

		# 3. Huesos de Clyssavar integrados en el arrecife (cráneo + columna + costillas)
		cam.fov = 40.0
		cam.look_at_from_position(Vector3(-34.0, 16.0, 56.0), Vector3(-16.0, 4.0, 6.0), Vector3.UP)
		await _snap(out_dir.path_join("pecio_07_huesos_arrecife.png"))

		# 4. Llegada / amarre C1 + comparacion real 3D de escala barca (4.60m) vs Pecio (61.50m)
		var rowboat_script := load("res://scripts/rowboat_model.gd")
		var demo_boat: Node3D = null
		if rowboat_script != null and rowboat_script.has_method("build_rowboat"):
			demo_boat = rowboat_script.call("build_rowboat", false)
			if demo_boat != null:
				demo_boat.name = "ScaleComparisonRowboat"
				demo_boat.position = Vector3(8.5, 0.22, 16.2)
				demo_boat.rotation_degrees = Vector3(0.0, 18.0, 0.0)
				main.add_child(demo_boat)
		cam.fov = 38.0
		cam.look_at_from_position(Vector3(16.0, 7.2, 34.0), Vector3(4.0, 4.2, 6.0), Vector3.UP)
		await _snap(out_dir.path_join("pecio_08_llegada_c1.png"))
		await _snap(out_dir.path_join("pecio_seq_09_transicion_3d.png"))

		# Full hull vs rowboat 1:1 true metric scale proof (61.5m vs 4.6m)
		cam.fov = 36.0
		cam.look_at_from_position(Vector3(12.0, 9.5, 68.0), Vector3(0.0, 6.0, 6.0), Vector3.UP)
		await _snap(out_dir.path_join("pecio_05_escala_embarcaciones.png"))
		if demo_boat != null:
			demo_boat.queue_free()
			await process_frame

		# Real D3D12 1280x720 FPS Benchmark (90 frames)
		cam.fov = 40.0
		cam.look_at_from_position(Vector3(10.0, 14.0, 78.0), Vector3(0.0, 6.0, 4.0), Vector3.UP)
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
			"scene": "Pecio Rosa de los Vientos 3D",
			"resolution": "1280x720",
			"driver": "d3d12_forward_plus",
			"frames": times_ms.size(),
			"avg_fps": snappedf(1000.0 / maxf(0.1, avg_ms), 0.1),
			"avg_ms": snappedf(avg_ms, 2),
			"p95_ms": snappedf(p95_ms, 2),
		}
		var f := FileAccess.open(bench_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(bench, "  "))
			f.close()
		print("BENCH_PECIO_3D=", JSON.stringify(bench))
	else:
		# Campamento Playa 3D arrival & Stormwreck dark volcanic cliffs proof
		cam.fov = 38.0
		cam.look_at_from_position(Vector3(18.5, 11.5, 62.0), Vector3(18.5, 2.2, 12.0), Vector3.UP)
		await _snap(out_dir.path_join("playa_seq_09_transicion_3d.png"))
		cam.fov = 36.0
		cam.look_at_from_position(Vector3(18.5, 11.2, 86.0), Vector3(18.5, 3.6, 6.0), Vector3.UP)
		await _snap(out_dir.path_join("camp_playa_3d_maritime_view.png"))

	quit(0)
