extends SceneTree
## Fase 1 headless verification suite for core 2D Travel Engine (`prototypes/godot-travel`).

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT_FAIL: " + msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# 1. Godot 4.7.2 Parallax2D smoke check
	var p2d := Parallax2D.new()
	p2d.scroll_scale = Vector2(0.45, 1.0)
	p2d.repeat_size = Vector2(1600, 0)
	root.add_child(p2d)
	_assert(is_instance_valid(p2d) and p2d is Parallax2D, "Parallax2D should instantiate in Godot 4.7.2")
	_assert(is_equal_approx(p2d.scroll_scale.x, 0.45), "Parallax2D scroll_scale preserved")

	# 2. TravelRoute & TravelSegment bidirectional without mirror
	var route := TravelRoute.from_dict({
		"id": "TEST_P1",
		"origin_map_id": "retiro",
		"origin_spawn_id": "from_pleamar_high",
		"destination_map_id": "pleamar",
		"destination_spawn_id": "from_pleamar_high",
		"transport_mode": "foot",
		"segments": [
			{"id": "S1", "display_name": "Inicio", "km": 1.5, "base_minutes": 20.0},
			{"id": "S2", "display_name": "Acantilado", "km": 3.0, "base_minutes": 40.0, "tidal_risk": true, "escape_to_route_id": "P1", "escape_to_segment_id": "P1.3"},
			{"id": "S3", "display_name": "Descenso", "km": 3.0, "base_minutes": 40.0},
		],
	})
	_assert(is_equal_approx(route.total_km, 7.5), "Route total_km computed cleanly")
	var ret_segs := route.get_ordered_segments(TravelTypes.Direction.RETURN)
	_assert(ret_segs.size() == 3 and ret_segs[0].id == "S3" and ret_segs[2].id == "S1", "Return direction reverses segment order")

	# 3. TravelProgress 30:1 time compression & direction reversal
	var prog := TravelProgress.new()
	prog.start_route(route, TravelTypes.Direction.OUTBOUND)
	# 20 real seconds at 1x = 10 game minutes at 30:1
	var step := prog.advance_real_delta(20.0, 1.0)
	_assert(is_equal_approx(float(step["game_minutes_delta"]), 10.0), "30:1 compression: 20s real = 10m game")
	_assert(is_equal_approx(float(step["km_delta"]), 0.75), "10m out of 20m for 1.5 km = 0.75 km")
	prog.reverse_direction()
	_assert(prog.direction == TravelTypes.Direction.RETURN, "Direction reversed mid-journey")
	var rev_step := prog.advance_real_delta(20.0, 1.0)
	_assert(is_equal_approx(prog.outbound_km, 0.0) and bool(rev_step["arrived"]), "Reversing returns cleanly to km 0 origin")

	# 4. TravelClock 7 phases & multi-day rollover
	var clock := TravelClock.new()
	clock.set_clock(3 * 3600, 1)
	_assert(clock.get_day_phase() == TravelTypes.DayPhase.NIGHT and clock.get_env_time() == "night", "03:00 is NIGHT")
	clock.set_clock(6 * 3600, 1)
	_assert(clock.get_day_phase() == TravelTypes.DayPhase.DAWN and clock.get_env_time() == "dusk", "06:00 is DAWN / dusk env")
	clock.set_clock(13 * 3600, 1)
	_assert(clock.get_day_phase() == TravelTypes.DayPhase.NOON and clock.get_env_time() == "day", "13:00 is NOON / day env")
	clock.advance_game_minutes(720.0) # +12h -> 01:00 day 2
	_assert(clock.day_count == 2 and clock.get_time_hhmm() == "01:00", "Day rollover works across 24h")

	# 5. TravelTide canonical 6h cycle + non-lethal options
	var tide := TravelTide.new()
	clock.set_clock(3 * 3600, 1)
	var t_low := tide.evaluate(clock, route.segments[1])
	_assert(t_low["level"] == TravelTypes.TideLevel.LOW and t_low["table_state"] == "low", "03:00 is LOW tide")
	clock.set_clock(9 * 3600, 1)
	var t_high := tide.evaluate(clock, route.segments[1])
	_assert(t_high["level"] == TravelTypes.TideLevel.HIGH and (t_high["tactical_options"] as Array).size() == 5, "09:00 is HIGH tide with 5 non-lethal options")
	clock.set_clock(17 * 3600 + 30 * 60, 1)
	var t_rise := tide.evaluate(clock, route.segments[1])
	_assert(t_rise["level"] == TravelTypes.TideLevel.RISING, "17:30 is RISING tide warning window")
	tide.set_manual_override("low")
	_assert(tide.evaluate(clock, route.segments[1])["level"] == TravelTypes.TideLevel.LOW, "DM manual tide override works")
	tide.set_manual_override("auto")

	# 6. TravelRules5e
	var rules := TravelRules5e.new()
	rules.set_seed(12345)
	rules.pace = TravelTypes.TravelPace.FAST
	_assert(is_equal_approx(rules.get_effective_speed_multiplier(TravelTypes.TransportMode.FOOT, TravelTypes.WeatherKind.CLEAR), 1.33), "Fast pace = 1.33x")
	_assert(rules.get_effective_passive_perception("cleric", TravelTypes.LightLevel.BRIGHT) == 8, "Fast pace gives -5 PP (13 -> 8)")
	rules.pace = TravelTypes.TravelPace.SLOW
	_assert(rules.can_group_stealth(), "Slow pace enables group stealth")
	rules.dice_mode = TravelTypes.DiceMode.PHYSICAL_MANUAL
	rules.push_physical_die(19)
	var phys_roll := rules.roll_d20(2, "Atletismo", 15)
	_assert(phys_roll["raw"] == 19 and phys_roll["total"] == 21 and phys_roll["source"] == "physical_manual", "Physical manual die input honored")
	rules.dice_mode = TravelTypes.DiceMode.DIGITAL_SEEDED
	var rest_long := rules.perform_long_rest(clock)
	_assert(rest_long["rest_kind"] == "long" and int(rest_long["members"][1]["trance_hours"]) == 4, "Elf trance tracked cleanly")

	# 7. Real character & creature sprites (no placeholders)
	for hero_id in ["cleric", "wizard", "rogue"]:
		var sf := TravelSpriteAdapter.build_hero_sprite_frames(hero_id)
		_assert(sf.has_animation("walk_e") and sf.get_frame_count("walk_e") >= 8, "Hero %s walk_e >= 8 frames" % hero_id)
		_assert(sf.has_animation("walk_w") and sf.get_frame_count("walk_w") >= 8, "Hero %s walk_w >= 8 frames" % hero_id)
		_assert(sf.has_animation("seat_e") and sf.get_frame_count("seat_e") >= 1, "Hero %s seat_e real asset loaded" % hero_id)
	for mob_id in ["sw-fume-drake", "sw-kobold", "sw-winged-kobold", "sw-owlbear", "harpy", "zombie"]:
		var msf := TravelSpriteAdapter.build_creature_sprite_frames(mob_id)
		_assert(msf.has_animation("idle") and msf.get_frame_count("idle") >= 8, "Creature %s idle >= 8 real frames" % mob_id)

	# 8. TravelPersistence atomic save/load + legacy migration + singleton boat
	var pers := TravelPersistence.new()
	pers.set_rowboat_location("pleamar_b1", "P3")
	var boat_chk := pers.can_depart_by_boat_from("retiro_pier")
	_assert(not bool(boat_chk["allowed"]), "Singleton boat blocks launch from retiro_pier when left at pleamar_b1")
	pers.set_pecio_narrative_state("curse_broken_mist", 3)
	var test_save_path := "user://test_travel_core_save.json"
	_assert(pers.save_atomic(test_save_path) == OK, "Atomic save succeeds")
	var pers2 := TravelPersistence.new()
	_assert(pers2.load_atomic(test_save_path) == OK, "Atomic load succeeds")
	_assert(pers2.rowboat_state["location_id"] == "pleamar_b1" and pers2.pecio_state["narrative_state"] == "curse_broken_mist", "Persisted rowboat and pecio state restored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))
	pers2.apply_dict({"legacy": true})
	_assert(pers2.rowboat_state["id"] == TravelTypes.ROWBOAT_SINGLETON_ID, "Legacy save without travel block migrates safely")

	# 9. TravelParty & TravelPresentation
	var party := TravelParty.new()
	root.add_child(party)
	party.rebuild_party(rules.marching_order)
	_assert(party.actor_nodes.size() == 3, "TravelParty built 3 real party actors")
	var pres := TravelPresentation.new()
	_assert(pres.trigger_cinematic("cin_compass_rose_reveal"), "Cinematic starts cleanly")
	pres.toggle_pause()
	_assert(pres.paused, "Cinematic pauses cleanly")
	pres.skip_active()
	_assert(not pres.is_cinematic_active(), "Cinematic skips cleanly")

	if _failures.is_empty():
		print("TRAVEL_CORE_TESTS_PASS total=9/9")
		quit(0)
	else:
		printerr("TRAVEL_CORE_TESTS_FAIL failures=%d" % _failures.size())
		quit(1)
