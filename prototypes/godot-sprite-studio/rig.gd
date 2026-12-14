extends Node2D

const Motion = preload("res://motions.gd")

var source: RefCounted
var skeleton := Skeleton2D.new()
var guides := Guides.new()
var bones: Dictionary
var rest_points: Dictionary
var limits: Dictionary
var pieces: Dictionary
var foot_outlines: Dictionary
var cloth: Polygon2D
var originals: Dictionary
var replacement := Sprite2D.new()
var prop := Sprite2D.new()
var current_source := -1
var solo := ""
var use_mesh := true

class Guides extends Node2D:
	var rig: Node2D
	var show_bones := false
	var show_anchors := false

	func _draw() -> void:
		if show_anchors:
			var feet := Vector2(rig.source.pivot) - Vector2(0, 1)
			draw_line(feet - Vector2(16, 0), feet + Vector2(16, 0), Color("ffc36e"), 2)
			if rig.current_source < 0:
				var centre: Vector2 = rig.bones.pelvis.global_position.lerp(rig.bones.torso.global_position, 0.6)
				draw_arc(to_local(centre), 7, 0, TAU, 20, Color("ffc36e"), 2, true)
		if rig.current_source >= 0:
			return
		for bone: Bone2D in rig.bones.values():
			var start := to_local(bone.global_position)
			if show_bones:
				var end := to_local(bone.to_global(Vector2.from_angle(bone.get_bone_angle()) * bone.get_length()))
				draw_line(start, end, Color("6cede1"), 2.4, true)
			if show_anchors:
				draw_circle(start, 3.4, Color("ffc36e"))

func build(data: RefCounted) -> void:
	source = data
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(skeleton)
	for spec: Array in source.profile.bones:
		var id: String = spec[0]
		var parent: Node2D = bones.get(spec[1], skeleton)
		var joint := _point(spec[2])
		var end := _point(spec[3])
		var bone := Bone2D.new()
		bone.name = id
		bone.set_autocalculate_length_and_angle(false)
		bone.set_length(joint.distance_to(end))
		bone.set_bone_angle((end - joint).angle())
		bone.position = joint - Vector2(rest_points.get(spec[1], Vector2.ZERO))
		bone.rest = bone.transform
		parent.add_child(bone)
		bones[id] = bone
		rest_points[id] = joint
		limits[id] = Vector2(deg_to_rad(spec[4]), deg_to_rad(spec[5]))
	for spec: Dictionary in source.profile.pieces:
		var bone: Bone2D = bones[spec.bone]
		var record: Dictionary = source.parts[spec.id]
		var sprite := Sprite2D.new()
		sprite.name = spec.id
		sprite.centered = false
		sprite.z_index = spec.z
		bone.add_child(sprite)
		var variants: Dictionary
		for id in record:
			var settings: Dictionary = spec.get("variants", {}).get(id, {})
			var origin := Vector2(rest_points[spec.bone])
			if settings.has("anchor"):
				origin = _point(settings.anchor)
			variants[id] = {"texture": ImageTexture.create_from_image(record[id].image),
				"offset": Vector2(record[id].position) - origin, "rotation": deg_to_rad(float(settings.get("angle", 0)))}
		pieces[spec.id] = {"node": sprite, "variants": variants}
		_set_piece(spec.id, "base")
		if spec.bone.begins_with("ankle_"):
			foot_outlines[spec.bone] = {"node": sprite, "hull": _outline(record.base.image)}
		if spec.get("cloth", false):
			cloth = Polygon2D.new()
			cloth.texture = sprite.texture
			cloth.position = sprite.offset
			cloth.z_index = sprite.z_index
			bone.add_child(cloth)
		for id in source.originals:
			if originals.has(id):
				continue
			var frames: Array[ImageTexture] = []
			for img: Image in source.originals[id]:
				frames.append(ImageTexture.create_from_image(img))
			originals[id] = frames
	replacement.centered = false
	add_child(replacement)
	prop.centered = false
	prop.z_index = 18
	add_child(prop)
	guides.rig = self
	guides.z_index = 100
	add_child(guides)

func show_pose(id: String, phase: float, method: int) -> void:
	current_source = -1
	if method == 0 and originals.has(id):
		current_source = Motion.original_index(phase, originals[id].size(), Motion.CLIPS[id][3])
	elif method == 2:
		current_source = source.correction(id, phase, Motion.CLIPS[id][3])
	replacement.visible = current_source >= 0
	skeleton.visible = method != 0 and not replacement.visible
	prop.hide()
	if replacement.visible:
		replacement.texture = originals[id][current_source]
	elif skeleton.visible:
		var state := Motion.sample(id, phase)
		apply_motion(state, method == 2)
		if prop.texture != null and id in Motion.PROP_CLIPS and solo.is_empty():
			var hand: Bone2D = bones.hand_near
			prop.position = to_local(hand.to_global(Vector2(5, 6)))
			prop.rotation = hand.global_rotation - global_rotation
			prop.show()
	guides.queue_redraw()

func apply_motion(state: Dictionary, hybrid: bool) -> void:
	for id in bones:
		var bone: Bone2D = bones[id]
		bone.apply_rest()
		_set_angle(id, deg_to_rad(float(state.angles.get(id, 0.0))))
	bones.pelvis.position += state.root
	_solve_leg("near", state.near)
	_solve_leg("far", state.far)
	_align_feet(state.near, state.far)
	_set_piece("mano_cercana", state.variant if hybrid else "base")
	for id in pieces:
		pieces[id].node.visible = solo.is_empty() or solo == id
	if cloth != null:
		cloth.visible = hybrid and use_mesh and (solo.is_empty() or solo == "faldones")
		if cloth.visible:
			pieces.faldones.node.hide()
			_deform_cloth(clampf(state.cloth, -8.0, 8.0))

func _solve_leg(side: String, ankle: Vector2) -> void:
	var upper_id := "thigh_" + side
	var lower_id := "shin_" + side
	var upper: Bone2D = bones[upper_id]
	var lower: Bone2D = bones[lower_id]
	var parent := upper.get_parent() as Node2D
	var vector := parent.to_local(to_global(ankle)) - upper.position
	var a := upper.get_length()
	var b := lower.get_length()
	var distance := clampf(vector.length(), absf(a - b) + 0.1, a + b - 0.1)
	var bend := acos(clampf((a * a + distance * distance - b * b) / (2 * a * distance), -1.0, 1.0))
	var goal := Vector2.from_angle(vector.angle()) * distance
	_set_angle(upper_id, wrapf(vector.angle() + bend - upper.get_bone_angle(), -PI, PI))
	var lower_vector := (goal - lower.position.rotated(upper.rotation)).rotated(-upper.rotation)
	_set_angle(lower_id, wrapf(lower_vector.angle() - lower.get_bone_angle(), -PI, PI))

func _align_feet(near_target: Vector2, far_target: Vector2) -> void:
	var near: Bone2D = bones.ankle_near
	var far: Bone2D = bones.ankle_far
	var near_pitch := deg_to_rad(-12.0 + clampf((441.0 - near_target.y) * 0.62, 0.0, 46.0))
	var far_pitch := deg_to_rad(-6.0 + clampf((439.0 - far_target.y) * 0.62, 0.0, 46.0))
	_set_angle("ankle_near", wrapf(near_pitch - near.get_parent().global_rotation + global_rotation, -PI, PI))
	_set_angle("ankle_far", wrapf(far_pitch - far.get_parent().global_rotation + global_rotation, -PI, PI))
	var sole := maxf(_bottom(foot_outlines.ankle_near), _bottom(foot_outlines.ankle_far))
	var floor_y: float = source.size.y - 3.0
	var planted := near_target.y >= 440.0 or far_target.y >= 438.0
	if planted or sole > floor_y:
		bones.pelvis.position.y += clampf(floor_y - sole, -20.0, 20.0)

func _bottom(foot: Dictionary) -> float:
	var sprite: Sprite2D = foot.node
	var local := global_transform.affine_inverse() * sprite.global_transform
	var height := -INF
	for point: Vector2 in foot.hull:
		height = maxf(height, (local * (point + sprite.offset)).y)
	return height

static func _outline(image: Image) -> PackedVector2Array:
	var pixels := PackedVector2Array()
	for y in image.get_height():
		var first := -1
		var last := -1
		for x in image.get_width():
			if image.get_pixel(x, y).a8 >= 24:
				if first < 0:
					first = x
				last = x
		if first >= 0:
			pixels.append(Vector2(first, y))
			pixels.append(Vector2(last, y))
	return Geometry2D.convex_hull(pixels)

func _set_angle(id: String, angle: float) -> void:
	var range_rad: Vector2 = limits[id]
	bones[id].rotation = clampf(angle, range_rad.x, range_rad.y)

func _set_piece(id: String, variant: String) -> void:
	var piece: Dictionary = pieces[id]
	var data: Dictionary = piece.variants[variant]
	piece.node.texture = data.texture
	piece.node.offset = data.offset
	piece.node.rotation = data.rotation

func _deform_cloth(displacement: float) -> void:
	var size := cloth.texture.get_size()
	var half := size.y * 0.57
	cloth.uv = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, half), size, Vector2(0, size.y), Vector2(0, half)])
	cloth.polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x + displacement * 0.28, half),
		Vector2(size.x + displacement, size.y), Vector2(displacement, size.y), Vector2(displacement * 0.28, half)])
	cloth.polygons = [PackedInt32Array([0, 1, 2, 5]), PackedInt32Array([5, 2, 3, 4])]

static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])
