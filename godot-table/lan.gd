extends "res://loading/loading_http.gd"

const LEASE_MS := 120000
const DICE := [4, 6, 8, 10, 12, 20, 100]
var table: Node
var seats := {}
var address := "127.0.0.1"

func configure(owner: Node) -> void:
	table = owner
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://table/network.json"))
	var selected_port := 47930
	if config is Dictionary:
		address = str(config.get("address", address))
		selected_port = int(config.get("port", selected_port))
	var args := OS.get_cmdline_user_args()
	if "--table-test" in args and not "--table-test-lan" in args:
		return
	if "--table-test" in args:
		for arg in args:
			if arg.begins_with("--table-test-port="):
				selected_port = int(arg.trim_prefix("--table-test-port="))
	if start(null, selected_port) != OK:
		push_warning("No se puede abrir el mando móvil en el puerto %d." % selected_port)

func url() -> String:
	return "http://%s:%d" % [address, port]

func instructions() -> String:
	if available: return "Móvil: %s  ·  Acceso libre en LAN" % url()
	return "Mando móvil no disponible."

func _route(socket: StreamPeerTCP, method: String, path: String, body: String) -> void:
	if method == "GET" and path == "/":
		_reply(socket, 200, FileAccess.get_file_as_string("res://table/mobile.html"), "text/html; charset=utf-8")
		return
	if method != "POST" or path != "/control":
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
		seats.erase(token)
		_reply(socket, 200, {"left": true})
		return
	if event in ["move", "interact", "roll"]:
		if not is_instance_valid(table.ui) or int(payload.get("epoch", -1)) != table.epoch:
			_reply(socket, 409, {"error": "El mapa está cambiando", "state": _state(seat.actor)})
			return
		var result := _command(event, seat, payload)
		if not result.is_empty():
			_reply(socket, 400, {"error": result})
			return
	elif event not in ["join", "state"]:
		_reply(socket, 400, {"error": "Acción desconocida"})
		return
	_reply(socket, 200, {"token": token, "state": _state(seat.actor)})

func _command(event: String, seat: Dictionary, payload: Dictionary) -> String:
	if event == "move":
		var seq := int(payload.get("seq", 0))
		if seq > seat.last:
			seat.last = seq
			var x: Variant = payload.get("x", 0)
			var y: Variant = payload.get("y", 0)
			if not (x is float or x is int) or not (y is float or y is int):
				return "Dirección no válida"
			table.input_move(seat.actor, Vector2(clampf(x, -1.0, 1.0), clampf(y, -1.0, 1.0)))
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
	else:
		var sides: Variant = payload.get("sides", 0)
		var value: Variant = payload.get("value", 0)
		if not (sides is float or sides is int) or not (value is float or value is int):
			return "Resultado no válido"
		if int(sides) not in DICE or sides != int(sides) or value < 1 or value > sides or value != int(value):
			return "Resultado fuera del dado seleccionado"
		table.add_roll(seat.actor, int(sides), int(value))
	seat.command_ids.append(command_id)
	if seat.command_ids.size() > 32:
		seat.command_ids.pop_front()
	return ""

func _occupied(id: String) -> bool:
	for seat in seats.values():
		if seat.actor == id: return true
	return false

func release_actor(id: String) -> void:
	for token in seats.keys():
		if seats[token].actor == id:
			table.input_move(id, Vector2.ZERO)
			seats.erase(token)

func occupied_labels() -> PackedStringArray:
	_expire_seats()
	var labels := PackedStringArray()
	for seat in seats.values():
		labels.append(table.ACTORS[seat.actor])
	return labels

func _expire_seats() -> void:
	if table.loader.map_pending or table.loader.panel.visible:
		return
	for token in seats.keys():
		if Time.get_ticks_msec() - seats[token].seen > LEASE_MS:
			table.input_move(seats[token].actor, Vector2.ZERO)
			seats.erase(token)

func map_ready() -> void:
	for seat in seats.values():
		seat.seen = Time.get_ticks_msec()

func _state(id: String) -> Dictionary:
	var name: String = table.MAPS.get(table.scene_id, ["Stormwreck"])[0]
	var recent: Array = []
	for item in table.rolls:
		if item.actor == id: recent.append(item)
	return {"actor": id, "label": table.ACTORS[id], "map": name, "epoch": table.epoch,
		"ready": is_instance_valid(table.ui), "rolls": recent.slice(maxi(0, recent.size() - 8))}
