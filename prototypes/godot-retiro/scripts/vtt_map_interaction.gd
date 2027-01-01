extends Node

var ui: Node
var camera: Camera3D
var selected: Node3D
var menu: PopupMenu
var anchor: Vector3
var _dragging: bool = false
var _drag_button: int = 0
var _drag_moved: bool = false
var _drag_start := Vector2.ZERO
var _undo: Array[Dictionary] = []

func _ready() -> void:
	ui = get_parent()
	camera = ui.camera
	menu = PopupMenu.new()
	menu.name = "DmMapContextMenu"
	add_child(menu)
	menu.id_pressed.connect(_choose)
	if ui.has_signal("role_changed"):
		ui.role_changed.connect(func(_role):
			_dragging = false
			_drag_button = 0
			menu.hide()
		)

func _is_pointer_over_blocking_ui() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var hov := vp.gui_get_hovered_control()
	if hov == null:
		return false
	return hov.name not in [
		"VttUiRoot", "PlayerHudRoot", "DmHudRoot", "ProjectorHudRoot",
		"DmLeftScroll", "DmRightScroll", "DmLeftColumn", "DmRightColumn",
		"NativeCombatUi", "CombatActionWheel", "CharacterSheetHost"
	]

func _process(delta: float) -> void:
	if ui == null or ui.current_role != "dm" or camera == null:
		return
	# Si el DM no tiene ninguna ficha seleccionada (y no está escribiendo en un cuadro de texto),
	# WASD / Flechas desplazan libremente la cámara por todo el mapa.
	if is_instance_valid(selected) and selected is CharacterBody3D:
		return
	var vp := get_viewport()
	if vp and vp.gui_get_focus_owner() != null:
		var fo := vp.gui_get_focus_owner()
		if fo is LineEdit or fo is TextEdit:
			return
	var kx := 0.0
	var ky := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kx += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kx -= 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		ky += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		ky -= 1.0
	if absf(kx) > 0.01 or absf(ky) > 0.01:
		var spd := 680.0 * delta
		if Input.is_key_pressed(KEY_SHIFT):
			spd *= 1.85
		camera.pan_pixels(Vector2(kx, ky).normalized() * spd)

func _input(event: InputEvent) -> void:
	if ui == null or ui.current_role != "dm":
		return
	if menu.visible:
		return
	# Control total de arrastre en pantalla DM: botón izquierdo, derecho o central en cualquier zona libre del mapa
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				if _is_pointer_over_blocking_ui():
					return
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
					selected = _token_at(mb.position)
					if not selected:
						var hit := _pick(mb.position)
						selected = hit.get("collider") as Node3D
					_dragging = false
					_drag_button = 0
					get_viewport().set_input_as_handled()
					return
				_dragging = true
				_drag_button = mb.button_index
				_drag_start = mb.position
				_drag_moved = false
				get_viewport().set_input_as_handled()
			else:
				if _dragging and mb.button_index == _drag_button:
					var was_rmb_click := (_drag_button == MOUSE_BUTTON_RIGHT and not _drag_moved)
					_dragging = false
					_drag_button = 0
					if was_rmb_click:
						var hit := _pick(mb.position)
						if not hit.is_empty():
							anchor = hit["position"]
							_open_menu(mb.position)
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_drag_start) > 4.5:
			_drag_moved = true
		if _drag_moved and camera:
			camera.pan_pixels(mm.relative)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if ui.current_role != "dm": return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		selected = null; _dragging = false; _drag_button = 0
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode == KEY_Z:
		_undo_place(); get_viewport().set_input_as_handled()

func _token_at(point: Vector2) -> Node3D:
	var closest: Node3D
	var nearest: float = INF
	for token in ui.main_ctrl.find_children("*","CharacterBody3D",true,false):
		if not token.is_visible_in_tree() or camera.is_position_behind(token.global_position): continue
		var height: float = float(token.get("target_height")) if token.get("target_height") != null else 1.65
		var foot: Vector2 = camera.unproject_position(token.global_position)
		var head: Vector2 = camera.unproject_position(token.global_position+Vector3.UP*height)
		var width := maxf(12.0,foot.distance_to(head)*0.75)
		var rect := Rect2(Vector2(head.x-width*0.5,minf(head.y,foot.y)-5.0),Vector2(width,absf(foot.y-head.y)+10.0))
		var distance: float = camera.global_position.distance_squared_to(token.global_position)
		if rect.has_point(point) and distance<nearest: closest = token; nearest = distance
	return closest

func _is_pleamar_scene() -> bool:
	return ui != null and ui.main_ctrl != null and str(ui.main_ctrl.name) == "PleamarCoves"

func _is_ignored_wall_collider(collider: Object) -> bool:
	if not (collider is Node):
		return false
	var nm := str((collider as Node).name)
	return nm in ["ClimbableBasaltWallsBody", "ScenicExitBoundaryStoppers", "EastHeadlandRockColliderBody", "SeaStacksBody"]

func _pick(point: Vector2) -> Dictionary:
	var start := camera.project_ray_origin(point)
	var ray_end := start + camera.project_ray_normal(point) * 1800.0
	var space := camera.get_world_3d().direct_space_state
	if not _is_pleamar_scene():
		var query := PhysicsRayQueryParameters3D.create(start, ray_end)
		return space.intersect_ray(query)
	# En Pleamar los muros recortados mantienen su colisión alta (26 m) para bloquear jugadores;
	# en modo DM atravesamos esos muros al elegir destino para poder colocar fichas dentro de B1–B6 (fd037321).
	var excluded: Array[RID] = []
	var first_hit: Dictionary = {}
	for _attempt in range(16):
		var query := PhysicsRayQueryParameters3D.create(start, ray_end)
		query.exclude = excluded
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		if first_hit.is_empty():
			first_hit = hit
		var col: Object = hit.get("collider")
		if _is_ignored_wall_collider(col) or col is CharacterBody3D:
			excluded.append(hit["rid"])
			continue
		return hit
	return first_hit

func _open_menu(point: Vector2) -> void:
	menu.clear()
	if is_instance_valid(selected) and selected is CharacterBody3D:
		menu.add_item("Colocar ficha seleccionada aquí",0)
		menu.add_item("Seguir ficha",1)
		menu.add_item("Mostrar / ocultar ficha",5)
	var actor: Dictionary = ui.get_active_actor()
	var actor_name: String = str(actor.get("name", "Personaje activo"))
	menu.add_item("Traer a %s aquí" % actor_name, 8)
	menu.add_item("Traer todo el grupo aquí", 9)
	menu.add_separator()
	menu.add_item("Mirar aquí · entrar al interior",2)
	menu.add_item("Bajar una planta aquí",6)
	menu.add_item("Subir una planta aquí",7)
	if is_instance_valid(selected):
		menu.add_item("Deseleccionar",3)
	if not _undo.is_empty(): menu.add_item("Deshacer traslado (Ctrl+Z)",4)
	menu.position = Vector2i(point)
	menu.popup()

func _choose(id: int) -> void:
	match id:
		0: place_selected(anchor)
		1:
			if is_instance_valid(selected):
				camera.set_follow_mode("follow")
				camera.set_target_character(selected)
		2: camera.explore_point(anchor)
		3: selected = null
		4: _undo_place()
		5:
			if not is_instance_valid(selected): return
			for enemy in ui.enemies:
				if ui.tokens_by_node.get(enemy.node_name) == selected:
					ui.toggle_enemy_revealed(enemy.id)
					return
			selected.visible = not selected.visible
		6,7: _explore_layer(id == 7)
		8:
			var tok = ui.get_active_token_node() as CharacterBody3D
			if tok and teleport_token(tok, anchor, true):
				ui.notify_mesa("%s trasladado aquí · Ctrl+Z para deshacer" % str(ui.get_active_actor().get("name", "Jugador")))
		9:
			if ui.has_method("teleport_party_to_point"):
				ui.teleport_party_to_point(anchor, true)

func place_selected(point: Vector3) -> bool:
	if not is_instance_valid(selected) or not selected is CharacterBody3D: return false
	# An animated stair/ladder tween owns the position until it finishes.
	if selected.get("is_transitioning") == true:
		ui.notify_mesa("Espera a que termine el acceso antes de trasladar la ficha.")
		return false
	var destination := resolve_surface_point(point, 0.8)
	if not can_place(selected, destination):
		ui.notify_mesa("Ese destino está ocupado o bloqueado.")
		return false
	_push_undo([{"token":selected,"position":selected.global_position}])
	_relocate(selected,destination)
	ui.notify_mesa("Ficha colocada · Ctrl+Z para deshacer")
	return true

func can_place(body: CharacterBody3D, destination: Vector3) -> bool:
	for shape: CollisionShape3D in body.find_children("*","CollisionShape3D",true,false):
		if shape.get_parent() != body or not shape.shape: continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = shape.global_transform
		query.transform.origin += destination-body.global_position
		query.exclude = [body.get_rid()]
		# resolve_surface_point leaves 1 cm under the feet. Keep a smaller
		# safety margin so the supporting floor is not itself an obstacle.
		query.margin = 0.005
		if not camera.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return false
	return true

func _query_floor_hit(target: Vector3, max_up: float = 0.8, max_down: float = 36.0) -> Dictionary:
	if not camera or not camera.get_world_3d():
		return {}
	var space := camera.get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	for tok in _all_character_tokens():
		excluded.append(tok.get_rid())
	var q := PhysicsRayQueryParameters3D.create(target + Vector3.UP * max_up, target + Vector3.DOWN * max_down)
	q.collision_mask = 1
	q.collide_with_areas = false
	for _attempt in range(20):
		q.exclude = excluded
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var col: Object = hit.get("collider")
		if col is CharacterBody3D or _is_ignored_wall_collider(col):
			excluded.append(hit["rid"])
			continue
		if hit["normal"].y >= 0.55:
			return hit
		excluded.append(hit["rid"])
	# En Pleamar, si el punto de referencia estaba a cota 0 pero el suelo interior está a +3,25 m / +6,25 m, sondear desde +14 m
	if _is_pleamar_scene() and target.y + max_up < 12.0:
		var q_high := PhysicsRayQueryParameters3D.create(Vector3(target.x, 14.0, target.z), Vector3(target.x, -6.0, target.z))
		q_high.collision_mask = 1
		q_high.collide_with_areas = false
		for _attempt2 in range(20):
			q_high.exclude = excluded
			var hit2 := space.intersect_ray(q_high)
			if hit2.is_empty():
				break
			var col2: Object = hit2.get("collider")
			if col2 is CharacterBody3D or _is_ignored_wall_collider(col2):
				excluded.append(hit2["rid"])
				continue
			if hit2["normal"].y >= 0.55:
				return hit2
			excluded.append(hit2["rid"])
	return {}

func resolve_surface_point(target: Vector3, max_up: float = 0.8, max_down: float = 36.0) -> Vector3:
	var hit := _query_floor_hit(target, max_up, max_down)
	if not hit.is_empty():
		return hit["position"] + Vector3.UP * 0.01
	return target

func teleport_token(token: CharacterBody3D, point: Vector3, snap_to_floor: bool = true) -> bool:
	if not is_instance_valid(token):
		return false
	if token.get("is_transitioning") == true:
		token.set("is_transitioning", false)
	var dest := resolve_surface_point(point) if snap_to_floor else (point + Vector3.UP * 0.01)
	_push_undo([{"token": token, "position": token.global_position}])
	_relocate(token, dest)
	return true

func teleport_party(tokens: Array, point: Vector3, snap_to_floor: bool = true) -> int:
	var valid: Array[CharacterBody3D] = []
	for t in tokens:
		if is_instance_valid(t) and t is CharacterBody3D:
			valid.append(t)
	if valid.is_empty():
		return 0
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(-1.35, 0.0, 0.85),
		Vector3(1.35, 0.0, 0.85),
		Vector3(0.0, 0.0, -1.35),
		Vector3(-2.1, 0.0, -0.4),
		Vector3(2.1, 0.0, -0.4)
	]
	var leader_dest := resolve_surface_point(point, 0.8, 36.0) if snap_to_floor else (point + Vector3.UP * 0.01)
	var undo_batch: Array[Dictionary] = []
	var moved := 0
	for i in range(valid.size()):
		var tok := valid[i]
		if tok.get("is_transitioning") == true:
			tok.set("is_transitioning", false)
		undo_batch.append({"token": tok, "position": tok.global_position})
		var dest := leader_dest
		if i > 0:
			var placed_off := false
			for scale_try in [1.0, 0.55]:
				var off: Vector3 = offsets[i % offsets.size()] * scale_try
				var hit := _query_floor_hit(leader_dest + off, 1.4, 12.0)
				if not hit.is_empty() and absf(hit["position"].y - leader_dest.y) <= 2.2:
					var cand: Vector3 = hit["position"] + Vector3.UP * 0.01
					if can_place(tok, cand):
						dest = cand
						placed_off = true
						break
			if not placed_off:
				for alt_off in [Vector3(0.85, 0.0, 0.0), Vector3(-0.85, 0.0, 0.0), Vector3(0.0, 0.0, 0.85), Vector3(0.0, 0.0, -0.85)]:
					var hit_a := _query_floor_hit(leader_dest + alt_off, 1.4, 8.0)
					if not hit_a.is_empty() and absf(hit_a["position"].y - leader_dest.y) <= 2.2:
						var cand_a: Vector3 = hit_a["position"] + Vector3.UP * 0.01
						if can_place(tok, cand_a):
							dest = cand_a
							break
		_relocate(tok, dest)
		moved += 1
	_push_undo(undo_batch)
	if _is_pleamar_scene() and ui.main_ctrl.get("cutaway_controller") != null:
		var cw = ui.main_ctrl.get("cutaway_controller")
		if is_instance_valid(cw) and cw.has_method("apply_cutaway_immediate"):
			cw.call_deferred("apply_cutaway_immediate")
	return moved

func _all_character_tokens() -> Array[CharacterBody3D]:
	var out: Array[CharacterBody3D] = []
	if not ui or not ui.main_ctrl:
		return out
	for tok in ui.main_ctrl.find_children("*", "CharacterBody3D", true, false):
		if tok is CharacterBody3D:
			out.append(tok)
	return out

func _push_undo(moves: Array) -> void:
	if moves.is_empty():
		return
	_undo.append({"moves": moves})
	if _undo.size() > 20:
		_undo.pop_front()

func _relocate(token: CharacterBody3D, destination: Vector3) -> void:
	if token.get("in_boat") == true:
		var boat: Node3D = token.get("current_boat")
		if is_instance_valid(boat) and boat.has_method("disembark"): boat.disembark()
	token.global_position = destination
	token.velocity = Vector3.ZERO
	if "current_elevation" in token: token.set("current_elevation", destination.y)
	if token.get("input_override") != null: token.set("input_override",Vector2.ZERO)
	if token.get("is_jumping") != null: token.set("is_jumping",false)
	if token.get("jump_timer") != null: token.set("jump_timer",0.0)
	if token.has_method("reset_physics_interpolation"): token.reset_physics_interpolation()

func _undo_place() -> void:
	if _undo.is_empty(): return
	var previous: Dictionary = _undo.pop_back()
	var moves: Array = previous.get("moves", [previous] if previous.has("token") else [])
	for mv in moves:
		var token: Node3D = mv.get("token")
		if is_instance_valid(token) and token is CharacterBody3D:
			if token.get("is_transitioning") == true:
				token.set("is_transitioning", false)
			_relocate(token as CharacterBody3D, mv["position"])
	ui.notify_mesa("Traslado deshecho")

func _explore_layer(up: bool) -> void:
	var point: Vector3 = camera.target.global_position if camera.target else anchor
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*(100.0 if up else -0.3),point+Vector3.DOWN*150.0)
	var excluded: Array[RID] = []
	for _i in range(20):
		query.exclude = excluded
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty(): break
		var height: float = hit["position"].y
		if hit["normal"].y>0.5 and ((up and height>point.y+0.4) or (not up and height<point.y-0.4)):
			camera.explore_point(hit["position"]); return
		excluded.append(hit["rid"])
	ui.notify_mesa("No hay otra planta en este punto.")
