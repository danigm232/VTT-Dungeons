class_name PleamarPoisonController
extends Node

## Dinámica canónica de gases volcánicos y envenenamiento de Las Cuevas de Pleamar (Cap. 2 · PDF pág. 17):
## - Mientras el respiradero de la zona B6 permanezca bloqueado por el cristal naranja:
##   * Olor a azufre gradual por zona: sutil (B1–B3), intenso (B4–B5), vapores tóxicos densos (B6).
##   * Si los personajes hacen un DESCANSO LARGO dentro de las cuevas (B1–B6), cada personaje dentro
##     debe superar una Tirada de Salvación de Constitución con CD 13 o queda ENVENENADO ("envenenada").
##   * Mia (Enana · Resistencia enana) tira con ventaja en salvaciones contra veneno.
## - Curación canónica del estado Envenenado:
##   * Lanzar el conjuro "Restablecimiento menor" (Lesser Restoration).
##   * Realizar un descanso largo al aire libre (exterior de las cuevas).
## - Al abrir el respiradero de B6 (destruir el cristal naranja), los gases se disipan y cesa el peligro.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const ThemeKit = preload("res://scripts/vtt_ui_theme.gd")

signal poison_state_changed(poisoned_ids: Array[String], vent_opened: bool)
signal long_rest_resolved(report: Dictionary)

const POISON_SAVE_DC: int = 13
const CONDITION_ID: String = "envenenada"

var vtt_ui: Node = null
var phase2_art: Node = null
var party: Array[Node3D] = []
var active_token: Node3D = null
var vent_opened: bool = false
var hide_ui: bool = false

var _poisoned_actor_ids: Array[String] = []
var _last_zone_id: String = ""
var _last_role_id: String = ""
var _hud_layer: CanvasLayer = null
var _status_panel: PanelContainer = null
var _status_lbl: Label = null
var _detail_lbl: Label = null
var _rest_dialog: PanelContainer = null
var _rest_roll_inputs: Dictionary = {} # actor_id -> SpinBox
var _rng := RandomNumberGenerator.new()

func setup(owner_ui: Node, art_node: Node, party_tokens: Array[Node3D], active_tok: Node3D, ui_hidden: bool = false) -> void:
	vtt_ui = owner_ui
	phase2_art = art_node
	party = party_tokens
	active_token = active_tok
	hide_ui = ui_hidden
	_rng.randomize()
	_build_hud()
	_refresh_hud()

func set_active_token(tok: Node3D) -> void:
	active_token = tok
	_refresh_hud()

func get_sulfur_level_for_zone(zone_id: String) -> int:
	if vent_opened:
		return 0
	match zone_id:
		"b6":
			return 3
		"b4", "b5":
			return 2
		"b1", "b2", "b2_lower", "b2_upper", "b3":
			return 1
		_:
			return 0

func get_sulfur_description_es(zone_id: String) -> String:
	if vent_opened:
		return "Aire limpio (respiradero B6 abierto)"
	match get_sulfur_level_for_zone(zone_id):
		3:
			return "B6 · Vapores sulfúricos tóxicos (Descanso largo: Salv. CON CD 13)"
		2:
			return "Olor intenso a azufre cerca de B6 (Descanso largo: Salv. CON CD 13)"
		1:
			return "Olor sutil a azufre en las cuevas (Descanso largo: Salv. CON CD 13)"
		_:
			return "Exterior · Aire marino limpio (curación en descanso largo)"

func get_poisoned_actor_ids() -> Array[String]:
	return _poisoned_actor_ids.duplicate()

func is_actor_poisoned(actor_id: String) -> bool:
	return _poisoned_actor_ids.has(actor_id)

func _resolve_actor_id_for_token(tok: Node3D) -> String:
	if not is_instance_valid(tok):
		return ""
	var cid := str(tok.get_meta("combat_id", ""))
	if not cid.is_empty():
		return cid
	var low := str(tok.get("token_name")).to_lower() if tok.get("token_name") != null else tok.name.to_lower()
	if low.contains("mia") or low.contains("cleric"):
		return "mia"
	if low.contains("trinity") or low.contains("maria") or low.contains("rogue"):
		return "maria"
	if low.contains("mike") or low.contains("wizard"):
		return "mike"
	return low

func _get_actor_display_name(actor_id: String) -> String:
	if is_instance_valid(vtt_ui) and vtt_ui.get("actors") is Array:
		for a in vtt_ui.actors:
			if str(a.get("id", "")) == actor_id:
				return str(a.get("name", actor_id.capitalize()))
	match actor_id:
		"mia": return "Mia"
		"maria": return "Trinity"
		"mike": return "Mike"
		_: return actor_id.capitalize()

func _get_con_save_bonus(actor_id: String) -> int:
	if is_instance_valid(vtt_ui):
		if vtt_ui.get("combat_controller") and vtt_ui.combat_controller.get("rules"):
			var r_actor: Dictionary = vtt_ui.combat_controller.rules.actors.get(actor_id, {})
			if not r_actor.is_empty():
				var saves: Dictionary = r_actor.get("saves", {})
				if saves.has("con"):
					return int(saves["con"])
				var ab: Dictionary = r_actor.get("abilities", {})
				if ab.has("CON"):
					return floori(float(int(ab["CON"]) - 10) / 2.0)
		if vtt_ui.get("actors") is Array:
			for a in vtt_ui.actors:
				if str(a.get("id", "")) == actor_id:
					var ab2: Dictionary = a.get("abilities", {})
					if ab2.has("CON"):
						return floori(float(int(ab2["CON"]) - 10) / 2.0)
	match actor_id:
		"mia": return 2
		"mike": return 2
		"maria": return 1
		_: return 1

func _has_poison_save_advantage(actor_id: String) -> bool:
	# Mia es Enana (Resistencia enana: ventaja en tiradas de salvación contra veneno)
	return actor_id == "mia"

func apply_poison_to_actor(actor_id: String, poisoned: bool) -> bool:
	if actor_id.is_empty():
		return false
	var changed := false
	if poisoned and not _poisoned_actor_ids.has(actor_id):
		_poisoned_actor_ids.append(actor_id)
		changed = true
	elif not poisoned and _poisoned_actor_ids.has(actor_id):
		_poisoned_actor_ids.erase(actor_id)
		changed = true

	_sync_actor_condition_into_vtt(actor_id, poisoned)
	if changed:
		poison_state_changed.emit(_poisoned_actor_ids.duplicate(), vent_opened)
	_refresh_hud()
	return changed

func _sync_actor_condition_into_vtt(actor_id: String, poisoned: bool) -> void:
	if not is_instance_valid(vtt_ui):
		return
	var updated_actor_dict: Dictionary = {}
	if vtt_ui.get("actors") is Array:
		for a in vtt_ui.actors:
			if str(a.get("id", "")) != actor_id:
				continue
			var conds: Array = a.get("conditions", [])
			if poisoned and not conds.has(CONDITION_ID):
				conds.append(CONDITION_ID)
			elif not poisoned:
				conds.erase(CONDITION_ID)
			a["conditions"] = conds
			updated_actor_dict = a
			break

	var cc = vtt_ui.get("combat_controller")
	if is_instance_valid(cc) and cc.get("rules"):
		var rules = cc.rules
		if rules.actors.has(actor_id):
			var ra: Dictionary = rules.actors[actor_id]
			var rconds: Array = ra.get("conditions", [])
			if poisoned and not rconds.has(CONDITION_ID):
				rconds.append(CONDITION_ID)
			elif not poisoned:
				rconds.erase(CONDITION_ID)
			ra["conditions"] = rconds
			if updated_actor_dict.is_empty():
				updated_actor_dict = ra
		if rules.has_signal("changed"):
			rules.changed.emit()

	# Sincronizar el overlay visual oficial ("poisoned") sobre el sprite 2D del héroe
	for tok in party:
		if _resolve_actor_id_for_token(tok) == actor_id:
			var vis := tok.get_node_or_null("CharacterVisual")
			if is_instance_valid(vis) and vis.has_method("from_rules"):
				vis.call("from_rules", updated_actor_dict if not updated_actor_dict.is_empty() else {"conditions": [CONDITION_ID] if poisoned else []})
			elif is_instance_valid(vis) and vis.has_method("set_effect"):
				vis.call("set_effect", "poisoned", 1.0 if poisoned else 0.0)
			break

## Ejecuta un DESCANSO LARGO aplicando la regla canónica del PDF (pág. 17):
## - En el interior de las cuevas con el respiradero B6 bloqueado -> Salvación CON CD 13 o Envenenado.
## - Al aire libre (exterior) -> Cura automáticamente el estado Envenenado.
## manual_d20_rolls: opcional Dictionary { actor_id: int (resultado natural d20 de mesa física) }.
func trigger_long_rest(manual_d20_rolls: Dictionary = {}) -> Dictionary:
	var results: Array[Dictionary] = []
	var newly_poisoned: Array[String] = []
	var cured_outdoors: Array[String] = []
	var any_inside := false

	for tok in party:
		if not is_instance_valid(tok):
			continue
		var aid := _resolve_actor_id_for_token(tok)
		if aid.is_empty():
			continue
		var z := PleamarStruct.get_zone_at(tok.global_position)
		var zid := str(z.get("id", "exterior"))
		var inside := PleamarStruct.is_zone_inside_cave(zid)

		# Restaurar PG máximos al descansar (regla base de descanso largo D&D)
		_restore_actor_long_rest_vitals(aid)

		if not inside:
			var was_p := is_actor_poisoned(aid)
			if was_p:
				apply_poison_to_actor(aid, false)
				cured_outdoors.append(_get_actor_display_name(aid))
			results.append({
				"actor_id": aid,
				"name": _get_actor_display_name(aid),
				"zone": zid,
				"inside_cave": false,
				"outcome": "cured_outdoors" if was_p else "safe_outdoors",
			})
		elif vent_opened:
			results.append({
				"actor_id": aid,
				"name": _get_actor_display_name(aid),
				"zone": zid,
				"inside_cave": true,
				"outcome": "safe_vent_open",
			})
		else:
			any_inside = true
			var con_mod := _get_con_save_bonus(aid)
			var adv := _has_poison_save_advantage(aid)
			var d20 := 0
			if manual_d20_rolls.has(aid) and int(manual_d20_rolls[aid]) > 0:
				d20 = clampi(int(manual_d20_rolls[aid]), 1, 20)
			else:
				var r1 := _rng.randi_range(1, 20)
				var r2 := _rng.randi_range(1, 20) if adv else r1
				d20 = maxi(r1, r2)
			var total := d20 + con_mod
			var passed := total >= POISON_SAVE_DC
			if not passed:
				apply_poison_to_actor(aid, true)
				newly_poisoned.append("%s (%d+%d=%d)" % [_get_actor_display_name(aid), d20, con_mod, total])
			results.append({
				"actor_id": aid,
				"name": _get_actor_display_name(aid),
				"zone": zid,
				"inside_cave": true,
				"d20": d20,
				"con_mod": con_mod,
				"total": total,
				"dc": POISON_SAVE_DC,
				"advantage": adv,
				"passed": passed,
				"outcome": "saved" if passed else "poisoned",
			})

	var summary := ""
	if not cured_outdoors.is_empty():
		summary += "Descanso largo al aire libre: %s se recupera del envenenamiento. " % ", ".join(cured_outdoors)
	if any_inside and not vent_opened:
		if newly_poisoned.is_empty():
			summary += "Descanso largo en las cuevas: el grupo supera la salvación de Constitución CD 13 contra los gases sulfúricos."
		else:
			summary += "Gases tóxicos (CD 13 fallada): %s queda Envenenado (curable con Restablecimiento menor o descanso largo al aire libre)." % ", ".join(newly_poisoned)
	elif summary.is_empty():
		summary = "Descanso largo completado sin exposición a gases tóxicos."

	if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		vtt_ui.call("notify_mesa", summary)

	var report := {
		"vent_opened": vent_opened,
		"dc": POISON_SAVE_DC,
		"results": results,
		"poisoned_ids": _poisoned_actor_ids.duplicate(),
		"summary": summary,
	}
	_refresh_hud()
	long_rest_resolved.emit(report)
	return report

func _restore_actor_long_rest_vitals(actor_id: String) -> void:
	if not is_instance_valid(vtt_ui):
		return
	if vtt_ui.get("actors") is Array:
		for a in vtt_ui.actors:
			if str(a.get("id", "")) == actor_id and a.has("hp_max"):
				a["hp"] = int(a["hp_max"])
	var cc = vtt_ui.get("combat_controller")
	if is_instance_valid(cc) and cc.get("rules") and cc.rules.actors.has(actor_id):
		var ra: Dictionary = cc.rules.actors[actor_id]
		if ra.has("hp_max"):
			ra["hp"] = int(ra["hp_max"])
		for res_id in ra.get("resources", {}):
			var rdict: Dictionary = ra.resources[res_id]
			if rdict.has("max"):
				rdict["current"] = int(rdict["max"])

## Conjuro canónico "Restablecimiento menor" (PDF pág. 17): elimina Envenenado al instante.
func cast_lesser_restoration(target_actor_id: String = "") -> bool:
	var cured: Array[String] = []
	if target_actor_id.is_empty():
		var copy := _poisoned_actor_ids.duplicate()
		for aid in copy:
			if apply_poison_to_actor(aid, false):
				cured.append(_get_actor_display_name(aid))
	else:
		if apply_poison_to_actor(target_actor_id, false):
			cured.append(_get_actor_display_name(target_actor_id))

	if not cured.is_empty() and is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		vtt_ui.call("notify_mesa", "Restablecimiento menor: se disipa el estado Envenenado en %s." % ", ".join(cured))
	return not cured.is_empty()

## Abrir/cerrar el respiradero de B6 (en Fase 3 lo disparará la rotura del Cristal Naranja).
func set_vent_opened(opened: bool) -> void:
	vent_opened = opened
	if is_instance_valid(phase2_art):
		var smoke_grp := phase2_art.get("b6_sulfur_smoke_group") as Node3D
		if is_instance_valid(smoke_grp):
			smoke_grp.visible = not opened
	if is_instance_valid(vtt_ui) and vtt_ui.has_method("notify_mesa"):
		if opened:
			vtt_ui.call("notify_mesa", "Respiradero de B6 abierto: los gases sulfúricos se disipan; ya no hay riesgo de envenenamiento en las cuevas.")
		else:
			vtt_ui.call("notify_mesa", "Respiradero de B6 bloqueado: vuelven a acumularse gases sulfúricos (CD 13 en descanso largo).")
	poison_state_changed.emit(_poisoned_actor_ids.duplicate(), vent_opened)
	_refresh_hud()

func open_long_rest_dialog() -> void:
	if not is_instance_valid(_rest_dialog):
		return
	for aid in _rest_roll_inputs:
		var sb := _rest_roll_inputs[aid] as SpinBox
		if is_instance_valid(sb):
			sb.value = 0
	_rest_dialog.visible = true

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "PleamarPoisonHudLayer"
	_hud_layer.layer = 124
	add_child(_hud_layer)

	# Insignia contextual compacta arriba-derecha bajo el reloj (visible solo dentro de las cuevas o si alguien está envenenado)
	_status_panel = PanelContainer.new()
	_status_panel.name = "PleamarSulfurStatusChip"
	_status_panel.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.07, 0.08, 0.06, 0.88), Color(0.74, 0.64, 0.28, 0.82), 8, 10, 6))
	_status_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_status_panel.offset_left = -356
	_status_panel.offset_right = -16
	_status_panel.offset_top = 86
	_status_panel.offset_bottom = 136
	_status_panel.visible = false
	_hud_layer.add_child(_status_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_status_panel.add_child(vb)

	_status_lbl = ThemeKit.make_label("", 12, Color(0.95, 0.82, 0.42), true)
	vb.add_child(_status_lbl)
	_detail_lbl = ThemeKit.make_label("", 11, Color(0.82, 0.86, 0.78))
	vb.add_child(_detail_lbl)

	# Modal de mesa presencial para Descanso Largo (admite d20 físico de cada jugador o tirada rápida)
	_rest_dialog = PanelContainer.new()
	_rest_dialog.name = "PleamarLongRestDialog"
	_rest_dialog.add_theme_stylebox_override("panel", ThemeKit.make_panel_style(Color(0.06, 0.08, 0.10, 0.96), ThemeKit.COL_GOLD, 10, 16, 14))
	_rest_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_rest_dialog.offset_left = -240
	_rest_dialog.offset_right = 240
	_rest_dialog.offset_top = -150
	_rest_dialog.offset_bottom = 150
	_rest_dialog.visible = false
	_hud_layer.add_child(_rest_dialog)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	_rest_dialog.add_child(dvb)
	dvb.add_child(ThemeKit.make_label("Descanso Largo · Gases de Pleamar (CD 13 CON)", 15, ThemeKit.COL_GOLD, true))
	var intro := ThemeKit.make_label("Introduce el d20 físico natural de cada héroe dentro de las cuevas (0 = tirada automática). Al aire libre cura Envenenado.", 12, Color(0.84, 0.88, 0.86))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvb.add_child(intro)

	_rest_roll_inputs.clear()
	for tok in party:
		var aid := _resolve_actor_id_for_token(tok)
		if aid.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		dvb.add_child(row)
		var mod := _get_con_save_bonus(aid)
		var adv_txt := " · Ventaja (Enana)" if _has_poison_save_advantage(aid) else ""
		var nl := ThemeKit.make_label("%s (CON %+d%s):" % [_get_actor_display_name(aid), mod, adv_txt], 12, Color(0.92, 0.94, 0.90))
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nl)
		var sb := SpinBox.new()
		sb.min_value = 0
		sb.max_value = 20
		sb.step = 1
		sb.value = 0
		sb.custom_minimum_size = Vector2(76, 28)
		row.add_child(sb)
		_rest_roll_inputs[aid] = sb

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_END
	brow.add_theme_constant_override("separation", 8)
	dvb.add_child(brow)

	var btn_cancel := Button.new()
	btn_cancel.text = "Cancelar"
	ThemeKit.style_button(btn_cancel, "secondary", 6, 12, 4)
	btn_cancel.pressed.connect(func(): _rest_dialog.visible = false)
	brow.add_child(btn_cancel)

	var btn_ok := Button.new()
	btn_ok.text = "Resolver Descanso Largo"
	ThemeKit.style_button(btn_ok, "primary", 6, 12, 4)
	btn_ok.pressed.connect(func():
		var rolls: Dictionary = {}
		for aid in _rest_roll_inputs:
			var v := int((_rest_roll_inputs[aid] as SpinBox).value)
			if v > 0:
				rolls[aid] = v
		_rest_dialog.visible = false
		trigger_long_rest(rolls)
	)
	brow.add_child(btn_ok)

func _refresh_hud() -> void:
	if not is_instance_valid(_status_panel):
		return
	if hide_ui:
		_status_panel.visible = false
		return
	var role_now := str(vtt_ui.get("current_role")) if is_instance_valid(vtt_ui) else "player"
	_last_role_id = role_now
	# Evitar solape con el cajón derecho "Jugadores" en rol DM situando la insignia centrada arriba
	if role_now == "dm":
		_status_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_status_panel.offset_left = -195
		_status_panel.offset_right = 195
		_status_panel.offset_top = 60
		_status_panel.offset_bottom = 110
	else:
		_status_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_status_panel.offset_left = -356
		_status_panel.offset_right = -16
		_status_panel.offset_top = 86
		_status_panel.offset_bottom = 136
	var probe_pos := active_token.global_position if is_instance_valid(active_token) else Vector3.ZERO
	var z := PleamarStruct.get_zone_at(probe_pos)
	var zid := str(z.get("id", "exterior"))
	var level := get_sulfur_level_for_zone(zid)
	var has_poisoned := not _poisoned_actor_ids.is_empty()
	_status_panel.visible = (level > 0) or has_poisoned
	if not _status_panel.visible:
		return

	if has_poisoned:
		var names: Array[String] = []
		for aid in _poisoned_actor_ids:
			names.append(_get_actor_display_name(aid))
		_status_lbl.text = "ENVENENADO: %s (Desventaja)" % ", ".join(names)
		_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.98, 0.44))
		_detail_lbl.text = "Cura: Restablecimiento menor o Descanso largo en exterior"
	else:
		match level:
			3:
				_status_lbl.text = "GASES TÓXICOS (B6) · Salv. CON CD 13"
				_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.24))
			2:
				_status_lbl.text = "AZUFRE INTENSO · Salv. CON CD 13"
				_status_lbl.add_theme_color_override("font_color", Color(0.96, 0.80, 0.36))
			_:
				_status_lbl.text = "OLOR SUTIL A AZUFRE · Salv. CON CD 13"
				_status_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.56))
		_detail_lbl.text = "Descanso largo dentro de la cueva provoca salvación"

func _process(_delta: float) -> void:
	if not is_instance_valid(active_token):
		return
	var z := PleamarStruct.get_zone_at(active_token.global_position)
	var zid := str(z.get("id", "exterior"))
	var role_now := str(vtt_ui.get("current_role")) if is_instance_valid(vtt_ui) else "player"
	if zid != _last_zone_id or role_now != _last_role_id:
		_last_zone_id = zid
		_last_role_id = role_now
		_refresh_hud()
