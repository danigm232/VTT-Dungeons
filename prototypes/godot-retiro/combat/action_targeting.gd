extends RefCounted
## Explicit target contract shared by UI and rules. Unknown directed abilities
## remain creature-targeted; a guided resolution never implies target-free.
const PERSONAL := ["detect-magic","shield","light-torch","harpy-song","drink-potion","torch","channel-life","arcane-recovery","steady-aim","short-rest","dip-weapon","light-cantrip","cunning-dash","thaumaturgy"]
const ALLIES := ["healing-word","bless","shield-of-faith","feather-fall","stabilize","guidance"]
const BASIC := {
	"dash":"none","disengage":"none","dodge":"none","hide":"none","ready":"none",
	"search":"point","study":"none","improvise":"none","withdraw":"none",
	"end-concentration":"self","help":"ally","influence":"creature","use-object":"object",
	"grapple":"enemy","shove":"enemy","drink-potion":"self","stabilize":"ally","short-rest":"none","end-turn":"none",
	"talk":"none","pick-lock":"object","disarm-trap":"object","sleight-of-hand":"creature",
	"climb":"point","swim":"point","jump":"point","throw-object":"point","dip-weapon":"self",
	"torch":"self","sit":"none","prone":"none","mage-hand":"point","prestidigitation":"point"
}
const LABELS := {"none":"Sin objetivo","self":"Sobre ti","point":"Casilla / área","ally":"Aliado o tú","enemy":"Enemigo","creature":"Criatura","object":"Objeto"}
static func mode(action: Dictionary) -> String:
	if action.has("target_mode"): return str(action.target_mode)
	var id:=str(action.get("id","")).trim_suffix("-exploration")
	if id in PERSONAL: return "self"
	if id in ALLIES or action.get("healing",false): return "ally"
	if action.get("target","")=="object": return "object"
	if action.get("targeting","")=="point" or action.get("target","")=="point": return "point"
	if BASIC.has(id): return BASIC[id]
	return "creature" if action.get("resolution","")=="guided" else "enemy"
static func allows_free_cast(action: Dictionary) -> bool:
	if mode(action) not in ["enemy","ally","creature"]: return false
	# Permitir también ataques con armas (lanzar hacha, arco, cuerpo a cuerpo) fuera de combate según D&D 5e / BG3 (a43f3417)
	return action.get("magical",false) or action.get("kind","") in ["spell","cantrip"] or str(action.get("resource",{}).get("id","")).begins_with("spell-slot") or action.has("attackBonus") or action.has("damageDice")

static func label(action: Dictionary) -> String: return LABELS.get(mode(action),"Criatura")
static func geometry(action: Dictionary) -> Dictionary:
	var id:=str(action.get("id","")).trim_suffix("-exploration")
	match id:
		"burning-hands": return {"shape":"cone","radius":4.5,"placement":"direction"}
		"fog-cloud": return {"shape":"circle","radius":6.0,"placement":"point"}
		"detect-magic": return {"shape":"circle","radius":9.0,"placement":"self"}
		"harpy-song": return {"shape":"circle","radius":90.0,"placement":"self"}
		"search","jump": return {"shape":"cell","radius":.75,"placement":"point"}
	return {"shape":"cell","radius":.75,"placement":"point"} if mode(action)=="point" else {}

static func jump_metrics(actor: Dictionary) -> Dictionary:
	var fue := clampi(int(actor.get("abilities", {}).get("FUE", 10)), 1, 30)
	var running_m := snappedf(maxf(1.5, float(fue) * 0.3048), 0.1)
	var standing_m := snappedf(running_m * 0.5, 0.1)
	var mod := floori(float(fue - 10) / 2.0)
	var high_m := snappedf(maxf(0.3, float(3 + mod) * 0.3048), 0.1)
	return {"fue": fue, "running_m": running_m, "standing_m": standing_m, "high_m": high_m, "runup_m": 2.4}

static func _clear_floor_at(tok: CharacterBody3D, pos: Vector3, ref_y: float) -> Dictionary:
	var space := tok.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, maxf(ref_y, pos.y) + 2.6, pos.z), Vector3(pos.x, minf(ref_y, pos.y) - 4.5, pos.z), 1, [tok.get_rid()])
	return space.intersect_ray(q)

static func _path_blocked(tok: CharacterBody3D, a: Vector3, b: Vector3, y_off: float = 0.85) -> bool:
	var space := tok.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * y_off, b + Vector3.UP * y_off, 1, [tok.get_rid()])
	return not space.intersect_ray(q).is_empty()

static func start_jump_to(tok: CharacterBody3D, world_target: Vector3, metrics: Dictionary, combat_ctrl = null, actor_id: String = "") -> String:
	if not is_instance_valid(tok): return "Ficha no disponible"
	if bool(tok.get("is_defeated")): return "El personaje está derrotado"
	if tok.has_method("is_resting_on_prop") and bool(tok.call("is_resting_on_prop")):
		tok.call("stand_from_bed")
	tok.set("is_sitting", false)
	tok.set("is_prone", false)
	var origin: Vector3 = tok.global_position
	var flat := Vector3(world_target.x - origin.x, 0.0, world_target.z - origin.z)
	var dist := flat.length()
	if dist < 0.28:
		if tok.has_method("_start_jump"): tok.call("_start_jump")
		return ""
	var running_m := float(metrics.get("running_m", 3.0))
	var standing_m := float(metrics.get("standing_m", 1.5))
	if dist > running_m + 0.15:
		return "Fuera de alcance (%.1f m). Con carrerilla: máx. %.1f m (FUE %d)." % [dist, running_m, int(metrics.get("fue", 10))]
	var hit := _clear_floor_at(tok, world_target, origin.y)
	var landing := world_target
	if not hit.is_empty():
		landing = Vector3(world_target.x, float(hit.position.y), world_target.z)
	elif absf(world_target.y - origin.y) > 2.2:
		return "No hay suelo válido en ese destino."
	var high_lim := maxf(float(metrics.get("high_m", 1.2)) + 0.75, 1.35)
	if landing.y - origin.y > high_lim or origin.y - landing.y > 4.2:
		return "Desnivel demasiado pronunciado para saltar allí."
	if _path_blocked(tok, origin, landing, 1.35):
		return "Hay un muro u obstáculo alto en la trayectoria."
	var dir := flat / dist
	var needs_runup := dist > standing_m + 0.08
	var runup_spot := Vector3.ZERO
	if needs_runup:
		var back := -dir
		var candidates := [back, back.rotated(Vector3.UP, PI * 0.25), back.rotated(Vector3.UP, -PI * 0.25)]
		var found := false
		for bdir: Vector3 in candidates:
			for try_d: float in [minf(2.6, maxf(1.8, dist * 0.75)), 1.65]:
				var probe: Vector3 = origin + bdir * try_d
				if _path_blocked(tok, origin, probe, 0.75):
					continue
				var ghit := _clear_floor_at(tok, probe, origin.y)
				if ghit.is_empty():
					continue
				var gy := float(ghit.position.y)
				if absf(gy - origin.y) > 0.70:
					continue
				runup_spot = Vector3(probe.x, gy, probe.z)
				found = true
				break
			if found:
				break
		if not found:
			return "Sin espacio detrás para coger carrerilla (en parado máx. %.1f m)." % standing_m
	if combat_ctrl and combat_ctrl.get("rules") and bool(combat_ctrl.rules.active) and not actor_id.is_empty():
		var rules = combat_ctrl.rules
		if str(rules.current_id()) != actor_id:
			return "No es tu turno de combate."
		var me: Dictionary = rules.actors.get(actor_id, {})
		var move_left := float(me.get("movement", 0.0))
		if dist > move_left + 0.15:
			return "Movimiento restante insuficiente (%.1f m disponibles)." % move_left
		rules.spend_movement(actor_id, dist, bool(me.get("difficult", false)))
	var dur := clampf(0.46 + dist * 0.08, 0.48, 0.74)
	var peak := clampf(0.68 + dist * 0.16, 0.72, 1.40)
	var plan := {
		"phase": "backoff" if needs_runup else "leap",
		"elapsed": 0.0,
		"t": 0.0,
		"dur": dur,
		"peak": peak,
		"start": origin,
		"takeoff": origin,
		"runup": runup_spot,
		"end": landing,
		"fwd": dir,
		"runup_used": needs_runup,
	}
	tok.set_meta("_jump_plan", plan)
	if tok.has_method("face_world_direction"):
		tok.call("face_world_direction", -dir if needs_runup else dir)
	if not needs_runup:
		_begin_leap(tok, plan)
	return ""

static func _begin_leap(tok: CharacterBody3D, plan: Dictionary) -> void:
	plan["phase"] = "leap"
	plan["t"] = 0.0
	plan["start"] = tok.global_position
	tok.set("is_jumping", true)
	tok.set("jump_timer", 0.0)
	tok.set("jump_duration", float(plan.dur))
	tok.set("jump_peak_height", float(plan.peak))
	tok.set("action_anim_name", "jump")
	tok.set("action_lock_timer", float(plan.dur))
	var dir: Vector3 = plan.fwd
	if tok.has_method("face_world_direction"):
		tok.call("face_world_direction", dir)
	if tok.has_method("_resolve_and_apply_clip"):
		tok.call("_resolve_and_apply_clip", "jump", str(tok.get("facing_dir")), true)

static func has_manual_move(tok: CharacterBody3D) -> bool:
	if tok.get("input_override") is Vector2 and (tok.get("input_override") as Vector2).length_squared() > 0.04:
		return true
	if tok.has_method("_camera_allows_keyboard") and bool(tok.call("_camera_allows_keyboard")) and not bool(tok.get("is_npc")):
		var Prefs = preload("res://player/player_preferences.gd")
		if not Prefs.is_capturing_key():
			if Input.is_action_pressed("ui_right") or Prefs.is_held("move_right") or Input.is_action_pressed("ui_left") or Prefs.is_held("move_left") or Input.is_action_pressed("ui_down") or Prefs.is_held("move_down") or Input.is_action_pressed("ui_up") or Prefs.is_held("move_up"):
				return true
	return false

static func tick_jump_plan(tok: CharacterBody3D, delta: float) -> Dictionary:
	var plan_v = tok.get_meta("_jump_plan", null)
	if not (plan_v is Dictionary):
		return {"active": false}
	var plan: Dictionary = plan_v
	var phase := str(plan.get("phase", "leap"))
	plan["elapsed"] = float(plan.get("elapsed", 0.0)) + delta
	if phase == "backoff":
		var target: Vector3 = plan.runup
		var to := Vector3(target.x - tok.global_position.x, 0.0, target.z - tok.global_position.z)
		if to.length() <= 0.18 or float(plan.elapsed) > 1.35:
			plan["phase"] = "runup"
			plan["elapsed"] = 0.0
			if tok.has_method("face_world_direction"):
				tok.call("face_world_direction", Vector3(plan.takeoff.x - tok.global_position.x, 0.0, plan.takeoff.z - tok.global_position.z))
			return {"active": true, "input_dir": Vector2(0, -1), "desired_state": "run"}
		var step_dir := to.normalized()
		if tok.has_method("face_world_direction"):
			tok.call("face_world_direction", step_dir)
		tok.velocity = Vector3(step_dir.x * 4.2, -1.0, step_dir.z * 4.2)
		tok.move_and_slide()
		return {"active": true, "input_dir": Vector2(step_dir.x, step_dir.z), "desired_state": "walk"}
	elif phase == "runup":
		var target: Vector3 = plan.takeoff
		var to := Vector3(target.x - tok.global_position.x, 0.0, target.z - tok.global_position.z)
		var spd := clampf(float(tok.get("speed")) * 1.65, 5.4, 7.8)
		if to.length() <= 0.24 or float(plan.elapsed) > 1.25:
			_begin_leap(tok, plan)
			return {"active": true, "input_dir": Vector2(0, -1), "desired_state": "jump"}
		var step_dir := to.normalized()
		if tok.has_method("face_world_direction"):
			tok.call("face_world_direction", step_dir)
		tok.velocity = Vector3(step_dir.x * spd, -1.0, step_dir.z * spd)
		tok.move_and_slide()
		return {"active": true, "input_dir": Vector2(step_dir.x, step_dir.z), "desired_state": "run"}
	else:
		var t := float(plan.get("t", 0.0)) + delta
		var dur := maxf(0.1, float(plan.get("dur", 0.56)))
		plan["t"] = t
		var frac := clampf(t / dur, 0.0, 1.0)
		var start_p: Vector3 = plan.start
		var end_p: Vector3 = plan.end
		var next_pos := start_p.lerp(end_p, frac)
		next_pos.y = lerpf(start_p.y, end_p.y, frac)
		tok.global_position = next_pos
		tok.set("is_jumping", true)
		tok.set("jump_timer", t)
		if frac >= 1.0:
			tok.global_position = end_p
			tok.velocity = Vector3.ZERO
			tok.set("is_jumping", false)
			tok.set("jump_timer", 0.0)
			tok.set("action_lock_timer", 0.0)
			tok.remove_meta("_jump_plan")
			return {"active": false, "finished": true}
		return {"active": true, "input_dir": Vector2.ZERO, "desired_state": "jump"}

static func footprint(action: Dictionary,origin: Vector3,point: Vector3) -> PackedVector3Array:
	var spec:=geometry(action); var result:=PackedVector3Array()
	if spec.is_empty(): return result
	var radius: float=spec.radius
	var center:=origin if spec.placement=="self" else point
	if spec.shape=="cone":
		var forward:=point-origin; forward.y=0
		if forward.length_squared()<.001: forward=Vector3.FORWARD
		forward=forward.normalized(); var side:=Vector3(-forward.z,0,forward.x)
		result.append_array([origin,origin+forward*radius+side*radius*.5,origin+forward*radius-side*radius*.5])
	elif spec.shape=="circle":
		for i in range(64): result.append(center+Vector3(cos(TAU*i/64.0)*radius,0,sin(TAU*i/64.0)*radius))
	else:
		var x:=floorf(center.x/1.5)*1.5; var z:=floorf(center.z/1.5)*1.5
		for offset in [Vector3.ZERO,Vector3(1.5,0,0),Vector3(1.5,0,1.5),Vector3(0,0,1.5)]: result.append(Vector3(x,center.y,z)+offset)
	return result
static func accepts(action: Dictionary,actor: Dictionary,target: Dictionary) -> bool:
	if target.is_empty(): return false
	match mode(action):
		"self": return actor.id==target.id
		"ally": return actor.kind==target.kind
		# Offensive actions prefer enemies in the UI. Preserve the table's
		# existing ability to deliberately attack another creature or oneself.
		"enemy": return true
	return true
