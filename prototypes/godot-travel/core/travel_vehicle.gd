class_name TravelVehicle
extends Node2D
## Renders and animates the single canonical rowboat (`retiro_rowboat_01`) for P3 and R1.
## Seats real hero sprites (`seat_e`/`seat_w`), animates oars, wake, reflection, bow lantern,
## and sea pitch/heave clamped for tabletop readability even in storms.

const BOAT_BASE_Y := 688.0
const VESSEL_SCALE := 0.86
const SEATED_TARGET_HEIGHT_PX := 82.0
const BENCHES := [4.0, 68.0, -68.0, -103.0]
const OAR_PINS := [Vector2(-10, -24), Vector2(-10, -3)]

var hull_sprite: Sprite2D
var hull_reflection: Sprite2D
var wake_sprite: Sprite2D
var lantern_sprite: Sprite2D
var lantern_halo: Sprite2D
var lantern_light: PointLight2D
var oar_splash_particles: CPUParticles2D
var oar_sprites: Array[Sprite2D] = []
var seated_nodes: Array[Dictionary] = []

var vessel_root: Node2D
var active: bool = false
var facing_dir: int = TravelTypes.Direction.OUTBOUND
var row_phase: float = 0.0
var bob_time: float = 0.0
var row_strength := 0.0
var _integration_shader: Shader = null

static var _lantern_glow_tex: Texture2D = null
static var _splash_drop_tex: Texture2D = null
static var _keel_contact_tex: Texture2D = null

static func _get_keel_contact_tex() -> Texture2D:
	if _keel_contact_tex != null:
		return _keel_contact_tex
	var w := 360
	var h := 44
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var nx := (float(x) / float(w - 1)) * 2.0 - 1.0
			var ell := nx * nx * 0.92 + ny * ny * 1.15
			if ell >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# Deep water contact shadow directly under keel + delicate broken white waterline foam ring at rim
			var sh := pow(1.0 - ell, 1.5) * 0.56
			var rim := exp(-pow((ell - 0.72) / 0.14, 2.0)) * (0.45 + 0.55 * sin(nx * 24.0) * cos(nx * 11.0)) * 0.42
			var col := Color(0.02, 0.08, 0.13, sh).lerp(Color(0.88, 0.95, 0.98, 1.0), clampf(rim * 1.4, 0.0, 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(maxf(sh, rim), 0.0, 0.72)))
	_keel_contact_tex = ImageTexture.create_from_image(img)
	return _keel_contact_tex

static func _get_splash_drop_tex() -> Texture2D:
	if _splash_drop_tex != null:
		return _splash_drop_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.95, 0.99, 1.0, 0.85), Color(0.75, 0.90, 0.98, 0.30), Color(0.65, 0.85, 0.96, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 24
	gt.height = 24
	_splash_drop_tex = gt
	return _splash_drop_tex

static func _get_lantern_glow_tex() -> Texture2D:
	if _lantern_glow_tex != null:
		return _lantern_glow_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.80, 0.36, 0.65), Color(1.0, 0.58, 0.20, 0.18), Color(1.0, 0.45, 0.15, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_lantern_glow_tex = gt
	return _lantern_glow_tex

func _ready() -> void:
	_build_vessel_hierarchy()

func _load_art(fname: String) -> Texture2D:
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/" + fname)
	return TravelResourceResolver.load_image_texture_safe(p, false, true)

func _load_art_v3(fname: String) -> Texture2D:
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/v3/" + fname)
	var tex := TravelResourceResolver.load_image_texture_safe(p, true, false)
	return tex if tex != null else _load_art(fname)

func _build_vessel_hierarchy() -> void:
	for ch in get_children():
		ch.queue_free()
	oar_sprites.clear()
	seated_nodes.clear()

	if _integration_shader == null:
		var sp := TravelResourceResolver.resolve_travel_asset("shaders/travel_actor_integration.gdshader")
		if ResourceLoader.exists(sp):
			_integration_shader = ResourceLoader.load(sp)

	vessel_root = Node2D.new()
	vessel_root.name = "RetiroRowboat01"
	vessel_root.scale = Vector2(VESSEL_SCALE, VESSEL_SCALE)
	add_child(vessel_root)

	# Physical keel water-contact shadow & subtle foam collar so boat sits IN the water
	var keel_contact := Sprite2D.new()
	keel_contact.name = "KeelWaterContact"
	keel_contact.texture = _get_keel_contact_tex()
	keel_contact.position = Vector2(0, 50)
	keel_contact.z_index = -1
	vessel_root.add_child(keel_contact)

	# Reflection below hull (using V3 hand-painted oak rowboat hull!)
	var hull_tex := _load_art_v3("v3_rowboat_hull.png")
	hull_reflection = Sprite2D.new()
	hull_reflection.texture = hull_tex
	hull_reflection.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hull_reflection.scale = Vector2(0.96, -0.46)
	hull_reflection.position = Vector2(0, 58)
	hull_reflection.z_index = -3
	var refl_path := TravelResourceResolver.resolve_travel_asset("shaders/travel_water_reflection.gdshader")
	if ResourceLoader.exists(refl_path):
		var rmat := ShaderMaterial.new()
		rmat.shader = ResourceLoader.load(refl_path)
		hull_reflection.material = rmat
	vessel_root.add_child(hull_reflection)

	# Trailing foam wake
	wake_sprite = Sprite2D.new()
	wake_sprite.texture = _load_art("rowboat_wake.png")
	wake_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wake_sprite.scale = Vector2(1.45, 1.15)
	wake_sprite.position = Vector2(-156, 32)
	wake_sprite.z_index = -2
	vessel_root.add_child(wake_sprite)

	# Hull base (360x114 hand-painted clinker oak hull scaled cleanly to ~345x109 px)
	hull_sprite = Sprite2D.new()
	hull_sprite.texture = hull_tex
	hull_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hull_sprite.scale = Vector2(0.96, 0.96)
	hull_sprite.position = Vector2(0, 4)
	hull_sprite.z_index = 2
	if _integration_shader != null:
		var hmat := ShaderMaterial.new()
		hmat.shader = _integration_shader
		hull_sprite.material = hmat
	vessel_root.add_child(hull_sprite)

	# Bow lantern + soft radial glow + real functional 2D PointLight2D illuminating crew & waves at night
	lantern_halo = Sprite2D.new()
	lantern_halo.texture = _get_lantern_glow_tex()
	lantern_halo.scale = Vector2(1.9, 1.7)
	lantern_halo.position = Vector2(142, -34)
	lantern_halo.z_index = 4
	lantern_halo.modulate.a = 0.0
	vessel_root.add_child(lantern_halo)

	lantern_light = PointLight2D.new()
	lantern_light.name = "BowLanternLight2D"
	lantern_light.texture = _get_lantern_glow_tex()
	lantern_light.texture_scale = 3.2
	lantern_light.color = Color("#ffad48")
	lantern_light.energy = 0.0
	lantern_light.position = Vector2(142, -34)
	lantern_light.blend_mode = Light2D.BLEND_MODE_ADD
	vessel_root.add_child(lantern_light)

	lantern_sprite = Sprite2D.new()
	lantern_sprite.texture = _load_art("rowboat_lantern.png")
	lantern_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lantern_sprite.scale = Vector2(1.35, 1.35)
	lantern_sprite.position = Vector2(142, -34)
	lantern_sprite.z_index = 5
	vessel_root.add_child(lantern_sprite)

	# Animated sea spray & oar-dip splash droplets along hull waterline
	oar_splash_particles = CPUParticles2D.new()
	oar_splash_particles.name = "OarSplashParticles"
	oar_splash_particles.texture = _get_splash_drop_tex()
	oar_splash_particles.amount = 22
	oar_splash_particles.lifetime = 0.65
	oar_splash_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	oar_splash_particles.emission_rect_extents = Vector2(76, 6)
	oar_splash_particles.position = Vector2(0, 30)
	oar_splash_particles.direction = Vector2(-0.6, -1.0)
	oar_splash_particles.spread = 35.0
	oar_splash_particles.gravity = Vector2(0, 160.0)
	oar_splash_particles.initial_velocity_min = 24.0
	oar_splash_particles.initial_velocity_max = 58.0
	oar_splash_particles.scale_amount_min = 0.22
	oar_splash_particles.scale_amount_max = 0.52
	oar_splash_particles.color = Color(0.90, 0.97, 1.0, 0.70)
	oar_splash_particles.z_index = 7
	oar_splash_particles.emitting = false
	vessel_root.add_child(oar_splash_particles)

	# Both oars pivot at the central thwart. Only the near blade draws over the hull.
	var oar_tex := _load_art("rowboat_oar.png")
	for side in range(OAR_PINS.size()):
		var oar := Sprite2D.new()
		oar.texture = oar_tex
		oar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if oar_tex:
			oar.offset = oar_tex.get_size() * 0.5 - Vector2(17, 7)
		oar.z_index = 0 if side == 0 else 3
		vessel_root.add_child(oar)
		oar_sprites.append(oar)

func configure_for_route(route: TravelRoute, p_facing: int, party_specs: Array[Dictionary], _clock: TravelClock) -> void:
	active = (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	visible = active
	facing_dir = p_facing
	row_phase = 0.0
	row_strength = 0.0
	if not active:
		return
	_rebuild_seated_crew(party_specs)
	_apply_facing()

func _rebuild_seated_crew(party_specs: Array[Dictionary]) -> void:
	for entry in seated_nodes:
		var n: Node = entry.get("sprite")
		if is_instance_valid(n):
			vessel_root.remove_child(n)
			n.queue_free()
	seated_nodes.clear()

	var rower_idx := 0
	for idx in range(mini(party_specs.size(), BENCHES.size())):
		if int(party_specs[idx].get("activity", -1)) == TravelTypes.PartyActivity.ROW:
			rower_idx = idx
			break
	var passenger_idx := 1
	for idx in range(mini(party_specs.size(), BENCHES.size())):
		var spec := party_specs[idx]
		var mid := String(spec.get("id", "m_%d" % idx))
		var custom_sid := String(spec.get("sprite_id", "")).strip_edges().to_lower()
		var sf: SpriteFrames = null
		if not custom_sid.is_empty() and not (mid in ["cleric", "wizard", "rogue", "mia", "mike", "maria", "trinity"]):
			sf = TravelSpriteAdapter.build_creature_sprite_frames(custom_sid)
		if sf == null:
			var hero_key := TravelSpriteAdapter.canonical_hero_key(mid)
			sf = TravelSpriteAdapter.build_hero_sprite_frames(hero_key)

		var spr := AnimatedSprite2D.new()
		spr.name = "Seated_%s" % mid.capitalize()
		spr.sprite_frames = sf
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.z_index = 1
		if _integration_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = _integration_shader
			spr.material = smat
		vessel_root.add_child(spr)

		var is_rower := idx == rower_idx
		var bx: float = BENCHES[0 if is_rower else passenger_idx]
		if not is_rower:
			passenger_idx += 1
		seated_nodes.append({
			"id": mid,
			"sprite": spr,
			"sprite_frames": sf,
			"bench_x": bx,
			"is_rower": is_rower,
		})

func _apply_facing() -> void:
	var is_ret := (facing_dir == TravelTypes.Direction.RETURN)
	var sign_dir := -1.0 if is_ret else 1.0
	if hull_sprite:
		hull_sprite.flip_h = is_ret
	if hull_reflection:
		hull_reflection.flip_h = is_ret
	if wake_sprite:
		wake_sprite.position = Vector2(-156.0 * sign_dir, 30.0)
		wake_sprite.flip_h = is_ret
	if lantern_sprite:
		lantern_sprite.position = Vector2(142.0 * sign_dir, -34.0)
	if lantern_halo:
		lantern_halo.position = Vector2(142.0 * sign_dir, -34.0)
	if lantern_light:
		lantern_light.position = Vector2(142.0 * sign_dir, -34.0)
	if oar_splash_particles:
		oar_splash_particles.direction = Vector2(-0.65 * sign_dir, -1.0)
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		var sf: SpriteFrames = entry["sprite_frames"]
		var heading := "w" if is_ret != bool(entry["is_rower"]) else "e"
		var seat_anim := "seat_" + heading
		spr.position = Vector2(float(entry["bench_x"]) * sign_dir, 2.0)
		if not sf.has_animation(seat_anim) or sf.get_frame_count(seat_anim) == 0:
			spr.hide()
			continue
		spr.show()
		spr.play(seat_anim)
		var tex := sf.get_frame_texture(seat_anim, 0)
		var height := SEATED_TARGET_HEIGHT_PX * TravelSpriteAdapter.get_target_visual_height_px(entry["id"]) / 132.0
		var sc := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, seat_anim, height)
		spr.scale = Vector2(sc, sc)
		var hip := TravelSpriteAdapter.seat_pivot(entry["id"], heading)
		spr.offset = (Vector2.ONE * 0.5 - hip) * tex.get_size()

func update_vessel(anchor: Vector2, p_facing: int, weather: TravelWeather, clock: TravelClock, tide: TravelTide, is_rowing: bool, dt: float = 0.016, vis_env: Dictionary = {}, dock_calm_factor: float = 0.0) -> void:
	if not active:
		visible = false
		return
	visible = true
	if p_facing != facing_dir:
		facing_dir = p_facing
		_apply_facing()

	bob_time += dt
	var sea_damp := 1.0 - clampf(dock_calm_factor, 0.0, 0.72)
	var chop := weather.get_wave_choppiness() * sea_damp
	var wave_y := sin(bob_time * (2.0 + chop * 1.8)) * (4.0 + chop * 7.5) * sea_damp
	var raw_pitch := cos(bob_time * (1.7 + chop * 1.4)) * (0.025 + chop * 0.055) * sea_damp
	var tide_offset_y := (1.0 - tide.water_height_norm) * 18.0
	position = Vector2(anchor.x, BOAT_BASE_Y + tide_offset_y)
	vessel_root.position = Vector2(0.0, wave_y)
	vessel_root.rotation = clampf(raw_pitch, deg_to_rad(-4.5), deg_to_rad(4.5))

	# Recover above the water and pull at a fixed rowlock. The rower follows that cycle.
	if is_rowing:
		row_phase += dt * (3.2 + chop * 0.8)
	row_strength = move_toward(row_strength, 1.0 if is_rowing else 0.0, dt * 4.0)
	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	var sweep := cos(row_phase) * row_strength
	var blade_lift := sin(row_phase) * row_strength
	for i in range(oar_sprites.size()):
		var oar := oar_sprites[i]
		var pin: Vector2 = OAR_PINS[i]
		oar.position = Vector2(pin.x * sign_dir, pin.y)
		oar.scale = Vector2(sign_dir * (1.22 + 0.19 * sweep), 1.15)
		oar.rotation = sign_dir * ((-1.04 if i == 0 else 0.74) - blade_lift * 0.29)
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		spr.rotation = sign_dir * sweep * 0.22 if entry["is_rower"] else 0.0

	if wake_sprite:
		wake_sprite.visible = is_rowing
		wake_sprite.modulate.a = (0.48 + 0.24 * sin(row_phase * 2.0)) * (1.0 - clock.get_ambient_darkness() * 0.28)
		wake_sprite.scale = Vector2(1.38 + chop * 0.22, 1.10 + chop * 0.15)
	if oar_splash_particles:
		oar_splash_particles.emitting = (is_rowing or chop > 0.55) and not weather.reduced_effects

	# Lantern shines warmly in dawn/dusk/night/mist or high mist routes
	var darkness := clock.get_ambient_darkness()
	var lantern_on := darkness > 0.20 or weather.fog_density > 0.25 or clock.is_night_or_dusk()
	var pulse := 0.88 + 0.12 * sin(bob_time * 6.5)
	if lantern_halo:
		lantern_halo.modulate.a = (0.72 if lantern_on else 0.06) * pulse
	if lantern_light:
		lantern_light.energy = ((0.55 + darkness * 1.05) if lantern_on else 0.0) * pulse
		lantern_light.visible = lantern_on and active

	# Synchronize boat + crew shader params with environment
	var tint: Color = vis_env.get("env_tint", Color.WHITE)
	var wet: float = float(vis_env.get("wetness", weather.rain_amount))
	var rim: Color = vis_env.get("rim_color", Color(1.0, 0.92, 0.78, 1.0))
	var rim_s: float = float(vis_env.get("rim_strength", 0.0))
	var ldir_x: float = float(vis_env.get("light_dir_x", 0.0))
	var sflash: float = float(vis_env.get("storm_flash", 0.0))
	var boost := 0.85 if lantern_on else 0.0
	if hull_sprite and hull_sprite.material is ShaderMaterial:
		var hm := hull_sprite.material as ShaderMaterial
		hm.set_shader_parameter("env_tint", tint)
		hm.set_shader_parameter("wetness", maxf(wet, 0.25))
		hm.set_shader_parameter("darkness", darkness)
		hm.set_shader_parameter("rim_color", rim)
		hm.set_shader_parameter("rim_strength", rim_s)
		hm.set_shader_parameter("light_dir_x", ldir_x)
		hm.set_shader_parameter("torch_boost", boost)
		hm.set_shader_parameter("storm_flash", sflash)
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		if spr and spr.material is ShaderMaterial:
			var sm := spr.material as ShaderMaterial
			sm.set_shader_parameter("env_tint", tint)
			sm.set_shader_parameter("wetness", wet)
			sm.set_shader_parameter("darkness", darkness)
			sm.set_shader_parameter("rim_color", rim)
			sm.set_shader_parameter("rim_strength", rim_s)
			sm.set_shader_parameter("light_dir_x", ldir_x)
			sm.set_shader_parameter("torch_boost", boost)
			sm.set_shader_parameter("storm_flash", sflash)
