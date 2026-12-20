extends SceneTree
## EXP01-R3 — Master 500m-by-500m Visual Audit Capture Script (Macro + Micro 1:1)
## Captures all 10 stations along R1 (-0.25, 0.00, 0.50, 1.00, 1.50, 2.00, 2.50, 3.00, 3.50, 4.00 km)
## across Clear Day (13:00), Default Mist (12:30), Night (22:30 on 5 key stations), and 3x 90-deg approaches,
## plus Macro 2x5 mosaic and Micro 1:1 unscaled detail contact sheets.

const TravelStageScene := preload("res://scenes/travel_stage.tscn")

func _arg(prefix: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _wait_render(frames: int = 4) -> void:
	for _i in range(frames):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame

func _snap() -> Image:
	await _wait_render(4)
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _set_state(ctrl: Node2D, km: float, clock_sec: int, weather_name: String, dest_id: String = "", heading_deg: float = 0.0, depth_norm: float = 0.0, show_hud: bool = false) -> void:
	ctrl.clock.set_clock(clock_sec, 1)
	ctrl.weather.set_weather(weather_name, true)
	var px: float = float(ctrl.call("get_route_px_per_km"))
	var wx: float = km * px
	var nav: MaritimePerspective25D = ctrl.maritime_nav
	var cam: Camera2D = ctrl.main_camera
	var veh: TravelVehicle = ctrl.vehicle_node
	var env: TravelEnvironment = ctrl.environment
	var clamped_km := clampf(km, 0.0, 4.0)
	ctrl.progress.jump_to_outbound_km(clamped_km)
	for mid in ctrl.actor_states:
		var st: Dictionary = ctrl.actor_states[mid]
		st["outbound_km"] = clamped_km
		st["world_x"] = wx
	ctrl.boat_facing = TravelTypes.Direction.OUTBOUND
	if not dest_id.is_empty() and (depth_norm > 0.01 or absf(heading_deg) > 1.0):
		nav.set_explicit_pose(dest_id, heading_deg, depth_norm, TravelTypes.Direction.OUTBOUND)
	else:
		nav.set_explicit_pose("", 0.0, 0.0, TravelTypes.Direction.OUTBOUND)
	cam.zoom = Vector2.ONE
	cam.position = Vector2(wx, env.get_recommended_camera_y(wx))
	if ctrl.ui_node and is_instance_valid(ctrl.ui_node):
		ctrl.ui_node.visible = show_hud
		if ctrl.ui_node.has_method("set_hud_visible"):
			ctrl.ui_node.call("set_hud_visible", show_hud)
			ctrl.ui_node.call("set_projector_clean_mode", not show_hud)
		if ctrl.ui_node.get("player_layer") != null:
			ctrl.ui_node.get("player_layer").visible = show_hud
		if show_hud and ctrl.has_method("emit_snapshot"):
			ctrl.call("emit_snapshot")
	if ctrl.dm_panel and is_instance_valid(ctrl.dm_panel):
		ctrl.dm_panel.visible = false
	var seg: TravelSegment = ctrl.progress.current_segment
	for _step in range(4):
		var bproj: Dictionary = nav.compute_boat_projection(wx, ctrl.tide.water_height_norm)
		env.update_maritime_25d_projections(nav, wx)
		var vis_env: Dictionary = env.update_visuals(0.016, cam.position, seg, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
		veh.update_vessel(Vector2(wx, 0.0), TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.016, vis_env, 0.25, bproj)
		await process_frame

func _make_grid(imgs: Array[Image], cols: int, rows: int, tw: int, th: int, gap: int = 6) -> Image:
	var sheet := Image.create(cols * tw + (cols + 1) * gap, rows * th + (rows + 1) * gap, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.08, 0.11, 1.0))
	for idx in range(mini(imgs.size(), cols * rows)):
		var im := imgs[idx]
		if im == null:
			continue
		var r := idx / cols
		var c := idx % cols
		var cp := im.duplicate() as Image
		if cp.get_width() != tw or cp.get_height() != th:
			cp.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(cp, Rect2i(0, 0, tw, th), Vector2i(gap + c * (tw + gap), gap + r * (th + gap)))
	return sheet

func _run() -> void:
	var out_dir := _arg("--out-dir=", "c:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/exp01-r3-500m/before")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var stage := TravelStageScene.instantiate()
	root.add_child(stage)
	current_scene = stage
	await _wait_render(4)

	var ctrl := stage as Node2D
	ctrl.setup_session({
		"route_id": "R1",
		"direction": "outbound",
		"clock_seconds": 46800,
		"weather": "clear",
		"role": "player",
		"expedition_manual": true,
	})
	await _wait_render(4)
	ctrl.set_process(false)

	# 1. All 10 exact 500m stations in Clear Day (13:00)
	var stations := [
		[-0.25, "km_m025"],
		[ 0.00, "km_0000"],
		[ 0.50, "km_0500"],
		[ 1.00, "km_1000"],
		[ 1.50, "km_1500"],
		[ 2.00, "km_2000"],
		[ 2.50, "km_2500"],
		[ 3.00, "km_3000"],
		[ 3.50, "km_3500"],
		[ 4.00, "km_4000"],
	]
	var day_imgs: Array[Image] = []
	var day_map := {}
	for st in stations:
		var km := float(st[0])
		var tag := String(st[1])
		await _set_state(ctrl, km, 46800, "clear", "", 0.0, 0.0, false)
		var img := await _snap()
		img.save_png(out_dir.path_join("day_%s.png" % tag))
		day_imgs.append(img)
		day_map[tag] = img
		print("AUDIT_500M_DAY tag=%s km=%.2f" % [tag, km])

	var macro_day := _make_grid(day_imgs, 2, 5, 640, 360, 6)
	macro_day.save_png(out_dir.path_join("sheet_macro_10_stations_day.png"))

	# 2. Default Mist weather across 5 key 1000m stations (0.0, 1.0, 2.0, 3.0, 3.74 km)
	var mist_stations := [
		[0.00, "km_0000"],
		[1.00, "km_1000"],
		[2.00, "km_2000"],
		[3.00, "km_3000"],
		[3.74, "km_3740"],
	]
	var mist_imgs: Array[Image] = []
	for ms in mist_stations:
		await _set_state(ctrl, float(ms[0]), 45000, "mist", "", 0.0, 0.0, false)
		var mimg := await _snap()
		mimg.save_png(out_dir.path_join("mist_%s.png" % String(ms[1])))
		mist_imgs.append(mimg)
	var macro_mist := _make_grid(mist_imgs, 2, 3, 640, 360, 6)
	macro_mist.save_png(out_dir.path_join("sheet_macro_mist.png"))

	# 3. Night (22:30 clear) across 5 key stations (verifies reflections, reefs, cove & coast at night!)
	var night_imgs: Array[Image] = []
	var night_map := {}
	for ns in mist_stations:
		await _set_state(ctrl, float(ns[0]), 81000, "clear", "", 0.0, 0.0, false)
		var nimg := await _snap()
		nimg.save_png(out_dir.path_join("night_%s.png" % String(ns[1])))
		night_imgs.append(nimg)
		night_map[String(ns[1])] = nimg
	var macro_night := _make_grid(night_imgs, 2, 3, 640, 360, 6)
	macro_night.save_png(out_dir.path_join("sheet_macro_night.png"))

	# 4. 3x 90-degree Depth Approaches + HUD non-truncation verification shots!
	await _set_state(ctrl, 0.22, 46800, "clear", "retiro_pier", 90.0, 0.54, true)
	var app_ret := await _snap()
	app_ret.save_png(out_dir.path_join("approach_01_retiro_90deg.png"))

	await _set_state(ctrl, 2.04, 46800, "clear", "camp_playa", 90.0, 0.56, true)
	var app_playa := await _snap()
	app_playa.save_png(out_dir.path_join("approach_02_playa_90deg.png"))

	await _set_state(ctrl, 3.74, 46800, "clear", "pecio_south", 90.0, 0.88, true)
	var app_pecio := await _snap()
	app_pecio.save_png(out_dir.path_join("approach_03_pecio_90deg.png"))

	# Also capture km=3.74 lateral clear day (exact Pecio showcase) & km=0.74 vs km=0.76 transition check
	await _set_state(ctrl, 0.74, 46800, "clear", "", 0.0, 0.0, false)
	var t_before := await _snap()
	await _set_state(ctrl, 0.76, 46800, "clear", "", 0.0, 0.0, false)
	var t_after := await _snap()
	var t_sheet := _make_grid([t_before, t_after], 2, 1, 640, 360, 6)
	t_sheet.save_png(out_dir.path_join("check_km074_vs_km076_snap.png"))

	# 5. Micro 1:1 Unscaled Detail Contact Sheet (3x3 = 9 native 420x240 pixel crops!)
	var cw := 420
	var ch := 240
	var micro_crops: Array[Image] = []
	var specs := [
		[day_map["km_m025"], Rect2i(260, 260, cw, ch)], # 0: West coast seam + trail
		[day_map["km_1000"], Rect2i(480, 270, cw, ch)], # 1: Sea arch & coastal buttress waterline
		[day_map["km_1500"], Rect2i(430, 280, cw, ch)], # 2: Mid-cove 2 & approach to Playa
		[day_map["km_2000"], Rect2i(460, 230, cw, ch)], # 3: Campamento Playa crown & ridge behind
		[day_map["km_2000"], Rect2i(460, 440, cw, ch)], # 4: Campamento Playa shoreline & reflection
		[day_map["km_2500"], Rect2i(360, 280, cw, ch)], # 5: Northern cape tip & R1.3 islets
		[day_map["km_3000"], Rect2i(220, 300, cw, ch)], # 6: Islet chain & R1.3 approach bones
		[app_pecio,          Rect2i(140, 260, cw, ch)], # 7: Pecio dragon skull, reefs & waterline foam
		[app_pecio,          Rect2i(430, 400, cw, ch)], # 8: Pecio hull waterline & reflection + HUD bar
	]
	for sp_i in specs:
		var src_im: Image = sp_i[0]
		var rc: Rect2i = sp_i[1]
		if src_im != null:
			micro_crops.append(src_im.get_region(rc))
	var micro_sheet := _make_grid(micro_crops, 3, 3, cw, ch, 6)
	micro_sheet.save_png(out_dir.path_join("sheet_micro_9_closeups_1to1.png"))

	# HUD strip comparison crop (bottom 96px of all 3 approach shots!)
	var hud_crops: Array[Image] = [
		app_ret.get_region(Rect2i(0, 624, 1280, 96)),
		app_playa.get_region(Rect2i(0, 624, 1280, 96)),
		app_pecio.get_region(Rect2i(0, 624, 1280, 96)),
	]
	var hud_sheet := _make_grid(hud_crops, 1, 3, 1280, 96, 4)
	hud_sheet.save_png(out_dir.path_join("sheet_micro_hud_prompts.png"))

	print("AUDIT_R1_EVERY_500M_DONE out=", out_dir)
	quit(0)
