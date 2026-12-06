class_name TravelPersistence
extends RefCounted
## Atomic versioned save/load & world-state continuity for Travel System 2D V2.
## Tracks:
## - Active route/direction/km/segment/clock/weather/tide/party/events/seed
## - Single persistent rowboat `retiro_rowboat_01` across P3, R1, Retiro pier, Pleamar B1, Pecio
## - Shared persistent `loc_hot_springs` state (fume drakes, healing pool cooldown, wind spores)
## - 8 persistent narrative states of the Compass Rose shipwreck + Brastos tomb curse hook
## - Backward compatibility with legacy saves missing `schema_version` / `travel` fields

const SCHEMA_VERSION := 3
const DEFAULT_USER_SAVE_PATH := "user://travel_2d_v2_state.json"

var active_travel: Dictionary = {}
var rowboat_state: Dictionary = {
	"id": TravelTypes.ROWBOAT_SINGLETON_ID,
	"location_id": "retiro_pier", ## retiro_pier | pleamar_b1 | pecio_south | hot_springs | in_transit
	"route_id": "",
	"condition": "seaworthy",
	"lantern_lit": false,
	"passengers": ["cleric", "wizard", "rogue"],
}
var hot_springs_state: Dictionary = {
	"id": TravelTypes.SHARED_HOT_SPRINGS_ID,
	"drakes_status": "hidden", ## hidden | spotted | engaged | hostiles | cleared | pacified
	"drakes_alive": 3,
	"fungi_harvested": false,
	"spores_found": 0,
	"bathed_today_actor_ids": [],
}
var pecio_state: Dictionary = {
	"narrative_state": "undiscovered", ## one of TravelTypes.PECIO_NARRATIVE_STATES
	"talisman_state": "in_chest",
	"harpy_state": "absent",
	"boat_moored": true,
	"party_level": 1,
	"entry_choice": "c1_shrouds", ## c1_shrouds | c9_hull_breach
	"dragon_bones_seen": false,
	"curse_broken_day": -1,
	"brastos_tomb_hook_unlocked": false,
}
var route_history: Array[Dictionary] = []
var route_switches: Array[Dictionary] = []
var resolved_events: Dictionary = {} ## event_id -> outcome dict
var harvested_resources: Dictionary = {}
var world_flags: Dictionary = {}
var camp_visits: Array[Dictionary] = []
var travel_resume_point: Dictionary = {} ## stored when detouring into camp or combat
var discovered_waypoints: Array[String] = ["retiro_pier"]
var expedition_split_policy: String = "require_regroup" ## require_regroup | dm_allow_split
var fast_travel_history: Array[Dictionary] = []

func reset_defaults() -> void:
	active_travel.clear()
	rowboat_state = {
		"id": TravelTypes.ROWBOAT_SINGLETON_ID,
		"location_id": "retiro_pier",
		"route_id": "",
		"condition": "seaworthy",
		"lantern_lit": false,
		"passengers": ["cleric", "wizard", "rogue"],
	}
	hot_springs_state = {
		"id": TravelTypes.SHARED_HOT_SPRINGS_ID,
		"drakes_status": "hidden",
		"drakes_alive": 3,
		"fungi_harvested": false,
		"spores_found": 0,
		"bathed_today_actor_ids": [],
	}
	pecio_state = {
		"narrative_state": "undiscovered",
		"talisman_state": "in_chest",
		"harpy_state": "absent",
		"boat_moored": true,
		"party_level": 1,
		"entry_choice": "c1_shrouds",
		"dragon_bones_seen": false,
		"curse_broken_day": -1,
		"brastos_tomb_hook_unlocked": false,
	}
	route_history.clear()
	route_switches.clear()
	resolved_events.clear()
	harvested_resources.clear()
	world_flags.clear()
	camp_visits.clear()
	travel_resume_point.clear()
	discovered_waypoints = ["retiro_pier"]
	expedition_split_policy = "require_regroup"
	fast_travel_history.clear()

func discover_waypoint(wp_id: String) -> void:
	var clean := wp_id.strip_edges()
	if clean.is_empty():
		return
	if not discovered_waypoints.has(clean):
		discovered_waypoints.append(clean)

func has_discovered_waypoint(wp_id: String) -> bool:
	return discovered_waypoints.has(wp_id.strip_edges())

func can_depart_by_boat_from(location_id: String, force_dm_override: bool = false) -> Dictionary:
	if force_dm_override:
		return {"allowed": true, "reason": "Autorizado manualmente por el DM."}
	var loc := String(rowboat_state.get("location_id", "retiro_pier"))
	if loc == location_id or loc == "in_transit":
		return {"allowed": true, "reason": "El bote único del Retiro está disponible aquí."}
	return {
		"allowed": false,
		"reason": "El bote único (retiro_rowboat_01) se encuentra amarrado en '%s', no en '%s'. Regresa a por él o reubícalo como DM." % [loc, location_id],
		"current_location": loc,
	}

func set_rowboat_location(location_id: String, route_id: String = "") -> void:
	rowboat_state["location_id"] = location_id
	rowboat_state["route_id"] = route_id

func set_pecio_narrative_state(state_id: String, current_day: int = 1) -> void:
	var valid := state_id if state_id in TravelTypes.PECIO_NARRATIVE_STATES else "discovered_intact"
	pecio_state["narrative_state"] = valid
	match valid:
		"undiscovered":
			pecio_state["harpy_state"] = "absent"
			pecio_state["talisman_state"] = "in_chest"
		"discovered_intact":
			pecio_state["harpy_state"] = "absent"
		"c1_shrouds_boarded":
			pecio_state["entry_choice"] = "c1_shrouds"
			pecio_state["harpy_state"] = "absent"
		"c9_hull_breached":
			pecio_state["entry_choice"] = "c9_hull_breach"
			pecio_state["harpy_state"] = "absent"
		"harpy_returned":
			pecio_state["harpy_state"] = "returned"
		"talisman_recovered":
			pecio_state["talisman_state"] = "held"
		"curse_broken_mist":
			pecio_state["talisman_state"] = "destroyed_aboard"
			if int(pecio_state.get("curse_broken_day", -1)) < 0:
				pecio_state["curse_broken_day"] = current_day
			pecio_state["brastos_tomb_hook_unlocked"] = true
		"vanished_forever":
			pecio_state["talisman_state"] = "buried_brastos"
			pecio_state["brastos_tomb_hook_unlocked"] = true

func sync_with_pecio_world_dict(pecio_dict: Dictionary, current_day: int = 1) -> void:
	if pecio_dict.is_empty():
		return
	if pecio_dict.has("talisman_state"):
		pecio_state["talisman_state"] = String(pecio_dict["talisman_state"])
	if pecio_dict.has("harpy_state"):
		pecio_state["harpy_state"] = String(pecio_dict["harpy_state"])
	if pecio_dict.has("boat_moored"):
		pecio_state["boat_moored"] = bool(pecio_dict["boat_moored"])
	if pecio_dict.has("party_level"):
		pecio_state["party_level"] = int(pecio_dict["party_level"])
	# Derive coherent narrative state automatically when Pecio table state advances
	var ts := String(pecio_state.get("talisman_state", "in_chest"))
	var hs := String(pecio_state.get("harpy_state", "absent"))
	if ts in ["destroyed_aboard", "buried_brastos"]:
		var broke_day := int(pecio_state.get("curse_broken_day", -1))
		if broke_day > 0 and current_day > broke_day:
			set_pecio_narrative_state("vanished_forever", current_day)
		else:
			set_pecio_narrative_state("curse_broken_mist", current_day)
	elif ts in ["held", "shown_runara"]:
		set_pecio_narrative_state("talisman_recovered", current_day)
	elif hs == "returned":
		set_pecio_narrative_state("harpy_returned", current_day)

func export_pecio_world_patch() -> Dictionary:
	return {
		"talisman_state": String(pecio_state.get("talisman_state", "in_chest")),
		"harpy_state": String(pecio_state.get("harpy_state", "absent")),
		"boat_moored": bool(pecio_state.get("boat_moored", true)),
		"party_level": int(pecio_state.get("party_level", 1)),
	}

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"active_travel": active_travel.duplicate(true),
		"rowboat_state": rowboat_state.duplicate(true),
		"hot_springs_state": hot_springs_state.duplicate(true),
		"pecio_state": pecio_state.duplicate(true),
		"route_history": route_history.duplicate(true),
		"route_switches": route_switches.duplicate(true),
		"resolved_events": resolved_events.duplicate(true),
		"harvested_resources": harvested_resources.duplicate(true),
		"world_flags": world_flags.duplicate(true),
		"camp_visits": camp_visits.duplicate(true),
		"travel_resume_point": travel_resume_point.duplicate(true),
		"discovered_waypoints": discovered_waypoints.duplicate(),
		"expedition_split_policy": expedition_split_policy,
		"fast_travel_history": fast_travel_history.duplicate(true),
	}

static func migrate_legacy_payload(raw_data: Dictionary) -> Dictionary:
	## Guarantees old saves (pre-travel_v2, v2, or partial dict without schema_version) never crash.
	var data := raw_data.duplicate(true)
	if not data.has("schema_version") or int(data.get("schema_version", 0)) < SCHEMA_VERSION:
		data["schema_version"] = SCHEMA_VERSION
		if not data.has("rowboat_state"):
			data["rowboat_state"] = {
				"id": TravelTypes.ROWBOAT_SINGLETON_ID,
				"location_id": "retiro_pier",
				"route_id": "",
				"condition": "seaworthy",
				"lantern_lit": false,
				"passengers": ["cleric", "wizard", "rogue"],
			}
		elif not (data["rowboat_state"] as Dictionary).has("passengers"):
			data["rowboat_state"]["passengers"] = ["cleric", "wizard", "rogue"]
		if not data.has("hot_springs_state"):
			data["hot_springs_state"] = {
				"id": TravelTypes.SHARED_HOT_SPRINGS_ID,
				"drakes_status": "hidden",
				"drakes_alive": 3,
				"fungi_harvested": false,
				"spores_found": 0,
				"bathed_today_actor_ids": [],
			}
		if not data.has("pecio_state"):
			data["pecio_state"] = {
				"narrative_state": "undiscovered",
				"talisman_state": "in_chest",
				"harpy_state": "absent",
				"boat_moored": true,
				"party_level": 1,
				"entry_choice": "c1_shrouds",
				"dragon_bones_seen": false,
				"curse_broken_day": -1,
				"brastos_tomb_hook_unlocked": false,
			}
		if not data.has("active_travel"):
			data["active_travel"] = {}
		if not data.has("route_history"):
			data["route_history"] = []
		if not data.has("route_switches"):
			data["route_switches"] = []
		if not data.has("resolved_events"):
			data["resolved_events"] = {}
		if not data.has("harvested_resources"):
			data["harvested_resources"] = {}
		if not data.has("world_flags"):
			data["world_flags"] = {}
		if not data.has("camp_visits"):
			data["camp_visits"] = []
		if not data.has("travel_resume_point"):
			data["travel_resume_point"] = {}
	return data

func apply_dict(raw_data: Dictionary) -> void:
	reset_defaults()
	var data := migrate_legacy_payload(raw_data)
	if typeof(data.get("active_travel")) == TYPE_DICTIONARY:
		active_travel = (data["active_travel"] as Dictionary).duplicate(true)
	if typeof(data.get("rowboat_state")) == TYPE_DICTIONARY:
		rowboat_state.merge(data["rowboat_state"], true)
	if typeof(data.get("hot_springs_state")) == TYPE_DICTIONARY:
		hot_springs_state.merge(data["hot_springs_state"], true)
	if typeof(data.get("pecio_state")) == TYPE_DICTIONARY:
		pecio_state.merge(data["pecio_state"], true)
	if typeof(data.get("route_history")) == TYPE_ARRAY:
		for item in data["route_history"]:
			if typeof(item) == TYPE_DICTIONARY:
				route_history.append((item as Dictionary).duplicate(true))
	if typeof(data.get("route_switches")) == TYPE_ARRAY:
		for item in data["route_switches"]:
			if typeof(item) == TYPE_DICTIONARY:
				route_switches.append((item as Dictionary).duplicate(true))
	if typeof(data.get("resolved_events")) == TYPE_DICTIONARY:
		resolved_events = (data["resolved_events"] as Dictionary).duplicate(true)
	if typeof(data.get("harvested_resources")) == TYPE_DICTIONARY:
		harvested_resources = (data["harvested_resources"] as Dictionary).duplicate(true)
	if typeof(data.get("world_flags")) == TYPE_DICTIONARY:
		world_flags = (data["world_flags"] as Dictionary).duplicate(true)
	if typeof(data.get("camp_visits")) == TYPE_ARRAY:
		for item in data["camp_visits"]:
			if typeof(item) == TYPE_DICTIONARY:
				camp_visits.append((item as Dictionary).duplicate(true))
	if typeof(data.get("travel_resume_point")) == TYPE_DICTIONARY:
		travel_resume_point = (data["travel_resume_point"] as Dictionary).duplicate(true)
	if typeof(data.get("discovered_waypoints")) == TYPE_ARRAY:
		discovered_waypoints.clear()
		for wp in data["discovered_waypoints"]:
			discover_waypoint(String(wp))
		if discovered_waypoints.is_empty():
			discovered_waypoints.append("retiro_pier")
	if data.has("expedition_split_policy"):
		var pol := String(data.get("expedition_split_policy", "require_regroup"))
		expedition_split_policy = pol if pol in ["require_regroup", "dm_allow_split"] else "require_regroup"
	if typeof(data.get("fast_travel_history")) == TYPE_ARRAY:
		for fh in data["fast_travel_history"]:
			if typeof(fh) == TYPE_DICTIONARY:
				fast_travel_history.append((fh as Dictionary).duplicate(true))

func save_atomic(path: String = DEFAULT_USER_SAVE_PATH) -> Error:
	var abs_dir := ProjectSettings.globalize_path(path).get_base_dir()
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.flush()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_target := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_target):
		DirAccess.remove_absolute(abs_target)
	return DirAccess.rename_absolute(abs_tmp, abs_target)

func load_atomic(path: String = DEFAULT_USER_SAVE_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	apply_dict(parsed)
	return OK
