class_name TravelController
extends Node2D
## Main orchestrator for Dungeons Travel System 2D V2.
## Connects route config, continuous 30:1 progress, 5e rules, 6h tides, weather, clock,
## 9-layer Parallax2D environment, party actors, rowboat vehicle, encounters, audio,
## cinematography, persistence, Player/Projector UI, and DM Control Panel.

signal travel_completed(target_info: Dictionary, snapshot: Dictionary)
signal camp_detour_requested(camp_map_id: String, resume_snapshot: Dictionary)
signal combat_pause_requested(encounter_cfg: Dictionary, resume_snapshot: Dictionary)
signal state_changed(snapshot: Dictionary)

const PX_PER_KM := 960.0

@onready var main_camera: Camera2D = get_node_or_null("MainCamera") as Camera2D
var environment: TravelEnvironment = null

var route: TravelRoute = null
var routes_catalog: Dictionary = {} ## route_id -> TravelRoute
var progress := TravelProgress.new()
var clock := TravelClock.new()
var tide := TravelTide.new()
var weather := TravelWeather.new()
var rules := TravelRules5e.new()
var persistence := TravelPersistence.new()
var presentation := TravelPresentation.new()

var party_node: TravelParty = null
var vehicle_node: Node2D = null
var audio_node: TravelAudio = null
var encounter_ctrl: TravelEncounter = null
var ui_node: TravelUI = null
var dm_panel: TravelDMController = null

var initialized: bool = false
var _emit_accum: float = 0.0
var _arrived_dispatched: bool = false
var _last_eval_tide: Dictionary = {}
var _last_tide_outcome: String = ""
var _selected_actor_id: String = "cleric"

func _ready() -> void:
	if main_camera == null:
		main_camera = Camera2D.new()
		main_camera.name = "MainCamera"
		main_camera.enabled = true
		add_child(main_camera)
	main_camera.make_current()

	environment = get_node_or_null("Environment") as TravelEnvironment
	if environment == null:
		environment = TravelEnvironment.new()
		environment.name = "Environment"
		add_child(environment)

	_ensure_party_node()
	_connect_subsystems()

	# Auto-boot standalone session if not driven externally by StormwreckTable
	if not initialized:
		call_deferred("_auto_boot_default")

func _ensure_party_node() -> void:
	if party_node != null and is_instance_valid(party_node):
		return
	party_node = TravelParty.new()
	party_node.name = "TravelParty"
	if environment and environment.actors_slot:
		environment.actors_slot.add_child(party_node)
	else:
		add_child(party_node)
	if vehicle_node == null or not is_instance_valid(vehicle_node):
		vehicle_node = TravelVehicle.new()
		vehicle_node.name = "TravelVehicle"
		if environment and environment.actors_slot:
			environment.actors_slot.add_child(vehicle_node)
		else:
			add_child(vehicle_node)
	if audio_node == null or not is_instance_valid(audio_node):
		audio_node = TravelAudio.new()
		audio_node.name = "TravelAudio"
		add_child(audio_node)
	if encounter_ctrl == null:
		encounter_ctrl = TravelEncounter.new()
		if environment and environment.actors_slot:
			encounter_ctrl.attach_world_slot(environment.actors_slot)
	if ui_node == null or not is_instance_valid(ui_node):
		ui_node = TravelUI.new()
		ui_node.name = "TravelUI"
		ui_node.bind_controller(self)
		add_child(ui_node)
		ui_node.player_action_selected.connect(func(aid: String):
			if encounter_ctrl:
				var out := encounter_ctrl.resolve_action(self, aid, -1, _selected_actor_id)
				if encounter_ctrl.is_active():
					encounter_ctrl.active_event["last_outcome_summary"] = String(out.get("summary", ""))
				emit_snapshot()
		)
		ui_node.actor_selected.connect(func(aid: String):
			_selected_actor_id = TravelRules5e.canonical_actor_id(aid)
			if encounter_ctrl:
				encounter_ctrl.set_selected_actor(_selected_actor_id)
			emit_snapshot()
		)
		ui_node.tide_choice_selected.connect(func(cid: String):
			execute_tide_tactical_choice(cid, _selected_actor_id, false)
		)
		ui_node.dm_toggle_requested.connect(func():
			if dm_panel:
				dm_panel.toggle_panel()
		)
	if dm_panel == null or not is_instance_valid(dm_panel):
		dm_panel = TravelDMController.new()
		dm_panel.name = "TravelDMController"
		dm_panel.bind_controller(self)
		add_child(dm_panel)

func _connect_subsystems() -> void:
	if not progress.segment_changed.is_connected(_on_segment_changed):
		progress.segment_changed.connect(_on_segment_changed)
	if not progress.arrived.is_connected(_on_progress_arrived):
		progress.arrived.connect(_on_progress_arrived)
	if not tide.tide_warning_triggered.is_connected(_on_tide_warning):
		tide.tide_warning_triggered.connect(_on_tide_warning)
	if not weather.thunder_triggered.is_connected(_on_thunder_triggered):
		weather.thunder_triggered.connect(_on_thunder_triggered)

func _on_thunder_triggered(strength: float) -> void:
	if audio_node != null and audio_node.has_method("play_thunder"):
		audio_node.play_thunder(strength)

func _auto_boot_default() -> void:
	if initialized:
		return
	var cfg := {"route_id": "P1", "direction": "outbound"}
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--travel-route="):
			cfg["route_id"] = a.trim_prefix("--travel-route=")
		elif a.begins_with("--travel-dir="):
			cfg["direction"] = a.trim_prefix("--travel-dir=")
		elif a.begins_with("--travel-hour="):
			cfg["clock_seconds"] = int(float(a.trim_prefix("--travel-hour=")) * 3600.0)
		elif a.begins_with("--travel-weather="):
			cfg["weather"] = a.trim_prefix("--travel-weather=")
	# Check if StormwreckTable holds pending travel config
	var tbl := get_node_or_null("/root/StormwreckTable")
	if tbl != null and tbl.has_method("consume_pending_travel_config"):
		var table_cfg: Dictionary = tbl.consume_pending_travel_config()
		if not table_cfg.is_empty():
			cfg = table_cfg
	setup_session(cfg)

func register_routes_catalog(catalog: Dictionary) -> void:
	routes_catalog = catalog.duplicate()

func setup_session(cfg: Dictionary) -> void:
	initialized = true
	_arrived_dispatched = false

	# Load Stormwreck routes catalog automatically if empty and available
	if routes_catalog.is_empty():
		var routes_script_path := TravelResourceResolver.resolve_travel_asset("campaigns/stormwreck/stormwreck_routes.gd")
		if FileAccess.file_exists(routes_script_path) or ResourceLoader.exists(routes_script_path):
			var rs = load(routes_script_path)
			if rs != null and rs.has_method("build_all_routes"):
				routes_catalog = rs.call("build_all_routes")

	# Fallback minimal route for standalone smoke test before Fase 3 populates Stormwreck routes
	if routes_catalog.is_empty():
		routes_catalog["P1"] = TravelRoute.from_dict({
			"id": "P1",
			"display_name": "Retiro — Pleamar por los acantilados",
			"origin_map_id": "retiro",
			"origin_spawn_id": "from_pleamar_high",
			"destination_map_id": "pleamar",
			"destination_spawn_id": "from_pleamar_high",
			"transport_mode": "foot",
			"segments": [
				{"id": "P1.1", "display_name": "Salida del Retiro", "km": 1.5, "base_minutes": 20.0, "biome_id": "retiro_cliffs", "cinematic_trigger": "cin_retiro_departure"},
				{"id": "P1.2", "display_name": "Cornisa de pinos", "km": 3.0, "base_minutes": 40.0, "biome_id": "retiro_cliffs", "allow_camp_id": "camp-forest-pleamar"},
				{"id": "P1.3", "display_name": "Cresta basáltica", "km": 3.0, "base_minutes": 40.0, "biome_id": "high_basalt_cliffs", "cinematic_trigger": "cin_cliffs_vista"},
				{"id": "P1.4", "display_name": "Escaleras de 60 m hacia Pleamar", "km": 3.0, "base_minutes": 40.0, "biome_id": "high_basalt_cliffs", "cinematic_trigger": "cin_pleamar_cliff_descent"},
			],
		})

	if cfg.has("world_state") and typeof(cfg["world_state"]) == TYPE_DICTIONARY:
		persistence.apply_dict(cfg["world_state"])

	var resume_snap: Dictionary = cfg.get("resume_snapshot", {})
	if resume_snap.is_empty() and bool(cfg.get("restore_active_travel", false)):
		resume_snap = persistence.active_travel.duplicate(true)
	if cfg.has("clock_seconds"):
		clock.set_clock(int(cfg["clock_seconds"]), int(cfg.get("day_count", 1)))
	elif not resume_snap.is_empty() and resume_snap.has("clock"):
		clock.apply_dict(resume_snap["clock"])
	if cfg.has("weather"):
		var wv = cfg["weather"]
		var ws := TravelTypes.weather_to_string(int(wv)) if typeof(wv) == TYPE_INT else str(wv)
		weather.set_weather(ws, true)
	elif not resume_snap.is_empty() and resume_snap.has("weather"):
		weather.set_weather(String(resume_snap["weather"].get("weather_str", "clear")), true)
	if cfg.has("tide_override"):
		tide.set_manual_override(String(cfg["tide_override"]))
	elif not resume_snap.is_empty() and resume_snap.has("tide") and resume_snap["tide"].has("manual_override"):
		tide.manual_override = int(resume_snap["tide"]["manual_override"])
	if not resume_snap.is_empty() and resume_snap.has("rules"):
		rules.apply_dict(resume_snap["rules"])
	if cfg.has("actors") and typeof(cfg["actors"]) == TYPE_ARRAY:
		rules.sync_from_table_actors(cfg["actors"])
	if cfg.has("seed"):
		rules.set_seed(int(cfg["seed"]))

	var rid := String(cfg.get("route_id", resume_snap.get("route_id", "P1")))
	var dir := TravelTypes.direction_from_string(String(cfg.get("direction", resume_snap.get("direction", "outbound"))))
	route = routes_catalog.get(rid, routes_catalog.values()[0])

	var initial_km := float(cfg.get("resume_km", resume_snap.get("outbound_km", -1.0)))
	progress.start_route(route, dir, initial_km)
	if not resume_snap.is_empty() and resume_snap.has("progress"):
		progress.apply_dict(resume_snap["progress"])
	if route.requires_rowboat:
		persistence.set_rowboat_location("in_transit", route.id)

	environment.build_scenery_for_route(route, PX_PER_KM, persistence)
	party_node.rebuild_party(rules.marching_order)
	_sync_actor_world_positions()
	_last_eval_tide = tide.evaluate(clock, progress.current_segment)
	var init_anchor := _current_world_anchor()
	var init_cam_y := environment.get_recommended_camera_y(init_anchor.x)
	presentation.update_camera(main_camera, 1.0, init_anchor.x, init_cam_y, progress.direction, false, route.transport_mode == TravelTypes.TransportMode.BOAT, weather.get_wave_choppiness())
	var initial_visuals := environment.update_visuals(0.016, main_camera.position, progress.current_segment, clock, weather, tide, presentation)

	if vehicle_node != null and vehicle_node.has_method("configure_for_route"):
		vehicle_node.call("configure_for_route", route, progress.direction, rules.marching_order, clock)
		vehicle_node.call("update_vessel", init_anchor, progress.direction, weather, clock, tide, false, 0.0, initial_visuals, _compute_dock_calm_factor())
	if audio_node != null and audio_node.has_method("sync_segment"):
		audio_node.call("sync_segment", progress.current_segment, weather, clock)
	if encounter_ctrl != null and encounter_ctrl.has_method("prepare_route"):
		encounter_ctrl.call("prepare_route", route, progress.direction, rules)
		if not resume_snap.is_empty() and resume_snap.has("encounter_data"):
			encounter_ctrl.apply_dict(resume_snap["encounter_data"], self)
			if not resume_snap.get("active_actor_id", "").is_empty():
				_selected_actor_id = TravelRules5e.canonical_actor_id(String(resume_snap["active_actor_id"]))
				encounter_ctrl.set_selected_actor(_selected_actor_id)

	_last_tide_outcome = String(resume_snap.get("last_tide_outcome", ""))
	emit_snapshot()

func _current_world_anchor() -> Vector2:
	var x := clampf(progress.outbound_km * PX_PER_KM, 180.0, maxf(400.0, environment.world_length_px - 180.0))
	var gy := environment.sample_ground_y(x) if environment != null else TravelEnvironment.PATH_Y
	return Vector2(x, gy)

func _sync_actor_world_positions(dt: float = 0.016, vis_env: Dictionary = {}, is_rowing: bool = false) -> void:
	var anchor := _current_world_anchor()
	var is_boat := (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	if party_node:
		party_node.position = Vector2(anchor.x, 0.0)
		var is_moving := not progress.paused and not progress.manual_mode and not progress.has_arrived and not presentation.is_cinematic_active()
		party_node.set_travel_state(progress.direction, is_moving, rules.pace, rules.active_torches > 0, is_boat, progress.playback_speed)
		party_node.layout_formation(environment, anchor.x)
	if vehicle_node != null and vehicle_node.has_method("update_vessel") and not vis_env.is_empty():
		var dock_calm := _compute_dock_calm_factor()
		vehicle_node.call("update_vessel", anchor, progress.direction, weather, clock, tide, is_rowing, dt, vis_env, dock_calm)

func _compute_dock_calm_factor() -> float:
	if route == null or route.transport_mode != TravelTypes.TransportMode.BOAT:
		return 0.0
	var dist_origin := progress.outbound_km
	var dist_dest := maxf(0.0, route.total_km - progress.outbound_km)
	var min_edge := minf(dist_origin, dist_dest)
	return clampf(1.0 - (min_edge / 0.35), 0.0, 1.0)

func _check_milestone_cinematics() -> void:
	if route == null or route.id != "P1" or presentation.is_cinematic_active():
		return
	var km := progress.outbound_km
	if progress.direction == TravelTypes.Direction.OUTBOUND:
		if km >= 2.72 and km <= 3.18:
			presentation.trigger_cinematic("cin_forest_clearing")
		elif km >= 9.65 and km <= 10.20:
			presentation.trigger_cinematic("cin_pleamar_b1_arrival")
	else:
		if km <= 1.15 and km >= 0.20:
			presentation.trigger_cinematic("cin_retiro_homecoming")

func advance_simulation_minutes(total_minutes: float, obey_pause_events: bool = true, stationary_only: bool = false, stop_on_segment_change: bool = false) -> Dictionary:
	var summary := {
		"game_minutes_delta": 0.0,
		"km_delta": 0.0,
		"forced_march_checks": [],
		"segment_changed": false,
		"arrived": false,
		"stopped_reason": "",
	}
	if route == null or total_minutes <= 0.0:
		return summary

	var remaining := total_minutes
	var guard := 0
	while remaining > 0.0001 and guard < 240:
		guard += 1
		_last_eval_tide = tide.evaluate(clock, progress.current_segment)
		if obey_pause_events:
			if encounter_ctrl and encounter_ctrl.is_active():
				progress.paused = true
				summary["stopped_reason"] = "encounter_active"
				break
			if not stationary_only and bool(_last_eval_tide.get("blocked", false)):
				progress.paused = true
				summary["stopped_reason"] = "tide_blocked"
				break
			if not stationary_only and progress.has_arrived:
				summary["stopped_reason"] = "arrived"
				break

		var chunk := minf(remaining, 5.0)
		var actual_min := chunk
		if not stationary_only:
			var mult := rules.get_effective_speed_multiplier(
				route.transport_mode,
				weather.current_kind,
				bool(_last_eval_tide.get("difficult_terrain", false))
			)
			var step := progress.advance_game_minutes(chunk, mult)
			actual_min = float(step.get("game_minutes_delta", 0.0))
			summary["km_delta"] = float(summary["km_delta"]) + float(step.get("km_delta", 0.0))
			if bool(step.get("segment_changed", false)):
				summary["segment_changed"] = true
			if bool(step.get("arrived", false)):
				summary["arrived"] = true
			if actual_min <= 0.0001:
				break
			clock.advance_game_minutes(actual_min)
			var fm := rules.tick_travel_minutes(actual_min)
			if not fm.is_empty():
				(summary["forced_march_checks"] as Array).append_array(fm)
			weather.advance_minutes(actual_min)
			_last_eval_tide = tide.evaluate(clock, progress.current_segment)
			if encounter_ctrl and encounter_ctrl.has_method("step_travel"):
				encounter_ctrl.call("step_travel", self, actual_min)
		else:
			clock.advance_game_minutes(actual_min)
			rules.tick_passive_minutes(actual_min)
			weather.advance_minutes(actual_min)
			_last_eval_tide = tide.evaluate(clock, progress.current_segment)

		summary["game_minutes_delta"] = float(summary["game_minutes_delta"]) + actual_min
		remaining = maxf(0.0, remaining - actual_min)

		if obey_pause_events:
			if encounter_ctrl and encounter_ctrl.is_active():
				summary["stopped_reason"] = "encounter_active"
				break
			if bool(summary["arrived"]):
				summary["stopped_reason"] = "arrived"
				break
			if stop_on_segment_change and bool(summary["segment_changed"]):
				summary["stopped_reason"] = "segment_changed"
				break

	return summary

func _process(dt: float) -> void:
	if not initialized or route == null:
		return
	weather.update(dt)
	_last_eval_tide = tide.evaluate(clock, progress.current_segment)

	var can_advance := not progress.paused and not progress.manual_mode and not progress.has_arrived \
		and not bool(_last_eval_tide.get("blocked", false)) and not presentation.is_cinematic_active() \
		and not (encounter_ctrl != null and encounter_ctrl.is_active())
	if can_advance:
		var game_min_delta := (dt * progress.playback_speed * TravelTypes.TIME_COMPRESSION_RATIO) / 60.0
		if game_min_delta > 0.0:
			advance_simulation_minutes(game_min_delta, true, false)
			_check_milestone_cinematics()

	var anchor := _current_world_anchor()
	var is_boat := (route.transport_mode == TravelTypes.TransportMode.BOAT)
	var is_moving := not progress.paused and not progress.manual_mode and not progress.has_arrived and not presentation.is_cinematic_active() and can_advance
	var cam_y := environment.get_recommended_camera_y(anchor.x) if environment != null else 450.0
	var seg_id := progress.current_segment.id if progress.current_segment != null else ""
	var enc_focus_x := encounter_ctrl.get_focus_world_x() if (encounter_ctrl != null and encounter_ctrl.is_active()) else -1.0
	presentation.update_camera(main_camera, dt, anchor.x, cam_y, progress.direction, is_moving, is_boat, weather.get_wave_choppiness(), seg_id, environment.world_length_px if environment != null else 0.0, enc_focus_x, weather.reduced_effects)
	var vis := environment.update_visuals(dt, main_camera.position, progress.current_segment, clock, weather, tide, presentation, is_moving)
	_sync_actor_world_positions(dt, vis, is_moving)
	if party_node:
		var ldir_x := float(vis.get("light_dir_x", 0.0))
		var party_extras := {
			"rim_strength": float(vis.get("rim_strength", 0.0)),
			"light_dir_x": ldir_x,
			"shadow_skew_x": -ldir_x,
			"shadow_alpha": 0.44,
			"storm_flash": float(vis.get("storm_flash", 0.0)),
		}
		party_node.apply_environment_visuals(vis["env_tint"], vis["wetness"], vis["darkness"], vis["rim_color"], party_extras)
	if encounter_ctrl != null and encounter_ctrl.is_active():
		encounter_ctrl.apply_environment_visuals(vis, environment, clock, weather)
	if audio_node != null and audio_node.has_method("update_audio"):
		audio_node.call("update_audio", dt, is_moving, rules.pace, progress.current_segment, weather, clock, progress.outbound_km, progress.direction, is_boat)

	_emit_accum += dt
	if _emit_accum >= 0.25:
		_emit_accum = 0.0
		emit_snapshot()

func _on_segment_changed(_old_seg: TravelSegment, new_seg: TravelSegment) -> void:
	if new_seg == null:
		return
	if not new_seg.cinematic_trigger.is_empty():
		presentation.trigger_cinematic(new_seg.cinematic_trigger)
	elif new_seg.id == "P1.2" and progress.direction == TravelTypes.Direction.OUTBOUND:
		presentation.trigger_cinematic("cin_forest_entry")
	if audio_node != null and audio_node.has_method("sync_segment"):
		audio_node.call("sync_segment", new_seg, weather, clock)
	emit_snapshot()

func _on_tide_warning(_mins_left: float, _seg: TravelSegment) -> void:
	presentation.trigger_cinematic("cin_tide_surge")
	emit_snapshot()

func _on_progress_arrived(target_info: Dictionary) -> void:
	if _arrived_dispatched:
		return
	_arrived_dispatched = true
	if route and route.requires_rowboat:
		var moor := "pleamar_b1" if (target_info.get("map_id") == "pleamar") else ("pecio_south" if target_info.get("map_id") == "pecio" else "retiro_pier")
		persistence.set_rowboat_location(moor, "")
	if route and route.id == "P3" and progress.direction == TravelTypes.Direction.RETURN and clock.is_night_or_dusk():
		presentation.trigger_cinematic("cin_retiro_night_return")
	emit_snapshot()
	travel_completed.emit(target_info, export_snapshot())

func execute_tide_tactical_choice(choice_id: String, actor_id: String = "", allow_dm_override: bool = false) -> Dictionary:
	var chosen_actor := TravelRules5e.canonical_actor_id(actor_id if not actor_id.is_empty() else _selected_actor_id)
	var seg := progress.current_segment
	match choice_id:
		"climb_to_p1":
			var link: Dictionary = TravelTypes.P2_TO_P1_LINKS.get(seg.id if seg else "", {})
			if link.is_empty() and seg and not seg.escape_to_route_id.is_empty():
				link = {
					"from_segment": seg.id,
					"to_route": seg.escape_to_route_id,
					"to_segment": seg.escape_to_segment_id if not seg.escape_to_segment_id.is_empty() else "P1.3",
					"target_outbound_km": 5.8,
					"elevation_m": 60,
					"duration_minutes": 20.0,
					"athletics_dc": 11,
					"rope_dc": 8,
				}
			if not link.is_empty() and routes_catalog.has(String(link["to_route"])):
				var dc := int(link.get("athletics_dc", 11))
				var roll := rules.roll_skill_check(chosen_actor, "Atletismo", "Ascenso geográfico %s → %s (+%d m)" % [String(link["from_segment"]), String(link["to_segment"]), int(link.get("elevation_m", 60))], dc)
				var climb_min := float(link.get("duration_minutes", 20.0))
				advance_simulation_minutes(climb_min, false, true)
				rules.daily_march_minutes += climb_min
				var target_route: TravelRoute = routes_catalog[String(link["to_route"])]
				var target_km := float(link.get("target_outbound_km", 5.8))
				route = target_route
				progress.switch_branch_to_km(target_route, target_km)
				persistence.route_switches.append({
					"from": String(link["from_segment"]),
					"to": String(link["to_segment"]),
					"outbound_km": target_km,
					"elevation_m": int(link.get("elevation_m", 60)),
					"duration_minutes": climb_min,
					"actor_id": chosen_actor,
					"success": bool(roll["success"]),
				})
				environment.build_scenery_for_route(route, PX_PER_KM, persistence)
				_sync_actor_world_positions()
				if roll["success"]:
					_last_tide_outcome = "%s asciende %d m (%s → %s, %d min)." % [roll["actor_name"], int(link.get("elevation_m", 60)), String(link["from_segment"]), String(link["to_segment"]), int(climb_min)]
				else:
					# 1.3: Do NOT automatically exhaust all members on failure; flag for DM adjudication
					_last_tide_outcome = "Ascenso difícil de %s (%d vs CD %d): llega a %s (+%d m); el DM decide si pierde equipo o sufre daño/agotamiento." % [roll["actor_name"], int(roll["total"]), dc, String(link["to_segment"]), int(link.get("elevation_m", 60))]
				emit_snapshot()
				return {
					"ok": true,
					"switched_to": target_route.id,
					"segment": String(link["to_segment"]),
					"outbound_km": target_km,
					"elevation_m": int(link.get("elevation_m", 60)),
					"duration_minutes": climb_min,
					"needs_dm_consequence": not bool(roll["success"]),
					"roll": roll,
				}
		"retreat_safe":
			progress.reverse_direction()
			advance_simulation_minutes(15.0, false, false)
			_last_tide_outcome = "El grupo retrocede con seguridad hacia la cala anterior."
			emit_snapshot()
			return {"ok": true, "reversed_to": TravelTypes.direction_to_string(progress.direction)}
		"shelter_ledge":
			var rest := rules.perform_short_rest(clock)
			weather.advance_minutes(TravelTypes.SHORT_REST_MINUTES)
			var total_wait := TravelTypes.SHORT_REST_MINUTES
			var safe_guard := 0
			while tide.evaluate(clock, progress.current_segment)["blocked"] and safe_guard < 8:
				advance_simulation_minutes(30.0, false, true)
				total_wait += 30.0
				safe_guard += 1
			_last_tide_outcome = "Espera en repisa alta (%d min totales, descanso corto incluido) hasta las %s." % [int(total_wait), clock.get_time_hhmm()]
			emit_snapshot()
			return {"ok": true, "sheltered": true, "wait_minutes": total_wait, "rest": rest, "time": clock.get_time_hhmm()}
		"swim_athletics":
			# 1.3: Swimming/wading MUST NOT mutate global tide to falling!
			var s_roll := rules.roll_skill_check(chosen_actor, "Atletismo", "Vadeo / Nado contra marea (%s)" % chosen_actor, 12)
			var crossed := false
			if s_roll["success"]:
				crossed = true
				rules.difficult_terrain_active = true
				advance_simulation_minutes(20.0, false, false)
				rules.difficult_terrain_active = false
				_last_tide_outcome = "%s supera el vadeo (%d vs CD 12) cruzando el tramo sin alterar el ciclo real de marea." % [s_roll["actor_name"], int(s_roll["total"])]
			else:
				advance_simulation_minutes(10.0, false, true)
				_last_tide_outcome = "%s fracasa al vadear (%d vs CD 12): la corriente detiene el avance; el DM resuelve consecuencias o reintento." % [s_roll["actor_name"], int(s_roll["total"])]
			emit_snapshot()
			return {
				"ok": true,
				"waded": crossed,
				"needs_dm_consequence": not crossed,
				"tide_global_unchanged": true,
				"roll": s_roll,
			}
		"dm_override":
			if not allow_dm_override:
				return {"ok": false, "requires_dm": true, "error": "dm_authorization_required"}
			tide.set_manual_override("low")
			_last_tide_outcome = "Paso autorizado excepcionalmente por el Director de Juego."
			emit_snapshot()
			return {"ok": true, "dm_override": "low"}
	return {"ok": false}

func request_camp_detour() -> bool:
	var seg := progress.current_segment
	if seg == null or seg.allow_camp_id.is_empty():
		return false
	progress.active_camp_return_km = progress.outbound_km
	persistence.travel_resume_point = export_snapshot()
	persistence.camp_visits.append({
		"camp_id": seg.allow_camp_id,
		"route_id": route.id if route else "",
		"outbound_km": progress.outbound_km,
		"clock_hhmm": clock.get_time_hhmm(),
	})
	camp_detour_requested.emit(seg.allow_camp_id, persistence.travel_resume_point)
	return true

func export_snapshot() -> Dictionary:
	var seg := progress.current_segment
	_last_eval_tide = tide.evaluate(clock, seg)
	return {
		"route_id": route.id if route else "",
		"route_name": route.display_name if route else "",
		"direction": TravelTypes.direction_to_string(progress.direction),
		"transport": "boat" if (route and route.transport_mode == TravelTypes.TransportMode.BOAT) else "foot",
		"total_km": route.total_km if route else 0.0,
		"traveled_km": progress.get_traveled_km(),
		"remaining_km": progress.get_remaining_km(),
		"outbound_km": progress.outbound_km,
		"progress_ratio": progress.get_progress_ratio(),
		"segment_id": seg.id if seg else "",
		"segment_name": seg.display_name if seg else "",
		"allow_camp_id": seg.allow_camp_id if seg else "",
		"active_actor_id": _selected_actor_id,
		"last_tide_outcome": _last_tide_outcome,
		"clock": clock.to_dict(),
		"clock_hhmm": clock.get_time_hhmm(),
		"day_phase": clock.get_day_phase_label(),
		"env_time": clock.get_env_time(),
		"weather": weather.to_dict(),
		"tide": _last_eval_tide,
		"rules": rules.to_dict(),
		"progress": progress.to_dict(),
		"presentation": presentation.get_current_caption_bundle(),
		"active_event": encounter_ctrl.active_event.duplicate(true) if (encounter_ctrl and encounter_ctrl.is_active()) else {},
		"encounter": {
			"state": TravelTypes.encounter_state_to_string(encounter_ctrl.encounter_state) if encounter_ctrl else "none",
			"combat_pending": encounter_ctrl.is_combat_pending() if encounter_ctrl else false,
			"pending_combat": encounter_ctrl.pending_combat.duplicate(true) if encounter_ctrl else {},
		},
		"encounter_data": encounter_ctrl.to_dict() if encounter_ctrl else {},
		"world_state": persistence.to_dict(),
	}

func emit_snapshot() -> void:
	var snap := export_snapshot()
	if ui_node and ui_node.has_method("update_from_snapshot"):
		ui_node.update_from_snapshot(snap)
	if dm_panel and dm_panel.has_method("update_from_snapshot"):
		dm_panel.update_from_snapshot(snap)
	state_changed.emit(snap)

func apply_dm_command(cmd: Dictionary) -> Dictionary:
	var act := String(cmd.get("action", ""))
	match act:
		"toggle_pause":
			progress.paused = not progress.paused
		"set_speed":
			progress.playback_speed = clampf(float(cmd.get("value", 1.0)), 0.25, 8.0)
			progress.paused = false
		"advance_minutes":
			var dt_min := clampf(float(cmd.get("value", 15.0)), 0.5, 720.0)
			var sim_res := advance_simulation_minutes(dt_min, true, false)
			emit_snapshot()
			return {"ok": true, "action": act, "simulation": sim_res}
		"wait_minutes":
			var w_min := clampf(float(cmd.get("value", 30.0)), 1.0, 720.0)
			var wait_res := advance_simulation_minutes(w_min, true, true)
			emit_snapshot()
			return {"ok": true, "action": act, "simulation": wait_res}
		"reverse":
			progress.reverse_direction()
		"switch_route":
			var rid := String(cmd.get("route_id", cmd.get("value", "P1")))
			var rdir := String(cmd.get("direction", "outbound"))
			var cfg := {
				"route_id": rid,
				"direction": rdir,
				"clock_seconds": clock.clock_seconds,
				"day_count": clock.day_count,
				"weather": TravelTypes.weather_to_string(weather.current_kind),
				"world_state": persistence.to_dict(),
				"options": {"dm_override": true, "source": "dm_panel"},
			}
			setup_session(cfg)
			return {"ok": true, "route_id": rid, "direction": rdir}
		"summarize_segment":
			if route == null or progress.current_segment == null:
				return {"ok": false, "reason": "no_segment"}
			var seg_rng := route.get_segment_outbound_range(progress.current_segment.id)
			var target_km := seg_rng.x if progress.direction == TravelTypes.Direction.RETURN else seg_rng.y
			var km_left := absf(target_km - progress.outbound_km)
			var base_rate := progress.current_segment.km / maxf(0.1, progress.current_segment.base_minutes)
			var mult := rules.get_effective_speed_multiplier(route.transport_mode, weather.current_kind, bool(_last_eval_tide.get("difficult_terrain", false)))
			var est_min := maxf(2.0, (km_left / maxf(0.05, base_rate * mult)) + 1.0)
			var sum_res := advance_simulation_minutes(est_min, true, false, true)
			emit_snapshot()
			return {"ok": true, "action": act, "simulation": sum_res}
		"skip_to_next_event":
			var skip_res := advance_simulation_minutes(240.0, true, false, true)
			emit_snapshot()
			return {"ok": true, "action": act, "simulation": skip_res}
		"set_pace":
			rules.pace = TravelTypes.pace_from_string(String(cmd.get("value", "normal")))
		"set_active_actor":
			_selected_actor_id = TravelRules5e.canonical_actor_id(String(cmd.get("value", "cleric")))
			if encounter_ctrl:
				encounter_ctrl.set_selected_actor(_selected_actor_id)
		"tide_choice":
			return execute_tide_tactical_choice(String(cmd.get("value", "")), String(cmd.get("actor_id", _selected_actor_id)), true)
		"toggle_torch":
			if rules.active_torches > 0:
				rules.extinguish_torches()
			else:
				rules.light_torch(1, 60.0)
		"short_rest":
			rules.perform_short_rest(clock)
			weather.advance_minutes(TravelTypes.SHORT_REST_MINUTES)
		"long_rest":
			rules.perform_long_rest(clock)
			weather.advance_minutes(TravelTypes.LONG_REST_MINUTES)
		"camp_detour":
			if not request_camp_detour():
				return {"ok": false, "reason": "no_camp_in_segment"}
		"rotate_vanguard":
			if rules.marching_order.size() >= 2:
				var last_id := String(rules.marching_order[rules.marching_order.size() - 1]["id"])
				rules.move_member_slot(last_id, 0)
				if party_node:
					party_node.reorder_from_rules(rules.marching_order)
		"complete_arrival":
			if route:
				_on_progress_arrived(route.get_target_for_direction(progress.direction))
		"set_dice_mode":
			rules.dice_mode = TravelTypes.DiceMode.PHYSICAL_MANUAL if String(cmd.get("value", "digital")) == "physical" else TravelTypes.DiceMode.DIGITAL_SEEDED
		"push_physical_die":
			rules.push_physical_die(int(cmd.get("value", 15)))
		"set_hour":
			clock.set_clock(int(float(cmd.get("value", 12.0)) * 3600.0), clock.day_count)
		"set_weather":
			weather.set_weather(String(cmd.get("value", "clear")), true)
			if audio_node:
				audio_node.sync_segment(progress.current_segment, weather, clock)
		"set_tide":
			tide.set_manual_override(String(cmd.get("value", "auto")))
			_last_eval_tide = tide.evaluate(clock, progress.current_segment)
		"trigger_event":
			if encounter_ctrl:
				encounter_ctrl.trigger_event(self, String(cmd.get("value", "")))
		"resolve_event":
			if encounter_ctrl:
				var o := encounter_ctrl.resolve_action(self, String(cmd.get("value", "")), int(cmd.get("physical_roll", -1)), String(cmd.get("actor_id", _selected_actor_id)))
				emit_snapshot()
				return o
		"resolve_combat":
			if encounter_ctrl:
				var cr := encounter_ctrl.resolve_combat_outcome(self, String(cmd.get("value", "victory")), cmd.get("details", {}) if typeof(cmd.get("details")) == TYPE_DICTIONARY else {})
				emit_snapshot()
				return cr
		"trigger_cinematic":
			presentation.trigger_cinematic(String(cmd.get("value", "")), true)
		"set_rowboat_location":
			persistence.set_rowboat_location(String(cmd.get("value", "retiro_pier")))
		"set_pecio_state":
			persistence.set_pecio_narrative_state(String(cmd.get("value", "discovered_intact")), clock.day_count)
			if route and route.id == "R1":
				environment.build_scenery_for_route(route, PX_PER_KM, persistence)
		"set_pecio_entry":
			persistence.pecio_state["entry_choice"] = String(cmd.get("value", "c1_shrouds"))
		"toggle_reduced_effects":
			weather.set_reduced_effects(not weather.reduced_effects)
		"set_reduced_effects":
			weather.set_reduced_effects(bool(cmd.get("value", false)))
		"trigger_lightning":
			weather.trigger_lightning_now(1.0)
		"trigger_micro_event":
			if environment != null and environment.living_world != null:
				environment.living_world.trigger_micro_event(
					String(cmd.get("value", "micro_bird_flock")),
					main_camera.position if main_camera else _current_world_anchor(),
					progress.current_segment,
					weather,
					route != null and route.transport_mode == TravelTypes.TransportMode.BOAT
				)
		"save_state":
			persistence.active_travel = export_snapshot()
			var save_path := String(cmd.get("path", TravelPersistence.DEFAULT_USER_SAVE_PATH))
			var err := persistence.save_atomic(save_path)
			emit_snapshot()
			return {"ok": err == OK, "action": act, "path": save_path, "error": err}
		"load_state":
			var load_path := String(cmd.get("path", TravelPersistence.DEFAULT_USER_SAVE_PATH))
			var lerr := persistence.load_atomic(load_path)
			if lerr != OK:
				return {"ok": false, "action": act, "path": load_path, "error": lerr}
			if not persistence.active_travel.is_empty():
				setup_session({"resume_snapshot": persistence.active_travel.duplicate(true), "world_state": persistence.to_dict()})
			emit_snapshot()
			return {"ok": true, "action": act, "path": load_path}
		_:
			return {"ok": false, "reason": "unknown_action"}
	emit_snapshot()
	return {"ok": true, "action": act}
