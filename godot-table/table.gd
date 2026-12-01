extends CanvasLayer

const Lan = preload("res://table/lan.gd")
const MobileBridge = preload("res://table/mobile_bridge.gd")
const MAPS = {
	"retiro": ["Retiro del Dragón", "res://scenes/main.tscn"],
	"camp-a1": ["Campamento · Celdas A1", "res://campamentos/scenes/camp_a1_rooms.tscn"],
	"camp-bosque": ["Bosque camino a Pleamar", "res://campamentos/scenes/camp_forest_pleamar.tscn"],
	"camp-playa": ["Campamento · Playa", "res://campamentos/scenes/camp_wreck_beach.tscn"],
	"camp-acantilado": ["Campamento · Acantilados", "res://campamentos/scenes/camp_cliffs_observatory.tscn"],
	"camp-refugio": ["Campamento · Refugio costero", "res://campamentos/scenes/camp_coastal_refuge.tscn"],
	"pecio": ["Pecio Rosa de los Vientos", "res://pecio/scenes/main.tscn"],
}
const ACTORS = {"mia": "Mía", "mike": "Mike", "maria": "Trinity"}

@onready var loader = get_node("/root/SkillLoading")
var lan: Node
var mobile = MobileBridge.new()
var ui: Node
var active_map: Node
var scene_id := ""
var party := {}
var scene_states := {}
var clock := 43200
var clock_running := true
var selected_actor := "mia"
var epoch := 0
var rolls: Array[Dictionary] = []
var menu: PanelContainer
var picker: OptionButton
var message: Label
var roll_label: Label
var seat_label: Label
var approve: Button
var projector: Window
var projector_camera: Camera3D
var projector_status: Label
var movement := {}
var bound_inventory_actor := ""
var qr_texture: Texture2D
var connection_version := 0
var _seat_sync_accum := 0.0
var _last_lan_version := -1
var _last_cam_xform := Transform3D()
var _last_cam_size := -1.0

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
	_build_menu()
	if not "--table-test" in OS.get_cmdline_user_args():
		switch_map.call_deferred("retiro")

func switch_map(id: String) -> bool:
	var aliases := {
		"retiro_main": "retiro",
		"pecio_main": "pecio",
		"camp-a1-rooms": "camp-a1",
		"camp-forest-pleamar": "camp-bosque",
		"camp-wreck-beach": "camp-playa",
		"camp-cliffs-observatory": "camp-acantilado",
		"camp-coastal-refuge": "camp-refugio",
	}
	id = aliases.get(id, id)
	if not MAPS.has(id) or id == scene_id or loader.map_pending or loader.panel.visible:
		return false
	if is_instance_valid(ui) and is_instance_valid(ui.combat_controller):
		if not ui.combat_controller.rules.order.is_empty() or not ui.combat_controller.rules.pending.is_empty():
			message.text = "Termina el combate o la resolución antes de viajar."
			return false
	loader.load_map(MAPS[id][1], MAPS[id][0], "table")
	return true

func _capture_map(map: Node) -> void:
	if not is_instance_valid(ui):
		return
	movement.clear()
	for item in rolls:
		if item.kind == "interact" and item.status == "pending": item.status = "expired"
	_refresh_rolls()
	clock = ui.clock_seconds
	clock_running = ui.clock_running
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
	active_map = loader.loaded_map
	ui = active_map.find_child("VttRoleUi", true, false)
	if ui == null:
		message.text = "El destino no tiene mesa."
		return
	scene_id = scene_path
	for id in MAPS:
		if MAPS[id][1] == scene_path:
			scene_id = id
			picker.select(MAPS.keys().find(id))
			break
	epoch += 1
	lan.map_ready()
	ui.clock_seconds = clock
	ui.clock_running = clock_running
	ui.set_meta("stormwreck_personal_inventory", true)
	bound_inventory_actor = ""
	var state: Dictionary = scene_states.get(scene_path, {})
	if active_map.has_method("restore_camp_state") and state.has("camp"):
		active_map.restore_camp_state(state.camp)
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
		if is_instance_valid(token) and state.get("positions", {}).has(id):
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
	_bind_inventory()
	ui.refresh_all()
	if is_instance_valid(projector_status): projector_status.hide()

func _load_failed(_path: String) -> void:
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
	for entry in MAPS.values(): picker.add_item(entry[0])
	box.add_child(picker)
	var travel := Button.new()
	travel.text = "Viajar al mapa seleccionado"
	travel.pressed.connect(func(): switch_map(MAPS.keys()[picker.selected]))
	box.add_child(travel)
	var projection := Button.new()
	projection.text = "Abrir ventana de proyector"
	projection.pressed.connect(_open_projector)
	box.add_child(projection)
	message = Label.new()
	message.text = lan.instructions()
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(message)
	var qr_abs := ProjectSettings.globalize_path("res://table/join-qr.png")
	if FileAccess.file_exists(qr_abs):
		var image := Image.load_from_file(qr_abs)
		if image and not image.is_empty():
			qr_texture = ImageTexture.create_from_image(image)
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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		if is_instance_valid(ui) and ui.current_role == "dm":
			if ui.dm_hud and ui.dm_hud.has_method("toggle_connection_drawer"):
				ui.dm_hud.toggle_connection_drawer()
			else:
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
		"ip_mismatch": bool(lan.ip_mismatch),
		"port": int(lan.port),
		"qr_texture": qr_texture,
		"actors": ACTORS,
		"occupied_ids": Array(lan.occupied_ids()),
		"occupants": Array(lan.occupied_labels()),
		"pending_roll": get_pending_roll(),
		"projector_open": is_projector_window_open(),
		"version": get_connection_version(),
	}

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
	add_child(projector)
	if get_viewport():
		get_viewport().scaling_3d_scale = 0.75
	projector_camera = Camera3D.new()
	projector.add_child(projector_camera)
	projector_camera.make_current()
	_last_cam_size = -1.0
	projector_status = Label.new()
	projector_status.text = "Preparando escenario…"
	projector.add_child(projector_status)
	projector_status.position = Vector2(20, 20)
	projector_status.visible = not is_instance_valid(ui)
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

func _process(delta: float) -> void:
	_seat_sync_accum += delta
	if _seat_sync_accum >= 0.45:
		_seat_sync_accum = 0.0
		if is_instance_valid(seat_label) and _last_lan_version != lan.version:
			_last_lan_version = lan.version
			var occupants: PackedStringArray = lan.occupied_labels()
			seat_label.text = "En la mesa: " + (" · ".join(occupants) if not occupants.is_empty() else "sin móviles")
	if not is_instance_valid(ui):
		return
	mobile.tick_pov(self)
	if ui.current_role != "dm" and menu.visible:
		menu.hide()
	_bind_inventory()
	if is_instance_valid(projector_camera):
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

func input_move(id: String, vector: Vector2) -> void:
	movement[id] = {"vector": vector.limit_length(), "until": Time.get_ticks_msec() + 350}

func mobile_interact(id: String) -> bool:
	if not is_instance_valid(ui): return false
	# The native interaction UI owns target selection. Queue the existing action
	# for the DM to resolve from that hero's context.
	rolls.append({"actor": id, "kind": "interact", "status": "pending"})
	_refresh_rolls()
	return true

func add_roll(id: String, sides: int, value: int) -> void:
	rolls.append({"actor": id, "kind": "roll", "sides": sides, "value": value, "status": "pending"})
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
