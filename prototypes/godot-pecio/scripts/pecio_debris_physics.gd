class_name PecioDebrisPhysics
extends Node3D

# Pool acotado de fragmentos físicos RigidBody3D para destrucción naval en El Pecio (MX350 safe)
# - Máximo 24 cuerpos activos simultáneos (recicla los más antiguos para evitar picos de CPU/GPU).
# - Congelación automática (freeze = true + colisión desactivada) tras 3.2 s o baja velocidad para
#   coste 0 ms en estado estacionario sin bloquear tokens ni navegación.
# - Materiales compartidos ligeros (+0 MB texturas VRAM).

const MAX_ACTIVE_BODIES := 24
const FREEZE_AFTER_SEC := 3.2

var _bodies: Array[Dictionary] = []
var _mat_cache: Dictionary = {}

func _get_debris_mat(hex: String, is_glass: bool = false) -> StandardMaterial3D:
	var key := "%s_%d" % [hex, int(is_glass)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	if is_glass:
		mat.albedo_color = Color(0.55, 0.78, 0.84, 0.65)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.14
		mat.metallic_specular = 0.90
	else:
		mat.albedo_color = Color(hex)
		mat.roughness = 0.88
		mat.metallic_specular = 0.12
	_mat_cache[key] = mat
	return mat

func spawn_splinter_burst(
	origin_local: Vector3,
	count: int = 6,
	impulse_dir: Vector3 = Vector3.UP,
	speed: float = 3.8,
	wood_hex: String = "#695138",
	size_scale: float = 1.0,
	is_glass: bool = false
) -> Array[RigidBody3D]:
	var spawned: Array[RigidBody3D] = []
	var mat := _get_debris_mat(wood_hex, is_glass)
	var dir_n := impulse_dir.normalized() if impulse_dir.length_squared() > 0.001 else Vector3.UP
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	for i in range(maxi(1, count)):
		_enforce_pool_limit()
		var rb := RigidBody3D.new()
		rb.name = "DebrisShard_%d_%d" % [Time.get_ticks_msec(), i]
		rb.mass = 0.6 if is_glass else (1.4 * size_scale)
		rb.gravity_scale = 1.05
		rb.linear_damp = 0.35
		rb.angular_damp = 0.45
		# Capa 0 para no bloquear movimiento de PlayerToken; colisiona contra entorno (capa 1)
		rb.collision_layer = 0
		rb.collision_mask = 1

		var sz := Vector3(
			rng.randf_range(0.28, 0.72) * size_scale,
			rng.randf_range(0.035, 0.085) * size_scale,
			rng.randf_range(0.08, 0.18) * size_scale
		)
		if is_glass:
			sz = Vector3(
				rng.randf_range(0.14, 0.30) * size_scale,
				0.02,
				rng.randf_range(0.12, 0.26) * size_scale
			)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rb.add_child(mi)

		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		rb.add_child(cs)

		var jitter := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.05, 0.45), rng.randf_range(-0.35, 0.35)) * size_scale
		rb.position = origin_local + jitter
		rb.rotation = Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.0, TAU), rng.randf_range(-0.8, 0.8))
		add_child(rb)

		var vel := (dir_n + Vector3(rng.randf_range(-0.75, 0.75), rng.randf_range(0.25, 0.95), rng.randf_range(-0.75, 0.75))).normalized() * rng.randf_range(speed * 0.65, speed * 1.25)
		rb.linear_velocity = vel
		rb.angular_velocity = Vector3(rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0))

		_bodies.append({"body": rb, "shape": cs, "age": 0.0, "frozen": false})
		spawned.append(rb)
	return spawned

func _enforce_pool_limit() -> void:
	while _bodies.size() >= MAX_ACTIVE_BODIES:
		var oldest: Dictionary = _bodies.pop_front()
		var b: RigidBody3D = oldest.get("body") as RigidBody3D
		if is_instance_valid(b):
			b.queue_free()

func _physics_process(delta: float) -> void:
	if _bodies.is_empty():
		return
	for i in range(_bodies.size() - 1, -1, -1):
		var entry: Dictionary = _bodies[i]
		var rb: RigidBody3D = entry.get("body") as RigidBody3D
		if not is_instance_valid(rb):
			_bodies.remove_at(i)
			continue
		if bool(entry["frozen"]):
			continue
		entry["age"] = float(entry["age"]) + delta
		var slow := float(entry["age"]) > 0.75 and rb.linear_velocity.length_squared() < 0.04 and rb.angular_velocity.length_squared() < 0.08
		if float(entry["age"]) >= FREEZE_AFTER_SEC or slow or rb.position.y < -7.5:
			rb.freeze = true
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			var cs: CollisionShape3D = entry.get("shape") as CollisionShape3D
			if is_instance_valid(cs):
				cs.set_deferred("disabled", true)
			entry["frozen"] = true

func clear_all_debris() -> void:
	for entry in _bodies:
		var rb: RigidBody3D = entry.get("body") as RigidBody3D
		if is_instance_valid(rb):
			rb.queue_free()
	_bodies.clear()
