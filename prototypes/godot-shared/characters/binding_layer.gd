extends Node3D
const Anchors = preload("res://characters/anchors.gd")
const Registry = preload("res://characters/registry.gd")
var body: Node3D
var definition: Dictionary = {}
var kind := ""
var intensity := 0.8
var coverage := 0.7
var corrections: Dictionary = {}
var instance_node: MultiMeshInstance3D
var material: StandardMaterial3D
var last_signature := 0
var rebuild_count := 0
static var _meshes: Dictionary = {}

static func primitive(id: String) -> Mesh:
	if _meshes.has(id): return _meshes[id]
	var mesh: Mesh
	if id == "chains" or id == "arcane-bindings":
		var ring := TorusMesh.new()
		ring.inner_radius = 0.63
		ring.outer_radius = 1.0
		ring.rings = 10
		ring.ring_segments = 6
		mesh = ring
	elif id == "binding-ice":
		var crystal := CylinderMesh.new()
		crystal.top_radius = 0
		crystal.bottom_radius = 1
		crystal.height = 1
		crystal.radial_segments = 5
		crystal.rings = 1
		mesh = crystal
	elif id == "spectral-grasp":
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		var palm := SphereMesh.new()
		palm.radius = 0.5
		palm.height = 1
		palm.radial_segments = 12
		palm.rings = 6
		builder.append_from(palm, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(0.42, 0.38, 0.14)), Vector3.ZERO))
		for i in range(4):
			var bone := CapsuleMesh.new()
			bone.radius = 0.035
			bone.height = 0.28
			bone.radial_segments = 8
			bone.rings = 3
			builder.append_from(bone, 0, Transform3D(Basis.IDENTITY, Vector3(-0.15 + i * 0.10, 0.26, 0)))
			builder.append_from(bone, 0, Transform3D(Basis(Vector3.RIGHT, -0.8), Vector3(-0.15 + i * 0.10, 0.44, 0.10)))
		mesh = builder.commit()
	else:
		var stem := CylinderMesh.new()
		stem.top_radius = 1
		stem.bottom_radius = 1
		stem.height = 1
		stem.radial_segments = 9
		stem.rings = 1
		mesh = stem
	_meshes[id] = mesh
	return mesh

func _ready() -> void:
	process_priority = 65
	instance_node = MultiMeshInstance3D.new()
	instance_node.name = "PhysicalBindingInstances"
	add_child(instance_node)
	instance_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material = StandardMaterial3D.new()
	material.roughness = 0.82
	instance_node.material_override = material

func set_kind(id: String) -> bool:
	if not id.is_empty() and not Registry.data().get("bindings", {}).has(id): return false
	if kind == id and instance_node and instance_node.multimesh: return true
	kind = id
	if not is_node_ready(): return true
	if id.is_empty():
		hide()
		return true
	last_signature = 0
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = primitive(id)
	multimesh.instance_count = 0
	instance_node.multimesh = multimesh
	material.albedo_color = Color("655039") if id == "roots" else Color("c9d5d8") if id == "webs" else Color("858c92") if id == "chains" else Color("88c6de") if id == "binding-ice" else Color("9185c9")
	material.metallic = 0.7 if id == "chains" else 0.0
	material.emission_enabled = id in ["arcane-bindings", "spectral-grasp", "binding-ice"]
	material.emission = material.albedo_color * 0.34
	if id == "roots":
		var bark := ShaderMaterial.new()
		bark.shader = preload("res://characters/root_bark.gdshader")
		instance_node.material_override = bark
	else:
		instance_node.material_override = material
	if id in ["webs", "spectral-grasp"]:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 0.74 if id == "webs" else 0.70
	else:
		material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	show()
	follow()
	return true

func _process(_delta: float) -> void:
	follow()

func segment(a: Vector3, b: Vector3, radius: float) -> Transform3D:
	var up: Vector3 = (b - a).normalized()
	if up.length_squared() < 0.01: up = Vector3.UP
	var right := up.cross(Vector3.FORWARD).normalized()
	if right.length_squared() < 0.01: right = Vector3.RIGHT
	var basis := Basis(right * radius, up * maxf(0.001, a.distance_to(b)), right.cross(up).normalized() * radius)
	return Transform3D(basis, (a + b) * 0.5)

func follow() -> void:
	if kind.is_empty() or body == null or not is_instance_valid(body) or instance_node == null or not instance_node.multimesh: return
	visible = body.is_visible_in_tree() and intensity > 0 and coverage > 0
	if not visible: return
	var signature: int = [kind, Anchors.frame_key(body), body.sprite.transform, Anchors.plane(body), body.target_height, coverage, intensity, corrections.hash()].hash()
	if signature == last_signature: return
	last_signature = signature
	rebuild_count += 1
	var points := Anchors.resolved(body, definition, corrections)
	var metrics := Anchors.body_metrics(body)
	var texture: Texture2D = body.sprite.texture
	if texture == null or (not points.has("torso") and not points.has("stem")):
		hide()
		return
	var basis := body.global_basis.inverse() * Anchors.plane(body)
	var drawn_h: float = float(metrics.height)
	var drawn_w: float = float(metrics.half_width) * 2.0
	var h: float = maxf(0.45, drawn_h)
	var transforms: Array[Transform3D] = []

	if kind in ["binding-ice", "spectral-grasp"]:
		var anchor_positions: Array[Vector3] = []
		for key in points:
			if str(key).begins_with("foot") or (kind == "spectral-grasp" and str(key).begins_with("hand")):
				anchor_positions.append(points[key])
		if anchor_positions.is_empty():
			# Non-biped anatomies (cephalopod, serpentine, plant): fit 3 real contour anchors along base/mid slice
			var y_band := 0.84 if kind == "binding-ice" else 0.50
			var sl := Anchors.slice_at(texture, y_band)
			for frac in [0.22, 0.50, 0.78]:
				var ux := lerpf(float(sl.min_x), float(sl.max_x), frac)
				anchor_positions.append(Anchors.local_point(body, Vector2(ux, y_band)))
		var unit_s := clampf(minf(drawn_h, drawn_w * 1.15), 0.45, 2.2)
		for pos_raw in anchor_positions:
			var position: Vector3 = pos_raw + basis.z * unit_s * 0.03
			var size := Vector3(0.11, 0.26, 0.11) * unit_s * intensity
			if kind == "spectral-grasp":
				size = Vector3.ONE * unit_s * 0.28
			else:
				position += basis.y * unit_s * 0.09
			transforms.append(Transform3D(basis.scaled(size), position))
	else:
		# Contour-fitted rings: each ring samples the REAL opaque sprite slice at its exact height!
		var ring_count := maxi(1, ceili(coverage * 4))
		var paths: Array = []
		var center_torso: Vector3 = points.get("torso", points.get("stem", Vector3.ZERO))
		for ring in range(ring_count):
			var frac_y := 0.50 if ring_count == 1 else lerpf(0.32, 0.74, float(ring) / float(ring_count - 1))
			var sl := Anchors.slice_at(texture, frac_y)
			var ring_center := Anchors.local_point(body, Vector2(float(sl.center_x), frac_y))
			var ring_half_w := maxf(drawn_h * 0.10, float(sl.half_w) * drawn_w * 1.06)
			var ring_depth := clampf(ring_half_w * 0.34, 0.04, 0.22)
			var path: Array[Vector3] = []
			for i in range(49):
				var angle: float = i * TAU / 48.0
				var swell: float = 1.0 + 0.06 * sin(angle * 3.0 + ring * 1.9)
				path.append(ring_center + basis.x * cos(angle) * ring_half_w * swell + basis.z * sin(angle) * ring_depth + basis.y * (sin(angle * 2.0 + ring) * h * 0.025))
			paths.append(path)
		if kind in ["roots", "webs"]:
			var limb_starts: Array[Vector3] = []
			for key in points:
				if str(key).begins_with("foot") or str(key).begins_with("hand") or str(key) == "root":
					limb_starts.append(points[key])
			if limb_starts.is_empty():
				var base_sl := Anchors.slice_at(texture, 0.88)
				for f_x in [0.25, 0.50, 0.75]:
					limb_starts.append(Anchors.local_point(body, Vector2(lerpf(float(base_sl.min_x), float(base_sl.max_x), f_x), 0.88)))
			for p_start in limb_starts:
				var path: Array[Vector3] = []
				var start: Vector3 = p_start + basis.z * h * 0.04
				for i in range(25):
					var t: float = i / 24.0
					path.append(start.lerp(center_torso + basis.z * h * 0.065, t) + basis.x * sin(t * TAU + start.x * 7.0) * h * 0.04 * sin(t * PI) + basis.z * sin(t * PI) * h * 0.022)
				paths.append(path)
				if kind == "roots":
					var twig: Array[Vector3] = []
					for i in range(10):
						var t: float = i / 9.0
						twig.append(path[9] + basis.x * t * h * 0.09 + basis.y * sin(t * 1.8) * h * 0.05 + basis.z * h * 0.01)
					paths.append(twig)
		if kind == "webs":
			var mid_sl := Anchors.slice_at(texture, 0.52)
			var mid_center := Anchors.local_point(body, Vector2(float(mid_sl.center_x), 0.52))
			var mid_half_w := maxf(drawn_h * 0.12, float(mid_sl.half_w) * drawn_w * 1.08)
			var mid_depth := clampf(mid_half_w * 0.36, 0.04, 0.22)
			for i in range(12):
				var path: Array[Vector3] = []
				for step in range(17):
					var t: float = step / 16.0
					var angle: float = i * TAU / 12.0 + t * 0.35 * (1 if i % 2 else -1)
					path.append(mid_center + basis.x * cos(angle) * mid_half_w + basis.z * sin(angle) * mid_depth + basis.y * lerpf(-0.18, 0.24 * coverage, t) * h)
				paths.append(path)
		var stroke_scale := clampf(h, 0.65, 2.2)
		for path in paths:
			for i in range(path.size() - 1):
				var a: Vector3 = path[i]
				var b: Vector3 = path[i + 1]
				if kind in ["chains", "arcane-bindings"]:
					var tangent: Vector3 = (b - a).normalized()
					var normal: Vector3 = basis.z.normalized()
					var side: Vector3 = normal.cross(tangent).normalized()
					if side.length_squared() < 0.01: side = basis.x.normalized()
					var t := Transform3D(Basis(side * stroke_scale * 0.018, normal * stroke_scale * 0.018, tangent * stroke_scale * 0.036), (a + b) * 0.5)
					if i % 2: t.basis = t.basis.rotated(tangent, PI * 0.5)
					transforms.append(t)
				else:
					var taper: float = lerpf(1.0, 0.36, float(i) / maxi(1, path.size() - 1)) if path.size() < 30 else 1.0 + 0.12 * sin(i * 0.6)
					transforms.append(segment(a, b, stroke_scale * (0.0028 if kind == "webs" else 0.013) * intensity * taper))
	instance_node.multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		instance_node.multimesh.set_instance_transform(i, transforms[i])
