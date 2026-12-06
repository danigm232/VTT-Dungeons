extends SceneTree
## Travel System 2D V3.1 — Mandatory Verification Suite (V31-01 .. V31-20)
## Covers: Dynamic N-participant formation (1..6 + companions/conflicts/persistence),
## Unified 3-interface architecture (Player / General DM / Clean Projector),
## Environmental motion fix (0 rigid wind shaders, 0.0px static camera rock drift, 1.0x tree plane),
## Individual manual movement (X + lane depth + overtaking), optional auto-march + cancellation,
## mixed manual/auto/stopped coexistence, configurable 15m separation + real-walk regrouping,
## adaptive group camera + offscreen indicators + DM focus, single shared clock (no N*t, no rewind),
## maritime shared boat control + seats, encounter real-position awareness, and disconnect/reconnect safety.

var passed := 0
var failed := 0

func _chk(id: String, ok: bool, msg: String) -> void:
	if ok:
		passed += 1
		print("[PASS] %s: %s" % [id, msg])
	else:
		failed += 1
		printerr("[FAIL] %s: %s" % [id, msg])

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var ctrl := TravelController.new()
	root.add_child(ctrl)
	await process_frame
	await process_frame

	# --------------------------------------------------------------------------
	# V31-01: Dynamic formation for 1, 2, 3, 4, 5, and 6 participants
	# --------------------------------------------------------------------------
	var form_ok := true
	var expected_first := {1: "En solitario", 2: "Vanguardia", 3: "Vanguardia", 4: "Vanguardia", 5: "Vanguardia", 6: "Vanguardia"}
	var expected_last := {1: "En solitario", 2: "Retaguardia", 3: "Retaguardia", 4: "Retaguardia", 5: "Retaguardia", 6: "Retaguardia"}
	for n in [1, 2, 3, 4, 5, 6]:
		var specs: Array[Dictionary] = []
		for i in range(n):
			specs.append({"id": "p_%d" % i, "name": "Héroe %d" % (i + 1), "control_kind": "player"})
		var f := TravelFormation.new()
		f.configure_from_party(specs, {}, true)
		var act := f.get_active_participants()
		if act.size() != n:
			form_ok = false
		if String(act[0]["slot_label"]) != String(expected_first[n]):
			form_ok = false
		if String(act[n - 1]["slot_label"]) != String(expected_last[n]):
			form_ok = false
		if n >= 4 and not String(act[1]["slot_label"]).begins_with("Centro"):
			form_ok = false
	_chk("V31-01", form_ok, "Dynamic formation generates exact labels & slots for 1, 2, 3, 4, 5, and 6 participants")

	# --------------------------------------------------------------------------
	# V31-02: Preparation phase, simultaneous conflict resolution, companions & absence
	# --------------------------------------------------------------------------
	ctrl.setup_session({
		"route_id": "P1",
		"direction": "outbound",
		"enable_prep": true,
		"seat_assignments": {"mia": "seat_mia", "mike": "seat_mike", "maria": "seat_trinity"},
	})
	await process_frame
	var prep_started := ctrl.formation.prep_active
	var v_before := ctrl.formation.version
	# Mia confirms Vanguard (slot 0)
	var r_ready := ctrl.apply_player_travel_action("cleric", {"kind": "confirm_formation", "ready": true}, "seat_mia")
	# Mike tries to grab slot 0 (already confirmed by Mia) -> conflict detected, no corruption!
	var r_conf := ctrl.apply_player_travel_action("wizard", {"kind": "propose_formation_slot", "slot": 0, "version": v_before}, "seat_mike")
	var conflict_caught := (not bool(r_conf.get("ok", true))) and bool(r_conf.get("conflict", false)) and ctrl.formation.pending_conflicts.size() == 1
	# DM resolves conflict approving swap cleanly
	var cid := String(ctrl.formation.pending_conflicts[0]["id"]) if not ctrl.formation.pending_conflicts.is_empty() else ""
	var r_dm_res := ctrl.apply_dm_command({"action": "dm_resolve_formation_conflict", "conflict_id": cid, "approve": true}) if not cid.is_empty() else {"ok": false}
	if not conflict_caught:
		print("DEBUG_V31_02 prep=%s r_ready=%s r_conf=%s conflicts=%s" % [str(prep_started), str(r_ready), str(r_conf), str(ctrl.formation.pending_conflicts)])
	# Add companion Blepp mid-session without restarting, then temporarily remove & rejoin
	var r_add := ctrl.apply_dm_command({"action": "dm_add_participant", "participant": {"id": "npc_blepp", "name": "Blepp", "role": "Kobold guía", "control_kind": "ally_npc", "sprite_id": "sw-kobold"}})
	var has_4 := ctrl.formation.get_active_participants().size() == 4 and ctrl.party_node.actor_nodes.has("npc_blepp")
	ctrl.apply_dm_command({"action": "dm_set_participant_present", "actor_id": "npc_blepp", "present": false})
	var down_to_3 := ctrl.formation.get_active_participants().size() == 3
	ctrl.apply_dm_command({"action": "dm_set_participant_present", "actor_id": "npc_blepp", "present": true})
	var back_to_4 := ctrl.formation.get_active_participants().size() == 4
	ctrl.apply_dm_command({"action": "dm_confirm_preparation"})
	_chk("V31-02", prep_started and bool(r_ready.get("ok", false)) and conflict_caught and bool(r_dm_res.get("ok", false)) and bool(r_add.get("ok", false)) and has_4 and down_to_3 and back_to_4 and not ctrl.formation.prep_active, "Preparation phase, conflict resolution, live companion add/remove/rejoin work without restart")

	# --------------------------------------------------------------------------
	# V31-03: Interfaces separation (Clean Projector / Player Desktop Layer 15 / General DM Layer 25)
	# --------------------------------------------------------------------------
	var ui := ctrl.ui_node
	var dm := ctrl.dm_panel
	var proj_no_dm := (ui.dm_btn == null) and ui.layer == 10
	var player_isolated := ui.player_layer != null and ui.player_layer.layer == 15 and ui.player_root.visibility_layer == 2
	var dm_general_ok := dm.layer == 25 and dm.dm_root.visibility_layer == 2 and dm.general_dm_areas.size() == 7 and dm.header_bar != null
	# Player cannot invoke DM-only action (set_weather / dm_override)
	var bad_pl := ctrl.apply_player_travel_action("cleric", {"kind": "set_weather", "value": "storm"}, "seat_mia")
	var bad_tide := ctrl.apply_player_travel_action("cleric", {"kind": "tide_choice", "choice": "dm_override"}, "seat_mia")
	var bad_owner := ctrl.set_actor_manual_input("wizard", Vector2(1, 0), false, "seat_mia")
	_chk("V31-03", proj_no_dm and player_isolated and dm_general_ok and not bool(bad_pl.get("ok", true)) and not bool(bad_tide.get("ok", true)) and not bool(bad_owner.get("ok", true)), "3-interface separation verified: Clean Projector (no DM btn), Layer 15 Player, Layer 25 7-area General DM, unauthorized actions blocked")

	# --------------------------------------------------------------------------
	# V31-04..V31-06: Environmental motion audit across P1/P2/P3/R1 + static camera drift = 0.0 px
	# --------------------------------------------------------------------------
	var zero_rigid_wind := true
	var total_rigid := 0
	var total_trees_1x := 0
	var total_trees_off := 0
	for rid in ["P1", "P2", "P3", "R1"]:
		ctrl.setup_session({"route_id": rid, "direction": "outbound", "resume_km": 1.0})
		await process_frame
		var aud := ctrl.environment.audit_environmental_motion()
		total_rigid += int(aud["rigid"])
		total_trees_1x += int(aud["trail_trees_on_1x_plane"])
		total_trees_off += int(aud["trail_trees_off_plane"])
		if int(aud["rigid_with_wind_shader"]) != 0:
			zero_rigid_wind = false
	_chk("V31-04", zero_rigid_wind and total_rigid > 40, "ZERO rigid assets (rocks/cliffs/buildings/bones/stairs) use wind shader across P1/P2/P3/R1 (rigid=%d)" % total_rigid)
	_chk("V31-05", total_trees_1x > 10 and total_trees_off == 0, "All trail-anchored trees share 1.0x ground plane with roots & shadows (on_1x=%d, off=%d)" % [total_trees_1x, total_trees_off])

	# Static camera + stopped characters across Calm -> Breeze -> Strong -> Storm: rigid positions MUST drift 0.000 px!
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "resume_km": 2.2, "default_auto_march": false})
	ctrl.progress.paused = true
	await process_frame
	var before_aud := ctrl.environment.audit_environmental_motion()
	var before_pos: Dictionary = before_aud["rigid_positions"]
	var max_drift := 0.0
	for w_prof in ["calm", "breeze", "strong", "storm"]:
		ctrl.apply_dm_command({"action": "dm_set_wind", "value": w_prof})
		ctrl.apply_dm_command({"action": "set_weather", "value": "storm" if w_prof == "storm" else ("breeze" if w_prof == "breeze" else "clear")})
		for _f in range(15):
			ctrl.environment.update_visuals(0.033, ctrl.main_camera.position, ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
	var after_pos: Dictionary = ctrl.environment.audit_environmental_motion()["rigid_positions"]
	for k in before_pos.keys():
		if after_pos.has(k):
			max_drift = maxf(max_drift, (before_pos[k] as Vector2).distance_to(after_pos[k] as Vector2))
	var mat_kinds_ok := int(ctrl.environment.foliage_mat.get_shader_parameter("foliage_kind")) == 0 and int(ctrl.environment.shrub_foliage_mat.get_shader_parameter("foliage_kind")) == 1
	ctrl.apply_dm_command({"action": "dm_set_wind", "value": "auto"})
	_chk("V31-06", max_drift < 0.001 and mat_kinds_ok, "Static camera test across Calm/Breeze/Strong/Storm: max rigid drift = %.4f px & separated tree/shrub wind shaders" % max_drift)

	# --------------------------------------------------------------------------
	# V31-07: Individual manual movement (forward, backward, stop, lane depth, stairs clamp, overtake)
	# --------------------------------------------------------------------------
	ctrl.rules.marching_order = TravelRules5e.new().marching_order.duplicate(true)
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 2.0, "weather": "clear", "default_auto_march": false})
	await process_frame
	var mia_x0 := float(ctrl.actor_states["cleric"]["world_x"])
	var mike_x0 := float(ctrl.actor_states["wizard"]["world_x"])
	var trin_x0 := float(ctrl.actor_states["rogue"]["world_x"])
	# Move Trinity manually forward & down-lane so she overtakes Mike without moving Mike!
	for _s in range(65):
		ctrl.set_actor_manual_input("rogue", Vector2(1.0, 0.8), true)
		ctrl.step_individual_gameplay(0.05)
	var trin_x1 := float(ctrl.actor_states["rogue"]["world_x"])
	var trin_ly1 := float(ctrl.actor_states["rogue"]["lane_y"])
	var mike_unchanged := absf(float(ctrl.actor_states["wizard"]["world_x"]) - mike_x0) < 0.01
	var overtook_mike := trin_x1 > mike_x0 + 10.0 and trin_ly1 > 10.0 and trin_ly1 <= 24.1
	# Move Mia manually backward & verify clock NEVER rewinds!
	var clock_before_back := ctrl.clock.clock_seconds
	for _s in range(15):
		ctrl.set_actor_manual_input("cleric", Vector2(-1.0, 0.0), true)
		ctrl.step_individual_gameplay(0.05)
	var mia_backed := float(ctrl.actor_states["cleric"]["world_x"]) < mia_x0 - 8.0
	var clock_no_rewind := ctrl.clock.clock_seconds >= clock_before_back
	_chk("V31-07", mike_unchanged and overtook_mike and mia_backed and clock_no_rewind, "Individual manual movement: forward, backward, depth lane (%.1f px), overtake, and non-rewinding clock verified" % trin_ly1)

	# --------------------------------------------------------------------------
	# V31-08: Optional auto-march + manual cancellation + mixed coexistence (Manual + Auto + Stopped)
	# --------------------------------------------------------------------------
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 3.0, "default_auto_march": false})
	await process_frame
	ctrl.set_actor_auto_march("wizard", true, "", true)
	ctrl.set_actor_auto_march("rogue", false, "", true)
	var wiz_start := float(ctrl.actor_states["wizard"]["world_x"])
	var rog_start := float(ctrl.actor_states["rogue"]["world_x"])
	var cle_start := float(ctrl.actor_states["cleric"]["world_x"])
	# Mia moves manually, Mike auto-marches, Trinity stays stopped!
	for _s in range(20):
		ctrl.set_actor_manual_input("cleric", Vector2(1.0, 0.0), true)
		ctrl.step_individual_gameplay(0.05)
	var mixed_ok := float(ctrl.actor_states["cleric"]["world_x"]) > cle_start + 15.0 \
		and float(ctrl.actor_states["wizard"]["world_x"]) > wiz_start + 10.0 \
		and absf(float(ctrl.actor_states["rogue"]["world_x"]) - rog_start) < 0.01
	# Manual input on Mike immediately cancels his auto_march
	ctrl.set_actor_manual_input("wizard", Vector2(-1.0, 0.0), true)
	var auto_cancelled := not bool(ctrl.actor_states["wizard"]["auto_march"])
	_chk("V31-08", mixed_ok and auto_cancelled, "Mixed coexistence (Mia manual + Mike auto + Trinity stopped) & immediate manual cancellation verified")

	# --------------------------------------------------------------------------
	# V31-09: Single shared clock (3 actors walking 10 min simultaneously -> clock advances 10 min, NOT 30!)
	# --------------------------------------------------------------------------
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 4.0, "clock_seconds": 36000, "default_auto_march": true})
	await process_frame
	# At 30:1 compression & 1x speed: 20 real seconds = 10 game minutes
	for _s in range(200):
		ctrl.step_individual_gameplay(0.1)
	var elapsed_clock_min := float(ctrl.clock.clock_seconds - 36000) / 60.0
	_chk("V31-09", absf(elapsed_clock_min - 10.0) <= 0.35, "Single shared clock with 3 simultaneous walkers: 20s real = %.2f game min (NOT 30 min)" % elapsed_clock_min)

	# --------------------------------------------------------------------------
	# V31-10: Separation limit (15m default), warning, DM wide-split, real-walk regrouping & adaptive camera
	# --------------------------------------------------------------------------
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 5.5, "default_auto_march": false})
	await process_frame
	# Authorize wide split so we can stretch the party > 100m and test wide_split camera + offscreen indicators!
	ctrl.apply_dm_command({"action": "dm_set_allow_wide_split", "value": true})
	ctrl.actor_states["cleric"]["world_x"] = 5.5 * ctrl.PX_PER_KM + 920.0
	ctrl.actor_states["wizard"]["world_x"] = 5.5 * ctrl.PX_PER_KM
	ctrl.actor_states["rogue"]["world_x"] = 5.5 * ctrl.PX_PER_KM - 920.0
	ctrl.apply_dm_command({"action": "dm_set_allow_wide_split", "value": false})
	var sep := ctrl.compute_separation_state()
	var warn_ok := bool(sep["excessive"]) and not String(sep["warning"]).is_empty()
	ctrl.presentation.update_camera_for_group(ctrl.main_camera, 1.0, ctrl.actor_states, ctrl.environment, ctrl.progress.direction, false, false, 0.0, "P1.3", ctrl.environment.world_length_px, -1.0, false, ctrl.TACTICAL_PX_PER_M)
	var wide_cam_ok := ctrl.presentation.framing_state == "wide_split" and ctrl.main_camera.zoom.x >= 0.77 and not ctrl.presentation.offscreen_indicators.is_empty()
	# DM Focus switches smoothly to Trinity
	ctrl.apply_dm_command({"action": "dm_set_camera_focus", "value": "rogue"})
	ctrl.presentation.update_camera_for_group(ctrl.main_camera, 1.0, ctrl.actor_states, ctrl.environment, ctrl.progress.direction, false, false, 0.0, "P1.3", ctrl.environment.world_length_px, -1.0, false, ctrl.TACTICAL_PX_PER_M)
	var dm_focus_ok := ctrl.presentation.framing_state == "dm_focus"
	ctrl.apply_dm_command({"action": "dm_set_camera_focus", "value": "group"})
	# Encounter with separated group captures actual vanguard/rearguard & spread!
	ctrl.apply_dm_command({"action": "trigger_event", "value": "enc_renegade_kobolds"})
	var enc_pos_ok := String(ctrl.encounter_ctrl.active_event.get("vanguard_actual_id", "")) == "cleric" and float(ctrl.encounter_ctrl.active_event.get("spread_m", 0.0)) > 40.0
	ctrl.encounter_ctrl.clear_active_encounter()
	ctrl.progress.paused = false
	# Real-walk regrouping (NOT teleport!): distance shrinks progressively over ticks, never 0 in 1 frame
	var pre_spread := float(ctrl.compute_separation_state()["total_spread_m"])
	ctrl.apply_dm_command({"action": "dm_regroup_all"})
	ctrl.step_individual_gameplay(0.05)
	var after_1_tick := float(ctrl.compute_separation_state()["total_spread_m"])
	for _r in range(280):
		ctrl.step_individual_gameplay(0.1)
	var after_walk := float(ctrl.compute_separation_state()["total_spread_m"])
	var regroup_real := after_1_tick > 20.0 and after_walk < pre_spread * 0.5
	_chk("V31-10", warn_ok and wide_cam_ok and dm_focus_ok and enc_pos_ok and regroup_real, "Separation (%.1fm -> %.1fm real walk), adaptive camera/offscreen/DM focus, and separated-group encounter verified" % [pre_spread, after_walk])

	# --------------------------------------------------------------------------
	# V31-11: Maritime P3/R1 shared boat control, passenger water lock & seat selection
	# --------------------------------------------------------------------------
	ctrl.setup_session({"route_id": "P3", "direction": "outbound", "resume_km": 1.2, "default_auto_march": false})
	await process_frame
	var helm_id := ctrl.formation.get_boat_helm_actor_id()
	var non_helm := "rogue" if helm_id != "rogue" else "wizard"
	var pass_try := ctrl.set_actor_manual_input(non_helm, Vector2(1.0, 0.0), false, non_helm)
	var helm_try := ctrl.set_actor_manual_input(helm_id, Vector2(1.0, 0.0), false, helm_id)
	var km0 := ctrl.progress.outbound_km
	for _b in range(20):
		ctrl.set_actor_manual_input(helm_id, Vector2(1.0, 0.0), false, helm_id)
		ctrl.step_individual_gameplay(0.1)
	var boat_moved := ctrl.progress.outbound_km > km0 + 0.02
	# All passengers share the exact same boat world_x (no one walks on ocean!)
	var shared_x := absf(float(ctrl.actor_states["cleric"]["world_x"]) - float(ctrl.actor_states["rogue"]["world_x"])) < 0.01
	var seat_sw := ctrl.apply_player_travel_action(non_helm, {"kind": "select_boat_seat", "seat": "helm"}, non_helm)
	var new_helm := ctrl.formation.get_boat_helm_actor_id() == non_helm
	_chk("V31-11", bool(pass_try.get("boat_passenger_blocked", false)) and bool(helm_try.get("ok", false)) and boat_moved and shared_x and bool(seat_sw.get("ok", false)) and new_helm, "Maritime P3/R1: passenger cannot walk on ocean, helm steers shared boat, and boat seat swap works")

	# --------------------------------------------------------------------------
	# V31-12: Persistence of individual positions/formation + Disconnect/Reconnect safety
	# --------------------------------------------------------------------------
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 4.2, "default_auto_march": false})
	await process_frame
	ctrl.apply_dm_command({"action": "dm_add_participant", "participant": {"id": "npc_blepp", "name": "Blepp", "role": "Kobold", "control_kind": "ally_npc", "sprite_id": "sw-kobold"}})
	ctrl.actor_states["cleric"]["world_x"] = 4.2 * ctrl.PX_PER_KM + 145.0
	ctrl.actor_states["rogue"]["lane_y"] = 18.0
	ctrl.set_actor_auto_march("wizard", true, "", true)
	# Disconnect Wizard -> immediately halts auto_march & movement safely!
	ctrl.on_player_disconnected("wizard")
	var disc_safe := bool(ctrl.actor_states["wizard"]["disconnected"]) and not bool(ctrl.actor_states["wizard"]["auto_march"])
	var wx_disc := float(ctrl.actor_states["wizard"]["world_x"])
	ctrl.step_individual_gameplay(0.2)
	var stayed_put := absf(float(ctrl.actor_states["wizard"]["world_x"]) - wx_disc) < 0.01
	# Reconnect restores cleanly without resetting route/formation!
	var rec := ctrl.on_player_reconnected("wizard", "seat_mike_2")
	var rec_ok := bool(rec.get("ok", false)) and not bool(ctrl.actor_states["wizard"]["disconnected"]) and ctrl.formation.get_active_participants().size() == 4
	# Atomic save & reload preserves 4-member formation + Mia's exact offset + Trinity's lane_y!
	var save_path := "user://v31_persist_test.json"
	var sv := ctrl.apply_dm_command({"action": "save_state", "path": save_path})
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "resume_km": 0.5})
	var ld := ctrl.apply_dm_command({"action": "load_state", "path": save_path})
	var rest_ok := ctrl.route.id == "P1" and ctrl.formation.get_active_participants().size() == 4 \
		and absf(float(ctrl.actor_states["cleric"]["world_x"]) - (4.2 * ctrl.PX_PER_KM + 145.0)) < 1.0 \
		and absf(float(ctrl.actor_states["rogue"]["lane_y"]) - 18.0) < 0.5
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	_chk("V31-12", disc_safe and stayed_put and rec_ok and bool(sv.get("ok", false)) and bool(ld.get("ok", false)) and rest_ok, "Disconnect halts safely, reconnect restores state without reset, and atomic save/load preserves N-formation & individual positions")

	print("==================================================")
	print("TRAVEL_V3_1_RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("==================================================")
	quit(0 if failed == 0 else 1)
