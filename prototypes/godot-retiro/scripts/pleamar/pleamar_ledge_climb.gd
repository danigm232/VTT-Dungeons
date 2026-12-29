class_name PleamarLedgeClimb
extends Node

## Acción modular de escalada/salida del agua al bordillo o piedra para cada jugador
## en Las Cuevas de Pleamar (Mía, Trinity, Mike).
## - Detecta automáticamente para cada personaje el bordillo, pasarela de basalto,
##   escalera natural o roca más cercana alcanzable desde el agua (o desde un desnivel bajo).
## - Funciona tanto en Bajamar (pasarelas de 1,5 m y escaleras) como en Pleamar (umbral B2 y rocas).
## - Ejecuta un arco de subida suave y seguro con verificación física por raycast (cero atascos).

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

signal climb_started(token: Node3D, label: String, target_pos: Vector3)
signal climb_finished(token: Node3D, final_pos: Vector3)
signal jump_started(token: Node3D, label: String, target_pos: Vector3)
signal jump_finished(token: Node3D, final_pos: Vector3)

const MAX_SEARCH_RADIUS_CELLS: int = 3 # ~4,5 m desde el centro de la casilla actual
const MAX_CLIMB_HEIGHT_M: float = 4.2
const MIN_CLIMB_HEIGHT_M: float = 0.20
const CLIMB_DURATION_S: float = 0.42
const JUMP_DURATION_S: float = 0.46

var tide_controller: Node = null
var vtt_ui: Node = null
var party_tokens: Array[Node3D] = []
var active_token: Node3D = null
var ramp_damaged: bool = false
var ramp_rope_anchored: bool = false

# Estado de animación por token (instance_id -> Dictionary)
var _active_climbs: Dictionary = {}
# Última oportunidad válida por token (instance_id -> Dictionary)
var _targets_by_token: Dictionary = {}
var _jump_targets_by_token: Dictionary = {}

# UI ligera de acción (visible en Jugador y DM; estrictamente oculta en Proyector)
var ui_layer: CanvasLayer
var action_panel: PanelContainer
var action_btn: Button
var _hidden_by_cli: bool = false

func setup(tide_ctrl: Node, ui: Node, tokens: Array[Node3D], active_tok: Node3D, hide_ui: bool = false) -> void:
	tide_controller = tide_ctrl
	vtt_ui = ui
	party_tokens = tokens
	active_token = active_tok
	_hidden_by_cli = hide_ui
	_build_ui()
	_refresh_targets()
	_sync_ui()

func set_active_token(tok: Node3D) -> void:
	active_token = tok
	_refresh_targets()
	_sync_ui()

func set_ramp_damaged(damaged: bool) -> void:
	ramp_damaged = damaged
	if not damaged:
		ramp_rope_anchored = false
	_refresh_targets()
	_sync_ui()

func set_ramp_rope_anchored(anchored: bool) -> void:
	ramp_rope_anchored = anchored
	_refresh_targets()
	_sync_ui()

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "PleamarLedgeClimbLayer"
	ui_layer.layer = 126
	add_child(ui_layer)

	action_panel = PanelContainer.new()
	action_panel.name = "LedgeClimbActionPanel"
	action_panel.add_theme_stylebox_override(
		"panel",
		ThemeKit.make_panel_style(Color(0.06, 0.09, 0.12, 0.94), ThemeKit.COL_GOLD, 12, 10, 8)
	)
	action_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_panel.offset_left = -165
	action_panel.offset_right = 165
	action_panel.offset_top = -152
	action_panel.offset_bottom = -104
	ui_layer.add_child(action_panel)

	action_btn = Button.new()
	action_btn.name = "BtnClimbLedge"
	action_btn.text = "Subir al bordillo [T]"
	ThemeKit.style_button(action_btn, "gold_solid", 8, 16, 7)
	action_btn.add_theme_font_size_override("font_size", 14)
	action_btn.pressed.connect(func(): try_climb_token(active_token))
	action_panel.add_child(action_btn)
	action_panel.visible = false

func _physics_process(delta: float) -> void:
	_step_active_climbs(delta)
	_refresh_targets()
	_sync_ui()

func _unhandled_input(event: InputEvent) -> void:
	if _active_climbs.has(active_token.get_instance_id()) if is_instance_valid(active_token) else false:
		return
	var Prefs = preload("res://player/player_preferences.gd")
	if Prefs.is_capturing_key():
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var ek := event as InputEventKey
		if ek.ctrl_pressed or ek.alt_pressed or ek.meta_pressed:
			return
		var kc := ek.keycode
		if kc in [KEY_SPACE, KEY_J]:
			if is_instance_valid(active_token) and can_jump_token(active_token):
				if try_jump_token(active_token):
					get_viewport().set_input_as_handled()
					return
		if kc in [KEY_T, KEY_C, KEY_SPACE]:
			if is_instance_valid(active_token) and can_jump_token(active_token):
				if try_jump_token(active_token):
					get_viewport().set_input_as_handled()
					return
			if is_instance_valid(active_token) and can_climb_token(active_token):
				if try_climb_token(active_token):
					get_viewport().set_input_as_handled()

func can_jump_token(tok: Node3D) -> bool:
	if not is_instance_valid(tok):
		return false
	if _active_climbs.has(tok.get_instance_id()):
		return false
	return not find_jump_target_for_token(tok).is_empty()

func get_jump_target_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok):
		return {}
	return _jump_targets_by_token.get(tok.get_instance_id(), find_jump_target_for_token(tok))

func get_contextual_action_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok):
		return {}
	var tid := tok.get_instance_id()
	if _active_climbs.has(tid):
		return {}
	var jt: Dictionary = _jump_targets_by_token.get(tid, find_jump_target_for_token(tok))
	if not jt.is_empty():
		return {
			"verb": "Saltar",
			"kind": "jump",
			"detail": str(jt.get("label", "Saltar la brecha rocosa")),
			"target": jt,
		}
	var ct: Dictionary = _targets_by_token.get(tid, find_climb_target_for_token(tok))
	if not ct.is_empty():
		return {
			"verb": "Trepar",
			"kind": "climb",
			"detail": str(ct.get("label", "Subir al bordillo")),
			"target": ct,
		}
	return {}

func trigger_contextual_action(tok: Node3D) -> bool:
	if not is_instance_valid(tok):
		return false
	if can_jump_token(tok):
		return try_jump_token(tok)
	if can_climb_token(tok):
		return try_climb_token(tok)
	return false

func find_jump_target_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok) or not tok.is_inside_tree():
		return {}
	var pos := tok.global_position
	var high_tide := _is_high_tide()
	# Zona de la rampa rocosa B1 <-> B2 (cd3723ea):
	# - Desde la rampa B1 (y < 2.70, col 39.8..44.4, row 27.3..30.5) -> saltar hacia arriba a B2 Inferior (y = 3.25)
	# - Desde el borde sur de B2 Inferior (y >= 2.75, col 39.8..44.4, row 25.5..27.3) -> saltar hacia abajo a la rampa B1
	var cell_f := Vector2(pos.x / PleamarStruct.TILE_METERS + float(PleamarStruct.COL_OFFSET) - 0.5, pos.z / PleamarStruct.TILE_METERS + float(PleamarStruct.ROW_OFFSET) - 0.5)
	if cell_f.x < 39.5 or cell_f.x > 44.6:
		return {}

	var going_up := (not high_tide) and pos.y >= 0.40 and pos.y < 2.72 and cell_f.y >= 27.35 and cell_f.y <= 30.25
	var going_down := (not high_tide) and pos.y >= 2.75 and pos.y <= 3.90 and cell_f.y >= 25.55 and cell_f.y <= 27.35
	if not going_up and not going_down:
		return {}

	var target_col := clampf(cell_f.x, 40.8, 43.2)
	var target_row := 26.25 if going_up else 28.45
	var est_wp := PleamarStruct.cell_to_world(target_col, target_row, 0.0)

	var space := tok.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for pt in party_tokens:
		if is_instance_valid(pt) and pt is CollisionObject3D:
			exclude.append((pt as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(est_wp.x, 7.5, est_wp.z),
		Vector3(est_wp.x, -1.0, est_wp.z)
	)
	q.exclude = exclude
	var hit := space.intersect_ray(q)
	if hit.is_empty() or float(hit.normal.y) < 0.58:
		return {}
	var land_y := float(hit.position.y)
	if going_up and land_y < 2.95:
		return {}
	if going_down and (land_y < 0.70 or land_y > 2.35):
		return {}

	var end_pos := Vector3(est_wp.x, land_y + 0.06, est_wp.z)
	var eff_dist := Vector2(end_pos.x - pos.x, end_pos.z - pos.z).length()
	var jump_lbl := "Saltar la rampa hacia B2" if going_up else "Saltar de vuelta a la rampa de B1"
	if ramp_damaged and not ramp_rope_anchored:
		eff_dist += 1.40
		jump_lbl = "Saltar brecha derrumbada hacia B2 (FUE≥12 o Anclar cuerda)" if going_up else "Saltar brecha derrumbada a B1"
	elif ramp_damaged and ramp_rope_anchored:
		jump_lbl = "Cruzar rampa con cuerda anclada hacia B2" if going_up else "Bajar por cuerda anclada a B1"
	return {
		"pos": end_pos,
		"label": jump_lbl,
		"direction": "up" if going_up else "down",
		"distance": eff_dist,
		"requires_athletics": ramp_damaged and (not ramp_rope_anchored) and going_up,
	}

func try_jump_token(tok: Node3D) -> bool:
	if not is_instance_valid(tok):
		return false
	var tid := tok.get_instance_id()
	if _active_climbs.has(tid):
		return false
	var target := find_jump_target_for_token(tok)
	if target.is_empty():
		return false
	if bool(target.get("requires_athletics", false)):
		# María / Trinity (FUE 8) no alcanza la brecha ensanchada hacia arriba sin cuerda anclada
		var nm := str(tok.name)
		if nm.contains("Rogue"):
			if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
				vtt_ui.call("notify_mesa", "La rampa está derrumbada (+1,4 m de brecha): Trinity (FUE 8) necesita usar 'Anclar' cuerda y pitón o ayuda de un compañero.")
			return false

	var start_pos := tok.global_position
	var end_pos: Vector3 = target["pos"]
	var label := str(target["label"])
	var heading := Vector3(end_pos.x - start_pos.x, 0.0, end_pos.z - start_pos.z)
	if heading.length_squared() > 0.01 and tok.has_method("face_world_direction"):
		tok.call("face_world_direction", heading)
	if tok.has_method("play_action_animation"):
		tok.call("play_action_animation", "jump")

	if "is_transitioning" in tok:
		tok.set("is_transitioning", true)
	if "velocity" in tok:
		tok.set("velocity", Vector3.ZERO)

	_active_climbs[tid] = {
		"token": tok,
		"start": start_pos,
		"end": end_pos,
		"t": 0.0,
		"duration": JUMP_DURATION_S,
		"peak_y": maxf(start_pos.y, end_pos.y) + 1.18,
		"label": label,
		"is_jump": true,
	}

	var actor_name: String = str(tok.get("token_name")) if "token_name" in tok else str(tok.name)
	if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		vtt_ui.call("notify_mesa", "%s salta la brecha rocosa (%s)." % [actor_name, label])
	jump_started.emit(tok, label, end_pos)
	climb_started.emit(tok, label, end_pos)
	return true

func can_climb_token(tok: Node3D) -> bool:
	if not is_instance_valid(tok):
		return false
	if _active_climbs.has(tok.get_instance_id()):
		return false
	var target := find_climb_target_for_token(tok)
	return not target.is_empty()

func get_climb_target_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok):
		return {}
	return _targets_by_token.get(tok.get_instance_id(), find_climb_target_for_token(tok))

func try_climb_token(tok: Node3D) -> bool:
	if not is_instance_valid(tok):
		return false
	var tid := tok.get_instance_id()
	if _active_climbs.has(tid):
		return false
	var target := find_climb_target_for_token(tok)
	if target.is_empty():
		return false

	var start_pos := tok.global_position
	var end_pos: Vector3 = target["pos"]
	var label := str(target["label"])
	var heading := Vector3(end_pos.x - start_pos.x, 0.0, end_pos.z - start_pos.z)
	if heading.length_squared() > 0.01 and tok.has_method("face_world_direction"):
		tok.call("face_world_direction", heading)

	# Evitar que _physics_process de PlayerToken empuje de vuelta al agua durante el arco de escalada
	if "is_transitioning" in tok:
		tok.set("is_transitioning", true)
	if "velocity" in tok:
		tok.set("velocity", Vector3.ZERO)

	_active_climbs[tid] = {
		"token": tok,
		"start": start_pos,
		"end": end_pos,
		"t": 0.0,
		"duration": CLIMB_DURATION_S,
		"peak_y": maxf(start_pos.y, end_pos.y) + 0.85,
		"label": label,
	}

	var actor_name: String = str(tok.get("token_name")) if "token_name" in tok else str(tok.name)
	if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		vtt_ui.call("notify_mesa", "%s: %s." % [actor_name, label])
	climb_started.emit(tok, label, end_pos)
	return true

func _step_active_climbs(delta: float) -> void:
	if _active_climbs.is_empty():
		return
	var done_ids: Array = []
	for tid in _active_climbs.keys():
		var st: Dictionary = _active_climbs[tid]
		var tok := st["token"] as Node3D
		if not is_instance_valid(tok):
			done_ids.append(tid)
			continue
		var t: float = minf(1.0, float(st["t"]) + delta / float(st["duration"]))
		st["t"] = t
		var ease_t := t * t * (3.0 - 2.0 * t)
		var p0: Vector3 = st["start"]
		var p1: Vector3 = st["end"]
		var peak_y: float = float(st["peak_y"])
		var pos := p0.lerp(p1, ease_t)
		# Arco parabólico natural sobre el borde de la piedra
		pos.y = lerpf(p0.y, p1.y, ease_t) + sin(t * PI) * maxf(0.25, peak_y - maxf(p0.y, p1.y))
		tok.global_position = pos
		if "velocity" in tok:
			tok.set("velocity", Vector3.ZERO)
		if t >= 1.0:
			tok.global_position = p1
			if "is_transitioning" in tok:
				tok.set("is_transitioning", false)
			if "in_water" in tok:
				tok.set("in_water", false)
			if "in_deep_water" in tok:
				tok.set("in_deep_water", false)
			if "in_shallow_water" in tok:
				tok.set("in_shallow_water", false)
			if "velocity" in tok:
				tok.set("velocity", Vector3.ZERO)
			done_ids.append(tid)
			if bool(st.get("is_jump", false)):
				jump_finished.emit(tok, p1)
			climb_finished.emit(tok, p1)
	for tid in done_ids:
		_active_climbs.erase(tid)

func _refresh_targets() -> void:
	_targets_by_token.clear()
	_jump_targets_by_token.clear()
	for tok in party_tokens:
		if not is_instance_valid(tok):
			continue
		var tid := tok.get_instance_id()
		if _active_climbs.has(tid):
			continue
		var jtarget := find_jump_target_for_token(tok)
		if not jtarget.is_empty():
			_jump_targets_by_token[tid] = jtarget
		var target := find_climb_target_for_token(tok)
		if not target.is_empty():
			_targets_by_token[tid] = target

func _is_high_tide() -> bool:
	if is_instance_valid(tide_controller):
		return bool(tide_controller.get("is_high_tide"))
	return false

func _get_sea_y() -> float:
	if is_instance_valid(tide_controller):
		return float(tide_controller.get("current_water_y"))
	return PleamarStruct.ELEV_TIDE_LOW

func find_climb_target_for_token(tok: Node3D) -> Dictionary:
	if not is_instance_valid(tok) or not tok.is_inside_tree():
		return {}
	var pos := tok.global_position
	var high_tide := _is_high_tide()
	var sea_y := _get_sea_y()

	var tok_in_water := bool(tok.get("in_water")) if "in_water" in tok else false
	var tok_deep := bool(tok.get("in_deep_water")) if "in_deep_water" in tok else false
	var cur_cell := PleamarStruct.world_to_cell(pos)
	var cur_kind := PleamarStruct.get_cell_kind(cur_cell.x, cur_cell.y)
	var in_water_cell := cur_kind in [
		PleamarStruct.CellKind.OPEN_SEA,
		PleamarStruct.CellKind.B1_CHANNEL,
		PleamarStruct.CellKind.B2_LOWER_POND,
		PleamarStruct.CellKind.B2_UPPER_POND,
	] or (cur_kind == PleamarStruct.CellKind.TIDAL_WALKWAY and high_tide)
	var near_sea_level := pos.y <= sea_y + 0.35

	# Mostrar la acción cuando el jugador esté en el agua o claramente por debajo de un bordillo
	var actively_in_water := tok_in_water or tok_deep or (in_water_cell and near_sea_level)
	if not actively_in_water:
		return {}

	var space := tok.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for pt in party_tokens:
		if is_instance_valid(pt) and pt is CollisionObject3D:
			exclude.append((pt as CollisionObject3D).get_rid())

	var best := {}
	var best_score := INF

	var search_r := MAX_SEARCH_RADIUS_CELLS + (1 if high_tide else 0)
	var max_horiz := 5.75 if high_tide else 4.8

	for dr in range(-search_r, search_r + 1):
		for dc in range(-search_r, search_r + 1):
			var c := cur_cell.x + dc
			var r := cur_cell.y + dr
			var kind := PleamarStruct.get_cell_kind(c, r)
			var candidate_label := ""
			var priority_bias := 0.0

			if kind == PleamarStruct.CellKind.TIDAL_WALKWAY and not high_tide:
				candidate_label = "Subir al bordillo de basalto"
				priority_bias = 0.0
			elif kind in [PleamarStruct.CellKind.B1_TO_B2_STAIR, PleamarStruct.CellKind.CLIFF_STAIR_W, PleamarStruct.CellKind.CLIFF_STAIR_E, PleamarStruct.CellKind.B2_EAST_STAIR]:
				var h_est := PleamarStruct.get_floor_height_at_cell(c, r)
				if high_tide and h_est < PleamarStruct.ELEV_TIDE_HIGH + 0.05:
					continue
				candidate_label = "Subir por la escalera de piedra"
				priority_bias = -0.35
			elif kind in [PleamarStruct.CellKind.B2_LOWER_FLOOR, PleamarStruct.CellKind.B2_UPPER_FLOOR, PleamarStruct.CellKind.TUNNEL_FLOOR, PleamarStruct.CellKind.B3_FLOOR, PleamarStruct.CellKind.B4_FLOOR, PleamarStruct.CellKind.B5_FLOOR, PleamarStruct.CellKind.B6_FLOOR]:
				candidate_label = "Subir al borde de la cueva"
				priority_bias = 0.1
			elif kind == PleamarStruct.CellKind.SEA_STACK:
				candidate_label = "Escalar a la piedra"
				priority_bias = 0.85
			else:
				continue

			var wp := PleamarStruct.cell_to_world(float(c), float(r), 0.0)
			var horiz_dist := Vector2(wp.x - pos.x, wp.z - pos.z).length()
			if horiz_dist > max_horiz:
				continue

			# Comprobación física real de la parte superior seca del bordillo o piedra
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(wp.x, maxf(pos.y, sea_y) + 6.5, wp.z),
				Vector3(wp.x, maxf(pos.y, sea_y) - 0.5, wp.z)
			)
			q.exclude = exclude
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			if float(hit.normal.y) < 0.62:
				continue
			var land_y := float(hit.position.y)
			# El destino debe quedar seco por encima del nivel del agua actual
			if land_y < sea_y + 0.18:
				continue
			var climb_dy := land_y - pos.y
			if climb_dy < MIN_CLIMB_HEIGHT_M or climb_dy > MAX_CLIMB_HEIGHT_M:
				continue

			var score := horiz_dist + absf(climb_dy) * 0.45 + priority_bias
			if score < best_score:
				best_score = score
				best = {
					"pos": Vector3(wp.x, land_y + 0.06, wp.z),
					"cell": Vector2i(c, r),
					"kind": kind,
					"label": candidate_label,
					"distance": horiz_dist,
					"climb_dy": climb_dy,
				}
	return best

func _sync_ui() -> void:
	# La barra flotante central queda sustituida por el botón contextual unificado de una palabra junto a Acciones (85385df9, 3cfcf5eb)
	if is_instance_valid(action_panel):
		action_panel.visible = false
