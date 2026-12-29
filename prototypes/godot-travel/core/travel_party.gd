class_name TravelParty
extends Node2D
## V3 Party Renderer & Biomechanical Animator:
## Grounded 2.5D depth band strictly anchored onto `sample_ground_y(x)` with slope-aligned
## contact shadows + sun-projected directional cast shadows, smooth idle<->walk transitions,
## clamped animation speed under time compression, slope/stair posture tilt, localized canopy shade
## & warm lantern/campfire/torch 2D lighting, and organic party reactions.

# Mantener sitio para el escudo sin penalizar el adelantamiento manual a pie.
const WALK_SPACING := 90.0
const LARGE_GROUP_SPACING := 72.0

@export var integration_shader: Shader = null

var members: Array[Dictionary] = []
var actor_nodes: Dictionary = {} ## member_id -> {root, shadow, cast_shadow, sprite, torch_glow, torch_light, ...}
var facing_dir: int = TravelTypes.Direction.OUTBOUND
var is_moving: bool = false
var is_running: bool = false
var torch_active: bool = false
var boat_mode: bool = false
var world_anchor_x: float = 0.0
var path_center_y: float = 655.0
var playback_speed: float = 1.0

var env_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
var wetness: float = 0.0
var darkness: float = 0.0
var rim_color: Color = Color(1.0, 0.92, 0.78, 1.0)
var rim_strength: float = 0.0
var light_dir_x: float = 0.0
var shadow_skew_x: float = 0.2
var shadow_alpha: float = 0.44
var storm_flash: float = 0.0
var torch_time: float = 0.0
var _move_blend: float = 0.0
var _reaction_timer: float = 0.0
var _reaction_kind: String = ""
var _last_env: Node = null

static var _soft_glow_tex: Texture2D = null
static var _light_falloff_tex: Texture2D = null

static func _get_soft_glow_tex() -> Texture2D:
	if _soft_glow_tex != null:
		return _soft_glow_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.74, 0.34, 0.44), Color(1.0, 0.56, 0.22, 0.14), Color(1.0, 0.45, 0.15, 0.0)])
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

static func _get_light_falloff_tex() -> Texture2D:
	if _light_falloff_tex != null:
		return _light_falloff_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.92, 0.78, 0.42), Color(1.0, 0.85, 0.65, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	_light_falloff_tex = gt
	return _light_falloff_tex

func rebuild_party(party_specs: Array[Dictionary]) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	actor_nodes.clear()
	members.clear()

	if integration_shader == null:
		var sp := TravelResourceResolver.resolve_travel_asset("shaders/travel_actor_integration.gdshader")
		if ResourceLoader.exists(sp):
			integration_shader = ResourceLoader.load(sp)

	var idx := 0
	var cadence_variants := [1.02, 0.96, 1.07, 0.99, 1.04, 0.94]
	var companion_tints := [
		Color(1.0, 1.0, 1.0),
		Color(0.92, 0.98, 1.0),
		Color(1.0, 0.95, 0.88),
		Color(0.94, 0.96, 1.0),
	]
	for spec in party_specs:
		var mid := String(spec.get("id", "member_%d" % idx))
		var sprite_hint := String(spec.get("sprite_id", mid))
		var hero_key := TravelSpriteAdapter.canonical_hero_key(sprite_hint)
		var sf: SpriteFrames = null
		var target_h := 132.0
		var is_creature_sprite := sprite_hint.begins_with("sw-") and sprite_hint not in ["sw-mia", "sw-mike", "sw-maria"]
		if is_creature_sprite:
			sf = TravelSpriteAdapter.build_creature_sprite_frames(sprite_hint)
			target_h = 108.0 if sprite_hint.contains("kobold") else 124.0
		else:
			if hero_key not in ["cleric", "wizard", "rogue"]:
				var fallbacks := ["cleric", "wizard", "rogue"]
				hero_key = fallbacks[idx % fallbacks.size()]
			sf = TravelSpriteAdapter.ground_frames(hero_key)
			target_h = TravelSpriteAdapter.get_target_visual_height_px(hero_key)
		var init_anim := "walk_e" if sf.has_animation("walk_e") else ("idle_e" if sf.has_animation("idle_e") else "idle")
		var base_scale := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, init_anim, target_h)

		var root := Node2D.new()
		root.name = "Party_%s" % mid.capitalize()
		add_child(root)

		# Directional projected sun shadow (elongates at dawn/sunset, softens in overcast/night)
		var cast_shadow := Polygon2D.new()
		cast_shadow.name = "CastShadow"
		cast_shadow.polygon = _ellipse_points(38.0, 8.5)
		cast_shadow.color = Color(0.04, 0.06, 0.11, 0.24)
		cast_shadow.position = Vector2(8.0, 2.0)
		cast_shadow.z_index = -2
		root.add_child(cast_shadow)

		# Grounded tight foot-contact ambient occlusion shadow
		var shadow := Polygon2D.new()
		shadow.name = "ContactShadow"
		shadow.polygon = _ellipse_points(28.0, 8.0)
		shadow.color = Color(0.03, 0.04, 0.07, 0.48)
		shadow.position = Vector2(0, 1.0)
		shadow.z_index = -1
		root.add_child(shadow)

		# Discrete warm halo + real functional PointLight2D for vanguard torch at night/caves
		var glow := Sprite2D.new()
		glow.name = "TorchHalo"
		glow.texture = _get_soft_glow_tex()
		glow.scale = Vector2(1.45, 1.30)
		glow.modulate = Color(1.0, 1.0, 1.0, 0.0)
		glow.position = Vector2(10, -58)
		glow.z_index = -1
		root.add_child(glow)

		var torch_light: PointLight2D = null
		if idx == 0:
			torch_light = PointLight2D.new()
			torch_light.name = "PartyTorchLight2D"
			torch_light.texture = _get_light_falloff_tex()
			torch_light.texture_scale = 2.6
			torch_light.color = Color("#ff9c42")
			torch_light.energy = 0.0
			torch_light.position = Vector2(12, -56)
			torch_light.blend_mode = Light2D.BLEND_MODE_ADD
			root.add_child(torch_light)

		var spr := AnimatedSprite2D.new()
		spr.name = "Sprite"
		spr.sprite_frames = sf
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if is_creature_sprite else CanvasItem.TEXTURE_FILTER_LINEAR
		spr.centered = true
		var idle_name := "idle_e" if sf.has_animation("idle_e") else init_anim
		spr.offset = TravelSpriteAdapter.compute_foot_offset(sf, idle_name)
		spr.scale = Vector2.ONE * TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, idle_name, target_h)
		if idx >= 3 and not is_creature_sprite:
			spr.self_modulate = companion_tints[idx % companion_tints.size()]
		if integration_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = integration_shader
			spr.material = smat
		# Desynchronize animation phases organically across party members
		spr.play(idle_name)
		if sf.get_frame_count(idle_name) > 0:
			spr.frame = (idx * 3) % sf.get_frame_count(idle_name)
		root.add_child(spr)

		members.append(spec.duplicate(true))
		actor_nodes[mid] = {
			"root": root,
			"shadow": shadow,
			"cast_shadow": cast_shadow,
			"sprite": spr,
			"glow": glow,
			"torch_light": torch_light,
			"hero_key": hero_key,
			"is_creature_sprite": is_creature_sprite,
			"target_h": target_h,
			"base_scale": base_scale,
			"phase": float(idx) * 1.63,
			"cadence": float(cadence_variants[idx % cadence_variants.size()]),
			"order_idx": idx,
			"last_offset_anim": "",
			"world_x": world_anchor_x,
			"lane_y": 0.0,
			"slope": 0.0,
			"facing_dir": facing_dir,
			"is_moving": false,
			"move_blend": 0.0,
		}
		idx += 1

	layout_formation(_last_env, world_anchor_x)
	_refresh_animations()

func reorder_from_rules(party_specs: Array[Dictionary]) -> void:
	var same_set := actor_nodes.size() == party_specs.size()
	if same_set:
		for spec in party_specs:
			if not actor_nodes.has(String(spec.get("id", ""))):
				same_set = false
				break
	if not same_set:
		rebuild_party(party_specs)
		return
	members.clear()
	for i in range(party_specs.size()):
		var spec := party_specs[i]
		members.append(spec.duplicate(true))
		var mid := String(spec.get("id", ""))
		if actor_nodes.has(mid):
			actor_nodes[mid]["order_idx"] = i
	layout_formation(_last_env, world_anchor_x)

func apply_actor_world_states(actor_states: Dictionary, env: Node, group_centroid_x: float) -> void:
	if env != null:
		_last_env = env
	world_anchor_x = group_centroid_x
	visible = not boat_mode
	if boat_mode:
		return
	var any_moving := false
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var st: Dictionary = actor_states.get(mid, {})
		if st.is_empty():
			continue
		var wx := float(st.get("world_x", group_centroid_x))
		var ly := float(st.get("lane_y", 0.0))
		var ground_y := path_center_y
		var slope := 0.0
		if _last_env != null and _last_env.has_method("sample_ground_y"):
			ground_y = float(_last_env.call("sample_ground_y", wx))
		if _last_env != null and _last_env.has_method("sample_ground_slope"):
			slope = float(_last_env.call("sample_ground_slope", wx))
		var displacement := Vector2(wx - float(info.world_x), ly - float(info.lane_y))
		info["world_x"] = wx
		info["lane_y"] = ly
		info["slope"] = slope
		info["facing_dir"] = int(st.get("facing", facing_dir))
		info["is_moving"] = bool(st.get("is_moving", false))
		info["running"] = bool(st.get("running",false))
		# La animación consume la distancia una sola vez, incluso si hay dos
		# sincronizaciones de cámara en el mismo fotograma.
		if not info.is_creature_sprite and info.is_moving:
			info["step_px"] = displacement.length()
		if bool(info["is_moving"]):
			any_moving = true
		var root: Node2D = info["root"]
		root.position = Vector2(wx - group_centroid_x, ground_y + ly)
		root.z_index = int(20 + round(ly))
		var sh: Polygon2D = info["shadow"]
		if sh:
			sh.rotation = clampf(atan(slope), -0.32, 0.32)
		var csh: Polygon2D = info.get("cast_shadow")
		if csh:
			csh.rotation = clampf(atan(slope), -0.32, 0.32)
			csh.position = Vector2(shadow_skew_x * 26.0, 2.0 + shadow_skew_x * slope * 18.0)
			csh.scale = Vector2(1.0 + absf(shadow_skew_x) * 0.55, 1.0)
	is_moving = any_moving
	_refresh_animations()

func trigger_reaction(kind: String, duration_s: float = 1.6) -> void:
	_reaction_kind = kind
	_reaction_timer = duration_s

func layout_formation(env: Node = null, anchor_x: float = 0.0) -> void:
	if env != null:
		_last_env = env
	world_anchor_x = anchor_x
	visible = not boat_mode
	if boat_mode:
		return
	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	var count := maxi(1, members.size())
	var y_bands := [-5.0, 5.0, 14.0]
	var spacing := WALK_SPACING if count <= 4 else LARGE_GROUP_SPACING
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var idx := int(info.get("order_idx", 0))
		var root: Node2D = info["root"]
		info.erase("grounded")
		info.erase("step_px")
		var bx := (0.5 * (count - 1) - idx) * spacing * sign_dir
		var by: float = y_bands[mini(idx, y_bands.size() - 1)]
		if count > 3 and idx >= 3:
			# Alternar las bandas de profundidad también para los acompañantes.
			by = -2.0 + float(idx % 2) * 12.0
		var wx := anchor_x + bx
		var ground_y := path_center_y
		var slope := 0.0
		if _last_env != null and _last_env.has_method("sample_ground_y"):
			ground_y = float(_last_env.call("sample_ground_y", wx))
		if _last_env != null and _last_env.has_method("sample_ground_slope"):
			slope = float(_last_env.call("sample_ground_slope", wx))
		info["world_x"] = wx
		info["slope"] = slope
		root.position = Vector2(bx, ground_y + by)
		root.z_index = int(20 + round(by))

		# Align contact & cast shadows cleanly to terrain slope
		var sh: Polygon2D = info["shadow"]
		if sh:
			sh.rotation = clampf(atan(slope), -0.32, 0.32)
		var csh: Polygon2D = info.get("cast_shadow")
		if csh:
			csh.rotation = clampf(atan(slope), -0.32, 0.32)
			csh.position = Vector2(shadow_skew_x * 26.0, 2.0 + shadow_skew_x * slope * 18.0)
			csh.scale = Vector2(1.0 + absf(shadow_skew_x) * 0.55, 1.0)

func set_travel_state(p_facing: int, p_moving: bool, p_pace: int, p_torch: bool, p_boat: bool, p_speed_mult: float = 1.0) -> void:
	var dir_changed := facing_dir != p_facing
	facing_dir = p_facing
	is_moving = p_moving
	is_running = (p_pace == TravelTypes.TravelPace.FAST)
	torch_active = p_torch
	boat_mode = p_boat
	playback_speed = p_speed_mult
	if dir_changed or boat_mode != (not visible):
		layout_formation(_last_env, world_anchor_x)
	_refresh_animations()

func apply_environment_visuals(p_tint: Color, p_wetness: float, p_darkness: float, p_rim: Color, extras: Dictionary = {}) -> void:
	env_tint = p_tint
	wetness = p_wetness
	darkness = p_darkness
	rim_color = p_rim
	rim_strength = float(extras.get("rim_strength", 0.0))
	light_dir_x = float(extras.get("light_dir_x", 0.0))
	shadow_skew_x = float(extras.get("shadow_skew_x", 0.15))
	shadow_alpha = float(extras.get("shadow_alpha", 0.44))
	storm_flash = float(extras.get("storm_flash", 0.0))
	_push_shader_params()

func _refresh_animations() -> void:
	# Clamp visual animation speed cleanly so 4x/8x time compression NEVER looks cartoonish!
	var clamped_speed := clampf(1.0 + (playback_speed - 1.0) * 0.24, 0.82, 1.55)
	if is_running:
		clamped_speed = minf(1.68, clamped_speed * 1.12)
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var spr: AnimatedSprite2D = info["sprite"]
		var sf := spr.sprite_frames
		if sf == null:
			continue
		var actor_dir := int(info.get("facing_dir", facing_dir))
		var actor_moving := bool(info.get("is_moving", is_moving))
		var suffix := "_w" if actor_dir == TravelTypes.Direction.RETURN else "_e"
		var desired := "idle" + suffix if sf.has_animation("idle" + suffix) else ("idle" if sf.has_animation("idle") else "idle_e")
		if actor_moving:
			if torch_active and sf.has_animation("torch" + suffix) and sf.get_frame_count("torch" + suffix) > 0:
				desired = "torch" + suffix
			elif (is_running or info.get("running",false)) and sf.has_animation("run" + suffix) and sf.get_frame_count("run" + suffix) > 0:
				desired = "run" + suffix
			elif sf.has_animation("walk" + suffix) and sf.get_frame_count("walk" + suffix) > 0:
				desired = "walk" + suffix
			elif sf.has_animation("walk") and sf.get_frame_count("walk") > 0:
				desired = "walk"
		if bool(info.get("is_creature_sprite", false)):
			spr.flip_h = (actor_dir == TravelTypes.Direction.RETURN)
		var changed := spr.animation != desired
		if changed:
			# Keep the supporting foot through brief stops, turns and changes of pace.
			var phase := (spr.frame + spr.frame_progress) / maxf(1, sf.get_frame_count(spr.animation))
			if String(spr.animation).begins_with("walk") or String(spr.animation).begins_with("run"):
				info.stride_phase = phase
			if desired.begins_with("walk") or desired.begins_with("run"):
				phase = float(info.get("stride_phase", fposmod(float(info.order_idx)*.29, 1.0)))
			spr.play(desired)
			var next_frame := phase * sf.get_frame_count(desired)
			spr.set_frame_and_progress(floori(next_frame), fposmod(next_frame, 1.0))
		var stride := desired.begins_with("walk") or desired.begins_with("run")
		if stride and info.has("step_px"):
			var distance := float(info.step_px)
			info.erase("step_px")
			# Conservar el apoyo en el cambio de fila y no reproducir teletransportes.
			if not changed and distance > 0.0 and distance < float(info.target_h):
				var cycle_px := clampf(float(info.target_h) * 0.36, 34.0, 44.0) * (1.32 if desired.begins_with("run") else 1.0)
				var count := sf.get_frame_count(desired)
				var advance := distance / cycle_px * count * clamped_speed / maxf(playback_speed, 1.0)
				var next := fposmod(spr.frame + spr.frame_progress + advance, count)
				spr.set_frame_and_progress(floori(next), fposmod(next, 1.0))
			info["grounded"] = true
		elif not stride:
			info.erase("step_px")
			info.erase("grounded")
		var slope_abs := absf(float(info.get("slope", 0.0)))
		var slope_cadence := 0.88 if slope_abs > 0.12 else 1.0
		spr.speed_scale = clamped_speed * float(info.get("cadence", 1.0)) * slope_cadence if actor_moving else 1.0

		if info.get("grounded", false):
			spr.speed_scale = 0.0

		if String(info.get("last_offset_anim", "")) != desired:
			spr.scale = Vector2.ONE * TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, desired, float(info.target_h))
			spr.offset = TravelSpriteAdapter.compute_foot_offset(sf, desired)
			if not info.is_creature_sprite:
				spr.flip_h = TravelSpriteAdapter.mirrored(sf, desired)
				if spr.material is ShaderMaterial:
					# Local sprite coordinates stay constant as an atlas advances through cells.
					var size := sf.get_frame_texture(desired, 0).get_size()
					var top_left := spr.offset - size*.5
					spr.material.set_shader_parameter("actor_rect", Vector4(top_left.x, top_left.y, size.x, size.y))
			info["last_offset_anim"] = desired

func _push_shader_params() -> void:
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var spr: AnimatedSprite2D = info["sprite"]
		var wx := float(info.get("world_x", world_anchor_x))
		var shade := float(_last_env.call("sample_shade_factor", wx)) if (_last_env != null and _last_env.has_method("sample_shade_factor")) else 0.0
		var local_warm := float(_last_env.call("sample_local_warm_light", wx)) if (_last_env != null and _last_env.has_method("sample_local_warm_light")) else 0.0
		if spr.material is ShaderMaterial:
			var sm := spr.material as ShaderMaterial
			sm.set_shader_parameter("env_tint", env_tint)
			sm.set_shader_parameter("wetness", wetness)
			sm.set_shader_parameter("darkness", darkness)
			sm.set_shader_parameter("rim_color", rim_color)
			sm.set_shader_parameter("rim_strength", rim_strength)
			sm.set_shader_parameter("light_dir_x", light_dir_x)
			sm.set_shader_parameter("shade_factor", shade)
			sm.set_shader_parameter("torch_boost", 0.42 if torch_active else 0.0)
			sm.set_shader_parameter("local_warm_light", local_warm)
			sm.set_shader_parameter("storm_flash", storm_flash)
		var sh: Polygon2D = info["shadow"]
		if sh:
			sh.color.a = clampf(shadow_alpha * (1.0 - shade * 0.25) * (1.0 - darkness * 0.35), 0.16, 0.56)
		var csh: Polygon2D = info.get("cast_shadow")
		if csh:
			var cast_a := clampf((0.28 - darkness * 0.24) * (1.0 - wetness * 0.55) * (1.0 - shade * 0.65), 0.0, 0.30)
			csh.color.a = cast_a
		var glow: Sprite2D = info["glow"]
		if glow:
			glow.modulate.a = (0.34 + 0.08 * sin(torch_time * 7.2 + float(info["phase"]))) if (torch_active and int(info["order_idx"]) == 0) else 0.0
		var tlight: PointLight2D = info.get("torch_light")
		if tlight != null:
			if torch_active:
				var flick := 0.92 + 0.08 * sin(torch_time * 8.4) + 0.04 * sin(torch_time * 19.0)
				tlight.texture_scale = 4.2
				tlight.energy = (0.38 + darkness * 0.62) * flick
				tlight.visible = true
			else:
				tlight.energy = 0.0
				tlight.visible = false

func _process(dt: float) -> void:
	torch_time += dt
	var target_blend := 1.0 if is_moving else 0.0
	_move_blend = lerpf(_move_blend, target_blend, clampf(dt * 5.2, 0.0, 1.0))
	if _reaction_timer > 0.0:
		_reaction_timer = maxf(0.0, _reaction_timer - dt)

	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	for mid in actor_nodes:
		var info: Dictionary = actor_nodes[mid]
		var spr: AnimatedSprite2D = info["sprite"]
		var ph := float(info["phase"])
		var slope := float(info.get("slope", 0.0))
		var actor_moving := bool(info.get("is_moving", is_moving))
		var a_blend := lerpf(float(info.get("move_blend", 0.0)), 1.0 if actor_moving else 0.0, clampf(dt * 5.8, 0.0, 1.0))
		info["move_blend"] = a_blend
		var a_sign := -1.0 if int(info.get("facing_dir", facing_dir)) == TravelTypes.Direction.RETURN else 1.0
		# Natural gentle vertical stride bob smoothly damped per individual character
		var bob := absf(sin(torch_time * (8.5 if is_running else 6.2) * float(info.get("cadence", 1.0)) + ph)) * (2.6 if is_running else 1.6) * a_blend
		var react_y := -3.0 * sin((_reaction_timer / 1.6) * PI) if (_reaction_timer > 0.0 and _reaction_kind == "alert") else 0.0
		# Los dibujos de los PJ ya incluyen la oscilación del paso y el apoyo de la bota.
		spr.position.y = react_y - (bob if info.is_creature_sprite else 0.0)
		# Subtle biomechanical slope lean on climbs & 60m stairs (zero sprite stretching!)
		var target_rot := clampf(slope * 0.15 * a_sign, -0.055, 0.055) * (0.45 + 0.55 * a_blend)
		if _reaction_timer > 0.0 and _reaction_kind == "gust":
			target_rot += 0.05 * a_sign
		spr.rotation = lerpf(spr.rotation, target_rot, clampf(dt * 6.0, 0.0, 1.0))

		if torch_active and int(info["order_idx"]) == 0:
			var glow: Sprite2D = info["glow"]
			if glow:
				glow.modulate.a = 0.46 + 0.12 * sin(torch_time * 7.8 + ph)
			var tlight: PointLight2D = info.get("torch_light")
			if tlight != null:
				var flick := 0.92 + 0.08 * sin(torch_time * 8.4) + 0.04 * sin(torch_time * 19.0)
				tlight.texture_scale = 4.2
				tlight.energy = (0.38 + darkness * 0.62) * flick

func _ellipse_points(rx: float, ry: float, segments: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var ang := float(i) * TAU / float(segments)
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts
