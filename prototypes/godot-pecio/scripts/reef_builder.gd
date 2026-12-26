class_name ReefBuilder
extends Node3D

const PbrMaterialKit = preload("res://scripts/pbr_material_kit.gd")
const RowboatController = preload("res://scripts/rowboat_controller.gd")
const InteractiveProp = preload("res://scripts/interactive_prop.gd")
const ShipGeometry = preload("res://scripts/ship_geometry.gd")
const AquaticPerimeter = preload("res://scripts/pecio_aquatic_perimeter.gd")
const WreckStructure = preload("res://scripts/wreck_structure.gd")

# Generador de Arrecifes de Basalto y Bote de Remos (Fase 2)
# Conforme a engine/client/wreck-ocean.ts y wreck-exterior.ts

var mat_basalt: Material
var mat_seabed: StandardMaterial3D
var mat_kelp: StandardMaterial3D
var mat_boat: StandardMaterial3D

var _prebuilt: bool = false
var _perimeter_anim: Dictionary = {}
var _marine_time: float = 0.0

func _ready() -> void:
	prebuild()

func _process(delta: float) -> void:
	if _perimeter_anim.is_empty():
		return
	_marine_time += delta
	AquaticPerimeter.animate_marine_life(_perimeter_anim, _marine_time, WreckStructure.SEA_HEIGHT)

func sample_sea_current_push(world_pos: Vector3) -> Vector3:
	return AquaticPerimeter.sample_sea_current_push(world_pos)

func prebuild() -> void:
	if _prebuilt:
		return
	_prebuilt = true
	setup_materials()
	build_seabed_terrain()
	build_stern_reef()
	build_bow_reef()
	build_rowboat()
	_perimeter_anim = AquaticPerimeter.build_perimeter_and_marine_life(self)

func setup_materials() -> void:
	mat_basalt = PbrMaterialKit.create_coastal_basalt_shader_material() # Basalto volcánico triplanar con banda mareal y percebes
	mat_seabed = PbrMaterialKit.create_basalt_rock_pbr("#323f42", 0.16) # Fondo marino somero bajo arrecifes y quilla

	mat_kelp = PbrMaterialKit.create_algae_pbr("#2d4730")

	mat_boat = PbrMaterialKit.create_wood_planks_pbr("#826646", 0.30)

func build_seabed_terrain() -> void:
	# Relieve submarino continuo de arena basáltica y bajos arrecifales bajo el naufragio
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat_seabed)

	var x_min := -96.0
	var x_max := 96.0
	var z_min := -72.0
	var z_max := 72.0
	var step := 6.0

	var cols := int((x_max - x_min) / step)
	var rows := int((z_max - z_min) / step)
	for ix in range(cols):
		var x0 := x_min + ix * step
		var x1 := x0 + step
		for iz in range(rows):
			var z0 := z_min + iz * step
			var z1 := z0 + step

			var p00 := Vector3(x0, _seabed_height(x0, z0), z0)
			var p10 := Vector3(x1, _seabed_height(x1, z0), z0)
			var p11 := Vector3(x1, _seabed_height(x1, z1), z1)
			var p01 := Vector3(x0, _seabed_height(x0, z1), z1)

			st.set_uv(Vector2(x0 / 12.0, z0 / 12.0)); st.add_vertex(p00)
			st.set_uv(Vector2(x1 / 12.0, z0 / 12.0)); st.add_vertex(p10)
			st.set_uv(Vector2(x1 / 12.0, z1 / 12.0)); st.add_vertex(p11)
			st.set_uv(Vector2(x0 / 12.0, z0 / 12.0)); st.add_vertex(p00)
			st.set_uv(Vector2(x1 / 12.0, z1 / 12.0)); st.add_vertex(p11)
			st.set_uv(Vector2(x0 / 12.0, z1 / 12.0)); st.add_vertex(p01)

	st.generate_normals()
	st.generate_tangents()
	var seabed_inst := MeshInstance3D.new()
	seabed_inst.name = "SeabedTerrain"
	seabed_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seabed_inst.mesh = st.commit()
	seabed_inst.create_trimesh_collision()
	add_child(seabed_inst)

func _seabed_height(x: float, z: float) -> float:
	var h := -7.8 + sin(x * 0.14) * cos(z * 0.18) * 0.55 + sin((x + z) * 0.08) * 0.35
	# Bajío somero bajo SternReef (-30, 14) y BowReef (28, -11)
	var d_stern := Vector2(x + 29.0, z - 14.5).length()
	var d_bow := Vector2(x - 28.0, z + 11.5).length()
	h += exp(-(d_stern * d_stern) / 95.0) * 3.6
	h += exp(-(d_bow * d_bow) / 72.0) * 3.3
	# Foso bajo quilla para no enterrar el suelo de Bodega C9 (-6.4m)
	if absf(x) < 27.0 and absf(z) < 7.5:
		h = minf(h, -8.35)
	return h

func build_stern_reef() -> void:
	# AAA Espigón de farallones volcánicos esculpidos orgánicos en popa suroeste (1 malla batcheada = 1 draw call!)
	var reef_node = Node3D.new()
	reef_node.name = "SternReef"
	add_child(reef_node)

	var stacks := [
		{"pos": Vector3(-28.0, -3.5, 14.0), "scale": Vector3(6.4, 5.2, 6.0), "rot": 0.42, "seed": 11.3},
		{"pos": Vector3(-32.6, -3.3, 13.5), "scale": Vector3(7.0, 5.9, 6.2), "rot": -0.58, "seed": 23.7},
		{"pos": Vector3(-23.0, -3.6, 16.0), "scale": Vector3(5.6, 3.7, 5.2), "rot": 0.84, "seed": 37.1},
		{"pos": Vector3(-35.2, -3.3, 10.6), "scale": Vector3(6.0, 4.7, 5.6), "rot": 0.22, "seed": 49.5},
		{"pos": Vector3(-19.2, -3.7, 16.2), "scale": Vector3(5.2, 3.1, 4.8), "rot": -0.34, "seed": 61.9},
		{"pos": Vector3(-14.2, -3.9, 15.2), "scale": Vector3(4.6, 2.3, 4.2), "rot": 0.64, "seed": 67.4},
		{"pos": Vector3(-29.5, -3.2, 18.4), "scale": Vector3(5.8, 4.8, 5.4), "rot": 0.55, "seed": 73.3},
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(stacks.size()):
		var s: Dictionary = stacks[ri]
		var sp: Vector3 = s["pos"]
		var sc: Vector3 = s["scale"]
		var rot_y: float = float(s["rot"])
		var sd: float = float(s["seed"])
		_append_volcanic_crag_cluster(st, sp, sc, rot_y, sd)
		PbrMaterialKit.add_cyl_collider(reef_node, "Col_SternRock", sc.x * 0.40, sc.y * 0.85, sp + Vector3(0, 0.8, 0))

	st.generate_normals()
	st.generate_tangents()
	var stern_mi := MeshInstance3D.new()
	stern_mi.name = "SternReefCrags"
	stern_mi.mesh = st.commit()
	stern_mi.material_override = mat_basalt
	stern_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	reef_node.add_child(stern_mi)

	PbrMaterialKit.add_occluder_box(reef_node, "Occ_SternReef", Vector3(8.5, 2.8, 5.5), Vector3(-29.5, -2.5, 14.5))

func build_bow_reef() -> void:
	# AAA Arrecife volcánico orgánico en proa (babor + bajo de estribor apoyando las 3 costillas de proa, 1 draw call!)
	var reef_node = Node3D.new()
	reef_node.name = "BowReef"
	add_child(reef_node)

	var stacks := [
		{"pos": Vector3(25.0, -3.4, -13.8), "scale": Vector3(5.8, 4.6, 5.6), "rot": 0.32, "seed": 85.7},
		{"pos": Vector3(28.8, -3.2, -10.5), "scale": Vector3(6.2, 5.2, 5.8), "rot": -0.48, "seed": 97.1},
		{"pos": Vector3(21.0, -3.6, -15.5), "scale": Vector3(5.2, 3.5, 4.8), "rot": 0.74, "seed": 109.5},
		{"pos": Vector3(33.2, -3.5, -6.2),  "scale": Vector3(5.6, 4.1, 5.2), "rot": -0.22, "seed": 121.9},
		# Bajo volcánico de estribor-proa donde nacen físicamente las 3 costillas de proa (lejos del bote)
		{"pos": Vector3(19.5, -3.9, 13.8),  "scale": Vector3(4.8, 2.3, 4.2), "rot": 0.45, "seed": 139.2},
		{"pos": Vector3(24.2, -3.9, 12.2),  "scale": Vector3(4.6, 2.5, 4.0), "rot": -0.62, "seed": 151.8},
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in range(stacks.size()):
		var s: Dictionary = stacks[bi]
		var sp: Vector3 = s["pos"]
		var sc: Vector3 = s["scale"]
		var rot_y: float = float(s["rot"])
		var sd: float = float(s["seed"])
		_append_volcanic_crag_cluster(st, sp, sc, rot_y, sd)
		PbrMaterialKit.add_cyl_collider(reef_node, "Col_BowRock", sc.x * 0.40, sc.y * 0.85, sp + Vector3(0, 0.8, 0))

	st.generate_normals()
	st.generate_tangents()
	var bow_mi := MeshInstance3D.new()
	bow_mi.name = "BowReefCrags"
	bow_mi.mesh = st.commit()
	bow_mi.material_override = mat_basalt
	bow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	reef_node.add_child(bow_mi)

	PbrMaterialKit.add_occluder_box(reef_node, "Occ_BowReef", Vector3(6.2, 2.6, 5.2), Vector3(27.5, -2.5, -11.5))

func _append_volcanic_crag_cluster(st: SurfaceTool, pos: Vector3, sz: Vector3, yaw: float, seed_v: float) -> void:
	# Cresta volcánica escarpada principal + 3 contrafuertes inclinados y faldón de roca sumergida (0 cilindros planos!)
	var main_xf := Transform3D(Basis.from_euler(Vector3(sin(seed_v) * 0.14, yaw, cos(seed_v * 1.3) * 0.16)), pos + Vector3(0.0, sz.y * 0.30, 0.0))
	_append_organic_crag_geometry(st, main_xf, sz, seed_v)

	for ci in range(3):
		var a := yaw + float(ci) * (TAU / 3.0) + sin(seed_v + float(ci)) * 0.48
		var sub_sc := Vector3(
			sz.x * lerpf(0.76, 0.48, float(ci) / 2.2),
			sz.y * lerpf(0.62, 0.34, float(ci) / 2.2),
			sz.z * lerpf(0.72, 0.46, float(ci) / 2.2)
		)
		var rad := sz.x * (0.28 + float(ci) * 0.08)
		var sub_pos := pos + Vector3(cos(a) * rad, sub_sc.y * 0.18 - float(ci) * 0.22, sin(a) * rad)
		var sub_xf := Transform3D(Basis.from_euler(Vector3(sin(a) * 0.22, a + 0.72, cos(a) * 0.22)), sub_pos)
		_append_organic_crag_geometry(st, sub_xf, sub_sc, seed_v + float(ci + 1) * 19.3)

func _apply_basalt_material(node: Node) -> void:
	if node is MeshInstance3D:
		node.material_override = mat_basalt
		node.create_trimesh_collision()
	for child in node.get_children():
		_apply_basalt_material(child)

func create_faceted_rock(size: Vector3, custom_seed: float = -1.0) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seed_s := custom_seed if custom_seed >= 0.0 else (size.x * 13.7 + size.z * 7.3)
	_append_organic_crag_geometry(st, Transform3D.IDENTITY, size, seed_s)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

func _append_organic_crag_geometry(st: SurfaceTool, xf: Transform3D, size: Vector3, seed_s: float) -> void:
	# Farallón volcánico orgánico multi-cresta con aristas diagonales rotas, faldón sumergido ancho y cero tapas hexagonales planas
	var hx := size.x * 0.56
	var hy := size.y * 0.58
	var hz := size.z * 0.56

	var add_crag_ridge := func(ox: float, oz: float, rx: float, h_bot: float, h_top: float, rz: float, sides: int, yaw: float, ridge_dx: float, ridge_dz: float, pseed: float) -> void:
		var rings: Array = []
		var levels := [
			[h_bot, 1.48, 0.0],
			[lerpf(h_bot, h_top, 0.28), 1.24, 0.28],
			[lerpf(h_bot, h_top, 0.56), 0.96, 0.56],
			[lerpf(h_bot, h_top, 0.80), 0.64, 0.80],
			[h_top, 0.28, 1.0],
		]
		var lean_x := sin(pseed * 1.17) * rx * 0.34
		var lean_z := cos(pseed * 0.89) * rz * 0.30
		var slab_c := xf * Vector3(ox + lean_x * 0.4, (h_bot + h_top) * 0.45, oz + lean_z * 0.4)
		for li in range(levels.size()):
			var ly: float = levels[li][0]
			var rm: float = levels[li][1]
			var ht: float = levels[li][2]
			var ring: Array[Vector3] = []
			for k in range(sides):
				var a := yaw + TAU * float(k) / float(sides) + sin(ht * 3.1 + pseed) * 0.14
				var lobe := 1.0 + sin(a * 2.0 + pseed + ht * 1.6) * 0.24 + cos(a * 3.0 - pseed * 1.4 + ht * 2.4) * 0.17 + sin(a * 5.0 + pseed * 0.7) * 0.08
				# Aplastamiento en cresta superior para formar cuchilla volcánica escarpada en vez de tambor redondo
				var crest_squeeze := mix_val(1.0, 0.42, ht * ht * absf(sin(a - yaw)))
				var px := ox + cos(a) * rx * rm * lobe * crest_squeeze + lean_x * pow(ht, 1.2)
				var pz := oz + sin(a) * rz * rm * lobe + lean_z * pow(ht, 1.2)
				var slant := (cos(a) * ridge_dx + sin(a) * ridge_dz) * (ht * ht) + sin(a * 3.0 + pseed) * (h_top - h_bot) * 0.06 * ht
				ring.append(xf * Vector3(px, ly + slant, pz))
			rings.append(ring)

		var top_r: Array[Vector3] = rings[rings.size() - 1]
		var bot_r: Array[Vector3] = rings[0]
		var top_c := Vector3.ZERO
		var bot_c := Vector3.ZERO
		for k in range(sides):
			top_c += top_r[k]
			bot_c += bot_r[k]
		top_c = top_c / float(sides) + xf.basis * Vector3(ridge_dx * 0.22, (h_top - h_bot) * 0.14, ridge_dz * 0.18)
		bot_c = bot_c / float(sides) - xf.basis * Vector3(0.0, 0.18, 0.0)

		var emit_tri := func(p0: Vector3, p1: Vector3, p2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2) -> void:
			var tc := (p0 + p1 + p2) / 3.0
			var n := (p2 - p0).cross(p1 - p0)
			if n.dot(tc - slab_c) < 0.0:
				var tp := p1; p1 = p2; p2 = tp
				var tu := uv1; uv1 = uv2; uv2 = tu
			st.set_uv(uv0); st.add_vertex(p0)
			st.set_uv(uv1); st.add_vertex(p1)
			st.set_uv(uv2); st.add_vertex(p2)

		for li in range(rings.size() - 1):
			var r0: Array[Vector3] = rings[li]
			var r1: Array[Vector3] = rings[li + 1]
			var v0 := float(li) / float(rings.size() - 1)
			var v1 := float(li + 1) / float(rings.size() - 1)
			for k in range(sides):
				var kn := (k + 1) % sides
				var u0 := float(k) / float(sides)
				var u1 := float(k + 1) / float(sides)
				emit_tri.call(r0[k], r0[kn], r1[kn], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
				emit_tri.call(r0[k], r1[kn], r1[k], Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))

		for k in range(sides):
			var kn := (k + 1) % sides
			emit_tri.call(top_c, top_r[kn], top_r[k], Vector2(0.5, 0.5), Vector2(0.0, 1.0), Vector2(1.0, 1.0))
			emit_tri.call(bot_c, bot_r[k], bot_r[kn], Vector2(0.5, 0.5), Vector2(0.0, 0.0), Vector2(1.0, 0.0))

	# 1. Espolón volcánico principal asimétrico con arista inclinada
	add_crag_ridge.call(0.0, 0.0, hx * 0.70, -hy * 1.38, hy * 0.98, hz * 0.66, 8, seed_s * 0.5, hy * 0.36 * sin(seed_s), hy * 0.28 * cos(seed_s), seed_s + 1.7)
	# 2. Hombro lateral izquierdo fracturado en talud
	add_crag_ridge.call(-hx * 0.52, hz * 0.18, hx * 0.56, -hy * 1.38, hy * 0.44, hz * 0.54, 7, seed_s + 1.05, -hy * 0.30, hy * 0.20, seed_s + 11.3)
	# 3. Cresta secundaria derecha más afilada
	add_crag_ridge.call(hx * 0.48, -hz * 0.16, hx * 0.52, -hy * 1.38, hy * 0.62, hz * 0.48, 7, seed_s - 1.15, hy * 0.32, -hy * 0.22, seed_s + 23.1)
	# 4. Laja baja rompiendo la línea de agua (rompiente orgánica)
	add_crag_ridge.call(hx * 0.16 * sin(seed_s), hz * 0.52, hx * 0.64, -hy * 1.38, hy * 0.08, hz * 0.48, 7, seed_s + 2.2, hy * 0.16, hy * 0.14, seed_s + 37.9)

static func mix_val(a: float, b: float, t: float) -> float:
	return lerpf(a, b, clampf(t, 0.0, 1.0))

func build_rowboat() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var table := tree.root.get_node_or_null("StormwreckTable") if tree else null
	if table and table.has_method("get_rowboat_location") and not bool(table.get("bypass_travel_2d")) and table.call("get_rowboat_location") != "pecio_south":
		return
	var boat_node := RowboatController.new()
	boat_node.name = "Rowboat"
	boat_node.position = Vector3(2.5, -2.96, 15.6)
	boat_node.rotation.y = 0.05
	boat_node.base_y = boat_node.position.y

	var hull_visual := Node3D.new()
	hull_visual.name = "RetiroRowboatHull"
	boat_node.add_child(hull_visual)
	var mat_bench := PbrMaterialKit.create_wood_planks_pbr("#a07c54", 0.22)
	var mat_oar := PbrMaterialKit.create_wood_planks_pbr("#9b784d", 0.16)
	var mat_iron := PbrMaterialKit.create_iron_pbr("#343c3a")
	var oars := preload("res://scripts/rowboat_model.gd").populate(hull_visual, mat_boat, mat_bench, mat_oar, mat_iron)
	boat_node.oar_port = oars[0]
	boat_node.oar_stbd = oars[1]

	# Cubierta pisable ampliada dentro del casco para 3-4 personajes
	var boat_sb := PbrMaterialKit.add_box_collider(boat_node, "Col_RowboatDeck", Vector3(3.75, 0.18, 1.32), Vector3(0.0, -0.08, 0.0))
	if boat_sb.get_child_count() > 0:
		boat_node.deck_collider = boat_sb.get_child(0) as CollisionShape3D

	# Rollo de cabo marinero en la popa del bote
	var torus = MeshInstance3D.new()
	var t_mesh = TorusMesh.new()
	t_mesh.inner_radius = 0.15
	t_mesh.outer_radius = 0.35
	torus.mesh = t_mesh
	var mat_rope = PbrMaterialKit.create_rope_cable_pbr("#443728")
	torus.material_override = mat_rope
	torus.position = Vector3(-1.85, 0.56, 0.0)
	boat_node.add_child(torus)

	# Sombra de contacto suave en el agua
	var shadow = PbrMaterialKit.create_blob_shadow(4.6, 2.2, 0.6)
	shadow.position = Vector3(0, -0.08, 0)
	boat_node.add_child(shadow)

	# Cabo de amarre con catenaria pronunciada desde la proa del bote hacia la cornamusa de estribor del pecio
	var rope_start := boat_node.transform * Vector3(2.12, 0.66, 0.0)
	var rope_end := Vector3(3.5, -1.15, 10.5)
	var cat_pts: Array[Vector3] = []
	var segs := 18
	for si in range(segs + 1):
		var t := float(si) / float(segs)
		var p := rope_start.lerp(rope_end, t)
		# Catenaria natural colgante sobre el agua + deriva suave de la corriente
		p.y -= sin(t * PI) * 0.94
		p.x += sin(t * PI) * 0.48
		cat_pts.append(p)

	var rope_st := ShipGeometry.begin(mat_rope)
	ShipGeometry.tube(rope_st, cat_pts, 0.036, 7)
	# Vuelta de amarre en la proa del bote
	var knot_pts: Array[Vector3] = []
	for ki in range(10):
		var ka := float(ki) / 8.0 * TAU * 1.5
		knot_pts.append(rope_start + Vector3(cos(ka) * 0.06, -0.04 + float(ki) * 0.01, sin(ka) * 0.06))
	ShipGeometry.tube(rope_st, knot_pts, 0.024, 5)
	var rope_inst := ShipGeometry.commit(self, "MooringPainter", rope_st)
	rope_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boat_node.painter_rope = rope_inst
	add_child(boat_node)
