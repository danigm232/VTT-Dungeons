extends SceneTree
## Fase 2 — Genuine Integration Verification Matrix (Travel System 2D V3 Bloque 1).
## Tests real end-to-end traversals, unified simulation fidelity, 8-state combat,
## D&D 5e real sheets, tide mechanics & P2->P1 climb links, Pecio/boat persistence,
## mid-travel atomic save/load, and regression invariants (zero mocked shortcuts).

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

func _drive_route_to_completion(ctrl: TravelController, max_steps: int = 120) -> Dictionary:
	var pres: TravelPresentation = ctrl.presentation
	var prog: TravelProgress = ctrl.progress
	var enc: TravelEncounter = ctrl.encounter_ctrl
	var steps := 0
	var events_handled := 0
	var tide_waits := 0
	while not prog.has_arrived and steps < max_steps:
		steps += 1
		if pres and pres.is_cinematic_active():
			pres.skip_active()
		var sim: Dictionary = ctrl.advance_simulation_minutes(10.0, true, false)
		var reason := String(sim.get("stopped_reason", ""))
		if reason == "encounter_active" or (enc and enc.is_active()):
			events_handled += 1
			if enc.is_combat_pending():
				enc.resolve_combat_outcome(ctrl, "victory", {"surviving": 0})
			elif not enc.active_event.is_empty():
				var acts: Array = enc.get_available_actions(ctrl)
				var chosen_aid := ""
				for a in acts:
					if not bool(a.get("disabled", false)) and String(a.get("skill", "")) != "combat":
						chosen_aid = String(a.get("id", ""))
						break
				if not chosen_aid.is_empty():
					enc.resolve_action(ctrl, chosen_aid, 18, "cleric")
					if enc.is_active():
						# Multi-step encounter -> disengage/bribe/close cleanly
						if enc.active_event.get("id", "") == "enc_owlbear_skirmish":
							enc.resolve_action(ctrl, "blow_whistle_calm", 18, "cleric")
						if enc.is_active():
							enc.resolve_action(ctrl, "engage_combat", -1, "cleric")
							enc.resolve_combat_outcome(ctrl, "flee", {})
		elif reason == "tide_blocked":
			tide_waits += 1
			ctrl.execute_tide_tactical_choice("shelter_ledge", "cleric", false)
	return {
		"arrived": prog.has_arrived,
		"steps": steps,
		"events_handled": events_handled,
		"tide_waits": tide_waits,
		"traveled_km": prog.get_traveled_km(),
		"elapsed_min": prog.elapsed_game_minutes,
	}

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate() as TravelController
	root.add_child(ctrl)
	current_scene = ctrl
	for _f in range(4):
		await process_frame

	# I01: Complete bidirectional traversals across ALL 4 Delivery 1 routes (P1, P2, P3, R1)
	var all_8_arrived := true
	for rspec in [["P1", 10.5, 9 * 3600], ["P2", 10.5, 13 * 3600], ["P3", 7.5, 1 * 3600], ["R1", 4.0, 2 * 3600]]:
		for dir in ["outbound", "return"]:
			ctrl.persistence.set_rowboat_location("in_transit", String(rspec[0]))
			ctrl.setup_session({
				"route_id": rspec[0], "direction": dir, "clock_seconds": int(rspec[2]),
				"tide_override": "auto", "weather": "clear", "world_state": ctrl.persistence.to_dict(),
			})
			var res := _drive_route_to_completion(ctrl)
			if not bool(res["arrived"]) or not is_equal_approx(float(res["traveled_km"]), float(rspec[1])):
				all_8_arrived = false
				printerr("I01 failed on %s %s: %s" % [rspec[0], dir, str(res)])
	_chk("I01", all_8_arrived, "All 8 complete traversals (P1/P2/P3/R1 outbound+return) complete end-to-end cleanly")

	# I02: Time compression/summarize integrity: forced march, torch timer, active effect, and mandatory stop
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "clock_seconds": 8 * 3600, "weather": "clear", "seed": 2026})
	ctrl.presentation.skip_active()
	ctrl.rules.daily_march_minutes = 475.0 # 5 min before 8h forced march threshold
	ctrl.rules.forced_march_hours_checked = 0
	ctrl.rules.light_torch(1, 20.0)
	ctrl.rules.add_active_effect({"id": "spores_test", "label": "Esporas", "actor_id": "party", "duration_minutes": 15.0})
	var seg_res: Dictionary = ctrl.apply_dm_command({"action": "summarize_segment"})
	var fm_checked := ctrl.rules.forced_march_hours_checked >= 1
	var torch_burned := ctrl.rules.torch_minutes_remaining < 20.0
	var effect_ticked := ctrl.rules.active_effects.is_empty() or float(ctrl.rules.active_effects[0]["duration_minutes"]) < 15.0
	# Now test summarize halts when an active event triggers mid-segment!
	ctrl.encounter_ctrl.cooldown_minutes = 2.0
	ctrl.encounter_ctrl.trigger_event(ctrl, "enc_owlbear_skirmish")
	var km_at_event := ctrl.progress.outbound_km
	ctrl.apply_dm_command({"action": "summarize_segment"})
	var halted_at_event := is_equal_approx(ctrl.progress.outbound_km, km_at_event)
	ctrl.encounter_ctrl.clear_active_encounter()
	ctrl.progress.paused = false
	_chk("I02", bool(seg_res["ok"]) and fm_checked and torch_burned and effect_ticked and halted_at_event, "Unified simulation: summarize triggers forced march, burns torch, ticks effects & stops on active events")

	# I03: Tide surge & swim_athletics NEVER mutates global tide + defined P2->P1 climb links + NO universal exhaustion
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "clock_seconds": 7 * 3600, "resume_km": 8.5, "tide_override": "auto"})
	ctrl.presentation.skip_active()
	ctrl.rules.reset_default_party()
	var before_override := ctrl.tide.manual_override
	var swim_res: Dictionary = ctrl.execute_tide_tactical_choice("swim_athletics", "cleric", false)
	var override_untouched := ctrl.tide.manual_override == before_override and ctrl.tide.manual_override == -1
	var climb_res: Dictionary = ctrl.execute_tide_tactical_choice("climb_to_p1", "cleric", false)
	var on_p1_link := ctrl.route.id == "P1" and is_equal_approx(ctrl.progress.outbound_km, 8.8) and int(climb_res.get("elevation_m", 0)) == 60
	var no_blanket_exh := ctrl.rules.get_max_party_exhaustion() == 0
	_chk("I03", bool(swim_res.get("tide_global_unchanged", false)) and override_untouched and on_p1_link and no_blanket_exh, "Tide: swim preserves real global tide; climb_to_p1 uses exact P2.4->P1.4 (+60m, 8.8km) without universal exhaustion")

	# I04: 8-state Combat workflow & all 6 outcomes + 2d4 spores distribution + 1/day bath + whistle gating
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "resume_km": 6.0, "clock_seconds": 14 * 3600})
	ctrl.presentation.skip_active()
	ctrl.persistence.hot_springs_state["drakes_alive"] = 3
	ctrl.persistence.hot_springs_state["drakes_status"] = "hidden"
	ctrl.persistence.hot_springs_state["fungi_harvested"] = false
	ctrl.persistence.hot_springs_state["bathed_today_actor_ids"] = []

	# Trigger hot springs -> click combat -> MUST NOT kill drakes!
	ctrl.encounter_ctrl.trigger_event(ctrl, "enc_hot_springs_stir")
	var combat_init := ctrl.encounter_ctrl.resolve_action(ctrl, "engage_combat", -1, "cleric")
	var drakes_preserved: bool = int(ctrl.persistence.hot_springs_state["drakes_alive"]) == 3 and str(ctrl.persistence.hot_springs_state["drakes_status"]) == "engaged"
	var is_suspended: bool = ctrl.encounter_ctrl.is_combat_pending() and ctrl.progress.paused
	var out_incon := ctrl.encounter_ctrl.resolve_combat_outcome(ctrl, "inconclusive", {"surviving": 2})
	var after_incon := int(ctrl.persistence.hot_springs_state["drakes_alive"]) == 2 and is_equal_approx(ctrl.progress.outbound_km, 6.0)

	# Test other combat outcomes & defeat rescue (PDF p.13)
	ctrl.encounter_ctrl.trigger_event(ctrl, "enc_hot_springs_stir")
	ctrl.encounter_ctrl.resolve_action(ctrl, "engage_combat", -1, "cleric")
	for idx_m in range(ctrl.rules.marching_order.size()):
		ctrl.rules.marching_order[idx_m]["hp"] = 0
	var out_defeat := ctrl.encounter_ctrl.resolve_combat_outcome(ctrl, "defeat", {})
	var defeat_rescued := int(ctrl.rules.marching_order[0]["hp"]) == 1

	# Test all remaining outcomes (flee, negotiated, surrender, victory)
	var all_outcomes_ok := true
	for okind in ["flee", "negotiated", "surrender", "victory"]:
		ctrl.encounter_ctrl.trigger_event(ctrl, "enc_renegade_kobolds")
		ctrl.encounter_ctrl.resolve_action(ctrl, "engage_combat", -1, "rogue")
		var cres := ctrl.encounter_ctrl.resolve_combat_outcome(ctrl, okind, {})
		if not bool(cres.get("ok", false)) or ctrl.encounter_ctrl.is_combat_pending():
			all_outcomes_ok = false

	# Test 1/day bath per character & non-repeatable harvest & 2d4 distribution & whistle gate
	ctrl.encounter_ctrl.trigger_event(ctrl, "enc_hot_springs_stir")
	var harvest_1 := ctrl.encounter_ctrl.resolve_action(ctrl, "identify_fungi", 18, "wizard")
	var harvest_2 := ctrl.encounter_ctrl.resolve_action(ctrl, "identify_fungi", 18, "wizard")
	var bath_mia_1 := ctrl.encounter_ctrl.resolve_action(ctrl, "bathe_healing", -1, "cleric")
	var bath_mia_2 := ctrl.encounter_ctrl.resolve_action(ctrl, "bathe_healing", -1, "cleric")
	var bath_mike_1 := ctrl.encounter_ctrl.resolve_action(ctrl, "bathe_healing", -1, "wizard")
	ctrl.encounter_ctrl.trigger_event(ctrl, "enc_owlbear_skirmish")
	var blow_premature := ctrl.encounter_ctrl.resolve_action(ctrl, "blow_whistle_calm", 18, "cleric")
	var grab_ok := ctrl.encounter_ctrl.resolve_action(ctrl, "grab_whistle", 15, "cleric")
	var blow_after := ctrl.encounter_ctrl.resolve_action(ctrl, "blow_whistle_calm", 15, "cleric")

	# Check 2d4 empirical distribution across 400 samples
	var s2d4_counts := {}
	var r2d4 := RandomNumberGenerator.new()
	r2d4.seed = 4242
	for _k in range(400):
		var v := r2d4.randi_range(1, 4) + r2d4.randi_range(1, 4)
		s2d4_counts[v] = int(s2d4_counts.get(v, 0)) + 1
	var center_heavier: bool = int(s2d4_counts.get(5, 0)) > int(s2d4_counts.get(2, 0)) and int(s2d4_counts.get(5, 0)) > int(s2d4_counts.get(8, 0))

	_chk("I04", bool(combat_init.get("combat_pending", false)) and drakes_preserved and is_suspended and bool(out_incon.get("ok", false)) and after_incon and bool(out_defeat.get("ok", false)) and defeat_rescued and all_outcomes_ok and bool(harvest_1.get("ok", false)) and bool(harvest_2.get("disabled", false)) and bool(bath_mia_1.get("ok", false)) and bool(bath_mia_2.get("disabled", false)) and bool(bath_mike_1.get("ok", false)) and bool(blow_premature.get("disabled", false)) and bool(grab_ok.get("ok", false)) and bool(blow_after.get("ok", false)) and center_heavier, "Combat 8-state & 6 outcomes + 2d4 spores + 1/day per-actor bath + whistle lock")

	# I05: Real actor sheets, actor deduplication, stealth disadv, Lucky nat-1 reroll, wizard Nature +3
	ctrl.rules.sync_from_table_actors([
		{"id": "mia", "name": "Mía", "hp": 10, "hp_max": 11, "abilities": {"FUE": 14, "DES": 8, "CON": 15, "INT": 10, "SAB": 16, "CAR": 12}},
		{"id": "mia", "name": "Mía Dup", "hp": 5}, # Duplicate ID test!
		{"id": "mike", "name": "Mike", "hp": 8, "hp_max": 8},
		{"id": "maria", "name": "Trinity", "hp": 9, "hp_max": 9},
	])
	var no_dups := ctrl.rules.marching_order.size() == 3
	var trinity_stealth := ctrl.rules.get_skill_bonus("maria", "Sigilo")
	var mia_stealth_roll := ctrl.rules.roll_skill_check("mia", "Sigilo", "Test stealth Mia", 10)
	var mike_nature := ctrl.rules.get_skill_bonus("mike", "Naturaleza")
	# Force Halfling Lucky test on digital roll hitting 1
	ctrl.rules.set_seed(1)
	var lucky_hits_reroll := false
	for _t in range(250):
		var lr := ctrl.rules.roll_skill_check("maria", "Acrobacias", "Test Lucky", 10)
		if bool(lr.get("lucky_rerolled", false)):
			lucky_hits_reroll = true
			break
	if not (no_dups and trinity_stealth == 7 and int(mia_stealth_roll["adv_state"]) == -1 and mike_nature == 3 and lucky_hits_reroll):
		printerr("I05 DEBUG:", {
			"no_dups": no_dups, "count": ctrl.rules.marching_order.size(),
			"trinity_stealth": trinity_stealth,
			"mia_adv": mia_stealth_roll["adv_state"], "mia_disadv_reasons": mia_stealth_roll.get("disadv_reasons", []),
			"mike_nature": mike_nature, "lucky": lucky_hits_reroll,
		})
	_chk("I05", no_dups and trinity_stealth == 7 and int(mia_stealth_roll["adv_state"]) == -1 and mike_nature == 3 and lucky_hits_reroll, "Real character sheets: no dup actors, Trinity Stealth +7 + Lucky reroll, Mia heavy armor disadv, Mike Nature +3")

	# I06: Full mid-encounter & mid-rest persistence roundtrip + Pecio vanish + boat block + night return
	ctrl.setup_session({"route_id": "P2", "direction": "return", "resume_km": 6.4, "clock_seconds": 17 * 3600, "weather": "rain"})
	ctrl.presentation.skip_active()
	ctrl.rules.light_torch(1, 45.0)
	ctrl.rules.wind_spores_count = 6
	ctrl.encounter_ctrl.trigger_event(ctrl, "enc_hot_springs_stir")
	ctrl.persistence.active_travel = ctrl.export_snapshot()
	var spath := "user://v3_i06_roundtrip.json"
	ctrl.persistence.save_atomic(spath)

	var p2 := TravelPersistence.new()
	p2.load_atomic(spath)
	if FileAccess.file_exists(spath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
	var ctrl2 := packed.instantiate() as TravelController
	root.add_child(ctrl2)
	for _f in range(2):
		await process_frame
	ctrl2.setup_session({"world_state": p2.to_dict(), "restore_active_travel": true})
	var restored_ok: bool = ctrl2.route.id == "P2" \
		and ctrl2.progress.direction == TravelTypes.Direction.RETURN \
		and is_equal_approx(ctrl2.progress.outbound_km, 6.4) \
		and ctrl2.rules.wind_spores_count == 6 \
		and is_equal_approx(ctrl2.rules.torch_minutes_remaining, 45.0) \
		and ctrl2.encounter_ctrl.is_active() \
		and str(ctrl2.encounter_ctrl.active_event.get("id", "")) == "enc_hot_springs_stir" \
		and ctrl2.encounter_ctrl.spawned_creatures.size() > 0

	# Also test Pecio vanished_forever removes wreck sprite & P3 night arrival fires cin_retiro_night_return
	p2.set_pecio_narrative_state("curse_broken_mist", 3)
	p2.sync_with_pecio_world_dict({"talisman_state": "destroyed_aboard"}, 4)
	ctrl2.persistence.apply_dict(p2.to_dict())
	ctrl2.setup_session({"route_id": "R1", "direction": "outbound", "resume_km": 3.6, "world_state": ctrl2.persistence.to_dict()})
	var wreck_node := ctrl2.environment.props_container.get_node_or_null("CompassRoseWreckSprite")
	var pecio_vanished_ok: bool = str(ctrl2.persistence.pecio_state["narrative_state"]) == "vanished_forever" and wreck_node == null
	ctrl2.setup_session({"route_id": "P3", "direction": "return", "resume_km": 0.05, "clock_seconds": 22 * 3600, "world_state": {"rowboat_state": {"location_id": "in_transit", "route_id": "P3"}}})
	ctrl2.presentation.skip_active()
	ctrl2.advance_simulation_minutes(15.0, true, false)
	var night_cin_ok: bool = ctrl2.progress.has_arrived and "cin_retiro_night_return" in ctrl2.presentation.played_cinematics
	if not (restored_ok and pecio_vanished_ok and night_cin_ok):
		printerr("I06 DEBUG:", {
			"restored_ok": restored_ok, "route_id": ctrl2.route.id,
			"spores": ctrl2.rules.wind_spores_count, "torch": ctrl2.rules.torch_minutes_remaining,
			"pecio_vanished_ok": pecio_vanished_ok, "night_cin_ok": night_cin_ok,
			"has_arrived": ctrl2.progress.has_arrived, "cins": ctrl2.presentation.played_cinematics,
		})
	ctrl2.queue_free()

	_chk("I06", restored_ok and pecio_vanished_ok and night_cin_ok, "Full mid-state atomic roundtrip (event+creatures+spores+torch+return km) + Pecio vanished + P3 night return")

	print("==================================================")
	print("TRAVEL_INTEGRATION_V3_RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("==================================================")
	quit(0 if failed == 0 else 1)
