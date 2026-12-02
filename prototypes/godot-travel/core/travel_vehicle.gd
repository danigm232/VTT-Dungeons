class_name TravelVehicle
extends Node2D
## Renders and animates the single canonical rowboat (`retiro_rowboat_01`) for P3 and R1.
## Seats real hero sprites (`seat_e`/`seat_w`), animates oars, wake, reflection, bow lantern,
## and sea pitch/heave clamped for tabletop readability even in storms.

const BOAT_BASE_Y := 650.0
const SEATED_TARGET_HEIGHT_PX := 82.0

var hull_sprite: Sprite2D
var hull_reflection: Sprite2D
var wake_sprite: Sprite2D
var lantern_sprite: Sprite2D
var lantern_halo: Sprite2D
var oar_sprites: Array[Sprite2D] = []
var seated_nodes: Array[Dictionary] = []

var vessel_root: Node2D
var active: bool = false
var facing_dir: int = TravelTypes.Direction.OUTBOUND
var row_phase: float = 0.0
var bob_time: float = 0.0
var _integration_shader: Shader = null

static var _lantern_glow_tex: Texture2D = null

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
	add_child(vessel_root)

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

	# Bow lantern + soft radial glow
	lantern_halo = Sprite2D.new()
	lantern_halo.texture = _get_lantern_glow_tex()
	lantern_halo.scale = Vector2(1.9, 1.7)
	lantern_halo.position = Vector2(130, -34)
	lantern_halo.z_index = 4
	lantern_halo.modulate.a = 0.0
	vessel_root.add_child(lantern_halo)

	lantern_sprite = Sprite2D.new()
	lantern_sprite.texture = _load_art("rowboat_lantern.png")
	lantern_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lantern_sprite.scale = Vector2(1.35, 1.35)
	lantern_sprite.position = Vector2(130, -34)
	lantern_sprite.z_index = 5
	vessel_root.add_child(lantern_sprite)

	# Two oars (rear & front rower positions)
	var oar_tex := _load_art("rowboat_oar.png")
	for ox in [-34.0, 28.0]:
		var oar := Sprite2D.new()
		oar.texture = oar_tex
		oar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		oar.scale = Vector2(1.35, 1.35)
		oar.position = Vector2(ox, 8.0)
		oar.z_index = 6
		vessel_root.add_child(oar)
		oar_sprites.append(oar)

func configure_for_route(route: TravelRoute, p_facing: int, party_specs: Array[Dictionary], _clock: TravelClock) -> void:
	active = (route != null and route.transport_mode == TravelTypes.TransportMode.BOAT)
	visible = active
	facing_dir = p_facing
	if not active:
		return
	_rebuild_seated_crew(party_specs)
	_apply_facing()

func _rebuild_seated_crew(party_specs: Array[Dictionary]) -> void:
	for entry in seated_nodes:
		var n: Node = entry.get("sprite")
		if is_instance_valid(n):
			n.queue_free()
	seated_nodes.clear()

	# Thwart bench X offsets (ordered bow -> center -> stern when outbound)
	var bench_xs := [72.0, 4.0, -64.0, -96.0]
	for idx in range(party_specs.size()):
		var spec := party_specs[idx]
		var mid := String(spec.get("id", "m_%d" % idx))
		var hero_key := TravelSpriteAdapter.canonical_hero_key(mid)
		var sf := TravelSpriteAdapter.build_hero_sprite_frames(hero_key)

		var spr := AnimatedSprite2D.new()
		spr.name = "Seated_%s" % mid.capitalize()
		spr.sprite_frames = sf
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		var anim := "seat_w" if facing_dir == TravelTypes.Direction.RETURN else "seat_e"
		var sc := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, anim, SEATED_TARGET_HEIGHT_PX)
		spr.scale = Vector2(sc, sc)
		var ftex := sf.get_frame_texture(anim, 0)
		if ftex:
			spr.offset = Vector2(0, -0.44 * float(ftex.get_height()))
		spr.play(anim)
		spr.z_index = 1
		if _integration_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = _integration_shader
			spr.material = smat
		vessel_root.add_child(spr)

		var bx: float = bench_xs[mini(idx, bench_xs.size() - 1)]
		seated_nodes.append({
			"id": mid,
			"sprite": spr,
			"sprite_frames": sf,
			"bench_x": bx,
			"is_rower": int(spec.get("activity", TravelTypes.PartyActivity.ROW)) == TravelTypes.PartyActivity.ROW or idx > 0,
		})

func _apply_facing() -> void:
	var is_ret := (facing_dir == TravelTypes.Direction.RETURN)
	var sign_dir := -1.0 if is_ret else 1.0
	var seat_anim := "seat_w" if is_ret else "seat_e"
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
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		var sf: SpriteFrames = entry["sprite_frames"]
		# Tuck knees/legs cleanly behind the near clinker oak gunwale (hull z=2 > crew z=1)
		spr.position = Vector2(float(entry["bench_x"]) * sign_dir, 14.0)
		if spr.animation != seat_anim and sf.has_animation(seat_anim):
			spr.play(seat_anim)
			var sc := TravelSpriteAdapter.compute_uniform_scale_for_sprite(sf, seat_anim, SEATED_TARGET_HEIGHT_PX)
			spr.scale = Vector2(sc, sc)

func update_vessel(anchor: Vector2, p_facing: int, weather: TravelWeather, clock: TravelClock, tide: TravelTide, is_rowing: bool, dt: float = 0.016, vis_env: Dictionary = {}) -> void:
	if not active:
		visible = false
		return
	visible = true
	if p_facing != facing_dir:
		facing_dir = p_facing
		_apply_facing()

	bob_time += dt
	var chop := weather.get_wave_choppiness()
	var wave_y := sin(bob_time * (2.0 + chop * 1.8)) * (4.0 + chop * 7.5)
	var raw_pitch := cos(bob_time * (1.7 + chop * 1.4)) * (0.025 + chop * 0.055)
	var tide_offset_y := (1.0 - tide.water_height_norm) * 18.0
	position = Vector2(anchor.x, BOAT_BASE_Y + tide_offset_y)
	vessel_root.position = Vector2(0.0, wave_y)
	vessel_root.rotation = clampf(raw_pitch, deg_to_rad(-4.5), deg_to_rad(4.5))

	# Oar elliptic rowing stroke
	if is_rowing:
		row_phase += dt * (3.2 + chop * 0.8)
	var sign_dir := -1.0 if facing_dir == TravelTypes.Direction.RETURN else 1.0
	for i in range(oar_sprites.size()):
		var oar := oar_sprites[i]
		var ph := row_phase + float(i) * 0.35
		var stroke_x := cos(ph) * (12.0 if is_rowing else 1.0)
		var stroke_y := sin(ph) * (7.5 if is_rowing else 0.5)
		var base_ox := (-34.0 if i == 0 else 28.0) * sign_dir
		oar.position = Vector2(base_ox + stroke_x * sign_dir, 8.0 + stroke_y)
		oar.rotation = clampf(sin(ph) * (0.28 if is_rowing else 0.03), -0.4, 0.4) * sign_dir

	if wake_sprite:
		wake_sprite.visible = is_rowing
		wake_sprite.modulate.a = 0.48 + 0.24 * sin(row_phase * 2.0)

	# Lantern shines warmly in dawn/dusk/night/mist or high mist routes
	var darkness := clock.get_ambient_darkness()
	var lantern_on := darkness > 0.22 or weather.fog_density > 0.25 or clock.is_night_or_dusk()
	if lantern_halo:
		var pulse := 0.85 + 0.15 * sin(bob_time * 6.5)
		lantern_halo.modulate.a = (0.72 if lantern_on else 0.08) * pulse

	# Synchronize boat + crew shader params with environment
	var tint: Color = vis_env.get("env_tint", Color.WHITE)
	var wet: float = float(vis_env.get("wetness", weather.rain_amount))
	var rim: Color = vis_env.get("rim_color", Color(1.0, 0.92, 0.78, 0.35))
	var boost := 0.75 if lantern_on else 0.0
	if hull_sprite and hull_sprite.material is ShaderMaterial:
		var hm := hull_sprite.material as ShaderMaterial
		hm.set_shader_parameter("env_tint", tint)
		hm.set_shader_parameter("wetness", wet)
		hm.set_shader_parameter("darkness", darkness)
		hm.set_shader_parameter("rim_color", rim)
		hm.set_shader_parameter("torch_boost", boost)
	for entry in seated_nodes:
		var spr: AnimatedSprite2D = entry["sprite"]
		if spr.material is ShaderMaterial:
			var sm := spr.material as ShaderMaterial
			sm.set_shader_parameter("env_tint", tint)
			sm.set_shader_parameter("wetness", wet)
			sm.set_shader_parameter("darkness", darkness)
			sm.set_shader_parameter("rim_color", rim)
			sm.set_shader_parameter("torch_boost", boost)
