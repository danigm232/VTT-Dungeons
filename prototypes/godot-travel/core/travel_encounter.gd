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

const SKILL_KEY_TO_ES := {
	"perception": "Percepción",
	"nature": "Naturaleza",
	"athletics": "Atletismo",
	"animal_handling": "Trato con animales",
	"survival": "Supervivencia",
	"persuasion": "Persuasión",
	"intimidation": "Intimidación",
	"stealth": "Sigilo",
	"religion": "Religión",
	"investigation": "Investigación",
	"acrobatics": "Acrobacias",
	"insight": "Perspicacia",
	"medicine": "Medicina",
	"arcana": "Arcanos",
	"history": "Historia",
}

var definitions: Dictionary = {}
var active_event: Dictionary = {}
var encounter_state: int = TravelTypes.EncounterState.NONE
var pending_combat: Dictionary = {}
var selected_actor_id: String = "cleric"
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
	return not active_event.is_empty() or not pending_combat.is_empty()

func is_combat_pending() -> bool:
	return not pending_combat.is_empty() or encounter_state in [
		TravelTypes.EncounterState.COMBAT_DECISION,
		TravelTypes.EncounterState.SUSPENDED,
		TravelTypes.EncounterState.IN_COMBAT,
		TravelTypes.EncounterState.PENDING_DM,
	]

func set_selected_actor(actor_id: String) -> void:
	selected_actor_id = TravelRules5e.canonical_actor_id(actor_id)
	if not active_event.is_empty():
		active_event["selected_actor_id"] = selected_actor_id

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
	var pool := seg.encounter_pool.duplicate()
	var idx := rules.rng.randi_range(0, pool.size() - 1)
	var eid := String(pool[idx])
	# Do not re-trigger hot springs drakes encounter when drakes are already cleared/pacified
	if eid == "enc_hot_springs_stir" and String(pers.hot_springs_state.get("drakes_status", "")) in ["cleared", "pacified"]:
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
	encounter_state = TravelTypes.EncounterState.DETECTED
	if event_id == "enc_renegade_kobolds":
		var lvl := maxi(1, int(pers.pecio_state.get("party_level", 1)))
		var k_count := 4 if lvl == 1 else (6 if lvl == 2 else 8)
		var wk_count := 1 if lvl == 1 else (2 if lvl == 2 else 3)
		base["creatures"] = [
			{"sprite_id": "sw-kobold", "name": "Kobold", "count": k_count, "hostile_pose": true},
			{"sprite_id": "sw-winged-kobold", "name": "Kobold alado", "count": wk_count, "hostile_pose": true},
		]
	elif event_id == "enc_hot_springs_stir":
		var alive := int(pers.hot_springs_state.get("drakes_alive", 3))
		var spotted := String(pers.hot_springs_state.get("drakes_status", "hidden")) == "spotted"
		if alive <= 0:
			base["creatures"] = []
		else:
			base["creatures"] = [
				{"sprite_id": "sw-fume-drake", "name": "Draco de humo", "count": alive, "hidden_initially": not spotted},
			]

	active_event = base
	active_event["encounter_state"] = TravelTypes.encounter_state_to_string(TravelTypes.EncounterState.ACTIVE)
	active_event["whistle_grabbed"] = false
	active_event["whistle_bearer_id"] = ""
	active_event["selected_actor_id"] = selected_actor_id
	if ctrl and ctrl.has_method("get_actor_world_positions_map"):
		var light_now := rules.get_mechanical_light_level(ctrl.get("clock"), ctrl.get("progress").current_segment)
		var tact := rules.compute_formation_tactical_context(ctrl.call("get_actor_world_positions_map"), int(ctrl.get("progress").direction), light_now)
		active_event["tactical_positions"] = tact
		if not String(tact.get("vanguard_actual_id", "")).is_empty():
			# Record who is actually in front/rear during this encounter (without overriding player's own choice)
			active_event["vanguard_actual_id"] = String(tact["vanguard_actual_id"])
			active_event["rearguard_actual_id"] = String(tact["rearguard_actual_id"])
			active_event["spread_m"] = snappedf(float(tact.get("spread_px", 0.0)) / 16.0, 0.1)
	encounter_state = TravelTypes.EncounterState.ACTIVE
	cooldown_minutes = MIN_MINUTES_BETWEEN_EVENTS
	ctrl.get("progress").paused = true

	var env: Node = ctrl.get("environment") if ctrl else null
	var anchor: Vector2 = ctrl.call("_current_world_anchor") if ctrl.has_method("_current_world_anchor") else Vector2(400, TravelEnvironment.PATH_Y)
	var dir: int = int(ctrl.get("progress").direction)
	_spawn_event_creatures(active_event.get("creatures", []), anchor, dir, env)
	_stage_event_atmosphere(ctrl, event_id, anchor)

	# PDF p.14-15: Single stealth roll (d20+2) for kobolds vs EACH hero's Passive Perception
	if event_id == "enc_renegade_kobolds":
		var stealth_roll := rules.roll_d20(2, "Sigilo grupal kobolds", 0)
		var light_lvl := rules.get_mechanical_light_level(ctrl.get("clock"), ctrl.get("progress").current_segment)
		var max_pp := 0
		var surprised_ids: Array[String] = []
		for m in rules.marching_order:
			var mid := String(m["id"])
			var eff_pp := rules.get_effective_passive_perception(mid, light_lvl)
			max_pp = maxi(max_pp, eff_pp)
			if int(stealth_roll["total"]) > eff_pp:
				surprised_ids.append(mid)
		active_event["ambush_stealth_total"] = int(stealth_roll["total"])
		active_event["party_best_pp"] = max_pp
		active_event["surprised_actor_ids"] = surprised_ids
		active_event["party_surprised"] = not surprised_ids.is_empty()

	active_event["actions"] = get_available_actions(ctrl)
	encounter_opened.emit(active_event)
	return true

func get_available_actions(ctrl: Node) -> Array:
	if active_event.is_empty():
		return []
	var eid := String(active_event.get("id", ""))
	var rules: TravelRules5e = ctrl.get("rules") if ctrl else null
	var pers: TravelPersistence = ctrl.get("persistence") if ctrl else null
	var clock: TravelClock = ctrl.get("clock") if ctrl else null
	var actor_id := selected_actor_id
	if actor_id.is_empty() and rules and not rules.marching_order.is_empty():
		actor_id = String(rules.marching_order[0]["id"])

	# When combat has been initiated and is suspended/pending DM or tactical system,
	# expose ONLY combat status notice (DM resolves via DM Panel or tactical bridge).
	if is_combat_pending():
		return [
			{"id": "combat_status_pending", "label": "⏳ Combate en curso / pendiente de resolución del DM (viaje suspendido)", "disabled": true, "reason": "Resuelve el combate en el Panel DM o sistema táctico."},
		]

	var out: Array = []
	for raw_a in active_event.get("actions", []):
		if typeof(raw_a) != TYPE_DICTIONARY:
			continue
		var a: Dictionary = (raw_a as Dictionary).duplicate(true)
		var aid := String(a.get("id", ""))
		a["disabled"] = false
		a["reason"] = ""
		if eid == "enc_hot_springs_stir" and pers:
			if aid == "identify_fungi" and bool(pers.hot_springs_state.get("fungi_harvested", false)):
				a["disabled"] = true
				a["reason"] = "Hongos ya examinados y cosechados."
			elif aid == "spot_perception" and String(pers.hot_springs_state.get("drakes_status", "")) in ["spotted", "cleared", "pacified"]:
				a["disabled"] = true
				a["reason"] = "Los dracos ya han sido avistados o despejados."
			elif aid == "engage_combat" and int(pers.hot_springs_state.get("drakes_alive", 3)) <= 0:
				a["disabled"] = true
				a["reason"] = "No quedan dracos de humo activos."
			elif aid == "bathe_healing" and clock:
				var bath_key := "%s@d%d" % [TravelRules5e.canonical_actor_id(actor_id), clock.day_count]
				var bathed: Array = pers.hot_springs_state.get("bathed_today_actor_ids", [])
				if bath_key in bathed:
					a["disabled"] = true
					a["reason"] = "Este personaje ya tomó su baño curativo hoy."
		elif eid == "enc_owlbear_skirmish":
			if aid == "blow_whistle_calm" and not bool(active_event.get("whistle_grabbed", false)):
				a["disabled"] = true
				a["reason"] = "Primero hay que arrebatar el silbato del cuello (Atletismo CD 12)."
			elif aid == "grab_whistle" and bool(active_event.get("whistle_grabbed", false)):
				a["disabled"] = true
				a["reason"] = "El silbato ya ha sido arrebatado."
		out.append(a)
	# Always preserve explicit DM tabletop freedom alongside suggested actions
	var has_open := false
	for a in out:
		if String(a.get("id", "")) == "open_dm_resolution":
			has_open = true
			break
	if not has_open:
		out.append({
			"id": "open_dm_resolution",
			"label": "Resolución abierta (DM)",
			"skill": "dm_open",
			"dc": 0,
			"disabled": false,
			"reason": "",
		})
	return out

func _stage_event_atmosphere(ctrl: Node, event_id: String, anchor: Vector2) -> void:
	if ctrl == null:
		return
	var env: Node = ctrl.get("environment")
	var party_n: Node = ctrl.get("party_node")
	var seg: TravelSegment = ctrl.get("progress").current_segment if ctrl.get("progress") else null
	var weather: TravelWeather = ctrl.get("weather")
	var lw: Node = env.get("living_world") if env != null else null
	var is_boat := bool(env.get("boat_mode")) if env != null else false

	# Visual staging & hero reactions for custom & official events
	if event_id in ["ev_seagull_flock", "ev_coastal_birds"] and lw != null and lw.has_method("trigger_micro_event"):
		lw.call("trigger_micro_event", "micro_bird_flock", anchor, seg, weather, is_boat)
	elif event_id in ["ev_wind_gust", "ev_squall_gust", "ev_cliff_gale"] and lw != null and lw.has_method("trigger_micro_event"):
		lw.call("trigger_micro_event", "micro_wind_gust", anchor, seg, weather, is_boat)
	elif event_id in ["ev_loose_scree", "ev_rockslide", "ev_cliff_pebbles"] and lw != null and lw.has_method("trigger_micro_event"):
		lw.call("trigger_micro_event", "micro_pebble_fall", anchor, seg, weather, is_boat)
	elif event_id in ["ev_sea_shadow", "ev_reef_current", "ev_drifting_wreckage"] and lw != null and lw.has_method("trigger_micro_event"):
		lw.call("trigger_micro_event", "micro_sea_creature", anchor, seg, weather, is_boat)

	if party_n != null and party_n.has_method("trigger_reaction"):
		if event_id in ["enc_renegade_kobolds", "enc_owlbear_skirmish"]:
			party_n.call("trigger_reaction", "alert")
		elif event_id == "enc_hot_springs_stir":
			party_n.call("trigger_reaction", "caution")
		else:
			party_n.call("trigger_reaction", "wonder")

func get_focus_world_x() -> float:
	# Non-spoiler focus: returns average X ONLY for visibly revealed creatures (ignores hidden drakes!)
	var sum_x := 0.0
	var vis_count := 0
	for n in spawned_creatures:
		if is_instance_valid(n) and not bool(n.get_meta("hidden_submerged", false)):
			sum_x += n.position.x
			vis_count += 1
	return (sum_x / float(vis_count)) if vis_count > 0 else -1.0

func apply_environment_visuals(vis_env: Dictionary, env: Node, clock: TravelClock, weather: TravelWeather) -> void:
	if spawned_creatures.is_empty():
		return
	var tint: Color = vis_env.get("env_tint", Color.WHITE)
	var wet: float = float(vis_env.get("wetness", weather.rain_amount if weather else 0.0))
	var darkness: float = float(vis_env.get("darkness", clock.get_ambient_darkness() if clock else 0.0))
	var rim_col: Color = vis_env.get("rim_color", Color(1.0, 0.92, 0.78, 1.0))
	var rim_str: float = float(vis_env.get("rim_strength", 0.0))
	var ldir_x: float = float(vis_env.get("light_dir_x", 0.0))
	var sflash: float = float(vis_env.get("storm_flash", 0.0))
	var fog_d := weather.fog_density if weather else 0.0

	for holder in spawned_creatures:
		if not is_instance_valid(holder):
			continue
		var spr := holder.get_node_or_null("CreatureSprite") as AnimatedSprite2D
		if spr != null and spr.material is ShaderMaterial:
			var sm := spr.material as ShaderMaterial
			var shade := float(env.call("sample_shade_factor", holder.position.x)) if (env != null and env.has_method("sample_shade_factor")) else 0.0
			var warm_local := float(env.call("sample_local_warm_light", holder.position.x, darkness, fog_d)) if (env != null and env.has_method("sample_local_warm_light")) else 0.0
			sm.set_shader_parameter("env_tint", tint)
			sm.set_shader_parameter("wetness", wet)
			sm.set_shader_parameter("darkness", darkness)
			sm.set_shader_parameter("rim_color", rim_col)
			sm.set_shader_parameter("rim_strength", rim_str * (1.0 - shade * 0.75))
			sm.set_shader_parameter("light_dir_x", ldir_x)
			sm.set_shader_parameter("shade_factor", shade)
			sm.set_shader_parameter("local_warm_light", warm_local)
			sm.set_shader_parameter("storm_flash", sflash)

func _spawn_event_creatures(creature_specs: Array, anchor: Vector2, facing_dir: int, env: Node = null) -> void:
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
		var pose := "combat_idle" if bool(spec.get("hostile_pose", false)) and sf.has_animation("combat_idle") else "idle"
		var target_h := TravelSpriteAdapter.get_target_visual_height_px(sid)
		var sc := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, pose, target_h)
		var is_hidden := bool(spec.get("hidden_initially", false))
		for i in range(cnt):
			var holder := Node2D.new()
			var bx := anchor.x + sign_dir * (210.0 + float(offset_idx) * 58.0)
			var ground_y := float(env.call("sample_ground_y", bx)) if (env != null and env.has_method("sample_ground_y")) else anchor.y
			var band_y := -4.0 + float((offset_idx % 3) * 10.0)
			var base_pos := Vector2(bx, ground_y + band_y)
			holder.position = base_pos + (Vector2(0.0, 16.0) if is_hidden else Vector2.ZERO)
			holder.z_index = int(20 + round(band_y))
			holder.set_meta("hidden_submerged", is_hidden)
			holder.set_meta("surface_y", base_pos.y)

			var shadow := Polygon2D.new()
			shadow.name = "ContactShadow"
			var pts := PackedVector2Array()
			var rx := clampf(target_h * 0.26, 18.0, 52.0)
			var ry := rx * 0.30
			for si in range(14):
				var ang := float(si) * TAU / 14.0
				pts.append(Vector2(cos(ang) * rx, sin(ang) * ry + 1.0))
			shadow.polygon = pts
			shadow.color = Color(0.03, 0.04, 0.07, 0.44 if not is_hidden else 0.14)
			shadow.z_index = -1
			holder.add_child(shadow)

			var spr := AnimatedSprite2D.new()
			spr.name = "CreatureSprite"
			spr.sprite_frames = sf
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(sc, sc)
			spr.flip_h = (facing_dir == TravelTypes.Direction.RETURN) != (pose == "combat_idle")
			spr.offset = TravelSpriteAdapter.compute_foot_offset(sf, pose)
			if _integration_shader != null:
				var smat := ShaderMaterial.new()
				smat.shader = _integration_shader
				spr.material = smat
			spr.play(pose)
			spr.frame = offset_idx % sf.get_frame_count(pose)
			if is_hidden:
				# Non-spoiler staging: ultra-faint rippling silhouette beneath thermal steam until detected!
				holder.modulate.a = 0.14
			holder.add_child(spr)
			creature_container.add_child(holder)
			if not is_hidden and creature_container.is_inside_tree():
				# Smooth grounded entrance slide-in
				holder.modulate.a = 0.0
				holder.position.x = base_pos.x + sign_dir * 42.0
				var tw := creature_container.create_tween()
				tw.set_parallel(true)
				tw.tween_property(holder, "position:x", base_pos.x, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_property(holder, "modulate:a", 1.0, 0.36)
			spawned_creatures.append(holder)
			offset_idx += 1

func _roll_2d4(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(1, 4) + rng.randi_range(1, 4)

func _resolve_actor_id(ctrl: Node, actor_id: String) -> String:
	var rules: TravelRules5e = ctrl.get("rules") if ctrl else null
	var candidate := actor_id if not actor_id.is_empty() else selected_actor_id
	var cid := TravelRules5e.canonical_actor_id(candidate)
	if rules and rules._find_member(cid).is_empty() and not rules.marching_order.is_empty():
		cid = String(rules.marching_order[0]["id"])
	return cid

func resolve_action(ctrl: Node, action_id: String, physical_roll_override: int = -1, actor_id: String = "") -> Dictionary:
	if active_event.is_empty():
		return {"ok": false, "error": "no_active_event"}
	if is_combat_pending():
		return {"ok": false, "combat_pending": true, "error": "combat_pending_dm"}

	var eid := String(active_event.get("id", ""))
	var rules: TravelRules5e = ctrl.get("rules")
	var pers: TravelPersistence = ctrl.get("persistence")
	var clock: TravelClock = ctrl.get("clock")
	var prog: TravelProgress = ctrl.get("progress")
	var chosen_actor := _resolve_actor_id(ctrl, actor_id)
	selected_actor_id = chosen_actor
	active_event["selected_actor_id"] = chosen_actor

	var available := get_available_actions(ctrl)
	var action_def := {}
	for a in available:
		if String(a.get("id", "")) == action_id:
			action_def = a
			break
	if action_def.is_empty():
		for a in active_event.get("actions", []):
			if String(a.get("id", "")) == action_id:
				action_def = a
				break
	if action_def.is_empty():
		return {"ok": false, "error": "unknown_action"}
	if bool(action_def.get("disabled", false)):
		return {"ok": false, "disabled": true, "summary": String(action_def.get("reason", "Acción no disponible."))}

	var outcome := {
		"ok": true,
		"event_id": eid,
		"action_id": action_id,
		"actor_id": chosen_actor,
		"close": false,
		"summary": "",
	}
	var skill := String(action_def.get("skill", "none"))
	var skill_es := String(SKILL_KEY_TO_ES.get(skill, ""))
	var dc := int(action_def.get("dc", 0))

	if skill == "combat":
		# 1.1 Differentiated combat workflow: NEVER clear creatures immediately!
		encounter_state = TravelTypes.EncounterState.COMBAT_DECISION
		prog.paused = true
		encounter_state = TravelTypes.EncounterState.SUSPENDED
		if eid == "enc_hot_springs_stir":
			pers.hot_springs_state["drakes_status"] = "engaged"
		pending_combat = {
			"event_id": eid,
			"title": String(active_event.get("title", "Combate")),
			"route_id": ctrl.get("route").id if ctrl.get("route") else "",
			"segment_id": prog.current_segment.id if prog.current_segment else "",
			"outbound_km": prog.outbound_km,
			"direction": TravelTypes.direction_to_string(prog.direction),
			"started_game_minutes": clock.total_elapsed_minutes(),
			"creatures": active_event.get("creatures", []).duplicate(true),
			"surprised_actor_ids": active_event.get("surprised_actor_ids", []).duplicate(),
			"ambush_stealth_total": int(active_event.get("ambush_stealth_total", 0)),
			"initiator_actor_id": chosen_actor,
		}
		encounter_state = TravelTypes.EncounterState.PENDING_DM
		active_event["encounter_state"] = TravelTypes.encounter_state_to_string(encounter_state)
		active_event["combat_started"] = true
		active_event["close"] = false
		outcome["combat_started"] = true
		outcome["combat_pending"] = true
		outcome["encounter_state"] = TravelTypes.encounter_state_to_string(encounter_state)
		outcome["summary"] = "Combate iniciado (%s, km %.2f): viaje suspendido esperando resultado del sistema táctico o DM." % [String(active_event.get("title", "")), prog.outbound_km]
		active_event["last_outcome_summary"] = outcome["summary"]
		active_event["actions"] = get_available_actions(ctrl)
		encounter_updated.emit(outcome)
		if ctrl and ctrl.has_signal("combat_pause_requested"):
			ctrl.emit_signal("combat_pause_requested", pending_combat.duplicate(true), ctrl.call("export_snapshot"))
		return outcome

	elif action_id == "bathe_healing" and eid == "enc_hot_springs_stir":
		if ctrl.has_method("advance_simulation_minutes"):
			ctrl.call("advance_simulation_minutes", 10.0, false)
		else:
			clock.advance_game_minutes(10.0)
			rules.tick_passive_minutes(10.0)
		var heal := rules.apply_hot_springs_bath(chosen_actor)
		var bathed: Array = pers.hot_springs_state.get("bathed_today_actor_ids", [])
		var bath_key := "%s@d%d" % [chosen_actor, clock.day_count]
		if bath_key not in bathed:
			bathed.append(bath_key)
		pers.hot_springs_state["bathed_today_actor_ids"] = bathed
		outcome["heal"] = heal
		var healed_info: Dictionary = heal["bath_healed"][0] if not heal.get("bath_healed", []).is_empty() else {}
		outcome["summary"] = "Baño de 10 min (%s): recupera +%d PG (%d/%d). Límite 1/día aplicado." % [
			String(healed_info.get("name", chosen_actor)),
			int(healed_info.get("gain", 0)),
			int(healed_info.get("hp", 0)),
			int(healed_info.get("max_hp", 0)),
		]

	elif action_id == "identify_fungi" and eid == "enc_hot_springs_stir":
		var r := rules.roll_skill_check(chosen_actor, "Naturaleza", "Naturaleza · Hongos aguas termales", dc, 0, physical_roll_override)
		outcome["roll"] = r
		pers.hot_springs_state["fungi_harvested"] = true
		if r["success"]:
			var spores := _roll_2d4(rules.rng)
			rules.wind_spores_count += spores
			pers.hot_springs_state["spores_found"] = spores
			outcome["spores"] = spores
			outcome["summary"] = "¡Éxito de %s (%d vs CD %d)! Recolectadas 2d4=%d esporas de viento (30 po c/u, 1 h sin respirar)." % [r["actor_name"], r["total"], dc, spores]
		else:
			pers.hot_springs_state["spores_found"] = 0
			outcome["summary"] = "Fallo de %s (%d vs CD %d): hongos estropeados/no identificados en esta poza." % [r["actor_name"], r["total"], dc]

	elif action_id == "spot_perception" and eid == "enc_hot_springs_stir":
		var light_lvl := rules.get_mechanical_light_level(clock, prog.current_segment)
		var r2 := rules.roll_skill_check(chosen_actor, "Percepción", "Percepción · Aguas termales", dc, 0, physical_roll_override, {"light_level": light_lvl})
		outcome["roll"] = r2
		if r2["success"]:
			pers.hot_springs_state["drakes_status"] = "spotted"
			for n in spawned_creatures:
				if is_instance_valid(n):
					n.set_meta("hidden_submerged", false)
					var sy := float(n.get_meta("surface_y", n.position.y))
					var sh := n.get_node_or_null("ContactShadow") as Polygon2D
					if sh != null:
						sh.color.a = 0.44
					if n.is_inside_tree():
						var tw := n.create_tween()
						tw.set_parallel(true)
						tw.tween_property(n, "position:y", sy, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
						tw.tween_property(n, "modulate:a", 1.0, 0.42)
					else:
						n.position.y = sy
						n.modulate.a = 1.0
			var party_n: Node = ctrl.get("party_node")
			if party_n != null and party_n.has_method("trigger_reaction"):
				party_n.call("trigger_reaction", "alert")
			outcome["summary"] = "¡Avistados por %s (%d vs CD %d)! Siluetas de %d dracos de humo bajo el agua." % [r2["actor_name"], r2["total"], dc, int(pers.hot_springs_state.get("drakes_alive", 3))]
		else:
			outcome["summary"] = "%s no percibe anomalías bajo el vapor (%d vs CD %d)." % [r2["actor_name"], r2["total"], dc]

	elif action_id == "check_ambush" and eid == "enc_renegade_kobolds":
		var supr: Array = active_event.get("surprised_actor_ids", [])
		var stot := int(active_event.get("ambush_stealth_total", 0))
		outcome["surprised_actor_ids"] = supr.duplicate()
		outcome["ambush_stealth_total"] = stot
		outcome["summary"] = "Sigilo kobolds=%d. Sorprendidos: %s" % [stot, (", ".join(PackedStringArray(supr)) if not supr.is_empty() else "nadie del grupo")]

	elif action_id == "grab_whistle" and eid == "enc_owlbear_skirmish":
		var rw := rules.roll_skill_check(chosen_actor, "Atletismo", "Atletismo · Silbato del oso lechuza", dc, 0, physical_roll_override)
		outcome["roll"] = rw
		if rw["success"]:
			active_event["whistle_grabbed"] = true
			active_event["whistle_bearer_id"] = chosen_actor
			pers.world_flags["owlbear_whistle_actor"] = chosen_actor
			outcome["summary"] = "¡%s arrebató el silbato (%d vs CD %d)! Ahora puede soplar (Trato con animales CD 10)." % [rw["actor_name"], rw["total"], dc]
		else:
			outcome["summary"] = "%s no logra arrancar el silbato en este asalto (%d vs CD %d)." % [rw["actor_name"], rw["total"], dc]

	elif action_id == "blow_whistle_calm" and eid == "enc_owlbear_skirmish":
		var rc := rules.roll_skill_check(chosen_actor, "Trato con animales", "Trato con animales · Silbato", dc, 0, physical_roll_override)
		outcome["roll"] = rc
		if rc["success"]:
			outcome["close"] = true
			pers.world_flags["owlbear_status"] = "friendly:" + chosen_actor
			outcome["summary"] = "El oso lechuza reconoce el silbato (%d vs CD %d) y se vuelve amistoso con %s." % [rc["total"], dc, rc["actor_name"]]
		else:
			outcome["summary"] = "El oso lechuza bufa receloso ante %s (%d vs CD %d)." % [rc["actor_name"], rc["total"], dc]

	elif action_id == "bribe_kobolds" and eid == "enc_renegade_kobolds":
		var rb := rules.roll_skill_check(chosen_actor, "Persuasión", "Persuasión · Soborno kobolds", dc, 0, physical_roll_override)
		outcome["roll"] = rb
		if rb["success"]:
			outcome["close"] = true
			pers.world_flags["kobolds_status"] = "bribed"
			outcome["summary"] = "Los kobolds aceptan comida/monedas de %s (%d vs CD %d) y ceden el paso." % [rb["actor_name"], rb["total"], dc]
		else:
			outcome["summary"] = "Los kobolds desconfían (%d vs CD %d); exigen más raciones o intimidación." % [rb["total"], dc]

	elif action_id == "open_dm_resolution" or skill == "dm_open":
		outcome["close"] = true
		outcome["dm_open"] = true
		outcome["summary"] = "Resolución abierta adjudicada libremente por el DM en mesa; el viaje se reanuda."
	elif not skill_es.is_empty():
		var light_lvl2 := rules.get_mechanical_light_level(clock, prog.current_segment)
		var ctx := {"light_level": light_lvl2} if skill == "perception" else {}
		var rg := rules.roll_skill_check(chosen_actor, skill_es, "%s · %s" % [String(action_def.get("label", skill_es)), chosen_actor], dc, 0, physical_roll_override, ctx)
		outcome["roll"] = rg
		outcome["close"] = true
		outcome["summary"] = "%s obtiene %d%s." % [rg["actor_name"], rg["total"], (" vs CD %d" % dc) if dc > 0 else ""]
	else:
		outcome["close"] = true
		outcome["summary"] = "Evento resuelto; el viaje continúa."

	active_event["last_outcome_summary"] = outcome["summary"]
	active_event["actions"] = get_available_actions(ctrl)
	pers.resolved_events[eid] = outcome.duplicate(true)
	encounter_updated.emit(outcome)
	if bool(outcome["close"]):
		encounter_state = TravelTypes.EncounterState.RESOLVED
		clear_active_encounter()
		prog.paused = false
		encounter_closed.emit(eid, outcome)
	return outcome

func resolve_combat_outcome(ctrl: Node, outcome_kind: String, details: Dictionary = {}) -> Dictionary:
	if not is_combat_pending() and active_event.is_empty():
		return {"ok": false, "error": "no_combat_pending"}
	var kind := outcome_kind.strip_edges().to_lower()
	if kind not in TravelTypes.COMBAT_OUTCOMES:
		return {"ok": false, "error": "invalid_combat_outcome"}

	var rules: TravelRules5e = ctrl.get("rules")
	var pers: TravelPersistence = ctrl.get("persistence")
	var clock: TravelClock = ctrl.get("clock")
	var prog: TravelProgress = ctrl.get("progress")
	var eid := String(pending_combat.get("event_id", active_event.get("id", "")))
	var exact_km := float(pending_combat.get("outbound_km", prog.outbound_km))
	var summary := String(details.get("summary", ""))
	var surviving := int(details.get("surviving", -1))

	# Advance combat duration if DM/tactical reported elapsed rounds/minutes
	var elapsed_min := float(details.get("elapsed_minutes", 0.0))
	if elapsed_min > 0.0:
		clock.advance_game_minutes(elapsed_min)
		rules.tick_passive_minutes(elapsed_min)

	match kind:
		"victory":
			if eid == "enc_hot_springs_stir":
				var rem := maxi(0, surviving if surviving >= 0 else 0)
				pers.hot_springs_state["drakes_alive"] = rem
				pers.hot_springs_state["drakes_status"] = "cleared" if rem == 0 else "weakened"
			elif eid == "enc_owlbear_skirmish":
				pers.world_flags["owlbear_status"] = "defeated"
			elif eid == "enc_renegade_kobolds":
				pers.world_flags["kobolds_status"] = "defeated"
			if summary.is_empty():
				summary = "Victoria táctica confirmada en km %.2f." % exact_km
		"defeat":
			# PDF p. 13: Runara & Retiro rescue unconscious party instead of TPK without DM fiat
			for m in rules.marching_order:
				m["hp"] = maxi(1, int(m.get("hp", 0)))
			if summary.is_empty():
				summary = "Derrota no letal (regla oficial p.13): el grupo es rescatado y el viaje se reanuda."
		"flee":
			if eid == "enc_hot_springs_stir":
				pers.hot_springs_state["drakes_status"] = "hostile"
			if summary.is_empty():
				summary = "El grupo se retira del enfrentamiento conservando a las criaturas activas en la zona."
		"negotiated":
			if eid == "enc_hot_springs_stir":
				pers.hot_springs_state["drakes_status"] = "pacified"
			elif eid == "enc_renegade_kobolds":
				pers.world_flags["kobolds_status"] = "negotiated"
			if summary.is_empty():
				summary = "Parlamento / tregua acordada; paso despejado sin más derramamiento de sangre."
		"surrender":
			if eid == "enc_hot_springs_stir" and surviving >= 0:
				pers.hot_springs_state["drakes_alive"] = surviving
			pers.world_flags[eid + "_surrender"] = true
			if summary.is_empty():
				summary = "Rendición confirmada por el DM."
		"inconclusive":
			if eid == "enc_hot_springs_stir" and surviving >= 0:
				pers.hot_springs_state["drakes_alive"] = surviving
				pers.hot_springs_state["drakes_status"] = "engaged"
			if summary.is_empty():
				summary = "Combate inconcluso: el grupo se desengancha temporalmente en km %.2f." % exact_km

	# Apply any character HP updates passed by DM / tactical bridge
	if details.has("actor_hp") and typeof(details["actor_hp"]) == TYPE_DICTIONARY:
		for k in (details["actor_hp"] as Dictionary).keys():
			var idx := rules._member_index(String(k))
			if idx >= 0:
				rules.marching_order[idx]["hp"] = clampi(int(details["actor_hp"][k]), 0, int(rules.marching_order[idx].get("max_hp", 10)))

	# Return to exact travel checkpoint
	prog.jump_to_outbound_km(exact_km)

	var res := {
		"ok": true,
		"event_id": eid,
		"combat_outcome": kind,
		"outbound_km": exact_km,
		"summary": summary,
		"close": true,
	}
	pers.resolved_events[eid] = res.duplicate(true)
	encounter_state = TravelTypes.EncounterState.RESOLVED
	pending_combat.clear()
	clear_active_encounter()
	prog.paused = false
	encounter_updated.emit(res)
	encounter_closed.emit(eid, res)
	return res

func clear_active_encounter() -> void:
	active_event.clear()
	pending_combat.clear()
	encounter_state = TravelTypes.EncounterState.NONE
	for n in spawned_creatures:
		if is_instance_valid(n):
			n.queue_free()
	spawned_creatures.clear()

func to_dict() -> Dictionary:
	return {
		"encounter_state": encounter_state,
		"cooldown_minutes": cooldown_minutes,
		"selected_actor_id": selected_actor_id,
		"active_event": active_event.duplicate(true),
		"pending_combat": pending_combat.duplicate(true),
	}

func apply_dict(data: Dictionary, ctrl: Node = null) -> void:
	clear_active_encounter()
	cooldown_minutes = float(data.get("cooldown_minutes", 12.0))
	selected_actor_id = TravelRules5e.canonical_actor_id(String(data.get("selected_actor_id", "cleric")))
	if data.has("active_event") and typeof(data["active_event"]) == TYPE_DICTIONARY and not (data["active_event"] as Dictionary).is_empty():
		active_event = (data["active_event"] as Dictionary).duplicate(true)
	if data.has("pending_combat") and typeof(data["pending_combat"]) == TYPE_DICTIONARY and not (data["pending_combat"] as Dictionary).is_empty():
		pending_combat = (data["pending_combat"] as Dictionary).duplicate(true)
	encounter_state = int(data.get("encounter_state", TravelTypes.EncounterState.ACTIVE if not active_event.is_empty() else TravelTypes.EncounterState.NONE))
	if ctrl and not active_event.is_empty():
		var env: Node = ctrl.get("environment")
		var anchor: Vector2 = ctrl.call("_current_world_anchor") if ctrl.has_method("_current_world_anchor") else Vector2(400, TravelEnvironment.PATH_Y)
		var dir: int = int(ctrl.get("progress").direction)
		_spawn_event_creatures(active_event.get("creatures", []), anchor, dir, env)
		ctrl.get("progress").paused = true
		active_event["actions"] = get_available_actions(ctrl)
		encounter_opened.emit(active_event)
