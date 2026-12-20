extends Node2D

const WATER_GLINT := preload("res://shaders/travel_lantern_water_glint.gdshader")
const POST_FOOT := Vector2(139.0, -23.0)
const HINGE := Vector2(41.0, -60.0)
const GLASS := Vector2(0.0, 20.0)
const SWING_LIMIT := 0.30

static var _glow_texture: GradientTexture2D
static var _mote_texture: GradientTexture2D
static var _add_material: CanvasItemMaterial

var light: PointLight2D
var lamp: Sprite2D
var hinge: Node2D
var reflection: Sprite2D
var _halo: Sprite2D
var _fog_halo: Sprite2D
var _flame: Sprite2D
var _motes: CPUParticles2D
var _glint_material: ShaderMaterial
var _side := 1.0
var _swing_velocity := 0.0
var _light_level := 0.0
var _draw_post := true

static func _glow() -> GradientTexture2D:
	if _glow_texture != null:
		return _glow_texture
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.20, 0.52, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 0.94, 0.68, 0.88), Color(1.0, 0.74, 0.36, 0.42),
		Color(1.0, 0.56, 0.18, 0.11), Color(1.0, 0.42, 0.10, 0.0),
	])
	_glow_texture = GradientTexture2D.new()
	_glow_texture.gradient = ramp
	_glow_texture.fill = GradientTexture2D.FILL_RADIAL
	_glow_texture.fill_from = Vector2(0.5, 0.5)
	_glow_texture.fill_to = Vector2(1.0, 0.5)
	_glow_texture.width = 128
	_glow_texture.height = 128
	return _glow_texture

static func _mote_tex() -> GradientTexture2D:
	if _mote_texture != null:
		return _mote_texture
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 0.94, 0.72, 0.95), Color(1.0, 0.76, 0.36, 0.42), Color(1.0, 0.55, 0.18, 0.0)
	])
	_mote_texture = GradientTexture2D.new()
	_mote_texture.gradient = ramp
	_mote_texture.fill = GradientTexture2D.FILL_RADIAL
	_mote_texture.fill_from = Vector2(0.5, 0.5)
	_mote_texture.fill_to = Vector2(1.0, 0.5)
	_mote_texture.width = 16
	_mote_texture.height = 16
	return _mote_texture

static func _additive_mat() -> CanvasItemMaterial:
	if _add_material != null:
		return _add_material
	_add_material = CanvasItemMaterial.new()
	_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _add_material

func build(glass_texture: Texture2D, water: Node2D) -> void:
	name = "FarolDeProa"
	z_index = 9
	hinge = Node2D.new()
	hinge.name = "Suspension"
	add_child(hinge)
	for link_y: float in [1.0, 5.0, 9.0, 13.0]:
		var link := Line2D.new()
		link.width = 1.5
		link.default_color = Color("#68533a")
		link.antialiased = true
		link.points = PackedVector2Array([
			Vector2(0.0, -2.0), Vector2(-1.7, -0.5), Vector2(-1.4, 1.8),
			Vector2(0.0, 2.4), Vector2(1.4, 1.8), Vector2(1.7, -0.5), Vector2(0.0, -2.0),
		])
		link.position.y = link_y
		hinge.add_child(link)

	# Wide volumetric atmospheric bloom halo (expands warmly in dusk, night & mist/fog!)
	_fog_halo = Sprite2D.new()
	_fog_halo.name = "VolumetricFogHalo"
	_fog_halo.texture = _glow()
	_fog_halo.material = _additive_mat()
	_fog_halo.position = GLASS
	_fog_halo.scale = Vector2(2.05, 1.85)
	_fog_halo.modulate = Color(1.0, 0.78, 0.44, 0.0)
	hinge.add_child(_fog_halo)

	# Focused warm additive bloom around glass cage
	_halo = Sprite2D.new()
	_halo.texture = _glow()
	_halo.material = _additive_mat()
	_halo.position = GLASS
	_halo.scale = Vector2(1.18, 1.12)
	_halo.modulate.a = 0.0
	hinge.add_child(_halo)

	lamp = Sprite2D.new()
	lamp.name = "FarolilloColgante"
	lamp.texture = glass_texture
	lamp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lamp.position = GLASS
	# Normalize visual size whether using legacy 28x38 (`rowboat_lantern.png`) or HD 84x114 (`v4_rowboat_lantern.png`)
	var tex_w := float(glass_texture.get_width()) if glass_texture != null else 28.0
	var norm_scale := (28.0 * 1.32) / maxf(24.0, tex_w)
	lamp.scale = Vector2.ONE * norm_scale
	hinge.add_child(lamp)

	_flame = Sprite2D.new()
	_flame.texture = _glow()
	_flame.material = _additive_mat()
	_flame.position = GLASS + Vector2(0.0, 1.15)
	_flame.scale = Vector2(0.18, 0.22)
	_flame.modulate.a = 0.0
	hinge.add_child(_flame)

	# Tiny warm atmospheric ember/moth motes drifting gently around lit lantern at night/fog (OFF in daytime or reduced_effects)
	_motes = CPUParticles2D.new()
	_motes.name = "LanternMotes"
	_motes.texture = _mote_tex()
	_motes.material = _additive_mat()
	_motes.position = GLASS
	_motes.amount = 6
	_motes.lifetime = 1.65
	_motes.preprocess = 0.4
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 16.0
	_motes.direction = Vector2(0.0, -1.0)
	_motes.spread = 180.0
	_motes.gravity = Vector2(0.0, -4.0)
	_motes.initial_velocity_min = 3.0
	_motes.initial_velocity_max = 9.0
	_motes.scale_amount_min = 0.14
	_motes.scale_amount_max = 0.28
	_motes.color = Color(1.0, 0.84, 0.46, 0.65)
	_motes.emitting = false
	hinge.add_child(_motes)

	light = PointLight2D.new()
	light.name = "BowLanternLight2D"
	light.texture = _glow()
	light.texture_scale = 2.85
	light.color = Color("#ffc476")
	light.position = GLASS
	light.energy = 0.0
	light.visible = false
	hinge.add_child(light)

	reflection = Sprite2D.new()
	reflection.name = "ReflejoDelFarol"
	reflection.texture = _glow()
	reflection.scale = Vector2(0.94, 0.56)
	reflection.z_index = -1
	reflection.hide()
	_glint_material = ShaderMaterial.new()
	_glint_material.shader = WATER_GLINT
	reflection.material = _glint_material
	water.add_child(reflection)
	face(1.0)

func face(side: float) -> void:
	_side = side
	_draw_post = true
	scale = Vector2.ONE
	z_index = 9
	position = Vector2(POST_FOOT.x * side, POST_FOOT.y)
	hinge.position = Vector2(HINGE.x * side, HINGE.y)
	queue_redraw()

func mount_on_3d_davit(hook_pos: Vector2, depth_scale: float, side: float, z_order: int) -> void:
	## CORRECCIÓN 02: In multi-angle 3D->2D views (11.25..90 deg), the wooden davit post rotates
	## faithfully in 3D inside the hull texture; hang the swinging chain, glass lantern, flame,
	## PointLight2D and water glint directly from the exact projected 3D hook (zero duplicate post!).
	_side = side
	_draw_post = false
	position = hook_pos
	hinge.position = Vector2.ZERO
	scale = Vector2.ONE * clampf(depth_scale, 0.72, 1.15)
	z_index = z_order
	queue_redraw()

func _draw() -> void:
	if not _draw_post:
		draw_arc(Vector2(0.0, -1.0), 2.4, 0.0, TAU, 10, Color("#b59054"), 1.2, true)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_side, 1.0))
	var wood_dark := Color("#281b14")
	var wood := Color("#76502e")
	var edge := Color("#b18351")
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 8), Vector2(3, 10), Vector2(8, -61), Vector2(-1, -66)]), wood_dark)
	draw_colored_polygon(PackedVector2Array([Vector2(-3, 8), Vector2(1, 7), Vector2(6, -62), Vector2(3, -63)]), wood)
	draw_line(Vector2(-2, 1), Vector2(3, -59), edge, 1.0, true)
	draw_line(Vector2(4, -39), Vector2(26, -61), wood_dark, 4.0, true)
	draw_line(Vector2(5, -40), Vector2(25, -59), wood, 1.7, true)
	draw_polyline(PackedVector2Array([Vector2(3, -63), Vector2(27, -66), Vector2(39, -65), Vector2(43, -62), HINGE]), wood_dark, 6.0, true)
	draw_polyline(PackedVector2Array([Vector2(3, -64), Vector2(27, -67), Vector2(39, -66), Vector2(43, -63)]), edge, 2.0, true)
	for y: float in [-5.0, 3.0]:
		draw_line(Vector2(-7.0, y), Vector2(6.0, y + 1.0), Color("#3d342d"), 3.0, true)
		draw_circle(Vector2(-4.0, y), 1.25, Color("#947856"))
		draw_circle(Vector2(3.0, y + 1.0), 1.25, Color("#947856"))
	draw_arc(HINGE - Vector2(0.0, 1.0), 2.9, 0.0, TAU, 12, Color("#b59054"), 1.2, true)

func update_lantern(dt: float, pitch: float, wave_rate: float, wave_time: float, wave_y: float,
		waterline: float, darkness: float, fog: float, lit: bool, reduced: bool, tint: Color) -> float:
	# The bow's angular acceleration drives the hanging mass in addition to the hull tilt.
	var lever_y := (POST_FOOT.y + HINGE.y) if _draw_post else (position.y - 18.0)
	var hook_acceleration := lever_y * pitch * wave_rate * wave_rate
	var equilibrium := -pitch + atan(hook_acceleration / 285.0)
	if reduced:
		equilibrium *= 0.42
	var target := SWING_LIMIT * tanh(equilibrium / SWING_LIMIT)
	var remaining := clampf(dt, 0.0, 0.16)
	while remaining > 0.0001:
		var step := minf(remaining, 1.0 / 120.0)
		_swing_velocity += (74.0 * (target - hinge.rotation) - 8.6 * _swing_velocity) * step
		hinge.rotation = clampf(hinge.rotation + _swing_velocity * step, -SWING_LIMIT, SWING_LIMIT)
		remaining -= step

	_light_level = float(lit) if dt <= 0.0 else move_toward(_light_level, float(lit), dt * 3.2)
	var flicker := 1.0 if reduced else 0.96 + 0.032 * sin(wave_time * 7.6) + 0.020 * sin(wave_time * 13.2 + 0.8)
	var strength := _light_level * flicker
	self_modulate = Color.WHITE.lerp(Color("#80859a"), darkness * 0.70) * tint.lerp(Color.WHITE, 0.70)
	lamp.modulate = Color("#94988f").lerp(Color("#fff5dc"), _light_level)
	_halo.modulate.a = strength * (0.30 + fog * 0.16 + darkness * 0.14)
	_fog_halo.modulate.a = strength * clampf(0.08 + fog * 0.24 + darkness * 0.14, 0.0, 0.38)
	var fog_expand := 1.60 + fog * 0.72 + darkness * 0.28
	_fog_halo.scale = Vector2(fog_expand, fog_expand * 0.88)
	_flame.modulate.a = 0.88 * strength
	_flame.scale = Vector2(0.18, 0.22) * (0.94 + 0.12 * flicker)
	if _motes:
		var show_motes := (not reduced) and strength > 0.25 and (darkness > 0.25 or fog > 0.25)
		_motes.emitting = show_motes
	light.energy = (0.72 + darkness * 1.18) * strength
	light.visible = strength > 0.015
	var water := reflection.get_parent() as Node2D
	var x := water.to_local(light.global_position).x
	var surface_y := waterline + wave_y * 0.18
	reflection.position = Vector2(x, surface_y + reflection.texture.get_height() * reflection.scale.y * 0.5)
	reflection.visible = light.visible
	_glint_material.set_shader_parameter("strength", strength * (0.64 + darkness * 0.48))
	_glint_material.set_shader_parameter("wave_phase", wave_time * (1.0 if reduced else 2.8))
	return strength
