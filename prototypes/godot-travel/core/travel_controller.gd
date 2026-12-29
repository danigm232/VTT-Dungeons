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
signal role_changed(new_role: String)

const PX_PER_KM := 960.0
const R1_PX_PER_KM := 1440.0 ## Expanded geographic spacing for R1 continuous coastline (Retiro <-> Campamento Playa <-> Pecio)
const TACTICAL_PX_PER_M := 16.0 ## 15 m configurable default separation = 240 px on screen (independent of macro km compression!)
const MANUAL_LANE_SPEED_PX := 88.0
const MaritimeNav25D = preload("maritime_perspective_25d.gd")

func get_route_px_per_km() -> float:
	if route != null and route.id == "R1":
		return R1_PX_PER_KM
	return PX_PER_KM

func _outbound_screen_sign() -> float:
	return -1.0 if (route != null and route.outbound_screen_dir < 0) else 1.0

func _km_to_world_x(km: float) -> float:
	var ppk := get_route_px_per_km()
	if route != null:
		return route.km_to_world_x(km, ppk)
	return km * ppk

func _world_x_to_km(wx: float) -> float:
	var ppk := get_route_px_per_km()
	if route != null:
		return route.world_x_to_km(wx, ppk)
	return clampf(wx / maxf(1.0, ppk), 0.0, 10.5)

func _visual_facing_for_travel_dir(travel_dir: int) -> int:
	# TravelVehicle/TravelPresentation screen convention: OUTBOUND = facing right (+X), RETURN = facing left (-X).
	if _outbound_screen_sign() < 0.0:
		return TravelTypes.Direction.RETURN if travel_dir == TravelTypes.Direction.OUTBOUND else TravelTypes.Direction.OUTBOUND
	return travel_dir

@onready var main_camera: Camera2D = get_node_or_null("MainCamera") as Camera2D
var environment: TravelEnvironment = null
const ForestAir = preload("res://core/woodland/forest_air.gd")
var forest_air: ForestAir

var route: TravelRoute = null
var routes_catalog: Dictionary = {} ## route_id -> TravelRoute
var progress := TravelProgress.new()
var clock := TravelClock.new()
var tide := TravelTide.new()
var weather := TravelWeather.new()
var rules := TravelRules5e.new()
var formation := TravelFormation.new()
var persistence := TravelPersistence.new()
var presentation := TravelPresentation.new()
var maritime_nav = MaritimeNav25D.new()

var party_node: TravelParty = null
var vehicle_node: Node2D = null
var audio_node: TravelAudio = null
var encounter_ctrl: TravelEncounter = null
var ui_node: TravelUI = null
var dm_panel: TravelDMController = null

var initialized: bool = false
var current_role: String = "player"
var projector_ready: bool = false
var _dm_panel_open: bool = true
var camera = null
var combat_controller = null
var map_interaction = null
var tokens_by_node: Dictionary = {}
var role_switcher_panel: PanelContainer
var role_buttons: Dictionary = {}
var _emit_accum: float = 0.0
var _arrived_dispatched: bool = false
var _last_eval_tide: Dictionary = {}
var _last_tide_outcome: String = ""
var _selected_actor_id: String = "cleric"

## V3.1 Individual Gameplay, Separation, Boat & Reconnection State
var actor_states: Dictionary = {} ## canonical_actor_id -> authoritative state dict
var max_separation_m: float = 15.0
var allow_wide_split: bool = false
var boat_auto_sail: bool = false
var expedition_manual: bool = false
var boat_facing: int = TravelTypes.Direction.OUTBOUND
var boat_lane_y: float = 0.0
var boat_manual_input: Vector2 = Vector2.ZERO
var boat_manual_until_ms: int = 0
var _desktop_boat_key_held: bool = false
var _r1_departed_origin: bool = false
var pause_actor_on_disconnect: bool = true
var last_interaction_notice: String = ""
var split_exit_warning: String = ""
var _last_synced_progress_km: float = -1.0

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
			if current_role != "dm":
				return
			if dm_panel and dm_panel.has_method("toggle_panel"):
				dm_panel.call("toggle_panel")
		)
		ui_node.role_selected.connect(func(new_role: String):
			set_role(new_role)
		)
		role_switcher_panel = ui_node.role_switcher_panel
		role_buttons = ui_node.role_buttons
	if dm_panel == null or not is_instance_valid(dm_panel):
		dm_panel = TravelDMController.new()
		dm_panel.name = "TravelDMController"
		dm_panel.bind_controller(self)
		dm_panel.visibility_changed.connect(func():
			if ui_node != null and ui_node.has_method("set_dm_header_clearance"):
				ui_node.call("set_dm_header_clearance", dm_panel.visible)
		)
		add_child(dm_panel)
	_apply_role_state()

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
		elif a.begins_with("--role="):
			cfg["role"] = a.trim_prefix("--role=")
	# Check if StormwreckTable holds pending travel config
	var tbl := get_node_or_null("/root/StormwreckTable")
	if tbl != null and tbl.has_method("consume_pending_travel_config"):
		var table_cfg: Dictionary = tbl.consume_pending_travel_config()
		if not table_cfg.is_empty():
			cfg = table_cfg
		else:
			if not cfg.has("role") and "active_role" in tbl:
				cfg["role"] = String(tbl.get("active_role"))
				cfg["projector_ready"] = bool(tbl.get("active_projector_ready"))
			if not cfg.has("weather") and "env_weather" in tbl:
				cfg["weather"] = String(tbl.get("env_weather"))
	setup_session(cfg)

func _normalize_role(raw: String) -> String:
	var r := raw.strip_edges().to_lower()
	if r in ["dm", "master", "director"]:
		return "dm"
	if r in ["projector", "proyector", "mesa"]:
		return "projector"
	return "player"

func configure_initial_role(new_role: String, ready_projector: bool = false) -> void:
	current_role = _normalize_role(new_role)
	projector_ready = projector_ready or ready_projector or (current_role == "projector")
	if current_role == "dm":
		_dm_panel_open = true
	_apply_role_state()
	role_changed.emit(current_role)

func set_role(new_role: String) -> void:
	var prev_role := current_role
	current_role = _normalize_role(new_role)
	projector_ready = projector_ready or (current_role == "projector")
	if current_role == "dm" and prev_role != "dm":
		_dm_panel_open = true
	_apply_role_state()
	var tbl := get_node_or_null("/root/StormwreckTable")
	if tbl != null and tbl.has_method("sync_active_role"):
		tbl.call("sync_active_role", current_role, projector_ready)
	var loader := get_node_or_null("/root/SkillLoading")
	if loader != null and "role" in loader:
		loader.set("role", current_role)
	role_changed.emit(current_role)

func _apply_role_state() -> void:
	if dm_panel and is_instance_valid(dm_panel):
		dm_panel.visible = (current_role == "dm")
		if current_role == "dm" and dm_panel.get("appearance"):
			dm_panel.get("appearance").call("schedule_refresh", true)
	if ui_node and is_instance_valid(ui_node):
		if ui_node.has_method("set_dm_panel_open"):
			ui_node.call("set_dm_panel_open", _dm_panel_open)
		if ui_node.has_method("set_role"):
			ui_node.call("set_role", current_role, projector_ready)

func register_routes_catalog(catalog: Dictionary) -> void:
	routes_catalog = catalog.duplicate()

func setup_session(cfg: Dictionary) -> void:
	initialized = true
	_arrived_dispatched = false
	if cfg.has("role") or cfg.has("projector_ready"):
		configure_initial_role(String(cfg.get("role", current_role)), bool(cfg.get("projector_ready", projector_ready)))
	else:
		var tbl_role := get_node_or_null("/root/StormwreckTable")
		if tbl_role != null and "active_role" in tbl_role:
			configure_initial_role(String(tbl_role.get("active_role")), bool(tbl_role.get("active_projector_ready")))
		else:
			var ldr := get_node_or_null("/root/SkillLoading")
			if ldr != null and "role" in ldr and not String(ldr.get("role")).is_empty():
				configure_initial_role(String(ldr.get("role")), projector_ready)
	if presentation != null:
		presentation.skip_active()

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

	var seat_map: Dictionary = cfg.get("seat_assignments", {}) if typeof(cfg.get("seat_assignments")) == TYPE_DICTIONARY else {}
	var enable_prep := bool(cfg.get("enable_prep", false)) and resume_snap.is_empty()
	if not resume_snap.is_empty() and resume_snap.has("formation"):
		formation.apply_dict(resume_snap["formation"])
		rules.sync_order_from_formation(formation)
	elif cfg.has("formation") and typeof(cfg["formation"]) == TYPE_DICTIONARY:
		formation.apply_dict(cfg["formation"])
		rules.sync_order_from_formation(formation)
	else:
		formation.configure_from_party(rules.marching_order, seat_map, enable_prep)
		rules.sync_order_from_formation(formation)

	if cfg.has("max_separation_m"):
		max_separation_m = clampf(float(cfg["max_separation_m"]), 4.0, 120.0)
	elif not resume_snap.is_empty() and resume_snap.has("max_separation_m"):
		max_separation_m = clampf(float(resume_snap["max_separation_m"]), 4.0, 120.0)
	allow_wide_split = bool(cfg.get("allow_wide_split", resume_snap.get("allow_wide_split", false)))
	presentation.dm_focus_actor_id = String(resume_snap.get("dm_focus_actor_id", ""))

	var rid := String(cfg.get("route_id", resume_snap.get("route_id", "P1")))
	var dir := TravelTypes.direction_from_string(String(cfg.get("direction", resume_snap.get("direction", "outbound"))))
	route = routes_catalog.get(rid, routes_catalog.values()[0])

	var initial_km := float(cfg.get("resume_km", resume_snap.get("outbound_km", -1.0)))
	progress.start_route(route, dir, initial_km)
	if not resume_snap.is_empty() and resume_snap.has("progress"):
		progress.apply_dict(resume_snap["progress"])
	if route.requires_rowboat:
		persistence.set_rowboat_location("in_transit", route.id)

	environment.build_scenery_for_route(route, get_route_px_per_km(), persistence)
	party_node.rebuild_party(rules.marching_order)
	var default_auto := bool(cfg.get("default_auto_march", not enable_prep))
	var is_r1_boat := (route != null and route.id == "R1")
	expedition_manual = bool(cfg.get("expedition_manual", resume_snap.get("expedition_manual", is_r1_boat)))
	if expedition_manual and route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		default_auto = false
		progress.manual_mode = true
	else:
		progress.manual_mode = bool(cfg.get("manual_mode", resume_snap.get("progress", {}).get("manual_mode", false)))
	_init_actor_states_from_formation(progress.outbound_km, false, default_auto)
	if not resume_snap.is_empty() and resume_snap.has("actor_states") and typeof(resume_snap["actor_states"]) == TYPE_DICTIONARY:
		_restore_actor_states(resume_snap["actor_states"])
	boat_auto_sail = false if expedition_manual else bool(resume_snap.get("boat_auto_sail", default_auto))
	boat_facing = int(resume_snap.get("boat_facing", _visual_facing_for_travel_dir(progress.direction)))
	boat_lane_y = clampf(float(resume_snap.get("boat_lane_y", 0.0)), -18.0, 18.0)
	boat_manual_input = Vector2.ZERO
	boat_manual_until_ms = 0
	_desktop_boat_key_held = false
	_r1_departed_origin = (progress.direction == TravelTypes.Direction.OUTBOUND and progress.outbound_km > 0.15)
	_last_synced_progress_km = progress.outbound_km
	maritime_nav.configure_for_route(route.id if route else "", get_route_px_per_km(), boat_facing, route.outbound_screen_dir if route else 1, route.total_km if route else -1.0)
	if not resume_snap.is_empty() and resume_snap.has("maritime_nav") and typeof(resume_snap["maritime_nav"]) == TYPE_DICTIONARY:
		maritime_nav.apply_dict(resume_snap["maritime_nav"])
	if cfg.has("maritime_pose") and typeof(cfg["maritime_pose"]) == TYPE_DICTIONARY:
		var mp: Dictionary = cfg["maritime_pose"]
		maritime_nav.set_explicit_pose(String(mp.get("dest_id", "")), float(mp.get("heading_deg", 0.0)), float(mp.get("depth_ratio", 0.0)))
	split_exit_warning = ""
	last_interaction_notice = ""
	_sync_actor_world_positions()
	_last_eval_tide = tide.evaluate(clock, progress.current_segment)
	var init_anchor := _current_world_anchor()
	var is_boat_init := (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	presentation.maritime_depth_mods = maritime_nav.compute_camera_depth_modifiers() if is_boat_init else {}
	presentation.update_camera_for_group(main_camera, 1.0, actor_states, environment, boat_facing if is_boat_init else progress.direction, false, is_boat_init, weather.get_wave_choppiness(), progress.current_segment.id if progress.current_segment else "", environment.world_length_px, -1.0, weather.reduced_effects, TACTICAL_PX_PER_M)
	if environment != null and environment.has_method("update_maritime_25d_projections") and route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		environment.call("update_maritime_25d_projections", maritime_nav, init_anchor.x)
	var initial_visuals := environment.update_visuals(0.016, main_camera.position, progress.current_segment, clock, weather, tide, presentation)

	if vehicle_node != null and vehicle_node.has_method("configure_for_route"):
		vehicle_node.call("configure_for_route", route, boat_facing, rules.marching_order, clock)
		var init_bproj: Dictionary = maritime_nav.compute_boat_projection(init_anchor.x, tide.water_height_norm) if (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT) else {}
		vehicle_node.call("update_vessel", init_anchor, boat_facing, weather, clock, tide, false, 0.0, initial_visuals, _compute_dock_calm_factor(), init_bproj)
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
	var x := clampf(_km_to_world_x(progress.outbound_km), 180.0, maxf(400.0, environment.world_length_px - 180.0))
	if route != null and route.transport_mode != TravelTypes.TransportMode.BOAT and not actor_states.is_empty():
		var sum_x := 0.0
		var cnt := 0
		for mid in actor_states:
			var st: Dictionary = actor_states[mid]
			if bool(st.get("active_in_travel", true)):
				sum_x += float(st.get("world_x", x))
				cnt += 1
		if cnt > 0:
			x = sum_x / float(cnt)
	var gy := environment.sample_ground_y(x) if environment != null else TravelEnvironment.PATH_Y
	return Vector2(x, gy)

func _formation_offset_for_slot(idx: int, total: int, dir: int) -> Vector2:
	var sign_dir := -1.0 if dir == TravelTypes.Direction.RETURN else 1.0
	var spacing := 74.0 if total <= 4 else 62.0
	if route != null and route.transport_mode != TravelTypes.TransportMode.BOAT:
		spacing = TravelParty.WALK_SPACING if total <= 4 else TravelParty.LARGE_GROUP_SPACING
	var center_i := float(maxi(1, total) - 1) * 0.5
	var bx := (center_i - float(idx)) * spacing * sign_dir
	var lane_pattern := [-6.0, 5.0, 14.0, -12.0, 10.0, -2.0]
	var by: float = float(lane_pattern[idx % lane_pattern.size()])
	return Vector2(bx, by)

func _init_actor_states_from_formation(anchor_km: float, preserve_existing: bool = false, default_auto: bool = false) -> void:
	var active := formation.get_active_participants()
	var base_x := clampf(_km_to_world_x(anchor_km), 180.0, maxf(400.0, environment.world_length_px - 180.0))
	var next_states: Dictionary = {}
	var total := active.size()
	var init_facing := _visual_facing_for_travel_dir(progress.direction)
	for i in range(total):
		var p: Dictionary = active[i]
		var mid := String(p["id"])
		var off := _formation_offset_for_slot(i, total, init_facing)
		if preserve_existing and actor_states.has(mid):
			var ex: Dictionary = (actor_states[mid] as Dictionary).duplicate(true)
			ex["formation_index"] = i
			ex["slot_label"] = String(p.get("slot_label", ""))
			ex["boat_seat"] = String(p.get("boat_seat", "lookout"))
			ex["name"] = String(p.get("name", mid.capitalize()))
			ex["control_kind"] = String(p.get("control_kind", "player"))
			ex["owner_seat_id"] = String(p.get("owner_seat_id", ""))
			ex["active_in_travel"] = true
			next_states[mid] = ex
		else:
			var wx := base_x if (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT) else clampf(base_x + off.x, 120.0, maxf(400.0, environment.world_length_px - 120.0))
			var bounds := environment.get_walkable_lane_bounds(wx) if environment != null else Vector2(-22.0, 24.0)
			var ly := clampf(off.y, bounds.x, bounds.y)
			var akm := anchor_km if (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT) else _world_x_to_km(wx)
			var seg_id := ""
			if route != null:
				var seg := route.get_segment_at_outbound_km(akm)
				seg_id = seg.id if seg != null else ""
			next_states[mid] = {
				"id": mid,
				"table_actor_id": String(p.get("table_actor_id", mid)),
				"name": String(p.get("name", mid.capitalize())),
				"control_kind": String(p.get("control_kind", "player")),
				"owner_seat_id": String(p.get("owner_seat_id", "")),
				"active_in_travel": true,
				"formation_index": i,
				"slot_label": String(p.get("slot_label", "")),
				"boat_seat": String(p.get("boat_seat", "lookout")),
				"world_x": wx,
				"lane_y": ly,
				"outbound_km": akm,
				"facing": init_facing,
				"manual_input": Vector2.ZERO,
				"manual_until_ms": 0,
				"auto_march": default_auto,
				"regrouping": false,
				"is_moving": false,
				"segment_id": seg_id,
				"distance_walked_km": 0.0,
				"active_march_minutes": 0.0,
				"disconnected": false,
			}
	actor_states = next_states

func _restore_actor_states(saved: Dictionary) -> void:
	for raw_id in saved.keys():
		var cid := TravelRules5e.canonical_actor_id(String(raw_id))
		if not actor_states.has(cid):
			continue
		var src: Dictionary = saved[raw_id]
		var dst: Dictionary = actor_states[cid]
		dst["world_x"] = float(src.get("world_x", dst["world_x"]))
		dst["lane_y"] = float(src.get("lane_y", dst["lane_y"]))
		dst["outbound_km"] = float(src.get("outbound_km", dst["outbound_km"]))
		dst["facing"] = int(src.get("facing", dst["facing"]))
		dst["auto_march"] = bool(src.get("auto_march", dst["auto_march"]))
		dst["regrouping"] = bool(src.get("regrouping", false))
		dst["running"] = bool(src.get("running",false))
		dst["segment_id"] = String(src.get("segment_id", dst["segment_id"]))
		dst["distance_walked_km"] = float(src.get("distance_walked_km", 0.0))
		dst["active_march_minutes"] = float(src.get("active_march_minutes", 0.0))
		dst["disconnected"] = bool(src.get("disconnected", false))
		dst["manual_input"] = Vector2.ZERO
		dst["manual_until_ms"] = 0

func _sync_actor_states_to_progress_jump() -> void:
	if route == null:
		return
	var delta_km := progress.outbound_km - _last_synced_progress_km
	if absf(delta_km) <= 0.0001:
		return
	var is_boat := (route.transport_mode == TravelTypes.TransportMode.BOAT)
	var delta_px := delta_km * get_route_px_per_km() * _outbound_screen_sign()
	var max_x := maxf(400.0, environment.world_length_px - 120.0) if environment != null else 9600.0
	var boat_x := clampf(_km_to_world_x(progress.outbound_km), 180.0, maxf(400.0, environment.world_length_px - 180.0) if environment != null else 9600.0)
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		if not bool(st.get("active_in_travel", true)):
			continue
		if is_boat:
			st["world_x"] = boat_x
			st["outbound_km"] = progress.outbound_km
		else:
			var nx := clampf(float(st["world_x"]) + delta_px, 120.0, max_x)
			st["world_x"] = nx
			st["outbound_km"] = _world_x_to_km(nx)
		var seg := route.get_segment_at_outbound_km(float(st["outbound_km"]))
		st["segment_id"] = seg.id if seg != null else ""
		st["distance_walked_km"] = float(st.get("distance_walked_km", 0.0)) + absf(delta_km)
	_last_synced_progress_km = progress.outbound_km

func compute_separation_state() -> Dictionary:
	var xs: Array[Dictionary] = []
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		if bool(st.get("active_in_travel", true)):
			xs.append({"id": String(mid), "x": float(st.get("world_x", 0.0)), "name": String(st.get("name", mid))})
	xs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["x"]) < float(b["x"]))
	var max_consec_px := 0.0
	for i in range(xs.size() - 1):
		max_consec_px = maxf(max_consec_px, float(xs[i + 1]["x"]) - float(xs[i]["x"]))
	var total_px := 0.0 if xs.size() < 2 else (float(xs[xs.size() - 1]["x"]) - float(xs[0]["x"]))
	var max_consec_m := max_consec_px / TACTICAL_PX_PER_M
	var total_m := total_px / TACTICAL_PX_PER_M
	var is_ret := progress.direction == TravelTypes.Direction.RETURN
	var front_id := String(xs[0]["id"]) if (not xs.is_empty() and is_ret) else (String(xs[xs.size() - 1]["id"]) if not xs.is_empty() else "")
	var rear_id := String(xs[xs.size() - 1]["id"]) if (not xs.is_empty() and is_ret) else (String(xs[0]["id"]) if not xs.is_empty() else "")
	var excessive := (not (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)) and max_consec_m > max_separation_m
	return {
		"max_consecutive_m": snappedf(max_consec_m, 0.1),
		"total_spread_m": snappedf(total_m, 0.1),
		"limit_m": max_separation_m,
		"excessive": excessive,
		"allow_wide_split": allow_wide_split,
		"front_actor_id": front_id,
		"rear_actor_id": rear_id,
		"warning": ("Separación de %.1f m (límite %.0f m). Reagrupaos o autoriza separación amplia." % [max_consec_m, max_separation_m]) if (excessive and not allow_wide_split) else "",
	}

func _sync_actor_world_positions(dt: float = 0.016, vis_env: Dictionary = {}, is_rowing: bool = false) -> void:
	_sync_actor_states_to_progress_jump()
	var anchor := _current_world_anchor()
	var is_boat := (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	if party_node:
		party_node.position = Vector2(anchor.x, 0.0)
		var any_moving := false
		for mid in actor_states:
			if bool((actor_states[mid] as Dictionary).get("is_moving", false)):
				any_moving = true
				break
		party_node.set_travel_state(progress.direction, any_moving, rules.pace, rules.active_torches > 0, is_boat, progress.playback_speed)
		if not actor_states.is_empty():
			party_node.apply_actor_world_states(actor_states, environment, anchor.x)
		else:
			party_node.layout_formation(environment, anchor.x)
	if vehicle_node != null and vehicle_node.has_method("update_vessel") and not vis_env.is_empty():
		var dock_calm := _compute_dock_calm_factor()
		var boat_proj: Dictionary = maritime_nav.compute_boat_projection(anchor.x, tide.water_height_norm) if is_boat else {}
		vehicle_node.call("update_vessel", Vector2(anchor.x, anchor.y + boat_lane_y), boat_facing, weather, clock, tide, is_rowing, dt, vis_env, dock_calm, boat_proj)
		if is_boat and environment != null and environment.has_method("set_boat_lantern_water_glow"):
			var lglow := float(vehicle_node.get("last_lantern_glow")) if ("last_lantern_glow" in vehicle_node) else 0.0
			var lnode: Node2D = vehicle_node.get("lantern_light") as Node2D if ("lantern_light" in vehicle_node) else null
			var lpos := lnode.global_position if lnode != null else Vector2(anchor.x, anchor.y)
			environment.call("set_boat_lantern_water_glow", lpos, lglow, main_camera.position if main_camera else Vector2(anchor.x, 450.0))
	elif environment != null and environment.has_method("set_boat_lantern_water_glow"):
		environment.call("set_boat_lantern_water_glow", Vector2.ZERO, 0.0, main_camera.position if main_camera else Vector2.ZERO)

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

	_sync_actor_states_to_progress_jump()
	return summary

func _poll_desktop_keyboard_input() -> void:
	if formation.prep_active or progress.paused or progress.has_arrived:
		return
	if encounter_ctrl != null and encounter_ctrl.is_active():
		return
	if get_viewport() and get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var vx := 0.0
	var vy := 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		vx += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		vx -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		vy += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		vy -= 1.0
	if absf(vx) > 0.05 or absf(vy) > 0.05:
		if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
			_desktop_boat_key_held = true
		set_actor_manual_input(_selected_actor_id, Vector2(vx, vy).normalized(), true, "")
	elif _desktop_boat_key_held and route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		_desktop_boat_key_held = false
		boat_manual_input = Vector2.ZERO
		boat_manual_until_ms = 0

func toggle_running(actor_id: String) -> void:
	var cid:=TravelRules5e.canonical_actor_id(actor_id)
	if current_role!="player" or not route or route.transport_mode!=TravelTypes.TransportMode.FOOT: return
	if not actor_states.has(cid) or not formation.can_requester_edit(cid,"",false): return
	var state: Dictionary=actor_states[cid]
	state.running=not state.get("running",false)
	emit_snapshot()

func set_actor_manual_input(actor_id: String, input_vec: Vector2, is_dm: bool = false, requester_seat: String = "") -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	if not is_dm and not formation.can_requester_edit(cid, requester_seat, false):
		return {"ok": false, "error": "Solo puedes mover los personajes que controlas."}
	var clamped := input_vec.limit_length(1.0)
	var now_ms := Time.get_ticks_msec()
	if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		var helm_id := formation.get_boat_helm_actor_id()
		if not is_dm and cid != helm_id:
			return {"ok": false, "boat_passenger_blocked": true, "error": "Estás embarcado: solo el timonel (%s) o el DM dirigen el bote." % helm_id}
		boat_manual_input = clamped
		boat_manual_until_ms = now_ms + 380
		if clamped.length() > 0.08:
			boat_auto_sail = false
		return {"ok": true, "boat": true, "helm_id": helm_id}
	if not actor_states.has(cid):
		return {"ok": false, "error": "Personaje no presente en el viaje."}
	var st: Dictionary = actor_states[cid]
	st["manual_input"] = clamped
	st["manual_until_ms"] = now_ms + 380
	st["disconnected"] = false
	if clamped.length() > 0.08:
		# Manual control always takes priority and cancels auto-march / regrouping for THIS actor!
		st["auto_march"] = false
		st["regrouping"] = false
	return {"ok": true, "actor_id": cid}

func set_actor_auto_march(actor_id: String, enabled: bool, requester_seat: String = "", is_dm: bool = false) -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	if not is_dm and not formation.can_requester_edit(cid, requester_seat, false):
		return {"ok": false, "error": "No controlas a este personaje."}
	if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		if not is_dm and cid != formation.get_boat_helm_actor_id():
			return {"ok": false, "error": "Solo el timonel o el DM pueden activar la navegación automática."}
		if expedition_manual and enabled:
			boat_auto_sail = false
			emit_snapshot()
			return {"ok": false, "expedition_manual": true, "boat_auto_sail": false, "error": "Expedición manual activa: el bote solo avanza bajo control manual."}
		boat_auto_sail = enabled
		if enabled:
			boat_manual_input = Vector2.ZERO
		emit_snapshot()
		return {"ok": true, "boat_auto_sail": boat_auto_sail}
	if not actor_states.has(cid):
		return {"ok": false, "error": "Personaje no presente en el viaje."}
	var st: Dictionary = actor_states[cid]
	st["auto_march"] = enabled
	if enabled:
		st["regrouping"] = false
		st["manual_input"] = Vector2.ZERO
	emit_snapshot()
	return {"ok": true, "actor_id": cid, "auto_march": enabled}

func stop_actor(actor_id: String, requester_seat: String = "", is_dm: bool = false) -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	if not is_dm and not formation.can_requester_edit(cid, requester_seat, false):
		return {"ok": false, "error": "No controlas a este personaje."}
	if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		boat_auto_sail = false
		boat_manual_input = Vector2.ZERO
		emit_snapshot()
		return {"ok": true, "boat_stopped": true}
	if not actor_states.has(cid):
		return {"ok": false, "error": "Personaje no encontrado."}
	var st: Dictionary = actor_states[cid]
	st["auto_march"] = false
	st["regrouping"] = false
	st["manual_input"] = Vector2.ZERO
	st["is_moving"] = false
	emit_snapshot()
	return {"ok": true, "actor_id": cid, "stopped": true}

func request_regroup(actor_id: String = "", whole_group: bool = false, requester_seat: String = "", is_dm: bool = false) -> Dictionary:
	if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT:
		return {"ok": true, "boat": true, "message": "El grupo ya viaja unido en el bote."}
	var targets: Array[String] = []
	if whole_group and is_dm:
		for mid in actor_states.keys():
			targets.append(String(mid))
	else:
		var cid := TravelRules5e.canonical_actor_id(actor_id if not actor_id.is_empty() else _selected_actor_id)
		if not is_dm and not formation.can_requester_edit(cid, requester_seat, false):
			return {"ok": false, "error": "Solo puedes reagrupar a tus personajes."}
		if actor_states.has(cid):
			targets.append(cid)
	for tid in targets:
		var st: Dictionary = actor_states[tid]
		st["regrouping"] = true
		st["auto_march"] = false
		st["manual_input"] = Vector2.ZERO
	emit_snapshot()
	return {"ok": true, "regrouping_actors": targets}

func on_player_disconnected(actor_id: String) -> void:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	if actor_states.has(cid):
		var st: Dictionary = actor_states[cid]
		st["disconnected"] = true
		st["manual_input"] = Vector2.ZERO
		st["manual_until_ms"] = 0
		if pause_actor_on_disconnect:
			st["auto_march"] = false
			st["regrouping"] = false
			st["is_moving"] = false
	if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT and cid == formation.get_boat_helm_actor_id():
		boat_manual_input = Vector2.ZERO
		if pause_actor_on_disconnect:
			boat_auto_sail = false
	emit_snapshot()

func on_player_reconnected(actor_id: String, seat_id: String = "") -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	if actor_states.has(cid):
		var st: Dictionary = actor_states[cid]
		st["disconnected"] = false
		if not seat_id.is_empty():
			st["owner_seat_id"] = seat_id
	var p := formation.find_participant(cid)
	if not p.is_empty() and not seat_id.is_empty():
		p["owner_seat_id"] = seat_id
	emit_snapshot()
	return {"ok": true, "actor_id": cid, "state": actor_states.get(cid, {}).duplicate(true)}

func get_nearby_interactables(actor_id: String = "") -> Array[Dictionary]:
	var cid := TravelRules5e.canonical_actor_id(actor_id if not actor_id.is_empty() else _selected_actor_id)
	var st: Dictionary = actor_states.get(cid, {})
	var akm := float(st.get("outbound_km", progress.outbound_km))
	var out: Array[Dictionary] = []
	if route == null:
		return out
	var seg := route.get_segment_at_outbound_km(akm)
	if seg != null and not seg.allow_camp_id.is_empty():
		var allow_prompt := true
		if route.id == "R1" and seg.allow_camp_id == "camp-playa":
			# Campamento Playa sits at km 2.04 — never show the detour prompt prematurely back at km 1.15!
			allow_prompt = absf(akm - 2.04) <= 0.34
		if allow_prompt:
			var camp_label := "Desvío a Campamento Playa" if seg.allow_camp_id == "camp-playa" else (
				"Desvío al Campamento del Bosque" if seg.allow_camp_id == "camp-bosque" else (
					"Desvío al Refugio Costero" if seg.allow_camp_id == "camp-refugio" else ("Desvío a campamento (%s)" % seg.display_name)
				)
			)
			out.append({"id": "camp_detour", "label": camp_label, "kind": "camp", "km": akm})
	if route.id == "P1":
		if absf(akm - 0.80) <= 0.35:
			out.append({"id": "sign_p1_exit", "label": "Leer señal · Bosque hacia Pleamar", "kind": "sign", "km": 0.80})
		if absf(akm - 6.05) <= 0.45:
			out.append({"id": "mirador_vista", "label": "Asomarse al Gran Mirador de los Acantilados", "kind": "vista", "km": 6.05})
		if absf(akm - 7.42) <= 0.35:
			out.append({"id": "sign_stairs", "label": "Inspeccionar cabecera de escaleras (60 m)", "kind": "sign", "km": 7.42})
		if absf(akm - 10.0) <= 0.55:
			out.append({"id": "enter_pleamar_b1", "label": "Entrar en las Cuevas de Pleamar (B1)", "kind": "destination", "km": 10.04})
	elif route.id == "P2":
		if absf(akm - 6.18) <= 0.55:
			out.append({"id": "inspect_hot_springs", "label": "Observar las Aguas Termales", "kind": "landmark", "km": 6.18})
		if absf(akm - 10.10) <= 0.55:
			out.append({"id": "enter_pleamar_b1", "label": "Entrar en las Cuevas de Pleamar (B1)", "kind": "destination", "km": 10.14})
	elif route.id == "P3":
		if absf(akm - 4.4) <= 0.70:
			out.append({"id": "observe_hot_springs_sea", "label": "Otear la ensenada de Aguas Termales", "kind": "vista", "km": 4.4})
		if absf(akm - 7.2) <= 0.55:
			out.append({"id": "dock_pleamar_b1", "label": "Desembarcar en Pleamar (B1)", "kind": "destination", "km": 7.4})
	elif route.id == "R1":
		if akm <= 0.30 and (progress.direction == TravelTypes.Direction.RETURN or _r1_departed_origin):
			out.append({"id": "dock_retiro_pier", "label": "Atracar en el Muelle del Retiro (Z1)", "kind": "destination", "km": 0.0})
		if absf(akm - 2.6) <= 0.60:
			out.append({"id": "inspect_dragon_bones", "label": "Examinar los huesos de Clyssavar", "kind": "vista", "km": 2.6})
		if akm >= 3.55:
			out.append({"id": "moor_pecio_c1", "label": "Amarrar a estribor del Rosa de los Vientos (C1)", "kind": "destination", "km": 4.0})
			out.append({"id": "approach_pecio_c9", "label": "Aproximarse a la brecha sumergida de popa (C9)", "kind": "destination", "km": 4.0})
	return out

func interact_near(actor_id: String = "", target_id: String = "") -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id if not actor_id.is_empty() else _selected_actor_id)
	stop_actor(cid, "", true)
	var items := get_nearby_interactables(cid)
	var chosen: Dictionary = {}
	for it in items:
		if target_id.is_empty() or String(it["id"]) == target_id:
			chosen = it
			break
	if chosen.is_empty():
		last_interaction_notice = "%s observa el entorno y la senda." % String(actor_states.get(cid, {}).get("name", cid.capitalize()))
		emit_snapshot()
		return {"ok": true, "kind": "observe", "notice": last_interaction_notice}
	var iid := String(chosen["id"])
	if iid == "camp_detour":
		var sep := compute_separation_state()
		if bool(sep.get("excessive", false)) and not allow_wide_split:
			split_exit_warning = "Parte del grupo está a %.1f m; reagrupaos o autoriza división antes de entrar al campamento." % float(sep["max_consecutive_m"])
			emit_snapshot()
			return {"ok": false, "split_warning": split_exit_warning, "error": split_exit_warning}
		request_camp_detour()
		return {"ok": true, "kind": "camp", "notice": "Entrando al desvío de campamento."}
	if iid == "moor_pecio_c1":
		persistence.pecio_state["entry_choice"] = "c1_shrouds"
		progress.outbound_km = route.total_km
		progress.has_arrived = true
		_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.OUTBOUND))
		return {"ok": true, "kind": "destination", "entry_choice": "c1_shrouds", "notice": "Amarrando a estribor junto a la jarcia de C1."}
	if iid == "approach_pecio_c9":
		persistence.pecio_state["entry_choice"] = "c9_hull_breach"
		progress.outbound_km = route.total_km
		progress.has_arrived = true
		_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.OUTBOUND))
		return {"ok": true, "kind": "destination", "entry_choice": "c9_hull_breach", "notice": "Aproximando a la brecha sumergida de popa (C9)."}
	if iid == "dock_retiro_pier":
		progress.outbound_km = 0.0
		progress.has_arrived = true
		_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.RETURN))
		return {"ok": true, "kind": "destination", "notice": "Atracando en el Muelle del Retiro (Z1)."}
	last_interaction_notice = "%s: %s." % [String(actor_states.get(cid, {}).get("name", cid.capitalize())), String(chosen["label"])]
	emit_snapshot()
	return {"ok": true, "kind": String(chosen["kind"]), "id": iid, "notice": last_interaction_notice}

func _cancel_all_auto_march() -> void:
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		st["auto_march"] = false
		st["regrouping"] = false
		st["is_moving"] = false
	boat_auto_sail = false

func _clear_manual_inputs() -> void:
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		st["manual_input"] = Vector2.ZERO
		st["manual_until_ms"] = 0
	boat_manual_input = Vector2.ZERO
	boat_manual_until_ms = 0

func step_individual_gameplay(dt: float) -> Dictionary:
	var res := {"any_moving": false, "clock_minutes": 0.0, "is_rowing": false}
	if route == null or progress.has_arrived or progress.paused or formation.prep_active:
		for mid in actor_states:
			(actor_states[mid] as Dictionary)["is_moving"] = false
		return res
	if encounter_ctrl != null and encounter_ctrl.is_active():
		_cancel_all_auto_march()
		_clear_manual_inputs()
		return res
	if presentation.is_cinematic_active() and presentation.active_cinematic_id in ["cin_tide_surge", "cin_compass_rose_reveal", "cin_curse_mist"]:
		_cancel_all_auto_march()

	var now_ms := Time.get_ticks_msec()
	var is_boat := (route.transport_mode == TravelTypes.TransportMode.BOAT)
	var sign_dir := -1.0 if progress.direction == TravelTypes.Direction.RETURN else 1.0
	var max_x := maxf(400.0, environment.world_length_px - 140.0) if environment != null else (route.total_km * get_route_px_per_km())
	var diff_terrain := bool(_last_eval_tide.get("difficult_terrain", false))
	var tide_blocked := bool(_last_eval_tide.get("blocked", false))
	var base_game_min := (dt * progress.playback_speed * TravelTypes.TIME_COMPRESSION_RATIO) / 60.0

	if is_boat:
		var outbound_sign := _outbound_screen_sign()
		if boat_manual_until_ms < now_ms:
			boat_manual_input = Vector2.ZERO
		var dir_x := 0.0
		var dir_y := 0.0
		if absf(boat_manual_input.x) > 0.08 or absf(boat_manual_input.y) > 0.08:
			if absf(boat_manual_input.x) > 0.08:
				dir_x = signf(boat_manual_input.x)
			if absf(boat_manual_input.y) > 0.08:
				dir_y = clampf(boat_manual_input.y, -1.0, 1.0)
		elif boat_auto_sail and not progress.manual_mode and not expedition_manual:
			dir_x = sign_dir * outbound_sign

		# EXP01-R3 Fases 2 & 3: Reusable 2.5D maritime 90-degree turn & depth approach state machine!
		var mult := rules.get_effective_speed_multiplier(route.transport_mode, weather.current_kind, false)
		# Following the coast into a cave bends forward input into depth. Releasing
		# the helm stops at the current pose, backing away still uses normal navigation.
		if route.id=="P3" and progress.direction==TravelTypes.Direction.OUTBOUND and dir_x>0.08 and absf(dir_y)<0.08:
			var cave: Dictionary=maritime_nav.get_destination_by_id("pleamar_b1")
			if not cave.is_empty() and progress.outbound_km>=float(cave.along_km)-0.10:
				if maritime_nav.heading_deg<=1.0: maritime_nav.lateral_facing=TravelTypes.Direction.OUTBOUND
				dir_y=-dir_x
				dir_x=0.0
		var nav_step: Dictionary = maritime_nav.step_navigation(dt, progress.outbound_km, Vector2(dir_x, dir_y), mult, _r1_departed_origin or progress.direction == TravelTypes.Direction.RETURN)
		if maritime_nav.heading_deg > 0.5 and nav_step.has("turn_facing"):
			boat_facing = int(nav_step["turn_facing"])
		var mooring_dest_id := String(nav_step.get("mooring_dest_id", ""))
		if not mooring_dest_id.is_empty():
			if mooring_dest_id == "camp_playa":
				request_camp_detour()
			elif mooring_dest_id == "retiro_pier":
				progress.outbound_km = 0.0
				progress.has_arrived = true
				_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.RETURN))
			elif mooring_dest_id == "pleamar_b1":
				progress.outbound_km = route.total_km
				progress.has_arrived = true
				_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.OUTBOUND))
			elif mooring_dest_id == "pecio_south":
				persistence.pecio_state["entry_choice"] = "c1_shrouds"
				progress.outbound_km = route.total_km
				progress.has_arrived = true
				_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.OUTBOUND))
			else:
				progress.has_arrived = true
				_on_progress_arrived(route.get_target_for_direction(progress.direction))
			res["any_moving"] = true
			res["is_rowing"] = true
			return res

		var allow_lat := bool(nav_step.get("allow_lateral_x", true))
		var lat_scale := float(nav_step.get("lateral_scale", 1.0))
		var nav_rowing := bool(nav_step.get("is_rowing", false))
		if absf(dir_x) <= 0.05 and absf(dir_y) <= 0.05 and not nav_rowing:
			for mid in actor_states:
				(actor_states[mid] as Dictionary)["is_moving"] = false
			return res
		if absf(dir_y) > 0.05 and maritime_nav.stage <= MaritimeNav25D.ApproachStage.SIGHTING:
			boat_lane_y = clampf(boat_lane_y + dir_y * 28.0 * dt, -18.0, 18.0)
		if allow_lat and absf(dir_x) > 0.05 and base_game_min > 0.0:
			var seg := progress.current_segment
			var base_km_per_min := (seg.km / maxf(0.1, seg.base_minutes)) if seg != null else (TravelTypes.BOAT_BASE_SPEED_KMH / 60.0)
			var km_step := base_game_min * base_km_per_min * mult * clampf(lat_scale, 0.15, 1.0)
			var next_km := clampf(progress.outbound_km + dir_x * outbound_sign * km_step, 0.0, route.total_km)
			var moved_km := absf(next_km - progress.outbound_km)
			if maritime_nav.heading_deg <= 0.5:
				boat_facing = TravelTypes.Direction.RETURN if dir_x < 0.0 else TravelTypes.Direction.OUTBOUND
				maritime_nav.lateral_facing = boat_facing
				maritime_nav.turn_facing = boat_facing
			if moved_km > 0.00001:
				var old_seg := progress.current_segment
				progress.outbound_km = next_km
				if progress.direction == TravelTypes.Direction.OUTBOUND and progress.outbound_km > 0.04:
					_r1_departed_origin = true
				progress.current_segment = route.get_segment_at_outbound_km(progress.outbound_km)
				if progress.current_segment != old_seg:
					progress.segment_changed.emit(old_seg, progress.current_segment)
				if route.id == "R1" and progress.current_segment != null and progress.current_segment.id == "R1.2":
					persistence.discover_waypoint("camp_playa")
				_last_synced_progress_km = progress.outbound_km
				var bx := clampf(_km_to_world_x(progress.outbound_km), 180.0, max_x)
				for mid in actor_states:
					var st: Dictionary = actor_states[mid]
					st["world_x"] = bx
					st["outbound_km"] = progress.outbound_km
					st["facing"] = boat_facing
					st["is_moving"] = true
					st["distance_walked_km"] = float(st.get("distance_walked_km", 0.0)) + moved_km
					st["active_march_minutes"] = float(st.get("active_march_minutes", 0.0)) + base_game_min
					st["segment_id"] = progress.current_segment.id if progress.current_segment else ""
				# Single global clock advance (NEVER multiplied by N passengers!)
				clock.advance_game_minutes(base_game_min)
				rules.tick_travel_minutes(base_game_min)
				weather.advance_minutes(base_game_min)
				_last_eval_tide = tide.evaluate(clock, progress.current_segment)
				if not expedition_manual and encounter_ctrl and encounter_ctrl.has_method("step_travel"):
					encounter_ctrl.call("step_travel", self, base_game_min)
				res["any_moving"] = true
				res["is_rowing"] = true
				res["clock_minutes"] = base_game_min
				var reached_dest := (progress.direction == TravelTypes.Direction.OUTBOUND and progress.outbound_km >= route.total_km - 0.001) \
					or (progress.direction == TravelTypes.Direction.RETURN and progress.outbound_km <= 0.001)
				var returned_to_origin := expedition_manual and progress.direction == TravelTypes.Direction.OUTBOUND and _r1_departed_origin and (dir_x * outbound_sign) < 0.0 and progress.outbound_km <= 0.002
				if reached_dest and not (route.id=="P3" and progress.direction==TravelTypes.Direction.OUTBOUND):
					progress.has_arrived = true
					_on_progress_arrived(route.get_target_for_direction(progress.direction))
				elif returned_to_origin:
					progress.has_arrived = true
					_on_progress_arrived(route.get_target_for_direction(TravelTypes.Direction.RETURN))
		elif nav_rowing or absf(dir_y) > 0.05:
			# Advance global clock gently during 90-degree turn / depth approach rowing!
			if base_game_min > 0.0:
				clock.advance_game_minutes(base_game_min * 0.5)
				weather.advance_minutes(base_game_min * 0.5)
			for mid in actor_states:
				(actor_states[mid] as Dictionary)["is_moving"] = true
			res["any_moving"] = true
			res["is_rowing"] = true
			res["clock_minutes"] = base_game_min * 0.5
		return res

	# On foot: independent per-actor movement (manual + optional auto-march + real-walk regrouping)
	var sep_before := compute_separation_state()
	var active_ids := formation.get_ordered_active_ids()
	var total := active_ids.size()
	if total <= 0:
		return res

	# Compute meeting centroid for regrouping & formation trailing targets
	var centroid_x := 0.0
	for mid in active_ids:
		centroid_x += float((actor_states[mid] as Dictionary).get("world_x", 180.0))
	centroid_x /= float(total)

	var any_moved := false
	for i in range(total):
		var mid := active_ids[i]
		var st: Dictionary = actor_states[mid]
		if bool(st.get("disconnected", false)) and pause_actor_on_disconnect:
			st["is_moving"] = false
			continue
		if int(st.get("manual_until_ms", 0)) < now_ms:
			st["manual_input"] = Vector2.ZERO
		var man: Vector2 = st.get("manual_input", Vector2.ZERO)
		var akm := float(st.get("outbound_km", progress.outbound_km))
		var seg := route.get_segment_at_outbound_km(akm)
		var base_km_per_min := (seg.km / maxf(0.1, seg.base_minutes)) if seg != null else 0.075
		var mult := rules.get_member_speed_multiplier(mid, route.transport_mode, weather.current_kind, diff_terrain)
		# Personal sprint preserves terrain, exhaustion, tide and separation limits.
		if st.get("running", false):
			mult *= 1.75 / (TravelTypes.pace_speed_multiplier(rules.pace) if rules.pace == TravelTypes.TravelPace.FAST else 1.0)
		var max_step_px := base_game_min * base_km_per_min * mult * PX_PER_KM
		var moved_this := false
		var cur_x := float(st.get("world_x", 180.0))
		var cur_ly := float(st.get("lane_y", 0.0))

		if man.length() > 0.08:
			# Manual movement: forward, backward, overtake, and depth movement within walkable lane width!
			if not tide_blocked or (man.x * sign_dir < 0.0):
				var dx_px := man.x * max_step_px * 1.15
				var dy_px := man.y * MANUAL_LANE_SPEED_PX * dt
				var cand_x := clampf(cur_x + dx_px, 120.0, max_x)
				# Soft guard if exceeding max separation without DM wide-split authorization
				if not allow_wide_split and total > 1:
					var would_exceed := absf(cand_x - centroid_x) > (max_separation_m * TACTICAL_PX_PER_M * 0.92) and absf(cand_x - centroid_x) > absf(cur_x - centroid_x)
					if would_exceed:
						cand_x = cur_x
				var bounds := environment.get_walkable_lane_bounds(cand_x) if environment != null else Vector2(-22.0, 24.0)
				var cand_ly := clampf(cur_ly + dy_px, bounds.x, bounds.y)
				if absf(cand_x - cur_x) > 0.02 or absf(cand_ly - cur_ly) > 0.02:
					st["world_x"] = cand_x
					st["lane_y"] = cand_ly
					st["outbound_km"] = clampf(cand_x / PX_PER_KM, 0.0, route.total_km)
					if absf(man.x) > 0.08:
						st["facing"] = TravelTypes.Direction.RETURN if man.x < 0.0 else TravelTypes.Direction.OUTBOUND
					st["distance_walked_km"] = float(st.get("distance_walked_km", 0.0)) + absf(cand_x - cur_x) / PX_PER_KM
					st["active_march_minutes"] = float(st.get("active_march_minutes", 0.0)) + base_game_min
					moved_this = true
		elif bool(st.get("regrouping", false)):
			var target_off := _formation_offset_for_slot(i, total, progress.direction)
			var target_x := clampf(centroid_x + target_off.x, 120.0, max_x)
			var diff_x := target_x - cur_x
			var bounds := environment.get_walkable_lane_bounds(cur_x) if environment != null else Vector2(-22.0, 24.0)
			var target_ly := clampf(target_off.y, bounds.x, bounds.y)
			if absf(diff_x) <= 6.0 and absf(target_ly - cur_ly) <= 2.5:
				st["regrouping"] = false
			else:
				var step_x := signf(diff_x) * minf(absf(diff_x), maxf(max_step_px * 1.15, 2.0))
				st["world_x"] = clampf(cur_x + step_x, 120.0, max_x)
				st["lane_y"] = lerpf(cur_ly, target_ly, clampf(dt * 4.5, 0.05, 1.0))
				st["outbound_km"] = clampf(float(st["world_x"]) / PX_PER_KM, 0.0, route.total_km)
				st["facing"] = TravelTypes.Direction.RETURN if step_x < 0.0 else TravelTypes.Direction.OUTBOUND
				st["distance_walked_km"] = float(st.get("distance_walked_km", 0.0)) + absf(step_x) / PX_PER_KM
				st["active_march_minutes"] = float(st.get("active_march_minutes", 0.0)) + base_game_min
				moved_this = true
		elif bool(st.get("auto_march", false)) and not progress.manual_mode and not tide_blocked:
			# Auto-march: advance along route while keeping gentle formation spacing & stopping if leader is too far ahead!
			var front_blocked := bool(sep_before.get("excessive", false)) and not allow_wide_split and String(sep_before.get("front_actor_id", "")) == mid
			if front_blocked:
				st["auto_march"] = false
			else:
				var target_off := _formation_offset_for_slot(i, total, progress.direction)
				var desired_rel := (centroid_x + target_off.x) - cur_x
				var pace_bias := clampf(1.0 + (desired_rel * sign_dir) / 260.0, 0.65, 1.28)
				var step_x := sign_dir * max_step_px * pace_bias
				var cand_x := clampf(cur_x + step_x, 120.0, max_x)
				var bounds := environment.get_walkable_lane_bounds(cand_x) if environment != null else Vector2(-22.0, 24.0)
				var target_ly := clampf(target_off.y, bounds.x, bounds.y)
				if absf(cand_x - cur_x) > 0.01:
					st["world_x"] = cand_x
					st["lane_y"] = lerpf(cur_ly, target_ly, clampf(dt * 3.0, 0.04, 1.0))
					st["outbound_km"] = clampf(cand_x / PX_PER_KM, 0.0, route.total_km)
					st["facing"] = progress.direction
					st["distance_walked_km"] = float(st.get("distance_walked_km", 0.0)) + absf(cand_x - cur_x) / PX_PER_KM
					st["active_march_minutes"] = float(st.get("active_march_minutes", 0.0)) + base_game_min
					moved_this = true

		st["is_moving"] = moved_this
		var nseg := route.get_segment_at_outbound_km(float(st["outbound_km"]))
		st["segment_id"] = nseg.id if nseg != null else ""
		if moved_this:
			any_moved = true

	if any_moved and base_game_min > 0.0:
		# Update authoritative route progress & advance SINGLE global clock ONCE (never N times, never backwards!)
		var new_sum_km := 0.0
		var front_km := 0.0 if progress.direction == TravelTypes.Direction.OUTBOUND else route.total_km
		for mid in active_ids:
			var akm := float((actor_states[mid] as Dictionary).get("outbound_km", progress.outbound_km))
			new_sum_km += akm
			if progress.direction == TravelTypes.Direction.OUTBOUND:
				front_km = maxf(front_km, akm)
			else:
				front_km = minf(front_km, akm)
		var avg_km := clampf(new_sum_km / float(total), 0.0, route.total_km)
		var old_seg := progress.current_segment
		progress.outbound_km = avg_km
		progress.elapsed_game_minutes += base_game_min
		progress.segment_elapsed_minutes += base_game_min
		progress.current_segment = route.get_segment_at_outbound_km(progress.outbound_km)
		_last_synced_progress_km = progress.outbound_km
		if progress.current_segment != old_seg:
			progress.segment_elapsed_minutes = 0.0
			progress.segment_changed.emit(old_seg, progress.current_segment)
		clock.advance_game_minutes(base_game_min)
		rules.tick_travel_minutes(base_game_min)
		weather.advance_minutes(base_game_min)
		_last_eval_tide = tide.evaluate(clock, progress.current_segment)
		if encounter_ctrl and encounter_ctrl.has_method("step_travel"):
			encounter_ctrl.call("step_travel", self, base_game_min)
		_check_milestone_cinematics()

		# Arrival check with explicit split-party guard (never silently drag/duplicate distant characters!)
		var front_reached := (progress.direction == TravelTypes.Direction.OUTBOUND and front_km >= route.total_km - 0.16) \
			or (progress.direction == TravelTypes.Direction.RETURN and front_km <= 0.16)
		var all_reached := (progress.direction == TravelTypes.Direction.OUTBOUND and avg_km >= route.total_km - 0.18) \
			or (progress.direction == TravelTypes.Direction.RETURN and avg_km <= 0.18)
		var sep_after := compute_separation_state()
		if front_reached and not all_reached and bool(sep_after.get("excessive", false)) and not allow_wide_split:
			split_exit_warning = "Un personaje llegó al final del tramo pero el grupo está separado (%.1f m). Reagrupaos o que el DM autorice la división." % float(sep_after["max_consecutive_m"])
		elif all_reached:
			split_exit_warning = ""
			progress.has_arrived = true
			_on_progress_arrived(route.get_target_for_direction(progress.direction))
		else:
			split_exit_warning = ""
		res["any_moving"] = true
		res["clock_minutes"] = base_game_min
	return res

func _forest_light(vis: Dictionary) -> void:
	if route.id != "P1" or not party_node:
		if forest_air: forest_air.hide()
		return
	if not forest_air:
		forest_air = ForestAir.new()
		add_child(forest_air)
		forest_air.build(true)
		forest_air.fire = environment.forest_hearth
		forest_air.lantern = environment.forest_lamp
	var bodies := PackedVector4Array()
	for actor in party_node.actor_nodes.values():
		var foot: Vector2 = actor.root.global_position
		bodies.append(Vector4(foot.x,foot.y,actor.target_h,1.))
	bodies.resize(3)
	if environment.shrub_foliage_mat:
		environment.shrub_foliage_mat.set_shader_parameter("footsteps",bodies)
	var sun := (1.-float(vis.darkness))*(1.-weather.rain_amount)
	forest_air.follow(main_camera.position.x/get_route_px_per_km(),bodies,sun,
			weather.fog_density,weather.reduced_effects,-float(vis.light_dir_x))

func _process(dt: float) -> void:
	if not initialized or route == null:
		return
	weather.update(dt)
	_last_eval_tide = tide.evaluate(clock, progress.current_segment)
	_poll_desktop_keyboard_input()

	var step_res := step_individual_gameplay(dt)
	var is_boat := (route.transport_mode == TravelTypes.TransportMode.BOAT)
	var is_moving := bool(step_res.get("any_moving", false))
	var is_rowing := bool(step_res.get("is_rowing", false))
	var seg_id := progress.current_segment.id if progress.current_segment != null else ""
	var enc_focus_x := encounter_ctrl.get_focus_world_x() if (encounter_ctrl != null and encounter_ctrl.is_active()) else -1.0
	presentation.maritime_depth_mods = maritime_nav.compute_camera_depth_modifiers() if is_boat else {}
	if main_camera == null or not bool(main_camera.get_meta("review_hold_cam", false)):
		presentation.update_camera_for_group(main_camera, dt, actor_states, environment, boat_facing if is_boat else progress.direction, is_moving, is_boat, weather.get_wave_choppiness(), seg_id, environment.world_length_px if environment != null else 0.0, enc_focus_x, weather.reduced_effects, TACTICAL_PX_PER_M)
	if is_boat and environment != null and environment.has_method("update_maritime_25d_projections"):
		environment.call("update_maritime_25d_projections", maritime_nav, _current_world_anchor().x)
	var vis := environment.update_visuals(dt, main_camera.position, progress.current_segment, clock, weather, tide, presentation, is_moving)
	_sync_actor_world_positions(dt, vis, is_rowing)
	_forest_light(vis)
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
		persistence.discover_waypoint(moor)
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
				environment.build_scenery_for_route(route, get_route_px_per_km(), persistence)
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
	persistence.camp_visits.append({
		"camp_id": seg.allow_camp_id,
		"route_id": route.id if route else "",
		"outbound_km": progress.outbound_km,
		"clock_hhmm": clock.get_time_hhmm(),
	})
	if seg.allow_camp_id == "camp-playa":
		persistence.discover_waypoint("camp_playa")
		if route != null and route.requires_rowboat:
			persistence.set_rowboat_location("camp_playa", route.id)
	persistence.travel_resume_point = export_snapshot()
	camp_detour_requested.emit(seg.allow_camp_id, persistence.travel_resume_point)
	return true

func _sync_formation_to_runtime() -> void:
	rules.sync_order_from_formation(formation)
	_init_actor_states_from_formation(progress.outbound_km, true, false)
	if party_node != null:
		party_node.reorder_from_rules(rules.marching_order)
	if vehicle_node != null and vehicle_node.has_method("configure_for_route") and route != null:
		vehicle_node.call("configure_for_route", route, boat_facing, rules.marching_order, clock)
	_sync_actor_world_positions()

func get_actor_world_positions_map() -> Dictionary:
	var out: Dictionary = {}
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		if bool(st.get("active_in_travel", true)):
			out[String(mid)] = float(st.get("world_x", 0.0))
	return out

func export_snapshot() -> Dictionary:
	var seg := progress.current_segment
	_last_eval_tide = tide.evaluate(clock, seg)
	var sep := compute_separation_state()
	var light_lvl := rules.get_mechanical_light_level(clock, seg)
	var tactical := rules.compute_formation_tactical_context(get_actor_world_positions_map(), progress.direction, light_lvl)
	var serial_actors: Dictionary = {}
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		serial_actors[mid] = {
			"id": String(st.get("id", mid)),
			"table_actor_id": String(st.get("table_actor_id", mid)),
			"name": String(st.get("name", mid)),
			"control_kind": String(st.get("control_kind", "player")),
			"owner_seat_id": String(st.get("owner_seat_id", "")),
			"active_in_travel": bool(st.get("active_in_travel", true)),
			"formation_index": int(st.get("formation_index", 0)),
			"slot_label": String(st.get("slot_label", "")),
			"boat_seat": String(st.get("boat_seat", "lookout")),
			"world_x": float(st.get("world_x", 0.0)),
			"lane_y": float(st.get("lane_y", 0.0)),
			"outbound_km": float(st.get("outbound_km", 0.0)),
			"facing": int(st.get("facing", progress.direction)),
			"auto_march": bool(st.get("auto_march", false)),
			"running": bool(st.get("running",false)),
			"regrouping": bool(st.get("regrouping", false)),
			"is_moving": bool(st.get("is_moving", false)),
			"segment_id": String(st.get("segment_id", "")),
			"distance_walked_km": snappedf(float(st.get("distance_walked_km", 0.0)), 0.001),
			"active_march_minutes": snappedf(float(st.get("active_march_minutes", 0.0)), 0.1),
			"disconnected": bool(st.get("disconnected", false)),
		}
	return {
		"route_id": route.id if route else "",
		"route_name": route.display_name if route else "",
		"origin_map_id": route.origin_map_id if route else "",
		"destination_map_id": route.destination_map_id if route else "",
		"direction": TravelTypes.direction_to_string(progress.direction),
		"outbound_screen_dir": route.outbound_screen_dir if route else 1,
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
		"last_interaction_notice": last_interaction_notice,
		"split_exit_warning": split_exit_warning,
		"clock": clock.to_dict(),
		"clock_hhmm": clock.get_time_hhmm(),
		"day_phase": clock.get_day_phase_label(),
		"env_time": clock.get_env_time(),
		"weather": weather.to_dict(),
		"tide": _last_eval_tide,
		"rules": rules.to_dict(),
		"formation": formation.to_dict(),
		"actor_states": serial_actors,
		"separation": sep,
		"tactical_formation": tactical,
		"max_separation_m": max_separation_m,
		"allow_wide_split": allow_wide_split,
		"boat_auto_sail": boat_auto_sail,
		"expedition_manual": expedition_manual,
		"boat_facing": boat_facing,
		"boat_lane_y": boat_lane_y,
		"maritime_nav": maritime_nav.to_dict(),
		"discovered_waypoints": persistence.discovered_waypoints.duplicate(),
		"expedition_split_policy": persistence.expedition_split_policy,
		"dm_focus_actor_id": presentation.dm_focus_actor_id,
		"camera_framing": presentation.framing_state,
		"offscreen_indicators": presentation.offscreen_indicators.duplicate(true),
		"nearby_interactables": get_nearby_interactables(_selected_actor_id),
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

func apply_player_travel_action(actor_id: String, payload: Dictionary, seat_id: String = "") -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	var kind := String(payload.get("kind", ""))
	match kind:
		"set_auto_march":
			return set_actor_auto_march(cid, bool(payload.get("enabled", true)), seat_id, false)
		"stop", "stop_actor":
			return stop_actor(cid, seat_id, false)
		"request_regroup":
			return request_regroup(cid, false, seat_id, false)
		"interact":
			return interact_near(cid, String(payload.get("target_id", "")))
		"propose_formation_slot":
			var r := formation.propose_slot(cid, int(payload.get("slot", 0)), seat_id, int(payload.get("version", -1)), false)
			if bool(r.get("ok", false)):
				_sync_formation_to_runtime()
			emit_snapshot()
			return r
		"step_formation":
			var r2 := formation.step_member(cid, int(payload.get("delta", 0)), seat_id, false)
			if bool(r2.get("ok", false)):
				_sync_formation_to_runtime()
			emit_snapshot()
			return r2
		"confirm_formation":
			var r3 := formation.set_member_ready(cid, bool(payload.get("ready", true)), seat_id, false)
			if bool(r3.get("ok", false)):
				_sync_formation_to_runtime()
			emit_snapshot()
			return r3
		"select_boat_seat":
			var r4 := formation.select_boat_seat(cid, String(payload.get("seat", "lookout")), seat_id, false)
			if bool(r4.get("ok", false)):
				_sync_formation_to_runtime()
			emit_snapshot()
			return r4
		"set_activity":
			if not formation.can_requester_edit(cid, seat_id, false):
				return {"ok": false, "error": "No controlas a este personaje."}
			var act_i := int(payload.get("activity", TravelTypes.PartyActivity.WATCH))
			var p := formation.find_participant(cid)
			if not p.is_empty():
				p["activity"] = act_i
				_sync_formation_to_runtime()
				emit_snapshot()
				return {"ok": true, "actor_id": cid, "activity": act_i}
			return {"ok": false, "error": "Personaje no encontrado."}
		"tide_choice":
			var ch := String(payload.get("choice", payload.get("action_id", "")))
			if ch == "dm_override":
				return {"ok": false, "error": "La excepción de marea es exclusiva del DM"}
			return execute_tide_tactical_choice(ch, cid, false)
		"resolve_event":
			if encounter_ctrl:
				var o := encounter_ctrl.resolve_action(self, String(payload.get("choice", payload.get("action_id", ""))), -1, cid)
				emit_snapshot()
				return o
	return {"ok": false, "error": "Acción de viaje no permitida para jugadores"}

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
			if route != null and route.transport_mode == TravelTypes.TransportMode.BOAT and maritime_nav.heading_deg <= 0.5:
				boat_facing = _visual_facing_for_travel_dir(progress.direction)
				maritime_nav.lateral_facing = boat_facing
				maritime_nav.turn_facing = boat_facing
		"switch_route":
			var rid := String(cmd.get("route_id", cmd.get("value", "P1")))
			var rdir := String(cmd.get("direction", "outbound"))
			var cfg := {
				"route_id": rid,
				"direction": rdir,
				"role": current_role,
				"projector_ready": projector_ready,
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
			var active_ids := formation.get_ordered_active_ids()
			if active_ids.size() >= 2:
				formation.propose_slot(active_ids[active_ids.size() - 1], 0, "", -1, true)
				_sync_formation_to_runtime()
		"dm_move_formation_slot":
			var r_dm := formation.propose_slot(String(cmd.get("actor_id", _selected_actor_id)), int(cmd.get("slot", 0)), "", -1, true)
			_sync_formation_to_runtime()
			emit_snapshot()
			return r_dm
		"dm_confirm_preparation":
			var r_conf := formation.confirm_departure(true)
			_sync_formation_to_runtime()
			emit_snapshot()
			return r_conf
		"dm_reopen_preparation":
			formation.reopen_preparation()
			_cancel_all_auto_march()
			emit_snapshot()
			return {"ok": true, "prep_active": true}
		"dm_resolve_formation_conflict":
			var r_c := formation.resolve_conflict(String(cmd.get("conflict_id", "")), bool(cmd.get("approve", true)))
			_sync_formation_to_runtime()
			emit_snapshot()
			return r_c
		"dm_add_participant":
			var spec: Dictionary = cmd.get("participant", {}) if typeof(cmd.get("participant")) == TYPE_DICTIONARY else {}
			var r_add := formation.add_participant(spec, int(cmd.get("index", -1)))
			_sync_formation_to_runtime()
			emit_snapshot()
			return r_add
		"dm_set_participant_present":
			var r_pr := formation.set_participant_present(String(cmd.get("actor_id", "")), bool(cmd.get("present", true)))
			_sync_formation_to_runtime()
			emit_snapshot()
			return r_pr
		"dm_set_max_separation":
			max_separation_m = clampf(float(cmd.get("value", 15.0)), 4.0, 120.0)
			emit_snapshot()
			return {"ok": true, "max_separation_m": max_separation_m}
		"dm_set_allow_wide_split":
			allow_wide_split = bool(cmd.get("value", false))
			if allow_wide_split:
				split_exit_warning = ""
			emit_snapshot()
			return {"ok": true, "allow_wide_split": allow_wide_split}
		"dm_regroup_all":
			return request_regroup("", true, "", true)
		"dm_set_camera_focus":
			var f_id := String(cmd.get("value", "")).strip_edges()
			presentation.dm_focus_actor_id = "" if f_id in ["", "group", "auto"] else TravelRules5e.canonical_actor_id(f_id)
			emit_snapshot()
			return {"ok": true, "dm_focus_actor_id": presentation.dm_focus_actor_id}
		"dm_set_wind":
			weather.set_wind_override(cmd.get("value", "auto"))
			emit_snapshot()
			return {"ok": true, "wind_strength": weather.wind_strength}
		"dm_set_auto_march_all":
			var en := bool(cmd.get("value", true))
			boat_auto_sail = false if (expedition_manual and en) else en
			for mid in actor_states:
				(actor_states[mid] as Dictionary)["auto_march"] = en
				if en:
					(actor_states[mid] as Dictionary)["regrouping"] = false
			emit_snapshot()
			return {"ok": true, "auto_march_all": en, "boat_auto_sail": boat_auto_sail}
		"dm_set_split_policy":
			var pol := String(cmd.get("value", "require_regroup"))
			persistence.expedition_split_policy = pol if pol in ["require_regroup", "dm_allow_split"] else "require_regroup"
			allow_wide_split = (persistence.expedition_split_policy == "dm_allow_split")
			emit_snapshot()
			return {"ok": true, "expedition_split_policy": persistence.expedition_split_policy}
		"dm_fast_travel":
			var wp_id := String(cmd.get("waypoint", cmd.get("value", ""))).strip_edges()
			var force_ft := bool(cmd.get("force", false))
			if wp_id.is_empty():
				return {"ok": false, "error": "Destino de viaje rápido vacío."}
			if not force_ft and not persistence.has_discovered_waypoint(wp_id):
				return {"ok": false, "error": "Punto '%s' aún no descubierto." % wp_id}
			var tbl_ft := get_node_or_null("/root/StormwreckTable")
			if tbl_ft != null and tbl_ft.has_method("fast_travel_to_waypoint"):
				return tbl_ft.call("fast_travel_to_waypoint", wp_id, true, force_ft)
			if wp_id == "retiro_pier":
				progress.jump_to_outbound_km(0.0)
			elif wp_id == "camp_playa":
				progress.jump_to_outbound_km(2.04)
			elif wp_id == "pecio_south":
				progress.jump_to_outbound_km(route.total_km if route else 4.0)
			boat_auto_sail = false
			persistence.fast_travel_history.append({"waypoint": wp_id, "clock_hhmm": clock.get_time_hhmm()})
			emit_snapshot()
			return {"ok": true, "waypoint": wp_id, "outbound_km": progress.outbound_km}
		"dm_stop_all":
			_cancel_all_auto_march()
			for mid in actor_states:
				(actor_states[mid] as Dictionary)["manual_input"] = Vector2.ZERO
				(actor_states[mid] as Dictionary)["manual_until_ms"] = 0
			boat_manual_input = Vector2.ZERO
			boat_manual_until_ms = 0
			emit_snapshot()
			return {"ok": true, "stopped_all": true}
		"dm_set_boat_seat":
			var r_bs := formation.select_boat_seat(String(cmd.get("actor_id", _selected_actor_id)), String(cmd.get("seat", "helm")), "", true)
			_sync_formation_to_runtime()
			emit_snapshot()
			return r_bs
		"dm_toggle_projector_hud":
			if ui_node and ui_node.has_method("set_hud_visible"):
				ui_node.call("set_hud_visible", bool(cmd.get("value", true)))
			emit_snapshot()
			return {"ok": true}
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
		"clear_encounter":
			if encounter_ctrl:
				encounter_ctrl.clear_active_encounter()
			progress.paused = false
			_cancel_all_auto_march()
			_clear_manual_inputs()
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
				environment.build_scenery_for_route(route, get_route_px_per_km(), persistence)
				if environment.has_method("update_maritime_25d_projections"):
					environment.call("update_maritime_25d_projections", maritime_nav, _current_world_anchor().x)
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
				setup_session({"resume_snapshot": persistence.active_travel.duplicate(true), "world_state": persistence.to_dict(), "role": current_role, "projector_ready": projector_ready})
			emit_snapshot()
			return {"ok": true, "action": act, "path": load_path}
		_:
			return {"ok": false, "reason": "unknown_action"}
	emit_snapshot()
	return {"ok": true, "action": act}
