class_name TravelEnvironment
extends Node2D
## V3 Studio-Grade 2D Scenic Renderer for Dungeons Travel System.
## Multi-layer HD-2D Parallax2D with 3-depth drifting clouds, atmospheric distant islands,
## perspective painterly ocean shader, continuous curved spline terrain (`sample_ground_y`),
## curated non-monotonous route compositions, and dynamic time/weather/tide lighting.

const VIEWPORT_W := 1600.0
const VIEWPORT_H := 900.0
const HORIZON_Y := 385.0
const PATH_Y := 655.0

const BIOME_GRADIENTS := {
	"retiro_cliffs": {
		"zenith_day": Color("#1d4a7a"),
		"mid_day": Color("#4c7fa6"),
		"horizon_day": Color("#c8dfe6"),
		"water_shallow": Color("#2a8c98"),
		"water_mid": Color("#185772"),
		"water_deep": Color("#0e324a"),
		"tint_day": Color("#fffaf2"),
	},
	"high_basalt_cliffs": {
		"zenith_day": Color("#19487a"),
		"mid_day": Color("#4a7da8"),
		"horizon_day": Color("#c4dee8"),
		"water_shallow": Color("#2d94a6"),
		"water_mid": Color("#1a607e"),
		"water_deep": Color("#0f3652"),
		"tint_day": Color("#f8fafc"),
	},
	"tidal_coves": {
		"zenith_day": Color("#225884"),
		"mid_day": Color("#5592b0"),
		"horizon_day": Color("#d0e6e0"),
		"water_shallow": Color("#30a8a0"),
		"water_mid": Color("#1b6c7a"),
		"water_deep": Color("#103e50"),
		"tint_day": Color("#fcf7ee"),
	},
	"hot_springs": {
		"zenith_day": Color("#1e4e6c"),
		"mid_day": Color("#4c899c"),
		"horizon_day": Color("#bce3dc"),
		"water_shallow": Color("#3ad6c6"),
		"water_mid": Color("#1a7b84"),
		"water_deep": Color("#0e4a56"),
		"tint_day": Color("#f0fffa"),
	},
	"pleamar_cavern": {
		"zenith_day": Color("#163150"),
		"mid_day": Color("#355c78"),
		"horizon_day": Color("#88aebc"),
		"water_shallow": Color("#1d8690"),
		"water_mid": Color("#124e62"),
		"water_deep": Color("#092132"),
		"tint_day": Color("#dceaf2"),
	},
	"open_sea": {
		"zenith_day": Color("#1b4776"),
		"mid_day": Color("#467ba2"),
		"horizon_day": Color("#b4d2e0"),
		"water_shallow": Color("#268294"),
		"water_mid": Color("#155470"),
		"water_deep": Color("#0a2840"),
		"tint_day": Color("#f2f8fc"),
	},
	"northern_wreck_sea": {
		"zenith_day": Color("#1c2d40"),
		"mid_day": Color("#3d5468"),
		"horizon_day": Color("#8b9eab"),
		"water_shallow": Color("#255a6a"),
		"water_mid": Color("#173c4d"),
		"water_deep": Color("#0b1f2d"),
		"tint_day": Color("#dce4ec"),
	},
}

const TERRAIN_DEFS := {
	"basalt": {"tex": "v3_terrain_basalt.png", "trail_y": 188.0, "scale_x": 0.86, "scale_y": 0.94, "skirt_color": Color("#202832")},
	"forest": {"tex": "v3_terrain_forest.png", "trail_y": 278.0, "scale_x": 0.88, "scale_y": 0.86, "skirt_color": Color("#1e1812")},
	"cove":   {"tex": "v3_terrain_cove.png",   "trail_y": 248.0, "scale_x": 0.88, "scale_y": 0.86, "skirt_color": Color("#1a2024")},
}

var world_length_px: float = 8400.0
var boat_mode: bool = false
var active_route_id: String = "P1"
var active_px_per_km: float = 960.0

var layer_sky: Parallax2D
var layer_clouds_high: Parallax2D
var layer_clouds_mid: Parallax2D
var layer_clouds_low: Parallax2D
var layer_far_islands: Parallax2D
var layer_ocean_far: Parallax2D
var layer_mid_landscape: Parallax2D
var layer_cliffs_trees: Parallax2D
var layer_walk_path: Parallax2D
var layer_actors_props: Parallax2D
var layer_foreground: Parallax2D
var layer_atmosphere: Parallax2D

var sky_rect: ColorRect
var ocean_rect: ColorRect
var atmosphere_rect: ColorRect
var sky_mat: ShaderMaterial
var ocean_mat: ShaderMaterial
var atmo_mat: ShaderMaterial
var foliage_mat: ShaderMaterial
var reflection_mat: ShaderMaterial

var clouds_high_container: Node2D
var clouds_mid_container: Node2D
var clouds_low_container: Node2D
var far_islands_container: Node2D
var mid_landscape_container: Node2D
var cliffs_trees_container: Node2D
var walk_path_container: Node2D
var props_container: Node2D
var actors_slot: Node2D
var foreground_container: Node2D
var wildlife_container: Node2D
var fx_layer: CanvasLayer

var rain_particles: CPUParticles2D
var mist_particles: CPUParticles2D
var spore_particles: CPUParticles2D

var _textures: Dictionary = {}
var _wildlife_items: Array[Dictionary] = []
var _cloud_items: Array[Dictionary] = []
var _lantern_halos: Array[Sprite2D] = []
var _terrain_knots: Array[Vector2] = [] ## Vector2(km, world_y)
var _water_level_px: float = 0.0
var _last_horizon_y: float = HORIZON_Y
var _sign_font: Font = null
static var _warm_halo_tex: Texture2D = null
static var _soft_puff_tex: Texture2D = null
static var _rain_streak_tex: Texture2D = null

func _ready() -> void:
	_build_layers()

static func _get_soft_puff_tex() -> Texture2D:
	if _soft_puff_tex != null:
		return _soft_puff_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.70), Color(1.0, 1.0, 1.0, 0.25), Color(1.0, 1.0, 1.0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_soft_puff_tex = gt
	return _soft_puff_tex

static func _get_rain_streak_tex() -> Texture2D:
	if _rain_streak_tex != null:
		return _rain_streak_tex
	var img := Image.create(6, 26, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(26):
		var v := float(y) / 25.0
		var a := sin(v * PI) * 0.85
		var cx := int(round(4.5 - v * 3.0))
		for dx in [-1, 0]:
			var px := clampi(cx + dx, 0, 5)
			img.set_pixel(px, y, Color(0.86, 0.94, 1.0, a * (1.0 if dx == 0 else 0.45)))
	_rain_streak_tex = ImageTexture.create_from_image(img)
	return _rain_streak_tex

static func _get_warm_halo_tex() -> Texture2D:
	if _warm_halo_tex != null:
		return _warm_halo_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.80, 0.42, 0.72), Color(1.0, 0.58, 0.22, 0.22), Color(1.0, 0.45, 0.12, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_warm_halo_tex = gt
	return _warm_halo_tex

func _load_art(name: String) -> Texture2D:
	var key := "v2:" + name
	if _textures.has(key):
		return _textures[key]
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/" + name)
	var tex := TravelResourceResolver.load_image_texture_safe(p, false, true)
	if tex != null:
		_textures[key] = tex
	return tex

func _load_art_v3(name: String) -> Texture2D:
	var key := "v3:" + name
	if _textures.has(key):
		return _textures[key]
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/v3/" + name)
	var tex := TravelResourceResolver.load_image_texture_safe(p, true, false)
	if tex != null:
		_textures[key] = tex
		return tex
	return _load_art(name)

func _load_shader(name: String) -> Shader:
	var p := TravelResourceResolver.resolve_travel_asset("shaders/" + name)
	if ResourceLoader.exists(p):
		return ResourceLoader.load(p)
	var abs := ProjectSettings.globalize_path(p)
	if FileAccess.file_exists(abs):
		var sh := Shader.new()
		sh.code = FileAccess.get_file_as_string(abs)
		return sh
	return null

func _get_sign_font() -> Font:
	if _sign_font == null:
		_sign_font = TravelResourceResolver.resolve_ui_font("Metamorphous-Regular.ttf")
		if _sign_font == null:
			_sign_font = TravelResourceResolver.resolve_ui_font("Cinzel-SemiBold.ttf")
	return _sign_font

func _build_layers() -> void:
	for ch in get_children():
		ch.queue_free()

	layer_sky = _make_parallax("L0_Sky", Vector2(1.0, 1.0), Vector2(0, 0), -100)
	layer_clouds_high = _make_parallax("L0b_CloudsHigh", Vector2(0.04, 1.0), Vector2(0, 0), -94)
	layer_clouds_mid = _make_parallax("L0c_CloudsMid", Vector2(0.09, 1.0), Vector2(0, 0), -90)
	layer_clouds_low = _make_parallax("L0d_CloudsLow", Vector2(0.15, 1.0), Vector2(0, 0), -86)
	layer_far_islands = _make_parallax("L1_FarIslands", Vector2(0.11, 1.0), Vector2(0, 0), -80)
	layer_ocean_far = _make_parallax("L2_OceanFar", Vector2(1.0, 1.0), Vector2(0, 0), -65)
	layer_mid_landscape = _make_parallax("L3_MidLandscape", Vector2(0.42, 1.0), Vector2(0, 0), -45)
	layer_cliffs_trees = _make_parallax("L4_CliffsTrees", Vector2(0.76, 1.0), Vector2(0, 0), -25)
	layer_walk_path = _make_parallax("L5_WalkPath", Vector2(1.0, 1.0), Vector2(0, 0), -5)
	layer_actors_props = _make_parallax("L6_ActorsProps", Vector2(1.0, 1.0), Vector2(0, 0), 10)
	layer_foreground = _make_parallax("L7_ForegroundFoliage", Vector2(1.18, 1.0), Vector2(0, 0), 45)
	layer_atmosphere = _make_parallax("L8_AtmosphereFX", Vector2(0.0, 0.0), Vector2(0, 0), 80)

	# Shaders
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = _load_shader("travel_sky.gdshader")
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = _load_shader("travel_ocean_2d.gdshader")
	atmo_mat = ShaderMaterial.new()
	atmo_mat.shader = _load_shader("travel_atmosphere_grade.gdshader")
	foliage_mat = ShaderMaterial.new()
	foliage_mat.shader = _load_shader("travel_foliage_sway.gdshader")
	reflection_mat = ShaderMaterial.new()
	reflection_mat.shader = _load_shader("travel_water_reflection.gdshader")

	# Sky backdrop: bottom aligns strictly to horizon_y + 8 so UV.y = 0..1 matches zenith..horizon
	sky_rect = ColorRect.new()
	sky_rect.size = Vector2(2800, 680)
	sky_rect.position = Vector2(-1400, -290)
	sky_rect.material = sky_mat
	sky_rect.color = Color.WHITE
	layer_sky.add_child(sky_rect)

	# Ocean band: top aligns strictly to horizon_y
	ocean_rect = ColorRect.new()
	ocean_rect.size = Vector2(2800, 660)
	ocean_rect.position = Vector2(-1400, HORIZON_Y)
	ocean_rect.material = ocean_mat
	ocean_rect.color = Color.WHITE
	layer_ocean_far.add_child(ocean_rect)

	clouds_high_container = Node2D.new()
	layer_clouds_high.add_child(clouds_high_container)
	clouds_mid_container = Node2D.new()
	layer_clouds_mid.add_child(clouds_mid_container)
	clouds_low_container = Node2D.new()
	layer_clouds_low.add_child(clouds_low_container)

	far_islands_container = Node2D.new()
	layer_far_islands.add_child(far_islands_container)
	_populate_sky_clouds()
	_populate_far_skyline()

	mid_landscape_container = Node2D.new()
	layer_mid_landscape.add_child(mid_landscape_container)

	cliffs_trees_container = Node2D.new()
	layer_cliffs_trees.add_child(cliffs_trees_container)

	walk_path_container = Node2D.new()
	layer_walk_path.add_child(walk_path_container)

	props_container = Node2D.new()
	layer_actors_props.add_child(props_container)

	actors_slot = Node2D.new()
	actors_slot.name = "ActorsSlot"
	actors_slot.z_index = 18
	layer_actors_props.add_child(actors_slot)

	wildlife_container = Node2D.new()
	layer_actors_props.add_child(wildlife_container)

	foreground_container = Node2D.new()
	layer_foreground.add_child(foreground_container)

	fx_layer = CanvasLayer.new()
	fx_layer.name = "TravelFXLayer"
	fx_layer.layer = 1
	add_child(fx_layer)

	atmosphere_rect = ColorRect.new()
	atmosphere_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	atmosphere_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere_rect.material = atmo_mat
	atmosphere_rect.color = Color(1, 1, 1, 0.0)
	fx_layer.add_child(atmosphere_rect)

	_build_particles()

func _make_parallax(node_name: String, scale_v: Vector2, repeat_v: Vector2, z_idx: int) -> Parallax2D:
	var p := Parallax2D.new()
	p.name = node_name
	p.scroll_scale = scale_v
	if repeat_v.x > 0.0:
		p.repeat_size = repeat_v
		p.repeat_times = 3
	p.z_index = z_idx
	add_child(p)
	return p

func _populate_sky_clouds() -> void:
	for c in [clouds_high_container, clouds_mid_container, clouds_low_container]:
		for ch in c.get_children():
			ch.queue_free()
	_cloud_items.clear()

	# Curated asymmetrical 3-plane sky cloud composition (8 unique hand-painted clouds, zero uniform rows!)
	var cloud_specs := [
		# High altitude cirrus & wispy tops (slow drift, delicate scale)
		{"layer": 0, "tex": "v3_cloud_cirrus_wisp.png",  "x": -820.0, "rel_y": -325.0, "sc": 1.12, "alpha": 0.72, "speed": 3.5, "flip": false},
		{"layer": 0, "tex": "v3_cloud_puff_small.png",   "x": -180.0, "rel_y": -288.0, "sc": 0.92, "alpha": 0.68, "speed": 4.2, "flip": true},
		{"layer": 0, "tex": "v3_cloud_cirrus_wisp.png",  "x":  580.0, "rel_y": -340.0, "sc": 1.24, "alpha": 0.65, "speed": 3.8, "flip": true},
		{"layer": 0, "tex": "v3_cloud_cumulus_tall.png", "x": 1160.0, "rel_y": -248.0, "sc": 1.05, "alpha": 0.78, "speed": 4.6, "flip": false},
		# Mid altitude dramatic sculptural cumulus (asymmetrical clusters with wide sky breathing space)
		{"layer": 1, "tex": "v3_cloud_cumulus_wide.png", "x": -960.0, "rel_y": -215.0, "sc": 1.28, "alpha": 0.88, "speed": 7.5, "flip": false},
		{"layer": 1, "tex": "v3_cloud_cumulus_tall.png", "x": -340.0, "rel_y": -242.0, "sc": 1.36, "alpha": 0.92, "speed": 8.4, "flip": true},
		{"layer": 1, "tex": "v3_cloud_puffs.png",        "x":  360.0, "rel_y": -185.0, "sc": 1.08, "alpha": 0.84, "speed": 7.9, "flip": false},
		{"layer": 1, "tex": "v3_cloud_strato_long.png",  "x":  980.0, "rel_y": -230.0, "sc": 1.32, "alpha": 0.86, "speed": 9.1, "flip": false},
		{"layer": 1, "tex": "v3_cloud_cumulus_wide.png", "x": 1620.0, "rel_y": -205.0, "sc": 1.18, "alpha": 0.85, "speed": 8.0, "flip": true},
		# Low marine horizon banks & soft mist (closest to sea line, faster gentle drift)
		{"layer": 2, "tex": "v3_cloud_seamist.png",      "x": -720.0, "rel_y": -78.0,  "sc": 1.35, "alpha": 0.72, "speed": 12.5, "flip": false},
		{"layer": 2, "tex": "v3_cloud_puff_low.png",     "x":  140.0, "rel_y": -110.0, "sc": 1.15, "alpha": 0.74, "speed": 14.0, "flip": false},
		{"layer": 2, "tex": "v3_cloud_seamist.png",      "x":  880.0, "rel_y": -64.0,  "sc": 1.50, "alpha": 0.68, "speed": 13.2, "flip": true},
		{"layer": 2, "tex": "v3_cloud_strato_long.png",  "x": 1480.0, "rel_y": -102.0, "sc": 1.12, "alpha": 0.70, "speed": 11.8, "flip": true},
	]
	var containers := [clouds_high_container, clouds_mid_container, clouds_low_container]
	var scales_x := [0.04, 0.09, 0.15]
	for spec in cloud_specs:
		var tex := _load_art_v3(String(spec["tex"]))
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.centered = true
		sp.flip_h = bool(spec["flip"])
		var sc := float(spec["sc"])
		sp.scale = Vector2(sc, sc)
		sp.position = Vector2(float(spec["x"]), HORIZON_Y + float(spec["rel_y"]))
		sp.modulate = Color(1.0, 1.0, 1.0, float(spec["alpha"]))
		var lidx := int(spec["layer"])
		containers[lidx].add_child(sp)
		_cloud_items.append({
			"node": sp,
			"layer_sx": scales_x[lidx],
			"rel_y": float(spec["rel_y"]),
			"speed": float(spec["speed"]),
			"base_alpha": float(spec["alpha"]),
		})

func _populate_far_skyline() -> void:
	for ch in far_islands_container.get_children():
		ch.queue_free()
	# Non-repeating distant volcanic archipelago silhouettes separated by genuine open-sea horizons!
	var islands := [
		{"tex": "v3_far_bluff.png",       "x": -340.0, "sc": Vector2(0.82, 0.76), "alpha": 0.68, "flip": false},
		{"tex": "v3_far_island_peak.png", "x":  660.0, "sc": Vector2(0.95, 0.92), "alpha": 0.74, "flip": false},
		{"tex": "v3_far_seastacks.png",   "x": 1520.0, "sc": Vector2(0.86, 0.84), "alpha": 0.66, "flip": false},
		{"tex": "v3_far_bluff.png",       "x": 2360.0, "sc": Vector2(0.76, 0.70), "alpha": 0.62, "flip": true},
	]
	for item in islands:
		var tex := _load_art_v3(String(item["tex"]))
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.centered = true
		sp.flip_h = bool(item["flip"])
		sp.scale = item["sc"] as Vector2
		# Bottom-align strictly onto horizon line (y = 0 in far_islands_container)
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.48)
		sp.position = Vector2(float(item["x"]), 4.0)
		sp.modulate = Color(1.0, 1.0, 1.0, float(item["alpha"]))
		far_islands_container.add_child(sp)
	far_islands_container.position = Vector2(0.0, HORIZON_Y)

func _build_particles() -> void:
	rain_particles = CPUParticles2D.new()
	rain_particles.name = "RainParticles"
	rain_particles.texture = _get_rain_streak_tex()
	rain_particles.amount = 150
	rain_particles.lifetime = 0.78
	rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_particles.emission_rect_extents = Vector2(980, 20)
	rain_particles.position = Vector2(800, -10)
	rain_particles.direction = Vector2(-0.24, 1.0)
	rain_particles.spread = 3.0
	rain_particles.initial_velocity_min = 700.0
	rain_particles.initial_velocity_max = 920.0
	rain_particles.scale_amount_min = 0.85
	rain_particles.scale_amount_max = 1.35
	rain_particles.color = Color(0.80, 0.90, 0.98, 0.42)
	rain_particles.emitting = false
	fx_layer.add_child(rain_particles)

	mist_particles = CPUParticles2D.new()
	mist_particles.name = "MistParticles"
	mist_particles.texture = _get_soft_puff_tex()
	mist_particles.amount = 20
	mist_particles.lifetime = 5.2
	mist_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist_particles.emission_rect_extents = Vector2(940, 140)
	mist_particles.position = Vector2(800, 610)
	mist_particles.direction = Vector2(0.8, -0.10)
	mist_particles.spread = 14.0
	mist_particles.initial_velocity_min = 10.0
	mist_particles.initial_velocity_max = 24.0
	mist_particles.scale_amount_min = 1.8
	mist_particles.scale_amount_max = 3.6
	mist_particles.color = Color(0.86, 0.94, 0.98, 0.09)
	mist_particles.emitting = true
	fx_layer.add_child(mist_particles)

	spore_particles = CPUParticles2D.new()
	spore_particles.name = "SporeFireflyParticles"
	spore_particles.texture = _get_soft_puff_tex()
	spore_particles.amount = 24
	spore_particles.lifetime = 3.6
	spore_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spore_particles.emission_rect_extents = Vector2(860, 160)
	spore_particles.position = Vector2(800, 560)
	spore_particles.direction = Vector2(0.0, -1.0)
	spore_particles.spread = 42.0
	spore_particles.initial_velocity_min = 5.0
	spore_particles.initial_velocity_max = 14.0
	spore_particles.scale_amount_min = 0.14
	spore_particles.scale_amount_max = 0.28
	spore_particles.color = Color(0.62, 0.98, 0.86, 0.45)
	spore_particles.emitting = false
	fx_layer.add_child(spore_particles)

# ==============================================================================
# CONTINUOUS DETERMINISTIC TERRAIN HEIGHT PROFILE (`sample_ground_y`)
# ==============================================================================
func _setup_terrain_profile(route: TravelRoute) -> void:
	_terrain_knots.clear()
	active_route_id = route.id if route != null else "P1"
	if boat_mode:
		_terrain_knots = [Vector2(0.0, 650.0), Vector2(maxf(1.0, route.total_km), 650.0)]
		return
	match active_route_id:
		"P1":
			_terrain_knots = [
				# P1.1: Retiro sanctuary terrace easing gently toward the coastal woods
				Vector2(-1.5, 646.0),
				Vector2(0.0,  646.0),
				Vector2(0.55, 652.0),
				Vector2(1.10, 666.0),
				Vector2(1.50, 672.0),
				# P1.2: Rolling windy pine forest + camp clearing hollow + climb to ridge
				Vector2(2.15, 654.0),
				Vector2(2.85, 678.0),
				Vector2(3.45, 668.0),
				Vector2(4.05, 636.0),
				Vector2(4.50, 598.0),
				# P1.3: Monumental high basalt overlook (60m above ocean!)
				Vector2(5.05, 574.0),
				Vector2(5.65, 564.0),
				Vector2(6.05, 568.0),
				Vector2(6.65, 558.0),
				Vector2(7.15, 570.0),
				Vector2(7.50, 582.0),
				# P1.4: Sculpted 60m descent carved into basalt cliff to Pleamar shelf
				Vector2(8.05, 626.0),
				Vector2(8.45, 638.0),
				Vector2(9.00, 694.0),
				Vector2(9.35, 710.0),
				Vector2(9.85, 766.0),
				Vector2(10.20, 788.0),
				Vector2(11.80, 792.0),
			]
		"P2":
			_terrain_knots = [
				# P2.1: Descent from Retiro headland down onto low tidal shore
				Vector2(-1.5, 648.0),
				Vector2(0.0,  648.0),
				Vector2(0.55, 684.0),
				Vector2(1.10, 720.0),
				Vector2(1.50, 730.0),
				# P2.2: Low sandy coves & marine arches
				Vector2(2.40, 738.0),
				Vector2(3.40, 724.0),
				Vector2(4.50, 732.0),
				# P2.3: Hot springs terraced geothermal cove
				Vector2(5.60, 718.0),
				Vector2(6.40, 726.0),
				Vector2(7.50, 734.0),
				# P2.4: Narrow tidal shelf into Pleamar B1 mouth
				Vector2(8.80, 742.0),
				Vector2(9.70, 736.0),
				Vector2(11.80, 740.0),
			]
		_:
			_terrain_knots = [Vector2(-1.5, PATH_Y), Vector2(12.0, PATH_Y)]

func sample_ground_y(world_x: float) -> float:
	if boat_mode or _terrain_knots.size() < 2:
		return 650.0 if boat_mode else PATH_Y
	var km := world_x / maxf(1.0, active_px_per_km)
	if km <= _terrain_knots[0].x:
		return _terrain_knots[0].y
	for i in range(_terrain_knots.size() - 1):
		var a := _terrain_knots[i]
		var b := _terrain_knots[i + 1]
		if km <= b.x:
			var span := maxf(0.0001, b.x - a.x)
			var t := clampf((km - a.x) / span, 0.0, 1.0)
			# Smooth Hermite interpolation for natural rolling relief with zero sharp kinks
			var s := t * t * (3.0 - 2.0 * t)
			return lerpf(a.y, b.y, s)
	return _terrain_knots[_terrain_knots.size() - 1].y

func sample_ground_slope(world_x: float) -> float:
	var y0 := sample_ground_y(world_x - 32.0)
	var y1 := sample_ground_y(world_x + 32.0)
	return (y1 - y0) / 64.0

func get_recommended_camera_y(world_x: float) -> float:
	if boat_mode:
		return 450.0
	var gy := sample_ground_y(world_x)
	# Keep trail comfortably at ~67-69% viewport height so sky/ocean panorama & cliff depth both shine!
	return clampf(gy - 165.0, 360.0, 625.0)

func clear_route_props() -> void:
	for container in [mid_landscape_container, cliffs_trees_container, walk_path_container, props_container, foreground_container, wildlife_container]:
		for ch in container.get_children():
			ch.queue_free()
	_wildlife_items.clear()
	_lantern_halos.clear()

func build_scenery_for_route(route: TravelRoute, px_per_km: float, persistence: TravelPersistence) -> void:
	clear_route_props()
	if route == null:
		return
	boat_mode = (route.transport_mode == TravelTypes.TransportMode.BOAT)
	active_px_per_km = px_per_km
	world_length_px = maxf(2400.0, route.total_km * px_per_km)
	_setup_terrain_profile(route)

	if not boat_mode:
		_build_spline_terrain(route, px_per_km)
	else:
		_build_continuous_boat_harbor_and_sea(route, px_per_km)

	var acc_km := 0.0
	for seg in route.segments:
		var start_x := acc_km * px_per_km
		var end_x := (acc_km + seg.km) * px_per_km
		_populate_segment_elements(route, seg, start_x, end_x, persistence)
		acc_km += seg.km

# ==============================================================================
# SEAMLESS UV-MAPPED SPLINE TERRAIN MESHES (ZERO REPEATED FLAT NOISE)
# ==============================================================================
func _build_spline_terrain(route: TravelRoute, px_per_km: float) -> void:
	var strips: Array[Dictionary] = []
	if route.id == "P1":
		strips = [
			{"kind": "forest", "x0": -1350.0, "x1": 4.45 * px_per_km, "fade_l": 0.0,   "fade_r": 260.0, "z": -5},
			{"kind": "basalt", "x0": 4.18 * px_per_km, "x1": route.total_km * px_per_km + 1400.0, "fade_l": 260.0, "fade_r": 0.0, "z": -4},
		]
	elif route.id == "P2":
		strips = [
			{"kind": "forest", "x0": -1350.0, "x1": 1.20 * px_per_km, "fade_l": 0.0,   "fade_r": 240.0, "z": -5},
			{"kind": "cove",   "x0": 0.94 * px_per_km, "x1": 8.60 * px_per_km, "fade_l": 240.0, "fade_r": 240.0, "z": -4},
			{"kind": "basalt", "x0": 8.35 * px_per_km, "x1": route.total_km * px_per_km + 1400.0, "fade_l": 240.0, "fade_r": 0.0, "z": -3},
		]
	else:
		strips = [
			{"kind": "forest", "x0": -1350.0, "x1": route.total_km * px_per_km + 1400.0, "fade_l": 0.0, "fade_r": 0.0, "z": -5},
		]

	for st in strips:
		_add_terrain_mesh_strip(
			String(st["kind"]),
			float(st["x0"]),
			float(st["x1"]),
			float(st["fade_l"]),
			float(st["fade_r"]),
			int(st["z"])
		)

func _add_terrain_mesh_strip(kind: String, x0: float, x1: float, fade_l: float, fade_r: float, z_idx: int) -> void:
	var def: Dictionary = TERRAIN_DEFS.get(kind, TERRAIN_DEFS["basalt"])
	var tex := _load_art_v3(String(def["tex"]))
	if tex == null:
		return
	var tex_w := float(tex.get_width())
	var tex_h := float(tex.get_height())
	var trail_y := float(def["trail_y"])
	var sx := float(def["scale_x"])
	var sy := float(def["scale_y"])
	var skirt_col: Color = def["skirt_color"]

	var step := 64.0
	var count := maxi(2, int(ceil((x1 - x0) / step)) + 1)

	# 1) Deep solid lower rock/earth skirt so cliff face never exposes sky/ocean under camera zoom-outs
	var skirt_verts := PackedVector2Array()
	var skirt_cols := PackedColorArray()
	for i in range(count - 1):
		var xa := x0 + float(i) * step
		var xb := minf(x1, xa + step)
		var gya := sample_ground_y(xa)
		var gyb := sample_ground_y(xb)
		var top_a := gya + (tex_h - trail_y - 45.0) * sy
		var top_b := gyb + (tex_h - trail_y - 45.0) * sy
		var bot_a := gya + 760.0
		var bot_b := gyb + 760.0
		var aa := _edge_alpha(xa, x0, x1, fade_l, fade_r)
		var ab := _edge_alpha(xb, x0, x1, fade_l, fade_r)
		var ca := Color(skirt_col.r, skirt_col.g, skirt_col.b, aa)
		var cb := Color(skirt_col.r, skirt_col.g, skirt_col.b, ab)
		skirt_verts.append_array([Vector2(xa, top_a), Vector2(xb, top_b), Vector2(xb, bot_b), Vector2(xa, top_a), Vector2(xb, bot_b), Vector2(xa, bot_a)])
		skirt_cols.append_array([ca, cb, cb, ca, cb, ca])
	var skirt_mesh := ArrayMesh.new()
	var skirt_arr := []
	skirt_arr.resize(Mesh.ARRAY_MAX)
	skirt_arr[Mesh.ARRAY_VERTEX] = skirt_verts
	skirt_arr[Mesh.ARRAY_COLOR] = skirt_cols
	skirt_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, skirt_arr)
	var skirt_mi := MeshInstance2D.new()
	skirt_mi.name = "TerrainSkirt_%s" % kind
	skirt_mi.mesh = skirt_mesh
	skirt_mi.z_index = z_idx - 2
	walk_path_container.add_child(skirt_mi)

	# 2) Hand-painted textured terrain strip with smooth per-vertex UVs & alpha biome cross-fade
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(count - 1):
		var xa := x0 + float(i) * step
		var xb := minf(x1, xa + step)
		var gya := sample_ground_y(xa)
		var gyb := sample_ground_y(xb)
		var top_a := gya - trail_y * sy
		var bot_a := top_a + tex_h * sy
		var top_b := gyb - trail_y * sy
		var bot_b := top_b + tex_h * sy
		var ua := xa / (tex_w * sx)
		var ub := xb / (tex_w * sx)
		var aa := _edge_alpha(xa, x0, x1, fade_l, fade_r)
		var ab := _edge_alpha(xb, x0, x1, fade_l, fade_r)
		var ca := Color(1.0, 1.0, 1.0, aa)
		var cb := Color(1.0, 1.0, 1.0, ab)
		verts.append_array([Vector2(xa, top_a), Vector2(xb, top_b), Vector2(xb, bot_b), Vector2(xa, top_a), Vector2(xb, bot_b), Vector2(xa, bot_a)])
		uvs.append_array([Vector2(ua, 0.0), Vector2(ub, 0.0), Vector2(ub, 1.0), Vector2(ua, 0.0), Vector2(ub, 1.0), Vector2(ua, 1.0)])
		cols.append_array([ca, cb, cb, ca, cb, ca])

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	var amesh := ArrayMesh.new()
	amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	var mi := MeshInstance2D.new()
	mi.name = "TerrainStrip_%s" % kind
	mi.mesh = amesh
	mi.texture = tex
	mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mi.z_index = z_idx
	walk_path_container.add_child(mi)

func _edge_alpha(x: float, x0: float, x1: float, fade_l: float, fade_r: float) -> float:
	var a := 1.0
	if fade_l > 0.1 and x < x0 + fade_l:
		a = minf(a, smoothstep(x0, x0 + fade_l, x))
	if fade_r > 0.1 and x > x1 - fade_r:
		a = minf(a, smoothstep(x1, x1 - fade_r, x))
	return clampf(a, 0.0, 1.0)

# ==============================================================================
# GROUNDED V3 PROP SPAWNERS & DRAGON SIGNPOSTS
# ==============================================================================
func _spawn_v3_grounded(parent: Node2D, tex_name: String, world_x: float, anchor_y: float, sink_frac: float = 0.06, sc: Vector2 = Vector2.ONE, z_idx: int = 0, mat: Material = null, flip_h: bool = false, tint: Color = Color.WHITE) -> Sprite2D:
	var tex := _load_art_v3(tex_name)
	if tex == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.centered = true
	sp.flip_h = flip_h
	var parallax_parent := parent.get_parent() as Parallax2D
	var sx := parallax_parent.scroll_scale.x if parallax_parent != null else 1.0
	sp.offset = Vector2(0.0, -float(tex.get_height()) * (0.5 - sink_frac))
	sp.position = Vector2(world_x * sx + (VIEWPORT_W * 0.5) * (1.0 - sx), anchor_y)
	sp.scale = sc
	sp.z_index = z_idx
	sp.modulate = tint
	if mat != null:
		sp.material = mat
	parent.add_child(sp)
	return sp

func _spawn_prop(parent: Node2D, tex_name: String, pos: Vector2, sc: Vector2, z_idx: int, mat: Material = null) -> Sprite2D:
	var tex := _load_art(tex_name)
	if tex == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var parallax_parent := parent.get_parent() as Parallax2D
	var sx := parallax_parent.scroll_scale.x if parallax_parent != null else 1.0
	sp.position = Vector2(pos.x * sx + (VIEWPORT_W * 0.5) * (1.0 - sx), pos.y)
	sp.scale = sc
	sp.z_index = z_idx
	if mat != null:
		sp.material = mat
	parent.add_child(sp)
	return sp

func _spawn_dragon_signpost(parent: Node2D, world_x: float, ground_y: float, text_str: String, scale_f: float = 0.72, z_idx: int = -1) -> Node2D:
	var root := Node2D.new()
	root.name = "DragonSignpost"
	var parallax_parent := parent.get_parent() as Parallax2D
	var sx := parallax_parent.scroll_scale.x if parallax_parent != null else 1.0
	root.position = Vector2(world_x * sx + (VIEWPORT_W * 0.5) * (1.0 - sx), ground_y)
	root.z_index = z_idx

	var post_tex := _load_art_v3("v3_sign_dragon_post.png")
	if post_tex:
		var post := Sprite2D.new()
		post.texture = post_tex
		post.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		post.scale = Vector2(scale_f, scale_f)
		post.offset = Vector2(0.0, -float(post_tex.get_height()) * 0.44)
		root.add_child(post)

	var plaque_tex := _load_art_v3("v3_sign_dragon_plaque.png")
	if plaque_tex:
		var plaque := Sprite2D.new()
		plaque.texture = plaque_tex
		plaque.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		plaque.scale = Vector2(scale_f * 0.84, scale_f * 0.72)
		plaque.position = Vector2(0.0, -float(post_tex.get_height() if post_tex else 140) * scale_f * 0.58)
		root.add_child(plaque)

		var lbl := Label.new()
		lbl.text = text_str
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size = Vector2(142.0 * scale_f, 44.0 * scale_f)
		lbl.position = plaque.position - lbl.size * 0.5 + Vector2(0.0, 5.0 * scale_f)
		var f := _get_sign_font()
		if f != null:
			lbl.add_theme_font_override("font", f)
		lbl.add_theme_font_size_override("font_size", maxi(9, int(round(12.5 * scale_f))))
		lbl.add_theme_color_override("font_color", Color("#fff2d4"))
		lbl.add_theme_color_override("font_outline_color", Color("#160e07"))
		lbl.add_theme_constant_override("outline_size", 3)
		root.add_child(lbl)

	parent.add_child(root)
	return root

func _spawn_trail_lantern(parent: Node2D, world_x: float, ground_y: float, sc: float = 0.50, z_idx: int = -1) -> Sprite2D:
	var sp := _spawn_v3_grounded(parent, "v3_trail_lantern.png", world_x, ground_y, 0.08, Vector2(sc, sc), z_idx)
	if sp:
		var halo := Sprite2D.new()
		halo.texture = _get_warm_halo_tex()
		# Brass lantern hangs on left bracket of v3_trail_lantern.png (148x320)
		halo.position = Vector2(-34.0, -148.0)
		halo.scale = Vector2(1.8, 1.8)
		halo.modulate.a = 0.0
		sp.add_child(halo)
		_lantern_halos.append(halo)
	return sp

func _spawn_camp_cluster(parent: Node2D, world_x: float, ground_y: float, sc: float = 0.68, z_idx: int = -2) -> Sprite2D:
	var sp := _spawn_v3_grounded(parent, "v3_camp_pleamar.png", world_x, ground_y, 0.12, Vector2(sc, sc), z_idx)
	if sp:
		# Subtle always-warm flickering campfire glow on stone hearth right of canvas tent!
		var glow := Sprite2D.new()
		glow.texture = _get_warm_halo_tex()
		glow.position = Vector2(106.0, -44.0)
		glow.scale = Vector2(2.0, 1.7)
		glow.modulate = Color(1.0, 0.78, 0.42, 0.45)
		sp.add_child(glow)
		_lantern_halos.append(glow)
	return sp

# ==============================================================================
# BOAT ROUTES SEA BASE
# ==============================================================================
func _build_continuous_boat_harbor_and_sea(route: TravelRoute, px_per_km: float) -> void:
	var pier := _spawn_v3_grounded(props_container, "v3_retiro_pier.png", 170.0, 698.0, 0.14, Vector2(0.84, 0.84), 4)
	if pier:
		pier.name = "RetiroPierOrigin"
		var pier_halo := Sprite2D.new()
		pier_halo.texture = _get_warm_halo_tex()
		pier_halo.position = Vector2(198.0, -195.0)
		pier_halo.scale = Vector2(1.8, 1.8)
		pier_halo.modulate.a = 0.0
		pier.add_child(pier_halo)
		_lantern_halos.append(pier_halo)
	# Iconic Retiro sanctuary perched on coastal volcanic cliffs behind the harbor
	_spawn_v3_grounded(cliffs_trees_container, "v3_cliff_buttress.png", 150.0, 560.0, 0.10, Vector2(0.90, 0.84), -19, null, false, Color(0.92, 0.94, 0.96))
	_spawn_v3_grounded(cliffs_trees_container, "v3_retiro_monastery.png", 260.0, 512.0, 0.12, Vector2(0.68, 0.68), -16, null, false, Color(0.96, 0.97, 0.99))
	_spawn_v3_grounded(cliffs_trees_container, "v3_pine_windbent.png", 520.0, 524.0, 0.06, Vector2(0.58, 0.58), -17, foliage_mat, false, Color(0.90, 0.94, 0.96))

	var sea_span := int(route.total_km * px_per_km)
	for wx in range(360, sea_span - 240, 380):
		if route.id == "R1" and wx > sea_span * 0.35 and (wx / 380) % 2 == 0:
			var d := _spawn_prop(props_container, "wreck_debris_a.png", Vector2(float(wx), 668.0 + float((wx % 3) * 8)), Vector2(1.12, 1.12), 6)
			if d:
				d.modulate.a = 0.86

# ==============================================================================
# CURATED ROUTE & SEGMENT COMPOSITIONS (ZERO MONOTONOUS CLONES!)
# ==============================================================================
func _populate_segment_elements(route: TravelRoute, seg: TravelSegment, x0: float, x1: float, persistence: TravelPersistence) -> void:
	match seg.id:
		"P1.1":
			_populate_p1_1(x0, x1)
		"P1.2":
			_populate_p1_2(x0, x1)
		"P1.3":
			_populate_p1_3_pilot(x0, x1)
		"P1.4":
			_populate_p1_4(x0, x1)
		"P2.1", "P2.2", "P2.3", "P2.4":
			_populate_p2_segment(seg, x0, x1)
		"P3.1", "P3.2", "P3.3", "P3.4":
			_populate_p3_segment(seg, x0, x1)
		"R1.1", "R1.2", "R1.3", "R1.4":
			_populate_r1_segment(seg, x0, x1, persistence)
		_:
			_populate_p1_3_pilot(x0, x1)

	# Subtle coastal wildlife (gulls gliding high, crabs on sandy coves)
	var seed_base := seg.id.hash()
	for g in range(2):
		var gx := lerpf(x0 + 220.0, x1 - 220.0, float(g + 1) / 3.0)
		var gy_base := sample_ground_y(gx) - 340.0 + float(g) * 38.0
		var gull := _spawn_prop(wildlife_container, "wildlife_gull.png", Vector2(gx, gy_base), Vector2(0.85, 0.85), 25)
		if gull:
			_wildlife_items.append({"node": gull, "kind": "gull", "anchor": gull.position, "phase": float(g) * 2.1 + float(seed_base % 5)})
	if seg.biome_id == "tidal_coves" and not boat_mode:
		var cx := lerpf(x0, x1, 0.48)
		var crab := _spawn_prop(wildlife_container, "wildlife_crab.png", Vector2(cx, sample_ground_y(cx) + 18.0), Vector2(0.95, 0.95), 22)
		if crab:
			_wildlife_items.append({"node": crab, "kind": "crab", "anchor": crab.position, "phase": 0.6})

# ------------------------------------------------------------------------------
# PILOT SCENE: P1.3 — GRAN MIRADOR DE LOS ACANTILADOS Y CRESTA BASÁLTICA
# ------------------------------------------------------------------------------
func _populate_p1_3_pilot(x0: float, x1: float) -> void:
	var px := active_px_per_km
	# --- MID-DISTANCE OFFSHORE SEA STACKS & ARCHES IN THE OCEAN BELOW (L3_MidLandscape) ---
	# Give genuine sense of standing 60m high looking out over Stormwreck's coast!
	var sea_tint := Color(0.76, 0.84, 0.91, 0.88)
	var sea_tint_far := Color(0.68, 0.78, 0.88, 0.78)
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", 4.95 * px, 452.0, 0.08, Vector2(0.46, 0.44), -40, null, false, sea_tint_far)
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_arch.png",     5.82 * px, 466.0, 0.08, Vector2(0.56, 0.50), -38, null, false, sea_tint)
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", 6.18 * px, 456.0, 0.08, Vector2(0.42, 0.40), -42, null, true,  sea_tint_far)
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_buttress.png", 6.95 * px, 488.0, 0.08, Vector2(0.64, 0.52), -36, null, true,  sea_tint)
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", 7.42 * px, 460.0, 0.08, Vector2(0.48, 0.46), -40, null, false, sea_tint_far)

	# --- BEAT 1 (km 4.50..5.05): Emergence from Pine Woods onto Basalt Ridge ---
	_place_grounded_rock(4.56 * px, "v3_flora_boulders.png", 0.56, -2, false, -18.0)
	_place_grounded_tree(4.62 * px, "v3_pine_sweeping.png", 0.88, -12, false, -26.0)
	_place_grounded_flora(4.74 * px, "v3_flora_fern.png", 0.36, -1, false, -12.0)
	_place_grounded_flora(4.84 * px, "v3_flora_heather.png", 0.38, -2, true, -18.0)
	_place_grounded_rock(4.94 * px, "v3_cliff_buttress.png", 0.72, -16, false, 32.0, cliffs_trees_container)

	# --- BEAT 2 (km 5.05..5.48): First Open Overlook & Bahamut Traveler Cairn ---
	_place_grounded_tree(5.12 * px, "v3_pine_windbent.png", 0.78, -11, false, -22.0)
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 5.30 * px, sample_ground_y(5.30 * px) - 18.0, 0.14, Vector2(0.42, 0.42), -3)
	_spawn_v3_grounded(props_container, "v3_bahamut_cairn.png", 5.44 * px, sample_ground_y(5.44 * px) - 14.0, 0.10, Vector2(0.40, 0.40), -2)
	_place_grounded_flora(5.48 * px, "v3_flora_seagrass.png", 0.34, -1, false, -10.0)

	# --- BEAT 3 (km 5.52..6.35): GRAN MIRADOR DE LOS ACANTILADOS (PILOT SHOWCASE around km 6.0!) ---
	# Strong asymmetrical left cliff bastion + windswept pine framing a huge sunlit ocean vista!
	_spawn_v3_grounded(cliffs_trees_container, "v3_cliff_buttress.png", 5.58 * px, sample_ground_y(5.58 * px) + 42.0, 0.05, Vector2(0.86, 0.84), -18, null, false, Color(0.95, 0.96, 0.98))
	_place_grounded_tree(5.63 * px, "v3_pine_windbent.png", 0.84, -10, false, -24.0)
	_place_grounded_rock(5.70 * px, "v3_flora_boulders.png", 0.48, -2, false, -16.0)
	_place_grounded_flora(5.76 * px, "v3_flora_heather.png", 0.35, -2, false, -14.0)

	# Center vista (km 5.80..6.22): WIDE BREATHTAKING OCEAN OPENING behind heroes!
	# Only low horizon-respecting human details: weathered cliff rail + carved dragon signpost + seagrass
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 5.90 * px, sample_ground_y(5.90 * px) - 18.0, 0.15, Vector2(0.43, 0.43), -3)
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 6.10 * px, sample_ground_y(6.10 * px) - 16.0, 0.15, Vector2(0.42, 0.42), -3, null, true)
	_spawn_dragon_signpost(props_container, 6.23 * px, sample_ground_y(6.23 * px) - 16.0, "Mirador\nPleamar ↓", 0.68, -2)
	_place_grounded_flora(5.85 * px, "v3_flora_seagrass.png", 0.30, -2, true, -16.0)
	_place_grounded_flora(6.08 * px, "v3_flora_wildflowers.png", 0.32, -2, false, -14.0)
	# Subtle front cliff-lip grass tuft (below trail edge, never blocking feet!)
	_place_grounded_flora(5.82 * px, "v3_flora_seagrass.png", 0.28, 28, false, 48.0)

	# Right frame of the vista (km 6.32..6.52): stepped volcanic promontory & ancient pine
	_spawn_v3_grounded(cliffs_trees_container, "v3_cliff_stepped.png", 6.40 * px, sample_ground_y(6.40 * px) + 38.0, 0.05, Vector2(0.78, 0.76), -16, null, true, Color(0.95, 0.96, 0.98))
	_place_grounded_tree(6.46 * px, "v3_pine_ancient.png", 0.86, -10, true, -24.0)
	_place_grounded_rock(6.35 * px, "v3_flora_boulders.png", 0.42, -2, true, -14.0)

	# --- BEAT 4 (km 6.55..6.95): Wind-Scoured Cresta & Fallen Drift Trunk ---
	_spawn_v3_grounded(props_container, "v3_fallen_log.png", 6.66 * px, sample_ground_y(6.66 * px) - 14.0, 0.14, Vector2(0.42, 0.40), -2)
	_place_grounded_flora(6.72 * px, "v3_flora_heather.png", 0.36, -2, false, -14.0)
	_place_grounded_tree(6.80 * px, "v3_pine_young_snag.png", 0.74, -10, false, -20.0)
	_place_grounded_rock(6.88 * px, "v3_flora_boulders.png", 0.50, -2, false, -16.0)

	# --- BEAT 5 (km 6.98..7.45): Basalt Arch Promontory, Trail Lantern & Stairhead Sign ---
	_spawn_v3_grounded(cliffs_trees_container, "v3_cliff_arch.png", 7.06 * px, sample_ground_y(7.06 * px) + 28.0, 0.06, Vector2(0.86, 0.82), -15)
	_spawn_trail_lantern(props_container, 7.18 * px, sample_ground_y(7.18 * px) - 14.0, 0.52, -2)
	_place_grounded_tree(7.30 * px, "v3_pine_double.png", 0.80, -11, false, -22.0)
	_spawn_dragon_signpost(props_container, 7.42 * px, sample_ground_y(7.42 * px) - 14.0, "Escaleras\nPleamar 60m", 0.66, -2)

	# --- FOREGROUND ORGANIC FRAMING (L7_ForegroundFoliage, natural frond edges peeking up from very bottom edge!) ---
	var fg_tint := Color(0.38, 0.46, 0.50, 0.90)
	_spawn_v3_grounded(foreground_container, "v3_flora_fern.png",     4.78 * px, sample_ground_y(4.78 * px) + 332.0, 0.08, Vector2(0.68, 0.64), 42, foliage_mat, true,  fg_tint)
	_spawn_v3_grounded(foreground_container, "v3_flora_seagrass.png", 5.56 * px, sample_ground_y(5.56 * px) + 336.0, 0.08, Vector2(0.62, 0.58), 42, foliage_mat, true,  fg_tint)
	_spawn_v3_grounded(foreground_container, "v3_flora_fern.png",     6.48 * px, sample_ground_y(6.48 * px) + 334.0, 0.08, Vector2(0.70, 0.66), 42, foliage_mat, false, fg_tint)
	_spawn_v3_grounded(foreground_container, "v3_flora_seagrass.png", 7.26 * px, sample_ground_y(7.26 * px) + 334.0, 0.08, Vector2(0.64, 0.60), 42, foliage_mat, true,  fg_tint)

# ------------------------------------------------------------------------------
# P1.1 — SALIDA DEL RETIRO DEL DRAGÓN Y SENDERO COSTERO (km 0.0 .. 1.5)
# ------------------------------------------------------------------------------
func _populate_p1_1(x0: float, x1: float) -> void:
	var px := active_px_per_km
	# Recognizable Retiro del Dragón cloister & A5 cliffside temple perched behind departing party!
	_spawn_v3_grounded(cliffs_trees_container, "v3_cliff_buttress.png", 0.06 * px, sample_ground_y(0.06 * px) + 46.0, 0.06, Vector2(0.92, 0.82), -20)
	_spawn_v3_grounded(cliffs_trees_container, "v3_retiro_monastery.png", 0.28 * px, sample_ground_y(0.28 * px) + 12.0, 0.08, Vector2(0.94, 0.94), -14)
	_spawn_v3_grounded(walk_path_container, "v3_stone_wall.png", 0.22 * px, sample_ground_y(0.22 * px) - 24.0, 0.14, Vector2(0.46, 0.44), -3)
	_spawn_v3_grounded(walk_path_container, "v3_stone_wall.png", 0.46 * px, sample_ground_y(0.46 * px) - 22.0, 0.14, Vector2(0.45, 0.43), -3, null, true)
	_spawn_trail_lantern(props_container, 0.35 * px, sample_ground_y(0.35 * px) - 20.0, 0.50, -2)
	_spawn_dragon_signpost(props_container, 0.80 * px, sample_ground_y(0.80 * px) - 18.0, "Pleamar\nAcantilados →", 0.72, -2)
	_spawn_v3_grounded(props_container, "v3_bahamut_cairn.png", 0.56 * px, sample_ground_y(0.56 * px) - 18.0, 0.10, Vector2(0.38, 0.38), -2)

	# Sunlit sanctuary coastal pines, wildflowers & transition from paved terrace to wild trail
	_place_grounded_tree(0.02 * px, "v3_pine_ancient.png", 0.84, -16, false, -26.0)
	_place_grounded_tree(0.84 * px, "v3_pine_sweeping.png", 0.88, -12, false, -26.0)
	_place_grounded_flora(0.75 * px, "v3_flora_wildflowers.png", 0.38, -2, false, -18.0)
	_place_grounded_flora(0.94 * px, "v3_flora_fern.png", 0.38, -2, true, -18.0)
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 1.06 * px, sample_ground_y(1.06 * px) - 20.0, 0.15, Vector2(0.44, 0.44), -3)
	_place_grounded_tree(1.20 * px, "v3_pine_double.png", 0.90, -12, true, -24.0)
	_place_grounded_rock(1.28 * px, "v3_flora_boulders.png", 0.46, -2, false, -18.0)
	_place_grounded_tree(1.42 * px, "v3_pine_cluster.png", 0.94, -11, false, -24.0)

	# Mid-distance coastal cliff beyond the bay
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", 0.98 * px, 474.0, 0.08, Vector2(0.48, 0.45), -40, null, false, Color(0.76, 0.84, 0.90, 0.82))
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_arch.png",     1.34 * px, 488.0, 0.08, Vector2(0.52, 0.46), -38, null, true,  Color(0.76, 0.84, 0.90, 0.82))
	_spawn_v3_grounded(foreground_container, "v3_flora_fern.png", 1.08 * px, sample_ground_y(1.08 * px) + 322.0, 0.08, Vector2(0.68, 0.64), 42, foliage_mat, false, Color(0.42, 0.48, 0.50, 0.88))

# ------------------------------------------------------------------------------
# P1.2 — PINAR COSTERO DEL VIENTO Y CLARO DEL CAMPAMENTO (km 1.5 .. 4.5)
# ------------------------------------------------------------------------------
func _populate_p1_2(x0: float, x1: float) -> void:
	var px := active_px_per_km
	# Mid-distance misty pine stands creating multi-plane forest depth while preserving sea glimpses!
	var mid_tint := Color(0.72, 0.81, 0.84, 0.92)
	var mid_pines: Array[String] = ["v3_pine_cluster.png", "v3_pine_double.png", "v3_pine_ancient.png"]
	var mid_kms: Array[float] = [1.65, 1.94, 2.28, 2.58, 3.28, 3.58, 3.92, 4.24]
	for mi in range(mid_kms.size()):
		var km_m: float = mid_kms[mi]
		var m_tex: String = mid_pines[mi % mid_pines.size()]
		_spawn_v3_grounded(mid_landscape_container, m_tex, km_m * px, sample_ground_y(km_m * px) - 38.0, 0.08, Vector2(0.86, 0.84), -38, foliage_mat, mi % 2 == 1, mid_tint)

	# Dense alternating pine stands & sunlit Campamento Bosque clearing (6 spotless distinct archetypes!)
	var forest_trees := [
		[1.58, "v3_pine_ancient.png",   1.02, false, -28.0],
		[1.76, "v3_pine_double.png",    0.92, true,  -34.0],
		[1.94, "v3_pine_sweeping.png",  0.96, false, -26.0],
		[2.12, "v3_pine_cluster.png",   0.98, true,  -32.0],
		[2.32, "v3_pine_windbent.png",  0.90, false, -24.0],
		[2.52, "v3_pine_cluster.png",   0.92, false, -30.0],
		# Sunlit clearing around km 2.68..3.18 for Campamento del Bosque!
		[3.26, "v3_pine_ancient.png",   1.00, true,  -28.0],
		[3.44, "v3_pine_double.png",    0.94, false, -34.0],
		[3.64, "v3_pine_young_snag.png",0.84, false, -24.0],
		[3.82, "v3_pine_sweeping.png",  0.94, true,  -26.0],
		[4.02, "v3_pine_cluster.png",   0.94, false, -30.0],
		[4.24, "v3_pine_windbent.png",  0.88, false, -24.0],
	]
	for i in range(forest_trees.size()):
		var ft: Array = forest_trees[i]
		_place_grounded_tree(float(ft[0]) * px, String(ft[1]), float(ft[2]), -14 + (i % 3), bool(ft[3]), float(ft[4]))

	# Campamento Bosque clearing (centered right around km 2.95 so qa_seg_P1_2 frames it heroically!)
	var camp_x := 3.04 * px
	var camp_gy := sample_ground_y(camp_x)
	_spawn_camp_cluster(props_container, camp_x, camp_gy - 12.0, 0.70, -2)
	_spawn_dragon_signpost(props_container, 2.74 * px, sample_ground_y(2.74 * px) - 18.0, "Campamento\ndel Bosque", 0.68, -2)
	_spawn_trail_lantern(props_container, 3.24 * px, sample_ground_y(3.24 * px) - 16.0, 0.48, -2)

	# Forest floor details: mossy fallen logs, ferns, heather, boulders, wildflowers
	_spawn_v3_grounded(props_container, "v3_fallen_log.png", 2.04 * px, sample_ground_y(2.04 * px) - 14.0, 0.14, Vector2(0.46, 0.44), -2)
	_spawn_v3_grounded(props_container, "v3_fallen_log.png", 3.56 * px, sample_ground_y(3.56 * px) - 14.0, 0.14, Vector2(0.44, 0.42), -2, null, true)
	for km_f in [1.68, 2.22, 2.58, 3.30, 3.74, 4.16]:
		var ftex := "v3_flora_fern.png" if int(round(km_f * 10)) % 2 == 0 else "v3_flora_wildflowers.png"
		_place_grounded_flora(km_f * px, ftex, 0.38, -2, int(round(km_f * 10)) % 3 == 0, -18.0)
	for km_r in [1.88, 2.46, 3.40, 4.00, 4.38]:
		_place_grounded_rock(km_r * px, "v3_flora_boulders.png", 0.48, -2, int(round(km_r * 10)) % 2 == 0, -18.0)

	# Foreground organic shadowy ferns & coastal shrubs for authentic woodland depth
	var fg_tint := Color(0.34, 0.44, 0.46, 0.90)
	for km_fg in [1.84, 2.50, 3.38, 4.04]:
		var f_tex := "v3_flora_fern.png" if int(round(km_fg * 10)) % 2 == 0 else "v3_flora_heather.png"
		_spawn_v3_grounded(foreground_container, f_tex, km_fg * px, sample_ground_y(km_fg * px) + 324.0, 0.08, Vector2(0.74, 0.70), 42, foliage_mat, int(round(km_fg * 10)) % 2 == 0, fg_tint)

# ------------------------------------------------------------------------------
# P1.4 — ESCALERAS DE 60 M TALLADAS EN BASALTO Y BOCA DE PLEAMAR (km 7.5 .. 10.5)
# ------------------------------------------------------------------------------
func _populate_p1_4(x0: float, x1: float) -> void:
	var px := active_px_per_km
	# Monumental varied basalt cliff wall behind the descending stairs (zero repeating silhouette!)
	var cliff_tint := Color(0.84, 0.89, 0.94)
	var p14_cliffs := [
		[7.70, "v3_cliff_buttress.png", 1.06, 1.12, false],
		[8.20, "v3_cliff_seastack.png", 1.08, 1.04, false],
		[8.68, "v3_cliff_buttress.png", 0.96, 1.02, true],
		[9.18, "v3_cliff_stepped.png",  1.12, 1.06, true],
		[9.66, "v3_cliff_buttress.png", 0.98, 1.04, false],
	]
	for cf in p14_cliffs:
		var cx: float = float(cf[0]) * px
		var gy: float = sample_ground_y(cx)
		_spawn_v3_grounded(cliffs_trees_container, String(cf[1]), cx, gy + 16.0, 0.06, Vector2(float(cf[2]), float(cf[3])), -20, null, bool(cf[4]), cliff_tint)

	# Sculpted carved basalt stair flights following the actual descending terrain spline!
	var step_kms: Array[float] = [7.66, 7.98, 8.56, 8.88, 9.32, 9.62]
	for km_s in step_kms:
		var sx: float = km_s * px
		var sgy: float = sample_ground_y(sx)
		_spawn_v3_grounded(walk_path_container, "v3_cliff_stepped.png", sx, sgy + 30.0, 0.06, Vector2(0.78, 0.70), -6, null, false, Color(0.92, 0.95, 0.98))

	# Handrails, switchback lanterns, Bahamut cairn & damp coastal ferns along the 60m descent
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 8.34 * px, sample_ground_y(8.34 * px) - 16.0, 0.14, Vector2(0.42, 0.42), -3)
	_spawn_trail_lantern(props_container, 8.46 * px, sample_ground_y(8.46 * px) - 14.0, 0.50, -2)
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 9.18 * px, sample_ground_y(9.18 * px) - 14.0, 0.14, Vector2(0.42, 0.42), -3, null, true)
	_spawn_v3_grounded(props_container, "v3_bahamut_cairn.png", 9.30 * px, sample_ground_y(9.30 * px) - 14.0, 0.10, Vector2(0.38, 0.38), -2)
	_spawn_trail_lantern(props_container, 9.46 * px, sample_ground_y(9.46 * px) - 14.0, 0.50, -2)
	_place_grounded_tree(7.84 * px, "v3_pine_windbent.png", 0.74, -12, false, -30.0)
	_place_grounded_tree(8.52 * px, "v3_pine_young_snag.png", 0.68, -12, true, -24.0)
	for km_f in [8.14, 8.70, 9.08, 9.54, 9.80]:
		_place_grounded_flora(km_f * px, "v3_flora_fern.png", 0.34, -2, int(round(km_f * 10)) % 2 == 0, -12.0)

	# Offshore sea stacks rising as the party descends toward sea level
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", 8.45 * px, 565.0, 0.08, Vector2(0.54, 0.52), -40, null, false, Color(0.72, 0.80, 0.88, 0.84))
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_arch.png",     9.35 * px, 610.0, 0.08, Vector2(0.60, 0.54), -38, null, true,  Color(0.70, 0.80, 0.88, 0.84))

	# Destination focal landmark: Wet basalt cliff mouth & glowing Pleamar B1 sea cavern (visible right ahead at km 9.6!)
	var b1_x := 10.02 * px
	var b1_gy := sample_ground_y(b1_x)
	_spawn_v3_grounded(props_container, "v3_pleamar_b1_cave.png", b1_x, b1_gy + 28.0, 0.10, Vector2(1.06, 1.06), -2)
	_spawn_dragon_signpost(props_container, 9.72 * px, sample_ground_y(9.72 * px) - 14.0, "Cuevas de\nPleamar · B1", 0.68, -2)

# ------------------------------------------------------------------------------
# P2 — CALAS INFERIORES, ARCOS MARINOS, AGUAS TERMALES Y B1 (km 0.0 .. 10.5)
# ------------------------------------------------------------------------------
func _populate_p2_segment(seg: TravelSegment, x0: float, x1: float) -> void:
	var px := active_px_per_km
	var mid_x := lerpf(x0, x1, 0.5)
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", lerpf(x0, x1, 0.28), 584.0, 0.08, Vector2(0.54, 0.50), -40, null, false, Color(0.76, 0.85, 0.90, 0.84))
	_spawn_v3_grounded(mid_landscape_container, "v3_cliff_arch.png",     lerpf(x0, x1, 0.72), 598.0, 0.08, Vector2(0.62, 0.54), -38, null, true,  Color(0.76, 0.85, 0.90, 0.86))

	var cliff_slots := [lerpf(x0, x1, 0.16), lerpf(x0, x1, 0.54), lerpf(x0, x1, 0.86)]
	for i in range(cliff_slots.size()):
		var cx := float(cliff_slots[i])
		var tex := "v3_cliff_buttress.png" if i % 2 == 0 else "v3_cliff_stepped.png"
		_spawn_v3_grounded(cliffs_trees_container, tex, cx, sample_ground_y(cx) + 20.0, 0.06, Vector2(0.84, 0.78), -18, null, i == 1)

	if seg.id == "P2.1":
		_spawn_v3_grounded(cliffs_trees_container, "v3_retiro_monastery.png", 0.30 * px, sample_ground_y(0.30 * px) - 24.0, 0.08, Vector2(0.84, 0.84), -14)
		_spawn_v3_grounded(walk_path_container, "v3_stone_wall.png", 0.44 * px, sample_ground_y(0.44 * px) - 18.0, 0.14, Vector2(0.44, 0.42), -3)
		_spawn_dragon_signpost(props_container, 0.82 * px, sample_ground_y(0.82 * px) - 16.0, "Calas Bajas\nMarea 6h", 0.70, -2)
		_place_grounded_tree(1.06 * px, "v3_pine_sweeping.png", 0.82, -12, false, -26.0)
	elif seg.id == "P2.2":
		_spawn_v3_grounded(cliffs_trees_container, "v3_cliff_arch.png", 3.35 * px, sample_ground_y(3.35 * px) + 18.0, 0.06, Vector2(0.94, 0.90), -10)
		var camp_x := 2.98 * px
		_spawn_camp_cluster(props_container, camp_x, sample_ground_y(camp_x) - 12.0, 0.66, -2)
		_spawn_dragon_signpost(props_container, 2.70 * px, sample_ground_y(2.70 * px) - 16.0, "Refugio\nCostero", 0.66, -2)
	elif seg.id == "P2.3":
		var hs_x := 6.18 * px
		_spawn_v3_grounded(props_container, "v3_hot_springs_pool.png", hs_x, sample_ground_y(hs_x) + 12.0, 0.16, Vector2(0.96, 0.92), -2)
		_spawn_dragon_signpost(props_container, 5.74 * px, sample_ground_y(5.74 * px) - 16.0, "Aguas\nTermales", 0.66, -2)
		_place_grounded_flora(hs_x - 240.0, "v3_flora_seagrass.png", 0.38, -2, false, -10.0)
		_place_grounded_flora(hs_x + 260.0, "v3_flora_fern.png", 0.40, -2, true, -10.0)
	elif seg.id == "P2.4":
		var b1_x := 10.12 * px
		_spawn_v3_grounded(props_container, "v3_pleamar_b1_cave.png", b1_x, sample_ground_y(b1_x) + 22.0, 0.10, Vector2(1.10, 1.10), -2)
		_spawn_trail_lantern(props_container, 9.66 * px, sample_ground_y(9.66 * px) - 14.0, 0.48, -2)

	for km_f in [0.22, 0.48, 0.78]:
		var fx := lerpf(x0, x1, km_f)
		_place_grounded_flora(fx, "v3_flora_seagrass.png" if fx > mid_x else "v3_flora_boulders.png", 0.36, -2, false, -14.0)

# ------------------------------------------------------------------------------
# P3 — TRAVESÍA COSTERA EN BOTE RETIRO ↔ PLEAMAR (km 0.0 .. 7.5)
# ------------------------------------------------------------------------------
func _populate_p3_segment(seg: TravelSegment, x0: float, x1: float) -> void:
	var coast_tint := Color(0.80, 0.86, 0.92, 0.92)
	var p3_cliffs: Array[String] = ["v3_cliff_buttress.png", "v3_cliff_seastack.png", "v3_cliff_arch.png"]
	for i in range(3):
		var cx := lerpf(x0 + 220.0, x1 - 220.0, float(i) / 2.2)
		var tex: String = p3_cliffs[i % 3]
		_spawn_v3_grounded(mid_landscape_container, tex, cx, 505.0 + float((i % 2) * 16), 0.08, Vector2(0.76, 0.72), -38, null, i == 1, coast_tint)
		if i % 2 == 0:
			_spawn_v3_grounded(mid_landscape_container, "v3_pine_windbent.png", cx + 32.0, 405.0, 0.06, Vector2(0.46, 0.46), -36, foliage_mat, false, coast_tint)

	if seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID:
		_spawn_v3_grounded(props_container, "v3_hot_springs_pool.png", lerpf(x0, x1, 0.54), 592.0, 0.16, Vector2(0.78, 0.74), -2)
	if seg.id == "P3.4":
		_spawn_v3_grounded(props_container, "v3_pleamar_b1_cave.png", x1 - 230.0, 626.0, 0.12, Vector2(1.12, 1.12), -2)

# ------------------------------------------------------------------------------
# R1 — TRAVESÍA MARINA NORTE AL PECIO DEL ROSA DE LOS VIENTOS (km 0.0 .. 4.0)
# ------------------------------------------------------------------------------
func _populate_r1_segment(seg: TravelSegment, x0: float, x1: float, persistence: TravelPersistence) -> void:
	var mist_tint := Color(0.72, 0.79, 0.85, 0.84)
	if seg.id in ["R1.1", "R1.2"]:
		_spawn_v3_grounded(mid_landscape_container, "v3_cliff_seastack.png", lerpf(x0, x1, 0.55), 486.0, 0.08, Vector2(0.58, 0.54), -40, null, false, mist_tint)
	if seg.id == "R1.3":
		_spawn_v3_grounded(props_container, "v3_dragon_bones_reef.png", lerpf(x0, x1, 0.62), 626.0, 0.14, Vector2(1.04, 1.00), 4)
	if seg.id == "R1.4":
		var n_state := String(persistence.pecio_state.get("narrative_state", "undiscovered"))
		if n_state != "vanished_forever":
			var wreck_tex_name := "v3_compass_rose_ghost.png" if n_state == "curse_broken_mist" else "v3_compass_rose_wreck.png"
			var wx := x1 - 210.0
			var wreck := _spawn_v3_grounded(props_container, wreck_tex_name, wx, 646.0, 0.16, Vector2(1.18, 1.18), 5)
			if wreck:
				wreck.name = "CompassRoseWreckSprite"
			var refl := _spawn_v3_grounded(props_container, wreck_tex_name, wx, 774.0, 0.16, Vector2(1.18, -0.46), 1, reflection_mat)
			if refl:
				refl.modulate.a = 0.36

func _place_grounded_tree(world_x: float, tex_name: String, sc: float, z_idx: int, flip_h: bool = false, y_bias: float = -24.0) -> Sprite2D:
	var gy := sample_ground_y(world_x) + y_bias
	return _spawn_v3_grounded(cliffs_trees_container, tex_name, world_x, gy, 0.05, Vector2(sc, sc), z_idx, foliage_mat, flip_h)

func _place_grounded_rock(world_x: float, tex_name: String, sc: float, z_idx: int, flip_h: bool = false, y_bias: float = -16.0, container: Node2D = null) -> Sprite2D:
	var gy := sample_ground_y(world_x) + y_bias
	var target := container if container != null else props_container
	return _spawn_v3_grounded(target, tex_name, world_x, gy, 0.10, Vector2(sc, sc), z_idx, null, flip_h)

func _place_grounded_flora(world_x: float, tex_name: String, sc: float, z_idx: int, flip_h: bool = false, y_bias: float = -14.0) -> Sprite2D:
	var gy := sample_ground_y(world_x) + y_bias
	return _spawn_v3_grounded(props_container, tex_name, world_x, gy, 0.10, Vector2(sc, sc), z_idx, foliage_mat, flip_h)

# ==============================================================================
# DYNAMIC SKY / CLOUDS / OCEAN / DEPTH-LAYERED ATMOSPHERIC LIGHTING
# ==============================================================================
func update_visuals(dt: float, cam_pos: Vector2, seg: TravelSegment, clock: TravelClock, weather: TravelWeather, tide: TravelTide, presentation: TravelPresentation) -> Dictionary:
	# Compute optically consistent horizon Y anchored smoothly to camera elevation
	var horizon_offset := -76.0
	if boat_mode:
		horizon_offset = -74.0
	elif seg != null and seg.id == "P1.3":
		horizon_offset = -92.0
	elif seg != null and (seg.biome_id in ["tidal_coves", "hot_springs", "pleamar_cavern"] or seg.id == "P1.4"):
		horizon_offset = -58.0
	var horizon_y := cam_pos.y + horizon_offset
	if boat_mode:
		horizon_y -= tide.water_height_norm * 10.0
	elif seg != null and seg.tidal_risk:
		# High tide visually raises sea level closer to low cove path
		horizon_y -= tide.water_height_norm * 26.0
	_last_horizon_y = horizon_y

	if sky_rect:
		sky_rect.size = Vector2(2800.0, 680.0)
		sky_rect.position = Vector2(cam_pos.x - 1400.0, horizon_y - 672.0)
	if ocean_rect:
		ocean_rect.size = Vector2(2800.0, 680.0)
		ocean_rect.position = Vector2(cam_pos.x - 1400.0, horizon_y)
		_water_level_px = horizon_y
	if far_islands_container:
		far_islands_container.position = Vector2(0.0, horizon_y)

	var biome_id := seg.biome_id if seg else "retiro_cliffs"
	var grad: Dictionary = BIOME_GRADIENTS.get(biome_id, BIOME_GRADIENTS["retiro_cliffs"])
	var darkness := clock.get_ambient_darkness()
	var phase := clock.get_day_phase()

	var zen: Color = grad["zenith_day"]
	var mid_sky: Color = grad.get("mid_day", zen.lerp(grad["horizon_day"], 0.48))
	var hor: Color = grad["horizon_day"]
	var sun_col := Color("#fff2cc")
	var cel_uv := Vector2(0.72, 0.34)
	var stars := 0.0

	if phase == TravelTypes.DayPhase.DAWN:
		zen = zen.lerp(Color("#2d3262"), 0.62)
		mid_sky = Color("#b86b7a").lerp(Color("#e89a72"), 0.45)
		hor = Color("#f6be88")
		sun_col = Color("#ffd48a")
		cel_uv = Vector2(0.28, 0.72)
		stars = 0.22
	elif phase == TravelTypes.DayPhase.MORNING:
		zen = zen.lerp(Color("#24588a"), 0.30)
		mid_sky = mid_sky.lerp(Color("#7eb0cc"), 0.25)
		hor = hor.lerp(Color("#e6e2cf"), 0.24)
		sun_col = Color("#fff3cf")
		cel_uv = Vector2(0.36, 0.44)
	elif phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK]:
		zen = Color("#1e1c40")
		mid_sky = Color("#7d405c") if phase == TravelTypes.DayPhase.DUSK else Color("#b65458")
		hor = Color("#f08a56") if phase == TravelTypes.DayPhase.SUNSET else Color("#c9624c")
		sun_col = Color("#ff9c54")
		cel_uv = Vector2(0.76, 0.74)
		stars = 0.38 if phase == TravelTypes.DayPhase.DUSK else 0.12
	elif phase == TravelTypes.DayPhase.NIGHT:
		zen = Color("#091020")
		mid_sky = Color("#13223c")
		hor = Color("#243b5c")
		sun_col = Color("#d6e6ff")
		cel_uv = Vector2(0.68, 0.34)
		stars = 0.94

	var overcast := clampf(weather.intensity * 0.68 + weather.fog_density * 0.38, 0.0, 1.0)
	if overcast > 0.05:
		var storm_gray := Color("#2a3748") if phase == TravelTypes.DayPhase.NIGHT else Color("#526374")
		zen = zen.lerp(storm_gray * 0.75, overcast * 0.58)
		mid_sky = mid_sky.lerp(storm_gray, overcast * 0.55)
		hor = hor.lerp(storm_gray * 1.25, overcast * 0.48)

	if sky_mat:
		sky_mat.set_shader_parameter("zenith_color", zen)
		sky_mat.set_shader_parameter("mid_sky_color", mid_sky)
		sky_mat.set_shader_parameter("horizon_color", hor)
		sky_mat.set_shader_parameter("sun_color", sun_col)
		sky_mat.set_shader_parameter("celestial_uv", cel_uv)
		sky_mat.set_shader_parameter("celestial_radius", 0.022 if phase != TravelTypes.DayPhase.NIGHT else 0.019)
		sky_mat.set_shader_parameter("aspect_ratio", 2800.0 / 680.0)
		sky_mat.set_shader_parameter("star_strength", stars * (1.0 - weather.rain_amount * 0.85))
		sky_mat.set_shader_parameter("overcast_amount", overcast)
		sky_mat.set_shader_parameter("storm_flash", weather.storm_flash)

	var ws: Color = (grad["water_shallow"] as Color).lerp(Color("#123042"), darkness * 0.68)
	var wm: Color = (grad.get("water_mid", ws.lerp(grad["water_deep"], 0.5)) as Color).lerp(Color("#0c2032"), darkness * 0.72)
	var wd: Color = (grad["water_deep"] as Color).lerp(Color("#06121e"), darkness * 0.78)
	if phase == TravelTypes.DayPhase.DAWN:
		ws = ws.lerp(Color("#546874"), 0.20)
		wm = wm.lerp(Color("#364c62"), 0.22)
	elif phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK]:
		ws = ws.lerp(Color("#4a4258"), 0.25)
		wm = wm.lerp(Color("#2d2c46"), 0.28)
	if ocean_mat:
		ocean_mat.set_shader_parameter("shallow_color", ws)
		ocean_mat.set_shader_parameter("mid_sea_color", wm)
		ocean_mat.set_shader_parameter("deep_color", wd)
		ocean_mat.set_shader_parameter("horizon_mist_color", hor)
		ocean_mat.set_shader_parameter("sun_reflect_color", sun_col)
		ocean_mat.set_shader_parameter("choppiness", weather.get_wave_choppiness() + (0.24 if seg and seg.tidal_risk else 0.0))
		ocean_mat.set_shader_parameter("tide_height", tide.water_height_norm)
		ocean_mat.set_shader_parameter("sun_glint", clampf(1.05 - weather.rain_amount * 0.68 - darkness * 0.35, 0.22, 1.15))
		ocean_mat.set_shader_parameter("pleamar_iridescence", 0.78 if (seg and seg.id in ["P2.4", "P3.4", "P1.4"]) else (0.35 if seg and seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID else 0.0))
		ocean_mat.set_shader_parameter("horizon_sun_x", cel_uv.x)
		ocean_mat.set_shader_parameter("world_scroll_x", cam_pos.x)
		ocean_mat.set_shader_parameter("mist_amount", clampf(weather.fog_density + (seg.mist_density if seg else 0.14), 0.12, 0.85))
		ocean_mat.set_shader_parameter("shore_foam_amount", 0.0 if boat_mode else (0.55 if (seg and seg.tidal_risk) else 0.15))

	# Unified atmospheric environmental lighting tint across ALL layers (zero disconnected layers!)
	var env_tint: Color = grad["tint_day"]
	if phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK]:
		env_tint = env_tint.lerp(Color("#ffb884"), 0.44)
	elif phase == TravelTypes.DayPhase.DAWN:
		env_tint = env_tint.lerp(Color("#ffd8b4"), 0.38)
	elif phase == TravelTypes.DayPhase.NIGHT:
		env_tint = env_tint.lerp(Color("#607ca8"), 0.60)
	if weather.current_kind in [TravelTypes.WeatherKind.RAIN, TravelTypes.WeatherKind.STORM]:
		env_tint = env_tint.lerp(Color("#7f94ab"), 0.38)

	var dark_scale := lerpf(1.0, 0.44, darkness)
	var world_grade := Color(env_tint.r * dark_scale, env_tint.g * dark_scale, env_tint.b * lerpf(1.0, 0.60, darkness), 1.0)

	# Depth-layered aerial perspective: distant layers shift smoothly toward horizon haze!
	if far_islands_container:
		var far_col := hor.lerp(mid_sky, 0.36).lerp(Color("#1b2d48"), darkness * 0.55)
		far_islands_container.modulate = Color(far_col.r, far_col.g, far_col.b, 0.92)
	if mid_landscape_container:
		mid_landscape_container.modulate = world_grade.lerp(hor, 0.34)
	if cliffs_trees_container:
		cliffs_trees_container.modulate = world_grade.lerp(hor, 0.12)
	if walk_path_container:
		walk_path_container.modulate = world_grade
	if props_container:
		props_container.modulate = world_grade
	if wildlife_container:
		wildlife_container.modulate = world_grade
	if foreground_container:
		foreground_container.modulate = Color(world_grade.r * 0.86, world_grade.g * 0.88, world_grade.b * 0.92, 1.0)

	# Animate & tint drifting 3-plane sky clouds
	var cloud_tint := Color("#fffef8").lerp(hor, 0.35).lerp(sun_col, 0.25 if phase in [TravelTypes.DayPhase.DAWN, TravelTypes.DayPhase.SUNSET] else 0.08)
	if phase == TravelTypes.DayPhase.NIGHT:
		cloud_tint = Color("#364d72")
	elif overcast > 0.35:
		cloud_tint = cloud_tint.lerp(Color("#4c5c6e"), overcast * 0.65)
	var wind_mult := 0.8 + weather.wind_strength * 1.4
	for citem in _cloud_items:
		var cnode: Sprite2D = citem["node"]
		var lsx := float(citem["layer_sx"])
		var center_x := cam_pos.x * lsx
		cnode.position.x -= float(citem["speed"]) * wind_mult * dt
		if cnode.position.x < center_x - 1650.0:
			cnode.position.x += 3300.0
		elif cnode.position.x > center_x + 1650.0:
			cnode.position.x -= 3300.0
		cnode.position.y = horizon_y + float(citem["rel_y"])
		cnode.modulate = Color(cloud_tint.r, cloud_tint.g, cloud_tint.b, float(citem["base_alpha"]) * (1.0 if phase != TravelTypes.DayPhase.NIGHT else 0.72))

	# Lantern warm glow halos at dawn/dusk/night/mist
	var lantern_vis := clampf(darkness * 1.25 + weather.fog_density * 0.45, 0.0, 0.92)
	var pulse := 0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.005)
	for halo in _lantern_halos:
		if is_instance_valid(halo):
			halo.modulate.a = lantern_vis * pulse

	if foliage_mat:
		# Parent containers already apply depth-layered atmospheric tint & darkness via COLOR
		foliage_mat.set_shader_parameter("wind_strength", maxf(weather.wind_strength, seg.wind_strength if seg else 0.25))
		foliage_mat.set_shader_parameter("env_tint", Color.WHITE)
		foliage_mat.set_shader_parameter("darkness", 0.0)

	if atmo_mat:
		var horizon_uv := clampf((horizon_y - (cam_pos.y - VIEWPORT_H * 0.5)) / VIEWPORT_H, 0.25, 0.68)
		atmo_mat.set_shader_parameter("horizon_uv_y", horizon_uv)
		atmo_mat.set_shader_parameter("fog_veil", clampf(weather.fog_density * 0.85 + (seg.mist_density * 0.75 if seg else 0.06), 0.03, 0.46))
		atmo_mat.set_shader_parameter("fog_color", hor.lerp(Color("#7e92a4"), weather.intensity * 0.45))
		atmo_mat.set_shader_parameter("god_rays_strength", 0.16 * (1.0 - darkness) * (1.0 - weather.rain_amount))
		atmo_mat.set_shader_parameter("vignette_strength", 0.18 + (0.14 if darkness > 0.5 else 0.0))
		atmo_mat.set_shader_parameter("letterbox_ratio", presentation.letterbox_ratio * 0.11 if presentation else 0.0)

	# Viewport-culled particles
	if rain_particles:
		rain_particles.emitting = weather.rain_amount > 0.2
		rain_particles.modulate.a = clampf(weather.rain_amount, 0.05, 1.0)
	if mist_particles:
		mist_particles.emitting = weather.fog_density > 0.12 or (seg != null and seg.mist_density > 0.16)
	if spore_particles:
		spore_particles.emitting = darkness > 0.35 or (seg != null and seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID)

	# Animate ambient wildlife (hide seagulls at night or heavy storm!)
	var t_sec := Time.get_ticks_msec() * 0.001
	var show_gulls := darkness < 0.50 and weather.rain_amount < 0.45
	for item in _wildlife_items:
		var node: Sprite2D = item["node"]
		var anchor: Vector2 = item["anchor"]
		var ph := float(item["phase"])
		if String(item["kind"]) == "gull":
			node.visible = show_gulls
			node.position = anchor + Vector2(sin(t_sec * 0.65 + ph) * 34.0, cos(t_sec * 1.3 + ph) * 9.0)
		elif String(item["kind"]) == "crab":
			node.position = anchor + Vector2(sin(t_sec * 0.9 + ph) * 18.0, 0.0)

	return {
		"env_tint": env_tint,
		"wetness": weather.rain_amount,
		"darkness": darkness,
		"rim_color": sun_col,
	}
