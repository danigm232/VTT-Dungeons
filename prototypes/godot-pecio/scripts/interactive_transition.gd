class_name InteractiveTransition
extends Node3D

# Transición Vertical Canónica para el Pecio Rosa de los Vientos (Dungeons VTT)
# Implementa los accesos autorizados entre las distintas plantas del pecio:
# - Escaleras de Proa C1 <--> Castillo de Proa C2 (+3.0 m)
# - Escaleras de Popa C1 <--> Castillo de Popa C3 (+3.0 m)
# - Escotilla P12 C1 <--> Cubierta Inundada C8 (-3.2 m)
# - Brecha P14/P16 C8 <--> Bodega Sumergida C9 (-6.4 m)
# - Escala de obenques P10 C1 <--> Cofa del Mástil C10 (+15.2 m)

const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

signal transitioned(target_pos: Vector3)

@export var prompt_label: String = "Subir Escalera (+3 m)"
@export var destination: Vector3 = Vector3(14.2, 3.1, -3.5)
@export var transition_mode: String = "stairs" # "stairs", "hatch", "climb", "swim"
@export var visual_marker: bool = true
@export var trigger_radius: float = 2.2
@export var require_water_or_below_y: float = 999.0
@export var allow_from_boat: bool = false
@export var board_nearby_boat_on_arrive: bool = false

var trigger_area: Area3D
var is_player_nearby: bool = false
var nearby_player: PlayerToken
var marker_torus: MeshInstance3D
var _indicator_root: Node3D
var _chevron_mesh: MeshInstance3D
var _prompt_backdrop: Sprite3D
var _prompt_label_3d: Label3D
var _ring_mat: StandardMaterial3D
var _chevron_mat: StandardMaterial3D
var _ring_base_y: float = 0.03
var _travel_dir: int = 0 # 1 = subir, -1 = bajar, 0 = lateral
var _indicator_alpha: float = 0.0
var _anim_time: float = 0.0
var _dm_highlighted: bool = false
var _was_prompt_active: bool = false
var _cached_vessel: Node3D = null
var _cached_inv: Node = null
var _cached_role_ui: Node = null

static var _pill_backdrop_tex: ImageTexture = null

static func _get_pill_backdrop_texture() -> ImageTexture:
	if _pill_backdrop_tex != null:
		return _pill_backdrop_tex
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rad := 16.0
	var border := 3.0
	for y in range(h):
		for x in range(w):
			var px := float(x) + 0.5 - float(w) * 0.5
			var py := float(y) + 0.5 - float(h) * 0.5
			var qx := absf(px) - (float(w) * 0.5 - rad - 1.0)
			var qy := absf(py) - (float(h) * 0.5 - rad - 1.0)
			var dist := Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - rad
			if dist > 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				var aa := clampf(0.5 - dist, 0.0, 1.0)
				var is_border := clampf((dist + border) * 1.15, 0.0, 1.0)
				var grad_y := clampf(float(y) / float(h), 0.0, 1.0)
				var bg := Color(0.045, 0.085, 0.115, 0.92).lerp(Color(0.025, 0.048, 0.068, 0.94), grad_y)
				var rim := Color(0.84, 0.70, 0.38, 0.96)
				var col := bg.lerp(rim, is_border)
				col.a *= aa
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_pill_backdrop_tex = ImageTexture.create_from_image(img)
	return _pill_backdrop_tex

func _ready() -> void:
	add_to_group("interactive_transitions")
	build_trigger()
	if visual_marker:
		build_visual_marker()

func build_trigger() -> void:
	trigger_area = Area3D.new()
	trigger_area.name = "TransitionTrigger"
	var col = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = trigger_radius
	col.shape = sphere
	col.position = Vector3(0, 0.8, 0)
	trigger_area.add_child(col)

	trigger_area.body_entered.connect(_on_body_entered)
	trigger_area.body_exited.connect(_on_body_exited)
	add_child(trigger_area)

func get_marker_color() -> Color:
	# Paleta cálida en latón/pergamino coherente con MapExit y el HUD VTT (sin aros neón ni competir con el anillo de selección)
	return Color(0.89, 0.84, 0.70, 0.42)

func _compute_travel_dir() -> int:
	var dy := destination.y - position.y
	if dy > 0.5:
		return 1
	if dy < -0.5:
		return -1
	return 0

func _format_world_label() -> String:
	var arrow := "↑ " if _travel_dir > 0 else ("↓ " if _travel_dir < 0 else "⇄ ")
	return arrow + "[T] " + prompt_label

func set_dm_highlighted(enabled: bool) -> void:
	_dm_highlighted = enabled

func _build_chevron_mesh(dir: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := float(dir)
	var pts := [
		# Brazo izquierdo y derecho de cheurón fino (^ / v)
		[Vector3(-0.13, -0.04 * s, 0.0), Vector3(-0.10, -0.08 * s, 0.0), Vector3(0.0, 0.025 * s, 0.0)],
		[Vector3(-0.13, -0.04 * s, 0.0), Vector3(0.0, 0.025 * s, 0.0), Vector3(0.0, 0.075 * s, 0.0)],
		[Vector3(0.13, -0.04 * s, 0.0), Vector3(0.0, 0.075 * s, 0.0), Vector3(0.0, 0.025 * s, 0.0)],
		[Vector3(0.13, -0.04 * s, 0.0), Vector3(0.0, 0.025 * s, 0.0), Vector3(0.10, -0.08 * s, 0.0)],
	]
	for tri in pts:
		for v in tri:
			st.set_normal(Vector3(0.0, 0.0, 1.0))
			st.add_vertex(v)
	return st.commit()

func build_visual_marker() -> void:
	var col := get_marker_color()
	_travel_dir = _compute_travel_dir()
	_ring_base_y = 0.08 if (position.y < -2.8 and position.y > -3.5) else 0.03

	# Indicador discreto de proximidad (oculto por defecto; nunca visible en Proyector)
	_indicator_root = Node3D.new()
	_indicator_root.name = "TransitionIndicator"
	_indicator_root.visible = false
	add_child(_indicator_root)

	marker_torus = MeshInstance3D.new()
	marker_torus.name = "VerticalMarker"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.37
	torus.outer_radius = 0.398
	torus.rings = 28
	torus.ring_segments = 6

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ring_mat.render_priority = 4
	_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.0)

	marker_torus.mesh = torus
	marker_torus.material_override = _ring_mat
	marker_torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker_torus.position = Vector3(0.0, _ring_base_y, 0.0)
	marker_torus.scale = Vector3(1.0, 0.10, 1.0)
	_indicator_root.add_child(marker_torus)

	if _travel_dir != 0:
		_chevron_mesh = MeshInstance3D.new()
		_chevron_mesh.name = "DirectionChevron"
		_chevron_mat = StandardMaterial3D.new()
		_chevron_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_chevron_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_chevron_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_chevron_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_chevron_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		_chevron_mat.no_depth_test = true
		_chevron_mat.render_priority = 6
		_chevron_mat.albedo_color = Color(0.98, 0.90, 0.68, 0.0)
		_chevron_mesh.mesh = _build_chevron_mesh(_travel_dir)
		_chevron_mesh.material_override = _chevron_mat
		_chevron_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_chevron_mesh.position = Vector3(0.0, _ring_base_y + 1.44, 0.0)
		_indicator_root.add_child(_chevron_mesh)

	_prompt_backdrop = Sprite3D.new()
	_prompt_backdrop.name = "TransitionPromptBackdrop"
	_prompt_backdrop.texture = _get_pill_backdrop_texture()
	_prompt_backdrop.fixed_size = true
	_prompt_backdrop.pixel_size = 0.00054
	_prompt_backdrop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_backdrop.no_depth_test = true
	_prompt_backdrop.shaded = false
	_prompt_backdrop.render_priority = 7
	_prompt_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prompt_backdrop.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_prompt_backdrop.position = Vector3(0.0, _ring_base_y + 1.72, 0.0)
	_indicator_root.add_child(_prompt_backdrop)

	_prompt_label_3d = Label3D.new()
	_prompt_label_3d.name = "TransitionPromptLabel"
	_prompt_label_3d.text = _format_world_label()
	_prompt_label_3d.font = ThemeKit.get_title_font()
	_prompt_label_3d.font_size = 28
	_prompt_label_3d.fixed_size = true
	_prompt_label_3d.pixel_size = 0.00054
	_prompt_label_3d.width = 520.0
	_prompt_label_3d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_label_3d.no_depth_test = true
	_prompt_label_3d.shaded = false
	_prompt_label_3d.render_priority = 9
	_prompt_label_3d.modulate = Color(1.0, 0.968, 0.878, 0.0)
	_prompt_label_3d.outline_modulate = Color(0.03, 0.06, 0.09, 0.0)
	_prompt_label_3d.outline_size = 6
	_prompt_label_3d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label_3d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label_3d.position = Vector3(0.0, _ring_base_y + 1.72, 0.0)
	_indicator_root.add_child(_prompt_label_3d)

func _get_vessel() -> Node3D:
	if not is_instance_valid(_cached_vessel) and is_inside_tree():
		_cached_vessel = get_tree().root.find_child("ShipVessel", true, false) as Node3D
	return _cached_vessel

func _get_inventory() -> Node:
	if not is_instance_valid(_cached_inv) and is_inside_tree():
		_cached_inv = get_tree().root.find_child("InventoryManager", true, false)
	return _cached_inv

func _get_role_ui() -> Node:
	if not is_instance_valid(_cached_role_ui) and is_inside_tree():
		_cached_role_ui = get_tree().root.find_child("VttRoleUi", true, false)
	return _cached_role_ui

func _can_show_indicator() -> bool:
	var ui := _get_role_ui()
	if ui:
		if str(ui.get("current_role")) == "projector":
			return false
		var prefs = ui.get("preferences")
		if prefs != null and "values" in prefs and prefs.values.has("showMovementHints"):
			if not bool(prefs.values["showMovementHints"]):
				return false
	return true

func _is_eligible_player(body: Node) -> bool:
	if not is_inside_tree() or not (body is PlayerToken):
		return false
	var tok := body as PlayerToken
	if not is_instance_valid(tok) or not tok.is_inside_tree():
		return false
	if not tok.is_active_player or tok.is_npc:
		return false
	if tok.in_boat and not allow_from_boat:
		return false
	if tok.in_boat and allow_from_boat:
		return tok.global_position.distance_to(global_position) <= maxf(trigger_radius, 5.5)
	var vessel := _get_vessel()
	var loc_y := vessel.to_local(tok.global_position).y if vessel else tok.global_position.y
	if require_water_or_below_y < 900.0:
		return tok.in_open_ocean or tok.in_water or loc_y <= require_water_or_below_y
	var my_loc_y := vessel.to_local(global_position).y if vessel else global_position.y
	if absf(loc_y - my_loc_y) > 2.0:
		return false
	return true

func _has_closer_rowboat(tok: PlayerToken) -> bool:
	if not tok or not is_inside_tree():
		return false
	var boat := get_tree().root.find_child("Rowboat", true, false) as Node3D
	if boat and boat.get("is_player_nearby") == true:
		var boat_dist := tok.global_position.distance_to(boat.global_position)
		var my_dist := tok.global_position.distance_to(global_position)
		if boat_dist + 0.15 < my_dist:
			return true
	return false

func _has_closer_transition(tok: PlayerToken) -> bool:
	if not tok or not is_inside_tree():
		return false
	var my_vis := is_visible_in_tree()
	var my_dist := tok.global_position.distance_squared_to(global_position)
	for node in get_tree().get_nodes_in_group("interactive_transitions"):
		if node == self or not (node is InteractiveTransition):
			continue
		var other := node as InteractiveTransition
		if not is_instance_valid(other) or not other.is_player_nearby or other.nearby_player != tok:
			continue
		var other_vis := other.is_visible_in_tree()
		if other_vis != my_vis:
			if other_vis:
				return true
			continue
		var other_dist := tok.global_position.distance_squared_to(other.global_position)
		if other_dist + 0.0025 < my_dist:
			return true
		if absf(other_dist - my_dist) <= 0.0025 and other.get_instance_id() < get_instance_id():
			return true
	return false

func _is_any_transition_prompt(text: String) -> bool:
	if text == "" or not is_inside_tree():
		return false
	for node in get_tree().get_nodes_in_group("interactive_transitions"):
		if node is InteractiveTransition and text == "[T] " + (node as InteractiveTransition).prompt_label:
			return true
	return false

func _update_indicator(delta: float, active_closest: bool) -> void:
	if not _indicator_root:
		return
	var want_show: bool = visual_marker and is_visible_in_tree() and (active_closest or _dm_highlighted) and _can_show_indicator()
	var target_alpha := 1.0 if want_show else 0.0
	if delta > 0.0:
		_indicator_alpha = move_toward(_indicator_alpha, target_alpha, delta * 8.0)
	else:
		_indicator_alpha = target_alpha
	if _indicator_alpha <= 0.001:
		_indicator_root.visible = false
		return
	_indicator_root.visible = true
	_anim_time += delta
	var a := _indicator_alpha
	var col := get_marker_color()
	if _ring_mat:
		_ring_mat.albedo_color = Color(col.r, col.g, col.b, col.a * a)
	if _chevron_mesh and _chevron_mat:
		_chevron_mesh.position.y = _ring_base_y + 1.44 + sin(_anim_time * 3.0) * 0.045 * float(_travel_dir)
		_chevron_mat.albedo_color = Color(0.98, 0.90, 0.68, 0.86 * a)
	if _prompt_label_3d:
		var lbl := _format_world_label()
		if _prompt_label_3d.text != lbl:
			_prompt_label_3d.text = lbl
		_prompt_label_3d.modulate = Color(1.0, 0.968, 0.878, a)
		_prompt_label_3d.outline_modulate = Color(0.03, 0.06, 0.09, 0.96 * a)
		if _prompt_backdrop:
			var char_n := float(lbl.length())
			var two_lines := char_n > 32.0
			var sx := clampf((minf(char_n, 33.0) * 14.5 + 38.0) / 256.0, 0.90, 2.22)
			var sy := 1.44 if two_lines else 0.86
			_prompt_backdrop.scale = Vector3(sx, sy, 1.0)
			_prompt_backdrop.modulate = Color(1.0, 1.0, 1.0, a)

func _sync_nearby_state(force_prompt: bool = false, delta: float = 0.0) -> void:
	var candidate: PlayerToken = null
	if trigger_area and is_inside_tree():
		for body in trigger_area.get_overlapping_bodies():
			if _is_eligible_player(body):
				candidate = body as PlayerToken
				break
	if candidate == null and allow_from_boat and is_inside_tree():
		for tok in get_tree().root.find_children("*", "CharacterBody3D", true, false):
			if tok is PlayerToken and _is_eligible_player(tok):
				candidate = tok as PlayerToken
				break
	nearby_player = candidate
	is_player_nearby = candidate != null
	var is_active_closest: bool = (
		is_player_nearby
		and not nearby_player.is_transitioning
		and not _has_closer_rowboat(nearby_player)
		and not _has_closer_transition(nearby_player)
	)
	_update_indicator(delta, is_active_closest)
	var inv := _get_inventory()
	if not inv:
		_was_prompt_active = is_active_closest
		return
	var prompt_str := "[T] " + prompt_label
	var cur_prompt := str(inv.prompt_text)
	if is_active_closest:
		if force_prompt or not _was_prompt_active or cur_prompt == "" or (cur_prompt != prompt_str and _is_any_transition_prompt(cur_prompt)):
			inv.show_prompt(prompt_str)
	elif _was_prompt_active and not is_active_closest:
		if cur_prompt == prompt_str:
			inv.hide_prompt()
	_was_prompt_active = is_active_closest

func _process(delta: float) -> void:
	_sync_nearby_state(false, delta)

func _on_body_entered(body: Node) -> void:
	if _is_eligible_player(body):
		_sync_nearby_state(true)

func _on_body_exited(_body: Node) -> void:
	_sync_nearby_state(false)

func execute_transition() -> void:
	if not nearby_player:
		print("[TRANSITION BLOCKED] nearby_player is null on ", name)
		return
	if nearby_player.is_transitioning:
		print("[TRANSITION BLOCKED] player is already transitioning on ", name)
		return

	var target_player: PlayerToken = nearby_player
	print("[TRANSITION START] ", name, " -> ", destination, " mode=", transition_mode)
	if target_player.in_boat and is_instance_valid(target_player.current_boat) and target_player.current_boat.has_method("disembark"):
		target_player.current_boat.call("disembark", target_player)
	target_player.is_transitioning = true
	_update_indicator(0.0, false)
	if target_player.collision:
		target_player.collision.disabled = true

	# Secuencia animada acorde al tipo de transición (escalar, nadar, caminar o interactuar)
	var trans_anim := "climb" if transition_mode == "climb" else ("swim" if transition_mode == "swim" else ("walk" if transition_mode == "stairs" else "interact"))
	var move_duration = 0.35 if transition_mode == "stairs" else 0.50
	target_player.play_action_animation(trans_anim, move_duration * 2.1)

	var inv = get_tree().root.find_child("InventoryManager", true, false)
	if inv:
		if destination.y < -4.15 and not target_player.is_torch_lit:
			inv.show_notification("🌊 Bodega sumergida C9: oscuridad total sin fuente de luz. Busca bolsas de aire en la escalera P15 o bajo P14.")
		else:
			inv.show_notification("Acceso: " + prompt_label)
		inv.hide_prompt()

	var start_pos = target_player.position
	var mid_y = max(start_pos.y, destination.y) + (0.6 if transition_mode == "stairs" else 0.8)
	var mid_pos = Vector3(
		lerp(start_pos.x, destination.x, 0.5),
		mid_y,
		lerp(start_pos.z, destination.z, 0.5)
	)

	var mast_rigging: Node3D = null
	var orig_mast_rot := Vector3.ZERO
	if transition_mode == "climb":
		mast_rigging = get_tree().root.find_child("MainMastRigging", true, false) as Node3D
		if mast_rigging:
			orig_mast_rot = mast_rigging.rotation_degrees

	# Desplazamiento cinematográfico en arco con Tween
	var tw = create_tween()
	tw.set_parallel(false)
	tw.tween_property(target_player, "position", mid_pos, move_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(target_player, "position", destination, move_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	# Balanceo progresivo sutil del mástil en ascenso/descenso sin sacudir la cámara
	if mast_rigging:
		var sway_tw := create_tween()
		sway_tw.tween_method(func(progress: float) -> void:
			if not is_instance_valid(mast_rigging):
				return
			var p_y := clampf(target_player.position.y / 15.0, 0.0, 1.0)
			var env := sin(progress * PI) * lerpf(0.20, 1.0, p_y)
			var sway_x := sin(progress * TAU * 1.5) * 1.15 * env
			var sway_z := cos(progress * TAU * 1.5) * 0.95 * env
			mast_rigging.rotation_degrees = orig_mast_rot + Vector3(sway_x, 0.0, sway_z)
		, 0.0, 1.0, move_duration * 2.0)

	tw.finished.connect(func():
		if is_instance_valid(mast_rigging):
			mast_rigging.rotation_degrees = orig_mast_rot
		if is_instance_valid(target_player):
			target_player.position = destination
			target_player.velocity = Vector3.ZERO
			var is_swim_dest := (transition_mode == "swim")
			target_player.in_water = is_swim_dest
			target_player.in_open_ocean = is_swim_dest and (destination.x < -30.5 or absf(destination.z) > 10.5)
			target_player.in_shallow_water = false
			if target_player.collision:
				target_player.collision.disabled = false
			target_player.is_transitioning = false
			target_player.play_action_animation("swim" if is_swim_dest else "idle")
			if board_nearby_boat_on_arrive:
				var boat := get_tree().root.find_child("Rowboat", true, false) as Node3D
				if is_instance_valid(boat) and boat.has_method("board") and boat.global_position.distance_to(target_player.global_position) <= 6.5:
					boat.call("board", target_player)

		# Actualización inmediata de foco de cámara
		var cam = get_tree().root.find_child("TacticalCamera", true, false) as TacticalCamera
		if cam and cam.target == target_player:
			var zone := cam.detect_wreck_zone(target_player.global_position)
			cam.set_interior_cutout(cam.is_interior_zone(zone), 10.0, zone)
			cam.target_focus = cam.calculate_zone_follow_target(target_player.global_position, zone)

		# Actualización de mamparos / recorte de techos (sin bloquear el seguimiento automático posterior)
		var cutout = get_tree().root.find_child("RoofCutout", true, false)
		if cutout:
			cutout.set("lock_override_mode", false)
			if destination.y < -4.5 and cutout.has_method("set_interior_mode"):
				cutout.call("set_interior_mode", "lower_c9_hold", false)
			elif destination.x < -30.5 and cutout.has_method("set_interior_mode"):
				cutout.call("set_interior_mode", "exterior", false)
			elif cutout.has_method("check_exit_to_exterior"):
				cutout.check_exit_to_exterior()

		print("[TRANSITION FINISHED] ", name, " arrived at ", destination)
		emit_signal("transitioned", destination)
	)

func _unhandled_input(event: InputEvent) -> void:
	if is_player_nearby and nearby_player and not nearby_player.is_transitioning and (not nearby_player.in_boat or allow_from_boat):
		if event is InputEventKey and event.is_pressed() and not event.is_echo() and not event.ctrl_pressed and not event.alt_pressed:
			if event.keycode == KEY_T and (allow_from_boat or not _has_closer_rowboat(nearby_player)) and not _has_closer_transition(nearby_player):
				execute_transition()
				get_viewport().set_input_as_handled()
