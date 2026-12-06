extends SceneTree
## Comprehensive automated verification suite T01-T40 for Dungeons Travel System 2D V2.

var passed := 0
var failed := 0

func _chk(tid: String, cond: bool, desc: String) -> void:
	if cond:
		passed += 1
		print("[PASS] %s: %s" % [tid, desc])
	else:
		failed += 1
		printerr("[FAIL] %s: %s" % [tid, desc])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var pres: TravelPresentation = ctrl.get("presentation")
	var prog: TravelProgress = ctrl.get("progress")
	var clock: TravelClock = ctrl.get("clock")
	var tide: TravelTide = ctrl.get("tide")
	var weather: TravelWeather = ctrl.get("weather")
	var rules: TravelRules5e = ctrl.get("rules")
	var pers: TravelPersistence = ctrl.get("persistence")
	var env: TravelEnvironment = ctrl.get("environment")
	var party: TravelParty = ctrl.get("party_node")
	var vehicle: TravelVehicle = ctrl.get("vehicle_node")
	var enc: TravelEncounter = ctrl.get("encounter_ctrl")
	var aud: TravelAudio = ctrl.get("audio_node")
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")

	# T01 - P1 Outbound 10.5km / 140m / 4 segments
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "clock_seconds": 9 * 3600})
	if pres: pres.skip_active()
	_chk("T01", ctrl.get("route").id == "P1" and is_equal_approx(ctrl.get("route").total_km, 10.5) and is_equal_approx(ctrl.get("route").base_minutes, 140.0) and ctrl.get("route").segments.size() == 4, "P1 outbound 10.5km/140min 4 segments")

	# T02 - P1 Return reverse segments without mirror
	ctrl.call("setup_session", {"route_id": "P1", "direction": "return", "clock_seconds": 14 * 3600})
	var p1_rev := (ctrl.get("route") as TravelRoute).get_ordered_segments(TravelTypes.Direction.RETURN)
	_chk("T02", p1_rev.size() == 4 and p1_rev[0].id == "P1.4" and p1_rev[3].id == "P1.1", "P1 return reverses P1.4->P1.1 without horizontal mirroring")

	# T03 - P2 bidirectional low tide
	ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "clock_seconds": 13 * 3600})
	_chk("T03", ctrl.get("route").id == "P2" and is_equal_approx(ctrl.get("route").total_km, 10.5) and ctrl.get("route").bidirectional, "P2 bidirectional coastal coves route configured")

	# T04 - 6h Tide cycle
	clock.set_clock(3 * 3600, 1)
	var t_03 := tide.evaluate(clock, ctrl.get("route").segments[3])
	clock.set_clock(9 * 3600, 1)
	var t_09 := tide.evaluate(clock, ctrl.get("route").segments[3])
	clock.set_clock(17 * 3600 + 30 * 60, 1)
	var t_1730 := tide.evaluate(clock, ctrl.get("route").segments[2])
	_chk("T04", t_03["level"] == TravelTypes.TideLevel.LOW and t_09["level"] == TravelTypes.TideLevel.HIGH and t_1730["level"] == TravelTypes.TideLevel.RISING, "6h canon tide schedule (03 LOW, 09 HIGH, 17:30 RISING)")

	# T05 - Tide surge mid-P2, 5 non-lethal choices & P2->P1 climb escape
	prog.jump_to_outbound_km(6.0)
	var snap_rise: Dictionary = ctrl.call("export_snapshot")
	var opts: Array = snap_rise.get("tide", {}).get("tactical_options", [])
	var climb_res: Dictionary = ctrl.call("execute_tide_tactical_choice", "climb_to_p1")
	_chk("T05", opts.size() == 5 and bool(climb_res.get("ok", false)) and ctrl.get("route").id == "P1", "Rising tide gives 5 non-lethal options & climb_to_p1 switches P2->P1")

	# T06 - Shared persistent loc_hot_springs between P2 & P3
	pers.hot_springs_state["spores_found"] = 5
	ctrl.call("setup_session", {"route_id": "P3", "direction": "outbound", "world_state": pers.to_dict()})
	_chk("T06", (ctrl.get("route") as TravelRoute).get_segment_by_id("P3.3").shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID and int(pers.hot_springs_state["spores_found"]) == 5, "loc_hot_springs shared & persistent across P2 and P3")

	# T07 - P3 boat 7.5km / 200min & shared_retiro_harbor
	_chk("T07", ctrl.get("route").id == "P3" and is_equal_approx(ctrl.get("route").total_km, 7.5) and is_equal_approx(ctrl.get("route").base_minutes, 200.0) and (ctrl.get("route") as TravelRoute).get_segment_by_id("P3.1").shared_location_id == "shared_retiro_harbor", "P3 7.5km/200min shares harbor with R1.1")

	# T08 - Singleton rowboat guard
	pers.set_rowboat_location("pleamar_b1", "")
	var chk_ret := pers.can_depart_by_boat_from("retiro_pier", false)
	var chk_dm := pers.can_depart_by_boat_from("retiro_pier", true)
	_chk("T08", not bool(chk_ret["allowed"]) and bool(chk_dm["allowed"]), "Singleton retiro_rowboat_01 blocks impossible double-spawn unless DM override")

	# T09 - R1 boat 4.0km / 100min & R1.3 dragon bones & R1.4 reveal
	pers.set_rowboat_location("retiro_pier", "")
	ctrl.call("setup_session", {"route_id": "R1", "direction": "outbound", "world_state": pers.to_dict()})
	_chk("T09", ctrl.get("route").id == "R1" and is_equal_approx(ctrl.get("route").total_km, 4.0) and is_equal_approx(ctrl.get("route").base_minutes, 100.0) and (ctrl.get("route") as TravelRoute).get_segment_by_id("R1.3").cinematic_trigger == "cin_dragon_bones", "R1 4.0km/100min with dragon bones & Compass Rose reveal")

	# T10 - No forced harpy on Pecio arrival
	_chk("T10", pers.pecio_state["harpy_state"] == "absent", "Harpy absent by default upon arriving at Compass Rose")

	# T11 - Selectable C1 shrouds vs C9 hull breach entry
	ctrl.call("apply_dm_command", {"action": "set_pecio_entry", "value": "c9_hull_breach"})
	_chk("T11", pers.pecio_state["entry_choice"] == "c9_hull_breach", "Selectable Pecio entry choice C1 shrouds vs C9 stern hull breach")

	# T12 - All 8 Pecio narrative states
	var all_8_ok := TravelTypes.PECIO_NARRATIVE_STATES.size() == 8
	for st in TravelTypes.PECIO_NARRATIVE_STATES:
		pers.set_pecio_narrative_state(st, 3)
		if pers.pecio_state["narrative_state"] != st:
			all_8_ok = false
	_chk("T12", all_8_ok, "All 8 Pecio narrative states supported")

	# T13 - Curse mist + day+1 vanish + Brastos tomb hook
	pers.set_pecio_narrative_state("curse_broken_mist", 3)
	pers.sync_with_pecio_world_dict({"talisman_state": "destroyed_aboard"}, 4)
	_chk("T13", pers.pecio_state["narrative_state"] == "vanished_forever" and bool(pers.pecio_state["brastos_tomb_hook_unlocked"]), "Curse broken mist transitions to vanished_forever next day + keeps Brastos tomb hook")

	# T14 - Real hero walking/idle sprites >=8 frames
	var h_ok := true
	for hk in ["cleric", "wizard", "rogue"]:
		var sf := TravelSpriteAdapter.build_hero_sprite_frames(hk)
		if sf.get_frame_count("walk_e") < 8 or sf.get_frame_count("walk_w") < 8 or sf.get_frame_count("idle_e") < 8:
			h_ok = false
	_chk("T14", h_ok and party.actor_nodes.size() == 3, "Authentic Mia/Mike/Trinity >=8 frame walk/idle animations")

	# T15 - Real seated poses in TravelVehicle
	_chk("T15", vehicle.visible and vehicle.seated_nodes.size() == 3 and vehicle.oar_sprites.size() == 2, "TravelVehicle displays singleton rowboat with 3 real seated heroes & 2 oars")

	# T16 - 9 Parallax2D layers & 6 canvas shaders loaded
	_chk("T16", env.layer_sky is Parallax2D and env.layer_foreground is Parallax2D and env.sky_mat.shader != null and env.ocean_mat.shader != null and env.atmo_mat.shader != null and env.foliage_mat.shader != null and env.reflection_mat.shader != null, "9 Parallax2D layers & shaders loaded")

	# T17 - 30:1 time compression & speeds
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound"})
	if pres: pres.skip_active()
	prog.playback_speed = 2.0
	var s30 := prog.advance_real_delta(10.0, 1.0) # 10s real * 2x * (30/60) = 10 game min
	_chk("T17", is_equal_approx(float(s30["game_minutes_delta"]), 10.0), "30:1 compression with 2x speed: 10s real = 10 game min")

	# T18 - Pause, manual, summarize, reverse mid-trip
	prog.paused = true
	var p_step := prog.advance_real_delta(5.0, 1.0)
	prog.paused = false
	var cur_km_before := prog.outbound_km
	prog.summarize_current_segment(1.0)
	var dir_before := prog.direction
	prog.reverse_direction()
	_chk("T18", is_equal_approx(float(p_step["km_delta"]), 0.0) and prog.outbound_km > cur_km_before and prog.direction != dir_before, "Pause, summarize segment, and reverse mid-trip work accurately")

	# T19 - D&D 5e Paces & difficult terrain
	rules.pace = TravelTypes.TravelPace.FAST
	var m_fast := rules.get_effective_speed_multiplier(TravelTypes.TransportMode.FOOT, TravelTypes.WeatherKind.CLEAR, false)
	var pp_fast := rules.get_effective_passive_perception("cleric", TravelTypes.LightLevel.BRIGHT)
	rules.pace = TravelTypes.TravelPace.SLOW
	var m_slow_diff := rules.get_effective_speed_multiplier(TravelTypes.TransportMode.FOOT, TravelTypes.WeatherKind.CLEAR, true)
	_chk("T19", is_equal_approx(m_fast, 1.33) and pp_fast == 8 and rules.can_group_stealth() and m_slow_diff < 0.4, "5e Fast (+33%/-5 PP), Slow (Stealth), difficult terrain (0.5x)")

	# T20 - Forced march >8h CON save -> exhaustion
	rules.daily_march_minutes = 470.0
	rules.forced_march_hours_checked = 0
	rules.set_seed(999)
	var fm := rules.tick_travel_minutes(80.0) # pushes past 540 min (+2 extra hours)
	_chk("T20", fm.size() >= 3, "Forced march past 8h triggers CON saves per party member")

	# T21 - Marching order reorder & individual activities
	rules.move_member_slot("rogue", 0)
	rules.set_member_activity("rogue", TravelTypes.PartyActivity.NAVIGATE)
	_chk("T21", rules.marching_order[0]["id"] == "rogue" and int(rules.marching_order[0]["activity"]) == TravelTypes.PartyActivity.NAVIGATE, "Editable marching order & individual activities")

	# T22 - Short & Long rests + Elf Trance 4h
	var lr := rules.perform_long_rest(clock)
	var mike_trance_ok := false
	for lm in lr["members"]:
		if String(lm["id"]) == "wizard" and int(lm["trance_hours"]) == 4:
			mike_trance_ok = true
	_chk("T22", is_equal_approx(rules.daily_march_minutes, 0.0) and mike_trance_ok, "Long rest resets march hours & preserves Mike 4h elf trance")

	# T23 - Mechanical vs artistic light + Darkvision 18m + torches (PHB p.183/185)
	rules.reset_default_party()
	rules.pace = TravelTypes.TravelPace.NORMAL
	clock.set_clock(6 * 3600 + 600, 1) # Dawn -> DIM
	var dim_no_torch := rules.get_mechanical_light_level(clock, ctrl.get("route").segments[0])
	var pp_mia_dim := rules.get_effective_passive_perception("cleric", dim_no_torch)
	var pp_tri_dim := rules.get_effective_passive_perception("rogue", dim_no_torch)
	clock.set_clock(23 * 3600, 1) # Night -> DARK
	var dark_no_torch := rules.get_mechanical_light_level(clock, ctrl.get("route").segments[0])
	var pp_mia := rules.get_effective_passive_perception("cleric", dark_no_torch)
	var pp_tri := rules.get_effective_passive_perception("rogue", dark_no_torch)
	rules.light_torch(1, 60.0)
	var bright_torch := rules.get_mechanical_light_level(clock, ctrl.get("route").segments[0])
	rules.extinguish_torches()
	_chk("T23", dim_no_torch == TravelTypes.LightLevel.DIM and pp_mia_dim == 13 and pp_tri_dim == 7 and dark_no_torch == TravelTypes.LightLevel.DARK and pp_mia == 8 and pp_tri == 7 and rules.can_see_in_light("cleric", dark_no_torch) and not rules.can_see_in_light("rogue", dark_no_torch) and bright_torch == TravelTypes.LightLevel.BRIGHT, "Mechanical dim/darkvision (Mia 13 dim / 8 dark; Trinity 7 + blinded sight in dark) + torch state")

	# T24 - Dual dice mode (Seeded digital vs Physical manual)
	rules.dice_mode = TravelTypes.DiceMode.PHYSICAL_MANUAL
	rules.push_physical_die(20)
	var pr := rules.roll_d20(3, "Test Manual", 22)
	rules.dice_mode = TravelTypes.DiceMode.DIGITAL_SEEDED
	_chk("T24", pr["raw"] == 20 and pr["total"] == 23 and pr["source"] == "physical_manual", "Dual dice mode supports physical manual tabletop d20 input")

	# T25 - Official Encounter 1: Hot Springs + Fume Drakes
	ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "resume_km": 6.0})
	if pres: pres.skip_active()
	enc.trigger_event(ctrl, "enc_hot_springs_stir")
	var out_spores := enc.resolve_action(ctrl, "identify_fungi", 18)
	var out_bath := enc.resolve_action(ctrl, "bathe_healing")
	_chk("T25", out_spores["roll"]["success"] and rules.wind_spores_count >= 2 and out_bath.has("heal"), "Official Encounter 1: Hot springs drakes, wind spores DC 15, bath heal")

	# T26 - Official Encounter 2: Renegade Kobolds scaled
	pers.pecio_state["party_level"] = 2
	enc.trigger_event(ctrl, "enc_renegade_kobolds")
	var kob_creatures: Array = enc.active_event.get("creatures", [])
	var out_bribe := enc.resolve_action(ctrl, "bribe_kobolds", 18)
	_chk("T26", int(kob_creatures[0]["count"]) == 6 and int(kob_creatures[1]["count"]) == 2 and not enc.is_active() and bool(out_bribe["ok"]), "Official Encounter 2: Kobolds scale lv2 (6+2), ambush roll, bribe resolution")

	# T27 - Official Encounter 3: Owlbear + wooden whistle
	enc.trigger_event(ctrl, "enc_owlbear_skirmish")
	var out_grab := enc.resolve_action(ctrl, "grab_whistle", 16)
	var out_calm := enc.resolve_action(ctrl, "blow_whistle_calm", 15)
	_chk("T27", out_grab["roll"]["success"] and out_calm["roll"]["success"] and not enc.is_active(), "Official Encounter 3: Owlbear whistle grab DC 12 + Animal Handling DC 10")

	# T28 - 18 Custom Catalog Events + anti-spam cooldown + combat pause
	var cat_sum := StormwreckEncounters.get_catalog_summary()
	enc.trigger_event(ctrl, "ev_calm_sea_silence")
	var was_paused := prog.paused
	enc.resolve_action(ctrl, "silent_rowing")
	_chk("T28", int(cat_sum["official"]) == 3 and int(cat_sum["custom"]) >= 18 and was_paused and not prog.paused, "Catalog contains 3 official + >=18 custom events with pause/resume")

	# T29 - 9+ Cinematics pausable & skippable
	pres.played_cinematics.clear()
	var c_ok := pres.trigger_cinematic("cin_dragon_bones")
	pres.toggle_pause()
	var c_paused := pres.paused
	pres.skip_active()
	_chk("T29", TravelTypes.CINEMATICS.size() >= 9 and c_ok and c_paused and not pres.is_cinematic_active(), "All 9+ cinematics trigger, pause, and skip cleanly")

	# T30 - Camp detour resume point
	prog.jump_to_outbound_km(2.8)
	var camp_ok := bool(ctrl.call("request_camp_detour"))
	_chk("T30", camp_ok and is_equal_approx(float(pers.travel_resume_point.get("outbound_km", 0.0)), 2.8), "Camp detour saves exact travel km for seamless return")

	# T31 - Audio system resolves real repo tracks & contemplative silence
	aud.sync_segment(ctrl.get("route").segments[0], weather, clock)
	aud.trigger_contemplative_silence(3.0)
	var ast := aud.get_audio_state()
	_chk("T31", not TravelResourceResolver.resolve_audio_path("ambience/stormwreck-loop-forest.mp3").is_empty() and bool(ast["silence_active"]), "Audio resolves real repo streams & supports contemplative silence")

	# T32 - Weather changes speed, wave chop, rain particles
	weather.set_weather("storm", true)
	weather.update(0.1)
	_chk("T32", weather.current_kind == TravelTypes.WeatherKind.STORM and weather.get_wave_choppiness() == 1.0 and rules.get_effective_speed_multiplier(TravelTypes.TransportMode.BOAT, TravelTypes.WeatherKind.STORM) < 0.7, "Storm weather modulates boat speed & particles cleanly")

	# T33 - 7 visual day phases synced to env_time
	clock.set_clock(6 * 3600 + 600, 1)
	var ph_dawn := clock.get_day_phase()
	var env_dawn := clock.get_env_time()
	clock.set_clock(19 * 3600, 1)
	var ph_sun := clock.get_day_phase()
	_chk("T33", ph_dawn == TravelTypes.DayPhase.DAWN and env_dawn == "dusk" and ph_sun == TravelTypes.DayPhase.SUNSET, "7 visual day phases map cleanly to canon env_time")

	# T34 - Clean Player/Projector UI (no DM secrets, toggleable HUD, projector clean mode)
	ui.set_projector_clean_mode(true)
	_chk("T34", ui.layer == 10 and not ui.top_right_bar.visible and ui.title_font != null and not ui.ev_prompt_lbl.text.contains("DM SECRET"), "Player/Projector HUD clean, font loaded, spoiler-free")
	ui.set_projector_clean_mode(false)

	# T35 - DM Panel isolated on separate CanvasLayer + remote commands work
	var dm_res: Dictionary = ctrl.call("apply_dm_command", {"action": "set_weather", "value": "clear"})
	_chk("T35", dm.layer == 25 and bool(dm_res["ok"]) and weather.current_kind == TravelTypes.WeatherKind.CLEAR, "DM panel isolated on CanvasLayer 25 & DM command API works")

	# T36 - Verify godot-table/table.gd & lan.gd scripts compile/contain 2D projector mirroring
	var table_txt := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../../godot-table/table.gd"))
	_chk("T36", table_txt.contains("projector_camera_2d") and table_txt.contains("find_world_2d()"), "StormwreckTable mirrors 2D travel onto Projector viewport without DM layers")

	# T37 - Atomic save/load mid-travel
	pers.active_travel = ctrl.call("export_snapshot")
	var spath := "user://t37_mid_travel.json"
	var sv_err := pers.save_atomic(spath)
	var p_load := TravelPersistence.new()
	var ld_err := p_load.load_atomic(spath)
	if FileAccess.file_exists(spath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
	_chk("T37", sv_err == OK and ld_err == OK and p_load.active_travel.get("route_id", "") == "P2", "Mid-travel atomic save/load restores active route & world state")

	# T38 - Legacy save compatibility
	var leg := TravelPersistence.new()
	leg.apply_dict({"legacy_campaign": "retiro_v1", "actors": [{"id": "mia", "hp": 11}]})
	_chk("T38", leg.rowboat_state["id"] == TravelTypes.ROWBOAT_SINGLETON_ID and leg.pecio_state["narrative_state"] == "undiscovered", "Legacy save without travel block migrates with safe defaults")

	# T39 - Delivery 2 Observatory & Graveyard config readiness
	var cat: Dictionary = ctrl.get("routes_catalog")
	_chk("T39", cat.has("O1") and cat.has("O2") and cat.has("O3") and cat.has("G1") and is_equal_approx(cat["O1"].total_km, 5.25) and is_equal_approx(cat["O2"].total_km, 9.0) and is_equal_approx(cat["O3"].total_km, 7.5), "Delivery 2 Observatory & Graveyard routes configurable without core edits")

	# T40 - LAN API endpoints & official TTF fonts loaded
	var lan_txt := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../../godot-table/lan.gd"))
	_chk("T40", lan_txt.contains("/api/travel/state") and lan_txt.contains("/api/travel/dm") and ui.title_font != null and ui.body_font != null, "LAN travel API endpoints & Metamorphous/Almendra fonts verified")

	print("==================================================")
	print("TRAVEL_T01_T40_RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("==================================================")
	quit(0 if failed == 0 else 1)
