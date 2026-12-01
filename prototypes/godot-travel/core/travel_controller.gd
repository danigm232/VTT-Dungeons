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
				var out := encounter_ctrl.resolve_action(self, aid)
				if encounter_ctrl.is_active():
					encounter_ctrl.active_event["last_outcome_summary"] = String(out.get("summary", ""))
				emit_snapshot()
		)
		ui_node.tide_choice_selected.connect(func(cid: String):
			execute_tide_tactical_choice(cid)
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
	if cfg.has("clock_seconds"):
		clock.set_clock(int(cfg["clock_seconds"]), int(cfg.get("day_count", 1)))
	if cfg.has("weather"):
		var wv = cfg["weather"]
		var ws := TravelTypes.weather_to_string(int(wv)) if typeof(wv) == TYPE_INT else str(wv)
		weather.set_weather(ws, true)
	if cfg.has("tide_override"):
		tide.set_manual_override(String(cfg["tide_override"]))
	if cfg.has("actors") and typeof(cfg["actors"]) == TYPE_ARRAY:
		rules.sync_from_table_actors(cfg["actors"])
	if cfg.has("seed"):
		rules.set_seed(int(cfg["seed"]))

	var rid := String(cfg.get("route_id", "P1"))
	var dir := TravelTypes.direction_from_string(String(cfg.get("direction", "outbound")))
	route = routes_catalog.get(rid, routes_catalog.values()[0])

	var initial_km := float(cfg.get("resume_km", -1.0))
	progress.start_route(route, dir, initial_km)
	if route.requires_rowboat:
		persistence.set_rowboat_location("in_transit", route.id)

	environment.build_scenery_for_route(route, PX_PER_KM, persistence)
	party_node.rebuild_party(rules.marching_order)
	_sync_actor_world_positions()
	_last_eval_tide = tide.evaluate(clock, progress.current_segment)
	environment.update_visuals(0.016, _current_world_anchor(), progress.current_segment, clock, weather, tide, presentation)
	presentation.update_camera(main_camera, 1.0, _current_world_anchor().x, 450.0, progress.direction, false, route.transport_mode == TravelTypes.TransportMode.BOAT, weather.get_wave_choppiness())

	if vehicle_node != null and vehicle_node.has_method("configure_for_route"):
		vehicle_node.call("configure_for_route", route, progress.direction, rules.marching_order, clock)
	if audio_node != null and audio_node.has_method("sync_segment"):
		audio_node.call("sync_segment", progress.current_segment, weather, clock)
	if encounter_ctrl != null and encounter_ctrl.has_method("prepare_route"):
		encounter_ctrl.call("prepare_route", route, progress.direction, rules)

	emit_snapshot()

func _current_world_anchor() -> Vector2:
	var x := clampf(progress.outbound_km * PX_PER_KM, 180.0, maxf(400.0, environment.world_length_px - 180.0))
	return Vector2(x, TravelEnvironment.PATH_Y)

func _sync_actor_world_positions(dt: float = 0.016, vis_env: Dictionary = {}) -> void:
	var anchor := _current_world_anchor()
	var is_boat := (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	if party_node:
		party_node.position = Vector2(anchor.x, 0.0)
		var is_moving := not progress.paused and not progress.manual_mode and not progress.has_arrived and not presentation.is_cinematic_active()
		party_node.set_travel_state(progress.direction, is_moving, rules.pace, rules.active_torches > 0, is_boat)
	if vehicle_node != null and vehicle_node.has_method("update_vessel"):
		vehicle_node.call("update_vessel", anchor, progress.direction, weather, clock, tide, not progress.paused, dt, vis_env)

func _process(dt: float) -> void:
	if not initialized or route == null:
		return
	weather.update(dt)
	var tide_info := tide.evaluate(clock, progress.current_segment)
	_last_eval_tide = tide_info

	var can_advance := not bool(tide_info.get("blocked", false)) and not presentation.is_cinematic_active()
	if can_advance:
		var mult := rules.get_effective_speed_multiplier(
			route.transport_mode,
			weather.current_kind,
			bool(tide_info.get("difficult_terrain", false))
		)
		var step := progress.advance_real_delta(dt, mult)
		var mins := float(step.get("game_minutes_delta", 0.0))
		if mins > 0.0:
			clock.advance_game_minutes(mins)
			rules.tick_travel_minutes(mins)
			if encounter_ctrl != null and encounter_ctrl.has_method("step_travel"):
				encounter_ctrl.call("step_travel", self, mins)

	_sync_actor_world_positions(0.016, {})
	var anchor := _current_world_anchor()
	var is_boat := (route.transport_mode == TravelTypes.TransportMode.BOAT)
	var is_moving := not progress.paused and not progress.manual_mode and not progress.has_arrived and not presentation.is_cinematic_active() and can_advance
	presentation.update_camera(main_camera, dt, anchor.x, 450.0, progress.direction, is_moving, is_boat, weather.get_wave_choppiness())
	var vis := environment.update_visuals(dt, main_camera.position, progress.current_segment, clock, weather, tide, presentation)
	if party_node:
		party_node.apply_environment_visuals(vis["env_tint"], vis["wetness"], vis["darkness"], vis["rim_color"])
	if vehicle_node != null and vehicle_node.has_method("update_vessel"):
		vehicle_node.call("update_vessel", anchor, progress.direction, weather, clock, tide, is_moving, dt, vis)
	if audio_node != null and audio_node.has_method("update_audio"):
		audio_node.call("update_audio", dt, is_moving, rules.pace, progress.current_segment, weather, clock)

	_emit_accum += dt
	if _emit_accum >= 0.25:
		_emit_accum = 0.0
		emit_snapshot()

func _on_segment_changed(_old_seg: TravelSegment, new_seg: TravelSegment) -> void:
	if new_seg == null:
		return
	if not new_seg.cinematic_trigger.is_empty():
		presentation.trigger_cinematic(new_seg.cinematic_trigger)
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

func execute_tide_tactical_choice(choice_id: String) -> Dictionary:
	match choice_id:
		"climb_to_p1":
			var seg := progress.current_segment
			var roll := rules.roll_d20(2, "Trepar acantilado hacia P1 (Atletismo)", 11)
			if seg and not seg.escape_to_route_id.is_empty() and routes_catalog.has(seg.escape_to_route_id):
				var target_route: TravelRoute = routes_catalog[seg.escape_to_route_id]
				var target_seg := seg.escape_to_segment_id if not seg.escape_to_segment_id.is_empty() else "P1.3"
				route = target_route
				progress.switch_branch(target_route, target_seg, progress.get_segment_world_ratio())
				environment.build_scenery_for_route(route, PX_PER_KM, persistence)
				if not roll["success"]:
					for m in rules.marching_order:
						m["exhaustion"] = mini(6, int(m.get("exhaustion", 0)) + 1)
				emit_snapshot()
				return {"ok": true, "switched_to": target_route.id, "segment": target_seg, "roll": roll}
		"retreat_safe":
			progress.reverse_direction()
			emit_snapshot()
			return {"ok": true, "reversed_to": TravelTypes.direction_to_string(progress.direction)}
		"shelter_ledge":
			var rest := rules.perform_short_rest(clock)
			# Advance until tide falls below blocking or 180 min
			var safe_guard := 0
			while tide.evaluate(clock, progress.current_segment)["blocked"] and safe_guard < 8:
				clock.advance_game_minutes(60.0)
				safe_guard += 1
			emit_snapshot()
			return {"ok": true, "sheltered": true, "rest": rest, "time": clock.get_time_hhmm()}
		"swim_athletics":
			var s_roll := rules.roll_d20(1, "Vadeo / Nado contra marea (Atletismo)", 12)
			tide.set_manual_override("falling")
			if not s_roll["success"]:
				rules.marching_order[0]["exhaustion"] = mini(6, int(rules.marching_order[0].get("exhaustion", 0)) + 1)
			emit_snapshot()
			return {"ok": true, "waded": true, "roll": s_roll}
		"dm_override":
			tide.set_manual_override("low")
			emit_snapshot()
			return {"ok": true, "dm_override": "low"}
	return {"ok": false}

func request_camp_detour() -> bool:
	var seg := progress.current_segment
	if seg == null or seg.allow_camp_id.is_empty():
		return false
	progress.active_camp_return_km = progress.outbound_km
	persistence.travel_resume_point = export_snapshot()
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
			var dt_min := float(cmd.get("value", 15.0))
			var step := progress.advance_game_minutes(dt_min, rules.get_effective_speed_multiplier(route.transport_mode, weather.current_kind))
			clock.advance_game_minutes(float(step.get("game_minutes_delta", dt_min)))
			rules.tick_travel_minutes(float(step.get("game_minutes_delta", dt_min)))
		"reverse":
			progress.reverse_direction()
		"switch_route":
			var rid := String(cmd.get("route_id", cmd.get("value", "P1")))
			var rdir := String(cmd.get("direction", "outbound"))
			var cfg := {
				"route_id": rid,
				"direction": rdir,
				"clock_seconds": clock.clock_seconds,
				"weather": TravelTypes.weather_to_string(weather.current_kind),
				"world_state": persistence.to_dict(),
				"options": {"dm_override": true, "source": "dm_panel"},
			}
			setup_session(cfg)
			return {"ok": true, "route_id": rid, "direction": rdir}
		"summarize_segment":
			var sstep := progress.summarize_current_segment(1.0)
			clock.advance_game_minutes(float(sstep.get("game_minutes_delta", 10.0)))
		"set_pace":
			rules.pace = TravelTypes.pace_from_string(String(cmd.get("value", "normal")))
		"toggle_torch":
			if rules.active_torches > 0:
				rules.extinguish_torches()
			else:
				rules.light_torch(1, 60.0)
		"short_rest":
			rules.perform_short_rest(clock)
		"long_rest":
			rules.perform_long_rest(clock)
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
				var o := encounter_ctrl.resolve_action(self, String(cmd.get("value", "")), int(cmd.get("physical_roll", -1)))
				emit_snapshot()
				return o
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
		_:
			return {"ok": false, "reason": "unknown_action"}
	emit_snapshot()
	return {"ok": true, "action": act}
