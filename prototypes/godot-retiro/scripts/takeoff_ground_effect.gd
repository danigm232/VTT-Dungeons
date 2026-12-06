extends Node3D

const MATERIALS := {
	"stone": [Color("#ac9c87"), 0.62, false],
	"sand": [Color("#d8b27b"), 1.25, false],
	"dirt": [Color("#987050"), 1.0, false],
	"grass": [Color("#b09b61"), 0.85, true],
	"leaves": [Color("#ad8050"), 1.1, true],
}

func burst(surface: String, wingspan: float, gentle: bool) -> void:
	if not MATERIALS.has(surface):
		return
	var response: Array = MATERIALS[surface]
	var size := clampf(wingspan / 4.0, 0.25, 2.8)
	_emit(response[0], size, float(response[1]), false, gentle)
	if response[2] and not gentle:
		_emit(Color("#8d783d"), size, 0.42, true, false)

func _emit(tint: Color, size: float, density: float, leaves: bool, gentle: bool) -> void:
	var cloud := CPUParticles3D.new()
	cloud.emitting = false
	cloud.one_shot = true
	cloud.explosiveness = 0.91
	cloud.local_coords = false
	cloud.amount = clampi(roundi(30.0 * density * size * (0.32 if gentle else 1.0)), 4, 95)
	cloud.lifetime = lerpf(0.55, 1.45, minf(size / 2.5, 1.0))
	cloud.lifetime_randomness = 0.45
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(0.65, 0.035, 0.48) * size
	cloud.position.y = 0.09
	cloud.direction = Vector3.UP
	cloud.spread = 83.0
	cloud.initial_velocity_min = 0.52 * size
	cloud.initial_velocity_max = 2.2 * size
	cloud.gravity = Vector3.DOWN * (1.45 if leaves else 0.48)
	cloud.angular_velocity_min = -170.0 if leaves else -35.0
	cloud.angular_velocity_max = 210.0 if leaves else 35.0
	cloud.scale_amount_min = 0.48
	cloud.scale_amount_max = 1.35
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.25) * sqrt(size) if leaves else Vector2.ONE * 0.46 * sqrt(size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	var mask := GradientTexture2D.new()
	mask.fill = GradientTexture2D.FILL_RADIAL
	mask.fill_from = Vector2(0.5, 0.5)
	mask.fill_to = Vector2(1.0, 0.5)
	mask.gradient = Gradient.new()
	mask.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	material.albedo_texture = mask
	quad.material = material
	cloud.mesh = quad
	cloud.color_ramp = Gradient.new()
	cloud.color_ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	var opacity := 0.87 if leaves else (0.35 if gentle else 0.56)
	cloud.color_ramp.colors = PackedColorArray([Color(tint, opacity * 0.35), Color(tint, opacity), Color(tint, 0.0)])
	cloud.finished.connect(cloud.queue_free)
	add_child(cloud)
	cloud.emitting = true
