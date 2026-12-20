extends SceneTree
## CORRECCIÓN 03 — Forward+ Visual Verification of 6-Plane Retiro del Dragón Depth Parallax & 2.5D Z-Depth Shader.
## Captures full 1280x720 scenes + 3-angle pan comparison + close-up crops (Temple/Forest, Waterfall/Trail, Pier/Reefs)
## + Night off-center EmissiveOverlay lock + Sunset/Mist Retiro approach.

const TravelStageScene := preload("res://scenes/travel_stage.tscn")
const OUT_DIR := "c:/Users/User/Desktop/Dungeons/tmp/exp01-r1/output/correccion-03/verify"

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

func _set_state(ctrl: Node2D, km: float, clock_sec: int, weather_name: String, heading_deg: float = 0.0, depth_norm: float = 0.0) -> void:
	ctrl.clock.set_clock(clock_sec, 1)
	ctrl.weather.set_weather(weather_name, true)
	var px: float = float(ctrl.call("get_route_px_per_km"))
	var wx: float = km * px
	var nav: MaritimePerspective25D = ctrl.maritime_nav
	var cam: Camera2D = ctrl.main_camera
	var veh: TravelVehicle = ctrl.vehicle_node
	var env: TravelEnvironment = ctrl.environment
	ctrl.progress.jump_to_outbound_km(clampf(km, 0.0, 4.0))
	for mid in ctrl.actor_states:
		var st: Dictionary = ctrl.actor_states[mid]
		st["outbound_km"] = clampf(km, 0.0, 4.0)
		st["world_x"] = wx
	ctrl.boat_facing = TravelTypes.Direction.OUTBOUND
	if depth_norm > 0.01 or absf(heading_deg) > 1.0:
		nav.set_explicit_pose("retiro_pier", heading_deg, depth_norm, TravelTypes.Direction.OUTBOUND)
	else:
		nav.set_explicit_pose("", 0.0, 0.0, TravelTypes.Direction.OUTBOUND)
	cam.zoom = Vector2.ONE
	cam.position = Vector2(wx, env.get_recommended_camera_y(wx))
	var seg: TravelSegment = ctrl.progress.current_segment
	for _step in range(4):
		var bproj: Dictionary = nav.compute_boat_projection(wx, ctrl.tide.water_height_norm)
		env.update_maritime_25d_projections(nav, wx)
		var vis_env: Dictionary = env.update_visuals(0.016, cam.position, seg, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
		veh.update_vessel(Vector2(wx, 0.0), TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.016, vis_env, 0.25, bproj)
		await process_frame

func _log_rig(tag: String, env: TravelEnvironment, cam_x: float) -> void:
	var names := ["RetiroInteriorMountains", "RetiroBackForest", "RetiroMidSlopes", "RetiroMaritimeSanctuary", "RetiroPierOrigin", "RetiroNearCoastalRocks"]
	var parts: Array[String] = ["cam_x=%.1f" % cam_x]
	for nm in names:
		var n := env.trail_backdrop_container.get_node_or_null(nm)
		if n == null:
			n = env.props_container.get_node_or_null(nm)
		if n is Sprite2D:
			var sp := n as Sprite2D
			parts.append("%s.x=%.1f(sc=%.2f)" % [nm.replace("Retiro", ""), sp.position.x, sp.scale.x])
	var uv_p := float(env._retiro_depth_mat.get_shader_parameter("cam_parallax_uv")) if env._retiro_depth_mat != null else 0.0
	parts.append("d4_uv=%.4f" % uv_p)
	print("RIG_STATE[%s] %s" % [tag, " | ".join(parts)])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	root.size = Vector2i(1280, 720)
	var stage := TravelStageScene.instantiate()
	root.add_child(stage)
	current_scene = stage
	await _wait_render(4)

	var ctrl := stage as Node2D
	ctrl.setup_session({
		"route_id": "R1",
		"direction": "outbound",
		"clock_seconds": 43800,
		"weather": "clear",
		"role": "projector",
		"expedition_manual": true,
	})
	if ctrl.ui_node and is_instance_valid(ctrl.ui_node):
		ctrl.ui_node.visible = false
	await _wait_render(4)
	ctrl.set_process(false)

	# 1. Daylight 3-Angle Lateral Pan (West km=-0.04, Center km=0.22, East km=0.58)
	await _set_state(ctrl, -0.04, 43800, "clear")
	_log_rig("PAN_WEST", ctrl.environment, ctrl.main_camera.position.x)
	var img_west := await _snap()

	await _set_state(ctrl, 0.22, 43800, "clear")
	_log_rig("PAN_CENTER", ctrl.environment, ctrl.main_camera.position.x)
	var img_center := await _snap()
	img_center.save_png(OUT_DIR.path_join("scene_01_retiro_day_center.png"))

	await _set_state(ctrl, 0.58, 43800, "clear")
	_log_rig("PAN_EAST", ctrl.environment, ctrl.main_camera.position.x)
	var img_east := await _snap()
	img_east.save_png(OUT_DIR.path_join("scene_02_retiro_day_east_pan.png"))

	# Build stacked 3-angle pan comparison sheet (y=120..580 showing mountains -> temple -> pier -> rocks -> boat)
	var band_h := 460
	var pan_sheet := Image.create(1280, band_h * 3 + 8, false, Image.FORMAT_RGBA8)
	pan_sheet.fill(Color(0.08, 0.11, 0.15, 1.0))
	pan_sheet.blit_rect(img_west, Rect2i(0, 120, 1280, band_h), Vector2i(0, 0))
	pan_sheet.blit_rect(img_center, Rect2i(0, 120, 1280, band_h), Vector2i(0, band_h + 4))
	pan_sheet.blit_rect(img_east, Rect2i(0, 120, 1280, band_h), Vector2i(0, band_h * 2 + 8))
	pan_sheet.save_png(OUT_DIR.path_join("sheet_01_retiro_pan_3angles.png"))

	# Build zoomed close-up comparison sheet: West Pan vs East Pan centered on D4 Retiro!
	var d4_w := (ctrl.environment.trail_backdrop_container.get_node_or_null("RetiroMaritimeSanctuary") as Sprite2D)
	var px: float = float(ctrl.call("get_route_px_per_km"))
	var rx_w := int(640.0 + (317.0 - (-0.04 * px)))
	var rx_e := int(640.0 + (317.0 - (0.58 * px)))
	var cw := 440
	var ch := 240
	var closeup := Image.create(cw * 2 + 12, ch * 3 + 16, false, Image.FORMAT_RGBA8)
	closeup.fill(Color(0.06, 0.08, 0.12, 1.0))
	# Row 0: Temple A5 + Back Forest D2 + Stairs
	# Row 1: Waterfall + Coastal Trail D3 + Beach
	# Row 2: Pier D5 + Breakwater Rocks D6 + Beach
	var rows := [
		[-100, 195],
		[-300, 265],
		[-160, 330],
	]
	for ri in range(rows.size()):
		var dx_off := int(rows[ri][0])
		var y0 := int(rows[ri][1])
		var xw := clampi(rx_w + dx_off - cw / 2, 0, 1280 - cw)
		var xe := clampi(rx_e + dx_off - cw / 2, 0, 1280 - cw)
		closeup.blit_rect(img_west, Rect2i(xw, y0, cw, ch), Vector2i(0, ri * (ch + 8)))
		closeup.blit_rect(img_east, Rect2i(xe, y0, cw, ch), Vector2i(cw + 12, ri * (ch + 8)))
	closeup.save_png(OUT_DIR.path_join("sheet_02_retiro_closeups_parallax.png"))
	if d4_w != null:
		print("D4_EMISSIVE_NODE=", d4_w.get_node_or_null("EmissiveOverlay") != null)

	# 2. Night off-center pan (km = 0.44, 22:30) -> verifies pixel-locked EmissiveOverlay + nocturnal 6-plane coherence!
	await _set_state(ctrl, 0.44, 81000, "clear")
	_log_rig("NIGHT_PAN", ctrl.environment, ctrl.main_camera.position.x)
	var img_night := await _snap()
	img_night.save_png(OUT_DIR.path_join("scene_03_retiro_night_pan.png"))

	# 3. Dusk + Coastal Mist + 90 deg approach toward Retiro Pier (depth = 52%) -> verifies Corrección 01 & 02 intact!
	await _set_state(ctrl, 0.22, 67800, "mist", 90.0, 0.52)
	_log_rig("DUSK_APPROACH", ctrl.environment, ctrl.main_camera.position.x)
	var img_dusk := await _snap()
	img_dusk.save_png(OUT_DIR.path_join("scene_04_retiro_dusk_fog_approach.png"))

	print("VERIFY_CORRECCION_03_DONE out=", OUT_DIR)
	quit(0)
