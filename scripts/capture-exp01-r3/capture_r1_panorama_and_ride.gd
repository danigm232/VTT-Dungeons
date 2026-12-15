extends SceneTree
## Generates:
## 1) Full unbroken panoramic view of the ENTIRE R1 coastline (Retiro -> intermediate cliffs/forests/coves ->
##    Campamento Playa natural coastal depression -> northern cape & islet chain -> Compass Rose Wreck)
##    rendered in crisp CLEAR midday light (ZERO fog, ZERO alpha tricks!) for direct visual verification.
## 2) High-resolution individual panels along every stretch of the coast.

func _arg(prefix: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out_dir := _arg("--out-dir=", "C:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3/panorama")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(6):
		await process_frame

	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"resume_km": 0.22,
		"clock_seconds": int(12.5 * 3600.0),
		"weather": "clear",
		"role": "projector",
		"projector_ready": true,
		"expedition_manual": true,
	})
	var ui = ctrl.get("ui_node")
	if ui != null:
		if ui.has_method("set_hud_visible"):
			ui.call("set_hud_visible", false)
		ui.visible = false
	var dm = ctrl.get("dm_panel")
	if dm != null:
		dm.visible = false
	for cl in ctrl.find_children("*", "CanvasLayer", true, false):
		if cl.name != "TravelFXLayer":
			(cl as CanvasLayer).visible = false
	for _i in range(6):
		await process_frame

	# Disable camera smoothing & automatic controller override for pixel-exact orthographic-equivalent stitching
	var cam: Camera2D = ctrl.get("main_camera")
	var env = ctrl.get("environment")
	var veh = ctrl.get("vehicle_node")
	var nav = ctrl.get("maritime_nav")
	ctrl.set_process(false)
	if cam != null:
		cam.position_smoothing_enabled = false
		cam.zoom = Vector2(0.80, 0.80) # Viewport 1280x720 at zoom 0.80 shows EXACTLY 1600x900 world units!

	# Stitch 5 contiguous non-overlapping 1600px world tiles covering x = -400 .. +7600 (entire route + west flank + Pecio!)
	# Center X values spaced by EXACTLY 1280 world px (using zoom 1.0 -> 1280px exact tile width = zero distortion!)
	if cam != null:
		cam.zoom = Vector2(1.0, 1.0)
	var panel_xs := [160.0, 1440.0, 2720.0, 4000.0, 5280.0]
	# Pass A: 5 authentic live-game parallax viewports along R1 (panel_01..05)
	for idx in range(panel_xs.size()):
		var cx := float(panel_xs[idx])
		if cam != null:
			cam.position = Vector2(cx, 456.0)
		var seg = ctrl.get("route").get_segment_at_outbound_km(clampf(cx / 1440.0, 0.0, 4.0))
		if env != null:
			env.call("update_maritime_25d_projections", nav, cx)
			env.call("update_visuals", 0.016, Vector2(cx, 456.0), seg, ctrl.get("clock"), ctrl.get("weather"), ctrl.get("tide"), ctrl.get("presentation"), false)
		if veh != null:
			veh.visible = (idx == 0)
			if idx == 0:
				var bproj: Dictionary = nav.compute_boat_projection(320.0, 0.25)
				veh.call("update_vessel", Vector2(320.0, 720.0), 1, ctrl.get("weather"), ctrl.get("clock"), ctrl.get("tide"), false, 0.016, {}, 1.0, bproj)
		for _f in range(5):
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png(out_dir.path_join("panel_%02d_x%d.png" % [idx + 1, int(cx)]))
			print("PANORAMA_PANEL_CAPTURED idx=", idx + 1, " cx=", cx, " size=", img.get_size())

	# Pass B: Seamless 1:1 stitched panoramic vista (lock sky/cloud/island scroll_scale=1.0 & consistent midday clear sky so all 6400px stitch without jumps!)
	if env != null:
		for lname in ["layer_clouds_high", "layer_clouds_mid", "layer_clouds_low", "layer_far_islands", "layer_mid_landscape", "layer_foreground"]:
			var pl: Parallax2D = env.get(lname)
			if pl != null:
				pl.repeat_size = Vector2.ZERO
				pl.scroll_scale = Vector2(1.0, 1.0)
		var ne_islet: Node = env.far_islands_container.get_node_or_null("StormwreckRemoteNEIslet") if env.far_islands_container != null else null
		if ne_islet != null and ne_islet is Node2D:
			(ne_islet as Node2D).position = Vector2(4260.0, 4.0)
		var main_w: Node = env.mid_landscape_container.get_node_or_null("StormwreckMainIslandWest") if env.mid_landscape_container != null else null
		if main_w != null and main_w is Node2D:
			(main_w as Node2D).position.x = -480.0
		# Spread existing cloud sprites + gentle clones evenly across x = -200 .. 5800 so sky has unbroken natural cloud cover across the full 6400px panorama
		var cloud_layers := [env.get("layer_clouds_high"), env.get("layer_clouds_mid"), env.get("layer_clouds_low")]
		var orig_clouds: Array[Sprite2D] = []
		for cl_layer in cloud_layers:
			if cl_layer == null:
				continue
			for ch in cl_layer.get_children():
				if ch is Sprite2D:
					orig_clouds.append(ch as Sprite2D)
		if not orig_clouds.is_empty():
			var slots := 18
			for si in range(slots):
				var src_sp := orig_clouds[si % orig_clouds.size()]
				var tgt_sp: Sprite2D = src_sp if si < orig_clouds.size() else (src_sp.duplicate() as Sprite2D)
				if si >= orig_clouds.size():
					src_sp.get_parent().add_child(tgt_sp)
				tgt_sp.position.x = -140.0 + float(si) * 355.0 + sin(float(si) * 1.9) * 75.0
				tgt_sp.flip_h = (si % 2 == 1)

	var seg_stitch = ctrl.get("route").segments[0]
	var panel_imgs: Array[Image] = []
	for idx in range(panel_xs.size()):
		var cx := float(panel_xs[idx])
		if cam != null:
			cam.position = Vector2(cx, 456.0)
		if env != null:
			env.call("update_maritime_25d_projections", nav, cx)
			env.call("update_visuals", 0.016, Vector2(cx, 456.0), seg_stitch, ctrl.get("clock"), ctrl.get("weather"), ctrl.get("tide"), ctrl.get("presentation"), false)
		if veh != null:
			veh.visible = (idx == 0)
			if idx == 0:
				var bproj: Dictionary = nav.compute_boat_projection(320.0, 0.25)
				veh.call("update_vessel", Vector2(320.0, 720.0), 1, ctrl.get("weather"), ctrl.get("clock"), ctrl.get("tide"), false, 0.016, {}, 1.0, bproj)
		for _f in range(5):
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img != null:
			panel_imgs.append(img)

	# Assemble full unbroken panorama (6400x720) + clean readable overview (3200x360)
	if not panel_imgs.is_empty():
		var pw := panel_imgs[0].get_width()
		var ph := panel_imgs[0].get_height()
		var fmt := panel_imgs[0].get_format()
		var full := Image.create(pw * panel_imgs.size(), ph, false, fmt)
		for i in range(panel_imgs.size()):
			if panel_imgs[i].get_format() != fmt:
				panel_imgs[i].convert(fmt)
			full.blit_rect(panel_imgs[i], Rect2i(0, 0, pw, ph), Vector2i(i * pw, 0))
		var full_path := out_dir.path_join("panoramic_r1_full_coast.png")
		full.save_png(full_path)
		print("PANORAMA_FULL_SAVED=", full_path, " size=", full.get_size())

		var overview := full.duplicate() as Image
		overview.resize(3200, 360, Image.INTERPOLATE_LANCZOS)
		var ov_path := out_dir.path_join("panoramic_r1_overview.png")
		overview.save_png(ov_path)
		print("PANORAMA_OVERVIEW_SAVED=", ov_path, " size=", overview.get_size())

	quit(0)
