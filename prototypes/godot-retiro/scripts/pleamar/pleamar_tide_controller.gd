class_name PleamarTideController
extends Node

## Sistema de Mareas (Toggle DM) para Las Cuevas de Pleamar:
## - Bajamar ("low"): nivel del agua a 0,00 m (-3,0 m respecto a Pleamar).
##   Descubre las pasarelas laterales de basalto de 1,5 m (+0,55 m) y el pie de ambas escaleras naturales.
##   Profundidad en el centro de B1: 4,50 m.
## - Pleamar ("high"): sube el nivel del agua +3,00 m (hasta +3,00 m).
##   Inunda por completo B1 (7,50 m en el centro) y sumerge las pasarelas laterales bajo 2,45 m de agua
##   hasta los peldaños de entrada a B2 (+3,25 m); acceso únicamente nadando o en bote.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

signal tide_changed(is_high_tide: bool, water_level_y: float, tide_id: String)

var cave_builder: Node = null
var grid_overlay: Node = null
var npcs_builder: Node = null
var party_tokens: Array[Node3D] = []

var is_high_tide: bool = false
var current_tide_id: String = "low"
var current_water_y: float = PleamarStruct.ELEV_TIDE_LOW
var target_water_y: float = PleamarStruct.ELEV_TIDE_LOW

var _animating: bool = false
var _syncing_mt: bool = false
var _initialized: bool = false

func setup(builder: Node, grid: Node, tokens: Array[Node3D]) -> void:
	cave_builder = builder
	grid_overlay = grid
	party_tokens = tokens
	_initialized = false

	var mt := get_node_or_null("/root/MapTransition")
	if mt:
		if mt.has_signal("tide_state_changed"):
			var cb := Callable(self, "_on_external_mt_tide_changed")
			if not mt.is_connected("tide_state_changed", cb):
				mt.connect("tide_state_changed", cb)
		var init_tide := str(mt.get("tide_state")).strip_edges().to_lower()
		set_tide(init_tide == "high", true)
	else:
		set_tide(false, true)

func toggle_tide(instant: bool = false) -> void:
	set_tide(not is_high_tide, instant)

func set_tide(high_tide: bool, instant: bool = false) -> void:
	var changed := (not _initialized) or (is_high_tide != high_tide)
	_initialized = true
	is_high_tide = high_tide
	current_tide_id = "high" if high_tide else "low"
	target_water_y = PleamarStruct.ELEV_TIDE_HIGH if high_tide else PleamarStruct.ELEV_TIDE_LOW

	if instant or not is_inside_tree():
		_animating = false
		current_water_y = target_water_y
		_apply_water_height(current_water_y)
	elif changed:
		_animating = true

	if changed:
		if not _animating:
			_adapt_tokens_in_tidal_zone(high_tide)
		if is_instance_valid(grid_overlay) and grid_overlay.has_method("rebuild_for_tide"):
			grid_overlay.call("rebuild_for_tide", is_high_tide)

	if not _syncing_mt:
		var mt := get_node_or_null("/root/MapTransition")
		if mt and str(mt.get("tide_state")) != current_tide_id:
			_syncing_mt = true
			if mt.has_method("set_tide_state"):
				mt.call("set_tide_state", current_tide_id)
			else:
				mt.set("tide_state", current_tide_id)
			_syncing_mt = false

	tide_changed.emit(is_high_tide, target_water_y, current_tide_id)

func _process(delta: float) -> void:
	if not _animating:
		return
	current_water_y = move_toward(current_water_y, target_water_y, 3.8 * delta)
	_apply_water_height(current_water_y)
	_adapt_tokens_in_tidal_zone(is_high_tide)
	if is_equal_approx(current_water_y, target_water_y):
		current_water_y = target_water_y
		_apply_water_height(current_water_y)
		_animating = false

func set_npcs_builder(npcs: Node) -> void:
	npcs_builder = npcs
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("apply_sea_level_y"):
		npcs_builder.call("apply_sea_level_y", current_water_y)

func _apply_water_height(y_val: float) -> void:
	if is_instance_valid(cave_builder) and cave_builder.has_method("apply_sea_level_y"):
		cave_builder.call("apply_sea_level_y", y_val)
	if is_instance_valid(npcs_builder) and npcs_builder.has_method("apply_sea_level_y"):
		npcs_builder.call("apply_sea_level_y", y_val)

func _adapt_tokens_in_tidal_zone(high_tide: bool) -> void:
	for tok in party_tokens:
		if not is_instance_valid(tok):
			continue
		var cell := PleamarStruct.world_to_cell(tok.global_position)
		var kind := PleamarStruct.get_cell_kind(cell.x, cell.y)
		if kind in [PleamarStruct.CellKind.TIDAL_WALKWAY, PleamarStruct.CellKind.B1_CHANNEL, PleamarStruct.CellKind.OPEN_SEA]:
			if tok.has_meta("rowboat_pose") or tok.has_meta("prop_seat_pos") or tok.has_meta("_jump_plan"): continue
			if tok is PlayerToken and (tok.is_jumping or tok.is_transitioning or tok.aquatic.wants_dive): continue
			var surface := current_water_y - 0.45
			if kind == PleamarStruct.CellKind.TIDAL_WALKWAY:
				surface = maxf(surface,PleamarStruct.get_floor_height_at_cell(cell.x, cell.y)+0.05)
			if high_tide:
				tok.global_position.y = maxf(tok.global_position.y,surface)
			elif tok.global_position.y > surface or kind == PleamarStruct.CellKind.TIDAL_WALKWAY:
				tok.global_position.y = surface

func _on_external_mt_tide_changed(new_tide: String) -> void:
	if _syncing_mt:
		return
	var norm := new_tide.strip_edges().to_lower()
	var want_high := (norm == "high")
	if want_high != is_high_tide:
		_syncing_mt = true
		set_tide(want_high, false)
		_syncing_mt = false

func get_tide_delta_meters() -> float:
	return PleamarStruct.ELEV_TIDE_HIGH - PleamarStruct.ELEV_TIDE_LOW

func get_b1_center_depth_meters() -> float:
	return target_water_y - PleamarStruct.ELEV_SEABED_DEEP

func get_walkway_submersion_meters() -> float:
	return maxf(0.0, target_water_y - PleamarStruct.ELEV_WALKWAY_SUBMERGED)

func get_status_summary_es() -> String:
	if is_high_tide:
		return "PLEAMAR (+3,0 m · B1 inundado: 7,5 m centro / 2,45 m pasarelas · Solo nado/bote)"
	return "BAJAMAR (0,0 m · Pasarelas de basalto de 1,5 m y escaleras al descubierto)"
