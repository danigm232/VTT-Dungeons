extends SceneTree
## Travel System 2D V3 Bloque 3/4 — Isolated-Variable & Full Showcase 1920x1080 Forward+ Capture Suite.
## Captures:
##  A) Isolated Time-of-Day Matrix at EXACT same camera (P1.3 km 6.0, Clear, paused)
##  B) Isolated Weather Matrix at EXACT same camera (P1.3 km 6.0, Noon 13:00, paused)
##  C) Night Lighting Showcase (Night+Storm, Night Campfire+Lantern P1.2, Night Biolum Pleamar B1, Night Boat Lantern)
##  D) Exact Bloque 2 -> Bloque 3 Comparable Shots (P1.1..P1.4, Dawn, Night+Storm, Return, Hot Springs Hidden vs Spotted, Boat Day/Night, Pecio)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var qa_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b3/qa")
	DirAccess.make_dir_recursive_absolute(qa_dir)

	var pres: TravelPresentation = ctrl.get("presentation")
	var enc: TravelEncounter = ctrl.get("encounter_ctrl")
	var pers: TravelPersistence = ctrl.get("persistence")
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")
	var prog: TravelProgress = ctrl.get("progress")
	var clock: TravelClock = ctrl.get("clock")
	var weather: TravelWeather = ctrl.get("weather")
	var rules: TravelRules5e = ctrl.get("rules")
	var env: TravelEnvironment = ctrl.get("environment")
	var cam: Camera2D = ctrl.get("main_camera")

	var manifest := []

	var capture := func(fname: String, label: String, hide_ui: bool = true, settle_frames: int = 16) -> void:
		if ui:
			ui.visible = not hide_ui
		if dm:
			dm.visible = false
		for _f in range(settle_frames):
			ctrl._process(0.05)
			await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		var img := root.get_texture().get_image()
		var out_path := qa_dir.path_join(fname)
		img.save_png(out_path)
		# Measure upper-sky average brightness to mathematically verify dark night sky/clouds
		var sky_sum := 0.0
		var sky_cnt := 0
		for sy in range(40, 260, 12):
			for sx in range(160, 1760, 32):
				var px := img.get_pixel(sx, sy)
				sky_sum += px.r * 0.299 + px.g * 0.587 + px.b * 0.114
				sky_cnt += 1
		var avg_sky_luma := sky_sum / maxf(1.0, float(sky_cnt))
		manifest.append({
			"file": fname,
			"label": label,
			"route": ctrl.get("route").id if ctrl.get("route") else "",
			"km": snappedf(prog.outbound_km, 0.01),
			"hour": snappedf(clock.get_hour_float(), 0.02),
			"weather": TravelTypes.weather_to_string(weather.current_kind),
			"cam_x": snappedf(cam.position.x, 0.5) if cam else 0.0,
			"cam_y": snappedf(cam.position.y, 0.5) if cam else 0.0,
			"zoom": snappedf(cam.zoom.x, 0.001) if cam else 1.0,
			"avg_sky_luma": snappedf(avg_sky_luma, 0.001),
		})
		print("B3_QA_SAVED=%s sky_luma=%.3f cam=(%.1f,%.1f)" % [fname, avg_sky_luma, cam.position.x, cam.position.y])

	# ==========================================================================
	# MATRIX A: ISOLATED TIME-OF-DAY (EXACT SAME CAMERA: P1.3 km 6.0, Clear, Paused!)
	# ==========================================================================
	ctrl.call("setup_session", {
		"route_id": "P1", "direction": "outbound", "resume_km": 6.0,
		"clock_seconds": int(13.0 * 3600.0), "weather": "clear", "tide_override": "auto",
	})
	if pres: pres.skip_active()
	prog.paused = true
	rules.extinguish_torches()
	# Settle camera once so every time-of-day shot shares the EXACT camera rect!
	for _s in range(28):
		ctrl._process(0.05)
		await process_frame

	var time_shots := [
		["b3_time_dawn.png",           "Amanecer (06:10 · Despejado)",              6.16, false],
		["b3_time_morning.png",        "Mañana (09:30 · Despejado)",                9.50, false],
		["b3_time_noon.png",           "Mediodía (13:00 · Despejado)",             13.00, false],
		["b3_time_afternoon.png",      "Tarde (16:45 · Despejado)",                16.75, false],
		["b3_time_sunset.png",         "Atardecer (19:05 · Despejado)",            19.08, false],
		["b3_time_night_no_torch.png", "Noche sin antorcha (22:30 · Despejado)",   22.50, false],
		["b3_time_night_torch.png",    "Noche con antorcha (22:30 · Despejado)",   22.50, true],
	]
	for ts in time_shots:
		clock.set_clock(int(float(ts[2]) * 3600.0), 1)
		weather.set_weather("clear", true)
		weather.rainbow_strength = 0.0
		if bool(ts[3]):
			rules.light_torch(1, 60.0)
		else:
			rules.extinguish_torches()
		await capture.call(String(ts[0]), String(ts[1]), true, 8)

	# ==========================================================================
	# MATRIX B: ISOLATED WEATHER (EXACT SAME CAMERA: P1.3 km 6.0, Noon 13:00, Paused!)
	# ==========================================================================
	clock.set_clock(int(13.0 * 3600.0), 1)
	rules.extinguish_torches()
	var wx_shots := [
		["b3_wx_clear.png",           "Clima Despejado (13:00)",           "clear",  false, false, false],
		["b3_wx_breeze.png",          "Clima Brisa + Ráfaga (13:00)",      "breeze", true,  false, false],
		["b3_wx_mist.png",            "Clima Niebla multicapa (13:00)",    "mist",   false, false, false],
		["b3_wx_rain.png",            "Clima Lluvia + Charcos (13:00)",    "rain",   false, false, false],
		["b3_wx_storm.png",           "Clima Tormenta (13:00)",            "storm",  true,  false, false],
		["b3_wx_storm_lightning.png", "Tormenta con Relámpago (13:00)",    "storm",  true,  true,  false],
		["b3_wx_postrain_rainbow.png","Post-lluvia con Arcoíris (16:20)",  "clear",  false, false, true],
	]
	for ws in wx_shots:
		clock.set_clock(int((16.33 if bool(ws[5]) else 13.0) * 3600.0), 1)
		weather.set_weather(String(ws[2]), true)
		weather.rainbow_strength = 0.92 if bool(ws[5]) else 0.0
		if bool(ws[3]):
			weather.trigger_wind_gust(1.0)
		# Let particles populate fully during settle frames
		for _pf in range(26):
			ctrl._process(0.04)
			await process_frame
		if bool(ws[4]):
			weather.trigger_lightning_now(1.0)
			ctrl._process(0.016)
			await process_frame
			await capture.call(String(ws[0]), String(ws[1]), true, 1)
		else:
			await capture.call(String(ws[0]), String(ws[1]), true, 6)

	# Night + Storm at same P1.3 camera (with torch ON)
	clock.set_clock(int(22.5 * 3600.0), 1)
	weather.set_weather("storm", true)
	weather.rainbow_strength = 0.0
	rules.light_torch(1, 60.0)
	for _ns in range(24):
		ctrl._process(0.04)
		await process_frame
	await capture.call("b3_night_storm_p1_3.png", "Noche + Tormenta + Antorcha (22:30)", true, 4)

	# ==========================================================================
	# MATRIX C: NIGHT LIGHTING & BIOME SPECIFICS (Campfire, Lanterns, Pleamar B1, Living World)
	# ==========================================================================
	# Night Campfire & Forest Fireflies (P1.2 km 2.95)
	ctrl.call("setup_session", {
		"route_id": "P1", "direction": "outbound", "resume_km": 2.95,
		"clock_seconds": int(22.25 * 3600.0), "weather": "clear", "tide_override": "auto",
	})
	if pres: pres.skip_active()
	prog.paused = true
	rules.light_torch(1, 60.0)
	await capture.call("b3_night_camp_p1_2.png", "P1.2 Campamento nocturno · Hoguera + Farol + Luciérnagas", true, 24)

	# Night Pleamar B1 Bioluminescent Cavern + Switchback Lantern (P1.4 km 9.65)
	ctrl.call("setup_session", {
		"route_id": "P1", "direction": "outbound", "resume_km": 9.65,
		"clock_seconds": int(22.25 * 3600.0), "weather": "clear", "tide_override": "auto",
	})
	if pres: pres.skip_active()
	prog.paused = true
	rules.light_torch(1, 60.0)
	await capture.call("b3_night_pleamar_b1_p1_4.png", "P1.4 Pleamar B1 nocturno · Bioluminiscencia + Farol", true, 24)

	# Living World Micro-Event Bird Flock over P1.3 Afternoon
	ctrl.call("setup_session", {
		"route_id": "P1", "direction": "outbound", "resume_km": 6.0,
		"clock_seconds": int(16.5 * 3600.0), "weather": "breeze", "tide_override": "auto",
	})
	if pres: pres.skip_active()
	prog.paused = true
	rules.extinguish_torches()
	for _lw in range(18):
		ctrl._process(0.04)
		await process_frame
	if env and env.living_world:
		env.living_world.trigger_micro_event("micro_bird_flock", cam.position, prog.current_segment, weather, false)
	await capture.call("b3_living_bird_flock_p1_3.png", "P1.3 Mundo vivo · Bandada de aves + Rayos crepusculares", true, 12)

	# ==========================================================================
	# MATRIX D: EXACT BLOQUE 2 -> BLOQUE 3 COMPARABLE SHOTS (HUD ON, Exact same km/hour/weather!)
	# ==========================================================================
	var b2_compare_shots := [
		["qa_seg_P1_1.png",          "P1.1 Salida del Retiro (09:30)",         "P1", "outbound", 0.50,  9.5, "clear",  "auto", false],
		["qa_seg_P1_2.png",          "P1.2 Pinar y Campamento (11:00)",        "P1", "outbound", 2.90, 11.0, "breeze", "auto", false],
		["qa_seg_P1_3.png",          "P1.3 Gran Mirador (13:00)",              "P1", "outbound", 6.00, 13.0, "clear",  "auto", false],
		["qa_seg_P1_4.png",          "P1.4 Escaleras 60m y B1 (17:48)",        "P1", "outbound", 9.60, 17.8, "clear",  "auto", false],
		["qa_state_p1_dawn.png",     "P1.3 Amanecer (06:12)",                  "P1", "outbound", 6.00,  6.2, "clear",  "auto", false],
		["qa_state_p1_night_storm.png","P1.3 Noche y Tormenta (22:30)",        "P1", "outbound", 6.00, 22.5, "storm",  "auto", true],
		["qa_dir_p1_return_stairs.png","P1.4 Regreso ascendiendo (17:48)",     "P1", "return",   9.60, 17.8, "clear",  "auto", false],
		["qa_p1_return_homecoming.png","P1.1 Regreso al Retiro (17:30)",       "P1", "return",   0.65, 17.5, "clear",  "auto", false],
		["qa_seg_P2_3.png",          "P2.3 Aguas Termales + Vapor (15:00)",    "P2", "outbound", 6.00, 15.0, "clear",  "low",  false],
		["qa_seg_P3_2.png",          "P3.2 Bote costero día (11:30)",          "P3", "outbound", 2.60, 11.5, "breeze", "low",  false],
		["qa_p3_boat_night_lantern.png","P3.1 Bote nocturno con farol (22:15)","P3", "return",   0.60, 22.25,"clear",  "low",  false],
		["qa_seg_R1_4.png",          "R1.4 Pecio Rosa de los Vientos (17:12)", "R1", "outbound", 3.68, 17.2, "mist",   "auto", false],
	]
	for cs in b2_compare_shots:
		pers.set_rowboat_location("retiro_pier", "")
		pers.set_pecio_narrative_state("discovered_intact", 1)
		ctrl.call("setup_session", {
			"route_id": cs[2], "direction": cs[3], "resume_km": float(cs[4]),
			"clock_seconds": int(float(cs[5]) * 3600.0), "weather": cs[6], "tide_override": cs[7],
			"world_state": pers.to_dict(),
		})
		if pres: pres.skip_active()
		prog.paused = true
		if bool(cs[8]):
			rules.light_torch(1, 60.0)
		else:
			rules.extinguish_torches()
		await capture.call(String(cs[0]), String(cs[1]), false, 20)

	# Non-spoiler vs Revealed Fume Drakes encounter staging (P2.3 Hot Springs)
	pers.hot_springs_state["drakes_status"] = "hidden"
	pers.hot_springs_state["drakes_alive"] = 3
	ctrl.call("setup_session", {
		"route_id": "P2", "direction": "outbound", "resume_km": 6.0,
		"clock_seconds": int(14.5 * 3600.0), "weather": "clear", "tide_override": "low",
		"world_state": pers.to_dict(),
	})
	if pres: pres.skip_active()
	enc.trigger_event(ctrl, "enc_hot_springs_stir")
	await capture.call("b3_enc_drakes_hidden.png", "Encuentro Aguas Termales · Dracos ocultos (sin spoiler)", false, 18)
	enc.resolve_action(ctrl, "spot_perception", 18)
	await capture.call("b3_enc_drakes_spotted.png", "Encuentro Aguas Termales · Dracos revelados + integración luz", false, 18)
	enc.clear_active_encounter()

	# Save JSON manifest
	var mf := FileAccess.open(qa_dir.path_join("capture_manifest_b3.json"), FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify({"captures": manifest}, "  "))
		mf.close()
	print("B3_QA_COMPLETE count=%d" % manifest.size())
	quit(0)
