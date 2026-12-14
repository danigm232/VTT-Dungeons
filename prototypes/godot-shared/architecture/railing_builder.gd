class_name ModularRailingBuilder
extends RefCounted

## Sistema modular reutilizable de barandillas de postes, anclajes y cuerdas en catenaria.
## - Adaptación automática a tramos horizontales, inclinados y escalonados.
## - Geometría ligera agrupada en MultiMeshInstance3D (0 simulación física por cuerda).
## - Colisiones configurables por segmento para evitar caídas o atravesar barandillas.

static func build_railing_run(
	parent: Node3D,
	run_name: String,
	pts: Array[Vector3],
	mat_post: Material,
	mat_cap: Material,
	mat_rope: Material,
	opts: Dictionary = {}
) -> Node3D:
	if parent == null or pts.size() < 2:
		return null
	var run := Node3D.new()
	run.name = run_name
	parent.add_child(run)

	var post_r: float = float(opts.get("post_radius", 0.076))
	var top_h: float = float(opts.get("top_height", 1.02))
	var mid_h: float = float(opts.get("mid_height", 0.56))
	var sag: float = float(opts.get("sag", 0.065))
	var skip_endpoints: bool = bool(opts.get("skip_endpoints_post", false))
	var mat_plinth: Material = opts.get("mat_plinth", null)
	var add_collision: bool = bool(opts.get("add_collision", false))
	var col_height: float = float(opts.get("collision_height", 1.65))
	var col_thickness: float = float(opts.get("collision_thickness", 0.22))
	var rope_segs: int = maxi(3, int(opts.get("rope_segments", 5)))

	var xfs_plinth: Array[Transform3D] = []
	var xfs_posts: Array[Transform3D] = []
	var xfs_caps: Array[Transform3D] = []
	var xfs_ropes: Array[Transform3D] = []

	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var is_end := (i == 0 or i == pts.size() - 1)
		if not (skip_endpoints and is_end):
			if mat_plinth != null:
				xfs_plinth.append(_box_xf(p + Vector3(0.0, 0.13, 0.0), Vector3(post_r * 4.2, 0.28, post_r * 4.2)))
			xfs_posts.append(_cyl_xf(p + Vector3(0.0, top_h * 0.55, 0.0), post_r, top_h * 1.12))
			xfs_caps.append(_cyl_xf(p + Vector3(0.0, top_h * 1.11, 0.0), post_r * 1.18, 0.055))
			# Anillas metálicas de anclaje en la cuerda superior e inferior
			xfs_caps.append(_cyl_xf(p + Vector3(0.0, top_h, 0.0), post_r * 1.14, 0.04))
			xfs_caps.append(_cyl_xf(p + Vector3(0.0, mid_h, 0.0), post_r * 1.12, 0.036))
		if i > 0:
			var a: Vector3 = pts[i - 1]
			var seg_len := a.distance_to(p)
			if seg_len < 0.08:
				continue
			var seg_sag := minf(sag, seg_len * 0.030)
			_append_catenary_xfs(xfs_ropes, a + Vector3(0.0, top_h, 0.0), p + Vector3(0.0, top_h, 0.0), seg_sag, 0.032, rope_segs)
			_append_catenary_xfs(xfs_ropes, a + Vector3(0.0, mid_h, 0.0), p + Vector3(0.0, mid_h, 0.0), seg_sag * 0.82, 0.027, rope_segs)
			if add_collision:
				_add_segment_collider(run, "RailCol_%d" % i, a, p, col_thickness, col_height)

	if mat_plinth != null and not xfs_plinth.is_empty():
		_emit_box_mm(run, "MM_Plinths", xfs_plinth, mat_plinth, true)
	if not xfs_posts.is_empty():
		_emit_cyl_mm(run, "MM_Posts", xfs_posts, mat_post, 8, true)
	if not xfs_caps.is_empty():
		_emit_cyl_mm(run, "MM_Caps", xfs_caps, mat_cap, 8, false)
	if not xfs_ropes.is_empty():
		_emit_cyl_mm(run, "MM_Ropes", xfs_ropes, mat_rope, 6, false)
	return run

static func _add_segment_collider(parent: Node3D, col_name: String, a: Vector3, b: Vector3, thickness: float, height: float) -> void:
	var seg := b - a
	var length := seg.length()
	if length < 0.12:
		return
	var sb := StaticBody3D.new()
	sb.name = col_name
	parent.add_child(sb)
	var mid := (a + b) * 0.5 + Vector3(0.0, height * 0.45, 0.0)
	var dir_h := Vector3(seg.x, 0.0, seg.z)
	if dir_h.length_squared() > 0.0001:
		sb.look_at_from_position(mid, mid + dir_h.normalized(), Vector3.UP)
	else:
		sb.position = mid
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(thickness, height, length + 0.12)
	cs.shape = box
	sb.add_child(cs)

static func _box_xf(pos: Vector3, sz: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(sz), pos)

static func _cyl_xf(pos: Vector3, r: float, h: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(r * 2.0, h, r * 2.0)), pos)

static func _append_catenary_xfs(xfs: Array[Transform3D], a: Vector3, b: Vector3, sag: float, radius: float, segs: int) -> void:
	for si in range(segs):
		var t0 := float(si) / float(segs)
		var t1 := float(si + 1) / float(segs)
		var p0 := a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1 := a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		var seg := p1 - p0
		var slen := seg.length()
		if slen < 0.02:
			continue
		var up := seg.normalized()
		var ref := Vector3.RIGHT if absf(up.x) < 0.85 else Vector3.FORWARD
		var x_ax := ref.cross(up).normalized()
		var z_ax := x_ax.cross(up).normalized()
		var bas := Basis(x_ax * (radius * 2.0), up * (slen + radius * 0.8), z_ax * (radius * 2.0))
		xfs.append(Transform3D(bas, (p0 + p1) * 0.5))

static func _emit_box_mm(parent: Node3D, mm_name: String, xfs: Array[Transform3D], mat: Material, shadows: bool) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

static func _emit_cyl_mm(parent: Node3D, mm_name: String, xfs: Array[Transform3D], mat: Material, radial_segs: int, shadows: bool) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 1.0
	cm.radial_segments = radial_segs
	cm.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
