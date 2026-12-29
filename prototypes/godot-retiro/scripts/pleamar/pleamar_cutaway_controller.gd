class_name PleamarCutawayController
extends Node

## Controlador HD-2D de revelado progresivo SALA POR SALA (60b44b5e & ef406039)
## y profundidad de campo sutil (Tilt-Shift) para Las Cuevas de Pleamar (Godot 4.7.2 Forward+).
## - Modo "room_by_room" (por defecto):
##   * En Exterior: el acantilado costero, la bóveda exterior B1 de 12 m y las techumbres de todas las
##     salas interiores (B2..B6) permanecen 100 % sólidos.
##   * Al entrar en cualquier cámara interior (B1..B6): se retira el voladizo costero exterior (para no
##     tapar la lente de la cámara 45° desde el sur) y se revela suavemente SOLO la sala activa
##     (más ambos lados si el personaje cruza un túnel), manteniendo las demás salas cerradas bajo roca.
## - Modo "all_open": abre todas las salas a la vez (útil para DM / Vista General).
## - Modo "full": mantiene todos los techos, voladizos y bóvedas cerrados.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

signal revealed_rooms_changed(rooms: Array[String])

var camera: Camera3D
var cave_builder: Node
var art_builder: Node
var npcs_builder: Node
var interactables_controller: Node
var dm_phase4_controller: Node
var active_token: Node3D

## "room_by_room" | "all_open" | "full"
var cutaway_mode: String = "room_by_room"
var tilt_shift_enabled: bool = true

var _cam_attrs: CameraAttributesPractical
var _room_fades: Dictionary = {} # room_id -> float (0.0 cerrado/sólido, 1.0 abierto/oculto)
var _room_meshes: Dictionary = {} # room_id -> Array[GeometryInstance3D]
var _coast_overhang_fade: float = 0.0
var _coast_overhang_meshes: Array[GeometryInstance3D] = []
var _last_revealed: Array[String] = []

func setup(cam: Camera3D, builder: Node, token: Node3D, phase2_art: Node = null, npcs: Node = null) -> void:
	camera = cam
	cave_builder = builder
	art_builder = phase2_art
	npcs_builder = npcs
	active_token = token
	_collect_room_meshes()
	_configure_tilt_shift()
	apply_cutaway_immediate()

func set_art_builder(phase2_art: Node) -> void:
	art_builder = phase2_art
	_sync_art_room_visibility(_compute_target_revealed_rooms())

func set_npcs_builder(npcs: Node) -> void:
	npcs_builder = npcs
	_sync_art_room_visibility(_compute_target_revealed_rooms())

func set_interactables_controller(interact_ctrl: Node) -> void:
	interactables_controller = interact_ctrl
	_sync_art_room_visibility(_compute_target_revealed_rooms())

func set_dm_phase4_controller(p4_ctrl: Node) -> void:
	dm_phase4_controller = p4_ctrl
	_sync_art_room_visibility(_compute_target_revealed_rooms())

func set_active_token(token: Node3D) -> void:
	active_token = token

func set_cutaway_mode(mode: String, instant: bool = false) -> void:
	if mode == "auto":
		mode = "room_by_room"
	elif mode == "cutaway":
		mode = "all_open"
	if mode not in ["room_by_room", "all_open", "full"]:
		return
	cutaway_mode = mode
	if instant:
		apply_cutaway_immediate()

func cycle_cutaway_mode() -> String:
	match cutaway_mode:
		"room_by_room":
			set_cutaway_mode("all_open")
		"all_open":
			set_cutaway_mode("full")
		_:
			set_cutaway_mode("room_by_room")
	return cutaway_mode

func get_cutaway_mode_label_es() -> String:
	match cutaway_mode:
		"all_open":
			return "Salas: Todas Abiertas"
		"full":
			return "Salas: Cerradas"
		_:
			return "Salas: Una a Una (Auto)"

func set_tilt_shift_enabled(enabled: bool) -> void:
	tilt_shift_enabled = enabled
	if _cam_attrs:
		_cam_attrs.dof_blur_far_enabled = enabled
		_cam_attrs.dof_blur_near_enabled = false

func get_current_revealed_rooms() -> Array[String]:
	return _last_revealed.duplicate()

func _collect_room_meshes() -> void:
	_room_meshes.clear()
	_room_fades.clear()
	_coast_overhang_meshes.clear()
	_coast_overhang_fade = 0.0
	if not is_instance_valid(cave_builder):
		return
	var coast_shell := cave_builder.get("exterior_coast_overhang_shell") as Node3D
	if is_instance_valid(coast_shell):
		_gather_geo(coast_shell, _coast_overhang_meshes)
	var shells: Dictionary = cave_builder.get("room_shells") if cave_builder.get("room_shells") is Dictionary else {}
	for rid: String in PleamarStruct.ROOM_IDS:
		var list: Array[GeometryInstance3D] = []
		var shell_node := shells.get(rid, null) as Node3D
		if is_instance_valid(shell_node):
			_gather_geo(shell_node, list)
		_room_meshes[rid] = list
		_room_fades[rid] = 0.0

func _gather_geo(root_node: Node, out_list: Array[GeometryInstance3D]) -> void:
	if root_node is GeometryInstance3D:
		out_list.append(root_node as GeometryInstance3D)
	for ch in root_node.get_children():
		_gather_geo(ch, out_list)

func _configure_tilt_shift() -> void:
	if not is_instance_valid(camera):
		return
	if DisplayServer.get_name() == "headless":
		return
	_cam_attrs = CameraAttributesPractical.new()
	# Arrancar nítido en exterior ortográfico (73580f6f); el DOF sutil solo se activa en perspectiva interior.
	_cam_attrs.dof_blur_far_enabled = false
	_cam_attrs.dof_blur_far_distance = 62.0
	_cam_attrs.dof_blur_far_transition = 28.0
	_cam_attrs.dof_blur_near_enabled = false
	_cam_attrs.dof_blur_amount = 0.012
	camera.attributes = _cam_attrs

func _compute_target_revealed_rooms() -> Array[String]:
	if cutaway_mode == "full":
		return []
	if cutaway_mode == "all_open":
		return PleamarStruct.ROOM_IDS.duplicate()
	if not is_instance_valid(camera):
		return []
	var is_ov := bool(camera.get("is_overview")) if camera.get("is_overview") != null else false
	if is_ov:
		return PleamarStruct.ROOM_IDS.duplicate()

	var is_following := bool(camera.get("is_following")) if camera.get("is_following") != null else false
	var probe_pt := camera.global_position
	if is_following and is_instance_valid(active_token):
		probe_pt = active_token.global_position
	elif camera.get("focus_point") is Vector3:
		probe_pt = camera.get("focus_point")
	elif is_instance_valid(active_token):
		probe_pt = active_token.global_position
	return PleamarStruct.get_revealed_rooms_for_pos(probe_pt)

func _want_coast_overhang_hidden(revealed: Array[String]) -> bool:
	if cutaway_mode == "full":
		return false
	if cutaway_mode == "all_open":
		return true
	return not revealed.is_empty()

func _want_room_shell_hidden(rid: String, revealed: Array[String]) -> bool:
	if revealed.has(rid):
		return true
	# Ocultar siempre bóvedas/techumbres de salas situadas al SUR de la sala activa
	# para que la cámara interior a 43°-45° mirando al norte nunca quede tapada (dca3c1ee, c97fe222).
	if rid == "b1" and (revealed.has("b2") or revealed.has("b3") or revealed.has("b4") or revealed.has("b5") or revealed.has("b6")):
		return true
	if rid == "b3" and (revealed.has("b4") or revealed.has("b5")):
		return true
	if rid == "b4" and revealed.has("b5"):
		return true
	if rid == "b2" and revealed.has("b5"):
		return true
	return false

func apply_cutaway_immediate() -> void:
	var revealed := _compute_target_revealed_rooms()
	var shells: Dictionary = cave_builder.get("room_shells") if (is_instance_valid(cave_builder) and cave_builder.get("room_shells") is Dictionary) else {}
	for rid: String in PleamarStruct.ROOM_IDS:
		var target_f := 1.0 if _want_room_shell_hidden(rid, revealed) else 0.0
		_room_fades[rid] = target_f
		_apply_fade_to_layer(_room_meshes.get(rid, []), shells.get(rid, null) as Node3D, target_f)
	_coast_overhang_fade = 1.0 if _want_coast_overhang_hidden(revealed) else 0.0
	var coast_shell := cave_builder.get("exterior_coast_overhang_shell") as Node3D if is_instance_valid(cave_builder) else null
	_apply_fade_to_layer(_coast_overhang_meshes, coast_shell, _coast_overhang_fade)
	_sync_art_room_visibility(revealed)
	_sync_room_change_signals(revealed)

func _apply_fade_to_layer(meshes: Array, container: Node3D, fade_val: float) -> void:
	var hidden := fade_val >= 0.98
	if is_instance_valid(container):
		container.visible = not hidden
	for gi_v in meshes:
		var gi := gi_v as GeometryInstance3D
		if not is_instance_valid(gi):
			continue
		gi.visible = not hidden
		gi.transparency = clampf(fade_val, 0.0, 1.0)

func _sync_room_change_signals(revealed: Array[String]) -> void:
	if revealed != _last_revealed:
		_last_revealed = revealed.duplicate()
		_sync_art_room_visibility(_last_revealed)
		revealed_rooms_changed.emit(_last_revealed)

func _sync_art_room_visibility(revealed: Array[String]) -> void:
	if is_instance_valid(art_builder) and art_builder.has_method("apply_revealed_rooms"):
		art_builder.call("apply_revealed_rooms", revealed)
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("apply_revealed_rooms"):
		npcs_builder.call("apply_revealed_rooms", revealed)
	if is_instance_valid(interactables_controller) and interactables_controller.has_method("apply_revealed_rooms"):
		interactables_controller.call("apply_revealed_rooms", revealed)
	if is_instance_valid(dm_phase4_controller) and dm_phase4_controller.has_method("apply_revealed_rooms"):
		dm_phase4_controller.call("apply_revealed_rooms", revealed)

func _process(delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(cave_builder):
		return

	var revealed := _compute_target_revealed_rooms()
	var dt := minf(0.1, delta)
	var shells: Dictionary = cave_builder.get("room_shells") if cave_builder.get("room_shells") is Dictionary else {}
	for rid: String in PleamarStruct.ROOM_IDS:
		var target_f := 1.0 if _want_room_shell_hidden(rid, revealed) else 0.0
		var prev_f := float(_room_fades.get(rid, 0.0))
		# Apertura más ágil (9.0/s) al cruzar pasillos B3->B4 para cero oclusión transitoria (dca3c1ee)
		var step := (9.0 if target_f > prev_f else 5.2) * dt
		var next_f := move_toward(prev_f, target_f, step)
		_room_fades[rid] = next_f
		if not is_equal_approx(next_f, prev_f):
			_apply_fade_to_layer(_room_meshes.get(rid, []), shells.get(rid, null) as Node3D, next_f)

	var prev_c := _coast_overhang_fade
	var c_target := 1.0 if _want_coast_overhang_hidden(revealed) else 0.0
	var c_step := (9.0 if c_target > prev_c else 5.2) * dt
	_coast_overhang_fade = move_toward(_coast_overhang_fade, c_target, c_step)
	if not is_equal_approx(_coast_overhang_fade, prev_c):
		_apply_fade_to_layer(_coast_overhang_meshes, cave_builder.get("exterior_coast_overhang_shell") as Node3D, _coast_overhang_fade)

	_sync_room_change_signals(revealed)

	if _cam_attrs:
		var is_ov := bool(camera.get("is_overview")) if camera.get("is_overview") != null else false
		var is_persp := bool(camera.get("interior_perspective_active")) if camera.get("interior_perspective_active") != null else false
		if tilt_shift_enabled and is_persp and not is_ov:
			var focus_pt: Vector3 = camera.get("focus_point") if camera.get("focus_point") is Vector3 else Vector3.ZERO
			var real_dist := camera.global_position.distance_to(focus_pt)
			_cam_attrs.dof_blur_far_enabled = true
			_cam_attrs.dof_blur_far_distance = maxf(24.0, real_dist + 22.0)
			_cam_attrs.dof_blur_far_transition = 28.0
			_cam_attrs.dof_blur_near_enabled = false
			_cam_attrs.dof_blur_amount = 0.012
		else:
			# En Exterior ortográfico (cámara a ~240 m) y Vista General: nitidez total sin desenfoque DOF (73580f6f)
			_cam_attrs.dof_blur_far_enabled = false
			_cam_attrs.dof_blur_near_enabled = false
