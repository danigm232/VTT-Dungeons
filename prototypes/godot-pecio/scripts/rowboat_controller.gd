class_name RowboatController
extends "res://scripts/buoyant_boat.gd"

# Bote de remos canónico (misma embarcación que El Retiro del Dragón)
# Abordaje contextual [T] para 1–4 jugadores, conducción WASD y 2 remos sincronizados en chumaceras.

const WreckStructure = preload("res://scripts/wreck_structure.gd")
const Model = preload("res://scripts/rowboat_model.gd")
const Motion = preload("res://scripts/rowboat_motion.gd")
const Prefs = preload("res://player/player_preferences.gd")

const MAX_SEATS := 4

@export var row_speed: float = 4.6
@export var sprint_row_speed: float = 6.6
@export var turn_rate: float = 4.2

var oar_port: Node3D
var oar_stbd: Node3D
var painter_rope: Node3D
var deck_collider: CollisionShape3D

var is_occupied: bool = false
var is_player_nearby: bool = false
var rider: Node3D = null
var riders: Array[Node3D] = []
var nearby_player: Node3D = null
var nearby_players: Array[Node3D] = []
var trigger_area: Area3D
var row_phase: float = 0.0
var ship_vessel: Node3D = null
var _was_prompt_active: bool = false
var _last_prompt_key: String = ""
var _seat_riders: Array[Node3D] = [null, null, null, null]
var _boarding: Dictionary = {}
var _row_strength := 0.0
var _oar_port_rest := Vector3.ZERO
var _oar_stbd_rest := Vector3.ZERO
var _mooring_position := Vector3.ZERO

func _ready() -> void:
	super._ready()
	_mooring_position = global_position
	set_meta("rowboat_id", Model.ID)
	if oar_port:
		_oar_port_rest = oar_port.rotation
	if oar_stbd:
		_oar_stbd_rest = oar_stbd.rotation
	_setup_boarding_trigger()

func _setup_boarding_trigger() -> void:
	trigger_area = Area3D.new()
	trigger_area.name = "BoatBoardingTrigger"
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 4.2
	cyl.height = 4.6
	col.shape = cyl
	col.position = Vector3(0.0, -0.2, 0.0)
	trigger_area.add_child(col)
	trigger_area.body_entered.connect(_on_body_entered)
	trigger_area.body_exited.connect(_on_body_exited)
	add_child(trigger_area)

func _on_body_entered(body: Node) -> void:
	if body and body.has_method("set_active") and not body.get("is_npc"):
		if not nearby_players.has(body):
			nearby_players.append(body)
		_sync_boarding_state(true)

func _on_body_exited(body: Node) -> void:
	nearby_players.erase(body)
	_sync_boarding_state(false)

func _find_active_nearby_player() -> Node3D:
	for candidate in nearby_players:
		if is_instance_valid(candidate) and candidate.get("is_active_player") and not candidate.get("is_defeated") and not candidate.get("is_transitioning"):
			return candidate
	return null

func _find_active_rider() -> Node3D:
	for r in riders:
		if is_instance_valid(r) and r.get("is_active_player"):
			return r
	return riders[0] if not riders.is_empty() and is_instance_valid(riders[0]) else null

func _desired_prompt_text() -> String:
	var active_rider := _find_active_rider()
	if active_rider and active_rider.get("is_active_player"):
		if _boarding.has(_seat_riders.find(active_rider)):
			return "Embarcando…"
		if _can_depart():
			return "[%s] Volver al Retiro · [%s] Bajar del bote" % [Prefs.key_label("alt_route"), Prefs.key_label("interact")]
		return "[T] Bajar del Bote (%d/%d) · WASD remar" % [riders.size(), MAX_SEATS]
	var candidate := _find_active_nearby_player()
	if candidate and riders.size() < MAX_SEATS:
		if riders.is_empty():
			return "[T] Subir al Bote de Remos (%d/%d plazas)" % [riders.size(), MAX_SEATS]
		return "[T] Subir al Bote (%d/%d a bordo)" % [riders.size(), MAX_SEATS]
	return ""

func _update_prompt() -> void:
	var inv := get_tree().root.find_child("InventoryManager", true, false)
	if not inv:
		return
	var msg := _desired_prompt_text()
	if msg != "":
		_last_prompt_key = msg
		inv.show_prompt(msg)

func _sync_boarding_state(force_prompt: bool = false) -> void:
	if trigger_area and is_inside_tree():
		for body in trigger_area.get_overlapping_bodies():
			if body and body.has_method("set_active") and not body.get("is_npc") and not nearby_players.has(body):
				nearby_players.append(body)
	for i in range(nearby_players.size() - 1, -1, -1):
		var c := nearby_players[i]
		if not is_instance_valid(c) or c.get("in_boat"):
			nearby_players.remove_at(i)
		elif trigger_area and is_inside_tree() and not trigger_area.overlaps_body(c):
			nearby_players.remove_at(i)

	var active_rider := _find_active_rider()
	var rider_is_active := active_rider != null and bool(active_rider.get("is_active_player"))
	nearby_player = _find_active_nearby_player()
	is_player_nearby = rider_is_active or (nearby_player != null and riders.size() < MAX_SEATS)

	var inv := get_tree().root.find_child("InventoryManager", true, false) if is_inside_tree() else null
	if not inv:
		_was_prompt_active = is_player_nearby
		return

	var msg := _desired_prompt_text()
	if is_player_nearby and msg != "":
		var defer_to_closer := (not rider_is_active) and _has_closer_nearby_interactable(nearby_player)
		if not defer_to_closer and (force_prompt or not _was_prompt_active or msg != _last_prompt_key or str(inv.prompt_text) == ""):
			_last_prompt_key = msg
			inv.show_prompt(msg)
	elif _was_prompt_active and not is_player_nearby:
		if str(inv.prompt_text) == _last_prompt_key:
			inv.hide_prompt()
		_last_prompt_key = ""
	_was_prompt_active = is_player_nearby

func _has_closer_nearby_interactable(tok: Node3D) -> bool:
	if not tok or not is_inside_tree():
		return false
	var my_dist := tok.global_position.distance_to(global_position)
	for node in get_tree().root.find_children("*", "Node3D", true, false):
		if node == self or not (node is Node3D):
			continue
		if node.get("is_player_nearby") == true and (node.has_method("execute_transition") or node.has_method("toggle_door") or node.has_method("collect")):
			if tok.global_position.distance_to((node as Node3D).global_position) + 0.15 < my_dist:
				return true
	return false

func interact() -> void:
	_toggle_boarding()

func _toggle_boarding() -> bool:
	var active_rider := _find_active_rider()
	if active_rider and active_rider.get("is_active_player"):
		if not _boarding.has(_seat_riders.find(active_rider)):
			disembark(active_rider)
		return true
	var candidate := _find_active_nearby_player()
	if candidate and riders.size() < MAX_SEATS:
		board(candidate)
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and not event.ctrl_pressed and not event.alt_pressed:
		var kev := event as InputEventKey
		if not kev.meta_pressed and not Prefs.is_capturing_key() and Prefs.matches_key("alt_route", kev.keycode) and _can_depart():
			request_return_to_retiro()
			get_viewport().set_input_as_handled()
			return
		if not kev.meta_pressed and not Prefs.is_capturing_key() and Prefs.matches_key("interact", kev.keycode):
			var active_rider := _find_active_rider()
			if active_rider and active_rider.get("is_active_player"):
				if not _boarding.has(_seat_riders.find(active_rider)):
					disembark(active_rider)
				get_viewport().set_input_as_handled()
				return
			var candidate := _find_active_nearby_player()
			if candidate and riders.size() < MAX_SEATS and not _has_closer_nearby_interactable(candidate):
				board(candidate)
				get_viewport().set_input_as_handled()

func _can_depart() -> bool:
	var table := get_node_or_null("/root/StormwreckTable")
	var pilot := _find_active_rider()
	return table != null and table.has_method("start_travel_route") and not bool(table.get("bypass_travel_2d")) and pilot != null and pilot.get("is_active_player") and _boarding.is_empty() and global_position.distance_to(_mooring_position) <= 6.5

func check_party_ready_for_departure() -> Dictionary:
	var table := get_node_or_null("/root/StormwreckTable")
	var split_pol := "require_regroup"
	if table != null and "travel_world_state" in table and table.travel_world_state is Dictionary:
		split_pol = String(table.travel_world_state.get("expedition_split_policy", "require_regroup"))
	var main := get_tree().current_scene
	var total_alive := 0
	var missing_names: Array[String] = []
	if main != null and "party" in main:
		for member in main.party:
			if is_instance_valid(member) and not bool(member.get("is_defeated")):
				total_alive += 1
				if not riders.has(member):
					missing_names.append(String(member.get("token_name")))
	var blocked := (split_pol != "dm_allow_split") and not missing_names.is_empty()
	return {
		"ok": not blocked,
		"aboard": riders.size(),
		"total": total_alive,
		"missing": missing_names,
		"policy": split_pol,
	}

func request_return_to_retiro(force_split: bool = false) -> Dictionary:
	var table := get_node_or_null("/root/StormwreckTable")
	if table == null or not table.has_method("start_travel_route"):
		return {"ok": false, "reason": "no_table"}
	var chk := check_party_ready_for_departure()
	if not bool(chk["ok"]) and not force_split:
		var msg := "Faltan compañeros por embarcar (%s). Reagrupaos en el bote o que el DM autorice la división." % ", ".join(chk["missing"])
		var inv := get_tree().root.find_child("InventoryManager", true, false)
		if inv and inv.has_method("show_notification"):
			inv.show_notification(msg)
		return {"ok": false, "split_blocked": true, "missing": chk["missing"], "message": msg}
	var started: bool = bool(table.call("start_travel_route", "R1", "return", {"expedition_manual": true}))
	return {"ok": started, "route_id": "R1", "direction": "return"}

func seat_party_immediately(crew: Array) -> void:
	for item in crew:
		if not (item is Node3D):
			continue
		var tok := item as Node3D
		if not is_instance_valid(tok) or tok.get("in_boat"):
			continue
		tok.global_position = global_position + Vector3(0.0, 0.25, 0.0)
		board(tok)
	_boarding.clear()
	for slot in range(MAX_SEATS):
		var passenger := _seat_riders[slot]
		if is_instance_valid(passenger):
			var pose := Motion.seated_pose(self, Model.SEATS[slot], row_phase, 0.0)
			passenger.global_position = pose.position
			passenger.set_meta(Motion.POSE_META, pose)
	_sync_boarding_state(true)

func board(tok: Node3D) -> void:
	if not is_instance_valid(tok) or not tok.has_method("enter_boat") or tok.get("in_boat") or tok.get("is_defeated"):
		return
	var seat_idx := _seat_riders.find(null)
	if seat_idx < 0:
		return
	var from_water := bool(tok.get("in_water")) or tok.global_position.y < global_position.y - 0.20
	var plan := Motion.make_boarding(self, tok, Model.SEATS[seat_idx], from_water)
	plan["elapsed"] = 0.0
	_boarding[seat_idx] = plan
	_seat_riders[seat_idx] = tok
	tok.set_meta(Motion.POSE_META, Motion.boarding_pose(self, plan, 0.0))
	riders.append(tok)
	is_occupied = true
	rider = _find_active_rider()
	if deck_collider:
		deck_collider.set_deferred("disabled", true)
	if painter_rope:
		painter_rope.visible = false
	tok.enter_boat(self)
	var inv := get_tree().root.find_child("InventoryManager", true, false)
	if inv:
		inv.show_notification("🚣 Bote (%d/%d): WASD remar · [T] bajar" % [riders.size(), MAX_SEATS])
	_sync_boarding_state(true)

func disembark(tok: Node3D = null) -> void:
	if riders.is_empty():
		return
	var target: Node3D = tok if tok != null else _find_active_rider()
	if not target or not riders.has(target):
		return
	var seat_idx := _seat_riders.find(target)
	_boarding.erase(seat_idx)
	_seat_riders[seat_idx] = null
	riders.erase(target)
	is_occupied = not riders.is_empty()
	rider = _find_active_rider()
	if deck_collider and not is_occupied:
		deck_collider.set_deferred("disabled", false)
	var exit_world := to_global(Vector3(0.0, 0.55, -2.35))
	if ship_vessel:
		var loc := ship_vessel.to_local(exit_world)
		if loc.x > WreckStructure.STERN_X - 0.5 and loc.x < WreckStructure.BOW_X + 0.5:
			var beam := WreckStructure.get_beam_at(clampf(loc.x, WreckStructure.STERN_X, WreckStructure.BOW_X))
			if absf(loc.z) < beam + 0.70:
				var outer_world := to_global(Vector3(0.0, 0.55, 2.35))
				var outer_loc := ship_vessel.to_local(outer_world)
				if absf(outer_loc.z) >= beam + 0.70:
					exit_world = outer_world
				else:
					loc.z = (beam + 0.90) * (1.0 if loc.z >= 0.0 else -1.0)
					exit_world = ship_vessel.to_global(loc)
	if target.has_method("exit_boat"):
		target.exit_boat(exit_world)
	_sync_boarding_state(true)

func _process(delta: float) -> void:
	if not ship_vessel:
		ship_vessel = get_tree().root.find_child("ShipVessel", true, false) as Node3D

	for i in range(riders.size() - 1, -1, -1):
		if not is_instance_valid(riders[i]):
			riders.remove_at(i)
	for slot in range(MAX_SEATS):
		if not is_instance_valid(_seat_riders[slot]):
			_seat_riders[slot] = null
			_boarding.erase(slot)
	is_occupied = not riders.is_empty()
	rider = _find_active_rider()
	_sync_boarding_state(false)

	var row_input := Vector2.ZERO
	var rowing_fast := false
	var active_pilot := _find_active_rider()
	if active_pilot and active_pilot.get("is_active_player") and _boarding.is_empty() and not Prefs.is_capturing_key():
		row_input = active_pilot.get("input_override")
		if Input.is_action_pressed("ui_right") or Prefs.is_held("move_right"):
			row_input.x += 1.0
		if Input.is_action_pressed("ui_left") or Prefs.is_held("move_left"):
			row_input.x -= 1.0
		if Input.is_action_pressed("ui_down") or Prefs.is_held("move_down"):
			row_input.y += 1.0
		if Input.is_action_pressed("ui_up") or Prefs.is_held("move_up"):
			row_input.y -= 1.0
		rowing_fast = Input.is_key_pressed(KEY_SHIFT)
		row_input = row_input.normalized()

	var is_moving := row_input.length_squared() > 0.04
	if is_moving and _seat_riders[0] == null:
		var previous_slot := _seat_riders.find(active_pilot)
		_seat_riders[previous_slot] = null
		_seat_riders[0] = active_pilot
		_boarding[0] = {"start": to_local(active_pilot.global_position), "seat": Model.SEATS[0], "reseat": true, "duration": 0.35, "elapsed": 0.0}
		is_moving = false
	if is_moving:
		var move_dir := Vector3(row_input.x, 0.0, row_input.y)
		var cam := get_viewport().get_camera_3d()
		if cam and cam.has_method("screen_vector_to_world"):
			move_dir = cam.screen_vector_to_world(row_input)
		move_dir.y = 0.0
		if move_dir.length_squared() > 0.001:
			move_dir = move_dir.normalized()

		var spd := sprint_row_speed if rowing_fast else row_speed
		var next_pos := position + move_dir * spd * delta
		next_pos = _resolve_sea_bounds_and_hull(position, next_pos)
		position.x = next_pos.x
		position.z = next_pos.z

		# Orientar la proa del bote (+X local) hacia el rumbo de remo
		var desired_yaw := -atan2(move_dir.z, move_dir.x)
		initial_rot_y = lerp_angle(initial_rot_y, desired_yaw, clampf(delta * turn_rate, 0.0, 1.0))
		rotation.y = initial_rot_y

		row_phase += delta * (7.8 if rowing_fast else 5.4)
	_row_strength = move_toward(_row_strength, 1.0 if is_moving else 0.0, delta * 5.0)
	Motion.apply_oar_stroke(oar_port, _oar_port_rest, -1.0, row_phase, _row_strength)
	Motion.apply_oar_stroke(oar_stbd, _oar_stbd_rest, 1.0, row_phase, _row_strength)

	super._process(delta)

	for slot in range(MAX_SEATS):
		var passenger := _seat_riders[slot]
		if passenger == null:
			continue
		var pose: Dictionary
		if _boarding.has(slot):
			var plan: Dictionary = _boarding[slot]
			plan.elapsed += delta
			pose = Motion.boarding_pose(self, plan, minf(1.0, plan.elapsed / plan.duration))
			if plan.elapsed >= plan.duration:
				_boarding.erase(slot)
		else:
			pose = Motion.seated_pose(self, Model.SEATS[slot], row_phase, _row_strength if slot == 0 else 0.0)
		passenger.global_position = pose.position
		passenger.set_meta(Motion.POSE_META, pose)

func _resolve_sea_bounds_and_hull(cur_pos: Vector3, next_pos: Vector3) -> Vector3:
	var out := next_pos
	out.x = clampf(out.x, -110.0, 110.0)
	out.z = clampf(out.z, -90.0, 90.0)

	# Evitar que el bote traspase el casco del pecio Rosa de los Vientos
	if ship_vessel:
		var loc := ship_vessel.to_local(out)
		if loc.x > -31.8 and loc.x < 32.0:
			var beam := WreckStructure.get_beam_at(clampf(loc.x, WreckStructure.STERN_X, WreckStructure.BOW_X))
			var safe_z := beam + 1.85
			if absf(loc.z) < safe_z:
				var sign_z := 1.0 if loc.z >= 0.0 else -1.0
				if absf(cur_pos.z - ship_vessel.global_position.z) < 0.01:
					sign_z = 1.0
				loc.z = sign_z * safe_z
				var pushed := ship_vessel.to_global(loc)
				out.x = pushed.x
				out.z = pushed.z

	# Deslizamiento simple frente a escollos principales del arrecife
	for reef_pt: Vector2 in [Vector2(-30.5, 14.0), Vector2(28.0, -11.5), Vector2(32.5, -5.0)]:
		var diff: Vector2 = Vector2(out.x, out.z) - reef_pt
		var dist: float = diff.length()
		if dist < 4.5 and dist > 0.001:
			var push: Vector2 = reef_pt + diff.normalized() * 4.5
			out.x = push.x
			out.z = push.y

	return out
