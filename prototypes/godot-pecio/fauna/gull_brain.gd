extends RefCounted

## Comportamiento de una gaviota (modelo: gull_model.gd). Estados:
##  perched -> walking -> alert -> takeoff -> flying -> landing -> perched
##  orbit (planeadora ambiental), away (oculta), arriving (llega volando a posarse).
## Se trabaja en el espacio local del padre del nodo. `update(dt, threats)` recibe posiciones GLOBALES de amenazas.

const Model = preload("res://fauna/gull_model.gd")

const BODY_Y := Model.BODY_Y

const REST := {
	"spread": 0.0, "ext_l": 0.0, "ext_r": 0.0, "flap": 0.0, "hand_flap": 0.0, "wrist_droop": 0.0, "sweep": 0.0,
	"aoa": 0.0, "pitch": 0.30, "roll": 0.0, "tuck": 0.0, "down": 0.0, "swing_l": 0.0, "swing_r": 0.0,
	"lift_l": 0.0, "lift_r": 0.0, "tail_spread": 0.0, "tail_pitch": 0.0, "head_yaw": 0.0, "head_pitch": 0.0,
	"head_roll": 0.0, "neck": 0.55, "beak": 0.0, "blink": 0.0, "puff": 0.0, "crouch": 0.0, "body_y": 0.0,
}
const DIRECT := ["flap", "hand_flap", "swing_l", "swing_r", "lift_l", "lift_r", "body_y", "blink"]
const RATES := {
	"head_yaw": 9.0, "head_pitch": 9.0, "head_roll": 6.0, "beak": 14.0, "puff": 8.0, "crouch": 10.0,
	"roll": 3.5, "pitch": 4.5, "neck": 6.0, "ext_l": 6.0, "ext_r": 6.0, "spread": 5.0, "tail_spread": 5.0,
	"tail_pitch": 5.0, "tuck": 3.0, "down": 6.0, "aoa": 5.0, "sweep": 3.0, "wrist_droop": 3.0,
}

var bird: Node3D
var state: String = "perched"
var cfg: Dictionary = {}
var rng := RandomNumberGenerator.new()
var present: bool = true

var home_pos := Vector3.ZERO
var home_yaw := 0.0
var ground_fn: Callable = Callable()
var _ground_off := 0.0
var _stand := Vector3.ZERO

var _t := 0.0
var _cur: Dictionary = REST.duplicate()
var _tgt: Dictionary = REST.duplicate()

# reposo
var _action := "look"
var _action_t := 0.0
var _action_dur := 1.0
var _look_yaw := 0.0
var _look_pitch := 0.0
var _side := 1.0
var _yaw_off := 0.0
var _peck_jabs := 2
var _blink_timer := 2.0
var _blink_t := -1.0
var _last_action := ""
var _cool := 0.0
var _alert_clear := 0.0

# amenaza (espacio local del padre)
var _threat := Vector3.ZERO
var _threat_valid := false

# caminar
var _walk_target := Vector3.ZERO
var _walk_ph := 0.0
var _walk_t := 0.0

# vuelo
var _pts := PackedVector3Array()
var _len := PackedFloat32Array()
var _s := 0.0
var _launch_t := 0.0
var _mode := "takeoff"   # takeoff | depart | arrive
var _flap_ph := 0.0
var _flap_amp := 0.0
var _burst_t := 0.0
var _glide_t := 2.0
var _prev_yaw := 0.0
var _omega := 0.0
var _flight_t := 0.0
var _approach_s := 0.0
var _replans := 0
var _settle := 0.0
var _vel_y := 0.0

# órbita (planeadora ambiental)
var _orbit: Dictionary = {}
var _ph: Array = [0.0, 0.0, 0.0, 0.0]


# ------------------------------------------------------------------------------
# Fábricas
# ------------------------------------------------------------------------------
static func create_perched(node: Node3D, pos: Vector3, yaw: float, config: Dictionary = {}, seed_v: float = 0.0):
	var br = (load("res://fauna/gull_brain.gd") as GDScript).new()
	br._init_common(node, config, seed_v)
	br.home_pos = pos
	br._stand = pos
	br.home_yaw = yaw
	node.position = pos
	node.rotation = Vector3(0.0, yaw, 0.0)
	if br.ground_fn.is_valid():
		br._ground_off = pos.y - float(br.ground_fn.call(pos.x, pos.z))
	br._begin_action("look")
	return br


## orbit: {center: Vector3, rx, rz, omega (rad/s) | speed (m/s), phase, dir (+1/-1), amp_y}
static func create_roamer(node: Node3D, orbit: Dictionary, config: Dictionary = {}, seed_v: float = 0.0):
	var br = (load("res://fauna/gull_brain.gd") as GDScript).new()
	br._init_common(node, config, seed_v)
	br.state = "orbit"
	br._orbit = orbit.duplicate()
	var rx := float(orbit.get("rx", 12.0))
	var rz := float(orbit.get("rz", 9.0))
	if not br._orbit.has("omega"):
		br._orbit["omega"] = float(orbit.get("speed", 5.5)) / maxf(2.0, (rx + rz) * 0.5)
	br._orbit["dir"] = float(orbit.get("dir", 1.0))
	br._orbit["phase"] = float(orbit.get("phase", seed_v))
	br._ph = [rng_seed_ph(seed_v, 1.0), rng_seed_ph(seed_v, 2.0), rng_seed_ph(seed_v, 3.0), rng_seed_ph(seed_v, 4.0)]
	node.position = br._orbit_pos(0.0)
	var p1: Vector3 = br._orbit_pos(0.1)
	node.rotation.y = atan2(p1.x - node.position.x, p1.z - node.position.z)
	br._prev_yaw = node.rotation.y
	br._cur["spread"] = 1.0
	br._cur["tuck"] = 1.0
	br._cur["neck"] = 0.2
	br._glide_t = br.rng.randf_range(1.0, 4.5)
	return br


static func rng_seed_ph(seed_v: float, k: float) -> float:
	return fposmod(sin(seed_v * 12.9898 + k * 78.233) * 43758.5453, 1.0) * TAU


func _init_common(node: Node3D, config: Dictionary, seed_v: float) -> void:
	bird = node
	cfg = config.duplicate()
	rng.seed = int(absf(seed_v) * 1000.0) + 7919
	ground_fn = cfg.get("ground_fn", Callable())
	_blink_timer = rng.randf_range(1.0, 4.0)
	_flap_ph = rng.randf() * TAU


func is_airborne() -> bool:
	return state in ["takeoff", "flying", "landing", "orbit", "arriving"]


func set_present(on: bool) -> void:
	if on == present:
		return
	present = on
	if state == "orbit":
		bird.visible = on
		return
	if on:
		if state == "away":
			_arrive()
	else:
		if state in ["perched", "walking", "alert"]:
			_threat_valid = false
			_takeoff("depart")
		elif state in ["takeoff", "flying", "landing", "arriving"]:
			_replan_depart()


# ------------------------------------------------------------------------------
# Bucle principal
# ------------------------------------------------------------------------------
func update(dt: float, threats: Array = []) -> void:
	if not is_instance_valid(bird):
		return
	dt = clampf(dt, 0.0, 0.1)
	if dt <= 0.0:
		return
	_t += dt
	_cool = maxf(0.0, _cool - dt)
	var tdist := _nearest_threat(threats)
	_tgt = REST.duplicate()
	match state:
		"perched":
			_update_perched(dt, tdist)
		"walking":
			_update_walking(dt, tdist)
		"alert":
			_update_alert(dt, tdist)
		"takeoff", "flying", "landing", "arriving":
			_update_flight(dt)
		"orbit":
			_update_orbit(dt)
		"away":
			pass
	if state != "away":
		_update_blink(dt)
		_apply_pose(dt)


func _nearest_threat(threats: Array) -> float:
	_threat_valid = false
	if threats.is_empty():
		return INF
	var me := bird.position
	var best := INF
	var par := bird.get_parent() as Node3D
	for t in threats:
		var tv: Vector3 = t
		if par != null and par.is_inside_tree():
			tv = par.to_local(tv)
		var d := Vector2(tv.x - me.x, tv.z - me.z).length()
		if d < best:
			best = d
			_threat = tv
			_threat_valid = true
	return best


func _update_blink(dt: float) -> void:
	if _blink_t >= 0.0:
		_blink_t += dt
		if _blink_t > 0.14:
			_blink_t = -1.0
			_blink_timer = rng.randf_range(1.8, 6.0)
		else:
			_tgt["blink"] = sin(_blink_t / 0.14 * PI)
	else:
		_blink_timer -= dt
		if _blink_timer <= 0.0:
			_blink_t = 0.0


func _apply_pose(dt: float) -> void:
	for k in _tgt.keys():
		var tv := float(_tgt[k])
		if k in DIRECT:
			_cur[k] = tv
		else:
			var r := float(RATES.get(k, 5.0))
			_cur[k] = lerpf(float(_cur.get(k, tv)), tv, 1.0 - exp(-r * dt))
	Model.set_pose(bird, _cur)


# ------------------------------------------------------------------------------
# Reposo
# ------------------------------------------------------------------------------
func _begin_action(a: String) -> void:
	_action = a
	_last_action = a
	_action_t = 0.0
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	match a:
		"look":
			_action_dur = rng.randf_range(0.7, 2.6)
			_look_yaw = rng.randf_range(-1.15, 1.15)
			_look_pitch = rng.randf_range(-0.22, 0.20)
		"preen":
			_action_dur = rng.randf_range(2.8, 5.0)
		"peck":
			_action_dur = rng.randf_range(1.8, 3.2)
			_peck_jabs = rng.randi_range(1, 3)
		"ruffle":
			_action_dur = 0.95
		"stretch":
			_action_dur = 2.6
		"call":
			_action_dur = rng.randf_range(1.5, 2.2)
		"shift":
			_action_dur = rng.randf_range(0.9, 1.6)
			_yaw_off = clampf(_yaw_off + rng.randf_range(-0.9, 0.9), -1.3, 1.3)
			_look_yaw = rng.randf_range(-0.5, 0.5)
		_:
			_action_dur = 1.0


func _pick_action() -> void:
	var opts: Array = [["look", 40.0], ["shift", 9.0], ["preen", 14.0], ["ruffle", 7.0], ["stretch", 5.0], ["call", 6.0]]
	if bool(cfg.get("ground_feeding", true)):
		opts.append(["peck", 11.0])
	if float(cfg.get("wander_radius", 0.0)) > 0.3:
		opts.append(["walk", 22.0])
	var total := 0.0
	for o in opts:
		if o[0] != _last_action or o[0] == "look":
			total += float(o[1])
	var r := rng.randf() * total
	for o in opts:
		if o[0] == _last_action and o[0] != "look":
			continue
		r -= float(o[1])
		if r <= 0.0:
			if o[0] == "walk":
				_start_walk()
			else:
				_begin_action(str(o[0]))
			return
	_begin_action("look")


func _idle_targets() -> void:
	var u := clampf(_action_t / maxf(0.01, _action_dur), 0.0, 1.0)
	var bell := sin(u * PI)
	_tgt["neck"] = 0.55
	match _action:
		"look":
			_tgt["head_yaw"] = _look_yaw
			_tgt["head_pitch"] = _look_pitch
			_tgt["head_roll"] = clampf(_look_yaw * 0.12, -0.2, 0.2)
		"shift":
			_tgt["head_yaw"] = _look_yaw
		"preen":
			_tgt["head_yaw"] = _side * 1.25
			_tgt["head_pitch"] = 0.62 + sin(_t * 17.0) * 0.07 * bell
			_tgt["head_roll"] = _side * 0.2
			_tgt["neck"] = 0.7
			_tgt["beak"] = maxf(0.0, sin(_t * 17.0)) * 0.12 * bell
			if _side > 0.0:
				_tgt["ext_l"] = 0.22 * bell
			else:
				_tgt["ext_r"] = 0.22 * bell
			_tgt["pitch"] = 0.26
		"peck":
			var jab := maxf(0.0, sin(u * PI * float(_peck_jabs)))
			_tgt["head_pitch"] = 1.05 * pow(jab, 0.7)
			_tgt["pitch"] = 0.16 + 0.1 * (1.0 - jab)
			_tgt["neck"] = 0.9
			_tgt["head_yaw"] = sin(u * 5.0) * 0.18
			_tgt["beak"] = 0.0 if jab > 0.8 else 0.12
		"ruffle":
			_tgt["puff"] = bell
			_tgt["spread"] = 0.22 * bell
			_tgt["flap"] = sin(_t * 32.0) * 0.14 * bell
			_tgt["tail_spread"] = 0.6 * bell
			_tgt["head_pitch"] = -0.05
		"stretch":
			var ex := _sm(u * 4.0) * (1.0 - _sm((u - 0.72) * 3.5))
			if _side > 0.0:
				_tgt["ext_l"] = ex
			else:
				_tgt["ext_r"] = ex
			_tgt["tail_spread"] = 0.6 * ex
			_tgt["head_pitch"] = -0.2 * ex
			_tgt["pitch"] = 0.5 * ex + 0.30 * (1.0 - ex)
		"call":
			var open := maxf(0.0, sin(u * TAU * 3.0)) * bell
			_tgt["head_pitch"] = -0.75 * _sm(u * 5.0) * (1.0 - _sm((u - 0.85) * 6.0))
			_tgt["neck"] = 1.0
			_tgt["beak"] = open
			_tgt["pitch"] = 0.62 * bell + 0.30 * (1.0 - bell)
			_tgt["puff"] = 0.25 * bell


func _sm(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _ground_y(x: float, z: float, fallback: float) -> float:
	if ground_fn.is_valid():
		return float(ground_fn.call(x, z)) + _ground_off
	return fallback


func _face_yaw(target_yaw: float, rate: float, dt: float) -> void:
	bird.rotation.y = lerp_angle(bird.rotation.y, target_yaw, 1.0 - exp(-rate * dt))


func _check_threat(tdist: float) -> bool:
	var flee_r := float(cfg.get("flee_radius", 3.4))
	var alert_r := float(cfg.get("alert_radius", 7.0))
	if tdist < flee_r and _cool <= 0.0:
		_takeoff("takeoff")
		return true
	if tdist < alert_r and _cool <= 0.0 and state != "alert":
		state = "alert"
		_alert_clear = 0.0
		return true
	return false


func _update_perched(dt: float, tdist: float) -> void:
	if _check_threat(tdist):
		return
	_action_t += dt
	if _action_t >= _action_dur:
		_pick_action()
		if state != "perched":
			return
	_face_yaw(home_yaw + _yaw_off, 2.2, dt)
	_idle_targets()
	_tgt["body_y"] = 0.0
	bird.position = Vector3(_stand.x, _ground_y(_stand.x, _stand.z, _stand.y), _stand.z)


func _update_alert(dt: float, tdist: float) -> void:
	var flee_r := float(cfg.get("flee_radius", 3.4))
	var alert_r := float(cfg.get("alert_radius", 7.0))
	if tdist < flee_r:
		_takeoff("takeoff")
		return
	if tdist > alert_r * 1.2:
		_alert_clear += dt
	else:
		_alert_clear = 0.0
	if _alert_clear > 1.6:
		state = "perched"
		_begin_action("look")
		return
	if _threat_valid:
		var ang := atan2(_threat.x - bird.position.x, _threat.z - bird.position.z)
		var rel := angle_difference(bird.rotation.y, ang)
		_tgt["head_yaw"] = clampf(rel, -1.15, 1.15)
		if absf(rel) > 0.7:
			_face_yaw(ang, 2.0, dt)
	_tgt["pitch"] = 0.66
	_tgt["neck"] = 1.0
	_tgt["head_pitch"] = -0.10
	_tgt["spread"] = 0.05
	_tgt["tail_pitch"] = 0.12
	_tgt["crouch"] = 0.0


# ------------------------------------------------------------------------------
# Caminar
# ------------------------------------------------------------------------------
func _start_walk() -> void:
	var r := float(cfg.get("wander_radius", 0.0))
	var ang := rng.randf() * TAU
	var d := sqrt(rng.randf()) * r
	_walk_target = Vector3(home_pos.x + cos(ang) * d, home_pos.y, home_pos.z + sin(ang) * d)
	if _threat_valid:
		# alejarse (con calma) de la amenaza
		var away := Vector2(bird.position.x - _threat.x, bird.position.z - _threat.z)
		if away.length() > 0.1:
			away = away.normalized()
			_walk_target = Vector3(home_pos.x + away.x * r * 0.8, home_pos.y, home_pos.z + away.y * r * 0.8)
	state = "walking"
	_walk_t = 0.0
	_walk_ph = rng.randf() * TAU


func _update_walking(dt: float, tdist: float) -> void:
	if _check_threat(tdist):
		return
	_walk_t += dt
	var pos := bird.position
	var to := _walk_target - pos
	to.y = 0.0
	if to.length() < 0.07 or _walk_t > 16.0:
		state = "perched"
		_stand = bird.position
		_yaw_off = angle_difference(home_yaw, bird.rotation.y)
		_begin_action("look")
		return
	var desired := atan2(to.x, to.z)
	_face_yaw(desired, 5.0, dt)
	var err := absf(angle_difference(bird.rotation.y, desired))
	var v := 0.0 if err > 0.55 else float(cfg.get("walk_speed", 0.42))
	if v > 0.0:
		var yaw := bird.rotation.y
		pos += Vector3(sin(yaw), 0.0, cos(yaw)) * minf(v * dt, to.length())
		_walk_ph += dt * (v / 0.17) * TAU
		pos.y = _ground_y(pos.x, pos.z, home_pos.y)
		bird.position = pos
		var s1 := sin(_walk_ph)
		var s2 := sin(_walk_ph + PI)
		_tgt["swing_l"] = s1
		_tgt["swing_r"] = s2
		_tgt["lift_l"] = maxf(0.0, -cos(_walk_ph))
		_tgt["lift_r"] = maxf(0.0, -cos(_walk_ph + PI))
		_tgt["body_y"] = absf(sin(_walk_ph)) * 0.006
		_tgt["neck"] = 0.5 + 0.35 * sin(_walk_ph - 0.6)
		_tgt["head_pitch"] = 0.12 + 0.06 * sin(_walk_ph * 2.0)
		_tgt["pitch"] = 0.34
	else:
		_tgt["head_yaw"] = clampf(angle_difference(bird.rotation.y, desired), -0.9, 0.9)


# ------------------------------------------------------------------------------
# Trayectorias
# ------------------------------------------------------------------------------
static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t0 := 0.0
	var t1 := t0 + maxf(1e-3, pow(p0.distance_to(p1), 0.5))
	var t2 := t1 + maxf(1e-3, pow(p1.distance_to(p2), 0.5))
	var t3 := t2 + maxf(1e-3, pow(p2.distance_to(p3), 0.5))
	var tt := lerpf(t1, t2, t)
	var a1 := p0 * ((t1 - tt) / (t1 - t0)) + p1 * ((tt - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - tt) / (t2 - t0)) + a2 * ((tt - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1))
	return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1))


func _build_polyline(ctrl: Array) -> void:
	_pts = PackedVector3Array()
	_len = PackedFloat32Array()
	var n := ctrl.size()
	var ext: Array = [ctrl[0] * 2.0 - ctrl[1]]
	ext.append_array(ctrl)
	ext.append(ctrl[n - 1] * 2.0 - ctrl[n - 2])
	for i in range(1, ext.size() - 2):
		for j in range(10):
			var f := float(j) / 10.0
			_pts.append(_cr(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], f))
	_pts.append(ctrl[n - 1])
	var acc := 0.0
	_len.append(0.0)
	for i in range(1, _pts.size()):
		acc += _pts[i].distance_to(_pts[i - 1])
		_len.append(acc)
	_s = 0.0


func _total() -> float:
	return _len[_len.size() - 1] if _len.size() > 0 else 0.0


func _sample(s: float) -> Vector3:
	var total := _total()
	if _pts.is_empty():
		return bird.position
	s = clampf(s, 0.0, total)
	var lo := 0
	var hi := _len.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _len[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := maxf(1e-4, _len[hi] - _len[lo])
	return _pts[lo].lerp(_pts[hi], (s - _len[lo]) / seg)


func _home_c() -> Vector3:
	return home_pos + Vector3(0.0, BODY_Y, 0.0)


func _fwd() -> Vector3:
	return Vector3(sin(home_yaw), 0.0, cos(home_yaw))


func _approach_points() -> Array:
	var hc := _home_c()
	var f := _fwd()
	return [
		hc - f * 17.0 + Vector3(0.0, 5.8, 0.0),
		hc - f * 8.5 + Vector3(0.0, 2.6, 0.0),
		hc - f * 3.0 + Vector3(0.0, 0.85, 0.0),
		hc + Vector3(0.0, 0.03, 0.0),
	]


func _away_dir() -> Vector3:
	var away := Vector3(1.0, 0.0, 0.0)
	if _threat_valid:
		away = Vector3(bird.position.x - _threat.x, 0.0, bird.position.z - _threat.z)
	if away.length() < 0.2:
		var a := rng.randf() * TAU
		away = Vector3(cos(a), 0.0, sin(a))
	away = away.normalized()
	if away.dot(-_fwd()) > 0.6:
		away = away.rotated(Vector3.UP, 1.2 * (1.0 if rng.randf() < 0.5 else -1.0))
	return away


func _plan_circle(start: Vector3, away: Vector3, loops: float) -> Array:
	var hc := _home_c()
	var apr := _approach_points()
	var a0: Vector3 = apr[0]
	var radius := rng.randf_range(float(cfg.get("loop_radius_min", 6.0)), float(cfg.get("loop_radius_max", 9.5)))
	var cen_h := hc.y + float(cfg.get("loop_height", 8.0)) + rng.randf_range(-1.0, 2.0)
	var c := Vector3(hc.x + away.x * radius * 0.85, 0.0, hc.z + away.z * radius * 0.85)
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	var ang0 := atan2(start.z - c.z, start.x - c.x)
	var r0 := Vector2(start.x - c.x, start.z - c.z).length()
	var d_end := Vector2(a0.x - c.x, a0.z - c.z).length()
	var alpha := atan2(a0.z - c.z, a0.x - c.x)
	var a_exit := alpha - dir * acos(clampf(radius / maxf(d_end, radius + 0.1), 0.0, 0.999))
	var sweep := fposmod(dir * (a_exit - ang0), TAU) + TAU * floorf(loops)
	if sweep < PI * 1.1:
		sweep += TAU
	var pts: Array = []
	var n := int(ceil(sweep / 0.5))
	for i in range(1, n + 1):
		var th := sweep * float(i) / float(n)
		var ang := ang0 + dir * th
		var rr := lerpf(r0, radius, _sm(th / 1.3))
		var y := lerpf(start.y, cen_h, _sm(th / PI))
		y = lerpf(y, a0.y, _sm((th - (sweep - PI * 1.15)) / (PI * 1.15)))
		pts.append(Vector3(c.x + cos(ang) * rr, y, c.z + sin(ang) * rr))
	return pts


func _takeoff(mode: String) -> void:
	_mode = mode
	state = "takeoff"
	_launch_t = 0.0
	_flight_t = 0.0
	_replans = 0
	_settle = 0.0
	var away := _away_dir()
	var start := bird.position + Vector3(0.0, BODY_Y, 0.0)
	var ctrl: Array = [start, start + away * 1.0 + Vector3(0.0, 1.3, 0.0), start + away * 3.4 + Vector3(0.0, 3.6, 0.0)]
	if mode == "depart":
		ctrl.append(start + away * 16.0 + Vector3(0.0, 9.0, 0.0))
		ctrl.append(start + away * 44.0 + Vector3(0.0, 17.0, 0.0))
		_approach_s = 1e9
	else:
		ctrl.append_array(_plan_circle(ctrl[2], away, 1.0 + (1.0 if rng.randf() < 0.4 else 0.0)))
		var apr := _approach_points()
		ctrl.append_array(apr)
	_build_polyline(ctrl)
	if mode != "depart":
		_approach_s = maxf(0.0, _total() - 24.0)
	_prev_yaw = bird.rotation.y
	_flap_amp = 0.0
	_flap_ph = PI * 0.5


func _arrive() -> void:
	state = "arriving"
	_mode = "arrive"
	_flight_t = 0.0
	_launch_t = 1.0
	_replans = 0
	bird.visible = true
	var hc := _home_c()
	var f := _fwd()
	var side := f.cross(Vector3.UP)
	var start := hc - f * 52.0 + side * rng.randf_range(-16.0, 16.0) + Vector3(0.0, 17.0, 0.0)
	var mid := hc - f * 30.0 + side * rng.randf_range(-5.0, 5.0) + Vector3(0.0, 10.0, 0.0)
	var ctrl: Array = [start, mid]
	ctrl.append_array(_approach_points())
	_build_polyline(ctrl)
	_approach_s = maxf(0.0, _total() - 24.0)
	bird.position = start - Vector3(0.0, BODY_Y, 0.0)
	bird.rotation.y = atan2(mid.x - start.x, mid.z - start.z)
	_prev_yaw = bird.rotation.y
	_cur["spread"] = 1.0
	_cur["tuck"] = 1.0
	_flap_amp = 0.2


func _replan_depart() -> void:
	var start := bird.position + Vector3(0.0, BODY_Y, 0.0)
	var dir := Vector3(sin(bird.rotation.y), 0.0, cos(bird.rotation.y))
	_mode = "depart"
	state = "flying"
	_build_polyline([start, start + dir * 8.0 + Vector3(0.0, 3.0, 0.0), start + dir * 26.0 + Vector3(0.0, 10.0, 0.0), start + dir * 52.0 + Vector3(0.0, 18.0, 0.0)])
	_approach_s = 1e9
	_launch_t = 1.0


# ------------------------------------------------------------------------------
# Vuelo con trayectoria (despegue, vuelo, aterrizaje)
# ------------------------------------------------------------------------------
func _update_flight(dt: float) -> void:
	_flight_t += dt
	var total := _total()
	var d_end := total - _s
	var landing := _mode != "depart"

	# Compresión previa al salto (solo despegue desde el suelo)
	if state == "takeoff" and _launch_t < 0.38:
		_launch_t += dt
		var u := clampf(_launch_t / 0.38, 0.0, 1.0)
		_tgt["crouch"] = 1.0 - _sm((u - 0.65) * 3.0)
		_tgt["spread"] = _sm(u * 1.6)
		_tgt["flap"] = 0.45 + 0.4 * u
		_tgt["pitch"] = 0.7
		_tgt["head_pitch"] = -0.1
		_tgt["neck"] = 1.0
		_tgt["tail_spread"] = 0.8
		_tgt["down"] = 0.2
		if _threat_valid:
			var ang := atan2(bird.position.x - _threat.x, bird.position.z - _threat.z)
			_face_yaw(ang, 8.0, dt)
		return
	if state == "takeoff":
		state = "flying"

	# Perfil de velocidad
	var v_c := float(cfg.get("cruise_speed", 6.2))
	var v := minf(v_c, 1.7 + _s * 1.15)
	if landing:
		v = minf(v, 1.3 + maxf(0.0, d_end) * 0.62)
	v = maxf(v, 1.15)
	var nxt := minf(total, _s + v * dt)
	var prev_pos := _sample(_s)
	_s = nxt
	var pos := _sample(_s)
	var look := _sample(minf(total, _s + 0.9)) - _sample(maxf(0.0, _s - 0.2))
	var horiz := Vector2(look.x, look.z)
	var climb := 0.0
	if horiz.length() > 0.01:
		climb = atan2(look.y, horiz.length())
	var yaw := bird.rotation.y
	if horiz.length() > 0.01:
		var target_yaw := atan2(look.x, look.z)
		bird.rotation.y = lerp_angle(bird.rotation.y, target_yaw, 1.0 - exp(-7.0 * dt))
		yaw = bird.rotation.y
	var d_yaw := angle_difference(_prev_yaw, yaw)
	_prev_yaw = yaw
	_omega = lerpf(_omega, d_yaw / dt, 1.0 - exp(-6.0 * dt))
	var spd := prev_pos.distance_to(pos) / dt
	var bank := clampf(atan2(spd * _omega, 9.8) * 1.35, -0.7, 0.7)
	bird.position = pos - Vector3(0.0, BODY_Y, 0.0)

	# Reubicar la aproximación si hay alguien junto al nido (da otra vuelta)
	if landing and _replans < 2 and _s >= _approach_s and _threat_valid:
		var hd := Vector2(_threat.x - home_pos.x, _threat.z - home_pos.z).length()
		if hd < float(cfg.get("flee_radius", 3.4)) * 1.4:
			_replans += 1
			var start := pos
			var away := _away_dir()
			var ctrl: Array = [start, start + (start - _home_c()).normalized() * 2.0 + Vector3(0.0, 1.0, 0.0)]
			ctrl.append_array(_plan_circle(ctrl[1], away, 1.0))
			ctrl.append_array(_approach_points())
			_build_polyline(ctrl)
			_approach_s = maxf(0.0, _total() - 24.0)
			return

	# --- Pose de vuelo ---
	var flare := _sm((4.4 - d_end) / 3.8) if landing else 0.0
	var powered := _flight_t < 2.6 or climb > 0.12 or v < 3.3 or flare > 0.01
	var freq := 3.1
	if _flight_t < 2.6:
		freq = lerpf(4.5, 3.4, _flight_t / 2.6)
	if flare > 0.01:
		freq = lerpf(3.4, 5.2, flare)
	var amp_t := 0.04
	if powered:
		amp_t = 1.0 - 0.18 * (1.0 - flare) * _sm((_flight_t - 1.5) / 3.0)
	else:
		_glide_t -= dt
		if _burst_t > 0.0:
			_burst_t -= dt
			amp_t = 0.55
			freq = 3.0
			if _burst_t <= 0.0:
				_glide_t = rng.randf_range(2.2, 5.5)
		elif _glide_t <= 0.0:
			_burst_t = rng.randf_range(1.0, 1.7)
	_flap_amp = lerpf(_flap_amp, amp_t, 1.0 - exp(-5.0 * dt))
	_flap_ph += dt * freq * TAU
	var fl := sin(_flap_ph) + 0.16 * sin(_flap_ph * 2.0)
	_tgt["spread"] = 1.0
	_tgt["flap"] = (fl * _flap_amp) * (1.0 - 0.15 * flare) + 0.06 * (1.0 - _flap_amp)
	_tgt["hand_flap"] = sin(_flap_ph - 1.15) * _flap_amp * 0.9
	_tgt["wrist_droop"] = lerpf(0.32, 0.04, clampf(_flap_amp, 0.0, 1.0)) * (1.0 - flare)
	_tgt["sweep"] = clampf((spd - 5.0) / 6.0, 0.0, 0.5) * (1.0 - flare)
	_tgt["aoa"] = -0.55 * flare - 0.10 * clampf(climb * 2.0, 0.0, 1.0)
	_tgt["pitch"] = clampf(climb * 0.9 + 0.06, -0.3, 0.55) + flare * 0.85
	_tgt["roll"] = -bank
	var tuck_t := 1.0
	if _flight_t < 0.9 and state != "arriving":
		tuck_t = 0.0
	if flare > 0.0:
		tuck_t = 1.0 - _sm(flare * 2.2)
	_tgt["tuck"] = tuck_t
	_tgt["down"] = flare
	_tgt["tail_spread"] = 0.12 + 0.88 * flare + (0.5 if _flight_t < 1.2 and state != "arriving" else 0.0)
	_tgt["tail_pitch"] = -0.35 * flare
	_tgt["neck"] = lerpf(0.18, 0.8, flare)
	_tgt["head_pitch"] = -clampf(climb * 0.5, -0.2, 0.3) + flare * 0.1
	_tgt["head_roll"] = bank * 0.3
	_tgt["beak"] = 0.0
	if flare > 0.5:
		_tgt["beak"] = maxf(0.0, sin(_flight_t * 18.0)) * 0.3

	if _s >= total - 0.001:
		_finish_flight()


func _finish_flight() -> void:
	if _mode == "depart":
		state = "away"
		bird.visible = false
		return
	state = "perched"
	_stand = home_pos
	bird.position = home_pos
	bird.rotation = Vector3(0.0, home_yaw, 0.0)
	_yaw_off = 0.0
	_cool = float(cfg.get("land_grace", 7.0))
	_cur["flap"] = 0.0
	_begin_action("ruffle")


# ------------------------------------------------------------------------------
# Planeadora ambiental
# ------------------------------------------------------------------------------
func _orbit_pos(t: float) -> Vector3:
	var o := _orbit
	var c: Vector3 = o.get("center", Vector3.ZERO)
	var ang := float(o["dir"]) * t * float(o["omega"]) + float(o["phase"])
	var rx := float(o.get("rx", 12.0)) * (1.0 + 0.07 * sin(t * 0.21 + float(_ph[0])))
	var rz := float(o.get("rz", 9.0)) * (1.0 + 0.07 * sin(t * 0.17 + float(_ph[1])))
	var y := c.y + sin(t * 0.29 + float(_ph[2])) * float(o.get("amp_y", 1.4)) + sin(ang * 2.0 + float(_ph[3])) * 0.35
	return Vector3(c.x + cos(ang) * rx, y, c.z + sin(ang) * rz)


func _update_orbit(dt: float) -> void:
	if not present:
		bird.visible = false
		return
	bird.visible = true
	var p0 := _orbit_pos(_t)
	var p1 := _orbit_pos(_t + 0.12)
	var vel := (p1 - p0) / 0.12
	var spd := vel.length()
	bird.position = p0
	var yaw := atan2(vel.x, vel.z)
	bird.rotation.y = lerp_angle(bird.rotation.y, yaw, 1.0 - exp(-6.0 * dt))
	var d_yaw := angle_difference(_prev_yaw, bird.rotation.y)
	_prev_yaw = bird.rotation.y
	_omega = lerpf(_omega, d_yaw / dt, 1.0 - exp(-5.0 * dt))
	var bank := clampf(atan2(spd * _omega, 9.8) * 1.4, -0.7, 0.7)
	var climb := atan2(vel.y, Vector2(vel.x, vel.z).length())
	# planeo con ráfagas de aleteo
	var amp_t := 0.03
	var freq := 3.0
	if _burst_t > 0.0:
		_burst_t -= dt
		amp_t = 0.5 + clampf(climb * 3.0, 0.0, 0.3)
		if _burst_t <= 0.0:
			_glide_t = rng.randf_range(2.6, 6.5)
	else:
		_glide_t -= dt
		if _glide_t <= 0.0:
			_burst_t = rng.randf_range(1.1, 2.0)
		if climb < -0.12:
			amp_t = 0.03
	_flap_amp = lerpf(_flap_amp, amp_t, 1.0 - exp(-4.0 * dt))
	_flap_ph += dt * freq * TAU
	_tgt["spread"] = 1.0
	_tgt["flap"] = (sin(_flap_ph) + 0.16 * sin(_flap_ph * 2.0)) * _flap_amp + 0.05 * sin(_t * 1.3 + float(_ph[0]))
	_tgt["hand_flap"] = sin(_flap_ph - 1.15) * _flap_amp * 0.9
	_tgt["wrist_droop"] = lerpf(0.34, 0.05, clampf(_flap_amp, 0.0, 1.0))
	_tgt["sweep"] = clampf((spd - 5.5) / 6.0, 0.0, 0.45)
	_tgt["pitch"] = clampf(climb * 0.9 + 0.05, -0.3, 0.4)
	_tgt["roll"] = -bank
	_tgt["tuck"] = 1.0
	_tgt["neck"] = 0.2
	_tgt["tail_spread"] = 0.22 + 0.25 * absf(bank)
	_tgt["head_roll"] = bank * 0.3
	_tgt["head_yaw"] = clampf(bank * 0.8 + sin(_t * 0.9 + float(_ph[1])) * 0.25, -0.6, 0.6)


