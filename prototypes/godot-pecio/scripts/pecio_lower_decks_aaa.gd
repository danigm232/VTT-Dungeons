class_name PecioLowerDecksAAA
extends RefCounted

# ==============================================================================
# ARQUITECTURA NAVAL, NARRATIVA AMBIENTAL Y VFX TRIPLE-A PARA C8 Y C9 (EL PECIO)
# - Conserva 100% de colisiones, navegación, escaleras, transiciones e interactuables.
# - Reutiliza modelos GLB y texturas PBR del propio repositorio (0 activos externos).
# - Batching estático mediante ShipGeometry (mínimos draw calls).
# - Respeta canon: faroles inician apagados/interactuables; C9_DepthGlimmer/HoldAmbient = 0.0.
# ==============================================================================

const WreckStructure = preload("res://scripts/wreck_structure.gd")
const PbrMaterialKit = preload("res://scripts/pbr_material_kit.gd")
const ShipGeometry = preload("res://scripts/ship_geometry.gd")
const SHADER_PORTAL = preload("res://shaders/pecio_portal_glow.gdshader")
const SHADER_AIR_POCKET = preload("res://shaders/pecio_air_pocket.gdshader")
const SHADER_KELP_SWAY = preload("res://shaders/pecio_kelp_sway.gdshader")

static var _soft_particle_tex: Texture2D = null
static var _waterline_grad_tex: Texture2D = null

static func _get_soft_particle_texture() -> Texture2D:
	if _soft_particle_tex != null:
		return _soft_particle_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - smoothstep(0.0, 1.0, d), 0.0, 1.0), 1.9)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	img.generate_mipmaps()
	_soft_particle_tex = ImageTexture.create_from_image(img)
	return _soft_particle_tex

static func _get_waterline_gradient_texture() -> Texture2D:
	if _waterline_grad_tex != null:
		return _waterline_grad_tex
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in range(w):
		var u := float(x) / float(w)
		var wave_h := 0.56 + 0.14 * sin(u * TAU * 2.0) + 0.08 * cos(u * TAU * 5.0 + 0.7) + 0.04 * sin(u * TAU * 9.0)
		for y in range(h):
			# y = 0 arriba (transparente), y = h-1 abajo (mancha densa húmeda/musgo)
			var v := 1.0 - float(y) / float(h - 1) # 1 abajo, 0 arriba
			var t := clampf((v - (1.0 - wave_h)) / maxf(wave_h, 0.15), 0.0, 1.0)
			var alpha := pow(t, 1.65) * 0.78
			var col := Color(0.09, 0.15, 0.11, alpha).lerp(Color(0.04, 0.07, 0.06, alpha), t)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	_waterline_grad_tex = ImageTexture.create_from_image(img)
	return _waterline_grad_tex

static func _create_meniscus_disc(radius_x: float, radius_z: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pl := PlaneMesh.new()
	pl.size = Vector2(radius_x * 2.0, radius_z * 2.0)
	mi.mesh = pl

	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.add_point(0.42, Color(col.r, col.g, col.b, col.a))
	grad.add_point(0.70, Color(col.r, col.g, col.b, col.a * 0.42))
	grad.set_color(3, Color(col.r, col.g, col.b, 0.0))

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.roughness = 0.48
	mat.metallic_specular = 0.15
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 3
	mi.material_override = mat
	return mi

static func _load_glb(res_path: String) -> PackedScene:
	if ResourceLoader.exists(res_path):
		return load(res_path) as PackedScene
	return null

static func _override_tree_material(node: Node, mat: Material, cast_sh: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mat != null:
			mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_override_tree_material(ch, mat, cast_sh)

static func _spawn_glb(parent: Node3D, scene: PackedScene, pos: Vector3, rot_deg: Vector3, sc: Vector3, tint_mat: Material = null, cast_sh: bool = false) -> Node3D:
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = sc
	if tint_mat != null:
		_override_tree_material(inst, tint_mat, cast_sh)
	else:
		PbrMaterialKit.apply_kenney_material(inst)
		if not cast_sh:
			_override_tree_material(inst, null, false)
	parent.add_child(inst)
	return inst

static func _add_box_to_st(st: SurfaceTool, center: Vector3, size: Vector3, yaw_rad: float = 0.0) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var b := Basis(Vector3.UP, yaw_rad)
	var c000 := center + b * Vector3(-hx, -hy, -hz)
	var c100 := center + b * Vector3( hx, -hy, -hz)
	var c101 := center + b * Vector3( hx, -hy,  hz)
	var c001 := center + b * Vector3(-hx, -hy,  hz)
	var c010 := center + b * Vector3(-hx,  hy, -hz)
	var c110 := center + b * Vector3( hx,  hy, -hz)
	var c111 := center + b * Vector3( hx,  hy,  hz)
	var c011 := center + b * Vector3(-hx,  hy,  hz)
	ShipGeometry.quad(st, c010, c110, c111, c011)
	ShipGeometry.quad(st, c001, c101, c100, c000)
	ShipGeometry.quad(st, c001, c011, c111, c101)
	ShipGeometry.quad(st, c100, c110, c010, c000)
	ShipGeometry.quad(st, c101, c111, c110, c100)
	ShipGeometry.quad(st, c000, c010, c011, c001)

static func _add_rounded_sack(st: SurfaceTool, center: Vector3, rx: float, ry: float, rz: float, yaw_rad: float) -> void:
	var b := Basis(Vector3.UP, yaw_rad)
	var segs := 8
	var rings := [
		{"y": 0.0, "s": 0.82},
		{"y": 0.45, "s": 1.04},
		{"y": 0.88, "s": 0.78},
		{"y": 1.0, "s": 0.25},
	]
	for ri in range(rings.size() - 1):
		var y0 := float(rings[ri]["y"]) * ry
		var s0 := float(rings[ri]["s"])
		var y1 := float(rings[ri + 1]["y"]) * ry
		var s1 := float(rings[ri + 1]["s"])
		for si in range(segs):
			var a0 := TAU * float(si) / float(segs)
			var a1 := TAU * float((si + 1) % segs) / float(segs)
			var w0 := 0.92 + 0.12 * sin(a0 * 3.0)
			var w1 := 0.92 + 0.12 * sin(a1 * 3.0)
			var p0 := center + b * Vector3(cos(a0) * rx * s0 * w0, y0, sin(a0) * rz * s0 * w0)
			var p1 := center + b * Vector3(cos(a1) * rx * s0 * w1, y0, sin(a1) * rz * s0 * w1)
			var p2 := center + b * Vector3(cos(a1) * rx * s1 * w1, y1, sin(a1) * rz * s1 * w1)
			var p3 := center + b * Vector3(cos(a0) * rx * s1 * w0, y1, sin(a0) * rz * s1 * w0)
			ShipGeometry.quad(st, p0, p1, p2, p3)

static func _add_draped_tarp(st: SurfaceTool, center: Vector3, width_x: float, depth_z: float, top_y: float, drop_h: float, yaw_rad: float, seed_v: float) -> void:
	# Lona de tela ondulada multi-segmento con pliegues orgánicos colgando sobre cajas/barriles
	var b := Basis(Vector3.UP, yaw_rad)
	var nx := 5
	var nz := 4
	var grid: Array = []
	for ix in range(nx + 1):
		var row: Array[Vector3] = []
		var ux := float(ix) / float(nx) * 2.0 - 1.0
		for iz in range(nz + 1):
			var uz := float(iz) / float(nz) * 2.0 - 1.0
			var edge := maxf(absf(ux), absf(uz))
			var drape := pow(clampf((edge - 0.52) / 0.48, 0.0, 1.0), 1.75) * drop_h
			var wrinkle := (sin(ux * 5.2 + seed_v) * cos(uz * 4.4 - seed_v) + sin((ux + uz) * 6.0) * 0.4) * 0.042
			var px := ux * width_x * 0.5
			var pz := uz * depth_z * 0.5
			var py := top_y - drape + wrinkle
			row.append(center + b * Vector3(px, py, pz))
		grid.append(row)
	for ix in range(nx):
		for iz in range(nz):
			ShipGeometry.quad(st, grid[ix][iz], grid[ix + 1][iz], grid[ix + 1][iz + 1], grid[ix][iz + 1])

static func _add_catenary_chain(st_iron: SurfaceTool, a: Vector3, b: Vector3, sag: float, segs: int = 8, radius: float = 0.032) -> void:
	var pts: Array[Vector3] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		pts.append(p)
	ShipGeometry.tube(st_iron, pts, radius, 5)

static func _add_rope_coil(st_rope: SurfaceTool, center: Vector3, r_in: float, r_out: float, turns: float = 2.4, thickness: float = 0.034) -> void:
	var pts: Array[Vector3] = []
	var steps := 44
	for k in range(steps):
		var t := float(k) / float(steps - 1)
		var r := lerpf(r_in, r_out, t)
		var a := t * TAU * turns
		pts.append(center + Vector3(cos(a) * r, 0.028 + sin(t * PI) * 0.025, sin(a) * r))
	ShipGeometry.tube(st_rope, pts, thickness, 5)

static func _add_amphora(st_clay: SurfaceTool, pos: Vector3, yaw_rad: float, tilt_rad: float, sc: float = 1.0) -> void:
	var b := Basis(Vector3.UP, yaw_rad) * Basis(Vector3.FORWARD, tilt_rad)
	var rings := [
		{"y": 0.00, "r": 0.045},
		{"y": 0.14, "r": 0.155},
		{"y": 0.30, "r": 0.185},
		{"y": 0.44, "r": 0.125},
		{"y": 0.56, "r": 0.068},
		{"y": 0.64, "r": 0.092},
	]
	var segs := 8
	for ri in range(rings.size() - 1):
		var y0 := float(rings[ri]["y"]) * sc
		var r0 := float(rings[ri]["r"]) * sc
		var y1 := float(rings[ri + 1]["y"]) * sc
		var r1 := float(rings[ri + 1]["r"]) * sc
		for si in range(segs):
			var a0 := TAU * float(si) / float(segs)
			var a1 := TAU * float((si + 1) % segs) / float(segs)
			var p0 := pos + b * Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p1 := pos + b * Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p2 := pos + b * Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var p3 := pos + b * Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			ShipGeometry.quad(st_clay, p0, p1, p2, p3)
	for side: float in [-1.0, 1.0]:
		var h0 := pos + b * Vector3(side * 0.14 * sc, 0.36 * sc, 0.0)
		var h1 := pos + b * Vector3(side * 0.16 * sc, 0.50 * sc, 0.0)
		var h2 := pos + b * Vector3(side * 0.08 * sc, 0.58 * sc, 0.0)
		ShipGeometry.tube(st_clay, [h0, h1, h2], 0.022 * sc, 4)

static func _add_wooden_bucket(st_wood: SurfaceTool, st_iron: SurfaceTool, pos: Vector3, tilt_deg: Vector3 = Vector3.ZERO) -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(tilt_deg.x), deg_to_rad(tilt_deg.y), deg_to_rad(tilt_deg.z)))
	var segs := 8
	for si in range(segs):
		var a0 := TAU * float(si) / float(segs)
		var a1 := TAU * float((si + 1) % segs) / float(segs)
		var p0 := pos + b * Vector3(cos(a0) * 0.14, 0.0, sin(a0) * 0.14)
		var p1 := pos + b * Vector3(cos(a1) * 0.14, 0.0, sin(a1) * 0.14)
		var p2 := pos + b * Vector3(cos(a1) * 0.18, 0.34, sin(a1) * 0.18)
		var p3 := pos + b * Vector3(cos(a0) * 0.18, 0.34, sin(a0) * 0.18)
		ShipGeometry.quad(st_wood, p0, p1, p2, p3)
		for hy: float in [0.08, 0.27]:
			var hr := lerpf(0.146, 0.186, hy / 0.34)
			var q0 := pos + b * Vector3(cos(a0) * hr, hy, sin(a0) * hr)
			var q1 := pos + b * Vector3(cos(a1) * hr, hy, sin(a1) * hr)
			var q2 := pos + b * Vector3(cos(a1) * hr, hy + 0.026, sin(a1) * hr)
			var q3 := pos + b * Vector3(cos(a0) * hr, hy + 0.026, sin(a0) * hr)
			ShipGeometry.quad(st_iron, q0, q1, q2, q3)

static func _add_plate_coral_cluster(st: SurfaceTool, center: Vector3, scale_v: float, seed_v: float) -> void:
	# Corales plato escalonados y orgánicos (reemplazan palos plásticos)
	for tier in range(3):
		var ty := 0.05 + float(tier) * 0.11 * scale_v
		var rad := (0.34 - float(tier) * 0.07) * scale_v
		var ang_off := seed_v + float(tier) * 2.1
		var off := Vector3(cos(ang_off) * 0.12 * scale_v, ty, sin(ang_off) * 0.12 * scale_v)
		var c := center + off
		var segs := 9
		for i in range(segs):
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float((i + 1) % segs) / float(segs)
			var r0 := rad * (0.82 + 0.24 * sin(a0 * 3.0 + seed_v + float(tier)))
			var r1 := rad * (0.82 + 0.24 * sin(a1 * 3.0 + seed_v + float(tier)))
			var rim0 := c + Vector3(cos(a0) * r0, 0.045 * scale_v, sin(a0) * r0)
			var rim1 := c + Vector3(cos(a1) * r1, 0.045 * scale_v, sin(a1) * r1)
			st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c - Vector3(0.0, 0.02 * scale_v, 0.0))
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(rim0)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(rim1)
	ShipGeometry.tube(st, [center, center + Vector3(0.0, 0.26 * scale_v, 0.0)], 0.065 * scale_v, 6)

static func _add_feathered_waterline_band(parent: Node3D, node_name: String, x_start: float, x_end: float, y_bot: float, y_top: float, f_bot: float, f_top: float) -> void:
	# Banda de humedad/algas con borde superior difuminado orgánicamente (sin línea recta dura)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_waterline_gradient_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.62
	mat.metallic_specular = 0.14
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 1

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var x := x_start
	var step := 1.6
	while x < x_end - 0.001:
		var nx := minf(x_end, x + step)
		var b0 := WreckStructure.get_beam_at(x)
		var b1 := WreckStructure.get_beam_at(nx)
		# Ligeramente hacia adentro (+0.03 m) respecto a HullInner_*_Port para evitar Z-fighting
		var p0 := WreckStructure.get_world_pos(x, y_bot, -b0 * f_bot + 0.03)
		var p1 := WreckStructure.get_world_pos(nx, y_bot, -b1 * f_bot + 0.03)
		var p2 := WreckStructure.get_world_pos(nx, y_top, -b1 * f_top + 0.03)
		var p3 := WreckStructure.get_world_pos(x, y_top, -b0 * f_top + 0.03)
		var u0 := x * 0.18
		var u1 := nx * 0.18
		# Cara mirando hacia +Z (interior del barco)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p2)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p3)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p2)
		x = nx
	var mi := ShipGeometry.commit(parent, node_name, st)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _add_cutaway_front_rim(st_rim: SurfaceTool, st_iron: SurfaceTool, x_start: float, x_end: float, y_base: float, beam_factor: float, thickness: float) -> void:
	# Borde grueso biselado de sección diorama a lo largo del corte frontal (+Z)
	var x := x_start
	var step := 1.6
	var bolt_idx := 0
	while x < x_end - 0.001:
		var nx := minf(x_end, x + step)
		var b0 := WreckStructure.get_beam_at(x) * beam_factor
		var b1 := WreckStructure.get_beam_at(nx) * beam_factor
		var a := WreckStructure.get_world_pos(x, y_base, b0)
		var b := WreckStructure.get_world_pos(nx, y_base, b1)
		ShipGeometry.beam(st_rim, a, b, 0.30, thickness)
		ShipGeometry.beam(st_rim, a + Vector3(0.0, thickness * 0.54, 0.0), b + Vector3(0.0, thickness * 0.54, 0.0), 0.22, 0.07)
		if bolt_idx % 2 == 0:
			_add_box_to_st(st_iron, (a + b) * 0.5 + Vector3(0.0, thickness * 0.58, 0.02), Vector3(0.11, 0.04, 0.11))
		bolt_idx += 1
		x = nx

static func _add_swaying_kelp_frond(st: SurfaceTool, base: Vector3, height: float, width: float, yaw_rad: float, lean: Vector3 = Vector3.ZERO) -> void:
	var segs := 5
	var side := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, yaw_rad)
	for s in range(segs):
		var t0 := float(s) / float(segs)
		var t1 := float(s + 1) / float(segs)
		var p0 := base + Vector3(0.0, t0 * height, 0.0) + lean * (t0 * t0)
		var p1 := base + Vector3(0.0, t1 * height, 0.0) + lean * (t1 * t1)
		var w0 := width * (1.0 - t0 * 0.45)
		var w1 := width * (1.0 - t1 * 0.45)
		st.set_uv(Vector2(0.0, t0)); st.add_vertex(p0 - side * w0 * 0.5)
		st.set_uv(Vector2(1.0, t0)); st.add_vertex(p0 + side * w0 * 0.5)
		st.set_uv(Vector2(1.0, t1)); st.add_vertex(p1 + side * w1 * 0.5)
		st.set_uv(Vector2(0.0, t0)); st.add_vertex(p0 - side * w0 * 0.5)
		st.set_uv(Vector2(1.0, t1)); st.add_vertex(p1 + side * w1 * 0.5)
		st.set_uv(Vector2(0.0, t1)); st.add_vertex(p1 - side * w1 * 0.5)

static func _tune_c8_lantern(c8_node: Node3D, light_name: String, base_energy: float, omni_r: float) -> void:
	var l := c8_node.find_child(light_name, true, false) as OmniLight3D
	if l:
		l.light_color = Color("#ffae52")
		l.set_meta("lantern_base_energy", base_energy)
		l.omni_range = omni_r
		l.omni_attenuation = 1.04
		l.light_size = 0.0
		l.light_specular = 0.26

static func _add_soft_fill(parent: Node3D, node_name: String, pos: Vector3, hex: String, energy: float, omni_r: float, _size_m: float = 0.0, spec: float = 0.0) -> OmniLight3D:
	# En Godot 4 Forward+, light_size > 0 proyecta una esfera especular de borde duro; los rellenos invisibles usan solo difusa pura (spec = 0)
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = Color(hex)
	l.light_energy = energy
	l.omni_range = omni_r
	l.omni_attenuation = 0.96
	l.light_size = 0.0
	l.light_specular = spec
	l.shadow_enabled = false
	parent.add_child(l)
	return l

# ==============================================================================
# SENTINA INUNDADA C8 — ACABADO TRIPLE-A (PASADA 2)
# ==============================================================================
static func build_c8_aaa_dressing(builder: Node, c8_node: Node3D) -> void:
	var aaa := Node3D.new()
	aaa.name = "C8_TripleADressing"
	c8_node.add_child(aaa)

	var mat_wet_oak := PbrMaterialKit.create_wet_wreck_wood_pbr("#8d7357", 0.36, 0.56, 0.28)
	var mat_dark_timber := PbrMaterialKit.create_waterlogged_wood_pbr("#5a4837")
	mat_dark_timber.roughness = 0.62
	mat_dark_timber.metallic_specular = 0.24
	var mat_rim := PbrMaterialKit.create_waterlogged_wood_pbr("#362c22")
	mat_rim.roughness = 0.68
	mat_rim.metallic_specular = 0.22
	var mat_iron := PbrMaterialKit.create_iron_pbr("#3e4241", 0.64, 0.52)
	var mat_rope := PbrMaterialKit.create_rope_cable_pbr("#887656")
	var mat_tarp := PbrMaterialKit.create_moldy_cloth_pbr("#6d7768")
	var mat_tarp_warm := PbrMaterialKit.create_moldy_cloth_pbr("#82745c")
	var mat_sack := PbrMaterialKit.create_moldy_cloth_pbr("#a39374")

	var glb_crate := _load_glb("res://assets/models/crate.glb")
	var glb_crate_bot := _load_glb("res://assets/models/crate-bottles.glb")
	var glb_barrel := _load_glb("res://assets/models/barrel.glb")
	var glb_paddle := _load_glb("res://assets/models/tool-paddle.glb")
	var glb_shovel := _load_glb("res://assets/models/tool-shovel.glb")
	var glb_cannonball := _load_glb("res://assets/models/cannon-ball.glb")

	var st_oak := ShipGeometry.begin(mat_wet_oak)
	var st_dark := ShipGeometry.begin(mat_dark_timber)
	var st_rim := ShipGeometry.begin(mat_rim)
	var st_iron := ShipGeometry.begin(mat_iron)
	var st_rope := ShipGeometry.begin(mat_rope)
	var st_tarp := ShipGeometry.begin(mat_tarp)
	var st_tarp_w := ShipGeometry.begin(mat_tarp_warm)
	var st_sack := ShipGeometry.begin(mat_sack)

	# 1. Banda de humedad/algas difuminada en la línea de flotación de babor (sin corte horizontal brusco)
	_add_feathered_waterline_band(aaa, "C8AAAWaterlineAlgae", -28.8, 26.3, -3.55, -2.28, 0.92, 0.935)

	# Viga longitudinal de durmiente (clamp beam) y moldura intermedia en el forro interior de babor
	var wx := -28.6
	while wx < 26.2:
		var nwx := minf(26.2, wx + 2.0)
		var b0 := WreckStructure.get_beam_at(wx)
		var b1 := WreckStructure.get_beam_at(nwx)
		ShipGeometry.beam(st_dark, WreckStructure.get_world_pos(wx, -1.78, -b0 * 0.932), WreckStructure.get_world_pos(nwx, -1.78, -b1 * 0.932), 0.16, 0.14)
		ShipGeometry.beam(st_dark, WreckStructure.get_world_pos(wx, -0.78, -b0 * 0.946), WreckStructure.get_world_pos(nwx, -0.78, -b1 * 0.946), 0.12, 0.10)
		wx = nwx

	# Borde grueso biselado de sección diorama en el corte frontal (+Z) de C8
	_add_cutaway_front_rim(st_rim, st_iron, -29.0, 26.5, -3.32, 0.93, 0.34)

	# 2. Pasarelas de drenaje (duckboards) visibles bajo el agua clara a lo largo del eje central
	for gx_range in [[-25.5, -19.2], [-15.8, -5.0], [-3.2, 11.8]]:
		var gx0 := float(gx_range[0])
		var gx1 := float(gx_range[1])
		for rail_z: float in [-0.72, 0.72]:
			ShipGeometry.beam(st_dark, WreckStructure.get_world_pos(gx0, -3.33, rail_z), WreckStructure.get_world_pos(gx1, -3.33, rail_z), 0.10, 0.045)
		var sx := gx0 + 0.3
		while sx < gx1 - 0.2:
			ShipGeometry.beam(st_oak, WreckStructure.get_world_pos(sx, -3.30, -0.80), WreckStructure.get_world_pos(sx, -3.30, 0.80), 0.17, 0.032)
			sx += 0.48

	# 3. Basas de roble, zunchos de hierro forjado, cartelas y cadenas en puntales y mamparo babor
	for px_v in [-11.5, -5.5, 1.5, 8.5]:
		var px := float(px_v)
		for pz_v in [-2.8, 2.6]:
			var pz := float(pz_v)
			var base_p := WreckStructure.get_world_pos(px, -3.28, pz)
			var top_p := WreckStructure.get_world_pos(px, -0.32, pz)
			_add_box_to_st(st_dark, base_p + Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.28, 0.46))
			_add_box_to_st(st_iron, base_p + Vector3(0.0, 0.34, 0.0), Vector3(0.34, 0.07, 0.34))
			_add_box_to_st(st_iron, base_p + Vector3(0.0, 1.45, 0.0), Vector3(0.32, 0.06, 0.32))
			_add_box_to_st(st_iron, top_p - Vector3(0.0, 0.18, 0.0), Vector3(0.34, 0.08, 0.34))
			ShipGeometry.beam(st_dark, top_p - Vector3(0.0, 0.62, 0.0), top_p + Vector3(0.55, -0.05, 0.0), 0.13)
			ShipGeometry.beam(st_dark, top_p - Vector3(0.0, 0.62, 0.0), top_p + Vector3(-0.55, -0.05, 0.0), 0.13)
			var p_ao := PbrMaterialKit.create_blob_shadow(0.56, 0.56, 0.56)
			p_ao.position = base_p + Vector3(0.0, 0.015, 0.0)
			aaa.add_child(p_ao)

	# Escuadras/baos rotos de techo anclados al casco de babor (sin marcos cuadrados flotando sobre el jugador!)
	for bx_v in [-21.5, -17.5, -11.5, -4.5, 1.5, 8.5, 15.5, 20.5]:
		var bx := float(bx_v)
		var b_wall := WreckStructure.get_beam_at(bx) * 0.945
		var wall_p := WreckStructure.get_world_pos(bx, -0.34, -b_wall)
		var stub_len := 1.45 if (bx == -17.5 or bx == -4.5) else 1.05
		ShipGeometry.beam(st_dark, wall_p, wall_p + Vector3(0.0, 0.04, stub_len), 0.18, 0.16, 0.72)
		ShipGeometry.beam(st_dark, wall_p + Vector3(0.0, -0.58, 0.06), wall_p + Vector3(0.0, -0.04, 0.68), 0.13, 0.13)

	# Cadenas colgantes en catenaria y argollas de hierro a lo largo del forro interior de babor
	for cx_v in [-21.0, -14.0, -3.0, 6.0, 15.5]:
		var cx := float(cx_v)
		var b_a := WreckStructure.get_beam_at(cx) * 0.92
		var b_b := WreckStructure.get_beam_at(cx + 3.0) * 0.92
		var pa := WreckStructure.get_world_pos(cx, -1.15, -b_a)
		var pb := WreckStructure.get_world_pos(cx + 3.0, -1.15, -b_b)
		_add_catenary_chain(st_iron, pa, pb, 0.56, 8, 0.032)

	# 4. Brazola protectora de escalera C8 -> C9 + poste/horca real de hierro para el farol de escalera
	var sc0 := WreckStructure.get_world_pos(12.65, -3.20, 1.30)
	var sc1 := WreckStructure.get_world_pos(18.85, -3.20, 1.30)
	var sc2 := WreckStructure.get_world_pos(18.85, -3.20, 3.20)
	var sc3 := WreckStructure.get_world_pos(12.65, -3.20, 3.20)
	ShipGeometry.beam(st_dark, sc0, sc1, 0.20, 0.24)
	ShipGeometry.beam(st_dark, sc1, sc2, 0.20, 0.24)
	ShipGeometry.beam(st_dark, sc2, sc3, 0.20, 0.24)
	for post_p: Vector3 in [sc0, (sc0 + sc1) * 0.5, sc1, sc2]:
		ShipGeometry.beam(st_dark, post_p, post_p + Vector3(0.0, 0.96, 0.0), 0.13)
		_add_box_to_st(st_iron, post_p + Vector3(0.0, 0.94, 0.0), Vector3(0.16, 0.05, 0.16))
	ShipGeometry.beam(st_oak, sc0 + Vector3(0.0, 0.92, 0.0), sc1 + Vector3(0.0, 0.92, 0.0), 0.10, 0.08)
	ShipGeometry.beam(st_oak, sc1 + Vector3(0.0, 0.92, 0.0), sc2 + Vector3(0.0, 0.92, 0.0), 0.10, 0.08)
	# Poste-horca de hierro forjado subiendo desde el poste maestro sc0 hasta sostener Lantern_C8_StairPost (sin flotar!)
	ShipGeometry.beam(st_iron, sc0 + Vector3(0.0, 0.92, 0.0), sc0 + Vector3(0.0, 1.72, 0.0), 0.048)
	ShipGeometry.beam(st_iron, sc0 + Vector3(0.0, 1.70, 0.0), sc0 + Vector3(0.0, 1.70, 0.28), 0.040)
	ShipGeometry.beam(st_iron, sc0 + Vector3(0.0, 1.44, 0.0), sc0 + Vector3(0.0, 1.70, 0.24), 0.028)

	# Poste sólido de madera en proa para Lantern_C8_Bow (en x=22.4, z=-2.45; anclado al suelo sin flotar!)
	var bow_post_base := WreckStructure.get_world_pos(22.4, -3.28, -2.45)
	ShipGeometry.beam(st_dark, bow_post_base, bow_post_base + Vector3(0.0, 2.08, 0.0), 0.16)
	_add_box_to_st(st_iron, bow_post_base + Vector3(0.0, 0.12, 0.0), Vector3(0.24, 0.12, 0.24))
	ShipGeometry.beam(st_iron, bow_post_base + Vector3(0.0, 2.02, 0.0), bow_post_base + Vector3(0.0, 2.02, 0.30), 0.040)

	# Faroles navales adicionales (APAGADOS por defecto e interactuables según canon)
	if builder and builder.has_method("build_wall_lantern"):
		builder.call("build_wall_lantern", c8_node, sc0 + Vector3(0.0, 1.48, 0.26), "Lantern_C8_StairPost", "hanging")
		builder.call("build_wall_lantern", c8_node, bow_post_base + Vector3(0.0, 1.80, 0.28), "Lantern_C8_Bow", "hanging")
	_tune_c8_lantern(c8_node, "Lantern_C8_Aft", 4.6, 20.0)
	_tune_c8_lantern(c8_node, "Lantern_C8_StairPost", 4.6, 20.0)
	_tune_c8_lantern(c8_node, "Lantern_C8_Bow", 4.2, 18.0)

	# 5. Estación detallada de la Bomba de Sentina (BilgePump_C8 en 1.55, -3.25)
	var pump_base := WreckStructure.get_world_pos(1.55, -3.35, -3.25)
	for ry: float in [0.45, 1.15, 1.95]:
		_add_box_to_st(st_iron, pump_base + Vector3(0.0, ry, 0.0), Vector3(0.42, 0.065, 0.42))
	ShipGeometry.beam(st_dark, pump_base + Vector3(0.0, 0.95, -0.10), pump_base + Vector3(0.0, 0.72, -1.85), 0.24, 0.12)
	_add_wooden_bucket(st_oak, st_iron, WreckStructure.get_world_pos(2.35, -3.34, -3.55), Vector3(0.0, 18.0, 0.0))
	_add_wooden_bucket(st_oak, st_iron, WreckStructure.get_world_pos(0.85, -3.26, -3.85), Vector3(76.0, -34.0, 12.0))
	_add_rope_coil(st_rope, WreckStructure.get_world_pos(2.55, -3.34, -4.15), 0.10, 0.36, 2.2, 0.032)
	_spawn_glb(aaa, glb_shovel, WreckStructure.get_world_pos(2.15, -3.22, -4.55), Vector3(12.0, -40.0, 68.0), Vector3(1.15, 1.15, 1.15))

	# 6. Bahías de carga artesanales con modelos GLB reales (crate, barrel, crate-bottles), lonas onduladas y sacos
	var cargo_bays := [
		{"pos": Vector3(-25.8, -3.36, -2.0), "yaw": 12.0,  "tarp": true,  "warm": false, "barrel": true},
		{"pos": Vector3(-13.8, -3.36, -5.8), "yaw": -8.0,  "tarp": true,  "warm": true,  "barrel": true},
		{"pos": Vector3(-1.5, -3.36, -6.1),  "yaw": 16.0,  "tarp": false, "warm": false, "barrel": true},
		{"pos": Vector3(6.8, -3.36, -5.8),   "yaw": -14.0, "tarp": true,  "warm": false, "barrel": true},
		{"pos": Vector3(14.5, -3.34, -5.2),  "yaw": 22.0,  "tarp": false, "warm": true,  "barrel": true},
		{"pos": Vector3(23.2, -3.30, 0.4),   "yaw": -25.0, "tarp": true,  "warm": true,  "barrel": false},
		{"pos": Vector3(23.8, -3.30, -2.2),  "yaw": 32.0,  "tarp": false, "warm": false, "barrel": true},
		{"pos": Vector3(22.2, -3.26, 3.0),   "yaw": -18.0, "tarp": false, "warm": false, "barrel": false},
	]
	for idx_cb in range(cargo_bays.size()):
		var cb: Dictionary = cargo_bays[idx_cb]
		var raw_p: Vector3 = cb["pos"]
		var cp := WreckStructure.get_world_pos(raw_p.x, raw_p.y, raw_p.z)
		var yaw_deg: float = float(cb["yaw"])
		var yaw_rad := deg_to_rad(yaw_deg)
		var b_xf := Basis(Vector3.UP, yaw_rad)
		# Palé / calzo de tablones de roble
		for sk_z: float in [-0.42, 0.42]:
			ShipGeometry.beam(st_dark, cp + b_xf * Vector3(-0.82, 0.08, sk_z), cp + b_xf * Vector3(0.82, 0.08, sk_z), 0.14, 0.12)
		for pl_x: float in [-0.62, -0.20, 0.22, 0.62]:
			ShipGeometry.beam(st_oak, cp + b_xf * Vector3(pl_x, 0.15, -0.52), cp + b_xf * Vector3(pl_x, 0.15, 0.52), 0.18, 0.04)
		# Cajas y barriles GLB reales
		_spawn_glb(aaa, glb_crate if idx_cb % 3 != 1 else glb_crate_bot, cp + b_xf * Vector3(-0.36, 0.16, -0.06), Vector3(0.0, yaw_deg + 5.0, 0.0), Vector3(0.92, 0.90, 0.92))
		if bool(cb["barrel"]):
			_spawn_glb(aaa, glb_barrel, cp + b_xf * Vector3(0.42, 0.48, 0.06), Vector3(0.0, yaw_deg - 12.0, 88.0), Vector3(0.86, 0.86, 0.86))
		else:
			_spawn_glb(aaa, glb_crate_bot, cp + b_xf * Vector3(0.42, 0.16, 0.08), Vector3(0.0, yaw_deg - 10.0, 0.0), Vector3(0.78, 0.78, 0.78))
		if bool(cb["tarp"]):
			var st_t := st_tarp_w if bool(cb["warm"]) else st_tarp
			_add_draped_tarp(st_t, cp + b_xf * Vector3(-0.18, 0.0, -0.02), 1.48, 1.12, 0.96, 0.56, yaw_rad + 0.06, float(idx_cb) * 1.7)
		else:
			_add_rounded_sack(st_sack, cp + b_xf * Vector3(-0.30, 0.88, -0.04), 0.30, 0.24, 0.22, yaw_rad + 0.3)
			_add_rounded_sack(st_sack, cp + b_xf * Vector3(0.26, 0.18, -0.34), 0.28, 0.26, 0.22, yaw_rad - 0.5)
		var b_ao := PbrMaterialKit.create_blob_shadow(1.18, 0.90, 0.56)
		b_ao.position = cp + Vector3(0.0, 0.015, 0.0)
		aaa.add_child(b_ao)

	# Barriles y guirnalda de balas de cañón / remos de repuesto en proa y popa
	_spawn_glb(aaa, glb_barrel, WreckStructure.get_world_pos(-26.4, -3.32, 0.6), Vector3(0.0, 24.0, 0.0), Vector3(0.92, 0.92, 0.92))
	_spawn_glb(aaa, glb_barrel, WreckStructure.get_world_pos(-25.5, -3.32, 1.15), Vector3(0.0, -18.0, 0.0), Vector3(0.84, 0.84, 0.84))
	_spawn_glb(aaa, glb_paddle, WreckStructure.get_world_pos(19.6, -3.14, -4.4), Vector3(14.0, 22.0, -78.0), Vector3(1.15, 1.15, 1.15))
	for cbi in range(3):
		_spawn_glb(aaa, glb_cannonball, WreckStructure.get_world_pos(-9.8 + float(cbi) * 0.28, -3.26, -5.85), Vector3.ZERO, Vector3(0.62, 0.62, 0.62))

	# Vergas de madera de repuesto y grandes cabos de ancla enrollados
	ShipGeometry.beam(st_dark, WreckStructure.get_world_pos(18.5, -3.12, -4.8), WreckStructure.get_world_pos(24.6, -2.55, -2.9), 0.22, 0.22)
	ShipGeometry.beam(st_oak, WreckStructure.get_world_pos(19.2, -3.16, -4.5), WreckStructure.get_world_pos(24.2, -3.02, -3.3), 0.16, 0.16)
	_add_rope_coil(st_rope, WreckStructure.get_world_pos(20.6, -3.28, -0.4), 0.16, 0.58, 2.6, 0.046)
	_add_rope_coil(st_rope, WreckStructure.get_world_pos(-26.8, -3.32, 2.2), 0.14, 0.48, 2.4, 0.042)
	_add_wooden_bucket(st_oak, st_iron, WreckStructure.get_world_pos(19.8, -3.28, 0.55), Vector3(0.0, -25.0, 0.0))

	# 7. Meniscos sutiles iluminados y astillas húmedas donde las costillas de dragón rompen el agua
	var rib_water_spots := [
		Vector3(-26.2, -3.035, -6.85),
		Vector3(19.3, -3.035, -7.00),
		Vector3(22.65, -3.035, -6.22),
		Vector3(21.35, -3.035, 6.60),
		Vector3(-22.4, -3.035, 6.90),
		Vector3(-18.4, -3.035, 7.15),
	]
	for ri in range(rib_water_spots.size()):
		var rws: Vector3 = rib_water_spots[ri]
		var disc := _create_meniscus_disc(0.68, 0.60, Color(0.44, 0.58, 0.56, 0.16))
		disc.position = rws
		aaa.add_child(disc)
		# Pequeñas tablas húmedas flotando junto a cada impacto óseo
		var ang := float(ri) * 1.35 + 0.4
		var dv := Vector3(cos(ang), 0.0, sin(ang))
		ShipGeometry.beam(st_dark, rws - dv * 0.48 + Vector3(0.18, 0.01, -0.14), rws + dv * 0.48 + Vector3(0.18, 0.01, -0.14), 0.14, 0.035, 0.65)

	# 8. Cangrejos vivos de sentina huyendo entre las cuadernas
	if builder and builder.has_method("_build_galley_crab"):
		var crab_spots := [
			{"p": Vector3(-12.8, -3.30, 3.85), "yaw": 35.0,  "ph": 0.4},
			{"p": Vector3(-2.6, -3.30, 4.10),  "yaw": -42.0, "ph": 1.9},
			{"p": Vector3(6.4, -3.28, 3.65),   "yaw": 120.0, "ph": 3.2},
			{"p": Vector3(17.5, -3.30, -3.20), "yaw": -80.0, "ph": 4.7},
		]
		for ci in range(crab_spots.size()):
			var cs: Dictionary = crab_spots[ci]
			var raw_cp: Vector3 = cs["p"]
			builder.call("_build_galley_crab", aaa, "BilgeCrab_C8_%d" % ci, WreckStructure.get_world_pos(raw_cp.x, raw_cp.y, raw_cp.z), float(cs["yaw"]), float(cs["ph"]))

	# 9. Luz difusa pura de rebote diurno hacia el forro de babor para leer cuadernas y bahías de carga (sin fogonazos especulares)
	_add_soft_fill(aaa, "C8_MidPortBounce", Vector3(-3.0, -1.35, -3.4), "#9ec4b8", 2.4, 28.0, 0.0, 0.0)

	# 10. Motas finas húmedas flotando en los haces de luz de C8
	_add_c8_dust_motes(aaa)

	ShipGeometry.commit(aaa, "C8AAAOakStructures", st_oak)
	ShipGeometry.commit(aaa, "C8AAADarkTimbers", st_dark)
	ShipGeometry.commit(aaa, "C8AAACutawayRim", st_rim)
	ShipGeometry.commit(aaa, "C8AAAIronHardware", st_iron)
	ShipGeometry.commit(aaa, "C8AAARopeCoils", st_rope)
	ShipGeometry.commit(aaa, "C8AAACargoTarps", st_tarp)
	ShipGeometry.commit(aaa, "C8AAACargoTarpsWarm", st_tarp_w)
	ShipGeometry.commit(aaa, "C8AAACargoSacks", st_sack)

static func _add_c8_dust_motes(parent: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.name = "C8BilgeDustMotes"
	p.position = Vector3(-3.0, -1.65, 0.0)
	p.amount = 38
	p.lifetime = 5.8
	p.preprocess = 2.0
	p.visibility_aabb = AABB(Vector3(-28, -3, -8), Vector3(56, 6, 16))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(22.0, 1.35, 5.2)
	proc.gravity = Vector3(0.0, -0.02, 0.0)
	proc.initial_velocity_min = 0.02
	proc.initial_velocity_max = 0.06
	proc.direction = Vector3(0.2, 0.4, 0.1)
	proc.spread = 180.0
	proc.scale_min = 0.30
	proc.scale_max = 0.78
	proc.color = Color(0.86, 0.93, 0.90, 0.15)
	p.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_soft_particle_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = mat
	p.draw_pass_1 = qm
	parent.add_child(p)

# ==============================================================================
# BODEGA SUMERGIDA C9 — ACABADO TRIPLE-A SUBMARINO (PASADA 2)
# ==============================================================================
static func build_c9_aaa_dressing(_builder: Node, c9_node: Node3D) -> void:
	var aaa := Node3D.new()
	aaa.name = "C9_TripleADressing"
	c9_node.add_child(aaa)

	var mat_keel := PbrMaterialKit.create_waterlogged_wood_pbr("#526863")
	mat_keel.roughness = 0.54
	mat_keel.metallic_specular = 0.28
	var mat_oak_sub := PbrMaterialKit.create_wet_wreck_wood_pbr("#667c74", 0.34, 0.56, 0.28)
	var mat_rim := PbrMaterialKit.create_waterlogged_wood_pbr("#2d3e3c")
	mat_rim.roughness = 0.64
	mat_rim.metallic_specular = 0.22
	var mat_iron := PbrMaterialKit.create_iron_pbr("#485559", 0.68, 0.48)
	var mat_basalt := PbrMaterialKit.create_basalt_rock_pbr("#3c555e", 0.26)
	mat_basalt.roughness = 0.68
	var mat_clay := PbrMaterialKit.create_oak_furniture_pbr("#c27b5c", 0.70)
	mat_clay.roughness = 0.62
	var mat_brass := PbrMaterialKit.create_aged_copper_pbr("#e0ba64")
	mat_brass.metallic = 0.76
	mat_brass.roughness = 0.30
	var mat_coral_warm := PbrMaterialKit.create_barnacle_pbr("#b86956")
	mat_coral_warm.roughness = 0.62
	mat_coral_warm.emission_enabled = true
	mat_coral_warm.emission = Color("#4a2016")
	mat_coral_warm.emission_energy_multiplier = 0.02
	var mat_coral_teal := PbrMaterialKit.create_barnacle_pbr("#368e88")
	mat_coral_teal.roughness = 0.58
	mat_coral_teal.emission_enabled = true
	mat_coral_teal.emission = Color("#103e3c")
	mat_coral_teal.emission_energy_multiplier = 0.02
	var mat_kelp_sway := ShaderMaterial.new()
	mat_kelp_sway.shader = SHADER_KELP_SWAY
	mat_kelp_sway.set_shader_parameter("frond_tex", PbrMaterialKit._get_kelp_frond_texture())
	mat_kelp_sway.set_shader_parameter("tint_color", Color(0.26, 0.54, 0.38, 1.0))

	var glb_crate := _load_glb("res://assets/models/crate.glb")
	var glb_crate_bot := _load_glb("res://assets/models/crate-bottles.glb")
	var glb_barrel := _load_glb("res://assets/models/barrel.glb")
	var glb_rock_a := _load_glb("res://assets/models/rocks-a.glb")
	var glb_rock_b := _load_glb("res://assets/models/rocks-b.glb")
	var glb_rock_c := _load_glb("res://assets/models/rocks-c.glb")
	var glb_cannonball := _load_glb("res://assets/models/cannon-ball.glb")
	var glb_bottle := _load_glb("res://assets/models/bottle-large.glb")
	var rock_glbs: Array[PackedScene] = [glb_rock_a, glb_rock_b, glb_rock_c]

	var st_keel := ShipGeometry.begin(mat_keel)
	var st_oak := ShipGeometry.begin(mat_oak_sub)
	var st_rim := ShipGeometry.begin(mat_rim)
	var st_iron := ShipGeometry.begin(mat_iron)
	var st_clay := ShipGeometry.begin(mat_clay)
	var st_brass := ShipGeometry.begin(mat_brass)
	var st_coral_w := ShipGeometry.begin(mat_coral_warm)
	var st_coral_t := ShipGeometry.begin(mat_coral_teal)
	var st_kelp := SurfaceTool.new()
	st_kelp.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_kelp.set_material(mat_kelp_sway)

	# 1. Banda basal de pátina marina difuminada en HullInner_C9_Port + borde diorama frontal (+Z)
	_add_feathered_waterline_band(aaa, "C9AAABasalPatina", WreckStructure.STERN_X + 0.2, 27.3, -6.45, -4.85, 0.72, 0.80)
	_add_cutaway_front_rim(st_rim, st_iron, WreckStructure.STERN_X, 27.5, -6.44, 0.82, 0.34)

	# Sobrequilla masiva (Keelson) y varengas de fondo (Floor Riders) siguiendo la escora
	var kx := -29.6
	while kx < 26.8:
		var nkx := minf(26.8, kx + 2.6)
		ShipGeometry.beam(st_keel, WreckStructure.get_world_pos(kx, -6.37, 0.0), WreckStructure.get_world_pos(nkx, -6.37, 0.0), 0.58, 0.08)
		var bm := WreckStructure.get_beam_at(kx) * 0.74
		ShipGeometry.beam(st_oak, WreckStructure.get_world_pos(kx, -6.38, -bm), WreckStructure.get_world_pos(kx, -6.38, bm), 0.22, 0.055)
		_add_box_to_st(st_iron, WreckStructure.get_world_pos(kx, -6.325, 0.0), Vector3(0.28, 0.03, 0.36))
		kx = nkx

	# 2. Herrajes de hierro, plintos y cartelas en todos los puntales de C9
	for px_v in [-23.0, -13.0, -5.5, 3.0, 9.5]:
		var px := float(px_v)
		for pz_v in [-2.0, 1.8]:
			var pz := float(pz_v)
			var bp := WreckStructure.get_world_pos(px, -6.40, pz)
			var tp := WreckStructure.get_world_pos(px, -3.52, pz)
			_add_box_to_st(st_keel, bp + Vector3(0.0, 0.16, 0.0), Vector3(0.48, 0.32, 0.48))
			_add_box_to_st(st_iron, bp + Vector3(0.0, 0.38, 0.0), Vector3(0.35, 0.08, 0.35))
			_add_box_to_st(st_iron, bp + Vector3(0.0, 1.55, 0.0), Vector3(0.33, 0.07, 0.33))
			_add_box_to_st(st_iron, tp - Vector3(0.0, 0.16, 0.0), Vector3(0.35, 0.08, 0.35))
			ShipGeometry.beam(st_keel, tp - Vector3(0.0, 0.65, 0.0), tp + Vector3(0.55, -0.04, 0.0), 0.14)
			ShipGeometry.beam(st_keel, tp - Vector3(0.0, 0.65, 0.0), tp + Vector3(-0.55, -0.04, 0.0), 0.14)
			var p9_ao := PbrMaterialKit.create_blob_shadow(0.62, 0.62, 0.58)
			p9_ao.position = bp + Vector3(0.0, 0.015, 0.0)
			aaa.add_child(p9_ao)

	# 3. Brecha Submarina P16 (-30.75): madera rasgada + arco rocoso GLB real + portal oceánico retroiluminado
	var sx := WreckStructure.STERN_X
	for side_z: float in [-1.0, 1.0]:
		var z_edge: float = side_z * 1.48
		for bi in range(6):
			var by: float = -6.12 + float(bi) * 0.48
			var jag_z: float = z_edge - side_z * (0.14 + float((bi * 3) % 3) * 0.14)
			var jag_x: float = sx + 0.48 + float(bi % 2) * 0.38
			ShipGeometry.beam(st_oak, WreckStructure.get_world_pos(sx - 0.15, by, z_edge + side_z * 0.38), WreckStructure.get_world_pos(jag_x, by + 0.08, jag_z), 0.17, 0.065, 0.35)
		ShipGeometry.beam(st_keel, WreckStructure.get_world_pos(sx - 0.1, -3.48, side_z * 1.85), WreckStructure.get_world_pos(sx + 0.36, -3.72, side_z * 0.38), 0.22, 0.14, 0.55)
		# Kelp alto meciéndose en las jambas de la brecha P16
		for ki in range(3):
			_add_swaying_kelp_frond(st_kelp, WreckStructure.get_world_pos(sx - 0.35 - float(ki) * 0.32, -6.38, side_z * (1.35 + float(ki) * 0.28)), 2.15 + float(ki) * 0.25, 0.30, float(ki) * 0.9, Vector3(0.28, 0.0, -side_z * 0.18))

	# Farallones volcánicos orgánicos batcheados formando el arco marino tras P16 (cero bloques cúbicos en silueta!)
	var st_p16_reef := SurfaceTool.new()
	st_p16_reef.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reef_node_ref := c9_node.get_tree().root.find_child("Reefs", true, false) if c9_node.is_inside_tree() else null
	var p16_crag_specs := [
		{"p": Vector3(-32.8, -6.45, -2.55), "sz": Vector3(3.4, 3.6, 3.2), "yaw": 0.42,  "sd": 301.0},
		{"p": Vector3(-32.7, -6.45,  2.55), "sz": Vector3(3.3, 3.3, 3.1), "yaw": -0.78, "sd": 317.0},
		{"p": Vector3(-34.7, -6.45, -1.70), "sz": Vector3(3.8, 4.1, 3.4), "yaw": 1.25,  "sd": 331.0},
		{"p": Vector3(-34.8, -6.45,  1.85), "sz": Vector3(3.6, 3.9, 3.3), "yaw": -1.42, "sd": 347.0},
		{"p": Vector3(-33.8, -6.85,  0.00), "sz": Vector3(4.6, 1.35, 4.2), "yaw": 0.25, "sd": 361.0},
	]
	if reef_node_ref and reef_node_ref.has_method("_append_volcanic_crag_cluster"):
		for rs: Dictionary in p16_crag_specs:
			var rp: Vector3 = rs["p"]
			reef_node_ref.call("_append_volcanic_crag_cluster", st_p16_reef, WreckStructure.get_world_pos(rp.x, rp.y, rp.z), rs["sz"], float(rs["yaw"]), float(rs["sd"]))
		st_p16_reef.generate_normals()
		st_p16_reef.generate_tangents()
		var p16_reef_mi := MeshInstance3D.new()
		p16_reef_mi.name = "C9_P16OrganicReefArch"
		p16_reef_mi.mesh = st_p16_reef.commit()
		p16_reef_mi.material_override = mat_basalt
		p16_reef_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aaa.add_child(p16_reef_mi)
	else:
		# Fallback si se instancia fuera del árbol principal (tests unitarios aislados)
		var rb_tmp := preload("res://scripts/reef_builder.gd").new()
		for rs: Dictionary in p16_crag_specs:
			var rp: Vector3 = rs["p"]
			rb_tmp._append_volcanic_crag_cluster(st_p16_reef, WreckStructure.get_world_pos(rp.x, rp.y, rp.z), rs["sz"], float(rs["yaw"]), float(rs["sd"]))
		rb_tmp.free()
		st_p16_reef.generate_normals()
		st_p16_reef.generate_tangents()
		var p16_reef_mi := MeshInstance3D.new()
		p16_reef_mi.name = "C9_P16OrganicReefArch"
		p16_reef_mi.mesh = st_p16_reef.commit()
		p16_reef_mi.material_override = mat_basalt
		p16_reef_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aaa.add_child(p16_reef_mi)

	# Fondo oceánico contenido tras el arco rocoso de P16 (controlado por ShipEnvironment según hora/clima; sin neón cian)
	var portal_mat := ShaderMaterial.new()
	portal_mat.shader = SHADER_PORTAL
	portal_mat.set_shader_parameter("inner_color", Color(0.18, 0.56, 0.66, 1.0))
	portal_mat.set_shader_parameter("outer_color", Color(0.02, 0.12, 0.18, 1.0))
	portal_mat.set_shader_parameter("portal_energy", 0.72)
	var portal_mi := MeshInstance3D.new()
	portal_mi.name = "C9_SternPortalBackdrop"
	var ppl := QuadMesh.new()
	ppl.size = Vector2(6.8, 3.8)
	portal_mi.mesh = ppl
	portal_mi.material_override = portal_mat
	portal_mi.position = WreckStructure.get_world_pos(-35.8, -4.85, 0.0)
	portal_mi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	portal_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aaa.add_child(portal_mi)

	# Retroiluminación oceánica sutil solo desde la brecha P16; el resto de C9 queda en penumbra opresiva dependiente de luz portada
	_add_soft_fill(aaa, "C9_SternPortalBacklight", WreckStructure.get_world_pos(-31.8, -4.65, 0.0), "#4aa4b8", 3.40, 16.0, 0.0, 0.0)
	_add_soft_fill(aaa, "HoldChestSpill_Glow", WreckStructure.get_world_pos(-19.0, -4.25, -2.9), "#3c8698", 0.55, 10.0, 0.0, 0.0)
	_add_soft_fill(aaa, "HoldBowSpill_Glow", WreckStructure.get_world_pos(22.2, -4.10, -0.4), "#285e70", 0.14, 9.5, 0.0, 0.0)

	# 4. Dos Bolsas de Aire Respirables canónicas con menisco orgánico ondulado (sin disco UFO ni palos flotantes) + micro-burbujas
	var mat_air := ShaderMaterial.new()
	mat_air.shader = SHADER_AIR_POCKET
	mat_air.set_shader_parameter("air_tint", Color(0.72, 0.95, 0.98, 1.0))
	mat_air.set_shader_parameter("opacity_max", 0.42)
	for ap_cfg in [
		{"name": "AirPocketCanopy_Stairs", "pos": Vector3(13.2, -3.50, 2.25), "rx": 2.05, "rz": 1.75},
		{"name": "AirPocketCanopy_P14",    "pos": Vector3(-17.5, -3.54, -3.2), "rx": 1.95, "rz": 1.70},
	]:
		var apos: Vector3 = ap_cfg["pos"]
		var canopy := MeshInstance3D.new()
		canopy.name = str(ap_cfg["name"])
		var cpl := PlaneMesh.new()
		cpl.size = Vector2(float(ap_cfg["rx"]), float(ap_cfg["rz"]))
		cpl.subdivide_width = 12
		cpl.subdivide_depth = 12
		canopy.mesh = cpl
		canopy.position = apos
		canopy.material_override = mat_air
		canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aaa.add_child(canopy)

	# 5. Composición focal AAA alrededor del Cofre de Hierro Sumergido (-19.5, -6.32, -3.2)
	var chest_c := Vector3(-19.5, -6.36, -3.2)
	ShipGeometry.beam(st_oak, chest_c + Vector3(-1.15, 0.04, 0.45), chest_c + Vector3(0.95, 0.09, 0.68), 0.20, 0.05)
	ShipGeometry.beam(st_oak, chest_c + Vector3(-0.72, 0.04, -0.62), chest_c + Vector3(0.85, 0.06, -0.45), 0.18, 0.05)
	_add_catenary_chain(st_iron, chest_c + Vector3(-0.55, 0.12, 0.38), chest_c + Vector3(1.25, 0.05, 0.85), -0.06, 8, 0.036)
	_add_amphora(st_clay, chest_c + Vector3(0.95, 0.04, -0.25), 0.4, 0.58, 0.94)
	_add_amphora(st_clay, chest_c + Vector3(-0.98, 0.02, -0.35), -0.8, 0.16, 1.06)
	_spawn_glb(aaa, glb_barrel, chest_c + Vector3(-1.55, 0.26, -0.65), Vector3(14.0, 32.0, -78.0), Vector3(0.76, 0.76, 0.76))
	_spawn_glb(aaa, glb_bottle, chest_c + Vector3(0.62, 0.04, 0.35), Vector3(72.0, -24.0, 12.0), Vector3(1.15, 1.15, 1.15))
	_add_box_to_st(st_brass, chest_c + Vector3(0.0, 0.34, 0.36), Vector3(0.18, 0.16, 0.06), deg_to_rad(-22.0))
	_add_box_to_st(st_brass, chest_c + Vector3(0.55, 0.06, 0.42), Vector3(0.16, 0.06, 0.12), 0.55)

	# 6. Ancla gigante hundida con uñas biseladas, arganeo, cepo y cadena pesada en proa (x = 20..26)
	var anc_base := WreckStructure.get_world_pos(23.8, -6.35, -0.6)
	var anc_top := WreckStructure.get_world_pos(25.2, -4.05, -1.0)
	ShipGeometry.beam(st_iron, anc_base, anc_top, 0.20, 0.20, 0.78)
	ShipGeometry.beam(st_keel, anc_top + Vector3(0.0, -0.28, -1.25), anc_top + Vector3(0.0, -0.28, 1.25), 0.26, 0.22)
	_add_box_to_st(st_iron, anc_top + Vector3(0.0, -0.28, -0.82), Vector3(0.30, 0.26, 0.10))
	_add_box_to_st(st_iron, anc_top + Vector3(0.0, -0.28,  0.82), Vector3(0.30, 0.26, 0.10))
	# Arganeo (anillo superior)
	var ring_pts: Array[Vector3] = []
	for ri in range(11):
		var ra := TAU * float(ri) / 10.0
		ring_pts.append(anc_top + Vector3(cos(ra) * 0.24, 0.22 + sin(ra) * 0.24, 0.0))
	ShipGeometry.tube(st_iron, ring_pts, 0.055, 5)
	ShipGeometry.tube(st_iron, [
		anc_base + Vector3(-0.38, 0.92, -1.12),
		anc_base + Vector3(-0.15, 0.22, -0.62),
		anc_base,
		anc_base + Vector3(0.12, 0.24, 0.64),
		anc_base + Vector3(0.34, 0.94, 1.14),
	], 0.11, 6)
	# Uñas triangulares de ancla
	ShipGeometry.beam(st_iron, anc_base + Vector3(-0.38, 0.92, -1.12), anc_base + Vector3(-0.28, 1.26, -1.26), 0.28, 0.10, 0.12)
	ShipGeometry.beam(st_iron, anc_base + Vector3(0.34, 0.94, 1.14), anc_base + Vector3(0.24, 1.28, 1.28), 0.28, 0.10, 0.12)
	_add_catenary_chain(st_iron, anc_top + Vector3(0.0, 0.18, 0.0), WreckStructure.get_world_pos(20.6, -6.32, -1.4), 0.48, 10, 0.055)
	_add_rope_coil(st_iron, WreckStructure.get_world_pos(20.4, -6.34, -1.4), 0.16, 0.68, 2.5, 0.052)

	# 7. Bahías laterales de carga sumergida con rocas GLB, cajas/barriles GLB, balas de cañón y ánforas
	var c9_cargo_spots := [
		Vector3(-25.4, -6.38, 2.75),
		Vector3(-12.2, -6.38, -3.05),
		Vector3(-3.8, -6.38, 2.95),
		Vector3(2.4, -6.38, -3.05),
		Vector3(7.6, -6.38, -2.85),
		Vector3(21.4, -6.38, 1.95),
		Vector3(22.8, -6.38, -2.55),
	]
	for idx_c in range(c9_cargo_spots.size()):
		var raw_s: Vector3 = c9_cargo_spots[idx_c]
		var sp := WreckStructure.get_world_pos(raw_s.x, raw_s.y, raw_s.z)
		var yaw_deg := float(idx_c) * 41.0
		var yaw_rad := deg_to_rad(yaw_deg)
		_spawn_glb(aaa, rock_glbs[idx_c % 3], sp + Vector3(-0.38, -0.02, 0.22), Vector3(0.0, yaw_deg, 0.0), Vector3(0.85, 0.52, 0.78), mat_basalt, false)
		if idx_c % 2 == 0:
			_spawn_glb(aaa, glb_crate if idx_c % 4 == 0 else glb_crate_bot, sp + Vector3(0.08, 0.02, -0.04), Vector3(6.0, yaw_deg - 15.0, -4.0), Vector3(0.82, 0.78, 0.80))
			_add_amphora(st_clay, sp + Vector3(0.72, 0.06, 0.22), yaw_rad + 0.4, 0.78, 0.88)
		else:
			_add_amphora(st_clay, sp + Vector3(-0.22, 0.02, -0.10), yaw_rad, 0.12, 1.02)
			_add_amphora(st_clay, sp + Vector3(0.32, 0.08, 0.20), yaw_rad + 1.4, 0.92, 0.90)
			_spawn_glb(aaa, glb_cannonball, sp + Vector3(0.62, 0.08, -0.22), Vector3.ZERO, Vector3(0.56, 0.56, 0.56))
		var c_ao := PbrMaterialKit.create_blob_shadow(0.98, 0.85, 0.54)
		c_ao.position = sp + Vector3(0.0, 0.015, 0.0)
		aaa.add_child(c_ao)

	# 8. Corales plato orgánicos PBR, estrellas de mar y kelp submarino con vaivén GPU (cero palos neón)
	var flora_spots := [
		{"p": Vector3(-27.6, -6.36, -1.75), "warm": true,  "kelp": true},
		{"p": Vector3(-26.8, -6.36,  1.85), "warm": false, "kelp": true},
		{"p": Vector3(-20.4, -6.36, -2.35), "warm": true,  "kelp": false},
		{"p": Vector3(-16.8, -6.36,  2.15), "warm": false, "kelp": true},
		{"p": Vector3(-10.2, -6.36, -2.45), "warm": true,  "kelp": false},
		{"p": Vector3(-4.6, -6.36,   2.25), "warm": false, "kelp": true},
		{"p": Vector3(1.8, -6.36,   -2.35), "warm": true,  "kelp": false},
		{"p": Vector3(8.4, -6.36,    2.10), "warm": false, "kelp": true},
		{"p": Vector3(14.5, -6.36,  -2.20), "warm": true,  "kelp": true},
		{"p": Vector3(19.6, -6.36,   1.65), "warm": false, "kelp": false},
		{"p": Vector3(23.2, -6.36,   0.85), "warm": true,  "kelp": true},
	]
	for fi in range(flora_spots.size()):
		var fl: Dictionary = flora_spots[fi]
		var fp := WreckStructure.get_world_pos((fl["p"] as Vector3).x, (fl["p"] as Vector3).y, (fl["p"] as Vector3).z)
		var st_target := st_coral_w if bool(fl["warm"]) else st_coral_t
		_add_plate_coral_cluster(st_target, fp, 0.92 + float(fi % 3) * 0.14, float(fi) * 1.4)
		if bool(fl["kelp"]):
			_add_swaying_kelp_frond(st_kelp, fp + Vector3(-0.24, 0.0, 0.14), 1.45 + float(fi % 3) * 0.35, 0.24, float(fi) * 0.8, Vector3(0.16, 0.0, 0.10))
			_add_swaying_kelp_frond(st_kelp, fp + Vector3(0.18, 0.0, -0.20), 1.15 + float((fi + 1) % 3) * 0.28, 0.20, float(fi) * 0.8 + 1.3, Vector3(-0.12, 0.0, 0.14))
		# Estrella de mar discreta
		var star_c := fp + Vector3(0.48 * cos(float(fi)), 0.022, 0.48 * sin(float(fi)))
		for arm in range(5):
			var aa := TAU * float(arm) / 5.0 + float(fi)
			ShipGeometry.tube(st_coral_w, [star_c, star_c + Vector3(cos(aa) * 0.20, 0.004, sin(aa) * 0.20)], 0.022, 4)

	# 9. Corrientes ascendentes de micro-burbujas (globales + 2 columnas locales en bolsas de aire) y nieve marina
	_add_c9_underwater_particles(aaa)

	ShipGeometry.commit(aaa, "C9AAAKeelsonAndKnees", st_keel)
	ShipGeometry.commit(aaa, "C9AAASubmergedOak", st_oak)
	ShipGeometry.commit(aaa, "C9AAACutawayRim", st_rim)
	ShipGeometry.commit(aaa, "C9AAAIronAndAnchor", st_iron)
	ShipGeometry.commit(aaa, "C9AAAAmphorae", st_clay)
	ShipGeometry.commit(aaa, "C9AAABrassAccents", st_brass)
	ShipGeometry.commit(aaa, "C9AAAWarmCorals", st_coral_w)
	ShipGeometry.commit(aaa, "C9AAATealCorals", st_coral_t)
	var kelp_mi := ShipGeometry.commit(aaa, "C9AAASwayingKelp", st_kelp)
	kelp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _add_c9_underwater_particles(parent: Node3D) -> void:
	var bmat := StandardMaterial3D.new()
	bmat.albedo_texture = _get_soft_particle_texture()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bmat.vertex_color_use_as_albedo = true
	bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var bub := GPUParticles3D.new()
	bub.name = "C9RisingBubbles"
	bub.position = Vector3(-10.0, -6.15, 0.0)
	bub.amount = 56
	bub.lifetime = 4.6
	bub.preprocess = 2.0
	bub.visibility_aabb = AABB(Vector3(-24, -1, -7), Vector3(52, 5, 14))
	bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bproc := ParticleProcessMaterial.new()
	bproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	bproc.emission_box_extents = Vector3(21.0, 0.25, 3.6)
	bproc.gravity = Vector3(0.0, 0.22, 0.0)
	bproc.initial_velocity_min = 0.14
	bproc.initial_velocity_max = 0.34
	bproc.direction = Vector3(0.0, 1.0, 0.0)
	bproc.spread = 16.0
	bproc.scale_min = 0.32
	bproc.scale_max = 0.88
	bproc.color = Color(0.68, 0.94, 1.0, 0.32)
	bub.process_material = bproc
	var bq := QuadMesh.new()
	bq.size = Vector2(0.085, 0.085)
	bq.material = bmat
	bub.draw_pass_1 = bq
	parent.add_child(bub)

	# Dos chorros delicados de micro-burbujas bajo las bolsas de aire canónicas (P14 y P15)
	for col_cfg in [
		{"name": "C9AirPocketBubbles_P14", "pos": Vector3(-17.5, -5.85, -3.2)},
		{"name": "C9AirPocketBubbles_P15", "pos": Vector3(13.2, -5.85, 2.25)},
	]:
		var cb := GPUParticles3D.new()
		cb.name = str(col_cfg["name"])
		cb.position = col_cfg["pos"]
		cb.amount = 16
		cb.lifetime = 3.2
		cb.preprocess = 1.5
		cb.visibility_aabb = AABB(Vector3(-1.5, -1, -1.5), Vector3(3.0, 3.5, 3.0))
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cp := ParticleProcessMaterial.new()
		cp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		cp.emission_sphere_radius = 0.32
		cp.gravity = Vector3(0.0, 0.28, 0.0)
		cp.initial_velocity_min = 0.20
		cp.initial_velocity_max = 0.42
		cp.direction = Vector3(0.0, 1.0, 0.0)
		cp.spread = 12.0
		cp.scale_min = 0.28
		cp.scale_max = 0.72
		cp.color = Color(0.76, 0.96, 1.0, 0.38)
		cb.process_material = cp
		cb.draw_pass_1 = bq
		parent.add_child(cb)

	var snow := GPUParticles3D.new()
	snow.name = "C9MarineSnow"
	snow.position = Vector3(-4.0, -4.85, 0.0)
	snow.amount = 48
	snow.lifetime = 6.5
	snow.preprocess = 2.5
	snow.visibility_aabb = AABB(Vector3(-30, -3, -8), Vector3(60, 6, 16))
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sproc := ParticleProcessMaterial.new()
	sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sproc.emission_box_extents = Vector3(24.0, 1.35, 4.5)
	sproc.gravity = Vector3(0.03, -0.015, 0.01)
	sproc.initial_velocity_min = 0.02
	sproc.initial_velocity_max = 0.06
	sproc.direction = Vector3(1.0, 0.1, 0.2)
	sproc.spread = 180.0
	sproc.scale_min = 0.30
	sproc.scale_max = 0.75
	sproc.color = Color(0.58, 0.88, 0.94, 0.16)
	snow.process_material = sproc
	var sq := QuadMesh.new()
	sq.size = Vector2(0.07, 0.07)
	sq.material = bmat
	snow.draw_pass_1 = sq
	parent.add_child(snow)
