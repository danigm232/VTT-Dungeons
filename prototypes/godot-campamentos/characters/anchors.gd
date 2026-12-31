extends RefCounted
const Registry = preload("res://characters/registry.gd")
static var _bounds: Dictionary = {}
static var _head_centers: Dictionary = {}
static var _profiles: Dictionary = {}

static func silhouette_profile(texture: Texture2D) -> Dictionary:
	if texture == null:
		return {"bounds": Rect2(0, 0, 1, 1), "aspect": 0.58, "slices": []}
	var key := texture.get_instance_id()
	if _profiles.has(key):
		return _profiles[key]
	var image := texture.get_image()
	var tw := maxi(1, texture.get_width())
	var th := maxi(1, texture.get_height())
	var used := image.get_used_rect() if image else Rect2i(0, 0, tw, th)
	if used.size.x < 1 or used.size.y < 1:
		used = Rect2i(0, 0, tw, th)
	var b := Rect2(Vector2(used.position) / Vector2(tw, th), Vector2(used.size) / Vector2(tw, th))
	var aspect := clampf(float(used.size.x) / float(maxi(1, used.size.y)), 0.28, 2.8)
	var slices: Array = []
	var bands := 8
	if image:
		var step_x := maxi(1, int(used.size.x / 48.0))
		var step_y := maxi(1, int(used.size.y / 64.0))
		for bi in range(bands):
			var y0 := used.position.y + int(float(bi) / float(bands) * float(used.size.y))
			var y1 := used.position.y + int(float(bi + 1) / float(bands) * float(used.size.y))
			var min_x := used.end.x
			var max_x := used.position.x
			var sum_x := 0.0
			var w_sum := 0.0
			for y in range(y0, maxi(y0 + 1, y1), step_y):
				if y >= th: break
				for x in range(used.position.x, used.end.x, step_x):
					if x >= tw: break
					var a := image.get_pixel(x, y).a
					if a > 0.16:
						if x < min_x: min_x = x
						if x > max_x: max_x = x
						sum_x += float(x - used.position.x) / float(maxi(1, used.size.x)) * a
						w_sum += a
			if w_sum > 0.01 and max_x >= min_x:
				var mn := float(min_x - used.position.x) / float(maxi(1, used.size.x))
				var mx := float(max_x - used.position.x) / float(maxi(1, used.size.x))
				slices.append({
					"min_x": mn,
					"max_x": mx,
					"center_x": sum_x / w_sum,
					"half_w": maxf(0.08, (mx - mn) * 0.5),
				})
			else:
				slices.append({"min_x": 0.25, "max_x": 0.75, "center_x": 0.5, "half_w": 0.25})
	else:
		for _bi in range(bands):
			slices.append({"min_x": 0.25, "max_x": 0.75, "center_x": 0.5, "half_w": 0.25})
	var prof := {"bounds": b, "aspect": aspect, "slices": slices}
	_profiles[key] = prof
	_bounds[key] = b
	return prof

static func slice_at(texture: Texture2D, uv_y: float) -> Dictionary:
	var prof := silhouette_profile(texture)
	var slices: Array = prof.slices
	if slices.is_empty():
		return {"min_x": 0.25, "max_x": 0.75, "center_x": 0.5, "half_w": 0.25}
	var f := clampf(uv_y, 0.0, 0.999) * float(slices.size() - 1)
	var i0 := int(floor(f))
	var i1 := mini(slices.size() - 1, i0 + 1)
	var t := f - float(i0)
	var a: Dictionary = slices[i0]
	var b: Dictionary = slices[i1]
	return {
		"min_x": lerpf(float(a.min_x), float(b.min_x), t),
		"max_x": lerpf(float(a.max_x), float(b.max_x), t),
		"center_x": lerpf(float(a.center_x), float(b.center_x), t),
		"half_w": lerpf(float(a.half_w), float(b.half_w), t),
	}

static func head_center(texture: Texture2D) -> Vector2:
	if texture == null: return Vector2(0.5, 0.12)
	var id := texture.get_instance_id()
	if not _head_centers.has(id):
		var sl := slice_at(texture, 0.10)
		_head_centers[id] = Vector2(float(sl.center_x), 0.12)
	return _head_centers[id]

static func smart_head_uv(body: Node3D, definition: Dictionary, overrides: Dictionary = {}) -> Vector2:
	var pts := points(body, definition, overrides)
	var declared: Array = pts.get("head", [0.5, 0.12])
	var hx := float(declared[0])
	var hy := float(declared[1])
	var texture: Texture2D = body.sprite.texture if (body and body.get("sprite")) else null
	if texture == null:
		return Vector2(hx, hy)
	var prof := silhouette_profile(texture)
	var anatomy := str(definition.get("anatomy", "humanoid-tall"))
	# Horizontal / lying pose for a humanoid (prone, unconscious, defeated): head is at one end, not top-center!
	if anatomy.begins_with("humanoid") and float(prof.aspect) > 1.25:
		var left_sl := slice_at(texture, 0.42)
		var head_x := lerpf(float(left_sl.min_x), float(left_sl.max_x), 0.22)
		return Vector2(clampf(head_x, 0.10, 0.90), 0.42)
	# For standing humanoids/fungal/reptilian/winged, align X to real opaque pixel centroid at declared head.y
	if anatomy.begins_with("humanoid") or anatomy in ["fungal-biped", "reptilian-small", "reptilian-winged-small", "winged", "cephalopod", "winged-insect"]:
		var sl := slice_at(texture, hy)
		hx = clampf(float(sl.center_x), 0.15, 0.85)
	return Vector2(hx, hy)

static func body_metrics(body: Node3D) -> Dictionary:
	if body == null or not is_instance_valid(body):
		return {"feet": Vector3.ZERO, "center": Vector3.UP * 0.9, "height": 1.65, "half_width": 0.42, "aspect": 0.55, "lying": false}
	var feet := body.global_position
	if body.get_meta("pleamar_npc", false):
		var hm := float(body.get_meta("height_meters", 1.8))
		return {"feet": feet, "center": feet + Vector3.UP * hm * 0.45, "height": hm, "half_width": hm * 0.42, "aspect": 0.85, "lying": false}
	var sprite: Sprite3D = body.get("sprite")
	var h: float = float(body.get("target_height")) if body.get("target_height") != null else 1.65
	if sprite == null or sprite.texture == null:
		return {"feet": feet, "center": feet + Vector3.UP * h * 0.55, "height": h, "half_width": h * 0.26, "aspect": 0.55, "lying": false}
	var prof := silhouette_profile(sprite.texture)
	var b: Rect2 = prof.bounds
	var full_w := float(sprite.texture.get_width()) * sprite.pixel_size * absf(sprite.scale.x)
	var full_h := float(sprite.texture.get_height()) * sprite.pixel_size * absf(sprite.scale.y)
	var drawn_w := maxf(0.32, full_w * b.size.x)
	var drawn_h := maxf(0.35, full_h * b.size.y)
	var lying := float(prof.aspect) > 1.25 and drawn_h < h * 0.65
	var center := feet + Vector3.UP * (drawn_h * 0.54)
	return {
		"feet": feet,
		"center": center,
		"height": drawn_h,
		"half_width": drawn_w * 0.5,
		"aspect": float(prof.aspect),
		"lying": lying,
	}

static func frame_key(body: Node3D) -> String:
	var direction: String = preload("res://sprites/sprite_facing.gd").view_direction(body, str(body.facing_dir))
	return str(body.current_anim) + ":" + direction + ":" + str(body.anim_frame_idx)

static func frame_bounds(texture: Texture2D) -> Rect2:
	if texture == null: return Rect2(0, 0, 1, 1)
	var key := texture.get_instance_id()
	if not _bounds.has(key):
		return silhouette_profile(texture).bounds
	return _bounds[key]

static func points(body: Node3D, definition: Dictionary, overrides: Dictionary = {}) -> Dictionary:
	var anatomy: Dictionary = Registry.data().get("anatomies", {}).get(definition.get("anatomy", "humanoid-tall"), {})
	var result: Dictionary = anatomy.get("anchors", {}).duplicate(true)
	if result.has("head") and str(definition.get("anatomy", "")).begins_with("humanoid"):
		var head := head_center(body.sprite.texture)
		result.head[0] = head.x
		for center_anchor in ["neck", "torso", "back", "waist", "hip"]:
			if result.has(center_anchor): result[center_anchor][0] = head.x
	var direction: String = preload("res://sprites/sprite_facing.gd").view_direction(body, str(body.facing_dir))
	var dirs: Array = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
	var angle: float = maxi(0, dirs.find(direction)) * PI / 4.0
	if str(definition.get("anatomy", "")).begins_with("humanoid") or definition.get("anatomy", "") == "winged":
		for anchor in result:
			if str(anchor).ends_with("_left") or str(anchor).ends_with("_right"):
				result[anchor][0] = 0.5 - (float(result[anchor][0]) - 0.5) * sin(angle)
	var key := frame_key(body)
	for correction in [definition.get("frameOverrides", {}).get(key, {}), overrides.get(key, {})]:
		for anchor in correction: result[anchor] = correction[anchor]
	return result

static func plane(body: Node3D) -> Basis:
	var camera := body.get_viewport().get_camera_3d()
	var up: Vector3 = body.sprite.global_basis.y.normalized()
	var forward := camera.global_basis.z if camera else Vector3.BACK
	var right: Vector3 = up.cross(forward).normalized()
	if right.length_squared() < 0.01: right = Vector3.RIGHT
	return Basis(right, up, right.cross(up).normalized())

static func local_point(body: Node3D, uv: Vector2, depth: float = 0.0) -> Vector3:
	var texture: Texture2D = body.sprite.texture
	if texture == null: return Vector3.ZERO
	var bounds := frame_bounds(texture)
	var pixel := bounds.position + bounds.size * uv
	if body.sprite.flip_h: pixel.x = 1.0 - pixel.x
	var width: float = texture.get_width() * body.sprite.pixel_size * body.sprite.scale.x
	var height: float = texture.get_height() * body.sprite.pixel_size * body.sprite.scale.y
	var basis := plane(body)
	var sprite_pos: Vector3 = body.sprite.global_position
	var off: Vector2 = body.sprite.offset * body.sprite.pixel_size
	if off.length_squared() > 0.000001:
		sprite_pos += basis.x * (off.x * (-1.0 if body.sprite.flip_h else 1.0)) + basis.y * (-off.y)
	var global_p: Vector3 = sprite_pos + basis.x * ((pixel.x - 0.5) * width) + basis.y * ((0.5 - pixel.y) * height) + basis.z * depth
	return body.to_local(global_p)

static func resolved(body: Node3D, definition: Dictionary, overrides: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	var declared := points(body, definition, overrides)
	for key in declared: result[key] = local_point(body, Vector2(declared[key][0], declared[key][1]))
	return result
