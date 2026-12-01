class_name TravelEncounter
extends RefCounted
## Encounter & Event Pacing Director for Dungeons Travel System 2D V2.
## Handles seeded event cadence, official Stormwreck encounter mechanics,
## 18 custom catalog events, real creature sprite rendering in world space,
## and combat pause/resume hooks.

signal encounter_opened(bundle: Dictionary)
signal encounter_updated(outcome: Dictionary)
signal encounter_closed(event_id: String, resolution: Dictionary)

const MIN_MINUTES_BETWEEN_EVENTS := 22.0

var definitions: Dictionary = {}
var active_event: Dictionary = {}
var cooldown_minutes: float = 12.0
var spawned_creatures: Array[Node2D] = []
var creature_container: Node2D = null
var _integration_shader: Shader = null

func _init() -> void:
	definitions = StormwreckEncounters.get_all_definitions()

func attach_world_slot(slot: Node2D) -> void:
	creature_container = slot
	if _integration_shader == null:
		var sp := TravelResourceResolver.resolve_travel_asset("shaders/travel_actor_integration.gdshader")
		if ResourceLoader.exists(sp):
			_integration_shader = ResourceLoader.load(sp)

func prepare_route(_route: TravelRoute, _direction: int, _rules: TravelRules5e) -> void:
	clear_active_encounter()
	cooldown_minutes = 12.0

func is_active() -> bool:
	return not active_event.is_empty()

func step_travel(ctrl: Node, game_minutes_delta: float) -> void:
	if is_active() or ctrl == null:
		return
	cooldown_minutes -= game_minutes_delta
	if cooldown_minutes > 0.0:
		return
	var seg: TravelSegment = ctrl.get("progress").current_segment
	if seg == null or seg.encounter_pool.is_empty():
		return
	var rules: TravelRules5e = ctrl.get("rules")
	var pers: TravelPersistence = ctrl.get("persistence")
	var chance := clampf(0.18 * seg.encounter_weight, 0.05, 0.55)
	if rules.rng.randf() > chance:
		cooldown_minutes = 14.0
		return
	# Pick first unresolved pool candidate or cycle seeded
	var pool := seg.encounter_pool.duplicate()
	var idx := rules.rng.randi_range(0, pool.size() - 1)
	var eid := String(pool[idx])
	# Avoid re-firing solved unique hot springs drakes battle if cleared
	if eid == "enc_hot_springs_stir" and String(pers.hot_springs_state.get("drakes_status", "")) == "cleared":
		cooldown_minutes = MIN_MINUTES_BETWEEN_EVENTS
		return
	trigger_event(ctrl, eid)

func trigger_event(ctrl: Node, event_id: String) -> bool:
	if not definitions.has(event_id):
		return false
	clear_active_encounter()
	var base: Dictionary = (definitions[event_id] as Dictionary).duplicate(true)
	var rules: TravelRules5e = ctrl.get("rules")
	var pers: TravelPersistence = ctrl.get("persistence")
	if event_id == "enc_renegade_kobolds":
		var lvl := maxi(1, int(pers.pecio_state.get("party_level", 1)))
		var k_count := 4 if lvl == 1 else (6 if lvl == 2 else 8)
		var wk_count := 1 if lvl == 1 else (2 if lvl == 2 else 3)
		base["creatures"] = [
			{"sprite_id": "sw-kobold", "name": "Kobold", "count": k_count},
			{"sprite_id": "sw-winged-kobold", "name": "Kobold alado", "count": wk_count},
		]
	active_event = base
	cooldown_minutes = MIN_MINUTES_BETWEEN_EVENTS
	ctrl.get("progress").paused = true

	# Spawn authentic monster sprites in 2D travel stage ahead of party!
	var anchor := Vector2(float(ctrl.call("_current_world_anchor").x), TravelEnvironment.PATH_Y) if ctrl.has_method("_current_world_anchor") else Vector2(400, TravelEnvironment.PATH_Y)
	var dir: int = int(ctrl.get("progress").direction)
	_spawn_event_creatures(base.get("creatures", []), anchor, dir)

	# Automatic ambush stealth roll for Kobolds
	if event_id == "enc_renegade_kobolds":
		var stealth_roll := rules.roll_d20(2, "Sigilo grupal kobolds", 0)
		var light_lvl := rules.get_mechanical_light_level(ctrl.get("clock"), ctrl.get("progress").current_segment)
		var max_pp := 0
		for m in rules.marching_order:
			max_pp = maxi(max_pp, rules.get_effective_passive_perception(String(m["id"]), light_lvl))
		active_event["ambush_stealth_total"] = int(stealth_roll["total"])
		active_event["party_best_pp"] = max_pp
		active_event["party_surprised"] = int(stealth_roll["total"]) >= max_pp

	encounter_opened.emit(active_event)
	return true

func _spawn_event_creatures(creature_specs: Array, anchor: Vector2, facing_dir: int) -> void:
	if creature_container == null:
		return
	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	var offset_idx := 0
	for spec in creature_specs:
		if typeof(spec) != TYPE_DICTIONARY:
			continue
		var sid := String(spec.get("sprite_id", ""))
		var cnt := mini(int(spec.get("count", 1)), 5) # Keep visual staging crisp & uncluttered
		var sf := TravelSpriteAdapter.build_creature_sprite_frames(sid)
		if not sf.has_animation("idle") or sf.get_frame_count("idle") == 0:
			continue
		var target_h := TravelSpriteAdapter.get_target_visual_height_px(sid)
		var sc := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, "idle", target_h)
		for i in range(cnt):
			var holder := Node2D.new()
			var bx := anchor.x + sign_dir * (210.0 + float(offset_idx) * 58.0)
			var by := TravelEnvironment.PATH_Y + (2.0 + float((offset_idx % 3) * 11.0))
			holder.position = Vector2(bx, by)
			holder.z_index = int(20 + by - TravelEnvironment.PATH_Y)

			var shadow := Polygon2D.new()
			var pts := PackedVector2Array()
			var rx := clampf(target_h * 0.26, 18.0, 52.0)
			var ry := rx * 0.30
			for si in range(14):
				var ang := float(si) * TAU / 14.0
				pts.append(Vector2(cos(ang) * rx, sin(ang) * ry + 2.0))
			shadow.polygon = pts
			shadow.color = Color(0.03, 0.04, 0.07, 0.42 if not bool(spec.get("hidden_initially", false)) else 0.16)
			shadow.z_index = -1
			holder.add_child(shadow)

			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = sf
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(sc, sc)
			spr.flip_h = (facing_dir == TravelTypes.Direction.RETURN)
			var ftex := sf.get_frame_texture("idle", 0)
			if ftex:
				spr.offset = Vector2(0, -0.46 * float(ftex.get_height()))
			if _integration_shader != null:
				var smat := ShaderMaterial.new()
				smat.shader = _integration_shader
				spr.material = smat
			spr.play("idle")
			spr.frame = offset_idx % sf.get_frame_count("idle")
			if bool(spec.get("hidden_initially", false)):
				holder.modulate.a = 0.28 # Barely visible rippling silhouettes in thermal water
			holder.add_child(spr)
			creature_container.add_child(holder)
			spawned_creatures.append(holder)
			offset_idx += 1

func resolve_action(ctrl: Node, action_id: String, physical_roll_override: int = -1) -> Dictionary:
	if active_event.is_empty():
		return {"ok": false}
	var eid := String(active_event.get("id", ""))
	var rules: TravelRules5e = ctrl.get("rules")
	var pers: TravelPersistence = ctrl.get("persistence")
	var clock: TravelClock = ctrl.get("clock")

	var action_def := {}
	for a in active_event.get("actions", []):
		if String(a.get("id", "")) == action_id:
			action_def = a
			break

	var outcome := {"ok": true, "event_id": eid, "action_id": action_id, "close": false, "summary": ""}
	var skill := String(action_def.get("skill", "none"))
	var dc := int(action_def.get("dc", 0))

	if skill == "combat":
		outcome["combat_started"] = true
		outcome["close"] = true
		if eid == "enc_hot_springs_stir":
			pers.hot_springs_state["drakes_status"] = "cleared"
			pers.hot_springs_state["drakes_alive"] = 0
		outcome["summary"] = "Combate táctico resuelto / iniciado por el DM; el viaje se reanuda en el mismo kilómetro."
	elif action_id == "bathe_healing" and eid == "enc_hot_springs_stir":
		clock.advance_game_minutes(10.0)
		var heal := rules.apply_hot_springs_bath()
		outcome["heal"] = heal
		outcome["summary"] = "Baño de 10 min en aguas termales: el grupo recupera 1 Dado de Golpe + CON."
	elif action_id == "identify_fungi" and eid == "enc_hot_springs_stir":
		var r := rules.roll_d20(4, "Naturaleza · Hongos aguas termales", dc, physical_roll_override)
		outcome["roll"] = r
		if r["success"]:
			var spores := rules.rng.randi_range(2, 8)
			rules.wind_spores_count += spores
			pers.hot_springs_state["fungi_harvested"] = true
			pers.hot_springs_state["spores_found"] = spores
			outcome["summary"] = "¡Éxito (%d vs CD %d)! Identificadas %d esporas de viento (30 po c/u, 1 h respiración submarina)." % [r["total"], dc, spores]
		else:
			outcome["summary"] = "Fallo (%d vs CD %d): los hongos parecen mero moho termal." % [r["total"], dc]
	elif action_id == "spot_perception" and eid == "enc_hot_springs_stir":
		var r2 := rules.roll_d20(3, "Percepción · Aguas termales", dc, physical_roll_override)
		outcome["roll"] = r2
		if r2["success"]:
			pers.hot_springs_state["drakes_status"] = "spotted"
			for n in spawned_creatures:
				if is_instance_valid(n):
					n.modulate.a = 1.0
			outcome["summary"] = "¡Avistados (%d vs CD %d)! Siluetas brillantes de 3 dracos de humo bajo el agua." % [r2["total"], dc]
		else:
			outcome["summary"] = "No percibes anomalías bajo el vapor (%d vs CD %d)." % [r2["total"], dc]
	elif action_id == "grab_whistle" and eid == "enc_owlbear_skirmish":
		var rw := rules.roll_d20(2, "Atletismo · Silbato del oso lechuza", dc, physical_roll_override)
		outcome["roll"] = rw
		outcome["summary"] = "¡Silbato arrebatado! Ahora puedes soplar y usar Trato con animales CD 10." if rw["success"] else "No logras arrancar el silbato en este asalto."
	elif action_id == "blow_whistle_calm" and eid == "enc_owlbear_skirmish":
		var rc := rules.roll_d20(2, "Trato con animales · Silbato", dc, physical_roll_override)
		outcome["roll"] = rc
		if rc["success"]:
			outcome["close"] = true
			outcome["summary"] = "El oso lechuza reconoce el silbato y se vuelve amistoso con quien lo sopló."
		else:
			outcome["summary"] = "El oso lechuza bufa receloso (%d vs CD %d)." % [rc["total"], dc]
	elif action_id == "bribe_kobolds" and eid == "enc_renegade_kobolds":
		var rb := rules.roll_d20(2, "Persuasión · Soborno kobolds", dc, physical_roll_override)
		outcome["roll"] = rb
		if rb["success"]:
			outcome["close"] = true
			outcome["summary"] = "Los kobolds aceptan el soborno hambrientos y os dejan paso libre."
		else:
			outcome["summary"] = "Exigen más brillo o comida antes de ceder."
	elif skill in ["perception", "nature", "athletics", "animal_handling", "survival", "persuasion", "intimidation", "stealth", "religion"]:
		var rg := rules.roll_d20(2, String(action_def.get("label", skill)), dc, physical_roll_override)
		outcome["roll"] = rg
		outcome["close"] = true
		outcome["summary"] = "Resuelto (%d%s)." % [rg["total"], (" vs CD %d" % dc) if dc > 0 else ""]
	else:
		outcome["close"] = true
		outcome["summary"] = "Evento resuelto; el viaje continúa."

	pers.resolved_events[eid] = outcome.duplicate(true)
	encounter_updated.emit(outcome)
	if bool(outcome["close"]):
		clear_active_encounter()
		ctrl.get("progress").paused = false
		encounter_closed.emit(eid, outcome)
	return outcome

func clear_active_encounter() -> void:
	active_event.clear()
	for n in spawned_creatures:
		if is_instance_valid(n):
			n.queue_free()
	spawned_creatures.clear()
