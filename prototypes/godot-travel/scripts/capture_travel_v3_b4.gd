extends SceneTree
## Comprehensive 1920x1080 Forward+ GPU QA Capture Suite for Travel System 2D V3 — Bloque 4/4 V2.
## Captures:
##  - All 3D<->2D Continuity Showcases (Retiro land/sea day/sunset/night/storm, Pecio R1.2/R1.3/R1.4 clear/mist/ghost/vanished,
##    Pleamar B1 unified across P1.4/P2.4/P3.4 + P2.4 low-tide vs high-tide submerged walkway, Hot Springs P2.3/P3.3/night/encounter)
##  - Complete 16-segment gallery including 3 distinct compositions per P1 segment (entrance, center, exit)
##  - Spanish minimal HUD, expanded HUD, cinematic no-HUD, and 8-section DM Panel captures
##  - Exact-frame comparison shots matching B3/V2 coordinates for click-to-overlay Before/After report!

func _initialize() -> void:
	_run.call_deferred()

func _snap(out_dir: String, fname: String, records: Array, meta: Dictionary) -> void:
	for _i in range(4):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img := root.get_texture().get_image()
	var full := out_dir.path_join(fname)
	img.save_png(full)
	var rec := meta.duplicate(true)
	rec["file"] = fname
	rec["width"] = img.get_width()
	rec["height"] = img.get_height()
	records.append(rec)
	print("CAPTURED_B4=", fname)

func _setup_shot(ctrl: Node, cfg: Dictionary, hud_mode: String = "nohud", dm_open: bool = false, pecio_state: String = "discovered_intact", trigger_enc: String = "") -> Dictionary:
	ctrl.call("setup_session", cfg)
	var w_obj = ctrl.get("weather")
	if w_obj != null:
		w_obj.rainbow_strength = 0.0
	var pres = ctrl.get("presentation")
	if pres:
		pres.skip_active()
	if not pecio_state.is_empty() and String(cfg.get("route_id", "")) == "R1":
		ctrl.call("apply_dm_command", {"action": "set_pecio_state", "value": pecio_state})
	if not trigger_enc.is_empty():
		ctrl.call("apply_dm_command", {"action": "trigger_event", "value": trigger_enc})
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")
	if ui:
		if hud_mode == "nohud":
			ui.set_projector_clean_mode(true)
			ui.set_hud_visible(false)
			if ui.event_panel:
				ui.event_panel.visible = false
		elif hud_mode == "minimal":
			ui.set_projector_clean_mode(true)
			ui.set_hud_visible(true)
			ui.set_details_expanded(false)
		elif hud_mode == "expanded":
			ui.set_projector_clean_mode(false)
			ui.set_hud_visible(true)
			ui.set_details_expanded(true)
	if dm:
		dm.visible = dm_open
	# Freeze walk pause so shot stays strictly deterministic at exact km
	var prog = ctrl.get("progress")
	if prog:
		prog.paused = true
	for _f in range(5):
		await process_frame
	if ui and hud_mode == "nohud" and ui.event_panel:
		ui.event_panel.visible = false
	var snap: Dictionary = ctrl.call("export_snapshot")
	return {
		"route": String(snap.get("route_id", "")),
		"segment": String(snap.get("segment_id", "")),
		"segment_name": String(snap.get("segment_name", "")),
		"direction": String(snap.get("direction", "outbound")),
		"km": snappedf(float(snap.get("outbound_km", 0.0)), 0.02),
		"clock": String(snap.get("clock_hhmm", "")),
		"phase": String(snap.get("day_phase", "")),
		"weather": TravelUI.weather_label_es(String(snap.get("weather", {}).get("weather_str", "clear"))),
		"tide": String(snap.get("tide", {}).get("label", "")),
		"hud_mode": hud_mode,
		"dm_open": dm_open,
		"pecio_state": pecio_state if String(cfg.get("route_id", "")) == "R1" else "",
	}

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var out_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b4/qa")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var records: Array = []

	# === A. 3D<->2D CONTINUITY & LANDMARK SHOWCASES (CLEAN NO-HUD 1080p) ===
	var m: Dictionary
	# 1. Retiro Terrestrial (day, sunset, night homecoming + emissive, storm)
	m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "outbound", "resume_km": 0.30, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_retiro_land_day_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "outbound", "resume_km": 0.30, "clock_seconds": 19 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_retiro_land_sunset_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "return", "resume_km": 0.30, "clock_seconds": 22 * 3600 + 1800, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_retiro_land_night_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "outbound", "resume_km": 0.30, "clock_seconds": 14 * 3600 + 1800, "weather": "storm"}, "nohud")
	await _snap(out_dir, "b4_retiro_land_storm_nohud.png", records, m)

	# 2. Retiro Maritime (day departure + night homecoming with glowing windows & 3D pier)
	m = await _setup_shot(ctrl, {"route_id": "P3", "direction": "outbound", "resume_km": 0.32, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_retiro_sea_day_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P3", "direction": "return", "resume_km": 0.32, "clock_seconds": 22 * 3600 + 1800, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_retiro_sea_night_nohud.png", records, m)

	# 3. Pecio Rosa de los Vientos + Clyssavar Dragon Bones (progressive R1.2 -> R1.3 -> R1.4 + clear/mist/ghost/vanished)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 1.65, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_pecio_r1_2_debris_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 2.14, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_pecio_r1_3_bones_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 3.55, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud", false, "discovered_intact")
	await _snap(out_dir, "b4_pecio_r1_4_clear_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 3.55, "clock_seconds": 15 * 3600, "weather": "mist"}, "nohud", false, "discovered_intact")
	await _snap(out_dir, "b4_pecio_r1_4_mist_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 3.55, "clock_seconds": 15 * 3600, "weather": "mist"}, "nohud", false, "curse_broken_mist")
	await _snap(out_dir, "b4_pecio_r1_4_curse_broken_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 3.55, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud", false, "vanished_forever")
	await _snap(out_dir, "b4_pecio_r1_4_vanished_nohud.png", records, m)

	# 4. Cuevas de Pleamar B1 Unified (P1.4, P2.4 low/high submerged walkway, P3.4 boat, night biolum)
	m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "outbound", "resume_km": 9.88, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_pleamar_p1_4_b1_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 9.55, "clock_seconds": 13 * 3600, "weather": "clear", "tide_override": "low"}, "nohud")
	await _snap(out_dir, "b4_pleamar_p2_4_lowtide_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 9.55, "clock_seconds": 13 * 3600, "weather": "breeze", "tide_override": "high"}, "nohud")
	await _snap(out_dir, "b4_pleamar_p2_4_hightide_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P3", "direction": "outbound", "resume_km": 7.02, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_pleamar_p3_4_boat_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 9.90, "clock_seconds": 22 * 3600 + 1800, "weather": "clear", "tide_override": "low"}, "nohud")
	await _snap(out_dir, "b4_pleamar_b1_night_nohud.png", records, m)

	# 5. Aguas Termales Shared Cove (P2.3 land day/night, P3.3 sea, encounter active)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 6.18, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_hotsprings_p2_3_day_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 6.18, "clock_seconds": 22 * 3600 + 1800, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_hotsprings_p2_3_night_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P3", "direction": "outbound", "resume_km": 4.28, "clock_seconds": 13 * 3600, "weather": "clear"}, "nohud")
	await _snap(out_dir, "b4_hotsprings_p3_3_sea_nohud.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 6.18, "clock_seconds": 14 * 3600, "weather": "clear"}, "minimal", false, "", "enc_hot_springs_stir")
	await _snap(out_dir, "b4_hotsprings_encounter_hud.png", records, m)

	# === B. FULL 16-SEGMENT GALLERY (>= 3 COMPOSITIONS PER P1 SEGMENT + B3-COMPARABLE FRAMES!) ===
	var p1_gallery := [
		["b4_p1_1_a_exit.png",     0.35, "minimal"],
		["b4_p1_1_b_signpost.png", 0.80, "nohud"],
		["b4_p1_1_c_woods.png",    1.30, "nohud"],
		["b4_p1_2_a_entry.png",    1.85, "nohud"],
		["b4_p1_2_b_camp.png",     2.95, "minimal"],
		["b4_p1_2_c_climb.png",    4.10, "nohud"],
		["b4_p1_3_a_cairn.png",    5.30, "nohud"],
		["b4_p1_3_b_mirador.png",  6.00, "minimal"],
		["b4_p1_3_c_arch.png",     7.12, "nohud"],
		["b4_p1_4_a_stairs.png",   8.15, "nohud"],
		["b4_p1_4_b_descent.png",  9.15, "nohud"],
		["b4_p1_4_c_b1.png",       9.85, "minimal"],
	]
	for item in p1_gallery:
		m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "outbound", "resume_km": float(item[1]), "clock_seconds": 13 * 3600, "weather": "clear"}, String(item[2]))
		await _snap(out_dir, String(item[0]), records, m)

	# P2, P3, R1 remaining segment gallery shots (with minimal Spanish HUD)
	var other_segs := [
		["b4_seg_P2_1.png", "P2", 0.45, "low"],
		["b4_seg_P2_2.png", "P2", 3.05, "low"],
		["b4_seg_P2_3.png", "P2", 6.18, "low"],
		["b4_seg_P2_4.png", "P2", 9.65, "low"],
		["b4_seg_P3_1.png", "P3", 0.35, "low"],
		["b4_seg_P3_2.png", "P3", 2.40, "low"],
		["b4_seg_P3_3.png", "P3", 4.28, "low"],
		["b4_seg_P3_4.png", "P3", 7.00, "low"],
		["b4_seg_R1_1.png", "R1", 0.35, "low"],
		["b4_seg_R1_2.png", "R1", 1.55, "low"],
		["b4_seg_R1_3.png", "R1", 2.55, "low"],
		["b4_seg_R1_4.png", "R1", 3.55, "low"],
	]
	for os in other_segs:
		m = await _setup_shot(ctrl, {"route_id": String(os[1]), "direction": "outbound", "resume_km": float(os[2]), "clock_seconds": 13 * 3600, "weather": "clear", "tide_override": String(os[3])}, "minimal")
		await _snap(out_dir, String(os[0]), records, m)

	# === C. SPANISH HUD & 8-SECTION DM PANEL SHOWCASES ===
	m = await _setup_shot(ctrl, {"route_id": "P1", "direction": "outbound", "resume_km": 6.00, "clock_seconds": 16 * 3600 + 30 * 60, "weather": "breeze"}, "minimal", false)
	await _snap(out_dir, "b4_hud_minimal_es.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "P2", "direction": "outbound", "resume_km": 6.18, "clock_seconds": 16 * 3600 + 30 * 60, "weather": "breeze", "tide_override": "rising"}, "expanded", false)
	await _snap(out_dir, "b4_hud_expanded_es.png", records, m)
	m = await _setup_shot(ctrl, {"route_id": "R1", "direction": "outbound", "resume_km": 3.55, "clock_seconds": 13 * 3600, "weather": "clear"}, "minimal", true)
	await _snap(out_dir, "b4_dm_panel_8sections.png", records, m)

	# Write metadata manifest
	var mf := FileAccess.open(out_dir.path_join("capture_manifest.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify({"generated_at": Time.get_datetime_string_from_system(), "total": records.size(), "captures": records}, "\t"))
	mf.close()
	print("CAPTURE_B4_ALL_DONE count=", records.size())
	quit(0)
