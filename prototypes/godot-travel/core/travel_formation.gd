class_name TravelFormation
extends RefCounted
## Dynamic N-Participant Marching Formation & Preparation Controller for Travel System 2D V3.1.
## Supports 1, 2, 3, 4, 5, 6+ active participants (PCs, companions, allied NPCs, creatures),
## distinguishes connected players vs controlled characters vs companions, resolves simultaneous
## slot selection conflicts cleanly via shared versioned state, manages boat seat roles (P3/R1),
## and supports live mid-travel formation edits without restarting the journey.

signal formation_changed(snapshot: Dictionary)
signal conflict_detected(conflict: Dictionary)
signal preparation_completed(order: Array)

const BOAT_SEAT_ROLES := ["helm", "rower_port", "rower_stbd", "lookout"]

const BOAT_SEAT_LABELS_ES := {
	"helm": "Timonel / Navegación",
	"rower_port": "Remo babor",
	"rower_stbd": "Remo estribor",
	"lookout": "Vigía / Pasajero",
}

var version: int = 1
var prep_active: bool = false
var prep_confirmed: bool = true
var participants: Array[Dictionary] = [] ## Ordered active + temporarily absent members
var pending_conflicts: Array[Dictionary] = []

static func slot_label_for(index: int, total: int) -> String:
	if total <= 1:
		return "En solitario"
	if index <= 0:
		return "Vanguardia"
	if index >= total - 1:
		return "Retaguardia"
	if total == 3:
		return "Centro"
	return "Centro %d" % index

static func slot_key_for(index: int, total: int) -> String:
	if total <= 1:
		return "solo"
	if index <= 0:
		return "vanguard"
	if index >= total - 1:
		return "rearguard"
	if total == 3:
		return "center"
	return "center_%d" % index

static func control_kind_label_es(kind: String) -> String:
	match kind:
		"player":
			return "Jugador"
		"companion":
			return "Compañero"
		"ally_npc":
			return "PNJ aliado"
		"creature":
			return "Criatura"
		_:
			return "Participante"

func configure_from_party(party_specs: Array[Dictionary], seat_assignments: Dictionary = {}, enable_prep: bool = false) -> void:
	participants.clear()
	pending_conflicts.clear()
	var idx := 0
	for raw in party_specs:
		var cid := TravelRules5e.canonical_actor_id(String(raw.get("id", "member_%d" % idx)))
		var tid := String(raw.get("table_actor_id", cid))
		var ckind := String(raw.get("control_kind", "player"))
		var seat_from_map := String(seat_assignments.get(tid, seat_assignments.get(cid, "")))
		var owner_seat := seat_from_map if not seat_from_map.is_empty() else String(raw.get("owner_seat_id", ""))
		var seat_role := String(raw.get("boat_seat", BOAT_SEAT_ROLES[mini(idx, BOAT_SEAT_ROLES.size() - 1)]))
		participants.append({
			"id": cid,
			"table_actor_id": tid,
			"name": String(raw.get("name", cid.capitalize())),
			"role": String(raw.get("role", "Aventurero")),
			"control_kind": ckind,
			"owner_seat_id": owner_seat,
			"sprite_id": String(raw.get("sprite_id", cid)),
			"active_in_travel": bool(raw.get("active_in_travel", true)),
			"ready": (not enable_prep) or (ckind != "player"),
			"slot_index": idx,
			"slot_key": "",
			"slot_label": "",
			"boat_seat": seat_role if seat_role in BOAT_SEAT_ROLES else "lookout",
			"activity": int(raw.get("activity", TravelTypes.PartyActivity.WATCH)),
		})
		idx += 1
	prep_active = enable_prep and get_active_participants().size() > 0
	prep_confirmed = not prep_active
	_recompute_slots()
	_bump()

func sync_seat_assignments(seat_assignments: Dictionary) -> void:
	var changed := false
	for p in participants:
		var tid := String(p.get("table_actor_id", ""))
		var cid := String(p.get("id", ""))
		var next_owner := String(seat_assignments.get(tid, seat_assignments.get(cid, "")))
		if String(p.get("owner_seat_id", "")) != next_owner:
			p["owner_seat_id"] = next_owner
			changed = true
	if changed:
		_bump()

func get_active_participants() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in participants:
		if bool(p.get("active_in_travel", true)):
			out.append(p)
	return out

func get_ordered_active_ids() -> Array[String]:
	var out: Array[String] = []
	for p in get_active_participants():
		out.append(String(p["id"]))
	return out

func find_participant(actor_id: String) -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	for p in participants:
		if String(p["id"]) == cid or String(p.get("table_actor_id", "")) == actor_id:
			return p
	return {}

func can_requester_edit(actor_id: String, requester_seat_id: String, is_dm: bool) -> bool:
	if is_dm:
		return true
	var p := find_participant(actor_id)
	if p.is_empty():
		return false
	var owner := String(p.get("owner_seat_id", ""))
	if owner.is_empty():
		# Local desktop tabletop mode (no bound remote seat): player can edit own selected actor
		return requester_seat_id.is_empty() or requester_seat_id == String(p["id"]) or requester_seat_id == String(p.get("table_actor_id", ""))
	return owner == requester_seat_id or requester_seat_id == String(p["id"]) or requester_seat_id == String(p.get("table_actor_id", ""))

func propose_slot(actor_id: String, desired_slot: int, requester_seat_id: String = "", expected_version: int = -1, is_dm: bool = false) -> Dictionary:
	if not can_requester_edit(actor_id, requester_seat_id, is_dm):
		return {"ok": false, "error": "Solo puedes ordenar los personajes que controlas."}
	var active := get_active_participants()
	if active.is_empty():
		return {"ok": false, "error": "No hay personajes activos en el viaje."}
	var cid := TravelRules5e.canonical_actor_id(actor_id)
	var cur_idx := -1
	for i in range(active.size()):
		if String(active[i]["id"]) == cid:
			cur_idx = i
			break
	if cur_idx < 0:
		return {"ok": false, "error": "Personaje no encontrado en la formación activa."}
	var clamped_slot := clampi(desired_slot, 0, active.size() - 1)
	if clamped_slot == cur_idx:
		return {"ok": true, "version": version, "slot_index": cur_idx, "unchanged": true}

	var occupant: Dictionary = active[clamped_slot]
	var stale_version := (expected_version >= 0 and expected_version != version)
	var occupant_locked := (not is_dm) and prep_active and bool(occupant.get("ready", false)) and String(occupant.get("control_kind", "player")) == "player" and not can_requester_edit(String(occupant["id"]), requester_seat_id, false)
	if (stale_version or occupant_locked) and not is_dm:
		var conflict := {
			"id": "conf_%d_%s" % [version, cid],
			"requester_actor_id": cid,
			"occupant_actor_id": String(occupant["id"]),
			"desired_slot": clamped_slot,
			"slot_label": slot_label_for(clamped_slot, active.size()),
			"reason": "slot_simultaneous_conflict" if stale_version else "slot_confirmed_by_other_player",
			"version": version,
		}
		pending_conflicts.append(conflict)
		conflict_detected.emit(conflict)
		formation_changed.emit(to_dict())
		return {
			"ok": false,
			"conflict": true,
			"conflict_data": conflict,
			"version": version,
			"error": "Posición %s ya ocupada por %s; solicita intercambio o espera al DM." % [
				slot_label_for(clamped_slot, active.size()),
				String(occupant.get("name", occupant["id"])),
			],
		}

	# Atomic swap on the canonical participants array
	var idx_a := _raw_index_of(cid)
	var idx_b := _raw_index_of(String(occupant["id"]))
	if idx_a < 0 or idx_b < 0:
		return {"ok": false, "error": "Error interno al intercambiar posiciones."}
	var tmp := participants[idx_a]
	participants[idx_a] = participants[idx_b]
	participants[idx_b] = tmp
	_clear_conflicts_for(cid)
	_clear_conflicts_for(String(occupant["id"]))
	_recompute_slots()
	_bump()
	return {"ok": true, "version": version, "slot_index": clamped_slot, "swapped_with": String(occupant["id"])}

func step_member(actor_id: String, delta_slot: int, requester_seat_id: String = "", is_dm: bool = false) -> Dictionary:
	var p := find_participant(actor_id)
	if p.is_empty():
		return {"ok": false, "error": "Personaje desconocido."}
	return propose_slot(actor_id, int(p.get("slot_index", 0)) + delta_slot, requester_seat_id, -1, is_dm)

func resolve_conflict(conflict_id: String, approve_swap: bool) -> Dictionary:
	for i in range(pending_conflicts.size()):
		var c: Dictionary = pending_conflicts[i]
		if String(c.get("id", "")) == conflict_id:
			pending_conflicts.remove_at(i)
			if approve_swap:
				return propose_slot(String(c["requester_actor_id"]), int(c["desired_slot"]), "", -1, true)
			_bump()
			return {"ok": true, "dismissed": true, "version": version}
	return {"ok": false, "error": "Conflicto no encontrado."}

func set_member_ready(actor_id: String, is_ready: bool, requester_seat_id: String = "", is_dm: bool = false) -> Dictionary:
	if not can_requester_edit(actor_id, requester_seat_id, is_dm):
		return {"ok": false, "error": "No tienes permiso para confirmar este personaje."}
	var p := find_participant(actor_id)
	if p.is_empty():
		return {"ok": false, "error": "Personaje no encontrado."}
	p["ready"] = is_ready
	_bump()
	if prep_active and all_players_ready() and pending_conflicts.is_empty():
		confirm_departure(false)
	return {"ok": true, "ready": is_ready, "all_ready": all_players_ready(), "prep_active": prep_active, "version": version}

func all_players_ready() -> bool:
	var active := get_active_participants()
	if active.is_empty():
		return true
	for p in active:
		if String(p.get("control_kind", "player")) == "player" and not bool(p.get("ready", false)):
			return false
	return true

func confirm_departure(is_dm: bool = false) -> Dictionary:
	if not is_dm and not all_players_ready():
		return {"ok": false, "error": "Aún faltan jugadores por confirmar la formación."}
	prep_active = false
	prep_confirmed = true
	pending_conflicts.clear()
	for p in participants:
		p["ready"] = true
	_recompute_slots()
	_bump()
	preparation_completed.emit(get_active_participants())
	return {"ok": true, "prep_active": false, "order": get_ordered_active_ids(), "version": version}

func reopen_preparation() -> void:
	prep_active = true
	prep_confirmed = false
	for p in participants:
		if String(p.get("control_kind", "player")) == "player":
			p["ready"] = false
	_bump()

func add_participant(spec: Dictionary, insert_index: int = -1) -> Dictionary:
	var cid := TravelRules5e.canonical_actor_id(String(spec.get("id", "ally_%d" % (participants.size() + 1))))
	if not find_participant(cid).is_empty():
		return set_participant_present(cid, true)
	var ckind := String(spec.get("control_kind", "companion"))
	var entry := {
		"id": cid,
		"table_actor_id": String(spec.get("table_actor_id", cid)),
		"name": String(spec.get("name", cid.capitalize())),
		"role": String(spec.get("role", control_kind_label_es(ckind))),
		"control_kind": ckind,
		"owner_seat_id": String(spec.get("owner_seat_id", "")),
		"sprite_id": String(spec.get("sprite_id", cid)),
		"active_in_travel": true,
		"ready": ckind != "player" or not prep_active,
		"slot_index": participants.size(),
		"slot_key": "",
		"slot_label": "",
		"boat_seat": String(spec.get("boat_seat", "lookout")),
		"activity": int(spec.get("activity", TravelTypes.PartyActivity.WATCH)),
	}
	if insert_index >= 0 and insert_index < participants.size():
		participants.insert(insert_index, entry)
	else:
		participants.append(entry)
	_recompute_slots()
	_bump()
	return {"ok": true, "participant": entry.duplicate(true), "version": version}

func set_participant_present(actor_id: String, present: bool) -> Dictionary:
	var p := find_participant(actor_id)
	if p.is_empty():
		return {"ok": false, "error": "Participante no encontrado."}
	if not present and get_active_participants().size() <= 1 and bool(p.get("active_in_travel", true)):
		return {"ok": false, "error": "Debe permanecer al menos un personaje activo en el viaje."}
	p["active_in_travel"] = present
	_recompute_slots()
	_bump()
	return {"ok": true, "actor_id": String(p["id"]), "active_in_travel": present, "version": version}

func select_boat_seat(actor_id: String, seat_role: String, requester_seat_id: String = "", is_dm: bool = false) -> Dictionary:
	if seat_role not in BOAT_SEAT_ROLES:
		return {"ok": false, "error": "Asiento de bote desconocido."}
	if not can_requester_edit(actor_id, requester_seat_id, is_dm):
		return {"ok": false, "error": "Solo puedes cambiar el asiento de tu personaje."}
	var p := find_participant(actor_id)
	if p.is_empty():
		return {"ok": false, "error": "Personaje no encontrado."}
	# Unique helm & oar seats swap cleanly if already occupied by another participant
	if seat_role in ["helm", "rower_port", "rower_stbd"]:
		for other in participants:
			if String(other["id"]) != String(p["id"]) and String(other.get("boat_seat", "")) == seat_role:
				other["boat_seat"] = String(p.get("boat_seat", "lookout"))
	p["boat_seat"] = seat_role
	_bump()
	return {"ok": true, "actor_id": String(p["id"]), "boat_seat": seat_role, "version": version}

func get_boat_helm_actor_id() -> String:
	var active := get_active_participants()
	for p in active:
		if String(p.get("boat_seat", "")) == "helm":
			return String(p["id"])
	return String(active[0]["id"]) if not active.is_empty() else ""

func get_vanguard_actor_id() -> String:
	var active := get_active_participants()
	return String(active[0]["id"]) if not active.is_empty() else ""

func get_rearguard_actor_id() -> String:
	var active := get_active_participants()
	return String(active[active.size() - 1]["id"]) if not active.is_empty() else ""

func _raw_index_of(cid: String) -> int:
	for i in range(participants.size()):
		if String(participants[i]["id"]) == cid:
			return i
	return -1

func _clear_conflicts_for(cid: String) -> void:
	for i in range(pending_conflicts.size() - 1, -1, -1):
		var c: Dictionary = pending_conflicts[i]
		if String(c.get("requester_actor_id", "")) == cid or String(c.get("occupant_actor_id", "")) == cid:
			pending_conflicts.remove_at(i)

func _recompute_slots() -> void:
	var active := get_active_participants()
	var total := active.size()
	var a_idx := 0
	for p in participants:
		if bool(p.get("active_in_travel", true)):
			p["slot_index"] = a_idx
			p["slot_key"] = slot_key_for(a_idx, total)
			p["slot_label"] = slot_label_for(a_idx, total)
			a_idx += 1
		else:
			p["slot_index"] = -1
			p["slot_key"] = "absent"
			p["slot_label"] = "Separado / Ausente"

func _bump() -> void:
	version += 1
	formation_changed.emit(to_dict())

func to_dict() -> Dictionary:
	var active := get_active_participants()
	var ready_count := 0
	var player_count := 0
	for p in active:
		if String(p.get("control_kind", "player")) == "player":
			player_count += 1
			if bool(p.get("ready", false)):
				ready_count += 1
	return {
		"version": version,
		"prep_active": prep_active,
		"prep_confirmed": prep_confirmed,
		"active_count": active.size(),
		"ready_players": ready_count,
		"total_players": player_count,
		"all_ready": all_players_ready(),
		"helm_actor_id": get_boat_helm_actor_id(),
		"participants": participants.duplicate(true),
		"pending_conflicts": pending_conflicts.duplicate(true),
	}

func apply_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	version = int(data.get("version", version))
	prep_active = bool(data.get("prep_active", false))
	prep_confirmed = bool(data.get("prep_confirmed", not prep_active))
	if data.has("participants") and typeof(data["participants"]) == TYPE_ARRAY:
		participants.clear()
		for raw in data["participants"]:
			if typeof(raw) == TYPE_DICTIONARY:
				participants.append((raw as Dictionary).duplicate(true))
	if data.has("pending_conflicts") and typeof(data["pending_conflicts"]) == TYPE_ARRAY:
		pending_conflicts.clear()
		for c in data["pending_conflicts"]:
			if typeof(c) == TYPE_DICTIONARY:
				pending_conflicts.append((c as Dictionary).duplicate(true))
	_recompute_slots()
	formation_changed.emit(to_dict())
