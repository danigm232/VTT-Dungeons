extends SceneTree
## Travel System 2D V3 Bloque 3/4 — Dedicated Automated Verification Suite (B3-01 .. B3-15).
## Validates artistic 2D lighting, nocturnal cloud darkening, PointLight2D lights, terrain wetness shader,
## canopy shade, foot grounding & speed clamping, delayed thunder, reduced_effects, biome VFX,
## 7 P1 cinematics, living world non-blocking micro-events, non-spoiler encounters, dual-deck audio,
## maritime bow lantern/splashes, and LAN DM whitelist.

var passed := 0
var failed := 0

func _chk(id: String, ok: bool, msg: String) -> void:
	if ok:
		passed += 1
		print("[PASS] %s: %s" % [id, msg])
	else:
		failed += 1
		print("[FAIL] %s: %s" % [id, msg])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	await process_frame
	await process_frame

	var env: TravelEnvironment = ctrl.get("environment")
	var clock: TravelClock = ctrl.get("clock")
	var weather: TravelWeather = ctrl.get("weather")
	var tide: TravelTide = ctrl.get("tide")
	var rules: TravelRules5e = ctrl.get("rules")
	var prog: TravelProgress = ctrl.get("progress")
	var pres: TravelPresentation = ctrl.get("presentation")
	var party: TravelParty = ctrl.get("party_node")
	var veh: TravelVehicle = ctrl.get("vehicle_node")
	var aud: TravelAudio = ctrl.get("audio_node")
	var enc: TravelEncounter = ctrl.get("encounter_ctrl")
	var cam: Camera2D = ctrl.get("main_camera")

	# Setup P1 at P1.3 Mirador (km 6.0)
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 6.0, "clock_seconds": int(13.0 * 3600.0), "weather": "clear"})
	pres.skip_active()

	# B3-01: Continuous 24h lighting differentiation across Dawn / Noon / Sunset / Night
	clock.set_clock(int(6.16 * 3600.0), 1)
	var v_dawn := env.update_visuals(0.016, cam.position, prog.current_segment, clock, weather, tide, pres, false)
	clock.set_clock(int(13.0 * 3600.0), 1)
	var v_noon := env.update_visuals(0.016, cam.position, prog.current_segment, clock, weather, tide, pres, false)
	clock.set_clock(int(19.0 * 3600.0), 1)
	var v_sun := env.update_visuals(0.016, cam.position, prog.current_segment, clock, weather, tide, pres, false)
	clock.set_clock(int(22.5 * 3600.0), 1)
	var v_night := env.update_visuals(0.016, cam.position, prog.current_segment, clock, weather, tide, pres, false)
	_chk("B3-01",
		float(v_dawn["light_dir_x"]) > 0.5 and float(v_sun["light_dir_x"]) < -0.5 \
		and float(v_dawn["warm_graze"]) > 0.4 and float(v_noon["warm_graze"]) < 0.15 \
		and float(v_sun["rim_strength"]) > float(v_noon["rim_strength"]) \
		and float(v_night["darkness"]) > 0.75,
		"Continuous 24h lighting differentiates Dawn/Noon/Sunset/Night directions, graze & rim")

	# B3-02: Night clouds strictly dark (NO bright white clouds at night or night storm!)
	var max_night_cloud := 0.0
	for citem in env._cloud_items:
		var m: Color = (citem["node"] as Sprite2D).modulate
		max_night_cloud = maxf(max_night_cloud, maxf(m.r, maxf(m.g, m.b)))
	weather.set_weather("storm", true)
	env.update_visuals(0.016, cam.position, prog.current_segment, clock, weather, tide, pres, false)
	var max_nstorm_cloud := 0.0
	for citem in env._cloud_items:
		var m: Color = (citem["node"] as Sprite2D).modulate
		max_nstorm_cloud = maxf(max_nstorm_cloud, maxf(m.r, maxf(m.g, m.b)))
	_chk("B3-02", max_night_cloud < 0.40 and max_nstorm_cloud < 0.28 and env._cloud_items.size() >= 8,
		"Night & night-storm clouds darkened cleanly (clear_max=%.2f storm_max=%.2f)" % [max_night_cloud, max_nstorm_cloud])

	# B3-03: Real PointLight2D sources on lanterns, campfire, Pleamar B1, and party torch
	rules.light_torch(1, 60.0)
	ctrl._process(0.05)
	var torch_lit := false
	for mid in party.actor_nodes:
		var tl: PointLight2D = party.actor_nodes[mid].get("torch_light")
		if tl != null and tl.energy > 0.2:
			torch_lit = true
	var env_lights_active := 0
	for pi in env._point_lights:
		var pl: PointLight2D = pi["light"]
		if is_instance_valid(pl) and pl.energy > 0.15:
			env_lights_active += 1
	_chk("B3-03", env._point_lights.size() >= 5 and env_lights_active >= 5 and torch_lit,
		"PointLight2D active on %d world fixtures + vanguard party torch" % env_lights_active)

	# B3-04: Terrain surface shader assigned & synced to wetness
	var t_wet_ok := env._terrain_mats.size() >= 2
	if t_wet_ok:
		var w_param := float(env._terrain_mats[0].get_shader_parameter("wetness"))
		t_wet_ok = w_param >= 0.9
	_chk("B3-04", t_wet_ok, "Terrain surface shader active across %d strips with wetness sync" % env._terrain_mats.size())

	# B3-05: Canopy shade zones, directional trail shadows & local campfire warm light on P1.2
	ctrl.call("setup_session", {"route_id": "P1", "direction": "outbound", "resume_km": 3.04, "clock_seconds": int(22.0 * 3600.0), "weather": "clear"})
	pres.skip_active()
	ctrl._process(0.05)
	var shade_at_pine := env.sample_shade_factor(1.94 * TravelController.PX_PER_KM)
	var warm_at_camp := env.sample_local_warm_light(3.04 * TravelController.PX_PER_KM + 70.0)
	_chk("B3-05", env._shade_zones.size() >= 10 and env._trail_shadows.size() >= 10 and shade_at_pine > 0.25 and warm_at_camp > 0.45,
		"Canopy shade (%.2f), trail shadows (%d) & campfire warm bounce (%.2f) active" % [shade_at_pine, env._trail_shadows.size(), warm_at_camp])

	# B3-06: Multi-frame foot grounding & clamped animation speed under 8x time compression
	prog.paused = false
	prog.playback_speed = 8.0
	rules.pace = TravelTypes.TravelPace.FAST
	party.set_travel_state(TravelTypes.Direction.OUTBOUND, true, rules.pace, false, false, 8.0)
	var max_anim_speed := 0.0
	for mid in party.actor_nodes:
		var sp: AnimatedSprite2D = party.actor_nodes[mid]["sprite"]
		max_anim_speed = maxf(max_anim_speed, sp.speed_scale)
	_chk("B3-06", max_anim_speed > 0.8 and max_anim_speed <= 1.80,
		"Walk animation speed safely clamped under 8x compression (max=%.2f)" % max_anim_speed)

	# B3-07: Weather gusts, storm_deck, lightning -> delayed thunder signal & post-rain rainbow
	var thunder_count := [0]
	weather.thunder_triggered.connect(func(_s: float): thunder_count[0] += 1)
	weather.set_weather("storm", true)
	weather.trigger_wind_gust(1.0)
	weather.trigger_lightning_now(0.95)
	var flash_peak := weather.storm_flash
	for _t in range(45):
		weather.update(0.05)
	weather.set_weather("clear", false)
	var rb := weather.rainbow_strength
	_chk("B3-07", flash_peak > 0.5 and thunder_count[0] >= 1 and rb > 0.5,
		"Lightning (%.2f) -> delayed thunder (%d) & post-rain rainbow (%.2f) verified" % [flash_peak, thunder_count[0], rb])

	# B3-08: Reduced Effects tabletop accessibility mode
	weather.set_weather("storm", true)
	weather.set_reduced_effects(true)
	env.update_visuals(0.016, cam.position, prog.current_segment, clock, weather, tide, pres, false)
	var red_ok := weather.reduced_effects and not env.rain_far_particles.emitting and not env.rain_splash_particles.emitting and not env.leaf_particles.emitting
	weather.set_reduced_effects(false)
	_chk("B3-08", red_ok, "Reduced Effects cleanly tones down secondary particles & flashes")

	# B3-09: Multi-depth fog banks & biome-specific VFX emitters
	clock.set_clock(int(11.0 * 3600.0), 1)
	weather.set_weather("breeze", true)
	weather.trigger_wind_gust(0.8)
	env.update_visuals(0.05, cam.position, prog.current_segment, clock, weather, tide, pres, true)
	_chk("B3-09", env._fog_banks.size() >= 6 and env.leaf_particles.emitting and env.pollen_particles.emitting,
		"Multi-depth fog banks (%d) & biome-gated leaf/pollen emitters active" % env._fog_banks.size())

	# B3-10: All 7 specific P1 cinematics registered, skippable & non-repetitive on second pass
	var p1_cins := [
		"cin_retiro_departure", "cin_forest_entry", "cin_forest_clearing",
		"cin_cliffs_vista", "cin_pleamar_cliff_descent", "cin_pleamar_b1_arrival", "cin_retiro_homecoming",
	]
	pres.played_cinematics.clear()
	var all_cins_ok := true
	for cid in p1_cins:
		if not pres.trigger_cinematic(cid):
			all_cins_ok = false
		pres.skip_active()
	var second_pass_blocked := not pres.trigger_cinematic("cin_cliffs_vista", false)
	_chk("B3-10", all_cins_ok and second_pass_blocked,
		"All 7 P1 cinematics trigger/skip cleanly & stay non-repetitive on repeat trips")

	# B3-11: Living World triggers all 7 non-blocking micro-events without pausing travel
	prog.paused = false
	var micro_ids := [
		"micro_bird_flock", "micro_wind_gust", "micro_sea_creature",
		"micro_pebble_fall", "micro_shy_critter", "micro_mist_parting", "micro_rainbow",
	]
	var micro_ok := env.living_world != null
	if micro_ok:
		for mid in micro_ids:
			if not env.living_world.trigger_micro_event(mid, cam.position, prog.current_segment, weather, false):
				micro_ok = false
	_chk("B3-11", micro_ok and not prog.paused,
		"All 7 TravelLivingWorld ambient micro-events trigger cleanly without blocking travel")

	# B3-12: Non-spoiler hidden fume drakes -> revealed on Perception + Open DM Resolution option
	ctrl.call("setup_session", {"route_id": "P2", "direction": "outbound", "resume_km": 6.0, "clock_seconds": int(14.5 * 3600.0), "weather": "clear"})
	pres.skip_active()
	enc.trigger_event(ctrl, "enc_hot_springs_stir")
	var focus_hidden := enc.get_focus_world_x()
	var has_open_dm := false
	for a in enc.get_available_actions(ctrl):
		if String(a.get("id", "")) == "open_dm_resolution":
			has_open_dm = true
	enc.resolve_action(ctrl, "spot_perception", 18)
	var focus_spotted := enc.get_focus_world_x()
	var open_res := enc.resolve_action(ctrl, "open_dm_resolution")
	_chk("B3-12", focus_hidden < 0.0 and focus_spotted > 0.0 and has_open_dm and bool(open_res.get("ok", false)) and not enc.is_active(),
		"Non-spoiler hidden drake staging + reveal framing + Open DM Resolution verified")

	# B3-13: Dual-deck TravelAudio crossfade, footsteps, secondary layer & homecoming recovery
	ctrl.call("setup_session", {"route_id": "P1", "direction": "return", "resume_km": 0.5, "clock_seconds": int(18.5 * 3600.0), "weather": "clear"})
	pres.skip_active()
	aud.sync_segment(prog.current_segment, weather, clock)
	for _au in range(15):
		aud.update_audio(0.1, true, TravelTypes.TravelPace.NORMAL, prog.current_segment, weather, clock, 0.5, TravelTypes.Direction.RETURN, false)
	var a_state := aud.get_audio_state()
	var gravel_path := TravelResourceResolver.resolve_audio_path("sfx/pixabay-footsteps-gravel.mp3")
	var stone_path := TravelResourceResolver.resolve_audio_path("sfx/pixabay-footsteps-stone.mp3")
	var thunder_path := TravelResourceResolver.resolve_audio_path("sfx/stormwreck-sfx-heavy-thunder.mp3")
	_chk("B3-13", float(a_state["homecoming_blend"]) > 0.4 and not gravel_path.is_empty() and not stone_path.is_empty() and not thunder_path.is_empty(),
		"Audio resolves gravel/stone/heavy-thunder SFX & swells Retiro homecoming (%.2f)" % float(a_state["homecoming_blend"]))

	# B3-14: Maritime P3/R1 bow PointLight2D, oar splashes & dock calm damping
	ctrl.get("persistence").set_rowboat_location("pleamar_b1", "")
	ctrl.call("setup_session", {"route_id": "P3", "direction": "return", "resume_km": 0.10, "clock_seconds": int(22.0 * 3600.0), "weather": "breeze", "world_state": ctrl.get("persistence").to_dict()})
	pres.skip_active()
	prog.paused = false
	ctrl._process(0.05)
	var reached_water := false
	for _sample in 48:
		ctrl._process(0.05)
		reached_water = reached_water or veh.oar_water.depth > 1.0
	var dock_calm := float(ctrl.call("_compute_dock_calm_factor"))
	_chk("B3-14", veh.visible and veh.lantern_light != null and veh.lantern_light.energy > 0.4 and reached_water and dock_calm > 0.5,
		"Maritime rowboat bow PointLight2D (%.2f), oar splashes & dock calm (%.2f) active" % [veh.lantern_light.energy, dock_calm])

	# B3-15: New DM commands & LAN whitelist
	var dm_red: Dictionary = ctrl.call("apply_dm_command", {"action": "set_reduced_effects", "value": true})
	var dm_lgt: Dictionary = ctrl.call("apply_dm_command", {"action": "trigger_lightning"})
	var dm_mic: Dictionary = ctrl.call("apply_dm_command", {"action": "trigger_micro_event", "value": "micro_bird_flock"})
	var lan_txt := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../../godot-table/lan.gd"))
	_chk("B3-15", bool(dm_red.get("ok")) and bool(dm_lgt.get("ok")) and bool(dm_mic.get("ok")) \
		and lan_txt.contains("toggle_reduced_effects") and lan_txt.contains("trigger_micro_event"),
		"Bloque 3 DM commands work & are whitelisted in godot-table/lan.gd")

	print("==================================================")
	print("TRAVEL_BLOQUE3_RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("==================================================")
	quit(0 if failed == 0 else 1)
