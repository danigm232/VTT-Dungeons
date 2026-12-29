extends SceneTree
# Medición sin límite de FPS en la escena jugable.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var start := Time.get_ticks_msec()
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920,1080)
	var prefix := "res://travel/" if FileAccess.file_exists("res://table/table.gd") else "res://"
	var ctrl = load(prefix+"scenes/travel_stage.tscn").instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	await process_frame
	print("BOOT ",Time.get_ticks_msec()-start," ms ",RenderingServer.get_video_adapter_name())
	for km: float in [0.32,1.68,2.92,4.34,9.90,10.36]:
		ctrl.setup_session({"route_id":"P1","direction":"outbound","resume_km":km,"clock_seconds":39600+int(km*800.0),
			"weather":"clear","default_auto_march":true})
		ctrl.ui_node.set_projector_clean_mode(true)
		ctrl.ui_node.set_hud_visible(false)
		ctrl.dm_panel.visible=false
		ctrl.presentation.skip_active()
		for i in 65:
			await process_frame
		var size := root.get_texture().get_image().get_size()
		var timings: Array[float] = []
		var prev := Time.get_ticks_usec()
		var draws := 0.0
		for i in 150:
			await process_frame
			var now := Time.get_ticks_usec()
			timings.append((now-prev)/1000.0)
			prev = now
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		timings.sort()
		print("P1 ",km," -> ",ctrl.progress.outbound_km," ",size," frames ",timings.size(),
			" fps ",1000.0*timings.size()/timings.reduce(func(a,b):return a+b),
			" p95_ms ",timings[ceili(.95*timings.size())-1]," draws ",draws/timings.size())
	quit()
