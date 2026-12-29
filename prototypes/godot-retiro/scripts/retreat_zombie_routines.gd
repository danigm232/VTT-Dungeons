class_name RetreatZombieRoutines
extends Node

# Rutinas ambientales de los tres marineros ahogados de la playa (Retiro).
# Solo dan vida visual a las fichas ya reveladas: no persiguen, no atacan, no cambian
# estadísticas ni reglas. Se pausan con el combate, con la pausa de autonomía del DM,
# con un diálogo abierto o si la ficha cae/está en transición.

const NODE_NAMES := ["ZombieToken", "ZombieBeach2", "ZombieBeach3"]
const LEASH := 4.6               # radio máximo respecto al punto de reposo (m)
const HERO_STANDOFF := 5.5       # nunca se acercan más a un héroe vivo (m)
const HERO_NOTICE := 13.0        # distancia a la que giran para mirar al grupo (m)
const SHAMBLE_SPEED_FACTOR := 0.34
const CHASE_SPEED_FACTOR := 0.62
const CRAB_CATCH_RADIUS := 1.05
const CRAB_DEVOUR_SECONDS := 3.85
const ARRIVE_RADIUS := 0.45
const STUCK_SECONDS := 1.4

# Rutinas: id → [etiqueta DM, peso]
const ROUTINES := {
	"tambaleo": ["Tambalearse por la orilla", 3.6],
	"acecho": ["Acechar el mar", 2.2],
	"vigilia": ["Quedarse inmóvil", 1.8],
	"corrillo": ["Juntarse con otro marinero", 1.4],
	"cazar_cangrejo": ["Cazar y devorar cangrejo", 2.6],
	"mirar_grupo": ["Girarse hacia el grupo", 0.0], # solo reactiva
}

var enabled := true
var _states: Dictionary = {}
var _base_speed: Dictionary = {}
var _crabs: Dictionary = {}        # node_name -> {node, legs, claws, pos, dir, phase, zig_timer}
var _rng := RandomNumberGenerator.new()
var _main: Node
var last_routine: Dictionary = {}   # id de nodo → rutina en curso (para el DM y las pruebas)

func _ready() -> void:
	_rng.randomize()
	_main = get_parent()
	set_physics_process(true)

func routine_of(node_name: String) -> String:
	return str(last_routine.get(node_name, ""))

func start_crab_hunt(node_name: String = "ZombieToken") -> bool:
	if _main == null or not enabled or _suspended():
		return false
	var token := _main.get_node_or_null(node_name) as CharacterBody3D
	if token == null or not _active(token) or not _supports_crab_hunt(token):
		return false
	var st := _state_for(token)
	st.routine = "cazar_cangrejo"
	st.crab_phase = "chase"
	st.timer = 4.2
	st.stuck = 0.0
	_spawn_beach_crab(token, st)
	last_routine[node_name] = "cazar_cangrejo"
	return _crabs.has(node_name)

func has_active_crab(node_name: String = "ZombieToken") -> bool:
	return _crabs.has(node_name) and is_instance_valid(_crabs[node_name].get("node"))

func _exit_tree() -> void:
	for k in _crabs.keys():
		_clear_crab(k)

func _supports_crab_hunt(token: CharacterBody3D) -> bool:
	var prof = token.get("char_profile")
	return prof is Dictionary and (prof.get("clips", {}).has("crab_hunt") or prof.get("dir_states", {}).has("crab_hunt"))

func set_enabled(value: bool) -> void:
	enabled = value
	if not value:
		_release_all()

func _physics_process(delta: float) -> void:
	if _main == null:
		return
	if not enabled or _suspended():
		_release_all()
		return
	var tokens := _tokens()
	for token: CharacterBody3D in tokens:
		_tick(token, tokens, delta)

func _tokens() -> Array:
	var out: Array = []
	for node_name in NODE_NAMES:
		var token := _main.get_node_or_null(node_name) as CharacterBody3D
		if token != null and is_instance_valid(token):
			out.append(token)
	return out

func _suspended() -> bool:
	var ui = _main.get("vtt_ui")
	if ui != null and is_instance_valid(ui) and bool(ui.get("combat_active")):
		return true
	var residents = _main.get("retreat_residents")
	if residents != null and is_instance_valid(residents):
		if bool(residents.get("autonomy_paused")):
			return true
		if residents.has_method("has_open_dialogue") and bool(residents.call("has_open_dialogue")):
			return true
	return false

func _release_all() -> void:
	for node_name in NODE_NAMES:
		var token := _main.get_node_or_null(node_name) as CharacterBody3D if _main else null
		if token != null:
			_release(token)

func _release(token: CharacterBody3D) -> void:
	var key := str(token.name)
	_clear_crab(key)
	if _states.has(key) and _states[key].get("driving", false):
		token.set("input_override", Vector2.ZERO)
		_states[key]["driving"] = false
	if _base_speed.has(key):
		token.set("speed", _base_speed[key])
	if str(token.get("action_anim_name")) == "crab_hunt":
		token.set("action_lock_timer", 0.0)
		token.set("action_anim_name", "")
	last_routine.erase(key)

func _state_for(token: CharacterBody3D) -> Dictionary:
	var key := str(token.name)
	if not _states.has(key):
		_states[key] = {"home": token.global_position, "routine": "vigilia", "timer": _rng.randf_range(0.6, 2.2),
			"target": token.global_position, "driving": false, "stuck": 0.0, "last": token.global_position, "crab_phase": ""}
		_base_speed[key] = float(token.get("speed"))
	return _states[key]

func _active(token: CharacterBody3D) -> bool:
	if not token.visible or bool(token.get("is_defeated")) or bool(token.get("is_transitioning")):
		return false
	if bool(token.get("is_sitting")) or bool(token.get("is_prone")) or bool(token.get("is_jumping")):
		return false
	return str(token.get_meta("npc_condition_pose", "")).is_empty()

func _tick(token: CharacterBody3D, all_tokens: Array, delta: float) -> void:
	if not _active(token):
		_release(token)
		_states.erase(str(token.name))   # al reaparecer fija un nuevo punto de reposo
		return
	var key := str(token.name)
	var st := _state_for(token)
	var pos := token.global_position
	# Si el DM los recoloca lejos, adoptan la nueva orilla como reposo.
	if Vector2(pos.x - st.home.x, pos.z - st.home.z).length() > LEASH + 2.0:
		st.home = pos
	var hero := _nearest_hero(pos)
	var hero_dist: float = INF if hero == null else _flat(hero.global_position - pos).length()

	st.timer -= delta
	var routine: String = st.routine
	if routine == "cazar_cangrejo":
		_tick_crab_hunt(token, st, hero, hero_dist, delta)
		last_routine[key] = st.routine
		return
	if bool(token.get("in_deep_water")):
		routine = "tambaleo"
		st.target = st.home
		st.timer = maxf(st.timer, 0.5)
	elif hero != null and hero_dist <= HERO_NOTICE and routine != "mirar_grupo" and st.timer <= 0.0 and _rng.randf() < 0.55:
		routine = "mirar_grupo"
		st.timer = _rng.randf_range(2.4, 4.6)
	elif st.timer <= 0.0:
		routine = _pick(token, all_tokens, st)
		st.timer = _duration(routine)
	if routine != st.routine:
		st.routine = routine
		st.stuck = 0.0
		if routine == "tambaleo" and not bool(token.get("in_deep_water")):
			st.target = _wander_point(st.home, pos)
		elif routine == "corrillo":
			st.target = _group_point(token, all_tokens, st.home)
		elif routine == "cazar_cangrejo":
			st.crab_phase = "chase"
			st.timer = 4.2
			_spawn_beach_crab(token, st)
	last_routine[key] = routine

	match routine:
		"tambaleo", "corrillo":
			_walk_to(token, st, hero, hero_dist, delta)
		"cazar_cangrejo":
			_tick_crab_hunt(token, st, hero, hero_dist, delta)
		"acecho":
			_hold(token, st, _facing_for_sea(), true)
		"mirar_grupo":
			if hero != null:
				_hold(token, st, _flat(hero.global_position - pos), true)
			else:
				st.timer = 0.0
		_:
			_hold(token, st, Vector3.ZERO, false)

func _pick(token: CharacterBody3D, all_tokens: Array, st: Dictionary) -> String:
	var total := 0.0
	var weights: Dictionary = {}
	for id in ROUTINES:
		var w: float = ROUTINES[id][1]
		if w <= 0.0:
			continue
		if id == "corrillo" and all_tokens.size() < 2:
			w = 0.0
		if id == "cazar_cangrejo" and not _supports_crab_hunt(token):
			w = 0.0
		if id == st.routine:
			w *= 0.35   # evita repetir la misma tarea
		weights[id] = w
		total += w
	var roll := _rng.randf() * total
	for id in weights:
		roll -= weights[id]
		if roll <= 0.0:
			return id
	return "vigilia"

func _duration(routine: String) -> float:
	match routine:
		"tambaleo": return _rng.randf_range(4.5, 8.0)
		"corrillo": return _rng.randf_range(5.0, 8.5)
		"acecho": return _rng.randf_range(3.0, 6.0)
		_: return _rng.randf_range(2.5, 5.5)

func _wander_point(home: Vector3, from: Vector3) -> Vector3:
	for _i in range(8):
		var angle := _rng.randf() * TAU
		var radius := _rng.randf_range(1.2, LEASH * 0.9)
		var p := Vector3(home.x + cos(angle) * radius, from.y, home.z + sin(angle) * radius)
		if _flat(p - from).length() >= 1.1:
			return p
	return home

func _group_point(token: CharacterBody3D, all_tokens: Array, home: Vector3) -> Vector3:
	var mates: Array = []
	for other: CharacterBody3D in all_tokens:
		if other != token and other.visible and not bool(other.get("is_defeated")):
			mates.append(other)
	if mates.is_empty():
		return home
	var mate: CharacterBody3D = mates[_rng.randi() % mates.size()]
	var mp := mate.global_position
	var off := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
	if off.length() < 0.7:
		off = Vector3(0.9, 0.0, 0.0)
	var p := mp + off
	# Respeta la correa del propio zombi respecto a su reposo.
	var rel := _flat(p - home)
	if rel.length() > LEASH:
		p = home + rel.normalized() * LEASH
	return Vector3(p.x, token.global_position.y, p.z)

func _walk_to(token: CharacterBody3D, st: Dictionary, hero: Node3D, hero_dist: float, delta: float) -> void:
	var pos := token.global_position
	var to_target := _flat(st.target - pos)
	var blocked_by_hero := false
	if hero != null and hero_dist <= HERO_STANDOFF:
		# Nada que reduzca la distancia al héroe dentro del perímetro de respeto.
		var step_pos := pos + to_target.normalized() * 0.4
		blocked_by_hero = _flat(hero.global_position - step_pos).length() < hero_dist - 0.01
	if to_target.length() <= ARRIVE_RADIUS or blocked_by_hero:
		st.timer = minf(st.timer, 0.2)
		st.routine = "vigilia"
		_hold(token, st, Vector3.ZERO, false)
		return
	var moved := _flat(pos - st.last).length()
	st.last = pos
	st.stuck = st.stuck + delta if moved < 0.012 else 0.0
	if st.stuck >= STUCK_SECONDS:
		st.stuck = 0.0
		st.target = _wander_point(st.home, pos)
		return
	var key := str(token.name)
	var base: float = _base_speed.get(key, float(token.get("speed")))
	token.set("speed", base * SHAMBLE_SPEED_FACTOR)
	st.driving = true
	token.set("input_override", _world_to_input(token, to_target.normalized()))
	token.set("npc_ai_timer", 0.5)   # postura relajada mientras camina

func _hold(token: CharacterBody3D, st: Dictionary, face: Vector3, menace: bool) -> void:
	var key := str(token.name)
	if st.driving:
		token.set("input_override", Vector2.ZERO)
		st.driving = false
	if _base_speed.has(key):
		token.set("speed", _base_speed[key])
	if face.length_squared() > 0.01:
		var input := _world_to_input(token, face.normalized())
		if input != Vector2.ZERO and token.has_method("_set_movement_facing"):
			token.call("_set_movement_facing", input)
	# El ciclo ambiente del token: 0-5 s reposo, 5-8 s postura de amenaza.
	token.set("npc_ai_timer", 5.3 if menace else 1.0)

func _facing_for_sea() -> Vector3:
	# La playa mira al sur: los ahogados vuelven la vista al mar del que salieron.
	return Vector3(0.0, 0.0, 1.0)

func _nearest_hero(from: Vector3) -> Node3D:
	var party = _main.get("party")
	if party == null:
		return null
	var best: Node3D = null
	var best_d := INF
	for hero in party:
		var h := hero as Node3D
		if h == null or not is_instance_valid(h) or not h.visible or bool(h.get("is_defeated")):
			continue
		var d := _flat(h.global_position - from).length()
		if d < best_d:
			best_d = d
			best = h
	return best

func _world_to_input(token: CharacterBody3D, world_dir: Vector3) -> Vector2:
	var cam: Camera3D = token.get("camera") as Camera3D
	if cam == null:
		cam = token.get_viewport().get_camera_3d()
	var axis_x := Vector3(1.0, 0.0, 0.0)
	var axis_y := Vector3(0.0, 0.0, 1.0)
	if cam != null and cam.has_method("screen_vector_to_world"):
		axis_x = _flat(cam.call("screen_vector_to_world", Vector2(1.0, 0.0)))
		axis_y = _flat(cam.call("screen_vector_to_world", Vector2(0.0, 1.0)))
	elif cam != null:
		var b := cam.global_transform.basis
		axis_x = _flat(Vector3(b.x.x, 0.0, b.x.z))
		axis_y = _flat(Vector3(b.z.x, 0.0, b.z.z))
	if axis_x.length_squared() < 0.0001 or axis_y.length_squared() < 0.0001:
		return Vector2(world_dir.x, world_dir.z).normalized()
	var v := Vector2(world_dir.dot(axis_x.normalized()), world_dir.dot(axis_y.normalized()))
	return v.normalized() if v.length_squared() > 0.0001 else Vector2.ZERO

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _spawn_beach_crab(token: CharacterBody3D, st: Dictionary) -> void:
	var key := str(token.name)
	_clear_crab(key)
	var pos := token.global_position
	var hero := _nearest_hero(pos)
	var spawn_dir := Vector3(1.0, 0.0, 0.35).normalized()
	for _i in range(6):
		var ang := _rng.randf() * TAU
		var cand_dir := Vector3(cos(ang), 0.0, sin(ang))
		var cand_pos := pos + cand_dir * _rng.randf_range(2.1, 2.9)
		if _flat(cand_pos - st.home).length() <= LEASH * 0.95:
			if hero == null or _flat(cand_pos - hero.global_position).length() > HERO_STANDOFF * 0.85:
				spawn_dir = cand_dir
				break
	var crab_pos := Vector3(pos.x + spawn_dir.x * 2.3, pos.y + 0.02, pos.z + spawn_dir.z * 2.3)

	var crab := Node3D.new()
	crab.name = "BeachCrab_" + key
	crab.position = crab_pos
	crab.scale = Vector3.ONE * 1.45

	var mat_shell := StandardMaterial3D.new()
	mat_shell.albedo_color = Color("#8c3828")
	mat_shell.roughness = 0.42
	mat_shell.metallic_specular = 0.38

	var body := MeshInstance3D.new()
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.095; b_cyl.bottom_radius = 0.085; b_cyl.height = 0.05
	b_cyl.radial_segments = 8
	body.mesh = b_cyl
	body.material_override = mat_shell
	body.scale = Vector3(1.28, 1.0, 0.95)
	body.position = Vector3(0.0, 0.045, 0.0)
	crab.add_child(body)

	var claws: Array[Node3D] = []
	var legs: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var claw := MeshInstance3D.new()
		var cl_box := BoxMesh.new()
		cl_box.size = Vector3(0.075, 0.036, 0.048)
		claw.mesh = cl_box
		claw.material_override = mat_shell
		claw.position = Vector3(side * 0.105, 0.05, 0.085)
		claw.rotation_degrees.y = side * -28.0
		crab.add_child(claw)
		claws.append(claw)

		for li in [-1, 0, 1]:
			var leg := MeshInstance3D.new()
			var l_box := BoxMesh.new()
			l_box.size = Vector3(0.105, 0.018, 0.02)
			leg.mesh = l_box
			leg.material_override = mat_shell
			leg.position = Vector3(side * 0.12, 0.026, float(li) * 0.04 - 0.01)
			leg.rotation_degrees = Vector3(0.0, side * float(li) * 14.0, side * -26.0)
			crab.add_child(leg)
			legs.append(leg)

	var sh := MeshInstance3D.new()
	var sh_pl := PlaneMesh.new()
	sh_pl.size = Vector2(0.36, 0.32)
	sh.mesh = sh_pl
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.03, 0.05, 0.06, 0.48)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = sh_mat
	sh.position = Vector3(0.0, 0.012, 0.0)
	crab.add_child(sh)

	_main.add_child(crab)
	_crabs[key] = {
		"node": crab, "legs": legs, "claws": claws,
		"pos": crab_pos, "dir": spawn_dir, "phase": 0.0, "zig_timer": 0.55
	}

func _clear_crab(key: String) -> void:
	if not _crabs.has(key):
		return
	var entry: Dictionary = _crabs[key]
	var node: Node = entry.get("node")
	if is_instance_valid(node):
		node.queue_free()
	_crabs.erase(key)

func _tick_crab_hunt(token: CharacterBody3D, st: Dictionary, hero: Node3D, hero_dist: float, delta: float) -> void:
	var key := str(token.name)
	var pos := token.global_position
	if st.get("crab_phase", "") == "devour":
		if st.driving:
			token.set("input_override", Vector2.ZERO)
			st.driving = false
		if _base_speed.has(key):
			token.set("speed", _base_speed[key])
		if st.timer <= 0.0 and float(token.get("action_lock_timer")) <= 0.02:
			st.crab_phase = ""
			st.routine = "vigilia"
			st.timer = _rng.randf_range(2.2, 4.2)
		return

	if not _crabs.has(key) or not is_instance_valid(_crabs[key].get("node")):
		st.crab_phase = ""
		st.routine = "vigilia"
		st.timer = 1.5
		return

	var entry: Dictionary = _crabs[key]
	var crab: Node3D = entry["node"]
	var crab_pos: Vector3 = crab.global_position
	var to_crab := _flat(crab_pos - pos)
	var dist := to_crab.length()

	# Respetar siempre el perímetro de los héroes y el agua profunda.
	var blocked_by_hero := false
	if hero != null and hero_dist <= HERO_STANDOFF and dist > 0.05:
		var step_pos := pos + to_crab.normalized() * 0.4
		blocked_by_hero = _flat(hero.global_position - step_pos).length() < hero_dist - 0.01
	if blocked_by_hero or bool(token.get("in_deep_water")):
		_clear_crab(key)
		st.crab_phase = ""
		st.routine = "vigilia"
		st.timer = 1.5
		_hold(token, st, Vector3.ZERO, false)
		return

	# Animar la huida lateral en zig-zag del cangrejo 3D (siempre más lento que el zombi para que lo alcance).
	entry["phase"] = float(entry["phase"]) + delta * 15.0
	entry["zig_timer"] = float(entry["zig_timer"]) - delta
	var away := to_crab.normalized() if dist > 0.05 else Vector3(1.0, 0.0, 0.0)
	if float(entry["zig_timer"]) <= 0.0:
		entry["zig_timer"] = _rng.randf_range(0.35, 0.65)
		var side_sign := -1.0 if _rng.randf() < 0.5 else 1.0
		var perp := Vector3(-away.z, 0.0, away.x) * side_sign
		entry["dir"] = (away * 0.55 + perp * 0.85).normalized()
	var flee_dir: Vector3 = entry["dir"]
	var crab_speed := 1.15 if st.timer > 1.2 else 0.35
	var next_crab := crab_pos + flee_dir * crab_speed * delta
	if _flat(next_crab - st.home).length() > LEASH * 0.92:
		var back := _flat(st.home - crab_pos).normalized()
		entry["dir"] = back
		next_crab = crab_pos + back * crab_speed * delta
	next_crab.y = pos.y + 0.02
	crab.global_position = next_crab
	crab.rotation.y = atan2(flee_dir.x, flee_dir.z) + PI * 0.5
	var ph: float = entry["phase"]
	for idx in range(entry["legs"].size()):
		var leg: Node3D = entry["legs"][idx]
		if is_instance_valid(leg):
			leg.rotation_degrees.z = (-26.0 if idx < 3 else 26.0) + sin(ph + float(idx) * 1.4) * 18.0
	for cidx in range(entry["claws"].size()):
		var claw: Node3D = entry["claws"][cidx]
		if is_instance_valid(claw):
			claw.rotation_degrees.x = sin(ph * 0.7 + float(cidx) * PI) * 16.0

	# ¿Alcanzó al cangrejo? Ocultar el cangrejo 3D y disparar la secuencia 2D completa de 24 fotogramas.
	if dist <= CRAB_CATCH_RADIUS or st.timer <= 0.0:
		_clear_crab(key)
		st.crab_phase = "devour"
		st.timer = CRAB_DEVOUR_SECONDS
		if st.driving:
			token.set("input_override", Vector2.ZERO)
			st.driving = false
		if _base_speed.has(key):
			token.set("speed", _base_speed[key])
		if dist > 0.05:
			var face_in := _world_to_input(token, to_crab.normalized())
			if face_in != Vector2.ZERO and token.has_method("_set_movement_facing"):
				token.call("_set_movement_facing", face_in)
		if token.has_method("play_action_animation"):
			token.call("play_action_animation", "crab_hunt", CRAB_DEVOUR_SECONDS)
		return

	# Persecución activa del marinero tras el cangrejo.
	var base: float = _base_speed.get(key, float(token.get("speed")))
	token.set("speed", base * CHASE_SPEED_FACTOR)
	st.driving = true
	token.set("input_override", _world_to_input(token, to_crab.normalized()))
	token.set("npc_ai_timer", 5.3)
