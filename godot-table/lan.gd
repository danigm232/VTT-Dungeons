extends "res://loading/loading_http.gd"

const TacticalMobile = preload("res://table/tactical_mobile.gd")
var lab_frame := PackedByteArray()
var frame_time := -1000
var frame_epoch := -1
var frame_revision := -1

func _lab_image() -> PackedByteArray:
	var now := Time.get_ticks_msec()
	if frame_epoch!=table.epoch or frame_revision!=table.lab.e.revision or now-frame_time>=220:
		var texture: Texture2D = table.lab.stage.get_texture()
		if not texture or DisplayServer.get_name()=="headless": return PackedByteArray()
		var frame := texture.get_image()
		if not frame or frame.is_empty(): return PackedByteArray()
		if frame.get_width()>840:
			frame.resize(840,roundi(840.0*frame.get_height()/frame.get_width()))
		lab_frame = frame.save_jpg_to_buffer(.77)
		frame_time = now
		frame_epoch = table.epoch
		frame_revision = table.lab.e.revision
	return lab_frame

const LEASE_MS := 120000
const DICE := [4, 6, 8, 10, 12, 20, 100]
const ALLOWED_TRAVEL_DM_ACTIONS := [
	"toggle_pause", "set_speed", "advance_minutes", "wait_minutes", "reverse",
	"switch_route", "summarize_segment", "skip_to_next_event", "set_pace",
	"set_active_actor", "tide_choice", "toggle_torch", "short_rest", "long_rest",
	"camp_detour", "rotate_vanguard", "complete_arrival", "set_dice_mode",
	"push_physical_die", "set_hour", "set_weather", "set_tide", "trigger_event",
	"resolve_event", "resolve_combat", "trigger_cinematic", "set_rowboat_location",
	"set_pecio_state", "set_pecio_entry", "toggle_reduced_effects",
	"set_reduced_effects", "trigger_lightning", "trigger_micro_event",
	"save_state", "load_state", "dm_move_formation_slot", "dm_confirm_preparation",
	"dm_reopen_preparation", "dm_resolve_formation_conflict", "dm_add_participant",
	"dm_set_participant_present", "dm_set_max_separation", "dm_set_allow_wide_split",
	"dm_regroup_all", "dm_set_camera_focus", "dm_set_wind", "dm_set_auto_march_all",
	"dm_set_boat_seat", "dm_toggle_projector_hud", "clear_encounter", "dm_stop_all",
	"dm_set_split_policy", "dm_fast_travel",
]
var table: Node
var seats := {}
var dm_token := ""
var review_version := "local"
var address := "127.0.0.1"
var baked_address := "127.0.0.1"
var ip_mismatch := false
var version := 0

func configure(owner: Node) -> void:
	table = owner
	if dm_token.is_empty():
		dm_token = Crypto.new().generate_random_bytes(24).hex_encode()
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://table/network.json"))
	var selected_port := 47930
	if config is Dictionary:
		review_version = str(config.get("commit","local"))
		address = str(config.get("address", address))
		selected_port = int(config.get("port", selected_port))
	baked_address = address
	var args := OS.get_cmdline_user_args()
	if "--table-local-only" in args:
		return
	if not "--table-test" in args:
		var live := _pick_live_address(baked_address)
		if not live.is_empty():
			address = live
	ip_mismatch = (baked_address != address)
	if "--table-test" in args and not "--table-test-lan" in args:
		return
	if "--table-test" in args:
		for arg in args:
			if arg.begins_with("--table-test-port="):
				selected_port = int(arg.trim_prefix("--table-test-port="))
	if start(null, selected_port, "127.0.0.1") != OK:
		push_warning("No se puede abrir el mando móvil en el puerto %d." % selected_port)

func _local_ipv4s() -> PackedStringArray:
	var out := PackedStringArray()
	for raw in IP.get_local_addresses():
		var ip := str(raw).strip_edges()
		if "." not in ip or ":" in ip: continue
		if ip.begins_with("127.") or ip.begins_with("169.254.") or ip == "0.0.0.0": continue
		if not ip in out: out.append(ip)
	return out

func _pick_live_address(preferred: String) -> String:
	var candidates := _local_ipv4s()
	if candidates.is_empty(): return ""
	if preferred in candidates: return preferred
	for ip in candidates:
		if ip.begins_with("192.168."): return ip
	for ip in candidates:
		if ip.begins_with("10."): return ip
	return candidates[0]

func bump_version() -> void:
	version += 1

func url() -> String:
	return "http://%s:%d" % [address, port]

func instructions() -> String:
	if available: return "Móvil: %s  ·  Acceso libre en LAN" % url()
	return "Mando móvil no disponible."

func _route_request(socket: StreamPeerTCP, method: String, path: String, body: String, headers: Dictionary) -> void:
	if path.begins_with("/api/dm/review/"):
		table.review.remote.serve(socket,method,path,body,str(headers.get("authorization","")))
		return
	if is_instance_valid(table.lab) and path in ["/api/dm/command","/api/travel/dm"]:
		_reply(socket,409,{"error":"Laboratorio en curso"})
		return
	if path in ["/api/dm/state", "/api/dm/command"]:
		var auth := str(headers.get("authorization", ""))
		if auth.is_empty() or auth != "Bearer " + dm_token or dm_token.is_empty():
			_reply(socket, 401 if auth.is_empty() else 403, {"ok": false, "error": "Autorización de DM requerida"})
			return
		if method == "GET" and path == "/api/dm/state":
			_reply(socket, 200, table.dm_bridge.snapshot())
		elif method == "POST" and path == "/api/dm/command":
			var data: Variant = JSON.parse_string(body)
			if not data is Dictionary:
				_reply(socket, 400, {"ok": false, "error": "Orden inválida"})
				return
			var result: Dictionary = table.dm_bridge.execute(data)
			_reply(socket, 200 if result.get("ok", false) else 409, result)
		else:
			_reply(socket, 405, {"ok": false})
		return
	super._route_request(socket, method, path, body, headers)

func _parse_query(qs: String) -> Dictionary:
	var out := {}
	for pair in qs.split("&", false):
		var kv := pair.split("=", false, 1)
		if kv.size() == 2:
			out[kv[0].uri_decode()] = kv[1].uri_decode()
	return out

func _route(socket: StreamPeerTCP, method: String, path: String, body: String) -> void:
	var q_idx := path.find("?")
	var clean_path := path.substr(0, q_idx) if q_idx >= 0 else path
	var query := _parse_query(path.substr(q_idx + 1)) if q_idx >= 0 else {}
	if clean_path.is_empty(): clean_path = "/"
	if method == "GET" and clean_path in ["/dm-mobile", "/dm", "/dm-manifest.json"]:
		var manifest := clean_path == "/dm-manifest.json"
		_reply(socket, 200, FileAccess.get_file_as_string("res://table/dm_manifest.json" if manifest else "res://table/dm_mobile.html"),
			"application/manifest+json; charset=utf-8" if manifest else "text/html; charset=utf-8")
		return
	if method == "GET" and clean_path == "/":
		_reply(socket, 200, FileAccess.get_file_as_string("res://table/mobile.html"), "text/html; charset=utf-8")
		return
	if method == "GET" and clean_path == "/manifest.json":
		_reply(socket, 200, FileAccess.get_file_as_string("res://table/manifest.json"), "application/manifest+json; charset=utf-8", "public, max-age=3600")
		return
	if method == "GET" and clean_path == "/health":
		_reply(socket, 200, {"ok": available, "address": address, "baked_address": baked_address, "ip_mismatch": ip_mismatch, "port": port, "url": url(), "live_addresses": Array(_local_ipv4s())})
		return
	if method == "GET" and clean_path.begins_with("/assets/portrait/") and clean_path.ends_with(".png"):
		var aid := clean_path.trim_prefix("/assets/portrait/").trim_suffix(".png")
		var png: PackedByteArray = table.mobile.portrait_png(aid)
		if png.is_empty():
			_reply(socket, 404, {"error": "Retrato no encontrado"})
		else:
			_reply(socket, 200, png, "image/png", "public, max-age=3600")
		return
	if method == "GET" and clean_path.begins_with("/assets/icon/") and clean_path.ends_with(".svg"):
		var ikey := clean_path.trim_prefix("/assets/icon/").trim_suffix(".svg")
		var svg: PackedByteArray = table.mobile.icon_svg(ikey)
		if svg.is_empty():
			_reply(socket, 404, {"error": "Icono no encontrado"})
		else:
			_reply(socket, 200, svg, "image/svg+xml; charset=utf-8", "public, max-age=3600")
		return
	if method == "GET" and clean_path == "/view":
		var qtok := str(query.get("token", ""))
		if not seats.has(qtok):
			_reply(socket, 401, {"error": "Sesión caducada"})
			return
		var seat: Dictionary = seats[qtok]
		seat.seen = Time.get_ticks_msec()
		var z := float(query.get("z", "15.0"))
		var jpg: PackedByteArray = _lab_image() if is_instance_valid(table.lab) else table.mobile.request_pov(table, str(seat.actor), z)
		if jpg.is_empty():
			_reply(socket, 202, "", "text/plain")
		else:
			_reply(socket, 200, jpg, "image/jpeg", "no-store")
		return
	if method == "GET" and clean_path == "/api/travel/state":
		var snap: Dictionary = table.get_travel_lan_snapshot() if table.has_method("get_travel_lan_snapshot") else {}
		var safe := _sanitize_travel_snapshot(snap)
		_reply(socket, 200, {"ok": not safe.is_empty(), "travel": safe}, "application/json; charset=utf-8", "no-store")
		return
	if method == "POST" and clean_path == "/api/travel/dm":
		var dm_payload: Variant = JSON.parse_string(body)
		if not dm_payload is Dictionary:
			_reply(socket, 400, {"ok": false, "error": "JSON inválido"})
			return
		var supplied_dm := str(dm_payload.get("dm_token", dm_payload.get("token", "")))
		if dm_token.is_empty() or supplied_dm != dm_token:
			_reply(socket, 403, {"ok": false, "error": "Autorización de DM requerida"})
			return
		var act := str(dm_payload.get("action", "")).strip_edges()
		if act.is_empty() or act not in ALLOWED_TRAVEL_DM_ACTIONS:
			_reply(socket, 400, {"ok": false, "error": "Acción de viaje DM no permitida o malformada"})
			return
		var res: Dictionary = table.apply_travel_dm_command(dm_payload) if table.has_method("apply_travel_dm_command") else {"ok": false}
		_reply(socket, 200 if bool(res.get("ok", false)) else 409, res)
		return
	if method != "POST" or clean_path != "/control":
		_reply(socket, 404, {"error": "Ruta desconocida"})
		return
	var payload: Variant = JSON.parse_string(body)
	if not payload is Dictionary:
		_reply(socket, 400, {"error": "Solicitud no válida"})
		return
	_expire_seats()
	var event := str(payload.get("event", ""))
	var token := str(payload.get("token", ""))
	if event == "join":
		var id := str(payload.get("actor", ""))
		if not table.ACTORS.has(id):
			_reply(socket, 400, {"error": "Elige tu personaje"})
			return
		if _occupied(id):
			_reply(socket, 409, {"error": "Ese personaje ya está ocupado"})
			return
		token = Crypto.new().generate_random_bytes(24).hex_encode()
		seats[token] = {"actor": id, "seen": Time.get_ticks_msec(), "last": 0, "command_ids": []}
		if table.has_method("on_travel_seat_connected"):
			table.on_travel_seat_connected(id, token)
		bump_version()
	if not seats.has(token):
		_reply(socket, 401, {"error": "Vuelve a elegir tu personaje"})
		return
	var seat: Dictionary = seats[token]
	if payload.has("actor") and str(payload.actor) != seat.actor:
		_reply(socket, 403, {"error": "Ese personaje pertenece a otro jugador"})
		return
	seat.seen = Time.get_ticks_msec()
	if event == "leave":
		table.input_move(seat.actor, Vector2.ZERO)
		if table.has_method("on_travel_seat_disconnected"):
			table.on_travel_seat_disconnected(seat.actor)
		seats.erase(token)
		bump_version()
		_reply(socket, 200, {"left": true})
		return
	if is_instance_valid(table.lab) and event not in ["join","state"]:
		if event!="tactical" or int(payload.get("epoch",-1))!=table.epoch:
			_reply(socket,409,{"error":"Ha cambiado el encuentro","state":_state(seat.actor)})
			return
		var cid := str(payload.get("command_id",""))
		if cid.is_empty() or cid.length()>80:
			_reply(socket,400,{"error":"Falta identificador"})
			return
		if cid not in seat.command_ids:
			var issue := TacticalMobile.execute(table.lab,seat.actor,payload)
			if not issue.is_empty():
				_reply(socket,409,{"error":issue,"state":_state(seat.actor)})
				return
			seat.command_ids.append(cid)
			if seat.command_ids.size()>32: seat.command_ids.pop_front()
		_reply(socket,200,{"token":token,"state":_state(seat.actor)})
		return
	var player_actions := [
		"move", "interact", "roll", "stance", "jump_to", "torch", "dive", "hp_delta",
		"inv_action", "dialogue_npc", "dialogue_party", "dialogue_choice",
		"dialogue_say", "dialogue_close", "combat_end_turn", "wheel_action", "travel_action"
	]
	if event in player_actions:
		var travel_events := ["move", "interact", "roll", "travel_action"]
		var ready_for_event: bool = (table.scene_id == "travel" and is_instance_valid(table.active_map)) if (table.scene_id == "travel" and event in travel_events) else is_instance_valid(table.ui)
		if not ready_for_event or int(payload.get("epoch", -1)) != table.epoch:
			_reply(socket, 409, {"error": "El mapa está cambiando", "state": _state(seat.actor)})
			return
		var result := _command(event, seat, payload, token)
		if not result.is_empty():
			_reply(socket, 400, {"error": result})
			return
		if event in ["move", "travel_action"]:
			_reply(socket, 200, {"token": token, "ok": true, "epoch": table.epoch, "ready": true, "state": _state(seat.actor)})
			return
	elif event not in ["join", "state"]:
		_reply(socket, 400, {"error": "Acción desconocida"})
		return
	_reply(socket, 200, {"token": token, "state": _state(seat.actor)})

func _command(event: String, seat: Dictionary, payload: Dictionary, seat_token: String = "") -> String:
	if event == "move":
		var seq := int(payload.get("seq", 0))
		if seq > seat.last:
			seat.last = seq
			var x: Variant = payload.get("x", 0)
			var y: Variant = payload.get("y", 0)
			if not (x is float or x is int) or not (y is float or y is int):
				return "Dirección no válida"
			table.input_move(seat.actor, Vector2(clampf(x, -1.0, 1.0), clampf(y, -1.0, 1.0)), seat_token)
		return ""
	var command_id := str(payload.get("command_id", ""))
	if command_id.is_empty() or command_id.length() > 80:
		return "Solicitud sin identificador"
	if command_id in seat.command_ids:
		return ""
	for item in table.rolls:
		if item.actor == seat.actor and item.status == "pending":
			return "Ya tienes una solicitud pendiente"
	if event == "interact":
		if not table.mobile_interact(seat.actor): return "El escenario está cambiando"
	elif event == "roll":
		var sides: Variant = payload.get("sides", 0)
		var value: Variant = payload.get("value", 0)
		if not (sides is float or sides is int) or not (value is float or value is int):
			return "Resultado no válido"
		if int(sides) not in DICE or sides != int(sides) or value < 1 or value > sides or value != int(value):
			return "Resultado fuera del dado seleccionado"
		table.add_roll(seat.actor, int(sides), int(value))
	elif event == "travel_action":
		if not table.has_method("apply_travel_player_action"):
			return "Acción de viaje no disponible"
		var res: Dictionary = table.apply_travel_player_action(seat.actor, payload, seat_token)
		if not bool(res.get("ok", false)):
			return str(res.get("error", "Acción de viaje rechazada"))
	else:
		var err: String = table.mobile.execute_command(table, seat.actor, event, payload)
		if not err.is_empty():
			return err
	seat.command_ids.append(command_id)
	if seat.command_ids.size() > 32:
		seat.command_ids.pop_front()
	return ""

func _occupied(id: String) -> bool:
	for seat in seats.values():
		if seat.actor == id: return true
	return false

func release_actor(id: String) -> void:
	var changed := false
	for token in seats.keys():
		if seats[token].actor == id:
			table.input_move(id, Vector2.ZERO)
			seats.erase(token)
			changed = true
	if changed: bump_version()

func occupied_ids() -> PackedStringArray:
	_expire_seats()
	var ids := PackedStringArray()
	for seat in seats.values():
		ids.append(str(seat.actor))
	return ids

func occupied_labels() -> PackedStringArray:
	_expire_seats()
	var labels := PackedStringArray()
	for seat in seats.values():
		labels.append(table.ACTORS[seat.actor])
	return labels

func _expire_seats() -> void:
	if table.loader.map_pending or table.loader.panel.visible:
		return
	var changed := false
	for token in seats.keys():
		if Time.get_ticks_msec() - seats[token].seen > LEASE_MS:
			table.input_move(seats[token].actor, Vector2.ZERO)
			if table.has_method("on_travel_seat_disconnected"):
				table.on_travel_seat_disconnected(seats[token].actor)
			seats.erase(token)
			changed = true
	if changed: bump_version()

func map_ready() -> void:
	for seat in seats.values():
		seat.seen = Time.get_ticks_msec()

func _sanitize_travel_snapshot(snap: Dictionary) -> Dictionary:
	if snap.is_empty():
		return {}
	var safe := snap.duplicate(true)
	safe.erase("encounter_data")
	if safe.has("active_event") and typeof(safe["active_event"]) == TYPE_DICTIONARY:
		var ev: Dictionary = safe["active_event"]
		ev.erase("dm_notes")
		ev.erase("ambush_stealth_total")
		ev.erase("party_surprised")
		ev.erase("surprised_actor_ids")
		ev.erase("party_best_pp")
		if ev.has("actions") and typeof(ev["actions"]) == TYPE_ARRAY:
			for a in ev["actions"]:
				if typeof(a) == TYPE_DICTIONARY:
					(a as Dictionary).erase("dc")
	if safe.has("encounter") and typeof(safe["encounter"]) == TYPE_DICTIONARY:
		var enc: Dictionary = safe["encounter"]
		enc.erase("pending_combat")
	return safe

func _state(id: String) -> Dictionary:
	if is_instance_valid(table.lab):
		return {"ready":true,"epoch":table.epoch,"lab":TacticalMobile.state(table.lab,id)}
	var recent: Array = []
	for item in table.rolls:
		if item.actor == id: recent.append(item)
	return table.mobile.actor_full_state(table, id, recent.slice(maxi(0, recent.size() - 8)))
