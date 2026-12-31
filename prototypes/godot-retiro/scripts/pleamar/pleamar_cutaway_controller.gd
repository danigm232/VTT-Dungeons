class_name PleamarCutawayController
extends Node

## Controlador HD-2D de corte arquitectónico 2.5D (Cutaway) y profundidad de campo sutil (Tilt-Shift)
## para Las Cuevas de Pleamar en Godot 4.7.2 Forward+ (presupuesto ligero GeForce MX350).

var camera: Camera3D
var cave_builder: Node
var active_token: Node3D
var full_walls_preview: bool = false
var tilt_shift_enabled: bool = true

var _cam_attrs: CameraAttributesPractical

func setup(cam: Camera3D, builder: Node, token: Node3D) -> void:
	camera = cam
	cave_builder = builder
	active_token = token
	_configure_tilt_shift()

func set_active_token(token: Node3D) -> void:
	active_token = token

func set_full_walls_preview(enabled: bool) -> void:
	full_walls_preview = enabled
	if is_instance_valid(cave_builder):
		var shell := cave_builder.get("full_roof_shell") as Node3D
		if is_instance_valid(shell):
			shell.visible = enabled

func set_tilt_shift_enabled(enabled: bool) -> void:
	tilt_shift_enabled = enabled
	if _cam_attrs:
		_cam_attrs.dof_blur_far_enabled = enabled
		_cam_attrs.dof_blur_near_enabled = enabled

func _configure_tilt_shift() -> void:
	if not is_instance_valid(camera):
		return
	if DisplayServer.get_name() == "headless":
		return
	_cam_attrs = CameraAttributesPractical.new()
	# Tilt-shift sutil calibrado para proyección ortográfica HD-2D: foco central 100% nítido
	_cam_attrs.dof_blur_far_enabled = tilt_shift_enabled
	_cam_attrs.dof_blur_far_distance = 68.0
	_cam_attrs.dof_blur_far_transition = 34.0
	_cam_attrs.dof_blur_near_enabled = false
	_cam_attrs.dof_blur_amount = 0.022
	camera.attributes = _cam_attrs

func _process(_delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(cave_builder):
		return
	var focus := camera.global_position
	if camera.get("focus_point") is Vector3:
		focus = camera.get("focus_point")
	elif is_instance_valid(active_token):
		focus = active_token.global_position

	var cam_dir := (camera.global_position - focus).normalized()
	if cam_dir.length_squared() < 0.01:
		cam_dir = Vector3(0.0, 0.45, 0.89)

	# Activar pasillo de corte 2.5D al enfocar salas interiores (B2..B6); mantener acantilado íntegro en Exterior y Vista General
	var is_ov := bool(camera.get("is_overview")) if camera.get("is_overview") != null else false
	var in_interior_focus := (not full_walls_preview) and (not is_ov) and (focus.z < 17.5)
	var cut_rad := 11.5 if in_interior_focus else 0.0

	for mat_name in ["mat_basalt_cutaway", "mat_basalt_interior", "mat_basalt_exterior"]:
		var m := cave_builder.get(mat_name) as ShaderMaterial
		if m:
			m.set_shader_parameter("cutaway_focus", focus)
			m.set_shader_parameter("cutaway_cam_dir", cam_dir)
			m.set_shader_parameter("cutaway_radius", cut_rad)

	if _cam_attrs and tilt_shift_enabled:
		var dist := float(camera.get("current_distance")) if camera.get("current_distance") != null else 24.0
		_cam_attrs.dof_blur_far_enabled = not is_ov
		_cam_attrs.dof_blur_near_enabled = false
		_cam_attrs.dof_blur_far_distance = dist + 22.0
