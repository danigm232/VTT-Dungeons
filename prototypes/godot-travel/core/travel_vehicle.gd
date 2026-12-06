class_name TravelVehicle
extends Node2D
## Renders and animates the single canonical rowboat (`retiro_rowboat_01`) for P3 and R1.
## Seats real hero sprites (`seat_e`/`seat_w`), animates oars, wake, reflection, bow lantern,
## and sea pitch/heave clamped for tabletop readability even in storms.

const BOAT_BASE_Y := 686.0
const HULL_LENGTH_M := 4.60
const HULL_SCALE := 0.96
const WATERLINE_Y := 44.0
const REFLECTION_DEPTH := 0.38
const SEATED_TARGET_HEIGHT_PX := 82.0
const BENCHES := [Vector2(-6, -5), Vector2(96, -10), Vector2(-106, -9), Vector2(-139, -13)]
const ROWLOCK := Vector2(-64, -3)
const OAR_GRIP := Vector2(8, 6)
const OAR_TIP := Vector2(64, 18)
const OAR_BLADE_START := Vector2(46, 14)
const GRIP_DATA := "assets/art/rowboat-grips.json"
const BoatLantern := preload("res://core/travel_boat_lantern.gd")
const OAR_CONTACT := preload("res://shaders/travel_oar_contact.gdshader")
const OarWater := preload("res://core/travel_oar_water.gd")

var hull_sprite: Sprite2D
var hull_front: Sprite2D
var hull_reflection: Sprite2D
var wake_sprite: Sprite2D
var keel_contact: Sprite2D
var bow_lantern: BoatLantern
var lantern_light: PointLight2D
var oar_splash_particles: CPUParticles2D
var oar_water: OarWater
var oar_sprites: Array[Sprite2D] = []
var working_handle: Sprite2D
var seated_nodes: Array[Dictionary] = []

var vessel_root: Node2D
var active: bool = false
var facing_dir: int = TravelTypes.Direction.OUTBOUND
var row_phase: float = 0.0
var bob_time: float = 0.0
var row_strength := 0.0
var surface_y := WATERLINE_Y
var last_lantern_glow: float = 0.0
var _integration_shader: Shader = null
var _grips: Dictionary = {}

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
	var grip_path := TravelResourceResolver.resolve_travel_asset(GRIP_DATA)
	var grip_data: Variant = JSON.parse_string(FileAccess.get_file_as_string(grip_path)) if FileAccess.file_exists(grip_path) else null
	_grips = grip_data if grip_data is Dictionary else {}

	if _integration_shader == null:
		var sp := TravelResourceResolver.resolve_travel_asset("shaders/travel_actor_integration.gdshader")
		if ResourceLoader.exists(sp):
			_integration_shader = ResourceLoader.load(sp)

	vessel_root = Node2D.new()
	vessel_root.name = "RetiroRowboat01"
	add_child(vessel_root)

	# Physical keel water-contact shadow & subtle foam collar so boat sits IN the water
	keel_contact = Sprite2D.new()
	keel_contact.name = "KeelWaterContact"
	keel_contact.texture = _get_keel_contact_tex()
	keel_contact.position = Vector2(0, WATERLINE_Y + 2.0)
	keel_contact.z_index = -1
	add_child(keel_contact)

	# Reflection below hull (using V3 hand-painted oak rowboat hull!)
	var hull_tex := _load_art_v3("v3_rowboat_hull.png")
	hull_reflection = Sprite2D.new()
	hull_reflection.texture = hull_tex
	hull_reflection.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hull_reflection.scale = Vector2(HULL_SCALE, HULL_SCALE * REFLECTION_DEPTH)
	hull_reflection.z_index = -3
	var refl_path := TravelResourceResolver.resolve_travel_asset("shaders/travel_water_reflection.gdshader")
	if ResourceLoader.exists(refl_path):
		var rmat := ShaderMaterial.new()
		rmat.shader = ResourceLoader.load(refl_path)
		if hull_tex:
			var height := float(hull_tex.get_height()) * HULL_SCALE
			rmat.set_shader_parameter("waterline_uv", 0.5 + (WATERLINE_Y - 4.0) / height)
			hull_reflection.position.y = WATERLINE_Y + height * REFLECTION_DEPTH * 0.5
		hull_reflection.material = rmat
	add_child(hull_reflection)

	# Trailing foam wake
	wake_sprite = Sprite2D.new()
	wake_sprite.texture = _load_art("rowboat_wake.png")
	wake_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wake_sprite.scale = Vector2(1.18, 0.80)
	wake_sprite.position = Vector2(-165, surface_y)
	wake_sprite.z_index = -2
	add_child(wake_sprite)

	# Hull base (360x114 hand-painted clinker oak hull scaled cleanly to ~345x109 px)
	hull_sprite = Sprite2D.new()
	hull_sprite.texture = hull_tex
	hull_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hull_sprite.scale = Vector2.ONE * HULL_SCALE
	hull_sprite.position = Vector2(0, 4)
	hull_sprite.z_index = 0
	if _integration_shader != null:
		var hmat := ShaderMaterial.new()
		hmat.shader = _integration_shader
		hmat.set_shader_parameter("vessel_sprite", true)
		hmat.set_shader_parameter("hull_water_contact", true)
		hull_sprite.material = hmat
	vessel_root.add_child(hull_sprite)
	if _integration_shader != null:
		hull_front = hull_sprite.duplicate() as Sprite2D
		hull_front.material = hull_sprite.material.duplicate()
		(hull_front.material as ShaderMaterial).set_shader_parameter("hull_foreground", true)
		hull_front.z_index = 3
		vessel_root.add_child(hull_front)

	bow_lantern = BoatLantern.new()
	vessel_root.add_child(bow_lantern)
	bow_lantern.build(_load_art("rowboat_lantern.png"), self)
	lantern_light = bow_lantern.light

	# Animated sea spray & oar-dip splash droplets along hull waterline
	oar_splash_particles = CPUParticles2D.new()
	oar_splash_particles.name = "OarSplashParticles"
	oar_splash_particles.texture = _get_splash_drop_tex()
	oar_splash_particles.amount = 9
	oar_splash_particles.lifetime = 0.34
	oar_splash_particles.one_shot = true
	oar_splash_particles.explosiveness = 0.86
	oar_splash_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	oar_splash_particles.emission_rect_extents = Vector2(3.0, 0.8)
	oar_splash_particles.position = Vector2(0, 30)
	oar_splash_particles.direction = Vector2(-0.6, -1.0)
	oar_splash_particles.spread = 35.0
	oar_splash_particles.gravity = Vector2(0, 160.0)
	oar_splash_particles.initial_velocity_min = 24.0
	oar_splash_particles.initial_velocity_max = 44.0
	oar_splash_particles.scale_amount_min = 0.22
	oar_splash_particles.scale_amount_max = 0.52
	oar_splash_particles.color = Color(0.90, 0.97, 1.0, 0.70)
	oar_splash_particles.z_index = 7
	oar_splash_particles.emitting = false
	add_child(oar_splash_particles)
	oar_water = OarWater.new()
	oar_water.name = "OarWaterSurface"
	oar_water.z_index = 6
	add_child(oar_water)

	# The same shaft straddles the rowlock and is drawn in two depth layers.
	var oar_tex := _load_art("rowboat_oar.png")
	for side in range(2):
		var oar := Sprite2D.new()
		oar.texture = oar_tex
		oar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if oar_tex:
			oar.offset = oar_tex.get_size() * 0.5 - OAR_GRIP
		oar.z_index = 1 if side == 0 else 4
		oar.modulate = Color(0.65, 0.69, 0.73, 0.88) if side == 0 else Color(0.87, 0.77, 0.64)
		vessel_root.add_child(oar)
		oar_sprites.append(oar)
		if side == 1:
			var contact := ShaderMaterial.new()
			contact.shader = OAR_CONTACT
			contact.set_shader_parameter("grip_px", OAR_GRIP)
			contact.set_shader_parameter("shaft_axis", OAR_GRIP.direction_to(OAR_TIP))
			contact.set_shader_parameter("water_contact", true)
			oar.material = contact
			working_handle = oar.duplicate() as Sprite2D
			working_handle.z_index = 1
			working_handle.material = contact.duplicate()
			(working_handle.material as ShaderMaterial).set_shader_parameter("inboard", true)
			vessel_root.add_child(working_handle)

func configure_for_route(route: TravelRoute, p_facing: int, party_specs: Array[Dictionary], _clock: TravelClock) -> void:
	active = (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	visible = active
	facing_dir = p_facing
	row_phase = 0.0
	row_strength = 0.0
	oar_water.reset()
	oar_splash_particles.emitting = false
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
		var hero_key := TravelSpriteAdapter.canonical_hero_key(mid)
		if sf == null:
			sf = TravelSpriteAdapter.build_hero_sprite_frames(hero_key)

		var spr := AnimatedSprite2D.new()
		spr.name = "Seated_%s" % mid.capitalize()
		spr.sprite_frames = sf
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.centered = true
		spr.z_index = 2
		if _integration_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = _integration_shader
			smat.set_shader_parameter("vessel_sprite", true)
			spr.material = smat
		vessel_root.add_child(spr)

		var is_rower := idx == rower_idx
		var bench: Vector2 = BENCHES[0 if is_rower else passenger_idx]
		if not is_rower:
			passenger_idx += 1
		seated_nodes.append({
			"id": mid,
			"hero_key": hero_key,
			"sprite": spr,
			"sprite_frames": sf,
			"bench": bench,
			"is_rower": is_rower,
		})

func _apply_facing() -> void:
	var is_ret := (facing_dir == TravelTypes.Direction.RETURN)
	var sign_dir := -1.0 if is_ret else 1.0
	if hull_sprite:
		hull_sprite.flip_h = is_ret
	if hull_front:
		hull_front.flip_h = is_ret
	if hull_reflection:
		hull_reflection.flip_h = is_ret
	if wake_sprite:
		wake_sprite.position.x = -165.0 * sign_dir
		wake_sprite.flip_h = is_ret
	bow_lantern.face(sign_dir)
	if oar_splash_particles:
		oar_splash_particles.direction = Vector2(-0.65 * sign_dir, -1.0)
	_stow_oar(oar_sprites[0], sign_dir, Vector2(4, -15))
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		var heading := "w" if is_ret != bool(entry["is_rower"]) else "e"
		spr.position = Vector2(entry["bench"]) * Vector2(sign_dir, 1.0)
		entry["heading"] = heading
		_present_crew_pose(entry, row_strength >= 0.15)
	_present_oars(Vector2.INF, sign_dir, false, false)

func _present_crew_pose(entry: Dictionary, rowing: bool) -> bool:
	var spr: AnimatedSprite2D = entry["sprite"]
	var sf: SpriteFrames = entry["sprite_frames"]
	var heading: String = entry["heading"]
	var seat_anim := "seat_" + heading
	var row_anim := "row_" + heading
	if not sf.has_animation(seat_anim) or sf.get_frame_count(seat_anim) == 0:
		spr.hide()
		return false
	var contacts: Array = _grips.get(entry.hero_key, {}).get(heading, [])
	var drawn := rowing and bool(entry["is_rower"]) and sf.has_animation(row_anim) and contacts.size() >= 6 and sf.get_frame_count(row_anim) == contacts.size()
	var animation := row_anim if drawn else seat_anim
	if spr.animation != animation or not spr.visible:
		var seat := TravelSpriteAdapter.pose_registration(entry["id"], "seat", heading)
		var pose := TravelSpriteAdapter.pose_registration(entry["id"], "row", heading) if drawn else seat
		var scale_factor := _crew_scale(entry["id"], float(pose.reference), sf, seat_anim)
		spr.animation = animation
		spr.scale = Vector2.ONE * scale_factor
		spr.show()
	var count := sf.get_frame_count(animation)
	spr.frame = int(fposmod(row_phase, TAU) / TAU * count) if drawn else 0
	var support := _seat_contact(entry, "row" if drawn else "seat")
	spr.offset = (Vector2.ONE * 0.5 - support) * sf.get_frame_texture(animation, spr.frame).get_size()
	return drawn

func _seat_contact(entry: Dictionary, action: String) -> Vector2:
	var points: Dictionary = _grips.get("support", {}).get(entry.hero_key, {}).get(entry.heading, {})
	var point: Array = points.get(action, [])
	if point.size() == 2:
		return Vector2(point[0], point[1])
	return TravelSpriteAdapter.pose_registration(entry.id, action, entry.heading).pivot

func _crew_scale(hero_id: String, reference_height: float, frames: SpriteFrames, seat: String) -> float:
	if reference_height <= 1.0 or hull_sprite.texture == null:
		return TravelSpriteAdapter.compute_uniform_scale_for_sprite(frames, seat, SEATED_TARGET_HEIGHT_PX)
	var pixels_per_m := hull_sprite.texture.get_width() * HULL_SCALE / HULL_LENGTH_M
	return TravelSpriteAdapter.get_boat_stature_m(hero_id) * pixels_per_m / reference_height

func _painted_grip(entry: Dictionary) -> Vector2:
	var sprite: AnimatedSprite2D = entry.sprite
	var contacts: Array = _grips.get(entry.hero_key, {}).get(entry.heading, [])
	if sprite.frame >= contacts.size():
		return Vector2.INF
	var point: Array = contacts[sprite.frame]
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	return sprite.transform * ((Vector2(point[0], point[1]) - Vector2.ONE * 0.5) * tex.get_size() + sprite.offset)

func _stow_oar(oar: Sprite2D, sign_dir: float, point: Vector2) -> void:
	var flat := Transform2D(0.0, Vector2(sign_dir * 1.2, 0.72), 0.0, point * Vector2(sign_dir, 1.0))
	oar.transform = flat * Transform2D(-(OAR_TIP - OAR_GRIP).angle(), Vector2.ZERO)

func _present_oars(grip: Vector2, sign_dir: float, is_rowing: bool, reduced_effects: bool,
		dt: float = 0.0, darkness: float = 0.0) -> void:
	# All six authored views show one distinct grip. Keep the spare inside the hull.
	var oar := oar_sprites[1]
	var holding := grip.is_finite()
	oar.visible = holding
	var interior := working_handle.material as ShaderMaterial
	if not holding:
		_stow_oar(working_handle, sign_dir, Vector2(-120, -8))
		interior.set_shader_parameter("rowlock_px", 100.0)
		oar_splash_particles.emitting = false
		oar_water.update_contact(Vector2.ZERO, 0.0, sign_dir, dt, darkness, reduced_effects, false)
		return
	var phase := fposmod(row_phase, TAU) / TAU
	var power := smoothstep(0.09, 0.22, phase) * (1.0 - smoothstep(0.51, 0.72, phase))
	var pull := power * row_strength
	var pin := ROWLOCK * Vector2(sign_dir, 1.0)
	var axis := grip.direction_to(pin)
	var transverse := maxf(vessel_root.transform.basis_xform(axis).y, 0.15)
	var pin_y := (vessel_root.transform * pin).y
	var surface_gap := surface_y - pin_y
	var lifted_reach := clampf((surface_gap - 7.0) / transverse, 28.0, 53.0)
	var immersed_reach := clampf((surface_gap + 18.0) / transverse, lifted_reach, 125.0)
	var blade := pin + axis * lerpf(lifted_reach, immersed_reach, pull)
	var oar_axis := OAR_TIP - OAR_GRIP
	var length_scale := blade.distance_to(grip) / oar_axis.length()
	var shape := Transform2D(0.0, Vector2(length_scale, -sign_dir * 0.78), 0.0, Vector2.ZERO)
	oar.transform = Transform2D(axis.angle(), grip) * shape * Transform2D(-oar_axis.angle(), Vector2.ZERO)
	working_handle.transform = oar.transform
	var split := grip.distance_to(pin) / length_scale
	var exterior := oar.material as ShaderMaterial
	exterior.set_shader_parameter("rowlock_px", split)
	exterior.set_shader_parameter("surface_world_y", to_global(Vector2(0, surface_y)).y)
	interior.set_shader_parameter("rowlock_px", split)
	var blade_base := vessel_root.transform * (oar.transform * (OAR_BLADE_START - OAR_GRIP))
	var tip := vessel_root.transform * blade
	var water_depth := maxf(0.0, tip.y - surface_y)
	var contact := blade_base.lerp(tip, clampf(inverse_lerp(blade_base.y, tip.y, surface_y), 0.0, 1.0))
	contact.y = surface_y
	var transition := oar_water.update_contact(to_global(contact), water_depth, sign_dir, dt, darkness, reduced_effects, is_rowing)
	if reduced_effects or not is_rowing:
		oar_splash_particles.emitting = false
	elif transition != 0:
		oar_splash_particles.position = contact
		oar_splash_particles.initial_velocity_min = 22.0 if transition > 0 else 13.0
		oar_splash_particles.initial_velocity_max = 44.0 if transition > 0 else 25.0
		oar_splash_particles.restart()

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
	var pitch_rate := 1.7 + chop * 1.4
	var raw_pitch := cos(bob_time * pitch_rate) * (0.025 + chop * 0.055) * sea_damp
	var tide_offset_y := (1.0 - tide.water_height_norm) * 18.0
	position = Vector2(anchor.x, BOAT_BASE_Y + tide_offset_y)
	vessel_root.position = Vector2(0.0, wave_y)
	vessel_root.rotation = clampf(raw_pitch, deg_to_rad(-4.5), deg_to_rad(4.5))
	surface_y = WATERLINE_Y + wave_y * 0.18
	keel_contact.position.y = surface_y + 2.0
	if hull_reflection.texture:
		hull_reflection.position.y = surface_y + hull_reflection.texture.get_height() * hull_reflection.scale.y * 0.5

	# Recover above the water and pull at a fixed rowlock. The rower follows that cycle.
	if is_rowing:
		row_phase += dt * (3.2 + chop * 0.8)
	row_strength = move_toward(row_strength, 1.0 if is_rowing else 0.0, dt * 4.0)
	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	var hands := Vector2.INF
	for entry in seated_nodes:
		var drawn := _present_crew_pose(entry, row_strength >= 0.15)
		if entry["is_rower"] and drawn:
			hands = _painted_grip(entry)
	_present_oars(hands, sign_dir, is_rowing, weather.reduced_effects, dt, clock.get_ambient_darkness())

	if wake_sprite:
		wake_sprite.visible = row_strength > 0.015
		wake_sprite.position.y = surface_y + 1.0
		var wake_tint: Color = vis_env.get("env_tint", Color.WHITE)
		wake_sprite.modulate = Color(
			clampf(wake_tint.r * lerpf(1.0, 0.58, clock.get_ambient_darkness()), 0.25, 1.0),
			clampf(wake_tint.g * lerpf(1.0, 0.64, clock.get_ambient_darkness()), 0.30, 1.0),
			clampf(wake_tint.b * lerpf(1.0, 0.76, clock.get_ambient_darkness()), 0.38, 1.0),
			(0.40 + 0.12 * sin(row_phase * 2.0)) * row_strength * (1.0 - clock.get_ambient_darkness() * 0.26)
		)
		wake_sprite.scale = Vector2(1.22 + chop * 0.24 + row_strength * 0.14, 0.82 + chop * 0.12)
	if keel_contact:
		var idle_pulse := 1.0 + 0.028 * sin(bob_time * 2.4) + row_strength * 0.045
		keel_contact.scale = Vector2(idle_pulse, 1.0 + 0.04 * cos(bob_time * 2.0))
		keel_contact.modulate = Color(1.0, 1.0, 1.0, lerpf(0.94, 0.68, clock.get_ambient_darkness()))

	var darkness := clock.get_ambient_darkness()
	var lantern_on := darkness > 0.20 or weather.fog_density > 0.25 or clock.is_night_or_dusk()
	var tint: Color = vis_env.get("env_tint", Color.WHITE)
	var lantern_glow := bow_lantern.update_lantern(dt, vessel_root.rotation, pitch_rate, bob_time, wave_y,
		WATERLINE_Y, darkness, weather.fog_density, lantern_on, weather.reduced_effects, tint)
	last_lantern_glow = lantern_glow

	# Synchronize boat + crew shader params with environment
	var wet: float = float(vis_env.get("wetness", weather.rain_amount))
	var rim: Color = vis_env.get("rim_color", Color(1.0, 0.92, 0.78, 1.0))
	var rim_s: float = float(vis_env.get("rim_strength", 0.0))
	var ldir_x: float = float(vis_env.get("light_dir_x", 0.0))
	var sflash: float = float(vis_env.get("storm_flash", 0.0))
	var bow_uv := Vector2.ZERO
	if hull_sprite.texture != null:
		bow_uv = hull_sprite.to_local(lantern_light.global_position) / hull_sprite.texture.get_size() + Vector2(0.5, 0.5)
		if hull_sprite.flip_h:
			bow_uv.x = 1.0 - bow_uv.x
	if hull_reflection.material is ShaderMaterial:
		var rmat := hull_reflection.material as ShaderMaterial
		rmat.set_shader_parameter("vessel_opacity", 0.74 - darkness * 0.24)
		var sea_mid: Color = vis_env.get("water_mid", Color(0.14, 0.38, 0.48, 1.0))
		rmat.set_shader_parameter("water_tint", Color(sea_mid.r, sea_mid.g, sea_mid.b, lerpf(0.54, 0.34, darkness)))
		rmat.set_shader_parameter("wave_amp", 0.010 + chop * 0.014)
	var surface_world_y := to_global(Vector2(0, surface_y)).y
	for layer: Sprite2D in [hull_sprite, hull_front]:
		if layer == null or not layer.material is ShaderMaterial:
			continue
		var hm := layer.material as ShaderMaterial
		hm.set_shader_parameter("env_tint", tint)
		hm.set_shader_parameter("wetness", maxf(wet, 0.25))
		hm.set_shader_parameter("darkness", darkness)
		hm.set_shader_parameter("rim_color", rim)
		hm.set_shader_parameter("rim_strength", rim_s)
		hm.set_shader_parameter("light_dir_x", ldir_x)
		hm.set_shader_parameter("bow_light_uv", bow_uv)
		hm.set_shader_parameter("bow_light_strength", lantern_glow * (0.66 + darkness * 0.34))
		hm.set_shader_parameter("water_surface_world_y", surface_world_y)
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
			var distance := spr.global_position.distance_to(lantern_light.global_position)
			sm.set_shader_parameter("local_warm_light", lantern_glow * 0.88 * (1.0 - smoothstep(36.0, 240.0, distance)))
			sm.set_shader_parameter("storm_flash", sflash)
