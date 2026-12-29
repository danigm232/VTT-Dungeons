class_name PleamarArtKit
extends RefCounted

## Kit procedural modular AAA HD-2D / Underdark (referencia Baldur's Gate 3 + Octopath Traveler)
## para Las Cuevas de Pleamar (Godot 4.7.2 Forward+ · optimizado con MultiMesh para GeForce MX350):
## - Hongos orgánicos de 16 segmentos con tallos fibrosos retorcidos, cavidad de láminas y bordes ondulados.
## - Colmenilla Rubí tamaño barril con pliegues cerebrales 3D (circunvoluciones gyri/sulci) y brillo rojo interno.
## - Nido de estirges bulboso, gelatinoso, translúcido y húmedo adherido a la pared SW y trepando al techo (cero lava).
## - Cristales prismáticos con facetas especulares nítidas + zócalos/geodas de roca basáltica para incrustación en muros.
## - Humo sulfúrico orgánico FBM en capas (cero círculos planos) y manchas/rastros de hollín FBM en paredes y suelo.

static func create_mushroom_mesh(style: String = "broad") -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Perfil radial [radio, altura, uv_y]:
	# uv_y 0.00..0.44 = tallo fibroso; 0.45..0.58 = láminas inferiores brillantes; 0.59..1.00 = sombrero superior orgánico oscuro
	var profile: Array[Vector3] = []
	var segs := 22
	var bend_x := 0.11
	var bend_z := 0.05
	match style:
		"tall_bell":
			segs = 18
			bend_x = 0.15
			bend_z = -0.06
			profile = [
				Vector3(0.14, 0.00, 0.00),
				Vector3(0.09, 0.24, 0.14),
				Vector3(0.072, 0.62, 0.30),
				Vector3(0.062, 0.98, 0.43),
				Vector3(0.19, 0.93, 0.50),
				Vector3(0.34, 0.87, 0.58),
				Vector3(0.36, 1.02, 0.72),
				Vector3(0.24, 1.24, 0.87),
				Vector3(0.09, 1.38, 0.96),
				Vector3(0.015, 1.42, 1.00),
			]
		"wall_shelf":
			segs = 18
			bend_x = 0.22
			bend_z = 0.0
			profile = [
				Vector3(0.09, 0.00, 0.00),
				Vector3(0.07, 0.18, 0.22),
				Vector3(0.08, 0.34, 0.42),
				Vector3(0.26, 0.32, 0.52),
				Vector3(0.46, 0.34, 0.60),
				Vector3(0.48, 0.43, 0.74),
				Vector3(0.28, 0.50, 0.90),
				Vector3(0.02, 0.53, 1.00),
			]
		"cluster_bulb":
			segs = 20
			bend_x = 0.09
			bend_z = 0.04
			profile = [
				Vector3(0.19, 0.00, 0.00),
				Vector3(0.13, 0.26, 0.16),
				Vector3(0.11, 0.54, 0.32),
				Vector3(0.10, 0.72, 0.43),
				Vector3(0.30, 0.68, 0.51),
				Vector3(0.54, 0.63, 0.58),
				Vector3(0.58, 0.78, 0.72),
				Vector3(0.42, 0.98, 0.87),
				Vector3(0.16, 1.11, 0.96),
				Vector3(0.02, 1.15, 1.00),
			]
		"heartcap":
			segs = 22
			bend_x = 0.07
			bend_z = -0.03
			profile = [
				Vector3(0.15, 0.00, 0.00),
				Vector3(0.105, 0.24, 0.18),
				Vector3(0.092, 0.56, 0.42),
				Vector3(0.26, 0.53, 0.51),
				Vector3(0.46, 0.50, 0.58),
				Vector3(0.50, 0.68, 0.73),
				Vector3(0.34, 0.88, 0.88),
				Vector3(0.12, 0.98, 0.96),
				Vector3(0.02, 1.01, 1.00),
			]
		_: # "broad" (árboles fúngicos gigantes y medianos)
			segs = 22
			bend_x = 0.12
			bend_z = 0.05
			profile = [
				Vector3(0.22, 0.00, 0.00),
				Vector3(0.145, 0.24, 0.15),
				Vector3(0.120, 0.52, 0.30),
				Vector3(0.108, 0.74, 0.43),
				Vector3(0.34, 0.69, 0.50),
				Vector3(0.62, 0.63, 0.58),
				Vector3(0.68, 0.76, 0.71),
				Vector3(0.50, 0.93, 0.85),
				Vector3(0.22, 1.05, 0.95),
				Vector3(0.02, 1.09, 1.00),
			]

	for ring_i in range(profile.size() - 1):
		var p0 := profile[ring_i]
		var p1 := profile[ring_i + 1]
		var t0 := float(ring_i) / float(profile.size() - 1)
		var t1 := float(ring_i + 1) / float(profile.size() - 1)
		for s in range(segs):
			var a0 := float(s) / float(segs) * TAU
			var a1 := float(s + 1) / float(segs) * TAU
			var v00 := _mush_pt(p0, a0, t0, bend_x, bend_z, style)
			var v10 := _mush_pt(p0, a1, t0, bend_x, bend_z, style)
			var v11 := _mush_pt(p1, a1, t1, bend_x, bend_z, style)
			var v01 := _mush_pt(p1, a0, t1, bend_x, bend_z, style)

			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(u0, p0.z)); st.add_vertex(v00)
			st.set_uv(Vector2(u1, p0.z)); st.add_vertex(v10)
			st.set_uv(Vector2(u1, p1.z)); st.add_vertex(v11)
			st.set_uv(Vector2(u0, p0.z)); st.add_vertex(v00)
			st.set_uv(Vector2(u1, p1.z)); st.add_vertex(v11)
			st.set_uv(Vector2(u0, p1.z)); st.add_vertex(v01)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _mush_pt(prof: Vector3, ang: float, t: float, bend_x: float, bend_z: float, style: String) -> Vector3:
	var r := prof.x
	var y := prof.y
	if prof.z < 0.45:
		# Estrías fibrosas retorcidas y raíces basales en el tallo
		var root_flare := (1.0 - smoothstep(0.0, 0.18, prof.z)) * 0.14 * sin(ang * 5.0)
		var twist_fiber := 0.055 * sin(ang * 8.0 + y * 5.5)
		r *= 1.0 + root_flare + twist_fiber
	elif prof.z >= 0.50 and prof.z <= 0.96:
		if style == "heartcap":
			# Hendidura orgánica clara en forma de corazón
			r *= 1.0 + 0.18 * cos(ang) - 0.22 * pow(absf(sin(ang * 0.5)), 0.68)
			y += 0.025 * cos(ang * 2.0)
		elif style == "wall_shelf":
			# Repisa arriñonada adherida a la pared en -X
			r *= 0.85 + 0.30 * maxf(0.0, cos(ang)) + 0.07 * sin(ang * 5.0)
		else:
			# Borde ondulado orgánico fluido (sin esquinas pentagonales rígidas · AAA-02 / AAA-06)
			var rim_w := sin(clampf((prof.z - 0.50) / 0.46, 0.0, 1.0) * PI)
			r *= 1.0 + (0.044 * sin(ang * 3.0 + 0.7) + 0.026 * cos(ang * 5.0 - 0.4) + 0.016 * sin(ang * 8.0 + 1.1)) * rim_w
			y += (0.036 * sin(ang * 4.0 + 0.3) - 0.018 * cos(ang * 7.0) + 0.010 * sin(ang * 11.0)) * rim_w
	var ox := sin(t * PI * 0.82) * bend_x
	var oz := sin(t * PI * 0.65) * bend_z
	return Vector3(cos(ang) * r + ox, y, sin(ang) * r + oz)

## Colmenilla Rubí tamaño barril (~1,40 m alto x ~1,06 m ancho) con pliegues laberínticos 3D tipo cerebro humano (08_b5)
static func create_cerebral_ruby_morel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Tallo carnoso acanalado de base ancha (soporte tipo barril)
	var stem_rings := 6
	var stem_segs := 20
	for ri in range(stem_rings):
		var v0 := float(ri) / float(stem_rings)
		var v1 := float(ri + 1) / float(stem_rings)
		for si in range(stem_segs):
			var a0 := float(si) / float(stem_segs) * TAU
			var a1 := float(si + 1) / float(stem_segs) * TAU
			var p00 := _morel_stem_pt(v0, a0)
			var p10 := _morel_stem_pt(v0, a1)
			var p11 := _morel_stem_pt(v1, a1)
			var p01 := _morel_stem_pt(v1, a0)
			var c_stem := Color(0.85, 0.0, 0.0, 1.0) # marca tallo en COLOR.g = 0
			st.set_color(c_stem)
			st.set_uv(Vector2(float(si) / float(stem_segs), v0 * 0.30)); st.add_vertex(p00)
			st.set_uv(Vector2(float(si + 1) / float(stem_segs), v0 * 0.30)); st.add_vertex(p10)
			st.set_uv(Vector2(float(si + 1) / float(stem_segs), v1 * 0.30)); st.add_vertex(p11)
			st.set_uv(Vector2(float(si) / float(stem_segs), v0 * 0.30)); st.add_vertex(p00)
			st.set_uv(Vector2(float(si + 1) / float(stem_segs), v1 * 0.30)); st.add_vertex(p11)
			st.set_uv(Vector2(float(si) / float(stem_segs), v1 * 0.30)); st.add_vertex(p01)

	# 2. Sombrero ovoide tamaño barril esculpido con circunvoluciones cerebrales profundas (gyri y sulci 3D)
	var stacks := 34
	var slices := 44
	for i in range(stacks):
		var u0 := float(i) / float(stacks)
		var u1 := float(i + 1) / float(stacks)
		for j in range(slices):
			var th0 := float(j) / float(slices) * TAU
			var th1 := float(j + 1) / float(slices) * TAU
			var d00 := _cerebral_cap_pt(u0, th0)
			var d10 := _cerebral_cap_pt(u0, th1)
			var d11 := _cerebral_cap_pt(u1, th1)
			var d01 := _cerebral_cap_pt(u1, th0)

			var p00: Vector3 = d00["p"]
			var p10: Vector3 = d10["p"]
			var p11: Vector3 = d11["p"]
			var p01: Vector3 = d01["p"]
			var g00 := Color(float(d00["gyri"]), 1.0, 0.0, 1.0)
			var g10 := Color(float(d10["gyri"]), 1.0, 0.0, 1.0)
			var g11 := Color(float(d11["gyri"]), 1.0, 0.0, 1.0)
			var g01 := Color(float(d01["gyri"]), 1.0, 0.0, 1.0)

			var uv0 := 0.32 + u0 * 0.68
			var uv1 := 0.32 + u1 * 0.68
			var s0 := float(j) / float(slices)
			var s1 := float(j + 1) / float(slices)

			st.set_color(g00); st.set_uv(Vector2(s0, uv0)); st.add_vertex(p00)
			st.set_color(g10); st.set_uv(Vector2(s1, uv0)); st.add_vertex(p10)
			st.set_color(g11); st.set_uv(Vector2(s1, uv1)); st.add_vertex(p11)

			st.set_color(g00); st.set_uv(Vector2(s0, uv0)); st.add_vertex(p00)
			st.set_color(g11); st.set_uv(Vector2(s1, uv1)); st.add_vertex(p11)
			st.set_color(g01); st.set_uv(Vector2(s0, uv1)); st.add_vertex(p01)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _morel_stem_pt(v: float, ang: float) -> Vector3:
	# Tallo orgánico plegado con raíces miceliales acampanadas en la base (elimina el cilindro gris liso · AAA-07)
	var y := v * 0.42 - 0.03
	var root_flare := pow(1.0 - v, 2.2) * (0.16 + 0.065 * sin(ang * 5.0 + 0.4))
	var ribs := 0.11 * sin(ang * 8.0 + v * 4.8) + 0.045 * cos(ang * 13.0 - v * 3.2)
	var r := (lerpf(0.28, 0.21, smoothstep(0.0, 0.85, v)) + root_flare) * (1.0 + ribs)
	var bend := sin(v * PI) * 0.035
	return Vector3(cos(ang) * r + bend, maxf(-0.04, y), sin(ang) * r - bend * 0.5)

static func _cerebral_fold_field(p: Vector3) -> float:
	# Campo laberíntico de circunvoluciones cerebrales (domain-warped sinusoidal ridges)
	var wx := p.x * 8.4 + 1.45 * sin(p.y * 7.2 + p.z * 6.4)
	var wy := p.y * 7.8 + 1.45 * sin(p.z * 7.6 - p.x * 6.8)
	var wz := p.z * 8.4 + 1.45 * cos(p.x * 7.0 + p.y * 6.6)
	var f1 := absf(sin(wx + cos(wy) * 1.35))
	var f2 := absf(cos(wz - sin(wy) * 1.35))
	var ridge := 1.0 - absf(f1 - f2)
	return clampf(pow(ridge, 1.35), 0.0, 1.0)

static func _cerebral_cap_pt(u: float, th: float) -> Dictionary:
	# Ovoide rechoncho tamaño barril desde y=0.30 m hasta y=1.44 m, radio máximo ~0.55 m
	var phi := lerpf(PI * 0.89, 0.03, u)
	var sin_p := sin(phi)
	var cos_p := cos(phi)
	var rx := 0.54 * (1.0 + 0.07 * sin(th * 3.0))
	var rz := 0.52 * (1.0 - 0.06 * cos(th * 2.0))
	var base_p := Vector3(sin_p * cos(th) * rx, 0.86 + cos_p * 0.56, sin_p * sin(th) * rz)
	var gyri := _cerebral_fold_field(base_p)
	var n_dir := Vector3(sin_p * cos(th), cos_p * 0.85, sin_p * sin(th)).normalized()
	# Surcos profundos (sulci) y circunvoluciones carnosas marcadas (gyri) tipo cerebro humano
	var disp := (gyri - 0.44) * 0.135 * sin(clampf(u * PI, 0.18, 2.96))
	return {"p": base_p + n_dir * disp, "gyri": gyri}

## Nido de Estirges bulboso, gelatinoso y húmedo adherido a la pared SW (-X, +Z) y trepando hacia el techo (~3,8 m)
static func create_wall_climbing_stirge_nest_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 17 sacos bulbosos cohesionados en una masa orgánica abovedada pegada a la esquina (sin columnas separadas · AAA-04)
	var lobes := [
		{"c": Vector3(0.04, 0.36, -0.04), "r": Vector3(0.92, 0.52, 0.86)},
		{"c": Vector3(0.62, 0.26, -0.18), "r": Vector3(0.56, 0.36, 0.52)},
		{"c": Vector3(-0.18, 0.32, -0.62), "r": Vector3(0.54, 0.38, 0.56)},
		{"c": Vector3(0.38, 0.28, 0.44), "r": Vector3(0.54, 0.34, 0.50)},
		{"c": Vector3(-0.24, 0.82, 0.14), "r": Vector3(0.76, 0.58, 0.72)},
		{"c": Vector3(0.18, 0.86, 0.22), "r": Vector3(0.58, 0.50, 0.54)},
		{"c": Vector3(-0.42, 1.32, -0.06), "r": Vector3(0.64, 0.56, 0.62)},
		{"c": Vector3(-0.36, 1.48, 0.36), "r": Vector3(0.62, 0.58, 0.58)},
		{"c": Vector3(-0.08, 1.34, 0.18), "r": Vector3(0.52, 0.48, 0.50)},
		{"c": Vector3(-0.54, 1.98, 0.26), "r": Vector3(0.58, 0.54, 0.54)},
		{"c": Vector3(-0.26, 2.08, 0.48), "r": Vector3(0.48, 0.48, 0.46)},
		{"c": Vector3(-0.62, 2.52, 0.16), "r": Vector3(0.52, 0.52, 0.48)},
		{"c": Vector3(-0.38, 2.66, 0.36), "r": Vector3(0.42, 0.44, 0.40)},
		{"c": Vector3(-0.60, 3.04, 0.32), "r": Vector3(0.44, 0.46, 0.42)},
		{"c": Vector3(-0.72, 3.46, 0.22), "r": Vector3(0.36, 0.42, 0.36)},
		{"c": Vector3(-0.54, 3.74, 0.42), "r": Vector3(0.30, 0.34, 0.30)},
	]
	var stacks := 13
	var slices := 18
	for lb in lobes:
		var cen: Vector3 = lb["c"]
		var rad: Vector3 = lb["r"]
		for i in range(stacks):
			var phi0 := float(i) / float(stacks) * PI
			var phi1 := float(i + 1) / float(stacks) * PI
			for j in range(slices):
				var th0 := float(j) / float(slices) * TAU
				var th1 := float(j + 1) / float(slices) * TAU
				var p00 := _wall_lobe_pt(cen, rad, phi0, th0)
				var p10 := _wall_lobe_pt(cen, rad, phi0, th1)
				var p11 := _wall_lobe_pt(cen, rad, phi1, th1)
				var p01 := _wall_lobe_pt(cen, rad, phi1, th0)
				st.set_color(Color.WHITE)
				st.set_uv(Vector2(float(j) / float(slices), float(i) / float(stacks))); st.add_vertex(p00)
				st.set_uv(Vector2(float(j + 1) / float(slices), float(i) / float(stacks))); st.add_vertex(p10)
				st.set_uv(Vector2(float(j + 1) / float(slices), float(i + 1) / float(stacks))); st.add_vertex(p11)
				st.set_uv(Vector2(float(j) / float(slices), float(i) / float(stacks))); st.add_vertex(p00)
				st.set_uv(Vector2(float(j + 1) / float(slices), float(i + 1) / float(stacks))); st.add_vertex(p11)
				st.set_uv(Vector2(float(j) / float(slices), float(i + 1) / float(stacks))); st.add_vertex(p01)

	# Raíces mucosas cortas anclando la base carnosa al suelo y al muro de basalto (sin varillas rectas al aire)
	var tendrils := [
		[Vector3(0.68, 0.02, -0.25), Vector3(0.15, 0.55, 0.05), 0.14, 0.09],
		[Vector3(0.18, 0.02, -0.78), Vector3(-0.18, 0.62, -0.18), 0.13, 0.08],
		[Vector3(0.76, 0.02, 0.34), Vector3(0.05, 0.68, 0.25), 0.14, 0.09],
		[Vector3(-0.55, 2.10, 0.34), Vector3(-0.92, 2.85, 0.12), 0.15, 0.09],
		[Vector3(-0.62, 3.20, 0.32), Vector3(-0.96, 4.05, 0.18), 0.13, 0.07],
	]
	for td in tendrils:
		_append_organic_tendril(st, td[0], td[1], float(td[2]), float(td[3]))

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _wall_lobe_pt(cen: Vector3, rad: Vector3, phi: float, th: float) -> Vector3:
	var bump := 1.0 + 0.10 * sin(th * 3.0 + phi * 4.0) + 0.05 * cos(th * 5.0 - phi * 3.0)
	# Ligera caída gravitatoria en la barriga inferior de cada saco gelatinoso
	var sag := -0.06 * pow(maxf(0.0, sin(phi)), 2.0)
	return Vector3(
		cen.x + sin(phi) * cos(th) * rad.x * bump,
		maxf(0.0, cen.y + cos(phi) * rad.y * bump + sag),
		cen.z + sin(phi) * sin(th) * rad.z * bump
	)

static func _append_organic_tendril(st: SurfaceTool, p_a: Vector3, p_b: Vector3, r_a: float, r_b: float) -> void:
	var segs := 7
	var rings := 5
	var dir := (p_b - p_a).normalized()
	var up_ref := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
	var side := dir.cross(up_ref).normalized()
	var up2 := side.cross(dir).normalized()
	for ri in range(rings):
		var t0 := float(ri) / float(rings)
		var t1 := float(ri + 1) / float(rings)
		var c0 := p_a.lerp(p_b, t0) + Vector3(0.0, -sin(t0 * PI) * 0.14, 0.0)
		var c1 := p_a.lerp(p_b, t1) + Vector3(0.0, -sin(t1 * PI) * 0.14, 0.0)
		var rad0 := lerpf(r_a, r_b, sin(t0 * PI * 0.5)) * (1.0 - 0.28 * sin(t0 * PI))
		var rad1 := lerpf(r_a, r_b, sin(t1 * PI * 0.5)) * (1.0 - 0.28 * sin(t1 * PI))
		for si in range(segs):
			var a0 := float(si) / float(segs) * TAU
			var a1 := float(si + 1) / float(segs) * TAU
			var v00 := c0 + (side * cos(a0) + up2 * sin(a0)) * rad0
			var v10 := c0 + (side * cos(a1) + up2 * sin(a1)) * rad0
			var v11 := c1 + (side * cos(a1) + up2 * sin(a1)) * rad1
			var v01 := c1 + (side * cos(a0) + up2 * sin(a0)) * rad1
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.0, t0)); st.add_vertex(v00)
			st.set_uv(Vector2(1.0, t0)); st.add_vertex(v10)
			st.set_uv(Vector2(1.0, t1)); st.add_vertex(v11)
			st.set_uv(Vector2(0.0, t0)); st.add_vertex(v00)
			st.set_uv(Vector2(1.0, t1)); st.add_vertex(v11)
			st.set_uv(Vector2(0.0, t1)); st.add_vertex(v01)

## Prisma cristalino hexagonal facetado con caras planas especulares nítidas (cristales de B5 y B6)
static func create_crystal_prism_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sides := 6
	var r_bot := 0.30
	var r_mid := 0.25
	var y_mid := 0.70
	var y_tip := 1.08
	var tip := Vector3(0.025, y_tip, -0.02)

	var bot: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in range(sides):
		var ang := float(i) / float(sides) * TAU
		var r_var := 1.0 + (0.16 if i % 2 == 0 else -0.09)
		bot.append(Vector3(cos(ang) * r_bot * r_var, 0.0, sin(ang) * r_bot * r_var))
		mid.append(Vector3(cos(ang) * r_mid * r_var, y_mid + (0.05 if i % 2 == 0 else -0.04), sin(ang) * r_mid * r_var))

	for i in range(sides):
		var ni := (i + 1) % sides
		var b0 := bot[i]
		var b1 := bot[ni]
		var m0 := mid[i]
		var m1 := mid[ni]
		var facet_id := float(i) / float(sides)
		var fcol := Color(1.0, 1.0, 1.0, facet_id)

		var n_side := (m0 - b0).cross(b1 - b0).normalized()
		if n_side.dot((b0 + b1) * 0.5) < 0.0:
			n_side = -n_side
		st.set_color(fcol)
		st.set_normal(n_side)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b1)
		st.set_uv(Vector2(1.0, 0.68)); st.add_vertex(m1)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(1.0, 0.68)); st.add_vertex(m1)
		st.set_uv(Vector2(0.0, 0.68)); st.add_vertex(m0)

		var n_tip := (tip - m0).cross(m1 - m0).normalized()
		if n_tip.y < 0.0:
			n_tip = -n_tip
		st.set_color(fcol)
		st.set_normal(n_tip)
		st.set_uv(Vector2(0.0, 0.68)); st.add_vertex(m0)
		st.set_uv(Vector2(1.0, 0.68)); st.add_vertex(m1)
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip)

	st.generate_tangents()
	return st.commit()

## Zócalo/collarín compacto de prismas hexagonales de basalto quebrado para incrustar cristales en paredes de B5
static func create_crystal_rock_socket_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 7 prismas hexagonales cortos e irregulares abrazando la raíz del cristal (100% coherente con el basalto columnar)
	var nubs := [
		{"pos": Vector3(0.0, -0.18, 0.0), "r": 0.46, "h": 0.38},
		{"pos": Vector3(0.34, -0.16, 0.12), "r": 0.28, "h": 0.46},
		{"pos": Vector3(-0.32, -0.16, 0.16), "r": 0.30, "h": 0.52},
		{"pos": Vector3(0.14, -0.16, -0.34), "r": 0.29, "h": 0.44},
		{"pos": Vector3(-0.18, -0.16, -0.30), "r": 0.26, "h": 0.40},
		{"pos": Vector3(0.26, -0.16, 0.32), "r": 0.25, "h": 0.36},
		{"pos": Vector3(-0.26, -0.16, 0.34), "r": 0.27, "h": 0.42},
	]
	for nb in nubs:
		var c_pos: Vector3 = nb["pos"]
		var rad: float = float(nb["r"])
		var h: float = float(nb["h"])
		var top_c := c_pos + Vector3(0.0, h, 0.0)
		for s in range(6):
			var a0 := float(s) / 6.0 * TAU + 0.26
			var a1 := float(s + 1) / 6.0 * TAU + 0.26
			var b0 := c_pos + Vector3(cos(a0) * rad, 0.0, sin(a0) * rad)
			var b1 := c_pos + Vector3(cos(a1) * rad, 0.0, sin(a1) * rad)
			var t0 := c_pos + Vector3(cos(a0) * rad * 0.86, h, sin(a0) * rad * 0.86)
			var t1 := c_pos + Vector3(cos(a1) * rad * 0.86, h, sin(a1) * rad * 0.86)
			st.set_color(Color(0.75, 0.79, 0.85, 1.0))
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(b0)
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b1)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(t1)
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(b0)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(t1)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(t0)
			st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(top_c)
			st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(t1)
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(t0)
	st.generate_normals()
	return st.commit()

## Montículo orgánico irregular de compost/vegetación podrida para poblar el suelo de B3 (06_b3 · UV y tangentes limpias -> cero manchas negras AAA-04)
static func create_compost_mound_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stacks := 8
	var slices := 16
	for i in range(stacks):
		var u0 := float(i) / float(stacks)
		var u1 := float(i + 1) / float(stacks)
		for j in range(slices):
			var a0 := float(j) / float(slices) * TAU
			var a1 := float(j + 1) / float(slices) * TAU
			var p00 := _mound_pt(u0, a0)
			var p10 := _mound_pt(u0, a1)
			var p11 := _mound_pt(u1, a1)
			var p01 := _mound_pt(u1, a0)
			var s0 := float(j) / float(slices)
			var s1 := float(j + 1) / float(slices)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(s0, u0)); st.add_vertex(p00)
			st.set_uv(Vector2(s1, u0)); st.add_vertex(p10)
			st.set_uv(Vector2(s1, u1)); st.add_vertex(p11)
			st.set_uv(Vector2(s0, u0)); st.add_vertex(p00)
			st.set_uv(Vector2(s1, u1)); st.add_vertex(p11)
			st.set_uv(Vector2(s0, u1)); st.add_vertex(p01)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _mound_pt(u: float, ang: float) -> Vector3:
	var r := (1.0 - u * u) * (0.95 + 0.22 * sin(ang * 3.0 + u * 4.0) + 0.12 * cos(ang * 5.0))
	var y := sin(u * PI * 0.5) * (0.34 + 0.08 * cos(ang * 2.0))
	return Vector3(cos(ang) * r, maxf(0.0, y), sin(ang) * r)

## Compatibilidad retroactiva para tests
static func create_stirge_nest_mesh() -> ArrayMesh:
	return create_wall_climbing_stirge_nest_mesh()

## Shader AAA PBR + SSS + Degradado de Emisión para hongos bioluminiscentes (BG3 Underdark + Octopath):
## - Cúpula superior oscura, húmeda y orgánica (nunca pastel ni "efecto neón" plano).
## - Emisión intensa concentrada en las láminas inferiores (gills) y ápice del tallo.
## - Translucidez simulada (SSS) a través del borde fino del sombrero + tallo fibroso iluminado por rebote.
static func make_glowing_mushroom_material(emissive_boost: float = 1.45, morel_pits: bool = false) -> ShaderMaterial:
	if morel_pits:
		return make_cerebral_ruby_morel_material(emissive_boost)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float emissive_strength = 1.45;

varying vec3 v_world_pos;
varying vec4 v_inst_col;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_inst_col = COLOR;
	float sway = sin(TIME * 1.10 + v_world_pos.x * 0.65 + v_world_pos.z * 0.50) * 0.016 * smoothstep(0.35, 1.0, UV.y);
	VERTEX.x += sway;
}

void fragment() {
	float stalk_mask = 1.0 - smoothstep(0.42, 0.50, UV.y);
	float gill_mask = smoothstep(0.44, 0.50, UV.y) * (1.0 - smoothstep(0.57, 0.64, UV.y));
	float thin_rim_sss = smoothstep(0.54, 0.61, UV.y) * (1.0 - smoothstep(0.64, 0.80, UV.y));
	float dark_crown = smoothstep(0.62, 0.94, UV.y);

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel_sss = pow(1.0 - ndotv, 2.5);

	// 1. Tallo fibroso orgánico con vetas verticales y rebote luminoso desde las láminas superiores
	float stalk_fibers = sin(UV.x * 52.0 + UV.y * 9.0) * 0.5 + 0.5;
	float stalk_grain = vnoise(vec2(UV.x * 18.0, UV.y * 14.0 + v_world_pos.x));
	vec3 stalk_base = mix(vec3(0.11, 0.10, 0.13), vec3(0.24, 0.22, 0.26), stalk_fibers * 0.6 + stalk_grain * 0.4);
	float neck_bounce = smoothstep(0.22, 0.45, UV.y) * stalk_mask;
	vec3 stalk_albedo = mix(stalk_base, v_inst_col.rgb * 0.46, neck_bounce * 0.72);

	// 2. Láminas inferiores (gills) estriadas y núcleo luminoso
	float gill_lamellae = 0.55 + 0.45 * sin(UV.x * 96.0);
	vec3 gill_albedo = v_inst_col.rgb * mix(0.45, 0.92, gill_lamellae);

	// 3. Parte superior del sombrero: cutícula oscura aterciopelada, orgánica y húmeda (elimina efecto neón/plástico · AAA-02 / AAA-06)
	float cap_mottle = vnoise(vec2(UV.x * 11.5 + v_world_pos.x * 0.85, UV.y * 13.0 + v_world_pos.z * 0.85));
	float cap_fine = vnoise(vec2(UV.x * 26.0 - v_world_pos.z, UV.y * 24.0 + v_world_pos.x));
	float radial_veins = pow(0.5 + 0.5 * sin(UV.x * 54.0 + cap_mottle * 2.2), 3.4);
	float bio_pores = smoothstep(0.79, 0.94, cap_fine * 0.65 + cap_mottle * 0.35) * (1.0 - dark_crown * 0.42);

	vec3 dark_cuticle = mix(vec3(0.022, 0.028, 0.042), v_inst_col.rgb * 0.12, 0.68);
	vec3 mid_cap = v_inst_col.rgb * mix(0.18, 0.36, cap_mottle * 0.7 + cap_fine * 0.3);
	vec3 cap_albedo = mix(mid_cap, dark_cuticle, smoothstep(0.58, 0.88, UV.y) * 0.90);
	cap_albedo += v_inst_col.rgb * radial_veins * 0.065 * (1.0 - dark_crown * 0.55);

	vec3 albedo = mix(cap_albedo, gill_albedo, gill_mask);
	albedo = mix(albedo, stalk_albedo, stalk_mask);

	// 4. Degradado de emisión + SSS simulado: máxima luz en láminas inferiores y borde fino translúcido, corona superior orgánica oscura
	float pulse = 0.92 + 0.08 * sin(TIME * 1.65 + v_world_pos.x * 0.85 - v_world_pos.z * 0.70);
	vec3 sss_tint = mix(v_inst_col.rgb, vec3(v_inst_col.r * 1.10, v_inst_col.g * 0.96, v_inst_col.b * 1.06), 0.35);
	vec3 emission = vec3(0.0);
	emission += v_inst_col.rgb * gill_mask * mix(0.78, 1.42, gill_lamellae);
	emission += sss_tint * thin_rim_sss * (0.42 + fresnel_sss * 0.52);
	emission += sss_tint * (1.0 - stalk_mask) * fresnel_sss * (1.0 - dark_crown * 0.86) * 0.24;
	emission += v_inst_col.rgb * bio_pores * 0.28;
	emission += v_inst_col.rgb * neck_bounce * 0.30;

	// Mapa de normales fibroso en el tallo y húmedo orgánico en el sombrero
	vec3 n_sample = texture(rock_nrm, vec2(UV.x * 4.0, UV.y * 3.0)).rgb * 2.0 - 1.0;
	float fiber_nx = cos(UV.x * 52.0 + UV.y * 9.0) * 0.35 * stalk_mask + cos(UV.x * 96.0) * 0.40 * gill_mask;
	vec3 n_final = normalize(vec3(n_sample.x * 0.35 + fiber_nx, n_sample.y * 0.35, 1.0)) * 0.5 + 0.5;

	ALBEDO = albedo;
	EMISSION = emission * emissive_strength * pulse;
	NORMAL_MAP = n_final;
	NORMAL_MAP_DEPTH = mix(0.75, 1.35, stalk_mask + gill_mask);
	ROUGHNESS = mix(0.32, 0.78, stalk_mask);
	SPECULAR = mix(0.58, 0.22, stalk_mask);
	BACKLIGHT = sss_tint * (0.45 * thin_rim_sss + 0.35 * gill_mask);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if nrm:
		sm.set_shader_parameter("rock_nrm", nrm)
	sm.set_shader_parameter("emissive_strength", emissive_boost)
	return sm

## Shader orgánico cerebral para la Colmenilla Rubí (pliegues tipo cerebro humano con brillo rubí cálido desde los surcos)
static func make_cerebral_ruby_morel_material(emissive_boost: float = 1.35) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float emissive_strength = 1.35;

varying vec3 v_local_pos;
varying vec3 v_world_pos;
varying vec4 v_vcol;

float cerebral_gyri(vec3 p) {
	float wx = p.x * 13.5 + 1.55 * sin(p.y * 11.0 + p.z * 10.5);
	float wy = p.y * 12.5 + 1.55 * sin(p.z * 11.5 - p.x * 10.8);
	float wz = p.z * 13.5 + 1.55 * cos(p.x * 11.2 + p.y * 10.2);
	float f1 = abs(sin(wx + cos(wy) * 1.4));
	float f2 = abs(cos(wz - sin(wy) * 1.4));
	return clamp(pow(1.0 - abs(f1 - f2), 1.45), 0.0, 1.0);
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_vcol = COLOR;
}

void fragment() {
	float is_cap = smoothstep(0.25, 0.55, v_vcol.g);
	float fine_gyri = cerebral_gyri(v_local_pos);
	float gyri = mix(v_vcol.r, fine_gyri, 0.58);
	float sulcus = 1.0 - gyri; // Surco profundo incandescente
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.3);
	float pulse = 0.88 + 0.12 * sin(TIME * 2.0);

	// Tallo carnoso acanalado con raíces miceliales oscuras en la base (AAA-07)
	float stem_flute = 0.5 + 0.5 * sin(UV.x * 52.0 + UV.y * 12.0);
	float root_ao = smoothstep(0.0, 0.16, UV.y);
	vec3 stem_col = mix(vec3(0.10, 0.035, 0.042), vec3(0.38, 0.14, 0.13), stem_flute * 0.65 + root_ao * 0.35);
	stem_col *= mix(0.55, 1.0, root_ao);

	// Pliegues cerebrales exteriores MUY contrastados (burdeos-granate oscuro orgánico húmedo) vs surcos profundos (rubí incandescente cálido)
	vec3 gyrus_skin = vec3(0.11, 0.012, 0.022);
	vec3 gyrus_rim = vec3(0.30, 0.035, 0.055);
	vec3 sulcus_core = vec3(1.00, 0.16, 0.10);
	float ridge_t = smoothstep(0.26, 0.68, gyri);
	vec3 cap_col = mix(sulcus_core * 0.48, mix(gyrus_skin, gyrus_rim, fres * 0.55), ridge_t);

	// Relieve normal profundo de las circunvoluciones cerebrales
	float eps = 0.012;
	float gx = cerebral_gyri(v_local_pos + vec3(eps, 0.0, 0.0)) - fine_gyri;
	float gy = cerebral_gyri(v_local_pos + vec3(0.0, eps, 0.0)) - fine_gyri;
	vec3 brain_n = normalize(vec3(-gx * 11.5 * is_cap, -gy * 11.5 * is_cap, 1.0)) * 0.5 + 0.5;

	// Emisión concentrada estrictamente en los surcos profundos (sulci) para que las circunvoluciones cerebrales se lean al instante!
	float inner_glow = pow(clamp(sulcus, 0.0, 1.0), 1.65) * is_cap;
	float sss_fold = fres * (1.0 - ridge_t * 0.78) * is_cap * 0.36;
	vec3 ruby_emit = mix(vec3(0.95, 0.06, 0.10), vec3(1.0, 0.28, 0.12), inner_glow)
		* (inner_glow * 1.65 + sss_fold + (1.0 - is_cap) * smoothstep(0.14, 0.30, UV.y) * 0.28);

	ALBEDO = mix(stem_col, cap_col, is_cap);
	EMISSION = ruby_emit * emissive_strength * pulse;
	NORMAL_MAP = brain_n;
	NORMAL_MAP_DEPTH = 1.75;
	ROUGHNESS = mix(0.72, mix(0.36, 0.14, ridge_t), is_cap);
	SPECULAR = mix(0.25, 0.85, is_cap);
	BACKLIGHT = vec3(0.85, 0.10, 0.12) * is_cap * 0.42;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("emissive_strength", emissive_boost)
	return sm

## Shader para hongos marchitos con manchas negras necróticas integrados entre los sanos (05_b2 y 06_b3)
static func make_withered_mushroom_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_wp;
varying vec4 v_col;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
	// Decaimiento asimétrico del sombrero marchito
	float droop = smoothstep(0.50, 0.94, UV.y) * (0.11 + 0.05 * sin(UV.x * 18.84 + v_wp.x));
	VERTEX.y -= droop;
}

void fragment() {
	float cap = smoothstep(0.45, 0.60, UV.y);
	float gill = smoothstep(0.44, 0.52, UV.y) * (1.0 - smoothstep(0.56, 0.64, UV.y));
	float n1 = vnoise(vec2(UV.x * 10.0 + v_wp.x * 1.3, UV.y * 9.0 + v_wp.z * 1.3));
	float n2 = vnoise(vec2(UV.x * 24.0 - v_wp.z, UV.y * 21.0 + v_wp.x));
	float black_lesion = smoothstep(0.46, 0.68, n1 * 0.68 + n2 * 0.32) * cap;
	float lesion_halo = smoothstep(0.36, 0.50, n1 * 0.68 + n2 * 0.32) * (1.0 - black_lesion) * cap;

	vec3 stalk_sick = vec3(0.14, 0.13, 0.11) * (0.75 + 0.25 * sin(UV.x * 42.0));
	vec3 cap_faded = v_col.rgb * vec3(0.32, 0.30, 0.23);
	vec3 bruise_olive = vec3(0.13, 0.15, 0.08);
	vec3 necrotic_black = vec3(0.018, 0.016, 0.020);

	vec3 col = mix(stalk_sick, cap_faded, cap);
	col = mix(col, bruise_olive, lesion_halo * 0.75);
	col = mix(col, necrotic_black, black_lesion * 0.94);

	// Rescoldo mortecino en las láminas aún no necrosadas (integra los marchitos de forma orgánica con los sanos)
	vec3 dying_glow = vec3(0.05, 0.11, 0.09) * gill * (1.0 - black_lesion);

	ALBEDO = col;
	EMISSION = dying_glow;
	NORMAL_MAP = texture(rock_nrm, vec2(UV.x * 3.0, UV.y * 3.0)).rgb;
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = mix(0.86, 0.36, black_lesion);
	SPECULAR = mix(0.18, 0.45, black_lesion);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if nrm:
		sm.set_shader_parameter("rock_nrm", nrm)
	return sm

## Shader cristalino mineral con facetas especulares nítidas y degradado interno núcleo->arista (sin quemar a amarillo plano)
static func make_crystal_material(emissive_strength: float = 1.35, flicker_speed: float = 0.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float emissive_strength = 1.35;
uniform float flicker_speed = 0.0;
uniform float external_energy_scale = 1.0;

varying vec3 v_wp;
varying vec4 v_col;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
}

void fragment() {
	// Normales de cara geométrica plana para facetas minerales especulares nítidas (nunca polígonos planos sin relieve!)
	vec3 dx = dFdx(v_wp);
	vec3 dy = dFdy(v_wp);
	vec3 face_n_world = normalize(cross(dx, dy));
	vec3 face_n_view = normalize((VIEW_MATRIX * vec4(face_n_world, 0.0)).xyz);
	if (dot(face_n_view, NORMAL) < 0.0) {
		face_n_view = -face_n_view;
	}
	NORMAL = normalize(mix(NORMAL, face_n_view, 0.86));

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, 2.6);
	float edge_ridge = smoothstep(0.0, 0.14, UV.x) * smoothstep(0.0, 0.14, 1.0 - UV.x);
	float core_depth = (1.0 - smoothstep(0.0, 0.88, UV.y)) * 0.65 + ndotv * 0.35;
	float facet_var = 0.72 + 0.48 * fract(v_col.a * 7.3 + dot(floor(face_n_world * 4.0), vec3(0.31, 0.57, 0.73)));

	float flick = 1.0;
	if (flicker_speed > 0.01) {
		float t = TIME * flicker_speed;
		flick = 0.74 + 0.20 * sin(t * 2.7) + 0.13 * sin(t * 6.3 + 1.1) + 0.09 * cos(t * 11.1);
	}

	// Degradado mineral profundo (amatista/ámbar translúcido): corteza exterior oscura y corazón interno incandescente con aristas especulares (AAA-01 / AAA-07)
	vec3 deep_shell = pow(max(v_col.rgb, vec3(0.001)), vec3(2.05)) * 0.17 * facet_var;
	vec3 inner_heart = v_col.rgb * mix(0.45, 1.08, pow(core_depth, 1.35)) * facet_var;
	vec3 facet_highlight = mix(v_col.rgb, vec3(1.0, 0.90, 0.80), 0.38) * (1.0 - edge_ridge) * 0.62;
	float base_root_ao = smoothstep(0.0, 0.24, UV.y);

	ALBEDO = (mix(deep_shell, inner_heart * 0.36, 0.38) + facet_highlight * 0.26) * mix(0.45, 1.0, base_root_ao);
	EMISSION = (inner_heart * (0.52 * pow(core_depth, 1.25) + 0.14) + deep_shell * fres * 0.95 + facet_highlight * 0.42)
		* mix(0.35, 1.0, base_root_ao) * emissive_strength * flick * external_energy_scale;
	NORMAL_MAP = texture(rock_nrm, v_wp.xy * 0.85 + v_wp.zy * 0.65).rgb;
	NORMAL_MAP_DEPTH = 0.36;
	ROUGHNESS = 0.065;
	SPECULAR = 0.96;
	METALLIC = 0.18;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if nrm:
		sm.set_shader_parameter("rock_nrm", nrm)
	sm.set_shader_parameter("emissive_strength", emissive_strength)
	sm.set_shader_parameter("flicker_speed", flicker_speed)
	return sm

## Shader bulboso, gelatinoso, translúcido y húmedo para el Nido de Estirges en B3 (CERO brillo de lava naranja!)
static func make_stirge_nest_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D organic_nrm : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	float breathe = sin(TIME * 1.85 + VERTEX.y * 2.6 + VERTEX.x * 3.1) * 0.022;
	VERTEX += NORMAL * breathe;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, 2.2);

	float membrane_noise = vnoise(v_wp.xy * 2.4 + vec2(v_wp.z * 1.7, -TIME * 0.08));
	float veins = abs(sin(v_wp.x * 9.5 + sin(v_wp.y * 7.2) * 1.4) * cos(v_wp.z * 8.8 - cos(v_wp.y * 6.5) * 1.4));
	float dark_clot = smoothstep(0.55, 0.88, membrane_noise) * (0.4 + 0.6 * ndotv);
	float green_bile = smoothstep(0.35, 0.78, vnoise(v_wp.xz * 1.8 - vec2(v_wp.y * 1.1)));

	// Tonos ámbar sucio, carnoso rosado-ocre y verdoso orgánico translúcido con alto brillo especular húmedo (sin lava!)
	vec3 dirty_amber = vec3(0.32, 0.22, 0.10);
	vec3 fleshy_tissue = vec3(0.36, 0.21, 0.17);
	vec3 sickly_green = vec3(0.15, 0.22, 0.11);
	vec3 inner_clot = vec3(0.08, 0.045, 0.04);

	vec3 col = mix(fleshy_tissue, dirty_amber, membrane_noise);
	col = mix(col, sickly_green, green_bile * 0.48);
	col = mix(col, inner_clot, dark_clot * 0.62 + (1.0 - smoothstep(0.10, 0.42, veins)) * 0.42);
	col = mix(col, vec3(0.40, 0.32, 0.19), fres * 0.38);

	vec3 n1 = texture(organic_nrm, v_wp.xy * 1.15 + vec2(0.0, TIME * 0.02)).rgb * 2.0 - 1.0;
	vec3 n2 = texture(organic_nrm, v_wp.zy * 2.35).rgb * 2.0 - 1.0;
	vec3 wet_n = normalize(mix(n1, n2, 0.48)) * 0.5 + 0.5;

	ALBEDO = col;
	EMISSION = mix(vec3(0.035, 0.045, 0.02), vec3(0.075, 0.06, 0.025), fres) * (0.35 + fres * 0.65);
	NORMAL_MAP = wet_n;
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = 0.065;
	SPECULAR = 0.96;
	METALLIC = 0.02;
	BACKLIGHT = vec3(0.38, 0.30, 0.15) * 0.65;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if nrm:
		sm.set_shader_parameter("organic_nrm", nrm)
	return sm

## Shader orgánico FBM para manchas y rastros de hollín carbonizado en paredes y suelo de B6 (09_b6)
static func make_soot_trail_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	return 0.55 * vnoise(p) + 0.30 * vnoise(p * 2.3 + vec2(1.9, -3.1)) + 0.15 * vnoise(p * 4.8);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Silueta alargada con estrías de humo/hollín arrastradas por el viento hacia la grieta
	float streak_n = fbm(vec2(p.x * 2.6 + v_wp.x * 0.35, p.y * 4.8 + v_wp.z * 0.35 + v_wp.y * 0.35));
	float r = length(p * vec2(0.88, 1.18)) - (streak_n - 0.5) * 0.58;
	float core_soot = 1.0 - smoothstep(0.10, 0.72, r);
	float ash_fringe = (1.0 - smoothstep(0.42, 0.96, r)) * (1.0 - core_soot);

	// Carbón mate ultra-oscuro con halo ceniciento quemado (visible incluso sobre basalto húmedo iluminado!)
	vec3 char_black = vec3(0.012, 0.010, 0.013);
	vec3 scorched_ash = vec3(0.10, 0.085, 0.075);
	ALBEDO = mix(scorched_ash, char_black, smoothstep(0.15, 0.75, core_soot));
	ROUGHNESS = 0.97;
	SPECULAR = 0.03;
	ALPHA = clamp((core_soot * 0.92 + ash_fringe * 0.55) * smoothstep(0.18, 0.75, streak_n + 0.25), 0.0, 0.93);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm

## Material FBM turbulento para volutas de humo sulfúrico y neblina orgánica (sustituye círculos planos en B6 y B4!)
static func make_organic_smoke_particle_material(col_core: Color, col_edge: Color, alpha_scale: float = 0.34) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_col : source_color = vec4(0.52, 0.43, 0.22, 1.0);
uniform vec4 edge_col : source_color = vec4(0.20, 0.17, 0.12, 1.0);
uniform float alpha_scale = 0.34;

varying float v_seed;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.06 + vec2(3.1, -1.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x * 13.7 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53;
	mat4 m = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * m * mat4(
		vec4(sx, 0.0, 0.0, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = mod(TIME * 0.22, 62.8318);
	vec2 warp = vec2(
		fbm(p * 1.65 + vec2(v_seed, t)),
		fbm(p * 1.65 + vec2(-t * 0.8, v_seed * 1.3))
	);
	float cloud = fbm(p * 2.15 + warp * 1.45 - vec2(t * 0.5, -t * 0.35));
	// Erosión turbulenta de bordes: destruye por completo cualquier forma circular
	float radial_env = 1.0 - smoothstep(0.15, 0.98, length(p * vec2(0.86, 1.12)) + (0.5 - cloud) * 0.68);
	float wisp = radial_env * smoothstep(0.26, 0.78, cloud);

	vec3 col = mix(edge_col.rgb, core_col.rgb, smoothstep(0.30, 0.82, cloud)) * COLOR.rgb;
	ALBEDO = col;
	ALPHA = clamp(wisp * COLOR.a * alpha_scale, 0.0, 0.75);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("core_col", col_core)
	sm.set_shader_parameter("edge_col", col_edge)
	sm.set_shader_parameter("alpha_scale", alpha_scale)
	return sm

## Manto horizontal en capas de niebla sulfúrica/húmeda animada (efecto niebla volumétrica real a coste mínimo en MX350)
static func make_layered_mist_sheet_material(col_a: Color, col_b: Color, opacity_val: float = 0.26, speed_val: float = 0.28) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 mist_col_a : source_color = vec4(0.46, 0.36, 0.18, 1.0);
uniform vec4 mist_col_b : source_color = vec4(0.20, 0.16, 0.10, 1.0);
uniform float mist_opacity = 0.26;
uniform float flow_speed = 0.28;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.05 + vec2(2.7, -3.4);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = mod(TIME * flow_speed, 62.8318);
	float w1 = fbm(v_wp.xz * 0.18 + vec2(-t * 0.45, t * 0.22));
	float w2 = fbm(v_wp.xz * 0.34 + vec2(w1 * 1.8 + t * 0.28, -w1 * 1.5));
	float edge_fade = 1.0 - smoothstep(0.28, 0.98, length(p) + (0.5 - w2) * 0.38);
	float billow = smoothstep(0.28, 0.80, w2 * 0.65 + w1 * 0.35);

	ALBEDO = mix(mist_col_b.rgb, mist_col_a.rgb, smoothstep(0.35, 0.82, w2));
	ALPHA = clamp(edge_fade * billow * mist_opacity, 0.0, 0.68);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("mist_col_a", col_a)
	sm.set_shader_parameter("mist_col_b", col_b)
	sm.set_shader_parameter("mist_opacity", opacity_val)
	sm.set_shader_parameter("flow_speed", speed_val)
	return sm

## Material ligero de partícula suave (esporas puntuales bioluminiscentes y micro-rocío)
static func make_soft_particle_material(col_core: Color, col_edge: Color, additive: bool = true, alpha_scale: float = 0.78) -> ShaderMaterial:
	var sh := Shader.new()
	var blend_str := "blend_add" if additive else "blend_mix"
	sh.code = """
shader_type spatial;
render_mode %s, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_col : source_color = vec4(1.0);
uniform vec4 edge_col : source_color = vec4(0.5);
uniform float alpha_scale = 0.78;

void vertex() {
	mat4 m = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * m * mat4(
		vec4(sx, 0.0, 0.0, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float soft = pow(max(0.0, 1.0 - smoothstep(0.0, 1.0, r)), 2.2);
	vec3 col = mix(edge_col.rgb, core_col.rgb, soft) * COLOR.rgb;
	ALBEDO = col;
	ALPHA = clamp(soft * COLOR.a * alpha_scale, 0.0, 0.95);
}
""" % blend_str
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("core_col", col_core)
	sm.set_shader_parameter("edge_col", col_edge)
	sm.set_shader_parameter("alpha_scale", alpha_scale)
	return sm

## Shader orgánico de fisuras volcánicas incandescentes en el suelo de B6 (sustituye los parches hexagonales naranjas planos · AAA-01)
static func make_magma_fissure_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	return 0.55 * vnoise(p) + 0.30 * vnoise(p * 2.15 + vec2(2.3, -1.7)) + 0.15 * vnoise(p * 4.4);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = mod(TIME * 1.4, 62.8318);
	float warp = fbm(p * 2.6 + v_wp.xz * 0.45);
	float dist_env = length(p * vec2(0.95, 1.15)) + (warp - 0.5) * 0.42;
	float crust_mask = 1.0 - smoothstep(0.32, 0.94, dist_env);

	// Grieta principal ramificada con bordes irregulares de basalto enfriado
	float main_vein = abs(p.y * 1.35 + (warp - 0.5) * 0.72);
	float branch_vein = abs((p.x * 0.65 - p.y * 0.95) + (fbm(p * 4.2 - v_wp.xz * 0.35) - 0.5) * 0.65);
	float fissure_d = min(main_vein, branch_vein * 1.35);
	float ember_core = (1.0 - smoothstep(0.02, 0.14, fissure_d)) * (1.0 - smoothstep(0.28, 0.76, length(p)));
	float ember_halo = (1.0 - smoothstep(0.08, 0.28, fissure_d)) * (1.0 - smoothstep(0.32, 0.84, length(p)));

	float pulse = 0.80 + 0.20 * sin(t * 2.4 + v_wp.x * 1.3 + warp * 4.0);
	vec3 char_crust = vec3(0.045, 0.035, 0.038);
	vec3 hot_crimson = vec3(0.75, 0.12, 0.02);
	vec3 molten_amber = vec3(1.00, 0.44, 0.07);

	ALBEDO = mix(char_crust, hot_crimson * 0.55, ember_halo);
	EMISSION = (hot_crimson * ember_halo * 0.85 + molten_amber * pow(ember_core, 1.35) * 2.4) * pulse;
	ROUGHNESS = mix(0.92, 0.28, ember_core);
	SPECULAR = mix(0.12, 0.55, ember_core);
	ALPHA = clamp(max(crust_mask * 0.88, ember_halo * 0.96), 0.0, 0.96);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm
