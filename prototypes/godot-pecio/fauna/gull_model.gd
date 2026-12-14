extends RefCounted

## Gaviota procedural compartida (Pecio, Retiro y campamentos).
## Estilo gaviota argéntea: cuerpo/cola ~0,55 m, envergadura ~1,3 m, manto gris, puntas alares negras
## con espejo blanco, pico amarillo con mancha roja en la mandíbula inferior, anillo orbital rojo,
## patas rosadas palmeadas. Origen = pies sobre el suelo, +Z = frente, +Y = arriba.
## El lado +X es el ala izquierda del ave. Poses mediante `set_pose` (ver REST en gull_brain.gd).

const BODY_Y := 0.218
const WING_ROOT := Vector3(0.082, 0.070, 0.035)
const HIP := Vector3(0.042, -0.078, -0.015)
const THIGH_LEN := 0.050
const TARSUS_LEN := 0.078
const INNER_LEN := 0.30
const HAND_LEN := 0.34

const C_WHITE := Color(0.965, 0.965, 0.955)
const C_BLACK := Color(0.065, 0.07, 0.08)
const C_UNDER_TIP := Color(0.27, 0.285, 0.30)

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


# ------------------------------------------------------------------------------
# Construcción
# ------------------------------------------------------------------------------
static func palette(opts: Dictionary) -> Dictionary:
	var mantle: Color = opts.get("mantle", Color(0.50, 0.565, 0.625))
	var beak: Color = opts.get("beak", Color(0.93, 0.74, 0.17))
	var legs: Color = opts.get("legs", Color(0.89, 0.60, 0.50))
	var spot: Color = opts.get("spot", Color(0.85, 0.14, 0.10))
	var white: Color = opts.get("white", C_WHITE)
	return {
		"mantle": mantle, "beak": beak, "legs": legs, "spot": spot, "white": white,
		"key": "%s_%s_%s_%s_%s" % [mantle.to_html(false), beak.to_html(false), legs.to_html(false), spot.to_html(false), white.to_html(false)],
	}


static func create(opts: Dictionary = {}) -> Node3D:
	var pal := palette(opts)
	var shadows: bool = bool(opts.get("shadows", true))
	var root := Node3D.new()
	root.name = str(opts.get("name", "Gull"))
	root.set_meta("type", "seagull")
	root.set_meta("gull", true)

	var feather := _feather_mat()
	var flat := _flat_mat()
	var beak_m := _beak_mat()

	var body := Node3D.new()
	body.name = "BodyPivot"
	body.position = Vector3(0.0, BODY_Y, 0.0)
	root.add_child(body)
	_add_mesh(body, "Body", _body_mesh(pal), feather, shadows)

	# Cola en abanico
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.0, 0.004, -0.185)
	body.add_child(tail)
	_add_mesh(tail, "TailFan", _tail_mesh(pal), flat, shadows)

	# Cabeza, pico y ojos
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.108, 0.215)
	body.add_child(head)
	_add_mesh(head, "Skull", _head_mesh(pal), feather, shadows)
	var upper := Node3D.new()
	upper.name = "BillBase"
	upper.position = Vector3(0.0, -0.007, 0.050)
	head.add_child(upper)
	_add_mesh(upper, "UpperBill", _bill_mesh(pal, true), beak_m, shadows)
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	jaw.position = Vector3(0.0, -0.004, 0.0)
	upper.add_child(jaw)
	_add_mesh(jaw, "LowerBill", _bill_mesh(pal, false), beak_m, shadows)
	var eyes: Array = []
	for sg in [1.0, -1.0]:
		var eye := Node3D.new()
		eye.name = "EyeL" if sg > 0.0 else "EyeR"
		eye.position = Vector3(sg * 0.0300, 0.010, 0.021)
		eye.rotation = Vector3(0.0, sg * 0.32, 0.0)
		head.add_child(eye)
		_build_eye(eye, sg, pal)
		eyes.append(eye)

	# Alas articuladas: hombro -> brazo (inner) -> mano (hand)
	var wings: Array = []
	var hands: Array = []
	for sg in [1.0, -1.0]:
		var wing := Node3D.new()
		wing.name = "WingL" if sg > 0.0 else "WingR"
		wing.position = WING_ROOT * Vector3(sg, 1.0, 1.0)
		body.add_child(wing)
		_add_mesh(wing, "Arm", _wing_mesh(pal, false, sg), feather, shadows)
		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(sg * INNER_LEN, 0.0, 0.0)
		wing.add_child(hand)
		_add_mesh(hand, "Primaries", _wing_mesh(pal, true, sg), feather, shadows)
		wings.append(wing)
		hands.append(hand)

	# Patas: cadera -> muslo -> tarso -> pie palmeado
	var legs: Array = []
	var tarsi: Array = []
	var feet: Array = []
	for sg in [1.0, -1.0]:
		var leg := Node3D.new()
		leg.name = "LegL" if sg > 0.0 else "LegR"
		leg.position = HIP * Vector3(sg, 1.0, 1.0)
		body.add_child(leg)
		_add_mesh(leg, "Thigh", _thigh_mesh(pal), feather, shadows)
		var tars := Node3D.new()
		tars.name = "Tarsus"
		tars.position = Vector3(0.0, -THIGH_LEN, 0.0)
		leg.add_child(tars)
		_add_mesh(tars, "TarsusMesh", _tarsus_mesh(pal), flat, false)
		var foot := Node3D.new()
		foot.name = "Foot"
		foot.position = Vector3(0.0, -TARSUS_LEN, 0.0)
		tars.add_child(foot)
		_add_mesh(foot, "Webbed", _foot_mesh(pal), flat, false)
		legs.append(leg)
		tarsi.append(tars)
		feet.append(foot)

	root.set_meta("parts", {
		"body": body, "tail": tail, "head": head, "jaw": jaw, "eyes": eyes,
		"wings": wings, "hands": hands, "legs": legs, "tarsi": tarsi, "feet": feet,
	})
	set_pose(root, {})
	return root


static func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _build_eye(eye: Node3D, sg: float, pal: Dictionary) -> void:
	# Anillo orbital rojo + iris amarillo pálido + pupila negra brillante
	var ring := MeshInstance3D.new()
	ring.name = "OrbitalRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.0068
	tm.outer_radius = 0.0102
	tm.rings = 10
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _solid_mat("eye_ring", Color(0.88, 0.22, 0.12), 0.55)
	ring.rotation = Vector3(0.0, 0.0, PI * 0.5)
	ring.position = Vector3(sg * -0.0008, 0.0, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(ring)
	var iris := MeshInstance3D.new()
	iris.name = "Iris"
	var sm := SphereMesh.new()
	sm.radius = 0.0068
	sm.height = 0.0136
	sm.radial_segments = 10
	sm.rings = 5
	iris.mesh = sm
	iris.material_override = _solid_mat("eye_iris", Color(0.93, 0.84, 0.46), 0.22)
	iris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(iris)
	var pupil := MeshInstance3D.new()
	pupil.name = "Pupil"
	var pm := SphereMesh.new()
	pm.radius = 0.0040
	pm.height = 0.0080
	pm.radial_segments = 8
	pm.rings = 4
	pupil.mesh = pm
	pupil.material_override = _solid_mat("eye_pupil", Color(0.02, 0.02, 0.025), 0.06)
	pupil.position = Vector3(sg * 0.0036, 0.0, 0.0010)
	pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(pupil)


# ------------------------------------------------------------------------------
# Materiales (compartidos)
# ------------------------------------------------------------------------------
static func _feather_mat() -> StandardMaterial3D:
	if _mats.has("feather"):
		return _mats["feather"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = _detail_tex()
	m.roughness = 0.80
	m.metallic = 0.0
	m.rim_enabled = true
	m.rim = 0.10
	m.rim_tint = 0.55
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.uv1_scale = Vector3(2.4, 3.2, 1.0)
	_mats["feather"] = m
	return m


static func _flat_mat() -> StandardMaterial3D:
	if _mats.has("flat"):
		return _mats["flat"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.70
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["flat"] = m
	return m


static func _beak_mat() -> StandardMaterial3D:
	if _mats.has("beak"):
		return _mats["beak"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.36
	_mats["beak"] = m
	return m


static func _solid_mat(key: String, col: Color, rough: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	_mats[key] = m
	return m


## Textura de detalle: plumas imbricadas (escamas) en escala de grises, se multiplica por el color de vértice.
static func _detail_tex() -> Texture2D:
	if _mats.has("detail_tex"):
		return _mats["detail_tex"]
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rows := 9.0
	var cols := 9.0
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var row := floorf(v * rows)
			var uu := fposmod(u * cols + (0.5 if int(row) % 2 == 1 else 0.0), 1.0)
			var vv := fposmod(v * rows, 1.0)
			var d := Vector2(uu - 0.5, vv - 0.30).length()
			var rim := smoothstep(0.34, 0.52, d)
			var base := 0.95 + 0.05 * smoothstep(0.0, 1.0, vv)
			var barb := 0.025 * sin(u * 260.0 + sin(v * 40.0) * 2.0)
			var n := fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0) * 0.04
			var val := clampf(base - rim * 0.06 + barb * 0.6 + n * 0.7 - 0.01, 0.5, 1.0)
			img.set_pixel(x, y, Color(val, val, val))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_mats["detail_tex"] = tex
	return tex


# ------------------------------------------------------------------------------
# Mallas
# ------------------------------------------------------------------------------
static func _ring(z: float, rw: float, rh: float, cy: float, n: int, col_fn: Callable) -> Array:
	var pts := PackedVector3Array()
	var cs := PackedColorArray()
	for k in range(n):
		var th := TAU * float(k) / float(n)
		var s := sin(th)
		var c := cos(th)
		pts.append(Vector3(rw * s, cy + rh * c, z))
		cs.append(col_fn.call(z, s, c))
	return [pts, cs]


static func _loft(rings: Array, cols: Array) -> ArrayMesh:
	var n_rings := rings.size()
	var n: int = (rings[0] as PackedVector3Array).size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n_rings):
		var rp: PackedVector3Array = rings[i]
		var rc: PackedColorArray = cols[i]
		for k in range(n):
			st.set_color(rc[k])
			st.set_uv(Vector2(float(k) / float(n), float(i) / float(maxi(1, n_rings - 1))))
			st.add_vertex(rp[k])
	var centroids: Array = []
	for i in range(n_rings):
		var rp2: PackedVector3Array = rings[i]
		var cen := Vector3.ZERO
		for k in range(n):
			cen += rp2[k]
		centroids.append(cen / float(n))
	# Tapas de extremo
	var cap_ids: Array = []
	for ci in range(2):
		var ring_i := 0 if ci == 0 else n_rings - 1
		var rc2: PackedColorArray = cols[ring_i]
		var cc := Color(0, 0, 0, 0)
		for k in range(n):
			cc += rc2[k]
		st.set_color(cc / float(n))
		st.set_uv(Vector2(0.5, float(ring_i) / float(maxi(1, n_rings - 1))))
		st.add_vertex(centroids[ring_i])
		cap_ids.append(n_rings * n + ci)

	# Orientación automática: en Godot la cara frontal es horaria (el producto vectorial apunta hacia dentro)
	var m := clampi(n_rings / 2, 0, n_rings - 2)
	var rp_m: PackedVector3Array = rings[m]
	var rp_n: PackedVector3Array = rings[m + 1]
	var cross := (rp_m[1] - rp_m[0]).cross(rp_n[0] - rp_m[0])
	var flip := cross.dot(rp_m[0] - centroids[m]) > 0.0
	for i in range(n_rings - 1):
		for k in range(n):
			var k2 := (k + 1) % n
			var a := i * n + k
			var b := i * n + k2
			var c := (i + 1) * n + k
			var d := (i + 1) * n + k2
			if not flip:
				_tri(st, a, b, c)
				_tri(st, b, d, c)
			else:
				_tri(st, a, c, b)
				_tri(st, b, c, d)
	for ci in range(2):
		var ring_i2 := 0 if ci == 0 else n_rings - 1
		var other := 1 if ci == 0 else n_rings - 2
		var outward: Vector3 = (centroids[ring_i2] as Vector3) - (centroids[other] as Vector3)
		var rpc: PackedVector3Array = rings[ring_i2]
		var cx := (rpc[0] - (centroids[ring_i2] as Vector3)).cross(rpc[1] - (centroids[ring_i2] as Vector3))
		var cap_flip := cx.dot(outward) > 0.0
		for k in range(n):
			var k2c := (k + 1) % n
			var p0 := ring_i2 * n + k
			var p1 := ring_i2 * n + k2c
			if not cap_flip:
				_tri(st, cap_ids[ci], p0, p1)
			else:
				_tri(st, cap_ids[ci], p1, p0)
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: int, b: int, c: int) -> void:
	st.add_index(a)
	st.add_index(b)
	st.add_index(c)


static func _body_mesh(pal: Dictionary) -> ArrayMesh:
	var key := "body_" + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var white: Color = pal["white"]
	var mantle: Color = pal["mantle"]
	var col_fn := func(z: float, _s: float, c: float) -> Color:
		var m := smoothstep(0.02, 0.50, c) * smoothstep(-0.19, -0.11, z) * (1.0 - smoothstep(0.075, 0.135, z))
		var shade := 1.0 - 0.06 * (1.0 - c) * 0.5
		return white.lerp(mantle, m) * shade
	var secs := [
		[-0.205, 0.022, 0.030, 0.012],
		[-0.150, 0.060, 0.062, 0.006],
		[-0.080, 0.090, 0.088, 0.000],
		[0.000, 0.098, 0.100, 0.008],
		[0.070, 0.092, 0.098, 0.022],
		[0.125, 0.074, 0.088, 0.040],
		[0.165, 0.052, 0.062, 0.066],
		[0.195, 0.038, 0.046, 0.090],
		[0.215, 0.034, 0.040, 0.108],
	]
	var rings: Array = []
	var cols: Array = []
	for s in secs:
		var r := _ring(float(s[0]), float(s[1]), float(s[2]), float(s[3]), 12, col_fn)
		rings.append(r[0])
		cols.append(r[1])
	var mesh := _loft(rings, cols)
	_meshes[key] = mesh
	return mesh


static func _head_mesh(pal: Dictionary) -> ArrayMesh:
	var key := "head_" + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var white: Color = pal["white"]
	var col_fn := func(_z: float, _s: float, _c: float) -> Color:
		return white
	var secs := [
		[-0.046, 0.016, 0.018, 0.000],
		[-0.030, 0.034, 0.036, 0.004],
		[-0.005, 0.040, 0.040, 0.006],
		[0.020, 0.036, 0.036, 0.002],
		[0.042, 0.024, 0.026, -0.004],
		[0.056, 0.016, 0.018, -0.008],
	]
	var rings: Array = []
	var cols: Array = []
	for s in secs:
		var r := _ring(float(s[0]), float(s[1]), float(s[2]), float(s[3]), 10, col_fn)
		rings.append(r[0])
		cols.append(r[1])
	var mesh := _loft(rings, cols)
	_meshes[key] = mesh
	return mesh


static func _bill_mesh(pal: Dictionary, upper: bool) -> ArrayMesh:
	var key := ("bill_u_" if upper else "bill_l_") + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var yellow: Color = pal["beak"]
	var spot: Color = pal["spot"]
	var col_fn := func(z: float, _s: float, c: float) -> Color:
		var col := yellow
		if not upper:
			# Mancha roja (gonys) en la mandíbula inferior
			var m := smoothstep(0.030, 0.038, z) * (1.0 - smoothstep(0.050, 0.056, z)) * smoothstep(0.1, -0.5, c)
			col = yellow.lerp(spot, m)
		else:
			col = yellow.lerp(Color(0.97, 0.90, 0.62), smoothstep(0.052, 0.064, z) * 0.6)
		return col
	var secs: Array
	if upper:
		secs = [
			[0.000, 0.0170, 0.0150, 0.004],
			[0.018, 0.0150, 0.0135, 0.003],
			[0.036, 0.0110, 0.0110, 0.0005],
			[0.050, 0.0072, 0.0085, -0.003],
			[0.059, 0.0040, 0.0055, -0.0085],
			[0.063, 0.0015, 0.0025, -0.0135],
		]
	else:
		secs = [
			[0.000, 0.0145, 0.0080, -0.010],
			[0.018, 0.0130, 0.0075, -0.0105],
			[0.036, 0.0095, 0.0070, -0.0095],
			[0.050, 0.0058, 0.0055, -0.0090],
			[0.057, 0.0025, 0.0035, -0.0090],
		]
	var rings: Array = []
	var cols: Array = []
	for s in secs:
		var r := _ring(float(s[0]), float(s[1]), float(s[2]), float(s[3]), 8, col_fn)
		rings.append(r[0])
		cols.append(r[1])
	var mesh := _loft(rings, cols)
	_meshes[key] = mesh
	return mesh


static func _thigh_mesh(pal: Dictionary) -> ArrayMesh:
	var key := "thigh_" + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var white: Color = pal["white"]
	var col_fn := func(_z: float, _s: float, _c: float) -> Color:
		return white
	var rings: Array = []
	var cols: Array = []
	var secs := [[0.0, 0.026, -0.004], [-0.5, 0.020, -0.014], [-1.0, 0.012, -0.002]]
	for s in secs:
		# anillo en plano XZ a distintas alturas
		var pts := PackedVector3Array()
		var cs := PackedColorArray()
		var y: float = float(s[0]) * THIGH_LEN
		for k in range(8):
			var th := TAU * float(k) / 8.0
			pts.append(Vector3(sin(th) * float(s[1]), y, float(s[2]) + cos(th) * float(s[1])))
			cs.append(col_fn.call(0.0, 0.0, 0.0))
		rings.append(pts)
		cols.append(cs)
	var mesh := _loft(rings, cols)
	_meshes[key] = mesh
	return mesh


static func _tarsus_mesh(pal: Dictionary) -> ArrayMesh:
	var key := "tarsus_" + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var legs: Color = pal["legs"]
	var rings: Array = []
	var cols: Array = []
	var secs := [[0.0, 0.0085], [-0.35, 0.0068], [-1.0, 0.0072]]
	for s in secs:
		var pts := PackedVector3Array()
		var cs := PackedColorArray()
		var y: float = float(s[0]) * TARSUS_LEN
		for k in range(6):
			var th := TAU * float(k) / 6.0
			pts.append(Vector3(sin(th) * float(s[1]) * 0.85, y, cos(th) * float(s[1]) * 1.15))
			cs.append(legs)
		rings.append(pts)
		cols.append(cs)
	var mesh := _loft(rings, cols)
	_meshes[key] = mesh
	return mesh


static func _flat_mesh(tris: Array, cols: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(tris.size()):
		var t: Array = tris[i]
		for j in range(3):
			st.set_color(cols[i][j])
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(t[j])
	return st.commit()


static func _foot_mesh(pal: Dictionary) -> ArrayMesh:
	var key := "foot_" + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var legs: Color = pal["legs"]
	var web := legs.darkened(0.08)
	var ankle := Vector3(0.0, 0.0, 0.0)
	var outline: Array = [
		Vector3(0.040, 0.0, 0.056), Vector3(0.020, 0.0, 0.046), Vector3(0.0, 0.0, 0.074),
		Vector3(-0.020, 0.0, 0.046), Vector3(-0.040, 0.0, 0.056),
	]
	var tris: Array = []
	var cols: Array = []
	# Orden doble para que se vea desde arriba y abajo (material sin culling)
	var seq: Array = [ankle]
	seq.append_array(outline)
	for i in range(outline.size() - 1):
		tris.append([ankle, outline[i], outline[i + 1]])
		cols.append([legs, web, web])
	# Dedos rear + garra corta
	tris.append([ankle, Vector3(0.007, 0.0, -0.016), Vector3(-0.007, 0.0, -0.016)])
	cols.append([legs, legs, legs])
	var mesh := _flat_mesh(tris, cols)
	_meshes[key] = mesh
	return mesh


static func _tail_mesh(pal: Dictionary) -> ArrayMesh:
	var key := "tail_" + str(pal["key"])
	if _meshes.has(key):
		return _meshes[key]
	var white: Color = pal["white"]
	var grey := white.darkened(0.06)
	var r_len := 0.175
	var n := 11
	var pts: Array = []
	for j in range(n + 1):
		var f := float(j) / float(n)
		var phi := lerpf(-0.46, 0.46, f)
		var rr := r_len * (1.0 if j % 2 == 0 else 0.925)
		pts.append(Vector3(sin(phi) * rr, -0.004 * absf(sin(phi * 3.0)), -cos(phi) * rr))
	var base := Vector3.ZERO
	var tris: Array = []
	var cols: Array = []
	for j in range(n):
		tris.append([base + Vector3(-0.012, 0, 0.0), pts[j], pts[j + 1]])
		cols.append([white, grey, grey])
		tris.append([base + Vector3(0.012, 0, 0.0), base + Vector3(-0.012, 0, 0.0), pts[j + 1]])
		cols.append([white, white, grey])
	var mesh := _flat_mesh(tris, cols)
	_meshes[key] = mesh
	return mesh


## Ala con perfil aerodinámico (6 puntos por sección). `hand=false` -> brazo, `hand=true` -> mano con primarias
## en "dedos". `sg` = +1 ala izquierda (+X), -1 ala derecha (-X).
static func _wing_mesh(pal: Dictionary, hand: bool, sg: float) -> ArrayMesh:
	var key := "wing_%s_%s_%s" % ["h" if hand else "a", "L" if sg > 0.0 else "R", pal["key"]]
	if _meshes.has(key):
		return _meshes[key]
	var white: Color = pal["white"]
	var mantle: Color = pal["mantle"]
	var mantle_lo := mantle.lightened(0.10)
	var n_st := 10 if hand else 7
	var rings: Array = []
	var cols: Array = []
	for i in range(n_st):
		var t := float(i) / float(n_st - 1)
		var x: float
		var z_le: float
		var chord: float
		var th: float
		var droop := 0.0
		var t_abs: float
		if not hand:
			x = t * INNER_LEN
			z_le = 0.075 + 0.012 * sin(t * PI * 0.8)
			chord = lerpf(0.215, 0.168, t)
			th = lerpf(0.034, 0.020, t)
			t_abs = 0.47 * t
			if i > 0 and i < n_st - 1:
				chord *= 1.0 - 0.05 * float(i % 2)
		else:
			x = t * HAND_LEN
			z_le = lerpf(0.082, -0.012, pow(t, 1.25))
			chord = lerpf(0.168, 0.026, pow(t, 0.85))
			th = lerpf(0.020, 0.006, t)
			droop = -0.016 * t * t
			t_abs = 0.47 + 0.53 * t
			if i > 0 and i < n_st - 1:
				chord *= 1.0 - 0.13 * float(i % 2)
		var te_drop := -0.010 - 0.006 * t
		# (z, y) del perfil
		var prof := [
			[z_le, 0.0],
			[z_le - 0.12 * chord, 0.62 * th],
			[z_le - 0.50 * chord, 0.42 * th],
			[z_le - chord, te_drop],
			[z_le - 0.50 * chord, -0.16 * th + te_drop * 0.4],
			[z_le - 0.14 * chord, -0.34 * th],
		]
		var black_u := smoothstep(0.62, 0.76, t_abs) if hand else 0.0
		var mirror := smoothstep(0.86, 0.94, t_abs) * (1.0 - smoothstep(0.985, 1.0, t_abs)) if hand else 0.0
		var under_dark := smoothstep(0.68, 0.82, t_abs) if hand else 0.0
		var up_col := mantle.lerp(mantle_lo, 0.35)
		var edge_white := 1.0 - smoothstep(0.50, 0.64, t_abs)
		var pts := PackedVector3Array()
		var cs := PackedColorArray()
		for k in range(6):
			var pz: float = float(prof[k][0])
			var py: float = float(prof[k][1]) + droop
			pts.append(Vector3(sg * x, py, pz))
			var c: Color
			match k:
				0, 1, 2:
					c = up_col.lerp(C_BLACK, black_u)
					if k == 2:
						c = c.lerp(white, mirror * 0.9)
						c = c.lerp(white, edge_white * 0.30)
					elif k == 1:
						c = c.lerp(white, mirror * 0.15)
				3:
					c = white.lerp(C_BLACK, smoothstep(0.62, 0.72, t_abs))
					c = c.lerp(white, mirror)
					c = c.lerp(white, smoothstep(0.985, 1.0, t_abs))
				_:
					c = white.lerp(C_UNDER_TIP, under_dark)
					c = c.lerp(white, mirror * 0.8)
			cs.append(c)
		rings.append(pts)
		cols.append(cs)
	var mesh := _loft(rings, cols)
	_meshes[key] = mesh
	return mesh


# ------------------------------------------------------------------------------
# Poses
# ------------------------------------------------------------------------------
static func _sm(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## Parámetros (todos opcionales):
##  spread 0..1 (alas plegadas -> abiertas), ext_l/ext_r 0..1 (extensión individual), flap -1..1, hand_flap -1..1,
##  wrist_droop 0..1, sweep 0..1, aoa (rad, <0 = borde de ataque arriba), pitch (rad, + = pico arriba), roll (rad, + = ala izq. arriba),
##  tuck 0..1 (patas recogidas), down 0..1 (patas hacia delante para posarse), swing_l/swing_r -1..1, lift_l/lift_r 0..1,
##  tail_spread 0..1, tail_pitch (rad, + = cola arriba), head_yaw, head_pitch (+ = mira abajo), head_roll, neck 0..1,
##  beak 0..1, blink 0..1, puff 0..1, crouch 0..1, body_y (m).
static func set_pose(bird: Node3D, p: Dictionary) -> void:
	if not is_instance_valid(bird):
		return
	var parts: Dictionary = bird.get_meta("parts", {})
	if parts.is_empty():
		return
	var spread := float(p.get("spread", 0.0))
	var flap := float(p.get("flap", 0.0))
	var hand_flap := float(p.get("hand_flap", 0.0))
	var droop := float(p.get("wrist_droop", 0.0))
	var sweep := float(p.get("sweep", 0.0))
	var aoa := float(p.get("aoa", 0.0))
	var pitch := float(p.get("pitch", 0.30))
	var roll := float(p.get("roll", 0.0))
	var tuck := float(p.get("tuck", 0.0))
	var down := float(p.get("down", 0.0))
	var crouch := float(p.get("crouch", 0.0))
	var puff := float(p.get("puff", 0.0))

	var body: Node3D = parts["body"]
	body.position = Vector3(0.0, BODY_Y - crouch * 0.050 + float(p.get("body_y", 0.0)), 0.0)
	body.rotation = Vector3(-pitch, 0.0, roll)
	body.scale = Vector3(1.0 + 0.09 * puff, 1.0 + 0.07 * puff, 1.0 + 0.02 * puff)

	var head: Node3D = parts["head"]
	var neck := float(p.get("neck", 0.55))
	head.position = Vector3(0.0, 0.108 + lerpf(-0.014, 0.020, neck), 0.215 + lerpf(-0.030, 0.028, neck))
	head.rotation = Vector3(float(p.get("head_pitch", 0.0)), float(p.get("head_yaw", 0.0)), float(p.get("head_roll", 0.0)))
	(parts["jaw"] as Node3D).rotation = Vector3(float(p.get("beak", 0.0)) * 0.46, 0.0, 0.0)
	var blink := float(p.get("blink", 0.0))
	for e in parts["eyes"]:
		(e as Node3D).scale = Vector3(1.0, lerpf(1.0, 0.10, blink), 1.0)

	var tail: Node3D = parts["tail"]
	var ts := float(p.get("tail_spread", 0.0))
	tail.rotation = Vector3(float(p.get("tail_pitch", 0.0)), 0.0, 0.0)
	tail.scale = Vector3(1.0 + ts * 0.95, 1.0, 1.0 + ts * 0.10)

	for i in range(2):
		var sg := 1.0 if i == 0 else -1.0
		var ext := float(p.get("ext_l" if i == 0 else "ext_r", 0.0))
		var se := _sm(maxf(spread, ext))
		var wing: Node3D = parts["wings"][i]
		var hand: Node3D = parts["hands"][i]
		wing.position = WING_ROOT * Vector3(sg, 1.0, 1.0) + Vector3(sg * 0.004, 0.018, 0.0) * (1.0 - se)
		wing.scale = Vector3(lerpf(0.56, 1.0, se), lerpf(1.38, 1.0, se), lerpf(1.12, 1.0, se))
		var sweep_a := lerpf(1.44, 0.10 + sweep * 0.55, se)
		var dih := lerpf(-0.08, 0.10, se) + flap * 0.82 * se
		wing.rotation = Vector3(lerpf(0.08, -0.04, se) + aoa * se, sg * sweep_a, sg * dih)
		var hand_sweep := lerpf(0.06, 0.12 + sweep * 0.35, se)
		var hand_z := hand_flap * 0.70 * se - droop * se - (1.0 - se) * 0.04
		hand.rotation = Vector3(0.0, sg * hand_sweep, sg * hand_z)

		var leg: Node3D = parts["legs"][i]
		var tars: Node3D = parts["tarsi"][i]
		var foot: Node3D = parts["feet"][i]
		var swing := float(p.get("swing_l" if i == 0 else "swing_r", 0.0))
		var lift := float(p.get("lift_l" if i == 0 else "lift_r", 0.0))
		var hip := pitch * (1.0 - tuck) * (1.0 - down * 0.4) - down * 0.35 + swing * 0.55 + tuck * 1.35
		leg.position = HIP * Vector3(sg, 1.0, 1.0) + Vector3(-sg * 0.012 * tuck, 0.0, 0.0)
		leg.rotation = Vector3(hip, 0.0, 0.0)
		var knee := lift * 0.95 + crouch * 0.85 + tuck * 0.35
		tars.rotation = Vector3(knee, 0.0, 0.0)
		# El pie se mantiene plano respecto al suelo (rotación mundial = -pitch + cadera + rodilla + pie)
		foot.rotation = Vector3((pitch - hip - knee) * (1.0 - tuck * 0.6), 0.0, 0.0)

