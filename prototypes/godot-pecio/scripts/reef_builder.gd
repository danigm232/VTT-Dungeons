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
	# Espigón de rocas basálticas en el cuadrante de popa suroeste (estrictamente fuera de la manga del casco)
	var reef_node = Node3D.new()
	reef_node.name = "SternReef"
	add_child(reef_node)

	var rock_res_a = load("res://assets/models/rocks-a.glb")
	var rock_res_b = load("res://assets/models/rocks-b.glb")
	var rock_res_c = load("res://assets/models/rocks-c.glb")

	# Escalas calibradas a AABB real (~4.5m base) para evitar intrusión en camarotes C4/C5
	var rocks = [
		{"pos": Vector3(-28.0, -3.4, 14.0), "scale": Vector3(2.1, 2.0, 2.1), "rot": 0.4, "res": rock_res_a},
		{"pos": Vector3(-32.5, -3.2, 13.5), "scale": Vector3(2.2, 2.2, 2.2), "rot": -0.6, "res": rock_res_b},
		{"pos": Vector3(-23.0, -3.5, 16.0), "scale": Vector3(1.8, 1.5, 1.8), "rot": 0.8, "res": rock_res_c},
		{"pos": Vector3(-35.0, -3.2, 10.5), "scale": Vector3(2.0, 1.8, 2.0), "rot": 0.2, "res": rock_res_a},
		{"pos": Vector3(-19.5, -3.6, 16.5), "scale": Vector3(1.6, 1.4, 1.6), "rot": -0.3, "res": rock_res_b},
		{"pos": Vector3(-29.5, -3.1, 18.5), "scale": Vector3(2.0, 2.1, 2.0), "rot": 0.5, "res": rock_res_c}
	]

	for ri in range(rocks.size()):
		var r = rocks[ri]
		if r["res"]:
			var inst = r["res"].instantiate()
			inst.position = r["pos"]
			inst.rotation = Vector3(deg_to_rad(sin(float(ri) * 2.1) * 7.5), r["rot"], deg_to_rad(cos(float(ri) * 1.7) * 6.5))
			inst.scale = r["scale"]
			# Aplicar textura de basalto ilustrada a todas las mallas de la roca
			_apply_basalt_material(inst)
			reef_node.add_child(inst)
			PbrMaterialKit.add_cyl_collider(reef_node, "Col_SternRock", r["scale"].x * 1.15, r["scale"].y * 2.2, r["pos"] + Vector3(0, 0.8, 0))
			# Piedra angular secundaria y corona escarpada para romper caras planas hexagonales de Kenney
			var crag := MeshInstance3D.new()
			crag.mesh = create_faceted_rock(Vector3(r["scale"].x * 1.15, r["scale"].y * 0.90, r["scale"].z * 1.10))
			crag.material_override = mat_basalt
			crag.position = r["pos"] + Vector3(cos(r["rot"]) * 1.45, 0.10, sin(r["rot"]) * 1.35)
			crag.rotation = Vector3(0.14, r["rot"] + 1.1, -0.12)
			reef_node.add_child(crag)
			var cap_crag := MeshInstance3D.new()
			cap_crag.mesh = create_faceted_rock(Vector3(r["scale"].x * 0.92, r["scale"].y * 0.62, r["scale"].z * 0.88))
			cap_crag.material_override = mat_basalt
			cap_crag.position = r["pos"] + Vector3(-sin(r["rot"]) * 0.35, r["scale"].y * 0.88, cos(r["rot"]) * 0.30)
			cap_crag.rotation = Vector3(-0.16, r["rot"] * 1.7 + 0.5, 0.14)
			reef_node.add_child(cap_crag)
		else:
			var rock_mesh = create_faceted_rock(r["scale"])
			var inst = MeshInstance3D.new()
			inst.mesh = rock_mesh
			inst.material_override = mat_basalt
			inst.position = r["pos"]
			inst.rotation.y = r["rot"]
			reef_node.add_child(inst)
			inst.create_trimesh_collision()

	PbrMaterialKit.add_occluder_box(reef_node, "Occ_SternReef", Vector3(8.5, 2.8, 5.5), Vector3(-29.5, -2.5, 14.5))

func build_bow_reef() -> void:
	# Arrecife en proa (estrictamente exterior a la borda de babor C6 para no invadir camarotes)
	var reef_node = Node3D.new()
	reef_node.name = "BowReef"
	add_child(reef_node)

	var rock_res_a = load("res://assets/models/rocks-a.glb")
	var rock_res_b = load("res://assets/models/rocks-b.glb")

	var rocks = [
		{"pos": Vector3(25.0, -3.3, -13.8), "scale": Vector3(1.8, 1.8, 1.8), "rot": 0.3, "res": rock_res_a},
		{"pos": Vector3(28.8, -3.1, -10.5), "scale": Vector3(1.9, 1.9, 1.9), "rot": -0.5, "res": rock_res_b},
		{"pos": Vector3(21.0, -3.5, -15.5), "scale": Vector3(1.7, 1.4, 1.7), "rot": 0.7, "res": rock_res_a},
		{"pos": Vector3(32.5, -3.4, -5.0),  "scale": Vector3(1.8, 1.6, 1.8), "rot": -0.2, "res": rock_res_b}
	]

	for bi in range(rocks.size()):
		var r = rocks[bi]
		if r["res"]:
			var inst = r["res"].instantiate()
			inst.position = r["pos"]
			inst.rotation = Vector3(deg_to_rad(cos(float(bi) * 2.3) * 8.0), r["rot"], deg_to_rad(sin(float(bi) * 1.9) * 6.0))
			inst.scale = r["scale"]
			_apply_basalt_material(inst)
			reef_node.add_child(inst)
			PbrMaterialKit.add_cyl_collider(reef_node, "Col_BowRock", r["scale"].x * 1.15, r["scale"].y * 2.2, r["pos"] + Vector3(0, 0.8, 0))
			var crag := MeshInstance3D.new()
			crag.mesh = create_faceted_rock(Vector3(r["scale"].x * 1.10, r["scale"].y * 0.85, r["scale"].z * 1.05))
			crag.material_override = mat_basalt
			crag.position = r["pos"] + Vector3(sin(r["rot"]) * 1.35, 0.08, cos(r["rot"]) * 1.30)
			crag.rotation = Vector3(-0.12, r["rot"] - 0.9, 0.10)
			reef_node.add_child(crag)
			var cap_crag := MeshInstance3D.new()
			cap_crag.mesh = create_faceted_rock(Vector3(r["scale"].x * 0.88, r["scale"].y * 0.58, r["scale"].z * 0.86))
			cap_crag.material_override = mat_basalt
			cap_crag.position = r["pos"] + Vector3(cos(r["rot"]) * 0.30, r["scale"].y * 0.84, -sin(r["rot"]) * 0.28)
			cap_crag.rotation = Vector3(0.15, r["rot"] * 1.5 - 0.6, -0.12)
			reef_node.add_child(cap_crag)
		else:
			var rock_mesh = create_faceted_rock(r["scale"])
			var inst = MeshInstance3D.new()
			inst.mesh = rock_mesh
			inst.material_override = mat_basalt
			inst.position = r["pos"]
			inst.rotation.y = r["rot"]
			reef_node.add_child(inst)
			inst.create_trimesh_collision()

	PbrMaterialKit.add_occluder_box(reef_node, "Occ_BowReef", Vector3(6.2, 2.6, 5.2), Vector3(27.5, -2.5, -11.5))

func _apply_basalt_material(node: Node) -> void:
	if node is MeshInstance3D:
		node.material_override = mat_basalt
		node.create_trimesh_collision()
	for child in node.get_children():
		_apply_basalt_material(child)

func create_faceted_rock(size: Vector3) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Farallón basáltico escalonado de 3 niveles con aristas volcánicas irregulares (rompe silueta Kenney)
	var hx := size.x * 0.56
	var hy := size.y * 0.54
	var hz := size.z * 0.56
	var sides := 8
	var seed_s := size.x * 13.7 + size.z * 7.3
	var rings: Array = []
	var tier_specs := [
		[-hy, 1.05, 0.24],
		[-hy * 0.18, 0.88, 0.30],
		[hy * 0.58, 0.56, 0.26],
	]
	for t_i in range(tier_specs.size()):
		var ty: float = tier_specs[t_i][0]
		var rad_mul: float = tier_specs[t_i][1]
		var jag: float = tier_specs[t_i][2]
		var ring: Array[Vector3] = []
		for k in range(sides):
			var a := TAU * float(k) / float(sides) + float(t_i) * 0.28
			var w := 1.0 + sin(a * 3.0 + seed_s + float(t_i) * 1.7) * jag + cos(a * 5.0 - seed_s) * (jag * 0.45)
			var y_off := sin(a * 2.0 + float(t_i)) * hy * 0.12
			ring.append(Vector3(cos(a) * hx * rad_mul * w, ty + y_off, sin(a) * hz * rad_mul * w))
		rings.append(ring)

	var apex := Vector3(sin(seed_s) * hx * 0.12, hy * 1.04, cos(seed_s) * hz * 0.12)
	var base_c := Vector3(0.0, -hy, 0.0)

	for t_i in range(rings.size() - 1):
		var r0: Array = rings[t_i]
		var r1: Array = rings[t_i + 1]
		for k in range(sides):
			var kn := (k + 1) % sides
			ShipGeometry.quad(st, r0[k], r0[kn], r1[kn], r1[k])

	var top_r: Array = rings[rings.size() - 1]
	var bot_r: Array = rings[0]
	for k in range(sides):
		var kn := (k + 1) % sides
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(apex)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(top_r[kn])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(top_r[k])
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(base_c)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(bot_r[k])
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(bot_r[kn])

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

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
