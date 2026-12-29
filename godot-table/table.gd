extends CanvasLayer

const Lan = preload("res://table/lan.gd")
const Qr = preload("res://table/qr_code.gd")
const Director = preload("res://table/audio_director.gd")
const DmBridge = preload("res://table/dm_bridge.gd")
const MobileBridge = preload("res://table/mobile_bridge.gd")
const MAPS = {
	"retiro": ["Retiro del Dragón", "res://scenes/main.tscn"],
	"pleamar": ["Cuevas de Pleamar", "res://scenes/pleamar_coves.tscn"],
	"camp-a1": ["Campamento · Celdas A1", "res://campamentos/scenes/camp_a1_rooms.tscn"],
	"camp-bosque": ["Bosque camino a Pleamar", "res://campamentos/scenes/camp_forest_pleamar.tscn"],
	"camp-playa": ["Campamento · Playa", "res://campamentos/scenes/camp_wreck_beach.tscn"],
	"camp-acantilado": ["Campamento · Acantilados", "res://campamentos/scenes/camp_cliffs_observatory.tscn"],
	"camp-refugio": ["Campamento · Refugio costero", "res://campamentos/scenes/camp_coastal_refuge.tscn"],
	"pecio": ["Pecio Rosa de los Vientos", "res://pecio/scenes/main.tscn"],
	"travel": ["Viaje 2D · Isla Tempestades", "res://travel/scenes/travel_stage.tscn"],
}
const TRAVEL_MENU_ROUTES := [
	{"id": "P1", "dir": "outbound", "label": "Viaje 2D · P1 Retiro → Pleamar (Acantilados)"},
	{"id": "P1", "dir": "return",   "label": "Viaje 2D · P1 Pleamar → Retiro (Acantilados)"},
	{"id": "P2", "dir": "outbound", "label": "Viaje 2D · P2 Retiro → Pleamar (Calas y marea)"},
	{"id": "P2", "dir": "return",   "label": "Viaje 2D · P2 Pleamar → Retiro (Calas y marea)"},
	{"id": "P3", "dir": "outbound", "label": "Viaje 2D · P3 Retiro → Pleamar (Bote)"},
	{"id": "P3", "dir": "return",   "label": "Viaje 2D · P3 Pleamar → Retiro (Bote)"},
	{"id": "R1", "dir": "outbound", "label": "Viaje 2D · R1 Retiro → Rosa de los Vientos (Bote)"},
	{"id": "R1", "dir": "return",   "label": "Viaje 2D · R1 Rosa de los Vientos → Retiro (Bote)"},
]
const ACTORS = {"mia": "Mía", "mike": "Mike", "maria": "Trinity"}

@onready var loader = get_node("/root/SkillLoading")
var lan: Node
var mobile = MobileBridge.new()
var ui: Node
var active_map: Node
var scene_id := ""
var last_arrival_spawn_id := ""
var _travel_arrival_map := ""
var party := {}
var scene_states := {}
var clock := 43200
var clock_running := true
var selected_actor := "mia"
var epoch := 0
var rolls: Array[Dictionary] = []
var remote_audio_version: int = 0
var projector_camera_shared := true
var menu: PanelContainer
var picker: OptionButton
var message: Label
var roll_label: Label
var seat_label: Label
var approve: Button
var projector: Window
var projector_camera: Camera3D
var projector_camera_2d: Camera2D
var projector_status: Label
var movement := {}
var bound_inventory_actor := ""
var qr_texture: Texture2D
var dm_qr_texture: Texture2D
var audio_director = Director.new()
var dm_bridge = DmBridge.new(self)
var _audio_weather := ""
var connection_version := 0
var bypass_travel_2d := false
var pending_travel_cfg: Dictionary = {}
var travel_world_state: Dictionary = {
	"schema_version": 3,
	"rowboat_state": {"id": "retiro_rowboat_01", "location_id": "retiro_pier", "route_id": "", "condition": "seaworthy", "lantern_lit": false},
	"hot_springs_state": {"id": "loc_hot_springs", "drakes_status": "hidden", "drakes_alive": 3, "fungi_harvested": false, "spores_found": 0, "bathed_today_actor_ids": []},
	"pecio_state": {"narrative_state": "undiscovered", "talisman_state": "in_chest", "harpy_state": "absent", "boat_moored": true, "party_level": 1, "entry_choice": "c1_shrouds"},
	"active_travel": {},
	"route_history": [],
	"resolved_events": {},
	"travel_resume_point": {},
	"discovered_waypoints": ["retiro_pier"],
	"expedition_split_policy": "require_regroup",
	"fast_travel_history": [],
}
var _pre_travel_rowboat_backup: Dictionary = {}
var env_weather := "clear"
var active_role := "dm"
var review
var active_projector_ready := false
var _last_travel_snapshot: Dictionary = {}
var _seat_sync_accum := 0.0
var _last_lan_version := -1
var _last_cam_xform := Transform3D()
var _last_cam_size := -1.0

var start_screen: Control
var diorama: Node2D
var lab: CanvasLayer
var previous_map_mode := Node.PROCESS_MODE_INHERIT
var restore_projection := false

func add_lab_button(parent: Node) -> void:
	var b := Button.new()
	b.name = "CombatLab"
	b.text = "Laboratorio de combate · Greybox"
	preload("res://scripts/vtt_ui_theme.gd").style_button(b,"secondary",8,14,8)
	b.add_theme_font_size_override("font_size",18)
	b.pressed.connect(open_lab)
	parent.add_child(b)

func open_lab() -> void:
	if is_instance_valid(lab) or is_instance_valid(diorama) or loader.map_pending: return
	if is_instance_valid(active_map):
		if active_role!="dm" or scene_id=="travel": return
		if is_instance_valid(ui) and is_instance_valid(ui.combat_controller) and ui.combat_controller.rules.active:
			ui.notify_mesa("Termina el combate actual antes de abrir el laboratorio.")
			return
		previous_map_mode = active_map.process_mode
		active_map.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(start_screen): start_screen.hide()
	restore_projection = is_instance_valid(projector) and projector.visible
	if restore_projection: projector.hide()
	menu.hide()
	epoch += 1
	lab = preload("res://table/combat_lab.gd").new()
	add_child(lab)
	lab.setup(self)

func close_lab() -> void:
	if not is_instance_valid(lab): return
	epoch += 1
	lab.queue_free()
	lab = null
	if is_instance_valid(active_map): active_map.process_mode = previous_map_mode
	elif is_instance_valid(start_screen): start_screen.show()
	if restore_projection and is_instance_valid(projector): projector.show()


func open_diorama() -> void:
	if not is_instance_valid(start_screen) or not start_screen.visible or is_instance_valid(diorama): return
	var packed := load("res://travel/scenes/p1_diorama.tscn") as PackedScene
	if not packed:
		start_screen.retry()
		return
	diorama = packed.instantiate()
	diorama.exit_requested.connect(close_diorama)
	start_screen.hide()
	get_tree().root.add_child(diorama)
	diorama.notify("Diorama P1 · Prueba local · Esc para volver al inicio")

func close_diorama() -> void:
	if not is_instance_valid(diorama): return
	diorama.queue_free()
	diorama = null
	start_screen.show()
	start_screen.destination.grab_focus()


func _ready() -> void:
	layer = 190
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.gui_embed_subwindows = false
	loader.role = "dm"
	loader.session.leave("desktop")
	loader.map_leaving.connect(_capture_map)
	loader.map_entered.connect(_entered_map)
	loader.map_load_failed.connect(_load_failed)
	lan = Lan.new()
	add_child(lan)
	lan.configure(self)
	review = preload("res://table/review.gd").new()
	add_child(review)
	add_child(audio_director)
	_refresh_qrs()
	loader.map_entered.connect(_sync_audio_scene)
	_build_menu()
	if not "--table-test" in OS.get_cmdline_user_args():
		show_start_screen()
		if OS.get_environment("DUNGEONS_COMBAT_LAB")=="1": open_lab.call_deferred()

func show_start_screen() -> void:
	sync_active_role("player")
	start_screen = preload("res://table/start_screen.gd").new()
	add_child(start_screen)
	start_screen.setup(self)

func sync_active_role(new_role: String, proj_ready: bool = false) -> void:
	var norm := new_role.strip_edges().to_lower()
	if norm in ["dm", "master", "director"]:
		active_role = "dm"
	elif norm in ["projector", "proyector", "mesa"]:
		active_role = "projector"
	else:
		active_role = "player"
	active_projector_ready = active_projector_ready or proj_ready or (active_role == "projector")
	if is_instance_valid(review): review.role_changed()
	if is_instance_valid(loader):
		loader.role = active_role
	var mt := get_node_or_null("/root/MapTransition")
	if mt:
		mt.set("pending_role", active_role)

func _on_map_role_changed(new_role: String) -> void:
	var proj := active_projector_ready
	if scene_id == "travel" and is_instance_valid(active_map) and "projector_ready" in active_map:
		proj = proj or bool(active_map.get("projector_ready"))
	elif is_instance_valid(ui) and "projector_ready" in ui:
		proj = proj or bool(ui.projector_ready)
	sync_active_role(new_role, proj)

func _capture_current_role() -> void:
	if scene_id == "travel" and is_instance_valid(active_map) and "current_role" in active_map:
		sync_active_role(String(active_map.get("current_role")), bool(active_map.get("projector_ready")))
	elif is_instance_valid(ui) and "current_role" in ui:
		sync_active_role(String(ui.current_role), bool(ui.projector_ready))
	elif is_instance_valid(loader):
		loader.role = active_role

func switch_map(id: String) -> bool:
	if is_instance_valid(lab): return false
	var aliases := {
		"retiro_main": "retiro",
		"pleamar_coves": "pleamar",
		"pecio_main": "pecio",
		"camp-a1-rooms": "camp-a1",
		"camp-forest-pleamar": "camp-bosque",
		"camp-wreck-beach": "camp-playa",
		"camp-cliffs-observatory": "camp-acantilado",
		"camp-coastal-refuge": "camp-refugio",
	}
	id = aliases.get(id, id)
	if not MAPS.has(id) or (id == scene_id and id != "travel") or loader.map_pending or loader.panel.visible:
		return false
	if is_instance_valid(ui) and is_instance_valid(ui.combat_controller):
		if not ui.combat_controller.rules.order.is_empty() or not ui.combat_controller.rules.pending.is_empty():
			message.text = "Termina el combate o la resolución antes de viajar."
			return false
	_capture_current_role()
	loader.load_map(MAPS[id][1], MAPS[id][0], "table")
	return true

func get_rowboat_location() -> String:
	return String(travel_world_state.get("rowboat_state", {}).get("location_id", "retiro_pier"))

func has_travel_resume_point() -> bool:
	return not (travel_world_state.get("travel_resume_point", {}) as Dictionary).is_empty()

func consume_pending_travel_config() -> Dictionary:
	var config := pending_travel_cfg
	pending_travel_cfg = {}
	return config

func start_travel_route(route_id: String, direction: String = "outbound", options: Dictionary = {}) -> bool:
	var clean_dir := "return" if direction.to_lower() in ["return", "back", "vuelta"] else "outbound"
	var override_boat := bool(options.get("dm_override", false))
	if route_id in ["P3", "R1"] and not override_boat:
		var required_port := "retiro_pier"
		if clean_dir == "return":
			required_port = "pleamar_b1" if route_id == "P3" else "pecio_south"
		var cur_loc := get_rowboat_location()
		if cur_loc != required_port and cur_loc != "in_transit":
			var msg_txt := "El bote único (retiro_rowboat_01) está en '%s', no en '%s'." % [cur_loc, required_port]
			message.text = msg_txt
			if is_instance_valid(ui) and ui.has_method("show_toast"):
				ui.show_toast(msg_txt)
			return false
	if is_instance_valid(ui):
		clock = ui.clock_seconds
		clock_running = ui.clock_running
		if ui.has_method("get_env_weather"):
			env_weather = String(ui.call("get_env_weather"))
		if "world_state" in ui and ui.world_state:
			travel_world_state["pecio_state"].merge(ui.world_state.to_dict(), true)
	var actor_list: Array = []
	if is_instance_valid(ui) and "actors" in ui:
		actor_list = ui.actors.duplicate(true)
	_capture_current_role()
	var seat_map: Dictionary = {}
	if is_instance_valid(lan) and "seats" in lan:
		for tok in lan.seats.keys():
			var s_actor := String(lan.seats[tok].get("actor", ""))
			if not s_actor.is_empty():
				seat_map[s_actor] = String(tok)
	_pre_travel_rowboat_backup = (travel_world_state.get("rowboat_state", {}) as Dictionary).duplicate(true)
	pending_travel_cfg = {
		"route_id": route_id,
		"direction": clean_dir,
		"role": active_role,
		"projector_ready": active_projector_ready,
		"clock_seconds": int(options.get("clock_seconds", clock)),
		"weather": String(options.get("weather", env_weather)),
		"actors": actor_list,
		"seat_assignments": seat_map,
		"enable_prep": bool(options.get("enable_prep", false)),
		"expedition_manual": bool(options.get("expedition_manual", route_id == "R1")),
		"world_state": travel_world_state.duplicate(true),
		"resume_km": float(options.get("resume_km", -1.0)),
		"options": options.duplicate(true),
	}
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("setup_session") and not loader.map_pending and not loader.panel.visible:
		active_map.call("setup_session", consume_pending_travel_config())
		_sync_projector_mode()
		return true
	var switched := switch_map("travel")
	if not switched and not _pre_travel_rowboat_backup.is_empty():
		travel_world_state["rowboat_state"] = _pre_travel_rowboat_backup.duplicate(true)
	return switched

func resume_travel_from_camp() -> bool:
	var res: Dictionary = travel_world_state.get("travel_resume_point", {})
	if res.is_empty():
		return false
	if is_instance_valid(ui):
		clock = ui.clock_seconds
		clock_running = ui.clock_running
		if ui.has_method("get_env_weather"):
			env_weather = String(ui.call("get_env_weather"))
	var res_route := String(res.get("route_id", "P1"))
	if res_route in ["P3", "R1"] and travel_world_state.has("rowboat_state"):
		travel_world_state["rowboat_state"]["location_id"] = "in_transit"
		travel_world_state["rowboat_state"]["route_id"] = res_route
	var actor_list: Array = []
	if is_instance_valid(ui) and "actors" in ui:
		actor_list = ui.actors.duplicate(true)
	_capture_current_role()
	pending_travel_cfg = {
		"route_id": res_route,
		"direction": String(res.get("direction", "outbound")),
		"role": active_role,
		"projector_ready": active_projector_ready,
		"clock_seconds": int(clock),
		"weather": env_weather,
		"actors": actor_list,
		"expedition_manual": bool(res.get("expedition_manual", res_route == "R1")),
		"world_state": travel_world_state.duplicate(true),
		"resume_km": float(res.get("outbound_km", -1.0)),
		"resume_snapshot": res.duplicate(true),
	}
	travel_world_state["travel_resume_point"] = {}
	return switch_map("travel")

func fast_travel_to_waypoint(waypoint_id: String, dm_authorized: bool = true, force_undiscovered: bool = false) -> Dictionary:
	if not dm_authorized:
		return {"ok": false, "error": "El viaje rápido opcional requiere autorización del DM."}
	var wp := waypoint_id.strip_edges()
	const WAYPOINTS := {
		"retiro_pier": {"map_id": "retiro", "spawn_id": "from_retreat_boat", "boat_loc": "retiro_pier", "minutes": 40},
		"camp_playa": {"map_id": "camp-playa", "spawn_id": "", "boat_loc": "camp_playa", "minutes": 35},
		"pecio_south": {"map_id": "pecio", "spawn_id": "from_travel_c1", "boat_loc": "pecio_south", "minutes": 60},
	}
	if not WAYPOINTS.has(wp):
		return {"ok": false, "error": "Waypoint desconocido: %s" % wp}
	var discovered: Array = travel_world_state.get("discovered_waypoints", ["retiro_pier"])
	if not force_undiscovered and not discovered.has(wp):
		return {"ok": false, "error": "Waypoint '%s' todavía no descubierto." % wp}
	if not discovered.has(wp):
		discovered.append(wp)
		travel_world_state["discovered_waypoints"] = discovered
	var cfg: Dictionary = WAYPOINTS[wp]
	clock += int(cfg["minutes"]) * 60
	if travel_world_state.has("rowboat_state"):
		travel_world_state["rowboat_state"]["location_id"] = String(cfg["boat_loc"])
		travel_world_state["rowboat_state"]["route_id"] = ""
	var hist: Array = travel_world_state.get("fast_travel_history", [])
	hist.append({"waypoint": wp, "clock_seconds": clock})
	travel_world_state["fast_travel_history"] = hist
	var target_map := String(cfg["map_id"])
	var spawn_id := String(cfg["spawn_id"])
	last_arrival_spawn_id = spawn_id
	_travel_arrival_map = target_map
	var mt := get_node_or_null("/root/MapTransition")
	if mt:
		mt.set("pending_spawn_id", spawn_id)
	var ok := switch_map(target_map)
	if not ok:
		_travel_arrival_map = ""
	return {"ok": ok, "waypoint": wp, "map_id": target_map, "spawn_id": spawn_id, "boat_location": String(cfg["boat_loc"])}

func _on_travel_state_changed(snapshot: Dictionary) -> void:
	_last_travel_snapshot = snapshot.duplicate(true)
	if snapshot.has("clock") and snapshot["clock"].has("clock_seconds"):
		clock = int(snapshot["clock"]["clock_seconds"])
	if snapshot.has("weather") and snapshot["weather"].has("weather_str"):
		env_weather = String(snapshot["weather"]["weather_str"])
	if snapshot.has("world_state") and typeof(snapshot["world_state"]) == TYPE_DICTIONARY:
		travel_world_state = (snapshot["world_state"] as Dictionary).duplicate(true)

func _on_travel_camp_detour(camp_map_id: String, resume_snapshot: Dictionary) -> void:
	travel_world_state["travel_resume_point"] = resume_snapshot.duplicate(true)
	switch_map(camp_map_id)

func complete_travel_arrival(target_info: Dictionary, snapshot: Dictionary = {}) -> void:
	_on_travel_state_changed(snapshot)
	var target_map := String(target_info.get("map_id", "retiro"))
	var spawn_id := String(target_info.get("spawn_id", ""))
	if target_map == "pecio":
		var entry_choice := String(travel_world_state.get("pecio_state", {}).get("entry_choice", "c1_shrouds"))
		spawn_id = "from_travel_c9" if entry_choice == "c9_hull_breach" else "from_travel_c1"
	last_arrival_spawn_id = spawn_id
	_travel_arrival_map = target_map
	var mt := get_node_or_null("/root/MapTransition")
	if mt:
		mt.set("pending_spawn_id", spawn_id)
		var tide_tbl := String(snapshot.get("tide", {}).get("table_state", "low"))
		if mt.has_method("set_tide_state"):
			mt.call("set_tide_state", tide_tbl)
	if not switch_map(target_map):
		_travel_arrival_map = ""

func get_travel_lan_snapshot() -> Dictionary:
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("export_snapshot"):
		_last_travel_snapshot = active_map.call("export_snapshot")
	return _last_travel_snapshot.duplicate(true)

func apply_travel_dm_command(cmd: Dictionary) -> Dictionary:
	if scene_id != "travel" or not is_instance_valid(active_map):
		return {"ok": false, "reason": "not_in_travel"}
	if active_map.has_method("apply_dm_command"):
		return active_map.call("apply_dm_command", cmd)
	return {"ok": false, "reason": "no_dm_handler"}

func apply_travel_player_action(actor_id: String, payload: Dictionary, seat_id: String = "") -> Dictionary:
	if scene_id != "travel" or not is_instance_valid(active_map):
		return {"ok": false, "error": "No hay un viaje 2D activo"}
	if active_map.has_method("apply_player_travel_action"):
		return active_map.call("apply_player_travel_action", actor_id, payload, seat_id)
	var kind := str(payload.get("kind", "resolve_event"))
	var choice_id := str(payload.get("choice", payload.get("action_id", "")))
	if choice_id.is_empty():
		return {"ok": false, "error": "Acción vacía"}
	if kind == "tide_choice":
		if choice_id == "dm_override":
			return {"ok": false, "error": "La excepción de marea es exclusiva del DM"}
		if active_map.has_method("execute_tide_tactical_choice"):
			return active_map.call("execute_tide_tactical_choice", choice_id, actor_id, false)
	elif kind == "resolve_event":
		var enc = active_map.get("encounter_ctrl")
		if enc and enc.has_method("resolve_action"):
			return enc.call("resolve_action", active_map, choice_id, -1, actor_id)
	return {"ok": false, "error": "Acción no permitida para jugadores"}

func on_travel_seat_disconnected(actor_id: String) -> void:
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("on_player_disconnected"):
		active_map.call("on_player_disconnected", actor_id)

func on_travel_seat_connected(actor_id: String, seat_token: String) -> void:
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("on_player_reconnected"):
		active_map.call("on_player_reconnected", actor_id, seat_token)

func _on_travel_combat_pause(enc_cfg: Dictionary, resume_snap: Dictionary) -> void:
	travel_world_state["pending_combat_handoff"] = enc_cfg.duplicate(true)
	travel_world_state["travel_resume_point"] = resume_snap.duplicate(true)
	if is_instance_valid(message):
		message.text = "Combate suspendido en viaje (%s, km %.2f) — resuélvelo en el Panel DM o sistema táctico." % [
			str(enc_cfg.get("title", "Encuentro")),
			float(enc_cfg.get("outbound_km", 0.0)),
		]

func _capture_map(map: Node) -> void:
	_capture_current_role()
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("export_snapshot"):
		_on_travel_state_changed(active_map.call("export_snapshot"))
		ui = null
		active_map = null
		if is_instance_valid(projector_status):
			projector_status.show()
		return
	if not is_instance_valid(ui):
		return
	movement.clear()
	for item in rolls:
		if item.kind == "interact" and item.status == "pending": item.status = "expired"
	_refresh_rolls()
	clock = ui.clock_seconds
	clock_running = ui.clock_running
	env_weather = ui.get_env_weather()
	selected_actor = ui.selected_actor_id
	var positions := {}
	for actor in ui.actors:
		var id: String = actor.id
		var token: Node3D = ui.tokens_by_node.get(actor.node_name)
		var rules_actor: Dictionary = ui.combat_controller.rules.actors.get(id, actor)
		var items: Dictionary = ui.inventory_bridge.items_for_actor(id)
		party[id] = {"hp": rules_actor.hp, "hp_max": rules_actor.hp_max, "items": items.duplicate(true)}
		if token:
			token.input_override = Vector2.ZERO
			positions[id] = token.global_transform
	var doors := {}
	for node in map.find_children("*", "Node3D", true, false):
		if node.has_method("toggle_door") and "is_open" in node:
			doors[str(map.get_path_to(node))] = [node.is_open, node.get("has_bar_removed")]
	scene_states[map.scene_file_path] = {"positions": positions, "doors": doors}
	var library = ui.map_interaction.get_node_or_null("NpcLibrary")
	if library: scene_states[map.scene_file_path]["added_npcs"] = library.snapshot()
	if map.has_method("export_camp_state"):
		var camp: Dictionary = map.export_camp_state()
		for field in ["clock_seconds", "actors_hp", "active_party_idx"]: camp.erase(field)
		scene_states[map.scene_file_path]["camp"] = camp
	if "world_state" in ui and ui.world_state:
		scene_states[map.scene_file_path]["pecio"] = ui.world_state.to_dict()
	ui = null
	active_map = null
	if is_instance_valid(projector_status):
		projector_status.show()

func _entered_map(scene_path: String) -> void:
	if is_instance_valid(start_screen):
		start_screen.queue_free()
		start_screen = null
	active_map = loader.loaded_map
	scene_id = scene_path
	for id in MAPS:
		if MAPS[id][1] == scene_path:
			scene_id = id
			picker.select(MAPS.keys().find(id))
			break
	var use_travel_spawn := scene_id == _travel_arrival_map
	_travel_arrival_map = ""
	if scene_id == "travel" or (is_instance_valid(active_map) and active_map.has_method("setup_session")):
		ui = null
		scene_id = "travel"
		picker.select(MAPS.keys().find("travel"))
		epoch += 1
		lan.map_ready()
		if active_map.has_signal("state_changed") and not active_map.state_changed.is_connected(_on_travel_state_changed):
			active_map.state_changed.connect(_on_travel_state_changed)
		if active_map.has_signal("role_changed") and not active_map.role_changed.is_connected(_on_map_role_changed):
			active_map.role_changed.connect(_on_map_role_changed)
		if active_map.has_signal("camp_detour_requested") and not active_map.camp_detour_requested.is_connected(_on_travel_camp_detour):
			active_map.camp_detour_requested.connect(_on_travel_camp_detour)
		if active_map.has_signal("combat_pause_requested") and not active_map.combat_pause_requested.is_connected(_on_travel_combat_pause):
			active_map.combat_pause_requested.connect(_on_travel_combat_pause)
		if active_map.has_signal("travel_completed") and not active_map.travel_completed.is_connected(complete_travel_arrival):
			active_map.travel_completed.connect(complete_travel_arrival)
		if active_map.has_method("configure_initial_role"):
			active_map.call("configure_initial_role", active_role, active_projector_ready)
		_sync_projector_mode()
		if is_instance_valid(projector_status): projector_status.hide()
		return
	ui = active_map.find_child("VttRoleUi", true, false)
	if ui == null:
		message.text = "El destino no tiene mesa."
		return
	if ui.has_signal("role_changed") and not ui.role_changed.is_connected(_on_map_role_changed):
		ui.role_changed.connect(_on_map_role_changed)
	if ui.current_role != active_role or ui.projector_ready != active_projector_ready:
		ui.configure_initial(active_role, active_projector_ready, true)
	epoch += 1
	lan.map_ready()
	_sync_projector_mode()
	ui.clock_seconds = clock
	ui.clock_running = clock_running
	if "world_state" in ui and ui.world_state and travel_world_state.has("pecio_state"):
		ui.world_state.apply_dict(travel_world_state["pecio_state"])
	ui.set_meta("stormwreck_personal_inventory", true)
	bound_inventory_actor = ""
	var state: Dictionary = scene_states.get(scene_path, {})
	if active_map.has_method("restore_camp_state") and state.has("camp"):
		active_map.restore_camp_state(state.camp)
	# The active climate takes precedence over an earlier camp visit.
	var local_weather := env_weather
	if local_weather == "mist":
		local_weather = "fog"
	elif local_weather in ["breeze", "overcast"]:
		local_weather = "clear"
	elif local_weather == "snow" and not scene_id.begins_with("camp-"):
		local_weather = "rain"
	ui.set_env_weather(local_weather)
	for actor in ui.actors:
		var id: String = actor.id
		var token: Node3D = ui.tokens_by_node.get(actor.node_name)
		if party.has(id):
			var data: Dictionary = party[id]
			actor.hp = data.hp
			actor.hp_max = data.hp_max
			var combat_actor: Dictionary = ui.combat_controller.rules.actors.get(id, {})
			if not combat_actor.is_empty():
				combat_actor.hp = data.hp
				combat_actor.hp_max = data.hp_max
			var store: Dictionary = ui.inventory_bridge.items_for_actor(id)
			store.clear()
			store.merge(data.items.duplicate(true))
		if is_instance_valid(token) and token.has_meta(&"arrival_spawn_id"):
			token.remove_meta(&"arrival_spawn_id")
		elif not use_travel_spawn and is_instance_valid(token) and state.get("positions", {}).has(id):
			token.global_transform = state.positions[id]
			token.velocity = Vector3.ZERO
	for node_path in state.get("doors", {}):
		var door = active_map.get_node_or_null(NodePath(node_path))
		if not is_instance_valid(door):
			continue
		var saved: Array = state.doors[node_path]
		if door.has_method("set_open"):
			door.set_open(saved[0], false)
		elif door.has_method("update_door_state"):
			door.is_open = saved[0]
			if saved[1] != null: door.has_bar_removed = saved[1]
			door.update_door_state(true)
	ui.select_player_character(selected_actor)
	var library = preload("res://table/npc_library.gd").new()
	ui.map_interaction.add_child(library)
	library.setup(ui, state.get("added_npcs", []))
	var projection_overlay = preload("res://table/map_targeting.gd").new()
	active_map.add_child(projection_overlay)
	projection_overlay.setup(ui)
	_bind_inventory()
	ui.refresh_all()
	if is_instance_valid(projector_status): projector_status.hide()

func _load_failed(_path: String) -> void:
	if is_instance_valid(start_screen): start_screen.retry()
	_travel_arrival_map = ""
	if not _pre_travel_rowboat_backup.is_empty() and get_rowboat_location() == "in_transit":
		travel_world_state["rowboat_state"] = _pre_travel_rowboat_backup.duplicate(true)
	var transition := get_node_or_null("/root/MapTransition")
	if transition and "is_transitioning" in transition: transition.is_transitioning = false
	active_map = loader.loaded_map
	if is_instance_valid(active_map):
		ui = active_map.find_child("VttRoleUi", true, false)
	message.text = "No se pudo cargar el mapa. Elige un destino para reintentar."
	if is_instance_valid(projector_status): projector_status.visible = not is_instance_valid(ui)

func _build_menu() -> void:
	menu = PanelContainer.new()
	menu.position = Vector2(18, 52)
	menu.custom_minimum_size.x = 390
	menu.visible = false
	add_child(menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	menu.add_child(box)
	var title := Label.new()
	title.text = "Mesa Stormwreck · F6 minimiza"
	box.add_child(title)
	picker = OptionButton.new()
	for map_key in MAPS.keys():
		picker.add_item(MAPS[map_key][0])
		picker.set_item_metadata(picker.item_count - 1, {"kind": "map", "id": map_key})
	for tr in TRAVEL_MENU_ROUTES:
		picker.add_item(String(tr["label"]))
		picker.set_item_metadata(picker.item_count - 1, {"kind": "travel", "route_id": tr["id"], "direction": tr["dir"]})
	box.add_child(picker)
	var travel := Button.new()
	travel.text = "Viajar al mapa seleccionado"
	travel.pressed.connect(func():
		var meta: Variant = picker.get_item_metadata(picker.selected)
		if typeof(meta) == TYPE_DICTIONARY and String(meta.get("kind", "")) == "travel":
			start_travel_route(String(meta.get("route_id", "P1")), String(meta.get("direction", "outbound")), {"dm_override": true, "source": "table_menu"})
		else:
			var map_id: String = str(meta.get("id", "retiro")) if typeof(meta) == TYPE_DICTIONARY else str(MAPS.keys()[picker.selected])
			switch_map(map_id)
	)
	box.add_child(travel)
	var projection := Button.new()
	projection.text = "Abrir ventana de proyector"
	projection.pressed.connect(_open_projector)
	box.add_child(projection)
	add_lab_button(box)
	message = Label.new()
	message.text = lan.instructions()
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(message)
	if lan.available:
		var copy := Button.new()
		copy.text = "Copiar enlace móvil"
		copy.pressed.connect(func(): DisplayServer.clipboard_set(lan.url()))
		box.add_child(copy)
		if qr_texture:
			var qr := TextureRect.new()
			qr.texture = qr_texture
			qr.custom_minimum_size = Vector2(138, 138)
			qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			box.add_child(qr)
		seat_label = Label.new()
		box.add_child(seat_label)
		var seats := HBoxContainer.new()
		box.add_child(seats)
		for actor in ACTORS:
			var release := Button.new()
			release.text = "Liberar " + ACTORS[actor]
			release.pressed.connect(lan.release_actor.bind(actor))
			seats.add_child(release)
	roll_label = Label.new()
	roll_label.text = "Sin tiradas solicitadas."
	box.add_child(roll_label)
	var resolve := HBoxContainer.new()
	box.add_child(resolve)
	for action in ["Registrar", "Descartar"]:
		var button := Button.new()
		button.text = action
		button.pressed.connect(_resolve_roll.bind(action == "Registrar"))
		resolve.add_child(button)
		if action == "Registrar": approve = button
	_refresh_rolls()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(lab): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		if is_instance_valid(ui) and ui.current_role == "dm":
			if ui.dm_hud and ui.dm_hud.has_method("toggle_connection_drawer"):
				ui.dm_hud.toggle_connection_drawer()
			else:
				menu.visible = not menu.visible
			get_viewport().set_input_as_handled()
		elif scene_id == "travel" and active_role == "dm" and is_instance_valid(menu):
			menu.visible = not menu.visible
			get_viewport().set_input_as_handled()

func is_projector_window_open() -> bool:
	return is_instance_valid(projector)

func open_projector_window() -> void:
	_open_projector()

func close_projector_window() -> void:
	if is_instance_valid(projector):
		projector.queue_free()
		projector = null
		projector_camera = null
		projector_camera_2d = null
		projector_status = null
	var main_vp := get_viewport()
	if main_vp:
		main_vp.scaling_3d_scale = 0.85
	connection_version += 1

func toggle_projector_window() -> bool:
	if is_projector_window_open():
		close_projector_window()
		return false
	open_projector_window()
	return true

func set_projector_camera_shared(enabled: bool) -> void:
	projector_camera_shared = enabled
	if is_instance_valid(ui) and is_instance_valid(ui.camera) and "share_camera" in ui.camera:
		ui.camera.share_camera = enabled

func release_seat(actor_id: String) -> void:
	lan.release_actor(actor_id)
	connection_version += 1

func resolve_pending_roll(accept: bool) -> void:
	_resolve_roll(accept)

func get_connection_version() -> int:
	return connection_version + int(lan.version)

func get_pending_roll() -> Dictionary:
	for item in rolls:
		if item.status == "pending":
			return item
	return {}

func get_connection_state() -> Dictionary:
	return {
		"available": bool(lan.available),
		"url": lan.url(),
		"address": str(lan.address),
		"baked_address": str(lan.baked_address),
		"ip_mismatch": false,
		"port": int(lan.port),
		"qr_texture": qr_texture,
		"actors": ACTORS,
		"occupied_ids": Array(lan.occupied_ids()),
		"occupants": Array(lan.occupied_labels()),
		"pending_roll": get_pending_roll(),
		"projector_open": is_projector_window_open(),
		"version": get_connection_version(),
	}

func get_dm_connection() -> Dictionary:
	if active_role != "dm" or not lan.available: return {}
	return {"url": _dm_url(), "qr": dm_qr_texture}

func _dm_url() -> String:
	return lan.url() + "/dm-mobile#key=" + lan.dm_token

func _refresh_qrs() -> void:
	if not lan.available: return
	qr_texture = Qr.to_texture(lan.url() + "/", 5, 4)
	dm_qr_texture = Qr.to_texture(_dm_url(), 5, 4)

func regenerate_dm_token() -> void:
	if active_role != "dm": return
	lan.dm_token = Crypto.new().generate_random_bytes(24).hex_encode()
	_refresh_qrs()
	connection_version += 1

func _sync_audio_scene(_path: String) -> void:
	_audio_weather = ui.get_env_weather() if is_instance_valid(ui) else env_weather
	audio_director.sync_scene(scene_id, _audio_weather)

func _open_projector() -> void:
	if is_instance_valid(projector):
		projector.show()
		projector.grab_focus()
		return
	projector = Window.new()
	projector.title = "Stormwreck · Proyector"
	projector.size = Vector2i(1280, 720)
	projector.min_size = Vector2i(480, 270)
	projector.msaa_3d = Viewport.MSAA_DISABLED
	projector.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	projector.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	projector.scaling_3d_scale = 0.72
	projector.use_occlusion_culling = true
	projector.world_3d = get_viewport().find_world_3d()
	projector.world_2d = get_viewport().find_world_2d()
	projector.canvas_cull_mask = 1
	add_child(projector)
	if get_viewport():
		get_viewport().scaling_3d_scale = 0.75
	projector_camera = Camera3D.new()
	projector.add_child(projector_camera)
	projector_camera_2d = Camera2D.new()
	projector.add_child(projector_camera_2d)
	_sync_projector_mode()
	_last_cam_size = -1.0
	projector_status = Label.new()
	projector_status.text = "Preparando escenario…"
	projector.add_child(projector_status)
	projector_status.position = Vector2(20, 20)
	projector_status.visible = not is_instance_valid(ui) and scene_id != "travel"
	var projector_review = preload("res://table/review.gd").new()
	projector_review.name = "ProjectorReview"
	projector.add_child(projector_review)
	projector.close_requested.connect(close_projector_window)
	projector.tree_exited.connect(func():
		var main_vp := get_viewport()
		if main_vp: main_vp.scaling_3d_scale = 0.85
		connection_version += 1
	)
	projector.window_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
			projector.mode = Window.MODE_WINDOWED if projector.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN)
	connection_version += 1

func _sync_projector_mode() -> void:
	_last_cam_size = -1.0
	if not is_instance_valid(projector):
		return
	projector.world_2d = get_viewport().find_world_2d()
	if scene_id == "travel":
		if is_instance_valid(projector_camera_2d):
			projector_camera_2d.enabled = true
			projector_camera_2d.make_current()
	else:
		if is_instance_valid(projector_camera_2d):
			projector_camera_2d.enabled = false
		if is_instance_valid(projector_camera):
			projector_camera.make_current()

func _process(delta: float) -> void:
	if is_instance_valid(lab): return
	var weather: String = ui.get_env_weather() if is_instance_valid(ui) else env_weather
	if weather != _audio_weather:
		_audio_weather = weather
		audio_director.sync_weather(weather)
	_seat_sync_accum += delta
	if _seat_sync_accum >= 0.45:
		_seat_sync_accum = 0.0
		if is_instance_valid(seat_label) and _last_lan_version != lan.version:
			_last_lan_version = lan.version
			var occupants: PackedStringArray = lan.occupied_labels()
			seat_label.text = "En la mesa: " + (" · ".join(occupants) if not occupants.is_empty() else "sin móviles")
	if scene_id == "travel":
		if active_role != "dm" and is_instance_valid(menu) and menu.visible:
			menu.hide()
		if is_instance_valid(projector) and is_instance_valid(projector_camera_2d):
			var cam2d: Camera2D = get_viewport().get_camera_2d()
			if cam2d:
				projector_camera_2d.global_position = cam2d.global_position
				projector_camera_2d.zoom = cam2d.zoom
				projector_camera_2d.offset = cam2d.offset
				projector_camera_2d.rotation = cam2d.rotation
		return
	if not is_instance_valid(ui):
		return
	mobile.tick_pov(self)
	if ui.current_role != "dm" and menu.visible:
		menu.hide()
	_bind_inventory()
	if is_instance_valid(projector_camera) and (projector_camera_shared or _last_cam_size < 0.0):
		var target: Camera3D = get_viewport().get_camera_3d()
		if target and (target.global_transform != _last_cam_xform or not is_equal_approx(target.size, _last_cam_size)):
			_last_cam_xform = target.global_transform
			_last_cam_size = target.size
			projector_camera.global_transform = target.global_transform
			projector_camera.projection = target.projection
			projector_camera.size = target.size
			projector_camera.fov = target.fov
			projector_camera.near = target.near
			projector_camera.far = target.far
			projector_camera.h_offset = target.h_offset
			projector_camera.v_offset = target.v_offset

func _bind_inventory() -> void:
	if not is_instance_valid(ui.inv_mgr) or bound_inventory_actor == ui.selected_actor_id:
		return
	bound_inventory_actor = ui.selected_actor_id
	var stock: Dictionary = ui.inventory_bridge.items_for_actor(bound_inventory_actor)
	if stock.has("antorcha") and not stock.has("torch"):
		stock["torch"] = stock["antorcha"]
		stock.erase("antorcha")
	if not stock.has("torch"):
		stock["torch"] = {"name": "Antorcha", "count": 0, "equipped": false, "desc": ""}
	ui.inv_mgr.items = stock

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(ui):
		return
	for actor in ui.actors:
		if not movement.has(actor.id): continue
		var intent: Dictionary = movement[actor.id]
		var token = ui.tokens_by_node.get(actor.node_name)
		var rules = ui.combat_controller.rules
		var can_move: bool = rules.order.is_empty() and rules.pending.is_empty()
		if is_instance_valid(token):
			token.input_override = intent.vector if can_move and intent.until > Time.get_ticks_msec() else Vector2.ZERO
		if intent.until <= Time.get_ticks_msec(): movement.erase(actor.id)

func input_move(id: String, vector: Vector2, seat_token: String = "") -> void:
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("set_actor_manual_input"):
		active_map.call("set_actor_manual_input", id, vector.limit_length(), false, seat_token if not seat_token.is_empty() else id)
		return
	movement[id] = {"vector": vector.limit_length(), "until": Time.get_ticks_msec() + 350}

func mobile_interact(id: String) -> bool:
	if scene_id == "travel" and is_instance_valid(active_map) and active_map.has_method("interact_near"):
		active_map.call("interact_near", id, "")
		return true
	if not is_instance_valid(ui): return false
	# The native interaction UI owns target selection. Queue the existing action
	# for the DM to resolve from that hero's context.
	rolls.append({"id": str(rolls.size()), "actor": id, "kind": "interact", "status": "pending"})
	_refresh_rolls()
	return true

func add_roll(id: String, sides: int, value: int) -> void:
	rolls.append({"id": str(rolls.size()), "actor": id, "kind": "roll", "sides": sides, "value": value, "status": "pending"})
	_refresh_rolls()

func _refresh_rolls() -> void:
	connection_version += 1
	for item in rolls:
		if item.status != "pending": continue
		roll_label.text = "%s · Interactuar cerca" % ACTORS[item.actor] if item.kind == "interact" else "%s · d%d = %d" % [ACTORS[item.actor], item.sides, item.value]
		approve.text = "Aprobar" if item.kind == "interact" else "Registrar"
		approve.disabled = false
		return
	roll_label.text = "Sin solicitudes pendientes."
	approve.text = "Registrar"
	approve.disabled = true

func _resolve_roll(accept: bool) -> void:
	for item in rolls:
		if item.status != "pending": continue
		if accept and item.kind == "interact":
			if not is_instance_valid(ui): return
			ui.select_player_character(item.actor)
			_bind_inventory()
			item.status = "accepted" if _interact_with_native_target() else "out_of_range"
		else:
			item.status = "accepted" if accept else "rejected"
		_refresh_rolls()
		return

func _interact_with_native_target() -> bool:
	if active_map.has_method("trigger_nearest_interaction"):
		active_map._update_nearest_interaction()
		if active_map.nearest_point.is_empty(): return false
		active_map.trigger_nearest_interaction()
		return true
	if ui.has_method("_find_best_nearby_interactable"):
		if ui._find_best_nearby_interactable().kind not in ["stand", "node"]: return false
		ui.trigger_nearby_interaction()
		return true
	var actor: Node3D = ui.get_active_token_node()
	if not is_instance_valid(actor): return false
	if actor.get("in_boat") == true:
		ui.trigger_nearby_interaction()
		return true
	var nearest: Node3D
	var action: StringName
	var distance := INF
	for node in active_map.find_children("*", "Node3D", true, false):
		for method in [&"interact_or_toggle", &"toggle_door", &"collect", &"interact"]:
			if not node.has_method(method): continue
			for child in node.get_children():
				if not child is Area3D or not child.monitoring or not child.overlaps_body(actor): continue
				var proximity: float = node.global_position.distance_squared_to(actor.global_position)
				if proximity < distance:
					distance = proximity
					nearest = node
					action = method
			break
	if not is_instance_valid(nearest): return false
	nearest.call(action)
	return true
