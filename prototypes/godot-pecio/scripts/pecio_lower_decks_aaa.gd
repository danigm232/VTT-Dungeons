class_name PecioLowerDecksAAA
extends RefCounted

# ==============================================================================
# ARQUITECTURA NAVAL, NARRATIVA AMBIENTAL Y VFX TRIPLE-A PARA C8 Y C9 (EL PECIO)
# - Conserva 100% de colisiones, navegación, escaleras, transiciones e interactuables.
# - Batching estático mediante ShipGeometry (mínimos draw calls, reutilización PBR).
# - Respeta canon: faroles inician apagados/interactuables; C9_DepthGlimmer/HoldAmbient = 0.0.
# ==============================================================================

const WreckStructure = preload("res://scripts/wreck_structure.gd")
const PbrMaterialKit = preload("res://scripts/pbr_material_kit.gd")
const ShipGeometry = preload("res://scripts/ship_geometry.gd")

static var _soft_particle_tex: Texture2D = null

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
			var a := clampf(1.0 - smoothstep(0.0, 1.0, d), 0.0, 1.0)
			a = pow(a, 1.85)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	img.generate_mipmaps()
	_soft_particle_tex = ImageTexture.create_from_image(img)
	return _soft_particle_tex

static func _create_meniscus_disc(radius_x: float, radius_z: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pl := PlaneMesh.new()
	pl.size = Vector2(radius_x * 2.0, radius_z * 2.0)
	mi.mesh = pl

	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.add_point(0.45, Color(col.r, col.g, col.b, col.a))
	grad.add_point(0.72, Color(col.r, col.g, col.b, col.a * 0.45))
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
	mat.roughness = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 3
	mi.material_override = mat
	return mi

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
	ShipGeometry.quad(st, c010, c110, c111, c011) # Top
	ShipGeometry.quad(st, c001, c101, c100, c000) # Bottom
	ShipGeometry.quad(st, c001, c011, c111, c101) # +Z
	ShipGeometry.quad(st, c100, c110, c010, c000) # -Z
	ShipGeometry.quad(st, c101, c111, c110, c100) # +X
	ShipGeometry.quad(st, c000, c010, c011, c001) # -X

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
	# Dos asas clásicas de ánfora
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
		# Aros de hierro
		for hy: float in [0.08, 0.27]:
			var hr := lerpf(0.146, 0.186, hy / 0.34)
			var q0 := pos + b * Vector3(cos(a0) * hr, hy, sin(a0) * hr)
			var q1 := pos + b * Vector3(cos(a1) * hr, hy, sin(a1) * hr)
			var q2 := pos + b * Vector3(cos(a1) * hr, hy + 0.026, sin(a1) * hr)
			var q3 := pos + b * Vector3(cos(a0) * hr, hy + 0.026, sin(a0) * hr)
			ShipGeometry.quad(st_iron, q0, q1, q2, q3)

# ==============================================================================
# SENTINA INUNDADA C8 — ACABADO TRIPLE-A
# ==============================================================================
static func build_c8_aaa_dressing(builder: Node, c8_node: Node3D) -> void:
	var aaa := Node3D.new()
	aaa.name = "C8_TripleADressing"
	c8_node.add_child(aaa)

	var mat_wet_oak := PbrMaterialKit.create_wet_wreck_wood_pbr("#7e654b", 0.36, 0.46, 0.38)
	var mat_dark_timber := PbrMaterialKit.create_waterlogged_wood_pbr("#544333")
	var mat_algae_band := PbrMaterialKit.create_waterlogged_wood_pbr("#2f4935")
	mat_algae_band.roughness = 0.36
	mat_algae_band.metallic_specular = 0.40
	var mat_iron := PbrMaterialKit.create_iron_pbr("#3a3d3c", 0.66, 0.54)
	var mat_rope := PbrMaterialKit.create_rope_cable_pbr("#7a694c")
	var mat_tarp := PbrMaterialKit.create_moldy_cloth_pbr("#768070")
	var mat_sack := PbrMaterialKit.create_moldy_cloth_pbr("#9b8c6e")

	var st_oak := ShipGeometry.begin(mat_wet_oak)
	var st_dark := ShipGeometry.begin(mat_dark_timber)
	var st_algae := ShipGeometry.begin(mat_algae_band)
	var st_iron := ShipGeometry.begin(mat_iron)
	var st_rope := ShipGeometry.begin(mat_rope)
	var st_tarp := ShipGeometry.begin(mat_tarp)
	var st_sack := ShipGeometry.begin(mat_sack)

	# 1. Banda continua de humedad salina y algas en la línea de flotación interior de babor (-29..26.5)
	var wx := -28.6
	while wx < 26.2:
		var nwx := minf(26.2, wx + 2.0)
		var b0 := WreckStructure.get_beam_at(wx) * 0.918
		var b1 := WreckStructure.get_beam_at(nwx) * 0.918
		var p0 := WreckStructure.get_world_pos(wx, -3.52, -b0)
		var p1 := WreckStructure.get_world_pos(nwx, -3.52, -b1)
		var p2 := WreckStructure.get_world_pos(nwx, -2.74, -b1 * 1.008)
		var p3 := WreckStructure.get_world_pos(wx, -2.74, -b0 * 1.008)
		ShipGeometry.quad(st_algae, p0, p1, p2, p3)
		# Viga longitudinal de durmiente (clamp beam) a media altura del forro de babor
		ShipGeometry.beam(st_dark, WreckStructure.get_world_pos(wx, -1.78, -b0 * 0.995), WreckStructure.get_world_pos(nwx, -1.78, -b1 * 0.995), 0.16, 0.14)
		wx = nwx

	# 2. Viguetas longitudinales sumergidas y pasarelas de drenaje (duckboards) visibles bajo el agua clara
	for gx_range in [[-25.5, -19.2], [-15.8, -5.0], [-3.2, 11.8]]:
		var gx0 := float(gx_range[0])
		var gx1 := float(gx_range[1])
		for rail_z: float in [-0.75, 0.75]:
			ShipGeometry.beam(
				st_dark,
				WreckStructure.get_world_pos(gx0, -3.33, rail_z),
				WreckStructure.get_world_pos(gx1, -3.33, rail_z),
				0.10, 0.045
			)
		var sx := gx0 + 0.3
		while sx < gx1 - 0.2:
			ShipGeometry.beam(
				st_oak,
				WreckStructure.get_world_pos(sx, -3.30, -0.82),
				WreckStructure.get_world_pos(sx, -3.30, 0.82),
				0.18, 0.032
			)
			sx += 0.52

	# 3. Basas de roble, zunchos de hierro forjado, argollas y cadenas en puntales y mamparos
	for px in [-11.5, -5.5, 1.5, 8.5]:
		for pz in [-2.8, 2.6]:
			var base_p := WreckStructure.get_world_pos(float(px), -3.28, float(pz))
			var top_p := WreckStructure.get_world_pos(float(px), -0.32, float(pz))
			# Plinto pesado y cinchos de hierro en pie y cabeza de cada puntal
			_add_box_to_st(st_dark, base_p + Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.28, 0.46))
			_add_box_to_st(st_iron, base_p + Vector3(0.0, 0.34, 0.0), Vector3(0.34, 0.07, 0.34))
			_add_box_to_st(st_iron, base_p + Vector3(0.0, 1.45, 0.0), Vector3(0.32, 0.06, 0.32))
			_add_box_to_st(st_iron, top_p - Vector3(0.0, 0.18, 0.0), Vector3(0.34, 0.08, 0.34))
			# Cartela diagonal inferior hacia proa/popa para dar solidez naval AAA
			ShipGeometry.beam(st_dark, top_p - Vector3(0.0, 0.62, 0.0), top_p + Vector3(0.55, -0.05, 0.0), 0.13)
			ShipGeometry.beam(st_dark, top_p - Vector3(0.0, 0.62, 0.0), top_p + Vector3(-0.55, -0.05, 0.0), 0.13)
			# Sombra de contacto en el fondo bajo cada puntal
			var p_ao := PbrMaterialKit.create_blob_shadow(0.58, 0.58, 0.60)
			p_ao.position = base_p + Vector3(0.0, 0.015, 0.0)
			aaa.add_child(p_ao)

	# Cadenas colgantes en catenaria a lo largo del forro interior de babor
	for cx in [-20.5, -13.5, -2.5, 6.5, 16.5]:
		var b_a := WreckStructure.get_beam_at(float(cx)) * 0.90
		var b_b := WreckStructure.get_beam_at(float(cx + 3.0)) * 0.90
		var pa := WreckStructure.get_world_pos(float(cx), -1.15, -b_a)
		var pb := WreckStructure.get_world_pos(float(cx + 3.0), -1.15, -b_b)
		_add_catenary_chain(st_iron, pa, pb, 0.58, 8, 0.032)

	# 4. Estructuras rotas de techo / brocales sobre los 3 haces cenitales (P11, P12, P13)
	#    para que la luz caiga a través de maderos quebrados reales y no desde el aire vacío
	var overhead_frames := [
		{"c": Vector3(1.5, -0.18, 5.15),   "rx": 1.25, "rz": 0.95},
		{"c": Vector3(-4.5, -0.18, -5.65), "rx": 1.05, "rz": 0.85},
		{"c": Vector3(-17.5, -0.18, -3.2), "rx": 1.15, "rz": 1.05},
	]
	for ofr in overhead_frames:
		var oc: Vector3 = ofr["c"]
		var rx: float = ofr["rx"]
		var rz: float = ofr["rz"]
		var c0 := WreckStructure.get_world_pos(oc.x - rx, oc.y, oc.z - rz)
		var c1 := WreckStructure.get_world_pos(oc.x + rx, oc.y, oc.z - rz)
		var c2 := WreckStructure.get_world_pos(oc.x + rx, oc.y, oc.z + rz)
		var c3 := WreckStructure.get_world_pos(oc.x - rx, oc.y, oc.z + rz)
		ShipGeometry.beam(st_dark, c0, c1, 0.20, 0.16)
		ShipGeometry.beam(st_dark, c1, c2, 0.20, 0.16)
		ShipGeometry.beam(st_dark, c2, c3, 0.20, 0.16)
		ShipGeometry.beam(st_dark, c3, c0, 0.20, 0.16)
		# Listones rotos del enjaretado colgando hacia adentro
		ShipGeometry.beam(st_oak, c0 + Vector3(0.35, -0.02, 0.0), c0 + Vector3(0.55, -0.26, 0.42), 0.11, 0.04)
		ShipGeometry.beam(st_oak, c2 + Vector3(-0.32, -0.02, 0.0), c2 + Vector3(-0.48, -0.22, -0.38), 0.11, 0.04)

	# 5. Brazola protectora de la escalera C8 -> C9 (x: 12.6..18.9, z: 1.30..3.20) + farol apagado en poste
	var sc0 := WreckStructure.get_world_pos(12.65, -3.20, 1.30)
	var sc1 := WreckStructure.get_world_pos(18.85, -3.20, 1.30)
	var sc2 := WreckStructure.get_world_pos(18.85, -3.20, 3.20)
	var sc3 := WreckStructure.get_world_pos(12.65, -3.20, 3.20)
	ShipGeometry.beam(st_dark, sc0, sc1, 0.20, 0.24)
	ShipGeometry.beam(st_dark, sc1, sc2, 0.20, 0.24)
	ShipGeometry.beam(st_dark, sc2, sc3, 0.20, 0.24)
	# Barandilla húmeda en borde babor y proa del pozo de escalera (sin cerrar acceso oeste x=12.65)
	for post_p: Vector3 in [sc0, (sc0 + sc1) * 0.5, sc1, sc2]:
		ShipGeometry.beam(st_dark, post_p, post_p + Vector3(0.0, 0.96, 0.0), 0.13)
		_add_box_to_st(st_iron, post_p + Vector3(0.0, 0.94, 0.0), Vector3(0.16, 0.05, 0.16))
	ShipGeometry.beam(st_oak, sc0 + Vector3(0.0, 0.92, 0.0), sc1 + Vector3(0.0, 0.92, 0.0), 0.10, 0.08)
	ShipGeometry.beam(st_oak, sc1 + Vector3(0.0, 0.92, 0.0), sc2 + Vector3(0.0, 0.92, 0.0), 0.10, 0.08)

	# Faroles navales adicionales (inician APAGADOS e interactuables según canon)
	if builder and builder.has_method("build_wall_lantern"):
		builder.call("build_wall_lantern", c8_node, WreckStructure.get_world_pos(12.65, -1.78, 1.30), "Lantern_C8_StairPost", "hanging")
		builder.call("build_wall_lantern", c8_node, WreckStructure.get_world_pos(22.4, -1.55, -2.15), "Lantern_C8_Bow", "wall_bracket_port")

	# 6. Estación detallada de la Bomba de Sentina (BilgePump_C8 en 1.55, -3.25)
	var pump_base := WreckStructure.get_world_pos(1.55, -3.35, -3.25)
	for ry: float in [0.45, 1.15, 1.95]:
		_add_box_to_st(st_iron, pump_base + Vector3(0.0, ry, 0.0), Vector3(0.42, 0.065, 0.42))
	# Canaleta de madera de desagüe saliendo desde la bomba hacia babor
	ShipGeometry.beam(st_dark, pump_base + Vector3(0.0, 0.95, -0.10), pump_base + Vector3(0.0, 0.72, -1.85), 0.24, 0.12)
	_add_wooden_bucket(st_oak, st_iron, WreckStructure.get_world_pos(2.35, -3.34, -3.55), Vector3(0.0, 18.0, 0.0))
	_add_wooden_bucket(st_oak, st_iron, WreckStructure.get_world_pos(0.85, -3.26, -3.85), Vector3(76.0, -34.0, 12.0))
	_add_rope_coil(st_rope, WreckStructure.get_world_pos(2.55, -3.34, -4.15), 0.10, 0.36, 2.2, 0.032)

	# 7. Bahías de carga narrativas en costados, proa y popa (fuera de pasillos y escaleras!)
	#    Cunas de barriles (barrel chocks), cajas con lonas impermeables, sacos de lastre y vergas de repuesto
	var cargo_bays := [
		{"pos": Vector3(-25.8, -3.38, -2.0), "yaw": 0.12, "tarp": true},
		{"pos": Vector3(-13.8, -3.38, -5.6), "yaw": -0.08, "tarp": true},
		{"pos": Vector3(-1.5, -3.38, -5.9),  "yaw": 0.16, "tarp": false},
		{"pos": Vector3(6.8, -3.38, -5.5),   "yaw": -0.14, "tarp": true},
		{"pos": Vector3(14.5, -3.36, -5.0),  "yaw": 0.22, "tarp": false},
		{"pos": Vector3(23.0, -3.32, 0.5),   "yaw": -0.25, "tarp": true},
		{"pos": Vector3(23.6, -3.32, -2.2),  "yaw": 0.32, "tarp": false},
		{"pos": Vector3(22.2, -3.28, 3.0),   "yaw": -0.18, "tarp": false},
	]
	for cb in cargo_bays:
		var raw_p: Vector3 = cb["pos"]
		var cp := WreckStructure.get_world_pos(raw_p.x, raw_p.y, raw_p.z)
		var yaw: float = cb["yaw"]
		# Palé / calzo de madera gruesa
		_add_box_to_st(st_dark, cp + Vector3(0.0, 0.08, 0.0), Vector3(1.65, 0.16, 1.15), yaw)
		# Cajas estibadas + cinchos metálicos
		_add_box_to_st(st_oak, cp + Vector3(-0.36, 0.52, -0.06), Vector3(0.76, 0.74, 0.76), yaw + 0.06)
		_add_box_to_st(st_iron, cp + Vector3(-0.36, 0.52, -0.06), Vector3(0.79, 0.08, 0.79), yaw + 0.06)
		_add_box_to_st(st_oak, cp + Vector3(0.42, 0.44, 0.08), Vector3(0.68, 0.58, 0.68), yaw - 0.10)
		if bool(cb["tarp"]):
			# Lona encerada mojada cubriendo la estiba con caída orgánica
			_add_box_to_st(st_tarp, cp + Vector3(-0.08, 0.93, 0.02), Vector3(1.38, 0.08, 0.92), yaw + 0.04)
			_add_box_to_st(st_tarp, cp + Vector3(-0.08, 0.62, 0.47), Vector3(1.28, 0.56, 0.06), yaw + 0.04)
		else:
			# Sacos de arpillera húmeda apilados sobre las cajas
			_add_box_to_st(st_sack, cp + Vector3(0.32, 0.84, 0.05), Vector3(0.56, 0.24, 0.42), yaw + 0.25)
			_add_box_to_st(st_sack, cp + Vector3(-0.22, 0.98, -0.05), Vector3(0.52, 0.22, 0.38), yaw - 0.18)
		var b_ao := PbrMaterialKit.create_blob_shadow(1.15, 0.85, 0.58)
		b_ao.position = cp + Vector3(0.0, 0.015, 0.0)
		aaa.add_child(b_ao)

	# Verga de madera de repuesto y grandes cabos de ancla enrollados en la proa de C8 (x = 19..25)
	ShipGeometry.beam(st_dark, WreckStructure.get_world_pos(18.5, -3.12, -4.6), WreckStructure.get_world_pos(24.6, -2.55, -2.8), 0.22, 0.22)
	ShipGeometry.beam(st_oak, WreckStructure.get_world_pos(19.2, -3.16, -4.3), WreckStructure.get_world_pos(24.2, -3.02, -3.2), 0.16, 0.16)
	_add_rope_coil(st_rope, WreckStructure.get_world_pos(20.6, -3.28, -0.4), 0.16, 0.58, 2.6, 0.046)
	_add_rope_coil(st_rope, WreckStructure.get_world_pos(-26.8, -3.32, 2.2), 0.14, 0.48, 2.4, 0.042)
	_add_wooden_bucket(st_oak, st_iron, WreckStructure.get_world_pos(19.8, -3.28, 0.55), Vector3(0.0, -25.0, 0.0))

	# 8. Meniscos suaves de agua alrededor de los huesos de dragón (reemplazan los viejos anillos toroides rígidos)
	var rib_water_spots := [
		Vector3(-26.2, -3.035, -6.85),
		Vector3(19.3, -3.035, -7.00),
		Vector3(22.65, -3.035, -6.22),
		Vector3(21.35, -3.035, 6.60),
		Vector3(-22.4, -3.035, 6.90),
		Vector3(-18.4, -3.035, 7.15),
	]
	for rws in rib_water_spots:
		var disc := _create_meniscus_disc(0.64, 0.56, Color(0.44, 0.58, 0.56, 0.14))
		disc.position = rws
		aaa.add_child(disc)

	# 9. Cangrejos vivos de sentina huyendo entre las cuadernas (canon PropBilgeWater!)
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

	# 10. Motas húmedas flotando en los haces de luz de C8 (GPUParticles3D suave, sin cuadros blancos)
	_add_c8_dust_motes(aaa)

	ShipGeometry.commit(aaa, "C8AAAOakStructures", st_oak)
	ShipGeometry.commit(aaa, "C8AAADarkTimbers", st_dark)
	ShipGeometry.commit(aaa, "C8AAAWaterlineAlgae", st_algae)
	ShipGeometry.commit(aaa, "C8AAAIronHardware", st_iron)
	ShipGeometry.commit(aaa, "C8AAARopeCoils", st_rope)
	ShipGeometry.commit(aaa, "C8AAACargoTarps", st_tarp)
	ShipGeometry.commit(aaa, "C8AAACargoSacks", st_sack)

static func _add_c8_dust_motes(parent: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.name = "C8BilgeDustMotes"
	p.position = Vector3(-3.0, -1.65, 0.0)
	p.amount = 42
	p.lifetime = 5.5
	p.preprocess = 2.0
	p.visibility_aabb = AABB(Vector3(-28, -3, -8), Vector3(56, 6, 16))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(22.0, 1.35, 5.2)
	proc.gravity = Vector3(0.0, -0.025, 0.0)
	proc.initial_velocity_min = 0.02
	proc.initial_velocity_max = 0.07
	proc.direction = Vector3(0.2, 0.4, 0.1)
	proc.spread = 180.0
	proc.scale_min = 0.35
	proc.scale_max = 0.85
	proc.color = Color(0.84, 0.92, 0.90, 0.16)
	p.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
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
# BODEGA SUMERGIDA C9 — ACABADO TRIPLE-A SUBMARINO
# ==============================================================================
static func build_c9_aaa_dressing(_builder: Node, c9_node: Node3D) -> void:
	var aaa := Node3D.new()
	aaa.name = "C9_TripleADressing"
	c9_node.add_child(aaa)

	var mat_keel := PbrMaterialKit.create_waterlogged_wood_pbr("#445854")
	mat_keel.roughness = 0.44
	mat_keel.metallic_specular = 0.38
	var mat_oak_sub := PbrMaterialKit.create_wet_wreck_wood_pbr("#5a6e67", 0.34, 0.48, 0.36)
	var mat_iron := PbrMaterialKit.create_iron_pbr("#3b4649", 0.70, 0.52)
	var mat_basalt := PbrMaterialKit.create_basalt_rock_pbr("#364c54", 0.22)
	var mat_clay := PbrMaterialKit.create_oak_furniture_pbr("#b46e50", 0.70)
	mat_clay.roughness = 0.64
	var mat_brass := PbrMaterialKit.create_aged_copper_pbr("#d8b25e")
	mat_brass.metallic = 0.76
	mat_brass.roughness = 0.32
	var mat_coral_glow := PbrMaterialKit.create_barnacle_pbr("#e88a6e")
	mat_coral_glow.roughness = 0.48
	mat_coral_glow.emission_enabled = true
	mat_coral_glow.emission = Color("#9e4430")
	mat_coral_glow.emission_energy_multiplier = 0.14
	var mat_anemone := PbrMaterialKit.create_barnacle_pbr("#4cdbd0")
	mat_anemone.roughness = 0.42
	mat_anemone.emission_enabled = true
	mat_anemone.emission = Color("#1e8c88")
	mat_anemone.emission_energy_multiplier = 0.16

	var st_keel := ShipGeometry.begin(mat_keel)
	var st_oak := ShipGeometry.begin(mat_oak_sub)
	var st_iron := ShipGeometry.begin(mat_iron)
	var st_basalt := ShipGeometry.begin(mat_basalt)
	var st_clay := ShipGeometry.begin(mat_clay)
	var st_brass := ShipGeometry.begin(mat_brass)
	var st_coral := ShipGeometry.begin(mat_coral_glow)
	var st_anem := ShipGeometry.begin(mat_anemone)

	# 1. Sobrequilla masiva (Keelson) y cuadernas de fondo (Floor Riders) visibles bajo las cáusticas
	var kx := -29.6
	while kx < 26.8:
		var nkx := minf(26.8, kx + 2.6)
		ShipGeometry.beam(
			st_keel,
			WreckStructure.get_world_pos(kx, -6.37, 0.0),
			WreckStructure.get_world_pos(nkx, -6.37, 0.0),
			0.58, 0.08
		)
		# Varengas transversales de fondo cada 2.6 m (bajo relieve de 5 cm)
		var bm := WreckStructure.get_beam_at(kx) * 0.72
		ShipGeometry.beam(
			st_oak,
			WreckStructure.get_world_pos(kx, -6.38, -bm),
			WreckStructure.get_world_pos(kx, -6.38, bm),
			0.22, 0.055
		)
		# Placa metálica de perno de quilla
		_add_box_to_st(st_iron, WreckStructure.get_world_pos(kx, -6.325, 0.0), Vector3(0.28, 0.03, 0.36))
		kx = nkx

	# 2. Herrajes de hierro, plintos y cartelas en todos los puntales de C9
	for px in [-23.0, -13.0, -5.5, 3.0, 9.5]:
		for pz in [-2.0, 1.8]:
			var bp := WreckStructure.get_world_pos(float(px), -6.40, float(pz))
			var tp := WreckStructure.get_world_pos(float(px), -3.52, float(pz))
			_add_box_to_st(st_keel, bp + Vector3(0.0, 0.16, 0.0), Vector3(0.48, 0.32, 0.48))
			_add_box_to_st(st_iron, bp + Vector3(0.0, 0.38, 0.0), Vector3(0.35, 0.08, 0.35))
			_add_box_to_st(st_iron, bp + Vector3(0.0, 1.55, 0.0), Vector3(0.33, 0.07, 0.33))
			_add_box_to_st(st_iron, tp - Vector3(0.0, 0.16, 0.0), Vector3(0.35, 0.08, 0.35))
			ShipGeometry.beam(st_keel, tp - Vector3(0.0, 0.65, 0.0), tp + Vector3(0.55, -0.04, 0.0), 0.14)
			ShipGeometry.beam(st_keel, tp - Vector3(0.0, 0.65, 0.0), tp + Vector3(-0.55, -0.04, 0.0), 0.14)
			var p9_ao := PbrMaterialKit.create_blob_shadow(0.62, 0.62, 0.62)
			p9_ao.position = bp + Vector3(0.0, 0.015, 0.0)
			aaa.add_child(p9_ao)

	# 3. Brecha Submarina P16 (-30.75, z in [-1.45, 1.45]): madera rasgada + arrecife oceánico exterior retroiluminado
	var sx := WreckStructure.STERN_X
	# Tracas quebradas y astillas dobladas hacia adentro rodeando el portal P16
	for side_z: float in [-1.0, 1.0]:
		var z_edge: float = side_z * 1.48
		for bi in range(5):
			var by: float = -6.05 + float(bi) * 0.56
			var jag_z: float = z_edge - side_z * (0.14 + float((bi * 3) % 3) * 0.12)
			var jag_x: float = sx + 0.45 + float(bi % 2) * 0.34
			ShipGeometry.beam(
				st_oak,
				WreckStructure.get_world_pos(sx - 0.15, by, z_edge + side_z * 0.35),
				WreckStructure.get_world_pos(jag_x, by + 0.08, jag_z),
				0.18, 0.07
			)
		# Dintel roto superior sobre P16
		ShipGeometry.beam(
			st_keel,
			WreckStructure.get_world_pos(sx - 0.1, -3.48, side_z * 1.75),
			WreckStructure.get_world_pos(sx + 0.32, -3.72, side_z * 0.45),
			0.22, 0.14
		)
	# Rocas basálticas submarinas enmarcando el fondo marino exterior más allá de P16 (x = -31.8..-35.6)
	var reef_rocks := [
		{"p": Vector3(-32.8, -5.85, -2.15), "s": Vector3(2.2, 2.1, 2.0), "yaw": 0.4},
		{"p": Vector3(-32.6, -5.90,  2.20), "s": Vector3(2.1, 1.9, 2.2), "yaw": -0.5},
		{"p": Vector3(-34.6, -5.50, -0.95), "s": Vector3(2.4, 2.6, 2.1), "yaw": 0.9},
		{"p": Vector3(-34.8, -5.65,  1.25), "s": Vector3(2.3, 2.2, 2.2), "yaw": -0.7},
		{"p": Vector3(-33.4, -6.35,  0.00), "s": Vector3(4.2, 0.35, 5.2), "yaw": 0.0},
	]
	for rr in reef_rocks:
		var rp: Vector3 = rr["p"]
		_add_box_to_st(st_basalt, WreckStructure.get_world_pos(rp.x, rp.y, rp.z), rr["s"], float(rr["yaw"]))

	# Retroiluminación oceánica cian entrando desde el arrecife exterior por la brecha P16
	var portal_light := OmniLight3D.new()
	portal_light.name = "C9_SternPortalBacklight"
	portal_light.position = WreckStructure.get_world_pos(-32.2, -4.65, 0.0)
	portal_light.light_color = Color("#5ce4f8")
	portal_light.light_energy = 4.2
	portal_light.omni_range = 19.0
	portal_light.omni_attenuation = 1.05
	portal_light.shadow_enabled = false
	aaa.add_child(portal_light)

	# 4. Dos Bolsas de Aire Respirables canónicas con membrana translúcida de borde difuminado (sin discos rígidos)
	var air_grad := Gradient.new()
	air_grad.set_color(0, Color(0.76, 0.96, 1.0, 0.28))
	air_grad.add_point(0.55, Color(0.54, 0.88, 0.96, 0.16))
	air_grad.set_color(2, Color(0.36, 0.78, 0.88, 0.0))
	var air_tex := GradientTexture2D.new()
	air_tex.gradient = air_grad
	air_tex.fill = GradientTexture2D.FILL_RADIAL
	air_tex.fill_from = Vector2(0.5, 0.5)
	air_tex.fill_to = Vector2(0.5, 0.0)
	air_tex.width = 64
	air_tex.height = 64

	var mat_air := StandardMaterial3D.new()
	mat_air.albedo_texture = air_tex
	mat_air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_air.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_air.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_air.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for ap_cfg in [
		{"name": "AirPocketCanopy_Stairs", "pos": Vector3(13.2, -3.50, 2.25), "rx": 2.4, "rz": 2.1},
		{"name": "AirPocketCanopy_P14",    "pos": Vector3(-17.5, -3.54, -3.2), "rx": 2.2, "rz": 2.0},
	]:
		var canopy := MeshInstance3D.new()
		canopy.name = str(ap_cfg["name"])
		var cpl := PlaneMesh.new()
		cpl.size = Vector2(float(ap_cfg["rx"]), float(ap_cfg["rz"]))
		canopy.mesh = cpl
		canopy.position = ap_cfg["pos"]
		canopy.material_override = mat_air
		canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aaa.add_child(canopy)

	# Filtración marina en la proa de C9 para dar legibilidad al ancla gigante y bahía proel
	var bow_spill := OmniLight3D.new()
	bow_spill.name = "HoldBowSpill_Glow"
	bow_spill.position = WreckStructure.get_world_pos(21.5, -4.15, -0.4)
	bow_spill.light_color = Color("#62cadc")
	bow_spill.light_energy = 2.65
	bow_spill.omni_range = 20.0
	bow_spill.omni_attenuation = 1.04
	bow_spill.shadow_enabled = false
	aaa.add_child(bow_spill)

	# 5. Composición focal AAA alrededor del Cofre de Hierro Sumergido (-19.5, -6.32, -3.2)
	var chest_c := Vector3(-19.5, -6.36, -3.2)
	# Tablones caídos del camarote del capitán + cadena oxidada + ánforas + destello de cerradura de latón
	ShipGeometry.beam(st_oak, chest_c + Vector3(-1.1, 0.04, 0.45), chest_c + Vector3(0.95, 0.09, 0.68), 0.20, 0.05)
	ShipGeometry.beam(st_oak, chest_c + Vector3(-0.7, 0.04, -0.62), chest_c + Vector3(0.85, 0.06, -0.45), 0.18, 0.05)
	_add_catenary_chain(st_iron, chest_c + Vector3(-0.55, 0.12, 0.38), chest_c + Vector3(1.25, 0.05, 0.85), -0.06, 8, 0.036)
	_add_amphora(st_clay, chest_c + Vector3(0.95, 0.04, -0.25), 0.4, 0.58, 0.92)
	_add_amphora(st_clay, chest_c + Vector3(-0.98, 0.02, -0.35), -0.8, 0.16, 1.04)
	# Relieve de herraje y cerradura de latón envejecido brillando suavemente junto al cofre
	_add_box_to_st(st_brass, chest_c + Vector3(0.0, 0.34, 0.36), Vector3(0.18, 0.16, 0.06), deg_to_rad(-22.0))
	_add_box_to_st(st_brass, chest_c + Vector3(0.55, 0.06, 0.42), Vector3(0.16, 0.06, 0.12), 0.55)

	# 6. Ancla gigante hundida y cadena pesada en la proa de C9 (x = 20..26, fuera de escalera x=12.75..18.75!)
	var anc_base := WreckStructure.get_world_pos(23.8, -6.35, -0.6)
	var anc_top := WreckStructure.get_world_pos(25.2, -4.15, -1.0)
	ShipGeometry.beam(st_iron, anc_base, anc_top, 0.18, 0.18)
	# Cepo de madera pesada en la parte superior del ancla
	ShipGeometry.beam(st_keel, anc_top + Vector3(0.0, -0.28, -1.15), anc_top + Vector3(0.0, -0.28, 1.15), 0.24, 0.20)
	# Brazos curvos y uñas del ancla
	ShipGeometry.tube(st_iron, [
		anc_base + Vector3(-0.35, 0.85, -1.05),
		anc_base + Vector3(-0.15, 0.20, -0.58),
		anc_base,
		anc_base + Vector3(0.10, 0.22, 0.62),
		anc_base + Vector3(0.30, 0.88, 1.08),
	], 0.10, 6)
	# Cadena gruesa cayendo desde el arganeo del ancla hacia el centro de proa
	_add_catenary_chain(st_iron, anc_top + Vector3(0.0, 0.10, 0.0), WreckStructure.get_world_pos(20.6, -6.32, -1.4), 0.45, 10, 0.055)
	_add_rope_coil(st_iron, WreckStructure.get_world_pos(20.4, -6.34, -1.4), 0.16, 0.64, 2.4, 0.050)

	# 7. Bahías laterales de carga sumergida, piedras de lastre, ánforas y cajas rotas (pasillo central libre!)
	var c9_cargo_spots := [
		Vector3(-25.4, -6.38, 2.65),
		Vector3(-12.2, -6.38, -2.95),
		Vector3(-3.8, -6.38, 2.85),
		Vector3(2.4, -6.38, -2.95),
		Vector3(7.6, -6.38, -2.75),
		Vector3(21.4, -6.38, 1.95),
		Vector3(22.8, -6.38, -2.45),
	]
	for idx_c in range(c9_cargo_spots.size()):
		var raw_s: Vector3 = c9_cargo_spots[idx_c]
		var sp := WreckStructure.get_world_pos(raw_s.x, raw_s.y, raw_s.z)
		var yaw := float(idx_c) * 0.72
		# Piedras de lastre oscuras junto al casco
		_add_box_to_st(st_basalt, sp + Vector3(-0.35, 0.14, 0.18), Vector3(0.62, 0.28, 0.54), yaw)
		_add_box_to_st(st_basalt, sp + Vector3(0.28, 0.11, -0.22), Vector3(0.48, 0.22, 0.46), yaw + 0.5)
		# Restos de caja mercantil o ánfora
		if idx_c % 2 == 0:
			_add_box_to_st(st_oak, sp + Vector3(0.0, 0.34, 0.0), Vector3(0.76, 0.64, 0.72), yaw - 0.2)
			_add_box_to_st(st_iron, sp + Vector3(0.0, 0.34, 0.0), Vector3(0.79, 0.07, 0.75), yaw - 0.2)
			_add_amphora(st_clay, sp + Vector3(0.68, 0.06, 0.22), yaw + 0.4, 0.78, 0.88)
		else:
			_add_amphora(st_clay, sp + Vector3(-0.22, 0.02, -0.10), yaw, 0.12, 1.02)
			_add_amphora(st_clay, sp + Vector3(0.32, 0.08, 0.20), yaw + 1.4, 0.92, 0.90)
		var c_ao := PbrMaterialKit.create_blob_shadow(0.95, 0.82, 0.56)
		c_ao.position = sp + Vector3(0.0, 0.015, 0.0)
		aaa.add_child(c_ao)

	# 8. Corales luminosos cálidos, anémonas turquesa y estrellas de mar en zonas iluminadas por cáusticas
	var flora_spots := [
		{"p": Vector3(-27.6, -6.36, -1.75), "warm": true},
		{"p": Vector3(-26.8, -6.36,  1.85), "warm": false},
		{"p": Vector3(-20.4, -6.36, -2.35), "warm": true},
		{"p": Vector3(-16.8, -6.36,  2.15), "warm": false},
		{"p": Vector3(-10.2, -6.36, -2.45), "warm": true},
		{"p": Vector3(-4.6, -6.36,   2.25), "warm": false},
		{"p": Vector3(1.8, -6.36,   -2.35), "warm": true},
		{"p": Vector3(8.4, -6.36,    2.10), "warm": false},
		{"p": Vector3(14.5, -6.36,  -2.20), "warm": true},
		{"p": Vector3(19.2, -6.36,   1.65), "warm": false},
	]
	for fi in range(flora_spots.size()):
		var fl: Dictionary = flora_spots[fi]
		var fp := WreckStructure.get_world_pos((fl["p"] as Vector3).x, (fl["p"] as Vector3).y, (fl["p"] as Vector3).z)
		var st_target := st_coral if bool(fl["warm"]) else st_anem
		# Racimo de pólipos / coral cáliz vibrante
		for k in range(5):
			var ka := TAU * float(k) / 5.0 + float(fi) * 0.6
			var lean := Vector3(cos(ka) * 0.18, 0.34 + float(k % 3) * 0.09, sin(ka) * 0.18)
			ShipGeometry.tube(st_target, [fp + Vector3(cos(ka) * 0.08, 0.0, sin(ka) * 0.08), fp + lean * 0.55, fp + lean], 0.052, 5)
		# Estrella de mar de 5 brazos cerca de cada racimo
		var star_c := fp + Vector3(0.45 * cos(float(fi)), 0.025, 0.45 * sin(float(fi)))
		for arm in range(5):
			var aa := TAU * float(arm) / 5.0 + float(fi)
			ShipGeometry.tube(st_coral, [star_c, star_c + Vector3(cos(aa) * 0.22, 0.005, sin(aa) * 0.22)], 0.026, 4)

	# 9. Corrientes ascendentes de micro-burbujas y plancton submarino (GPUParticles3D suave)
	_add_c9_underwater_particles(aaa)

	ShipGeometry.commit(aaa, "C9AAAKeelsonAndKnees", st_keel)
	ShipGeometry.commit(aaa, "C9AAASubmergedOak", st_oak)
	ShipGeometry.commit(aaa, "C9AAAIronAndAnchor", st_iron)
	ShipGeometry.commit(aaa, "C9AAABasaltReefAndBallast", st_basalt)
	ShipGeometry.commit(aaa, "C9AAAAmphorae", st_clay)
	ShipGeometry.commit(aaa, "C9AAABrassAccents", st_brass)
	ShipGeometry.commit(aaa, "C9AAAWarmCorals", st_coral)
	ShipGeometry.commit(aaa, "C9AAAAnemones", st_anem)

static func _add_c9_underwater_particles(parent: Node3D) -> void:
	# 1. Burbujas ascendentes desde brecha P16, cofre, costillas y bolsas de aire
	var bub := GPUParticles3D.new()
	bub.name = "C9RisingBubbles"
	bub.position = Vector3(-12.0, -6.15, 0.0)
	bub.amount = 64
	bub.lifetime = 4.6
	bub.preprocess = 2.0
	bub.visibility_aabb = AABB(Vector3(-22, -1, -7), Vector3(48, 5, 14))
	bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var bproc := ParticleProcessMaterial.new()
	bproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	bproc.emission_box_extents = Vector3(19.0, 0.25, 3.6)
	bproc.gravity = Vector3(0.0, 0.22, 0.0)
	bproc.initial_velocity_min = 0.14
	bproc.initial_velocity_max = 0.34
	bproc.direction = Vector3(0.0, 1.0, 0.0)
	bproc.spread = 16.0
	bproc.scale_min = 0.35
	bproc.scale_max = 0.95
	bproc.color = Color(0.68, 0.94, 1.0, 0.34)
	bub.process_material = bproc

	var bq := QuadMesh.new()
	bq.size = Vector2(0.09, 0.09)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_texture = _get_soft_particle_texture()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bmat.vertex_color_use_as_albedo = true
	bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bq.material = bmat
	bub.draw_pass_1 = bq
	parent.add_child(bub)

	# 2. Plancton / nieve marina suspendida flotando suavemente por toda la bodega
	var snow := GPUParticles3D.new()
	snow.name = "C9MarineSnow"
	snow.position = Vector3(-4.0, -4.85, 0.0)
	snow.amount = 54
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
	sproc.scale_min = 0.35
	sproc.scale_max = 0.85
	sproc.color = Color(0.58, 0.88, 0.94, 0.18)
	snow.process_material = sproc

	var sq := QuadMesh.new()
	sq.size = Vector2(0.075, 0.075)
	sq.material = bmat
	snow.draw_pass_1 = sq
	parent.add_child(snow)
