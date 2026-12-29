class_name TravelVehicle
extends Node2D
## Renders and animates the single canonical rowboat (`retiro_rowboat_01`) for P3 and R1.
## Preserves Corrección 01 (camera/perspective) & Corrección 02 (9 progressive angles, 8-dir crew,
## seat invariance, 144 painted grips, single 3D davit lantern) while delivering HD oak wood textures,
## animated Kelvin V-wake, bow-wave foam collar, dual-oar water ripples/splashes/drips, wet sheen,
## grounded interior seat shadows, bow sea-spray, and localized nocturnal lantern illumination.

const BOAT_BASE_Y := 686.0
const HULL_LENGTH_M := 4.60
const HULL_SCALE := 0.96
const WATERLINE_Y := 44.0
const REFLECTION_DEPTH := 0.62
const SEATED_TARGET_HEIGHT_PX := 82.0
const BENCHES := [Vector2(-6, -5), Vector2(96, -10), Vector2(-106, -9), Vector2(-139, -13)]
const ROWLOCK := Vector2(-64, -3)
# 4x HD oak oar (`v4_rowboat_oar.png` 272x96, exact 4x proportional geometry of legacy 68x24 `rowboat_oar.png`)
const OAR_GRIP := Vector2(32, 24)
const OAR_TIP := Vector2(256, 72)
const OAR_BLADE_START := Vector2(184, 56)
const OAR_WIDTH_COMP := 0.25
const GRIP_DATA := "assets/art/rowboat-grips.json"
const BoatLantern := preload("res://core/travel_boat_lantern.gd")
const OAR_CONTACT := preload("res://shaders/travel_oar_contact.gdshader")
const BOAT_WATER_VFX := preload("res://shaders/travel_boat_water_vfx.gdshader")
const OarWater := preload("res://core/travel_oar_water.gd")

var hull_sprite: Sprite2D
var hull_front: Sprite2D
var hull_reflection: Sprite2D
var wake_sprite: Sprite2D
var keel_contact: Sprite2D
var bow_lantern: BoatLantern
var lantern_light: PointLight2D
var oar_splash_particles: CPUParticles2D
var far_oar_splash_particles: CPUParticles2D
var bow_spray_particles: CPUParticles2D
var stern_wake_particles: CPUParticles2D
var _reflection_shader: Shader = null
var oar_water: OarWater
var oar_sprites: Array[Sprite2D] = []
var working_handle: Sprite2D
var far_working_handle: Sprite2D
var far_oar_outboard: Sprite2D
var seated_nodes: Array[Dictionary] = []

var vessel_root: Node2D
var active: bool = false
var facing_dir: int = TravelTypes.Direction.OUTBOUND
var row_phase: float = 0.0
var bob_time: float = 0.0
var row_strength := 0.0
var surface_y := WATERLINE_Y
var last_lantern_glow: float = 0.0
var current_heading_deg: float = 0.0
var current_angle_bucket: float = 0.0
var current_depth_scale: float = 1.0
var _integration_shader: Shader = null
var _grips: Dictionary = {}
var _base_hull_tex: Texture2D = null
var _angle_manifest: Dictionary = {}
var _angle_textures: Dictionary = {}
var _active_angle_slug: String = "00"
var _near_blade_wetness: float = 0.0
var _far_blade_wetness: float = 0.0
var _bow_spray_cd: float = 0.0
var _last_env_tint: Color = Color.WHITE
var _last_oar_lantern_glow: float = 0.0
var _active_wl_slope: float = 0.0
var _active_wl_mid_y: float = WATERLINE_Y

static var _splash_drop_tex: Texture2D = null
static var _keel_canvas_tex: Texture2D = null
static var _wake_canvas_tex: Texture2D = null
static var _seat_shadow_tex: Texture2D = null

static func _get_white_canvas_tex(w: int, h: int) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)

static func _get_keel_canvas_tex() -> Texture2D:
	if _keel_canvas_tex == null:
		_keel_canvas_tex = _get_white_canvas_tex(440, 144)
	return _keel_canvas_tex

static func _get_wake_canvas_tex() -> Texture2D:
	if _wake_canvas_tex == null:
		_wake_canvas_tex = _get_white_canvas_tex(380, 120)
	return _wake_canvas_tex

static func _get_seat_shadow_tex() -> Texture2D:
	if _seat_shadow_tex != null:
		return _seat_shadow_tex
	var w := 48
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var nx := (float(x) / float(w - 1)) * 2.0 - 1.0
			var d := nx * nx + ny * ny
			if d >= 1.0:
				continue
			var a := pow(1.0 - d, 1.8) * 0.46
			img.set_pixel(x, y, Color(0.06, 0.03, 0.02, a))
	_seat_shadow_tex = ImageTexture.create_from_image(img)
	return _seat_shadow_tex

static func _get_splash_drop_tex() -> Texture2D:
	if _splash_drop_tex != null:
		return _splash_drop_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.96, 0.995, 1.0, 0.92), Color(0.76, 0.92, 0.99, 0.38), Color(0.60, 0.85, 0.96, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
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

func _load_art_v4_boat(fname: String, fallback_art: String) -> Texture2D:
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/v4_3d2d/boat_angles/" + fname)
	var tex := TravelResourceResolver.load_image_texture_safe(p, true, false)
	return tex if tex != null else _load_art(fallback_art)

func _make_splash_emitter(em_name: String, z_ord: int) -> CPUParticles2D:
	var em := CPUParticles2D.new()
	em.name = em_name
	em.texture = _get_splash_drop_tex()
	em.amount = 14
	em.lifetime = 0.42
	em.one_shot = true
	em.explosiveness = 0.88
	em.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	em.emission_rect_extents = Vector2(4.5, 1.0)
	em.position = Vector2(0, 30)
	em.direction = Vector2(-0.55, -1.0)
	em.spread = 42.0
	em.gravity = Vector2(0, 185.0)
	em.initial_velocity_min = 24.0
	em.initial_velocity_max = 52.0
	em.scale_amount_min = 0.16
	em.scale_amount_max = 0.46
	em.color = Color(0.92, 0.98, 1.0, 0.78)
	em.z_index = z_ord
	em.emitting = false
	return em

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

	# Shader-driven hull water contact shadow, lapping foam collar, idle ripples & bow wave!
	keel_contact = Sprite2D.new()
	keel_contact.name = "KeelWaterContact"
	keel_contact.texture = _get_keel_canvas_tex()
	keel_contact.position = Vector2(0, WATERLINE_Y + 2.0)
	keel_contact.z_index = -1
	var kmat := ShaderMaterial.new()
	kmat.shader = BOAT_WATER_VFX
	kmat.set_shader_parameter("vfx_mode", 0)
	keel_contact.material = kmat
	add_child(keel_contact)

	# Reflection below hull (using V3 hand-painted oak rowboat hull at 0 deg + PBR multi-angles at 11..90 deg!)
	var hull_tex := _load_art_v3("v3_rowboat_hull.png")
	_base_hull_tex = hull_tex
	_load_boat_angle_assets()
	hull_reflection = Sprite2D.new()
	hull_reflection.texture = hull_tex
	hull_reflection.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hull_reflection.scale = Vector2(HULL_SCALE, HULL_SCALE * REFLECTION_DEPTH)
	hull_reflection.z_index = -3
	var refl_path := TravelResourceResolver.resolve_travel_asset("shaders/travel_water_reflection.gdshader")
	if ResourceLoader.exists(refl_path):
		_reflection_shader = ResourceLoader.load(refl_path)
		var rmat := ShaderMaterial.new()
		rmat.shader = _reflection_shader
		if hull_tex:
			var height := float(hull_tex.get_height()) * HULL_SCALE
			rmat.set_shader_parameter("waterline_uv", 0.5 + (WATERLINE_Y - 4.0) / height)
			hull_reflection.position.y = WATERLINE_Y + height * REFLECTION_DEPTH * 0.5
		hull_reflection.material = rmat
	add_child(hull_reflection)

	# Shader-driven animated dual-arm Kelvin V-wake & turbulent stern churn (stays child of boat!)
	wake_sprite = Sprite2D.new()
	wake_sprite.name = "KelvinWakeVFX"
	wake_sprite.texture = _get_wake_canvas_tex()
	wake_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wake_sprite.scale = Vector2(1.0, 1.0)
	wake_sprite.position = Vector2(-195, surface_y + 2.0)
	wake_sprite.z_index = -2
	var wmat := ShaderMaterial.new()
	wmat.shader = BOAT_WATER_VFX
	wmat.set_shader_parameter("vfx_mode", 1)
	wake_sprite.material = wmat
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
		hmat.set_shader_parameter("bow_light_radius", 0.70)
		hull_sprite.material = hmat
	vessel_root.add_child(hull_sprite)
	if _integration_shader != null:
		hull_front = hull_sprite.duplicate() as Sprite2D
		hull_front.material = hull_sprite.material.duplicate()
		(hull_front.material as ShaderMaterial).set_shader_parameter("hull_foreground", true)
		hull_front.z_index = 8
		vessel_root.add_child(hull_front)

	bow_lantern = BoatLantern.new()
	vessel_root.add_child(bow_lantern)
	bow_lantern.build(_load_art_v4_boat("v4_rowboat_lantern.png", "rowboat_lantern.png"), self)
	lantern_light = bow_lantern.light

	# Primary & secondary oar-dip splash droplets, bow sea-spray, and fine stern foam bubble trail!
	oar_splash_particles = _make_splash_emitter("OarSplashParticles", 7)
	oar_splash_particles.amount = 18
	oar_splash_particles.scale_amount_min = 0.12
	oar_splash_particles.scale_amount_max = 0.36
	add_child(oar_splash_particles)
	far_oar_splash_particles = _make_splash_emitter("FarOarSplashParticles", -1)
	far_oar_splash_particles.amount = 12
	far_oar_splash_particles.scale_amount_min = 0.12
	far_oar_splash_particles.scale_amount_max = 0.32
	add_child(far_oar_splash_particles)

	bow_spray_particles = _make_splash_emitter("BowSprayParticles", 9)
	bow_spray_particles.amount = 10
	bow_spray_particles.lifetime = 0.46
	bow_spray_particles.spread = 32.0
	bow_spray_particles.initial_velocity_min = 26.0
	bow_spray_particles.initial_velocity_max = 56.0
	bow_spray_particles.scale_amount_min = 0.14
	bow_spray_particles.scale_amount_max = 0.34
	bow_spray_particles.color = Color(0.92, 0.97, 1.0, 0.68)
	add_child(bow_spray_particles)

	stern_wake_particles = CPUParticles2D.new()
	stern_wake_particles.name = "SternWakeParticles"
	stern_wake_particles.texture = _get_splash_drop_tex()
	stern_wake_particles.amount = 24
	stern_wake_particles.lifetime = 0.85
	stern_wake_particles.one_shot = false
	stern_wake_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	stern_wake_particles.emission_rect_extents = Vector2(10.0, 5.0)
	stern_wake_particles.position = Vector2(-156.0, WATERLINE_Y + 3.0)
	stern_wake_particles.direction = Vector2(-1.0, 0.04)
	stern_wake_particles.spread = 22.0
	stern_wake_particles.gravity = Vector2(0.0, 4.0)
	stern_wake_particles.initial_velocity_min = 22.0
	stern_wake_particles.initial_velocity_max = 54.0
	stern_wake_particles.damping_min = 18.0
	stern_wake_particles.damping_max = 32.0
	stern_wake_particles.scale_amount_min = 0.10
	stern_wake_particles.scale_amount_max = 0.28
	stern_wake_particles.color = Color(0.88, 0.96, 1.0, 0.64)
	stern_wake_particles.z_index = -1
	stern_wake_particles.emitting = false
	add_child(stern_wake_particles)

	oar_water = OarWater.new()
	oar_water.name = "OarWaterSurface"
	oar_water.z_index = 6
	add_child(oar_water)

	# HD 4x oak oars with leather collar wrap, split cleanly at the rowlock into inboard & outboard layers!
	var oar_tex := _load_art_v4_boat("v4_rowboat_oar.png", "rowboat_oar.png")
	for side in range(2):
		var oar := Sprite2D.new()
		oar.texture = oar_tex
		oar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if oar_tex:
			oar.offset = oar_tex.get_size() * 0.5 - OAR_GRIP
		oar.z_index = 1 if side == 0 else 10
		oar.modulate = Color(0.76, 0.78, 0.80, 0.90) if side == 0 else Color(1.0, 0.97, 0.93)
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

			far_oar_outboard = oar.duplicate() as Sprite2D
			far_oar_outboard.name = "FarOarOutboard"
			far_oar_outboard.z_index = -1
			far_oar_outboard.modulate = Color(0.88, 0.85, 0.80, 0.96)
			far_oar_outboard.material = contact.duplicate()
			(far_oar_outboard.material as ShaderMaterial).set_shader_parameter("inboard", false)
			far_oar_outboard.visible = false
			vessel_root.add_child(far_oar_outboard)

			far_working_handle = oar.duplicate() as Sprite2D
			far_working_handle.name = "FarOarInboard"
			far_working_handle.z_index = 3
			far_working_handle.modulate = Color(0.92, 0.89, 0.84, 0.98)
			far_working_handle.material = contact.duplicate()
			(far_working_handle.material as ShaderMaterial).set_shader_parameter("inboard", true)
			far_working_handle.visible = false
			vessel_root.add_child(far_working_handle)

func configure_for_route(route: TravelRoute, p_facing: int, party_specs: Array[Dictionary], _clock: TravelClock) -> void:
	active = (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	visible = active
	facing_dir = p_facing
	row_phase = 0.0
	row_strength = 0.0
	_near_blade_wetness = 0.0
	_far_blade_wetness = 0.0
	_bow_spray_cd = 0.0
	oar_water.reset()
	oar_splash_particles.emitting = false
	if far_oar_splash_particles:
		far_oar_splash_particles.emitting = false
	if bow_spray_particles:
		bow_spray_particles.emitting = false
	if stern_wake_particles:
		stern_wake_particles.emitting = false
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
		var sh: Node = entry.get("seat_shadow")
		if is_instance_valid(sh):
			vessel_root.remove_child(sh)
			sh.queue_free()
		var cref: Node = entry.get("crew_refl")
		if is_instance_valid(cref):
			remove_child(cref)
			cref.queue_free()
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

		# Grounded ambient-occlusion contact shadow on the oak thwart right beneath this seated hero
		var seat_sh := Sprite2D.new()
		seat_sh.name = "SeatShadow_%s" % mid.capitalize()
		seat_sh.texture = _get_seat_shadow_tex()
		seat_sh.z_index = 1
		vessel_root.add_child(seat_sh)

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

		# Inverted & wave-distorted water reflection for each seated hero (level with ocean, Review 10832408!)
		var crew_refl := Sprite2D.new()
		crew_refl.name = "CrewReflection_%s" % mid.capitalize()
		crew_refl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		crew_refl.centered = true
		crew_refl.z_index = -3
		if _reflection_shader != null:
			var crmat := ShaderMaterial.new()
			crmat.shader = _reflection_shader
			crmat.set_shader_parameter("waterline_uv", 1.0)
			crmat.set_shader_parameter("reflection_fade_end", 0.90)
			crew_refl.material = crmat
		add_child(crew_refl)

		var is_rower := idx == rower_idx
		var seat_slot := 0 if is_rower else passenger_idx
		var bench: Vector2 = BENCHES[seat_slot]
		if not is_rower:
			passenger_idx += 1
		const SLOT_TO_MODEL_SEAT := [0, 2, 1, 3]
		seated_nodes.append({
			"id": mid,
			"hero_key": hero_key,
			"sprite": spr,
			"seat_shadow": seat_sh,
			"crew_refl": crew_refl,
			"sprite_frames": sf,
			"bench": bench,
			"seat_slot": seat_slot,
			"model_seat_idx": SLOT_TO_MODEL_SEAT[mini(seat_slot, SLOT_TO_MODEL_SEAT.size() - 1)],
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
		wake_sprite.position.x = -195.0 * sign_dir
		wake_sprite.flip_h = false
	bow_lantern.face(sign_dir)
	if oar_splash_particles:
		oar_splash_particles.direction = Vector2(-0.55 * sign_dir, -1.0)
	if far_oar_splash_particles:
		far_oar_splash_particles.direction = Vector2(-0.55 * sign_dir, -1.0)
	if bow_spray_particles:
		bow_spray_particles.direction = Vector2(-0.35 * sign_dir, -1.0)
	if oar_sprites.size() >= 2:
		oar_sprites[0].visible = true
		oar_sprites[0].z_index = 1
		oar_sprites[1].z_index = 10
		_stow_oar(oar_sprites[0], sign_dir, Vector2(4, -15))
	if working_handle:
		working_handle.visible = true
		working_handle.z_index = 1
	if far_oar_outboard:
		far_oar_outboard.visible = false
	if far_working_handle:
		far_working_handle.visible = false
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		var seat_sh: Sprite2D = entry.get("seat_shadow")
		var heading := "w" if is_ret != bool(entry["is_rower"]) else "e"
		spr.position = Vector2(entry["bench"]) * Vector2(sign_dir, 1.0)
		spr.z_index = 2
		spr.flip_h = false
		if seat_sh:
			seat_sh.position = spr.position + Vector2(0.0, 2.5)
			seat_sh.scale = Vector2(0.95, 0.85)
			seat_sh.z_index = 1
			seat_sh.visible = true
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
	var seat := TravelSpriteAdapter.pose_registration(entry["id"], "seat", heading)
	var pose := TravelSpriteAdapter.pose_registration(entry["id"], "row", heading) if drawn else seat
	var scale_factor := _crew_scale(entry["id"], float(pose.reference), sf, seat_anim)
	spr.animation = animation
	spr.scale = Vector2.ONE * scale_factor
	spr.flip_h = false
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
	var ref_tex := _base_hull_tex if _base_hull_tex != null else hull_sprite.texture
	if reference_height <= 1.0 or ref_tex == null:
		return TravelSpriteAdapter.compute_uniform_scale_for_sprite(frames, seat, SEATED_TARGET_HEIGHT_PX)
	var pixels_per_m := float(ref_tex.get_width()) * HULL_SCALE / HULL_LENGTH_M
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
	var flat := Transform2D(0.0, Vector2(sign_dir * 1.2 * OAR_WIDTH_COMP, 0.72 * OAR_WIDTH_COMP), 0.0, point * Vector2(sign_dir, 1.0))
	oar.transform = flat * Transform2D(-(OAR_TIP - OAR_GRIP).angle(), Vector2.ZERO)

func _sync_oar_shader_env(mat: ShaderMaterial, blade_wet: float, darkness: float) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("blade_wetness", blade_wet)
	mat.set_shader_parameter("darkness", darkness)
	mat.set_shader_parameter("env_tint", _last_env_tint)
	mat.set_shader_parameter("bow_light_strength", _last_oar_lantern_glow)

func _present_oars(grip: Vector2, sign_dir: float, is_rowing: bool, reduced_effects: bool,
		dt: float = 0.0, darkness: float = 0.0) -> void:
	# All six authored profile views show one distinct grip. Keep the spare inside the hull.
	var oar := oar_sprites[1]
	var holding := grip.is_finite()
	oar.visible = holding
	var interior := working_handle.material as ShaderMaterial
	if not holding:
		_stow_oar(working_handle, sign_dir, Vector2(-120, -8))
		interior.set_shader_parameter("rowlock_px", 400.0)
		_sync_oar_shader_env(interior, 0.0, darkness)
		oar_splash_particles.emitting = false
		if far_oar_splash_particles:
			far_oar_splash_particles.emitting = false
		oar_water.update_contact(Vector2.ZERO, 0.0, sign_dir, dt, darkness, reduced_effects, false)
		oar_water.update_secondary_contact(Vector2.ZERO, 0.0, sign_dir, dt, darkness, reduced_effects, false)
		oar_water.update_blade_drips(Vector2.INF, to_global(Vector2(0, surface_y)).y, 0.0, dt, darkness, reduced_effects)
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
	var shape := Transform2D(0.0, Vector2(length_scale, -sign_dir * 0.78 * OAR_WIDTH_COMP), 0.0, Vector2.ZERO)
	oar.transform = Transform2D(axis.angle(), grip) * shape * Transform2D(-oar_axis.angle(), Vector2.ZERO)
	working_handle.transform = oar.transform
	var split := grip.distance_to(pin) / length_scale
	var exterior := oar.material as ShaderMaterial
	var surf_wy := to_global(Vector2(0, surface_y)).y
	exterior.set_shader_parameter("rowlock_px", split)
	exterior.set_shader_parameter("surface_world_y", surf_wy)
	interior.set_shader_parameter("rowlock_px", split)
	var blade_base := vessel_root.transform * (oar.transform * (OAR_BLADE_START - OAR_GRIP))
	var tip := vessel_root.transform * blade
	var water_depth := maxf(0.0, tip.y - surface_y)
	if water_depth > 1.0:
		_near_blade_wetness = 1.0
	else:
		_near_blade_wetness = maxf(0.0, _near_blade_wetness - dt * 0.55)
	_sync_oar_shader_env(exterior, _near_blade_wetness, darkness)
	_sync_oar_shader_env(interior, 0.0, darkness)
	var contact := blade_base.lerp(tip, clampf(inverse_lerp(blade_base.y, tip.y, surface_y), 0.0, 1.0))
	contact.y = surface_y
	var transition := oar_water.update_contact(to_global(contact), water_depth, sign_dir, dt, darkness, reduced_effects, is_rowing)
	oar_water.update_secondary_contact(Vector2.ZERO, 0.0, sign_dir, dt, darkness, reduced_effects, false)
	oar_water.update_blade_drips(to_global(tip), surf_wy, _near_blade_wetness if water_depth <= 0.5 else 0.0, dt, darkness, reduced_effects)
	if reduced_effects or not is_rowing:
		oar_splash_particles.emitting = false
	elif transition != 0:
		oar_splash_particles.position = contact
		oar_splash_particles.initial_velocity_min = 24.0 if transition > 0 else 14.0
		oar_splash_particles.initial_velocity_max = 48.0 if transition > 0 else 28.0
		oar_splash_particles.restart()

func _load_boat_angle_assets() -> void:
	_angle_manifest.clear()
	_angle_textures.clear()
	var man_path := TravelResourceResolver.resolve_travel_asset("assets/art/v4_3d2d/boat_angles/boat_angles_manifest.json")
	if FileAccess.file_exists(man_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(man_path))
		if parsed is Dictionary:
			_angle_manifest = parsed
	var angles_dict: Dictionary = _angle_manifest.get("angles", {})
	for slug in ["11", "22", "33", "45", "56", "67", "78", "90"]:
		var spec: Dictionary = angles_dict.get(slug, {})
		var hull_fn := String(spec.get("hull", "v4_boat_angle_%s.png" % slug))
		var front_fn := String(spec.get("front", "v4_boat_angle_%s_front.png" % slug))
		var hp := TravelResourceResolver.resolve_travel_asset("assets/art/v4_3d2d/boat_angles/" + hull_fn)
		var fp := TravelResourceResolver.resolve_travel_asset("assets/art/v4_3d2d/boat_angles/" + front_fn)
		var htex := TravelResourceResolver.load_image_texture_safe(hp, true, false)
		var ftex := TravelResourceResolver.load_image_texture_safe(fp, true, false)
		if htex != null:
			var bottom_local_y := float(spec.get("waterline_y", 23.9)) + 10.0
			var himg := htex.get_image()
			if himg != null and not himg.is_empty():
				var ur := himg.get_used_rect()
				if ur.size.y > 4:
					bottom_local_y = float(ur.end.y) - float(himg.get_height()) * 0.5
			_angle_textures[slug] = {
				"hull": htex,
				"front": ftex if ftex != null else htex,
				"bottom_local_y": bottom_local_y,
			}

func _slug_for_angle_bucket(bucket_deg: float) -> String:
	if bucket_deg >= 84.375:
		return "90"
	elif bucket_deg >= 73.125:
		return "78"
	elif bucket_deg >= 61.875:
		return "67"
	elif bucket_deg >= 50.625:
		return "56"
	elif bucket_deg >= 39.375:
		return "45"
	elif bucket_deg >= 28.125:
		return "33"
	elif bucket_deg >= 16.875:
		return "22"
	elif bucket_deg >= 5.625:
		return "11"
	return "00"

func _seat_contact_for_dir(entry: Dictionary, action: String, dir_str: String) -> Vector2:
	var points: Dictionary = _grips.get("support", {}).get(entry.hero_key, {}).get(dir_str, {})
	var point: Array = points.get(action, [])
	if point.size() == 2:
		return Vector2(point[0], point[1])
	return TravelSpriteAdapter.pose_registration(entry.id, action, dir_str).pivot

func _crew_scale_metric(hero_id: String, reference_height: float, frames: SpriteFrames, anim_name: String, pixels_per_m: float) -> float:
	if reference_height <= 1.0 or pixels_per_m <= 1.0:
		return TravelSpriteAdapter.compute_uniform_scale_for_sprite(frames, anim_name, SEATED_TARGET_HEIGHT_PX)
	return TravelSpriteAdapter.get_boat_stature_m(hero_id) * pixels_per_m / reference_height

func _painted_dual_grips(entry: Dictionary, dir_str: String) -> Array[Vector2]:
	## Returns [left_hand_local, right_hand_local] in vessel_root coordinates from verified painted fists.
	var spr: AnimatedSprite2D = entry["sprite"]
	var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tex == null:
		return []
	var dual_hero: Dictionary = (_grips.get("dual_grips", {}) as Dictionary).get(entry.hero_key, {})
	var frames_arr: Array = dual_hero.get(dir_str, [])
	if spr.frame < frames_arr.size():
		var pair: Array = frames_arr[spr.frame]
		if pair.size() == 2:
			var p_l: Array = pair[0]
			var p_r: Array = pair[1]
			var sz := tex.get_size()
			var g_l := spr.transform * ((Vector2(float(p_l[0]), float(p_l[1])) - Vector2.ONE * 0.5) * sz + spr.offset)
			var g_r := spr.transform * ((Vector2(float(p_r[0]), float(p_r[1])) - Vector2.ONE * 0.5) * sz + spr.offset)
			return [g_l, g_r]
	# Fallback for 11.25 deg (`row_w`/`row_e`): use verified single painted grip + slight far-hand offset
	var single_arr: Array = (_grips.get(entry.hero_key, {}) as Dictionary).get(dir_str, [])
	if spr.frame < single_arr.size():
		var pt: Array = single_arr[spr.frame]
		var sz := tex.get_size()
		var g_main := spr.transform * ((Vector2(float(pt[0]), float(pt[1])) - Vector2.ONE * 0.5) * sz + spr.offset)
		var g_far := g_main + Vector2(-4.0 if dir_str == "w" else 4.0, -5.0)
		var out_pair: Array[Vector2] = []
		if dir_str == "w":
			out_pair.append(g_far)
			out_pair.append(g_main)
		else:
			out_pair.append(g_main)
			out_pair.append(g_far)
		return out_pair
	return []

func _place_split_oar(outboard: Sprite2D, inboard: Sprite2D, grip: Vector2, pin: Vector2, blade_tip: Vector2,
		z_out: int, z_in: int, flip_y_sign: float, blade_wet: float, darkness: float, oar_surface_world_y: float) -> void:
	## Draws one continuous physical HD oak oar split cleanly at the rowlock (`pin`):
	## - `inboard` spans strictly `grip -> pin` (touches painted hand and rowlock with 0 px error)
	## - `outboard` spans strictly `pin -> blade_tip` (pivots at the exact rowlock into the water)
	var oar_axis := OAR_TIP - OAR_GRIP
	var oar_len_tex := maxf(1.0, oar_axis.length())
	var base_rot := -oar_axis.angle()

	# Inboard shaft: grip -> pin
	var in_vec := pin - grip
	var in_dist := maxf(4.0, in_vec.length())
	var total_nominal := maxf(in_dist + pin.distance_to(blade_tip), 32.0)
	var in_scale := total_nominal / oar_len_tex
	var in_split := in_dist / in_scale
	inboard.visible = true
	inboard.z_index = z_in
	inboard.transform = Transform2D(in_vec.angle(), grip) * Transform2D(0.0, Vector2(in_scale, flip_y_sign * 0.70 * OAR_WIDTH_COMP), 0.0, Vector2.ZERO) * Transform2D(base_rot, Vector2.ZERO)
	if inboard.material is ShaderMaterial:
		var imat := inboard.material as ShaderMaterial
		imat.set_shader_parameter("inboard", true)
		imat.set_shader_parameter("rowlock_px", in_split)
		_sync_oar_shader_env(imat, 0.0, darkness)

	# Outboard shaft + blade: pin -> blade_tip
	var out_vec := blade_tip - pin
	var out_dist := maxf(16.0, out_vec.length())
	var out_scale := total_nominal / oar_len_tex
	var out_split := maxf(0.0, oar_len_tex - out_dist / out_scale)
	var out_origin := pin - out_vec.normalized() * (out_split * out_scale)
	outboard.visible = true
	outboard.z_index = z_out
	outboard.transform = Transform2D(out_vec.angle(), out_origin) * Transform2D(0.0, Vector2(out_scale, flip_y_sign * 0.76 * OAR_WIDTH_COMP), 0.0, Vector2.ZERO) * Transform2D(base_rot, Vector2.ZERO)
	if outboard.material is ShaderMaterial:
		var omat := outboard.material as ShaderMaterial
		omat.set_shader_parameter("inboard", false)
		omat.set_shader_parameter("rowlock_px", out_split)
		omat.set_shader_parameter("water_contact", true)
		omat.set_shader_parameter("surface_world_y", oar_surface_world_y)
		_sync_oar_shader_env(omat, blade_wet, darkness)

func _local_water_y_at(local_x: float) -> float:
	return _active_wl_mid_y + local_x * _active_wl_slope

func _apply_boat_angle_visuals(bucket_deg: float, sign_dir: float, is_rowing: bool, is_reversing: bool, dt: float, darkness: float, reduced_effects: bool) -> void:
	var slug := _slug_for_angle_bucket(bucket_deg)
	var use_3d_angle := (slug != "00" and _angle_textures.has(slug))
	if not use_3d_angle:
		_active_wl_slope = 0.0
		_active_wl_mid_y = surface_y
		if _active_angle_slug != "00":
			_active_angle_slug = "00"
			if _base_hull_tex != null:
				hull_sprite.texture = _base_hull_tex
				hull_sprite.scale = Vector2.ONE * HULL_SCALE
				hull_sprite.position = Vector2(0, 4)
				if hull_front:
					hull_front.texture = _base_hull_tex
					hull_front.scale = Vector2.ONE * HULL_SCALE
					hull_front.position = Vector2(0, 4)
					hull_front.z_index = 8
					if hull_front.material is ShaderMaterial:
						(hull_front.material as ShaderMaterial).set_shader_parameter("hull_foreground", true)
				if hull_reflection:
					hull_reflection.texture = _base_hull_tex
					hull_reflection.scale = Vector2(HULL_SCALE, HULL_SCALE * REFLECTION_DEPTH)
					if hull_reflection.material is ShaderMaterial:
						var base_h := float(_base_hull_tex.get_height()) * HULL_SCALE
						(hull_reflection.material as ShaderMaterial).set_shader_parameter("waterline_uv", 0.5 + (WATERLINE_Y - 4.0) / maxf(1.0, base_h))
			if keel_contact:
				keel_contact.scale.x = 1.0
			if far_oar_outboard:
				far_oar_outboard.visible = false
			if far_working_handle:
				far_working_handle.visible = false
			if far_oar_splash_particles:
				far_oar_splash_particles.emitting = false
			bow_lantern.face(sign_dir)
			_apply_facing()
		return

	var pack: Dictionary = _angle_textures[slug]
	var ang_spec: Dictionary = (_angle_manifest.get("angles", {}) as Dictionary).get(slug, {})
	var htex: Texture2D = pack["hull"]
	var ftex: Texture2D = pack["front"]
	var bottom_local_y: float = float(pack.get("bottom_local_y", 34.0))
	var base_px_per_m: float = (float(_base_hull_tex.get_width()) if _base_hull_tex != null else 360.0) * HULL_SCALE / HULL_LENGTH_M
	var src_px_per_m := float(ang_spec.get("px_per_m", 82.6))
	var ang_scale := clampf(base_px_per_m / maxf(40.0, src_px_per_m), 0.72, 1.05)
	var hull_y_off := WATERLINE_Y - bottom_local_y * ang_scale + 2.0
	var flip_x := (sign_dir < 0.0) and (slug != "90")
	var x_flip_mul := -1.0 if flip_x else 1.0

	if _active_angle_slug != slug:
		_active_angle_slug = slug
		hull_sprite.texture = htex
		hull_sprite.scale = Vector2.ONE * ang_scale
		hull_sprite.position = Vector2(0.0, hull_y_off)
		if hull_front:
			hull_front.texture = ftex
			hull_front.scale = Vector2.ONE * ang_scale
			hull_front.position = Vector2(0.0, hull_y_off)
			hull_front.z_index = 8
			if hull_front.material is ShaderMaterial:
				(hull_front.material as ShaderMaterial).set_shader_parameter("hull_foreground", false)
		if hull_reflection:
			hull_reflection.texture = htex
			hull_reflection.scale = Vector2(ang_scale, ang_scale * REFLECTION_DEPTH)
			if hull_reflection.material is ShaderMaterial:
				(hull_reflection.material as ShaderMaterial).set_shader_parameter("waterline_uv", clampf(0.5 + bottom_local_y / maxf(1.0, float(htex.get_height())), 0.52, 0.98))
	else:
		hull_sprite.position.y = hull_y_off
		if hull_front:
			hull_front.position.y = hull_y_off

	hull_sprite.flip_h = flip_x
	if hull_front:
		hull_front.flip_h = flip_x
	if hull_reflection:
		hull_reflection.flip_h = flip_x

	# Compute exact 3D->2D diagonal waterline slope from projected bow & stern keel anchors!
	var bow_arr: Array = ang_spec.get("bow_px", [150.0, 0.0])
	var stern_arr: Array = ang_spec.get("stern_px", [-150.0, 0.0])
	var bow_sx := float(bow_arr[0]) * ang_scale * x_flip_mul
	var bow_sy := float(bow_arr[1]) * ang_scale + hull_y_off
	var stern_sx := float(stern_arr[0]) * ang_scale * x_flip_mul
	var stern_sy := float(stern_arr[1]) * ang_scale + hull_y_off
	var dx_hull := bow_sx - stern_sx
	var dy_hull := bow_sy - stern_sy
	if absf(dx_hull) > 24.0 and bucket_deg < 82.0:
		var raw_slope := clampf(dy_hull / dx_hull, -0.26, 0.26)
		var diag_fade := smoothstep(24.0, 96.0, absf(dx_hull))
		_active_wl_slope = raw_slope * diag_fade
		# Anchor stern corner directly onto surface_y so bow rises organically along exact perspective water plane!
		_active_wl_mid_y = surface_y - stern_sx * _active_wl_slope
	else:
		_active_wl_slope = 0.0
		_active_wl_mid_y = surface_y

	# Adapt keel water contact width dynamically from full length (0 deg) to beam width (90 deg)
	if keel_contact:
		var used_w := float(ang_spec.get("used_width_px", 360.0)) * ang_scale
		keel_contact.scale.x = clampf(used_w / 355.0, 0.42, 1.04)

	# Seat authentic 8-direction crew sprites + grounded thwart contact shadows sorted back-to-front!
	var seat_arr: Array = ang_spec.get("seats", [])
	var sorted_crew: Array[Dictionary] = []
	for entry in seated_nodes:
		var sidx := int(entry.get("model_seat_idx", 0))
		var sd: Dictionary = seat_arr[sidx] if sidx < seat_arr.size() else {"x": 0.0, "y": -10.3, "cam_dist": 10.46}
		sorted_crew.append({"entry": entry, "sd": sd})
	sorted_crew.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float((a["sd"] as Dictionary).get("cam_dist", 10.46)) > float((b["sd"] as Dictionary).get("cam_dist", 10.46))
	)

	var hook_arr: Array = ang_spec.get("lantern_hook", ang_spec.get("lantern", [120.0, -90.0, 11.2]))
	if hook_arr.size() >= 2 and bow_lantern != null:
		var hx := float(hook_arr[0]) * ang_scale * x_flip_mul
		var hy := float(hook_arr[1]) * ang_scale + hull_y_off
		var h_dist := float(hook_arr[2]) if hook_arr.size() >= 3 else 11.2
		var h_persp := clampf(10.46 / maxf(7.8, h_dist), 0.78, 1.12)
		var lan_z := 9 if bucket_deg < 61.875 else 1
		bow_lantern.mount_on_3d_davit(Vector2(hx, hy), h_persp, sign_dir, lan_z)

	const CREW_Z_SLOTS := [2, 4, 6, 7]
	var rower_entry: Dictionary = {}
	var rower_dir := "s"
	var rower_z := 4
	var rower_is_drawn_row := false

	for si in range(sorted_crew.size()):
		var item: Dictionary = sorted_crew[si]
		var entry: Dictionary = item["entry"]
		var sd: Dictionary = item["sd"]
		var spr: AnimatedSprite2D = entry["sprite"]
		var seat_sh: Sprite2D = entry.get("seat_shadow")
		var sf: SpriteFrames = entry["sprite_frames"]
		var sx_px := float(sd.get("x", 0.0)) * ang_scale * x_flip_mul
		var sy_px := float(sd.get("y", -10.3)) * ang_scale + hull_y_off
		var cam_d := float(sd.get("cam_dist", 10.46))
		var depth_persp := clampf(10.46 / maxf(7.8, cam_d), 0.84, 1.15)
		var is_rower := bool(entry["is_rower"])

		var dir_str := ""
		if bucket_deg < 16.875:
			dir_str = ("w" if (sign_dir > 0.0) else "e") if is_rower else ("e" if (sign_dir > 0.0) else "w")
		elif bucket_deg < 61.875:
			dir_str = ("sw" if (sign_dir > 0.0) else "se") if is_rower else ("ne" if (sign_dir > 0.0) else "nw")
		else:
			dir_str = "s" if is_rower else "n"

		var want_row := (row_strength >= 0.15) and is_rower and sf.has_animation("row_" + dir_str) and sf.get_frame_count("row_" + dir_str) >= 6
		var anim_pick := ("row_" + dir_str) if want_row else ("seat_" + dir_str)
		if not sf.has_animation(anim_pick) or sf.get_frame_count(anim_pick) == 0:
			anim_pick = "seat_e" if sf.has_animation("seat_e") else sf.get_animation_names()[0]
			want_row = false

		spr.animation = anim_pick
		spr.flip_h = false
		var frame_cnt := sf.get_frame_count(anim_pick)
		if want_row and frame_cnt > 1:
			spr.frame = int(fposmod(row_phase, TAU) / TAU * frame_cnt)
		else:
			spr.frame = 0

		var action_key := "row" if want_row else "seat"
		var pose := TravelSpriteAdapter.pose_registration(entry["id"], action_key, dir_str)
		var sc_f := _crew_scale_metric(entry["id"], float(pose.reference), sf, anim_pick, base_px_per_m) * depth_persp
		spr.scale = Vector2.ONE * sc_f
		var tex_f := sf.get_frame_texture(anim_pick, spr.frame)
		var support := _seat_contact_for_dir(entry, action_key, dir_str)
		spr.offset = (Vector2.ONE * 0.5 - support) * tex_f.get_size() if tex_f != null else Vector2.ZERO
		spr.position = Vector2(sx_px, sy_px)
		var z_slot: int = CREW_Z_SLOTS[mini(si, CREW_Z_SLOTS.size() - 1)]
		spr.z_index = z_slot
		if seat_sh:
			seat_sh.position = Vector2(sx_px, sy_px + 2.0)
			seat_sh.scale = Vector2(0.92, 0.78) * depth_persp
			seat_sh.z_index = maxi(1, z_slot - 1)
			seat_sh.visible = true
		entry["heading"] = dir_str
		spr.show()

		if is_rower:
			rower_entry = entry
			rower_dir = dir_str
			rower_z = z_slot
			rower_is_drawn_row = want_row

	# Dual physical HD oak oars strictly synchronized with painted hands -> 3D rowlocks -> water + dual ripples/splashes/drips!
	var rp_arr: Array = ang_spec.get("rowlock_port", [-68.0, -22.0, 10.4])
	var rs_arr: Array = ang_spec.get("rowlock_stbd", [68.0, -22.0, 9.8])
	var p_pin := Vector2(float(rp_arr[0]) * ang_scale * x_flip_mul, float(rp_arr[1]) * ang_scale + hull_y_off)
	var s_pin := Vector2(float(rs_arr[0]) * ang_scale * x_flip_mul, float(rs_arr[1]) * ang_scale + hull_y_off)
	var p_dist := float(rp_arr[2]) if rp_arr.size() >= 3 else 10.4
	var s_dist := float(rs_arr[2]) if rs_arr.size() >= 3 else 9.8

	if oar_sprites.size() >= 1:
		oar_sprites[0].visible = false

	var surf_wy := to_global(Vector2(0, surface_y)).y
	var hands_pair: Array[Vector2] = []
	if rower_is_drawn_row and not rower_entry.is_empty():
		hands_pair = _painted_dual_grips(rower_entry, rower_dir)
	if hands_pair.size() == 2 and oar_sprites.size() >= 2 and working_handle != null and far_oar_outboard != null and far_working_handle != null:
		var left_pin := p_pin if p_pin.x <= s_pin.x else s_pin
		var right_pin := s_pin if p_pin.x <= s_pin.x else p_pin
		var left_dist := p_dist if p_pin.x <= s_pin.x else s_dist
		var right_dist := s_dist if p_pin.x <= s_pin.x else p_dist
		var left_grip := hands_pair[0]
		var right_grip := hands_pair[1]

		var phase_n := fposmod(row_phase, TAU) / TAU
		var power := smoothstep(0.08, 0.24, phase_n) * (1.0 - smoothstep(0.52, 0.74, phase_n))
		var pull := power * row_strength
		var sweep := sin(row_phase) * (0.42 if not is_reversing else -0.42) * row_strength
		var t90 := clampf(bucket_deg / 90.0, 0.0, 1.0)

		var symmetric_flanks := (bucket_deg >= 73.125) or (absf(left_dist - right_dist) < 0.38)
		var left_is_far := (not symmetric_flanks) and (left_dist > right_dist)
		var right_is_far := (not symmetric_flanks) and (right_dist > left_dist)

		var left_dir := left_grip.direction_to(left_pin)
		var right_dir := right_grip.direction_to(right_pin)
		var left_out_dir := Vector2(minf(left_dir.x, -0.42), clampf(left_dir.y, 0.42, 0.88)).normalized()
		var right_out_dir := Vector2(maxf(right_dir.x, 0.42), clampf(right_dir.y, 0.42, 0.88)).normalized()
		var plunge_bias := lerpf(-0.16, 0.24, pull)
		left_out_dir = (left_out_dir + Vector2(sweep * 0.20, plunge_bias)).normalized()
		right_out_dir = (right_out_dir + Vector2(-sweep * 0.20, plunge_bias)).normalized()

		# Compute exact perspective-matched water surface Y at EACH oar's flank so BOTH blades visibly
		# plunge ~14px INTO the water on power pull and lift cleanly ~8px ABOVE water on recovery!
		var left_wl_y := _local_water_y_at(left_pin.x + left_out_dir.x * 58.0) - (10.0 if left_is_far else (24.0 * t90))
		var right_wl_y := _local_water_y_at(right_pin.x + right_out_dir.x * 58.0) - (10.0 if right_is_far else (24.0 * t90))
		var left_pin_y := (vessel_root.transform * left_pin).y
		var right_pin_y := (vessel_root.transform * right_pin).y
		var left_trans := maxf(vessel_root.transform.basis_xform(left_out_dir).y, 0.28)
		var right_trans := maxf(vessel_root.transform.basis_xform(right_out_dir).y, 0.28)

		var left_lift_r := clampf((left_wl_y - left_pin_y - 7.5) / left_trans, 44.0, 92.0)
		var left_dip_r := clampf((left_wl_y - left_pin_y + 15.0) / left_trans, left_lift_r + 14.0, 138.0)
		var right_lift_r := clampf((right_wl_y - right_pin_y - 7.5) / right_trans, 44.0, 92.0)
		var right_dip_r := clampf((right_wl_y - right_pin_y + 15.0) / right_trans, right_lift_r + 14.0, 138.0)

		var left_reach := lerpf(left_lift_r, left_dip_r, pull) * (0.76 if left_is_far else 1.0)
		var right_reach := lerpf(right_lift_r, right_dip_r, pull) * (0.76 if right_is_far else 1.0)
		var left_tip := left_pin + left_out_dir * left_reach
		var right_tip := right_pin + right_out_dir * right_reach
		if left_is_far:
			left_tip.y = minf(left_tip.y, left_wl_y + 10.0)
		if right_is_far:
			right_tip.y = minf(right_tip.y, right_wl_y + 10.0)

		var z_in_near := mini(rower_z + 1, 7)
		var z_in_far := maxi(rower_z - 1, 1) if bucket_deg < 61.875 else mini(rower_z + 1, 7)
		var z_out_left := -1 if left_is_far else 10
		var z_out_right := -1 if right_is_far else 10

		var left_local := vessel_root.transform * left_tip
		var right_local := vessel_root.transform * right_tip
		var left_depth := maxf(0.0, left_local.y - left_wl_y)
		var right_depth := maxf(0.0, right_local.y - right_wl_y)

		var pri_local := right_local if not right_is_far else left_local
		var pri_wl_y := right_wl_y if not right_is_far else left_wl_y
		var pri_depth := right_depth if not right_is_far else left_depth
		var sec_local := left_local if not right_is_far else right_local
		var sec_wl_y := left_wl_y if not right_is_far else right_wl_y
		var sec_depth := left_depth if not right_is_far else right_depth
		var secondary_is_far := left_is_far if not right_is_far else right_is_far

		if pri_depth > 1.0:
			_near_blade_wetness = 1.0
		else:
			_near_blade_wetness = maxf(0.0, _near_blade_wetness - dt * 0.55)
		if sec_depth > 1.0:
			_far_blade_wetness = 1.0
		else:
			_far_blade_wetness = maxf(0.0, _far_blade_wetness - dt * 0.55)

		var left_wet := _far_blade_wetness if not right_is_far else _near_blade_wetness
		var right_wet := _near_blade_wetness if not right_is_far else _far_blade_wetness
		_place_split_oar(far_oar_outboard, far_working_handle, left_grip, left_pin, left_tip, z_out_left, z_in_far if left_is_far else z_in_near, 1.0, left_wet, darkness, to_global(Vector2(0, left_wl_y)).y)
		_place_split_oar(oar_sprites[1], working_handle, right_grip, right_pin, right_tip, z_out_right, z_in_far if right_is_far else z_in_near, -1.0, right_wet, darkness, to_global(Vector2(0, right_wl_y)).y)

		# Primary oar ripples, splash burst & recovery drips at exact local waterline
		var pri_contact := Vector2(pri_local.x, pri_wl_y)
		var pri_trans := oar_water.update_contact(to_global(pri_contact), pri_depth, sign_dir, dt, darkness, reduced_effects, is_rowing)
		oar_water.update_blade_drips(to_global(pri_local), to_global(Vector2(0, pri_wl_y)).y, _near_blade_wetness if pri_depth <= 0.5 else 0.0, dt, darkness, reduced_effects)
		if reduced_effects or not is_rowing:
			oar_splash_particles.emitting = false
		elif pri_trans != 0:
			oar_splash_particles.position = pri_contact
			oar_splash_particles.initial_velocity_min = 24.0 if pri_trans > 0 else 14.0
			oar_splash_particles.initial_velocity_max = 48.0 if pri_trans > 0 else 28.0
			oar_splash_particles.restart()

		# Secondary (opposite-side) oar ripples & splash burst!
		var sec_contact := Vector2(sec_local.x, sec_wl_y)
		var sec_trans := oar_water.update_secondary_contact(to_global(sec_contact), sec_depth, -sign_dir if symmetric_flanks else sign_dir, dt, darkness, reduced_effects, is_rowing)
		if far_oar_splash_particles:
			far_oar_splash_particles.z_index = -1 if secondary_is_far else 7
			if reduced_effects or not is_rowing:
				far_oar_splash_particles.emitting = false
			elif sec_trans != 0:
				far_oar_splash_particles.position = sec_contact
				far_oar_splash_particles.initial_velocity_min = 20.0 if sec_trans > 0 else 12.0
				far_oar_splash_particles.initial_velocity_max = 40.0 if sec_trans > 0 else 24.0
				far_oar_splash_particles.restart()
	else:
		if oar_sprites.size() >= 2:
			oar_sprites[1].visible = false
		if working_handle:
			working_handle.visible = false
		if far_oar_outboard:
			far_oar_outboard.visible = false
		if far_working_handle:
			far_working_handle.visible = false
		oar_splash_particles.emitting = false
		if far_oar_splash_particles:
			far_oar_splash_particles.emitting = false
		oar_water.update_contact(Vector2.ZERO, 0.0, sign_dir, dt, darkness, reduced_effects, false)
		oar_water.update_secondary_contact(Vector2.ZERO, 0.0, sign_dir, dt, darkness, reduced_effects, false)
		oar_water.update_blade_drips(Vector2.INF, surf_wy, 0.0, dt, darkness, reduced_effects)

	# Kelvin V-wake anchor tracks the curved stern transom cleanly from 0 -> 90 deg!
	if wake_sprite:
		var t90 := clampf(bucket_deg / 90.0, 0.0, 1.0)
		var stern_anchor_x := lerpf(stern_sx - 128.0 * sign_dir, 0.0, smoothstep(0.42, 0.96, t90))
		var stern_anchor_y := surface_y + lerpf(6.0, 44.0, smoothstep(0.18, 1.0, t90))
		wake_sprite.position = Vector2(stern_anchor_x, stern_anchor_y)
		wake_sprite.rotation = 0.0
		wake_sprite.scale = Vector2(lerpf(1.06, 0.64, t90), lerpf(0.96, 1.24, t90))

func update_vessel(anchor: Vector2, p_facing: int, weather: TravelWeather, clock: TravelClock, tide: TravelTide, is_rowing: bool, dt: float = 0.016, vis_env: Dictionary = {}, dock_calm_factor: float = 0.0, boat_proj: Dictionary = {}) -> void:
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
	var target_x := float(boat_proj.get("world_x", anchor.x)) if not boat_proj.is_empty() else anchor.x
	var target_y := float(boat_proj.get("waterline_y", BOAT_BASE_Y + tide_offset_y)) if not boat_proj.is_empty() else (BOAT_BASE_Y + tide_offset_y)
	current_depth_scale = clampf(float(boat_proj.get("scale", 1.0)), 0.20, 1.05) if not boat_proj.is_empty() else 1.0
	current_heading_deg = clampf(float(boat_proj.get("heading_deg", 0.0)), 0.0, 90.0) if not boat_proj.is_empty() else 0.0
	current_angle_bucket = float(boat_proj.get("angle_bucket_deg", 0.0)) if not boat_proj.is_empty() else 0.0
	var is_reversing_d := bool(boat_proj.get("is_reversing_depth", false)) if not boat_proj.is_empty() else false
	position = Vector2(target_x, target_y)
	scale = Vector2.ONE * current_depth_scale
	vessel_root.position = Vector2(0.0, wave_y)
	vessel_root.rotation = clampf(raw_pitch, deg_to_rad(-4.5), deg_to_rad(4.5))
	surface_y = WATERLINE_Y + wave_y * 0.18
	keel_contact.position.y = surface_y + 2.0
	if hull_reflection.texture:
		hull_reflection.position.y = surface_y + hull_reflection.texture.get_height() * hull_reflection.scale.y * 0.5

	var darkness := clock.get_ambient_darkness()
	var tint: Color = vis_env.get("env_tint", Color.WHITE)
	_last_env_tint = tint
	var ldir_x: float = float(vis_env.get("light_dir_x", 0.0))
	var sea_mid: Color = vis_env.get("water_mid", Color(0.14, 0.38, 0.48, 1.0))

	if is_rowing:
		var phase_dir := -1.0 if is_reversing_d else 1.0
		row_phase += dt * (3.2 + chop * 0.8) * phase_dir
	row_strength = move_toward(row_strength, 1.0 if is_rowing else 0.0, dt * 4.0)
	var effective_facing := int(boat_proj.get("turn_facing", facing_dir)) if (not boat_proj.is_empty() and current_angle_bucket >= 5.625) else facing_dir
	var sign_dir := -1.0 if effective_facing == TravelTypes.Direction.RETURN else 1.0

	if current_angle_bucket >= 5.625 and _angle_textures.has(_slug_for_angle_bucket(current_angle_bucket)):
		_apply_boat_angle_visuals(current_angle_bucket, sign_dir, is_rowing, is_reversing_d, dt, darkness, weather.reduced_effects)
	else:
		_apply_boat_angle_visuals(0.0, sign_dir, is_rowing, false, dt, darkness, weather.reduced_effects)
		var hands := Vector2.INF
		for entry in seated_nodes:
			var drawn := _present_crew_pose(entry, row_strength >= 0.15)
			if entry["is_rower"] and drawn:
				hands = _painted_grip(entry)
		_present_oars(hands, sign_dir, is_rowing, weather.reduced_effects, dt, darkness)

	# Update hanging bow lantern, volumetric fog halo, ember motes & shimmering water glint
	var lantern_on := darkness > 0.20 or weather.fog_density > 0.25 or clock.is_night_or_dusk()
	var lantern_glow := bow_lantern.update_lantern(dt, vessel_root.rotation, pitch_rate, bob_time, wave_y,
		WATERLINE_Y, darkness, weather.fog_density, lantern_on, weather.reduced_effects, tint)
	last_lantern_glow = lantern_glow
	_last_oar_lantern_glow = lantern_glow * 0.55

	# Drive shader-based Kelvin V-wake & hull waterline contact collar/shadow/bow-wave VFX
	var head_norm := clampf(current_heading_deg / 90.0, 0.0, 1.0)
	var red_f := 1.0 if weather.reduced_effects else 0.0
	var rev_f := 1.0 if is_reversing_d else 0.0
	var foam_env := Color(
		clampf(tint.r * 0.96, 0.35, 1.0),
		clampf(tint.g * 0.98, 0.40, 1.0),
		clampf(tint.b * 1.00, 0.48, 1.0),
		1.0
	)
	if wake_sprite:
		wake_sprite.visible = row_strength > 0.015
		if current_angle_bucket < 5.625:
			wake_sprite.position = Vector2(-218.0 * sign_dir, surface_y + 2.0)
			wake_sprite.rotation = 0.0
			wake_sprite.scale = Vector2(1.08 + chop * 0.16 + row_strength * 0.14, 0.98 + chop * 0.14)
		wake_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if wake_sprite.material is ShaderMaterial:
			var wm := wake_sprite.material as ShaderMaterial
			wm.set_shader_parameter("row_strength", row_strength)
			wm.set_shader_parameter("heading_norm", head_norm)
			wm.set_shader_parameter("facing_sign", sign_dir)
			wm.set_shader_parameter("is_reversing", rev_f)
			wm.set_shader_parameter("chop", chop)
			wm.set_shader_parameter("darkness", darkness)
			wm.set_shader_parameter("light_dir_x", ldir_x)
			wm.set_shader_parameter("reduced_effects", red_f)
			wm.set_shader_parameter("waterline_shear", clampf(_active_wl_slope * 1.4, -0.45, 0.45))
			wm.set_shader_parameter("water_tint", sea_mid)
			wm.set_shader_parameter("foam_tint", foam_env)

	if keel_contact:
		var idle_pulse := 1.0 + 0.024 * sin(bob_time * 2.4) + row_strength * 0.04
		var base_kx := keel_contact.scale.x if current_angle_bucket >= 5.625 else 1.0
		keel_contact.position.y = _active_wl_mid_y + 2.0
		keel_contact.scale = Vector2(base_kx * idle_pulse, 1.0 + 0.04 * cos(bob_time * 2.0))
		keel_contact.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if keel_contact.material is ShaderMaterial:
			var km := keel_contact.material as ShaderMaterial
			var keel_shear := _active_wl_slope * (220.0 * keel_contact.scale.x) / maxf(24.0, 72.0 * keel_contact.scale.y)
			km.set_shader_parameter("row_strength", row_strength)
			km.set_shader_parameter("heading_norm", head_norm)
			km.set_shader_parameter("facing_sign", sign_dir)
			km.set_shader_parameter("is_reversing", rev_f)
			km.set_shader_parameter("chop", chop)
			km.set_shader_parameter("darkness", darkness)
			km.set_shader_parameter("light_dir_x", ldir_x)
			km.set_shader_parameter("reduced_effects", red_f)
			km.set_shader_parameter("lantern_warmth", lantern_glow)
			km.set_shader_parameter("waterline_shear", clampf(keel_shear, -0.58, 0.58))
			km.set_shader_parameter("water_tint", sea_mid)
			km.set_shader_parameter("foam_tint", foam_env)

	# Subtle bow sea-spray bursts when slicing through choppy wind/rain/storm (OFF when calm, parked, or reduced_effects!)
	if bow_spray_particles:
		var want_spray := (not weather.reduced_effects) and is_rowing and (not is_reversing_d) and chop > 0.28 and row_strength > 0.35
		if not want_spray:
			bow_spray_particles.emitting = false
			_bow_spray_cd = 0.0
		elif dt > 0.0:
			_bow_spray_cd -= dt
			if _bow_spray_cd <= 0.0:
				var bow_spray_x := lerpf(154.0 * sign_dir, 0.0, head_norm)
				var bow_spray_y := surface_y - lerpf(4.0, 10.0, head_norm)
				bow_spray_particles.position = Vector2(bow_spray_x, bow_spray_y)
				bow_spray_particles.direction = Vector2(-0.38 * sign_dir * (1.0 - head_norm * 0.7), -1.0)
				bow_spray_particles.color = Color(0.92, 0.97, 1.0, lerpf(0.68, 0.42, darkness))
				bow_spray_particles.restart()
				_bow_spray_cd = lerpf(0.85, 0.34, clampf(chop, 0.0, 1.0))

	# Fine animated stern wake foam particles trailing behind the transom when rowing (Review 10832408!)
	if stern_wake_particles:
		var want_stern_p := (not weather.reduced_effects) and row_strength > 0.14
		stern_wake_particles.emitting = want_stern_p
		if want_stern_p:
			var stern_px := lerpf(-148.0 * sign_dir, 0.0, smoothstep(0.45, 0.95, head_norm))
			var stern_py := _active_wl_mid_y + lerpf(3.0, 22.0, smoothstep(0.25, 0.95, head_norm))
			stern_wake_particles.position = Vector2(stern_px, stern_py)
			var dir_x := -sign_dir * (1.0 - head_norm * 0.85) * (1.0 if not is_reversing_d else -0.55)
			var dir_y := lerpf(0.05, 1.0, smoothstep(0.45, 0.95, head_norm))
			stern_wake_particles.direction = Vector2(dir_x, dir_y).normalized()
			stern_wake_particles.color = Color(foam_env.r, foam_env.g, foam_env.b, lerpf(0.66, 0.36, darkness))

	# Synchronize boat + crew + inverted water reflections with environment & calibrated bow lantern radius
	var wet: float = float(vis_env.get("wetness", weather.rain_amount))
	var rim: Color = vis_env.get("rim_color", Color(1.0, 0.92, 0.78, 1.0))
	var rim_s: float = float(vis_env.get("rim_strength", 0.0))
	var sflash: float = float(vis_env.get("storm_flash", 0.0))
	var bow_uv := Vector2.ZERO
	if hull_sprite.texture != null:
		bow_uv = hull_sprite.to_local(lantern_light.global_position) / hull_sprite.texture.get_size() + Vector2(0.5, 0.5)
		if hull_sprite.flip_h:
			bow_uv.x = 1.0 - bow_uv.x
	var refl_tint := Color(sea_mid.r, sea_mid.g, sea_mid.b, lerpf(0.76, 0.48, darkness))
	var refl_amp := 0.015 + chop * 0.016
	if hull_reflection.material is ShaderMaterial:
		var rmat := hull_reflection.material as ShaderMaterial
		rmat.set_shader_parameter("vessel_opacity", 0.90 - darkness * 0.22)
		rmat.set_shader_parameter("water_tint", refl_tint)
		rmat.set_shader_parameter("wave_amp", refl_amp)
		rmat.set_shader_parameter("darkness", darkness)
		rmat.set_shader_parameter("lantern_x_uv", clampf(bow_uv.x, 0.05, 0.95))
		rmat.set_shader_parameter("lantern_strength", lantern_glow * (0.48 + darkness * 0.52))

	var surface_world_y := to_global(Vector2(0.0, _active_wl_mid_y)).y
	var hull_center_wx := to_global(Vector2.ZERO).x
	# Calibrate bow light UV falloff radius for 360x114 (0 deg) vs 640x384 (11..90 deg) so bow glows warmly while stern stays cool lunar night!
	var bow_radius := 0.70 if current_angle_bucket < 5.625 else lerpf(0.36, 0.28, head_norm)
	var bow_glow_mul := 1.0 if current_angle_bucket < 5.625 else lerpf(0.86, 0.72, head_norm)
	for layer: Sprite2D in [hull_sprite, hull_front]:
		if layer == null or not layer.material is ShaderMaterial:
			continue
		var hm := layer.material as ShaderMaterial
		hm.set_shader_parameter("env_tint", tint)
		hm.set_shader_parameter("wetness", maxf(wet, 0.28))
		hm.set_shader_parameter("darkness", darkness)
		hm.set_shader_parameter("rim_color", rim)
		hm.set_shader_parameter("rim_strength", rim_s)
		hm.set_shader_parameter("light_dir_x", ldir_x)
		hm.set_shader_parameter("bow_light_uv", bow_uv)
		hm.set_shader_parameter("bow_light_radius", bow_radius)
		hm.set_shader_parameter("bow_light_strength", lantern_glow * (0.66 + darkness * 0.34) * bow_glow_mul)
		hm.set_shader_parameter("water_surface_world_y", surface_world_y)
		hm.set_shader_parameter("waterline_slope", _active_wl_slope)
		hm.set_shader_parameter("hull_center_world_x", hull_center_wx)
		hm.set_shader_parameter("clip_to_hull_keel", false)
		hm.set_shader_parameter("storm_flash", sflash)
	var use_keel_clip := current_angle_bucket >= 5.625
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		var seat_sh: Sprite2D = entry.get("seat_shadow")
		var cref: Sprite2D = entry.get("crew_refl")
		if seat_sh:
			seat_sh.modulate.a = lerpf(0.82, 0.45, darkness)
		if cref != null and spr != null and spr.visible and spr.sprite_frames != null and spr.sprite_frames.has_animation(spr.animation):
			var ctex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
			if ctex != null:
				cref.texture = ctex
				cref.flip_h = spr.flip_h
				cref.scale = Vector2(spr.scale.x, spr.scale.y * REFLECTION_DEPTH * 0.92)
				var spr_center_local := vessel_root.transform * (spr.position + spr.offset * spr.scale)
				var wl_here := _local_water_y_at(spr_center_local.x)
				var dist_above := maxf(4.0, wl_here - spr_center_local.y)
				cref.position = Vector2(spr_center_local.x, wl_here + dist_above * REFLECTION_DEPTH * 0.92)
				cref.visible = true
				if cref.material is ShaderMaterial:
					var crm := cref.material as ShaderMaterial
					crm.set_shader_parameter("vessel_opacity", 0.76 - darkness * 0.24)
					crm.set_shader_parameter("water_tint", refl_tint)
					crm.set_shader_parameter("wave_amp", refl_amp * 1.15)
					crm.set_shader_parameter("darkness", darkness)
			else:
				cref.visible = false
		elif cref != null:
			cref.visible = false
		if spr and spr.material is ShaderMaterial:
			var sm := spr.material as ShaderMaterial
			sm.set_shader_parameter("env_tint", tint)
			sm.set_shader_parameter("wetness", wet)
			sm.set_shader_parameter("darkness", darkness)
			sm.set_shader_parameter("rim_color", rim)
			sm.set_shader_parameter("rim_strength", rim_s)
			sm.set_shader_parameter("light_dir_x", ldir_x)
			sm.set_shader_parameter("water_surface_world_y", surface_world_y)
			sm.set_shader_parameter("waterline_slope", _active_wl_slope)
			sm.set_shader_parameter("hull_center_world_x", hull_center_wx)
			sm.set_shader_parameter("clip_to_hull_keel", use_keel_clip)
			var distance := spr.global_position.distance_to(lantern_light.global_position)
			sm.set_shader_parameter("local_warm_light", lantern_glow * 0.90 * (1.0 - smoothstep(32.0, 235.0, distance)))
			sm.set_shader_parameter("storm_flash", sflash)
