class_name TravelParty
extends Node2D
## Renders and animates the party walking in a 2.5D depth band (not platforming)
## with grounded contact shadows, environmental integration shader, desynced animations,
## and live formation / torch / speed reactions.

@export var integration_shader: Shader = null

var members: Array[Dictionary] = []
var actor_nodes: Dictionary = {} ## member_id -> {root, shadow, sprite, torch_glow, label}
var facing_dir: int = TravelTypes.Direction.OUTBOUND
var is_moving: bool = false
var is_running: bool = false
var torch_active: bool = false
var boat_mode: bool = false
var world_anchor_x: float = 0.0
var path_center_y: float = 655.0

var env_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
var wetness: float = 0.0
var darkness: float = 0.0
var rim_color: Color = Color(1.0, 0.92, 0.78, 0.35)
var torch_time: float = 0.0
static var _soft_glow_tex: Texture2D = null

static func _get_soft_glow_tex() -> Texture2D:
	if _soft_glow_tex != null:
		return _soft_glow_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.74, 0.34, 0.48), Color(1.0, 0.56, 0.22, 0.16), Color(1.0, 0.45, 0.15, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_soft_glow_tex = gt
	return _soft_glow_tex

func rebuild_party(party_specs: Array[Dictionary]) -> void:
	for child in get_children():
		child.queue_free()
	actor_nodes.clear()
	members.clear()

	if integration_shader == null:
		var sp := TravelResourceResolver.resolve_travel_asset("shaders/travel_actor_integration.gdshader")
		if ResourceLoader.exists(sp):
			integration_shader = ResourceLoader.load(sp)

	var idx := 0
	for spec in party_specs:
		var mid := String(spec.get("id", "member_%d" % idx))
		var hero_key := TravelSpriteAdapter.canonical_hero_key(mid)
		var sf := TravelSpriteAdapter.build_hero_sprite_frames(hero_key)
		var target_h := TravelSpriteAdapter.get_target_visual_height_px(hero_key)
		var base_scale := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, "walk_e", target_h)

		var root := Node2D.new()
		root.name = "Party_%s" % mid.capitalize()
		add_child(root)

		var shadow := Polygon2D.new()
		shadow.name = "ContactShadow"
		shadow.polygon = _ellipse_points(30.0, 9.0)
		shadow.color = Color(0.03, 0.04, 0.07, 0.48)
		shadow.position = Vector2(0, 1.0)
		shadow.z_index = -1
		root.add_child(shadow)

		var glow := Sprite2D.new()
		glow.name = "TorchHalo"
		glow.texture = _get_soft_glow_tex()
		glow.scale = Vector2(1.65, 1.45)
		glow.modulate = Color(1.0, 1.0, 1.0, 0.0)
		glow.position = Vector2(8, -58)
		glow.z_index = -1
		root.add_child(glow)

		var spr := AnimatedSprite2D.new()
		spr.name = "Sprite"
		spr.sprite_frames = sf
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = TravelSpriteAdapter.compute_foot_offset(sf, "idle_e")
		spr.scale = Vector2(base_scale, base_scale)
		if integration_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = integration_shader
			spr.material = smat
		# Desynchronize idle/walk phases so the party moves organically
		spr.play("idle_e")
		if sf.get_frame_count("idle_e") > 0:
			spr.frame = (idx * 3) % sf.get_frame_count("idle_e")
		root.add_child(spr)

		members.append(spec.duplicate(true))
		actor_nodes[mid] = {
			"root": root,
			"shadow": shadow,
			"sprite": spr,
			"glow": glow,
			"hero_key": hero_key,
			"target_h": target_h,
			"base_scale": base_scale,
			"phase": float(idx) * 1.37,
			"order_idx": idx,
		}
		idx += 1

	layout_formation()

func reorder_from_rules(party_specs: Array[Dictionary]) -> void:
	if actor_nodes.size() != party_specs.size():
		rebuild_party(party_specs)
		return
	members.clear()
	for i in range(party_specs.size()):
		var spec := party_specs[i]
		members.append(spec.duplicate(true))
		var mid := String(spec.get("id", ""))
		if actor_nodes.has(mid):
			actor_nodes[mid]["order_idx"] = i
	layout_formation()

func layout_formation(env: Node = null, anchor_x: float = 0.0) -> void:
	visible = not boat_mode
	if boat_mode:
		return
	# Compact natural 2.5D depth band strictly grounded ON the sunlit path surface!
	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	var count := maxi(1, members.size())
	var y_bands := [-6.0, 5.0, 15.0]
	var x_offsets := [72.0, -4.0, -78.0]
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var idx := int(info.get("order_idx", 0))
		var root: Node2D = info["root"]
		var bx: float = x_offsets[mini(idx, x_offsets.size() - 1)] * sign_dir
		var by: float = y_bands[mini(idx, y_bands.size() - 1)]
		if count > 3 and idx >= 3:
			bx = (-95.0 - float(idx - 3) * 52.0) * sign_dir
			by = -2.0 + float(idx % 2) * 12.0
		var ground_y := path_center_y
		if env != null and env.has_method("sample_ground_y"):
			ground_y = float(env.call("sample_ground_y", anchor_x + bx))
		root.position = Vector2(bx, ground_y + by)
		root.z_index = int(20 + round(by))

func set_travel_state(p_facing: int, p_moving: bool, p_pace: int, p_torch: bool, p_boat: bool) -> void:
	var dir_changed := facing_dir != p_facing
	facing_dir = p_facing
	is_moving = p_moving
	is_running = (p_pace == TravelTypes.TravelPace.FAST)
	torch_active = p_torch
	boat_mode = p_boat
	if dir_changed or boat_mode != (not visible):
		layout_formation()
	_refresh_animations()

func apply_environment_visuals(p_tint: Color, p_wetness: float, p_darkness: float, p_rim: Color) -> void:
	env_tint = p_tint
	wetness = p_wetness
	darkness = p_darkness
	rim_color = p_rim
	_push_shader_params()

func _refresh_animations() -> void:
	var suffix := "_w" if facing_dir == TravelTypes.Direction.RETURN else "_e"
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var spr: AnimatedSprite2D = info["sprite"]
		var sf := spr.sprite_frames
		if sf == null:
			continue
		var desired := "idle" + suffix
		if is_moving:
			if torch_active and sf.has_animation("torch" + suffix) and sf.get_frame_count("torch" + suffix) > 0:
				desired = "torch" + suffix
			elif is_running and sf.has_animation("run" + suffix) and sf.get_frame_count("run" + suffix) > 0:
				desired = "run" + suffix
			elif sf.has_animation("walk" + suffix) and sf.get_frame_count("walk" + suffix) > 0:
				desired = "walk" + suffix
		if desired == "idle_w" and String(info["hero_key"]) != "cleric":
			# Idle8 faces generally towards viewer/east; subtly keep natural orientation without jarring flip
			spr.flip_h = (facing_dir == TravelTypes.Direction.RETURN)
		else:
			spr.flip_h = false
		if spr.animation != desired:
			var cur_frame := spr.frame
			spr.play(desired)
			var total := sf.get_frame_count(desired)
			if total > 0:
				spr.frame = (cur_frame + int(info["order_idx"])) % total
		var anim_scale := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, desired, float(info.get("target_h", 132.0)))
		if not is_equal_approx(spr.scale.x, anim_scale) or String(info.get("last_offset_anim", "")) != desired:
			spr.scale = Vector2(anim_scale, anim_scale)
			spr.offset = TravelSpriteAdapter.compute_foot_offset(sf, desired)
			info["last_offset_anim"] = desired
		var speed_scale := 1.0
		if is_moving:
			speed_scale = 1.25 if is_running else 0.92
		spr.speed_scale = speed_scale

func _process(dt: float) -> void:
	torch_time += dt
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var glow: Sprite2D = info["glow"]
		var shadow: Polygon2D = info["shadow"]
		var phase := float(info["phase"])
		if torch_active or darkness > 0.35:
			var flicker := 0.82 + 0.18 * sin(torch_time * 7.5 + phase)
			glow.modulate.a = flicker * (0.95 if torch_active else 0.45 * darkness)
		else:
			glow.modulate.a = 0.0
		shadow.color.a = lerpf(0.42, 0.18, clampf(darkness, 0.0, 1.0))

func _push_shader_params() -> void:
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var spr: AnimatedSprite2D = info["sprite"]
		if spr.material is ShaderMaterial:
			var mat := spr.material as ShaderMaterial
			mat.set_shader_parameter("env_tint", env_tint)
			mat.set_shader_parameter("wetness", wetness)
			mat.set_shader_parameter("darkness", darkness)
			mat.set_shader_parameter("rim_color", rim_color)
			mat.set_shader_parameter("torch_boost", 1.0 if torch_active else (0.35 if darkness > 0.5 else 0.0))

static func _ellipse_points(rx: float, ry: float, steps: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		var ang := (float(i) / float(steps)) * TAU
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts
