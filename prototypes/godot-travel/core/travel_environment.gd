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
const CoastalStripScript = preload("travel_coastal_strip.gd")
const Inland = preload("res://campaigns/stormwreck/p1/inland.gd")
var inland: Inland
const Pleamar = preload("res://campaigns/stormwreck/pleamar/exterior.gd")
var pleamar: Pleamar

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
var active_route: TravelRoute = null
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
var forest_hearth := Vector2(-1e5, -1e5)
var forest_lamp: Vector2
var cloud_mat: ShaderMaterial
var mid_islet_atmo_mat: ShaderMaterial
var foliage_mat: ShaderMaterial ## Trees/pines (foliage_kind = 0, roots/lower trunk locked)
var shrub_foliage_mat: ShaderMaterial ## Ferns/grass/heather/wildflowers (foliage_kind = 1, base locked)
var reflection_mat: ShaderMaterial
var shore_foam_mat: ShaderMaterial
var terrain_shader: Shader = null
var tidal_walkway_shader: Shader = null
var _terrain_mats: Array[ShaderMaterial] = []
var _tidal_walkway_mats: Array[ShaderMaterial] = []
var _emissive_overlays: Array[Dictionary] = []

var clouds_high_container: Node2D
var clouds_mid_container: Node2D
var clouds_low_container: Node2D
var far_islands_container: Node2D
var mid_landscape_container: Node2D
var cliffs_trees_container: Node2D
var trail_backdrop_container: Node2D ## Anchored to L5_WalkPath (scroll_scale 1.0) so trail trees/cliffs/Retiro never slide against roots/shadows!
var walk_path_container: Node2D
var props_container: Node2D
var actors_slot: Node2D
var foreground_container: Node2D
var wildlife_container: Node2D
var _fog_mid_container: Node2D
var _fog_near_container: Node2D
var _fog_fg_container: Node2D
var fx_layer: CanvasLayer
var living_world: TravelLivingWorld = null

var rain_particles: CPUParticles2D
var rain_far_particles: CPUParticles2D
var rain_splash_particles: CPUParticles2D
var mist_particles: CPUParticles2D
var spore_particles: CPUParticles2D
var leaf_particles: CPUParticles2D
var pollen_particles: CPUParticles2D
var spray_particles: CPUParticles2D

var _textures: Dictionary = {}
var _wildlife_items: Array[Dictionary] = []
var _cloud_items: Array[Dictionary] = []
var _fog_banks: Array[Dictionary] = []
var _lantern_halos: Array[Sprite2D] = []
var _point_lights: Array[Dictionary] = []
var _warm_light_spots: Array[Dictionary] = []
var _shade_zones: Array[Dictionary] = []
var _trail_shadows: Array[Dictionary] = []
var _terrain_knots: Array[Vector2] = [] ## Vector2(km, world_y)
var _water_level_px: float = 0.0
var _last_horizon_y: float = HORIZON_Y
var _last_darkness: float = 0.0
var _last_fog_density: float = 0.0
var _maritime_landmarks: Dictionary = {} ## dest_id -> {anchor_x, sprites, foam_sprites, reflections, base_scale}
var _maritime_depth_ratio: float = 0.0
var _maritime_heading_deg: float = 0.0
var _coastal_strip: Node2D = null
var _retiro_depth_rig: Array[Dictionary] = [] ## CORRECCIÓN 03: 6-plane physical depth rig (D1..D6 + foams + reflections + mist veils)
var _retiro_depth_mat: ShaderMaterial = null
var _retiro_emissive_depth_mat: ShaderMaterial = null
var _retiro_atmo_mats: Array[Dictionary] = []
var _retiro_mist_mats: Array[Dictionary] = []
var _retiro_refl_entries: Array[Dictionary] = []
var _anchored_refl_mats: Array[Dictionary] = []
var _r1_rock_prop_mat: ShaderMaterial = null
var _camp_cove_mat: ShaderMaterial = null
var _pecio_hd2d_mats: Array[ShaderMaterial] = []
var _thermal_pool: ShaderMaterial
var _breaking_wave_mats: Array[ShaderMaterial] = []
var _pecio_mist_mat: ShaderMaterial = null
var _pecio_mist_front_mat: ShaderMaterial = null
var _r1_floating_debris: Array[Dictionary] = []
var _retiro_emissive_refl_mat: ShaderMaterial = null
var _retiro_emissive_refl: Sprite2D = null
var _retiro_d6_mat: ShaderMaterial = null
var _retiro_d6_foam_mat: ShaderMaterial = null
var _retiro_bokeh_mat: ShaderMaterial = null
var _west_island_atmo_mat: ShaderMaterial = null
var _retiro_godray_mats: Array[Dictionary] = []
var _retiro_distant_gulls: Array[Dictionary] = []
var _last_cam_y: float = 450.0
var _retiro_rig_anchor_x: float = 317.0
var _retiro_rig_anchor_y: float = 608.0
var _retiro_rig_scale: float = 0.82
var _retiro_rig_tint: Color = Color.WHITE
var _last_cam_x: float = 317.0
var _sign_font: Font = null
static var _warm_halo_tex: Texture2D = null
static var _soft_puff_tex: Texture2D = null
static var _rain_streak_tex: Texture2D = null
static var _leaf_tex: Texture2D = null
static var _splash_tex: Texture2D = null
static var _fog_bank_tex: Texture2D = null
static var _trail_shadow_tex: Texture2D = null
static var _point_light_tex: Texture2D = null
static var _floating_timber_texs: Dictionary = {}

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
	var img := Image.create(6, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(36):
		var v := float(y) / 35.0
		var a := sin(v * PI) * 0.90
		img.set_pixel(2, y, Color(0.84, 0.93, 1.0, a * 0.55))
		img.set_pixel(3, y, Color(0.92, 0.97, 1.0, a))
		img.set_pixel(4, y, Color(0.82, 0.92, 1.0, a * 0.40))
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

static func _get_point_light_tex() -> Texture2D:
	if _point_light_tex != null:
		return _point_light_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.96, 0.90, 0.42), Color(1.0, 0.90, 0.80, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 192
	gt.height = 192
	_point_light_tex = gt
	return _point_light_tex

static func _get_leaf_tex() -> Texture2D:
	if _leaf_tex != null:
		return _leaf_tex
	var img := Image.create(14, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in range(1, 13):
		var nx := (float(x) - 7.0) / 6.0
		var half_h := maxf(0.4, (1.0 - nx * nx) * 2.8)
		var cy := 4.0 + sin(nx * 2.0) * 0.9
		for y in range(8):
			var d := absf(float(y) - cy)
			if d <= half_h:
				var col := Color("#7a9952") if d < half_h * 0.55 else Color("#536d37")
				img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(1.0 - d / (half_h + 0.4), 0.25, 0.95)))
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex

static func _get_splash_tex() -> Texture2D:
	if _splash_tex != null:
		return _splash_tex
	var img := Image.create(18, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Delicate V-crown raindrop impact splash
	for i in range(4):
		var t := float(i) / 3.0
		var lx := clampi(int(round(8.0 - t * 6.0)), 0, 17)
		var rx := clampi(int(round(10.0 + t * 6.0)), 0, 17)
		var yy := clampi(int(round(8.0 - sin(t * PI * 0.85) * 6.5)), 0, 9)
		var a := (1.0 - t * 0.55) * 0.80
		img.set_pixel(lx, yy, Color(0.88, 0.95, 1.0, a))
		img.set_pixel(rx, yy, Color(0.88, 0.95, 1.0, a))
	for x in range(5, 13):
		img.set_pixel(x, 8, Color(0.82, 0.92, 0.98, 0.52))
	_splash_tex = ImageTexture.create_from_image(img)
	return _splash_tex

static func _get_fog_bank_tex() -> Texture2D:
	if _fog_bank_tex != null:
		return _fog_bank_tex
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var nx := (float(x) / float(w - 1)) * 2.0 - 1.0
			var lobe := 0.72 + 0.28 * sin(nx * 4.5 + 0.6) * cos(ny * 2.2)
			var env := maxf(0.0, 1.0 - nx * nx) * maxf(0.0, 1.0 - ny * ny)
			var a := pow(env, 1.45) * lobe * 0.78
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	_fog_bank_tex = ImageTexture.create_from_image(img)
	return _fog_bank_tex

static func _get_trail_shadow_tex() -> Texture2D:
	if _trail_shadow_tex != null:
		return _trail_shadow_tex
	var w := 96
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var nx := (float(x) / float(w - 1)) * 2.0 - 1.0
			var d := sqrt(nx * nx + ny * ny)
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.6) * 0.42
			img.set_pixel(x, y, Color(0.05, 0.08, 0.14, a))
	_trail_shadow_tex = ImageTexture.create_from_image(img)
	return _trail_shadow_tex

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

func _load_art_v4(name: String) -> Texture2D:
	var key := "v4:" + name
	if _textures.has(key):
		return _textures[key]
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/v4_3d2d/" + name)
	var tex := TravelResourceResolver.load_image_texture_safe(p, true, false)
	if tex != null:
		_textures[key] = tex
		return tex
	return _load_art_v3(name)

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
	layer_mid_landscape = _make_parallax("L3_MidLandscape", Vector2(0.48, 1.0), Vector2(0, 0), -45)
	layer_cliffs_trees = _make_parallax("L4_CliffsTrees", Vector2(0.84, 1.0), Vector2(0, 0), -25)
	layer_walk_path = _make_parallax("L5_WalkPath", Vector2(1.0, 1.0), Vector2(0, 0), -5)
	layer_actors_props = _make_parallax("L6_ActorsProps", Vector2(1.0, 1.0), Vector2(0, 0), 10)
	layer_foreground = _make_parallax("L7_ForegroundFoliage", Vector2(1.16, 1.0), Vector2(0, 0), 45)
	layer_atmosphere = _make_parallax("L8_AtmosphereFX", Vector2(0.0, 0.0), Vector2(0, 0), 80)

	# Shaders
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = _load_shader("travel_sky.gdshader")
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = _load_shader("travel_ocean_2d.gdshader")
	atmo_mat = ShaderMaterial.new()
	atmo_mat.shader = _load_shader("travel_atmosphere_grade.gdshader")
	var cloud_sh := _load_shader("travel_cloud_soft.gdshader")
	if cloud_sh != null:
		cloud_mat = ShaderMaterial.new()
		cloud_mat.shader = cloud_sh
	var far_is_sh := _load_shader("travel_far_island_atmo.gdshader")
	if far_is_sh != null:
		mid_islet_atmo_mat = ShaderMaterial.new()
		mid_islet_atmo_mat.shader = far_is_sh
		mid_islet_atmo_mat.set_shader_parameter("haze_strength", 0.44)
		mid_islet_atmo_mat.set_shader_parameter("base_mist_strength", 0.66)
	var sway_shader := _load_shader("travel_foliage_sway.gdshader")
	foliage_mat = ShaderMaterial.new()
	foliage_mat.shader = sway_shader
	foliage_mat.set_shader_parameter("foliage_kind", 0)
	shrub_foliage_mat = ShaderMaterial.new()
	shrub_foliage_mat.shader = sway_shader
	shrub_foliage_mat.set_shader_parameter("foliage_kind", 1)
	reflection_mat = ShaderMaterial.new()
	reflection_mat.shader = _load_shader("travel_water_reflection.gdshader")
	shore_foam_mat = ShaderMaterial.new()
	shore_foam_mat.shader = _load_shader("travel_shore_foam.gdshader")
	terrain_shader = _load_shader("travel_terrain_2d.gdshader")
	tidal_walkway_shader = _load_shader("travel_tidal_walkway.gdshader")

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
	_fog_mid_container = Node2D.new()
	_fog_mid_container.z_index = -30
	layer_mid_landscape.add_child(_fog_mid_container)

	cliffs_trees_container = Node2D.new()
	layer_cliffs_trees.add_child(cliffs_trees_container)

	trail_backdrop_container = Node2D.new()
	trail_backdrop_container.name = "TrailBackdrop"
	trail_backdrop_container.z_index = -18
	layer_walk_path.add_child(trail_backdrop_container)

	walk_path_container = Node2D.new()
	layer_walk_path.add_child(walk_path_container)
	_fog_near_container = Node2D.new()
	_fog_near_container.z_index = 2
	layer_walk_path.add_child(_fog_near_container)

	props_container = Node2D.new()
	layer_actors_props.add_child(props_container)

	actors_slot = Node2D.new()
	actors_slot.name = "ActorsSlot"
	actors_slot.z_index = 18
	layer_actors_props.add_child(actors_slot)

	wildlife_container = Node2D.new()
	layer_actors_props.add_child(wildlife_container)

	living_world = TravelLivingWorld.new()
	living_world.name = "TravelLivingWorld"
	add_child(living_world)
	living_world.bind(self, wildlife_container, mid_landscape_container)

	foreground_container = Node2D.new()
	layer_foreground.add_child(foreground_container)
	_fog_fg_container = Node2D.new()
	_fog_fg_container.z_index = 50
	layer_foreground.add_child(_fog_fg_container)
	_populate_fog_banks()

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

	# Curated asymmetrical 3-plane sky cloud composition spanning -1850..+2950 with non-uniform scales & varied silhouettes
	# so every stretch of the 4 km voyage exhibits a distinct, natural maritime sky without repetitive clumps!
	var cloud_specs := [
		# High altitude cirrus & wispy tops (slow drift, delicate elongated forms)
		{"layer": 0, "tex": "v3_cloud_cirrus_wisp.png",  "x": -1680.0, "rel_y": -334.0, "sc": Vector2(1.24, 0.94), "alpha": 0.64, "speed": 3.4, "flip": false},
		{"layer": 0, "tex": "v3_cloud_puff_small.png",   "x":  -780.0, "rel_y": -286.0, "sc": Vector2(1.06, 0.84), "alpha": 0.62, "speed": 4.2, "flip": true},
		{"layer": 0, "tex": "v3_cloud_strato_long.png",  "x":    40.0, "rel_y": -348.0, "sc": Vector2(1.18, 0.72), "alpha": 0.56, "speed": 3.7, "flip": false},
		{"layer": 0, "tex": "v3_cloud_cirrus_wisp.png",  "x":   890.0, "rel_y": -318.0, "sc": Vector2(1.36, 0.88), "alpha": 0.62, "speed": 4.0, "flip": true},
		{"layer": 0, "tex": "v3_cloud_cumulus_tall.png", "x":  1740.0, "rel_y": -264.0, "sc": Vector2(0.94, 0.86), "alpha": 0.68, "speed": 4.5, "flip": false},
		{"layer": 0, "tex": "v3_cloud_puff_small.png",   "x":  2640.0, "rel_y": -326.0, "sc": Vector2(1.14, 0.78), "alpha": 0.58, "speed": 3.6, "flip": false},
		# Mid altitude sculptural cumulus (varied aspect ratios & asymmetric spacing for wide breathing sky!)
		{"layer": 1, "tex": "v3_cloud_cumulus_wide.png", "x": -1720.0, "rel_y": -212.0, "sc": Vector2(1.34, 1.06), "alpha": 0.84, "speed": 7.2, "flip": false},
		{"layer": 1, "tex": "v3_cloud_puffs.png",        "x":  -940.0, "rel_y": -252.0, "sc": Vector2(1.12, 0.92), "alpha": 0.78, "speed": 8.4, "flip": true},
		{"layer": 1, "tex": "v3_cloud_cumulus_tall.png", "x":  -180.0, "rel_y": -248.0, "sc": Vector2(1.18, 1.16), "alpha": 0.86, "speed": 7.9, "flip": true},
		{"layer": 1, "tex": "v3_cloud_strato_long.png",  "x":   560.0, "rel_y": -194.0, "sc": Vector2(1.38, 0.96), "alpha": 0.80, "speed": 8.8, "flip": false},
		{"layer": 1, "tex": "v3_cloud_puff_low.png",     "x":  1340.0, "rel_y": -226.0, "sc": Vector2(1.24, 1.04), "alpha": 0.82, "speed": 7.6, "flip": false},
		{"layer": 1, "tex": "v3_cloud_cumulus_wide.png", "x":  2140.0, "rel_y": -238.0, "sc": Vector2(1.08, 0.94), "alpha": 0.80, "speed": 8.3, "flip": true},
		{"layer": 1, "tex": "v3_cloud_puffs.png",        "x":  2860.0, "rel_y": -206.0, "sc": Vector2(1.22, 0.96), "alpha": 0.78, "speed": 7.8, "flip": false},
		# Low marine horizon banks & soft mist (closest to sea line, faster gentle drift)
		{"layer": 2, "tex": "v3_cloud_seamist.png",      "x": -1480.0, "rel_y":  -74.0, "sc": Vector2(1.48, 1.04), "alpha": 0.66, "speed": 12.2, "flip": false},
		{"layer": 2, "tex": "v3_cloud_puff_low.png",     "x":  -540.0, "rel_y": -108.0, "sc": Vector2(1.26, 0.88), "alpha": 0.68, "speed": 13.8, "flip": false},
		{"layer": 2, "tex": "v3_cloud_strato_long.png",  "x":   380.0, "rel_y":  -84.0, "sc": Vector2(1.32, 0.82), "alpha": 0.64, "speed": 12.9, "flip": true},
		{"layer": 2, "tex": "v3_cloud_seamist.png",      "x":  1280.0, "rel_y":  -64.0, "sc": Vector2(1.56, 1.08), "alpha": 0.62, "speed": 13.4, "flip": true},
		{"layer": 2, "tex": "v3_cloud_puff_small.png",   "x":  2120.0, "rel_y": -106.0, "sc": Vector2(1.18, 0.86), "alpha": 0.66, "speed": 11.8, "flip": false},
		{"layer": 2, "tex": "v3_cloud_seamist.png",      "x":  2900.0, "rel_y":  -70.0, "sc": Vector2(1.42, 0.98), "alpha": 0.64, "speed": 12.6, "flip": false},
	]
	var containers := [clouds_high_container, clouds_mid_container, clouds_low_container]
	var scales_x := [0.06, 0.12, 0.19]
	for spec in cloud_specs:
		var tex := _load_art_v3(String(spec["tex"]))
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if cloud_mat != null:
			sp.material = cloud_mat
		sp.centered = true
		sp.flip_h = bool(spec["flip"])
		var sc_v: Vector2 = spec["sc"] as Vector2
		sp.scale = sc_v
		sp.position = Vector2(float(spec["x"]), HORIZON_Y + float(spec["rel_y"]))
		sp.modulate = Color(1.0, 1.0, 1.0, float(spec["alpha"]))
		var lidx := int(spec["layer"])
		containers[lidx].add_child(sp)
		_cloud_items.append({
			"node": sp,
			"tex": String(spec["tex"]),
			"layer_sx": scales_x[lidx],
			"rel_y": float(spec["rel_y"]),
			"speed": float(spec["speed"]),
			"base_alpha": float(spec["alpha"]),
		})

func _populate_far_skyline() -> void:
	for ch in far_islands_container.get_children():
		ch.queue_free()
	# EXP01-R3 Fase 8.1: 100% PHYSICALLY OPAQUE distant volcanic silhouettes (alpha = 1.0, NO cloud_mat transparency!).
	# Atmospheric depth is achieved purely via cool hazy value/contrast grading, NEVER see-through opacity.
	var islands := [
		{"tex": "v3_far_bluff.png",       "x": -340.0, "sc": Vector2(0.82, 0.76), "tint": Color(0.82, 0.88, 0.94, 1.0), "flip": false},
		{"tex": "v3_far_island_peak.png", "x":  660.0, "sc": Vector2(0.95, 0.92), "tint": Color(0.86, 0.91, 0.96, 1.0), "flip": false},
		{"tex": "v3_far_seastacks.png",   "x": 1520.0, "sc": Vector2(0.86, 0.84), "tint": Color(0.80, 0.87, 0.93, 1.0), "flip": false},
		{"tex": "v3_far_bluff.png",       "x": 2360.0, "sc": Vector2(0.76, 0.70), "tint": Color(0.78, 0.85, 0.92, 1.0), "flip": true},
	]
	for i in range(islands.size()):
		var item: Dictionary = islands[i]
		var tex := _load_art_v3(String(item["tex"]))
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.name = "FarSkylineIsland_%d" % i
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.centered = true
		sp.flip_h = bool(item["flip"])
		sp.scale = item["sc"] as Vector2
		# Bottom-align strictly onto horizon line (y = 0 in far_islands_container)
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.48)
		sp.position = Vector2(float(item["x"]), 4.0)
		sp.modulate = item["tint"] as Color
		sp.set_meta("orig_pos", sp.position)
		sp.set_meta("orig_scale", sp.scale)
		sp.set_meta("orig_modulate", sp.modulate)
		sp.set_meta("orig_name", String(sp.name))
		far_islands_container.add_child(sp)
	far_islands_container.position = Vector2(0.0, HORIZON_Y)

func _populate_fog_banks() -> void:
	for c in [_fog_mid_container, _fog_near_container, _fog_fg_container]:
		if c != null:
			for ch in c.get_children():
				ch.queue_free()
	_fog_banks.clear()
	var tex := _get_fog_bank_tex()
	var specs := [
		# Mid-plane valley/cliff mist banks (parallax 0.42)
		{"c": _fog_mid_container, "sx": 0.42, "x": -780.0, "rel_y": 148.0, "scale": Vector2(4.2, 2.2), "speed": 11.0, "alpha": 0.48},
		{"c": _fog_mid_container, "sx": 0.42, "x":  180.0, "rel_y": 172.0, "scale": Vector2(4.6, 2.4), "speed": 9.5,  "alpha": 0.44},
		{"c": _fog_mid_container, "sx": 0.42, "x": 1120.0, "rel_y": 156.0, "scale": Vector2(4.0, 2.1), "speed": 12.2, "alpha": 0.46},
		# Walk-plane trailing mist wisps wrapping trail edges (parallax 1.0)
		{"c": _fog_near_container, "sx": 1.0, "x": -620.0, "rel_y": 248.0, "scale": Vector2(3.4, 1.45), "speed": 22.0, "alpha": 0.34},
		{"c": _fog_near_container, "sx": 1.0, "x":  340.0, "rel_y": 266.0, "scale": Vector2(3.8, 1.55), "speed": 19.0, "alpha": 0.30},
		{"c": _fog_near_container, "sx": 1.0, "x": 1280.0, "rel_y": 252.0, "scale": Vector2(3.5, 1.40), "speed": 24.0, "alpha": 0.32},
		# Foreground delicate low mist ribbons (parallax 1.18)
		{"c": _fog_fg_container, "sx": 1.18, "x": -480.0, "rel_y": 335.0, "scale": Vector2(4.4, 1.6), "speed": 30.0, "alpha": 0.24},
		{"c": _fog_fg_container, "sx": 1.18, "x":  680.0, "rel_y": 348.0, "scale": Vector2(4.8, 1.7), "speed": 27.0, "alpha": 0.22},
	]
	for spec in specs:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.scale = spec["scale"] as Vector2
		sp.position = Vector2(float(spec["x"]), HORIZON_Y + float(spec["rel_y"]))
		sp.modulate = Color(0.88, 0.94, 0.98, 0.0)
		var parent_c: Node2D = spec["c"]
		parent_c.add_child(sp)
		_fog_banks.append({
			"node": sp,
			"layer_sx": float(spec["sx"]),
			"rel_y": float(spec["rel_y"]),
			"speed": float(spec["speed"]),
			"base_alpha": float(spec["alpha"]),
		})

func _build_particles() -> void:
	# 1. Foreground crisp angled rain streaks (auto-aligned to velocity vector for wind slash!)
	rain_particles = CPUParticles2D.new()
	rain_particles.name = "RainParticles"
	rain_particles.texture = _get_rain_streak_tex()
	rain_particles.amount = 240
	rain_particles.lifetime = 0.72
	rain_particles.particle_flag_align_y = true
	rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_particles.emission_rect_extents = Vector2(1150, 24)
	rain_particles.position = Vector2(960, -15)
	rain_particles.direction = Vector2(-0.34, 1.0)
	rain_particles.spread = 2.5
	rain_particles.initial_velocity_min = 820.0
	rain_particles.initial_velocity_max = 1060.0
	rain_particles.scale_amount_min = 0.85
	rain_particles.scale_amount_max = 1.40
	rain_particles.color = Color(0.84, 0.93, 1.0, 0.48)
	rain_particles.emitting = false
	fx_layer.add_child(rain_particles)

	# 2. Distant softer secondary rain layer for genuine depth volume
	rain_far_particles = CPUParticles2D.new()
	rain_far_particles.name = "RainFarParticles"
	rain_far_particles.texture = _get_rain_streak_tex()
	rain_far_particles.amount = 140
	rain_far_particles.lifetime = 1.15
	rain_far_particles.particle_flag_align_y = true
	rain_far_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_far_particles.emission_rect_extents = Vector2(1150, 24)
	rain_far_particles.position = Vector2(960, -15)
	rain_far_particles.direction = Vector2(-0.26, 1.0)
	rain_far_particles.spread = 3.5
	rain_far_particles.initial_velocity_min = 480.0
	rain_far_particles.initial_velocity_max = 640.0
	rain_far_particles.scale_amount_min = 0.48
	rain_far_particles.scale_amount_max = 0.78
	rain_far_particles.color = Color(0.76, 0.88, 0.96, 0.26)
	rain_far_particles.emitting = false
	fx_layer.add_child(rain_far_particles)

	# 3. Ground impact rain splashes along trail height band
	rain_splash_particles = CPUParticles2D.new()
	rain_splash_particles.name = "RainSplashParticles"
	rain_splash_particles.texture = _get_splash_tex()
	rain_splash_particles.amount = 42
	rain_splash_particles.lifetime = 0.24
	rain_splash_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_splash_particles.emission_rect_extents = Vector2(780, 48)
	rain_splash_particles.position = Vector2(800, 625)
	rain_splash_particles.direction = Vector2(0.0, -1.0)
	rain_splash_particles.spread = 15.0
	rain_splash_particles.initial_velocity_min = 8.0
	rain_splash_particles.initial_velocity_max = 24.0
	rain_splash_particles.scale_amount_min = 0.65
	rain_splash_particles.scale_amount_max = 1.15
	rain_splash_particles.color = Color(0.86, 0.94, 1.0, 0.56)
	rain_splash_particles.emitting = false
	fx_layer.add_child(rain_splash_particles)

	# 4. Soft ambient mist wisps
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

	# 5. Fireflies (night woods) / bioluminescent spores (Hot Springs & Pleamar B1)
	spore_particles = CPUParticles2D.new()
	spore_particles.name = "SporeFireflyParticles"
	spore_particles.texture = _get_soft_puff_tex()
	spore_particles.amount = 26
	spore_particles.lifetime = 3.8
	spore_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spore_particles.emission_rect_extents = Vector2(860, 160)
	spore_particles.position = Vector2(800, 560)
	spore_particles.direction = Vector2(0.0, -1.0)
	spore_particles.spread = 48.0
	spore_particles.initial_velocity_min = 5.0
	spore_particles.initial_velocity_max = 15.0
	spore_particles.scale_amount_min = 0.12
	spore_particles.scale_amount_max = 0.24
	spore_particles.color = Color(0.62, 0.98, 0.86, 0.48)
	spore_particles.emitting = false
	fx_layer.add_child(spore_particles)

	# 6. Forest drifting leaves & pine needles (ONLY active in windy woodland segments)
	leaf_particles = CPUParticles2D.new()
	leaf_particles.name = "LeafParticles"
	leaf_particles.texture = _get_leaf_tex()
	leaf_particles.amount = 22
	leaf_particles.lifetime = 4.2
	leaf_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	leaf_particles.emission_rect_extents = Vector2(900, 220)
	leaf_particles.position = Vector2(920, 320)
	leaf_particles.direction = Vector2(-1.0, 0.35)
	leaf_particles.spread = 22.0
	leaf_particles.gravity = Vector2(-12.0, 18.0)
	leaf_particles.initial_velocity_min = 42.0
	leaf_particles.initial_velocity_max = 96.0
	leaf_particles.angular_velocity_min = -110.0
	leaf_particles.angular_velocity_max = 110.0
	leaf_particles.scale_amount_min = 0.72
	leaf_particles.scale_amount_max = 1.25
	leaf_particles.color = Color(0.92, 0.95, 0.84, 0.85)
	leaf_particles.emitting = false
	fx_layer.add_child(leaf_particles)

	# 7. Sunlit floating pollen / dust motes (ONLY active in clear daytime meadows/woods)
	pollen_particles = CPUParticles2D.new()
	pollen_particles.name = "PollenParticles"
	pollen_particles.texture = _get_soft_puff_tex()
	pollen_particles.amount = 24
	pollen_particles.lifetime = 5.0
	pollen_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	pollen_particles.emission_rect_extents = Vector2(820, 200)
	pollen_particles.position = Vector2(800, 480)
	pollen_particles.direction = Vector2(0.4, -0.3)
	pollen_particles.spread = 70.0
	pollen_particles.initial_velocity_min = 4.0
	pollen_particles.initial_velocity_max = 14.0
	pollen_particles.scale_amount_min = 0.06
	pollen_particles.scale_amount_max = 0.13
	pollen_particles.color = Color(1.0, 0.96, 0.78, 0.40)
	pollen_particles.emitting = false
	fx_layer.add_child(pollen_particles)

	# 8. Coastal cliff sea-spray / spindrift (ONLY active on windy cliffs, coves & boats)
	spray_particles = CPUParticles2D.new()
	spray_particles.name = "SeaSprayParticles"
	spray_particles.texture = _get_soft_puff_tex()
	spray_particles.amount = 28
	spray_particles.lifetime = 2.4
	spray_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spray_particles.emission_rect_extents = Vector2(900, 120)
	spray_particles.position = Vector2(860, 690)
	spray_particles.direction = Vector2(-0.85, -0.45)
	spray_particles.spread = 24.0
	spray_particles.initial_velocity_min = 48.0
	spray_particles.initial_velocity_max = 115.0
	spray_particles.scale_amount_min = 0.14
	spray_particles.scale_amount_max = 0.34
	spray_particles.color = Color(0.88, 0.96, 1.0, 0.32)
	spray_particles.emitting = false
	fx_layer.add_child(spray_particles)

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
				Vector2(10.0, Pleamar.tread_y(-320.0)),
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
	if active_route_id == "P1" and world_x >= world_length_px - 440.0:
		return Pleamar.tread_y(world_x - (world_length_px - 120.0))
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
	if active_route_id in ["P1","P2"]:
		var near := smoothstep(world_length_px - 920.0, world_length_px - 320.0, world_x)
		var landing := Pleamar.LANDING_Y if active_route_id == "P1" else sample_ground_y(world_length_px - 120.0)
		return lerpf(gy - 165.0, landing - 263.0, near)
	# Keep trail comfortably at ~67-69% viewport height so sky/ocean panorama & cliff depth both shine!
	return clampf(gy - 165.0, 360.0, 625.0)

func sample_shade_factor(world_x: float) -> float:
	if boat_mode or _shade_zones.is_empty():
		return 0.0
	var shade := 0.0
	for zone in _shade_zones:
		var dx := absf(world_x - float(zone["x"]))
		var hw := maxf(1.0, float(zone["half_w"]))
		if dx < hw:
			var t := 1.0 - (dx / hw)
			shade = maxf(shade, smoothstep(0.0, 1.0, t) * float(zone["strength"]))
	return clampf(shade, 0.0, 0.85)

func sample_local_warm_light(world_x: float, darkness: float = -1.0, fog_density: float = -1.0) -> float:
	if _warm_light_spots.is_empty():
		return 0.0
	var d_val := _last_darkness if darkness < 0.0 else darkness
	var f_val := _last_fog_density if fog_density < 0.0 else fog_density
	var lantern_active := clampf(d_val * 1.35 + f_val * 0.55, 0.0, 1.0)
	var warm := 0.0
	for spot in _warm_light_spots:
		var active_mult := 1.0 if bool(spot["always_on"]) else lantern_active
		if active_mult <= 0.02:
			continue
		var dx := absf(world_x - float(spot["x"]))
		var rad := maxf(1.0, float(spot["radius"]))
		if dx < rad:
			var falloff := pow(1.0 - (dx / rad), 1.65)
			warm = maxf(warm, falloff * float(spot["strength"]) * active_mult)
	return clampf(warm, 0.0, 1.0)

func clear_route_props() -> void:
	pleamar = null
	if inland:
		remove_child(inland)
		inland.queue_free()
		inland = null
	if ocean_rect:
		ocean_rect.show()
	if far_islands_container:
		far_islands_container.show()
	for container in [mid_landscape_container, cliffs_trees_container, trail_backdrop_container, walk_path_container, props_container, foreground_container, wildlife_container]:
		if container == null:
			continue
		for ch in container.get_children():
			container.remove_child(ch)
			ch.queue_free()
	_wildlife_items.clear()
	_lantern_halos.clear()
	_point_lights.clear()
	_warm_light_spots.clear()
	_shade_zones.clear()
	_trail_shadows.clear()
	_terrain_mats.clear()
	_tidal_walkway_mats.clear()
	_emissive_overlays.clear()
	_maritime_landmarks.clear()
	_maritime_depth_ratio = 0.0
	_maritime_heading_deg = 0.0
	_coastal_strip = null
	_west_island_atmo_mat = null
	_retiro_depth_rig.clear()
	_retiro_depth_mat = null
	_retiro_emissive_depth_mat = null
	_retiro_atmo_mats.clear()
	_retiro_mist_mats.clear()
	_retiro_refl_entries.clear()
	_anchored_refl_mats.clear()
	_r1_rock_prop_mat = null
	_camp_cove_mat = null
	_pecio_hd2d_mats.clear()
	_thermal_pool = null
	_breaking_wave_mats.clear()
	_pecio_mist_mat = null
	_r1_floating_debris.clear()
	_retiro_emissive_refl_mat = null
	_retiro_emissive_refl = null
	_retiro_d6_mat = null
	_retiro_d6_foam_mat = null
	_retiro_bokeh_mat = null
	_retiro_godray_mats.clear()
	_retiro_distant_gulls.clear()
	if living_world != null:
		living_world.clear_all()

func build_scenery_for_route(route: TravelRoute, px_per_km: float, persistence: TravelPersistence) -> void:
	clear_route_props()
	if far_islands_container != null:
		for ch in far_islands_container.get_children():
			if ch is Sprite2D:
				var fsp := ch as Sprite2D
				fsp.visible = true
				if fsp.has_meta("orig_pos"):
					fsp.position = fsp.get_meta("orig_pos") as Vector2
				if fsp.has_meta("orig_scale"):
					fsp.scale = fsp.get_meta("orig_scale") as Vector2
				if fsp.has_meta("orig_modulate"):
					fsp.modulate = fsp.get_meta("orig_modulate") as Color
				if fsp.has_meta("orig_name"):
					fsp.name = String(fsp.get_meta("orig_name"))
			elif ch is CanvasItem:
				(ch as CanvasItem).visible = true
	if route == null:
		return
	boat_mode = (route.transport_mode == TravelTypes.TransportMode.BOAT)
	active_route = route
	active_px_per_km = px_per_km
	world_length_px = maxf(2400.0, route.total_km * px_per_km)
	_setup_terrain_profile(route)
	for mat in [foliage_mat, shrub_foliage_mat]:
		mat.set_shader_parameter("forest_light", route.id == "P1")
	if route.id == "P1":
		# La silueta volcánica corresponde a la vista desde el mar.
		far_islands_container.hide()
		inland = Inland.new()
		inland.z_index = -53
		add_child(inland)
		inland.build(px_per_km)

	if not boat_mode:
		_build_spline_terrain(route, px_per_km)
	else:
		_build_continuous_boat_harbor_and_sea(route, px_per_km)

	var acc_km := 0.0
	for seg in route.segments:
		var sx0 := route.km_to_world_x(acc_km, px_per_km)
		var sx1 := route.km_to_world_x(acc_km + seg.km, px_per_km)
		var start_x := minf(sx0, sx1)
		var end_x := maxf(sx0, sx1)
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
			{"kind": "basalt", "x0": 4.18 * px_per_km, "x1": world_length_px - 293.0, "fade_l": 260.0, "fade_r": 140.0, "z": -4},
		]
	elif route.id == "P2":
		strips = [
			{"kind": "forest", "x0": -1350.0, "x1": 1.20 * px_per_km, "fade_l": 0.0,   "fade_r": 240.0, "z": -5},
			{"kind": "cove",   "x0": 0.94 * px_per_km, "x1": 8.60 * px_per_km, "fade_l": 240.0, "fade_r": 240.0, "z": -4},
			{"kind": "basalt", "x0": 8.35 * px_per_km, "x1": world_length_px - 124.0, "fade_l": 240.0, "fade_r": 237.0, "z": -3},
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
	if terrain_shader != null:
		var tmat := ShaderMaterial.new()
		tmat.shader = terrain_shader
		tmat.set_shader_parameter("env_tint", Color.WHITE)
		tmat.set_shader_parameter("trail_uv_y", clampf(trail_y / maxf(1.0, tex_h), 0.16, 0.54))
		mi.material = tmat
		_terrain_mats.append(tmat)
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
static func _classify_motion_asset(tex_name: String) -> String:
	var low := tex_name.to_lower()
	if low.contains("pine"):
		return "flexible_tree"
	if low.contains("fern") or low.contains("seagrass") or low.contains("heather") or low.contains("wildflower"):
		return "flexible_shrub"
	if low.contains("cloud") or low.contains("wildlife") or low.contains("walkway"):
		return "dynamic"
	return "rigid"

func _spawn_v3_grounded(parent: Node2D, tex_name: String, world_x: float, anchor_y: float, sink_frac: float = 0.06, sc: Vector2 = Vector2.ONE, z_idx: int = 0, mat: Material = null, flip_h: bool = false, tint: Color = Color.WHITE) -> Sprite2D:
	var tex := _load_art_v3(tex_name)
	if tex == null:
		return null
	var motion_cls := _classify_motion_asset(tex_name)
	var sp := Sprite2D.new()
	sp.texture = tex
	if tex_name == "v3_pine_cluster.png":
		sp.region_enabled = true
		sp.region_rect = Rect2(40, 0, tex.get_width()-40, tex.get_height())
	if tex_name == "v3_fallen_log.png":
		sp.region_enabled = true
		sp.region_rect = Rect2(0,40,tex.get_width(),tex.get_height()-40)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.centered = true
	sp.flip_h = flip_h
	var parallax_parent := parent.get_parent() as Parallax2D
	var sx := parallax_parent.scroll_scale.x if parallax_parent != null else 1.0
	sp.offset = Vector2(0.0, -float(tex.get_height()) * (0.5 - sink_frac))
	if sp.region_enabled:
		sp.offset.y += sp.region_rect.position.y * 0.5
	sp.position = Vector2(world_x * sx + (VIEWPORT_W * 0.5) * (1.0 - sx), anchor_y)
	sp.scale = sc
	sp.z_index = z_idx
	sp.modulate = tint
	sp.set_meta("env_motion_class", motion_cls)
	if tex_name == "v3_pine_sweeping.png" and mat == foliage_mat:
		sp.set_instance_shader_parameter("cut_tip", true)
	sp.set_meta("env_tex_name", tex_name)
	# Hard invariant: rigid assets (rocks, cliffs, buildings, walls, logs, stairs) NEVER receive a wind shader!
	if mat != null and (motion_cls != "rigid" or (mat != foliage_mat and mat != shrub_foliage_mat)):
		sp.material = mat
		if mat == foliage_mat or mat == shrub_foliage_mat:
			sp.set_instance_shader_parameter("phase_offset", fposmod(world_x * 0.0173 + anchor_y * 0.007, TAU))
	parent.add_child(sp)
	return sp

func _spawn_v4_grounded(parent: Node2D, tex_name: String, world_x: float, anchor_y: float, sink_frac: float = 0.08, sc: Vector2 = Vector2.ONE, z_idx: int = 0, mat: Material = null, flip_h: bool = false, tint: Color = Color.WHITE, emissive_name: String = "", emissive_kind: String = "warm_building") -> Sprite2D:
	var tex := _load_art_v4(tex_name)
	if tex == null:
		return null
	var motion_cls := _classify_motion_asset(tex_name)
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
	sp.set_meta("env_motion_class", motion_cls)
	sp.set_meta("env_tex_name", tex_name)
	if mat != null and (motion_cls != "rigid" or (mat != foliage_mat and mat != shrub_foliage_mat)):
		sp.material = mat
	parent.add_child(sp)

	if not emissive_name.is_empty():
		var etex := _load_art_v4(emissive_name)
		if etex != null:
			var esp := Sprite2D.new()
			esp.name = "EmissiveOverlay"
			esp.texture = etex
			esp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			esp.centered = true
			esp.flip_h = flip_h
			esp.offset = sp.offset
			esp.z_index = 1
			var add_mat := CanvasItemMaterial.new()
			add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			esp.material = add_mat
			esp.modulate = Color(1.0, 1.0, 1.0, 0.0)
			sp.add_child(esp)
			_emissive_overlays.append({
				"node": esp,
				"kind": emissive_kind,
				"phase": fposmod(world_x * 0.013, TAU),
			})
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

func _attach_point_light(parent: Node2D, local_pos: Vector2, col: Color, tex_scale: float, kind: String, base_energy: float, world_x: float = -99999.0, warm_radius: float = 0.0, always_on: bool = false) -> PointLight2D:
	var pl := PointLight2D.new()
	pl.name = "TravelLight_%s" % kind
	pl.texture = _get_point_light_tex()
	pl.texture_scale = tex_scale
	pl.color = col
	pl.energy = 0.0
	pl.position = local_pos
	pl.blend_mode = Light2D.BLEND_MODE_ADD
	parent.add_child(pl)
	_point_lights.append({
		"light": pl,
		"kind": kind,
		"base_energy": base_energy,
		"phase": fposmod(world_x * 0.017, TAU),
	})
	if warm_radius > 0.0 and world_x > -90000.0:
		_warm_light_spots.append({
			"x": world_x,
			"radius": warm_radius,
			"always_on": always_on,
			"strength": clampf(base_energy, 0.45, 1.0),
		})
	return pl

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
		_attach_point_light(sp, Vector2(-34.0, -148.0), Color("#ffad48"), 4.2, "lantern", 1.15, world_x, 240.0, false)
	return sp

func _spawn_camp_cluster(parent: Node2D, world_x: float, ground_y: float, sc: float = 0.68, z_idx: int = -2) -> Sprite2D:
	var sp := _spawn_v3_grounded(parent, "v3_camp_pleamar.png", world_x, ground_y, 0.12, Vector2(sc, sc), z_idx)
	if sp:
		# Always-warm flickering campfire glow + real PointLight2D on stone hearth right of canvas tent!
		var glow := Sprite2D.new()
		glow.texture = _get_warm_halo_tex()
		glow.position = Vector2(106.0, -44.0)
		glow.scale = Vector2(2.1, 1.8)
		glow.modulate = Color(1.0, 0.78, 0.42, 0.45)
		sp.add_child(glow)
		_lantern_halos.append(glow)
		_attach_point_light(sp, Vector2(106.0, -44.0), Color("#ff8834"), 4.6, "campfire", 1.25, world_x + 70.0, 310.0, true)
	return sp

# ==============================================================================
# BOAT ROUTES SEA BASE (RETIRO MARITIME 3D->2D SANCTUARY + 3D PIER)
# ==============================================================================
func _build_continuous_boat_harbor_and_sea(route: TravelRoute, px_per_km: float) -> void:
	# EXP01-R3 Continuous Coastal Strip Architecture (100% OPAQUE, shared world coordinates, ZERO isolated cutouts!):
	# - Retiro del Dragon (km 0.22) and Campamento Playa (km 2.04 -> >2600px away!) sit seamlessly inside ONE
	#   continuous volcanic Stormwreck Isle coastline (`TravelCoastalStrip`) with intermediate basalt cliffs,
	#   coastal pine forests, rocky slopes, small natural coves, basalt sea-arch & natural cape taper into open sea!
	# - Behind the cape & northern volcanic islet chain lies genuine OPEN SEA (matching the official Stormwreck map!).
	var is_r1 := (route != null and route.id == "R1")
	var is_r1_left := is_r1 and route.outbound_screen_dir < 0
	var retiro_x := route.km_to_world_x(0.22, px_per_km) if is_r1 else 340.0
	var playa_x := route.km_to_world_x(2.04, px_per_km) if is_r1 else (2.04 * px_per_km)
	var retiro_y := 608.0
	var retiro_sc := Vector2(0.82, 0.82)

	if is_r1:
		# 1. Single continuous 100% OPAQUE coastal terrain strip uniting Retiro -> intermediate coast ->
		#    Campamento Playa natural coastal depression -> northern cape sloping smoothly into open sea!
		_coastal_strip = CoastalStripScript.new()
		_coastal_strip.name = "StormwreckContinuousCoastalStrip"
		trail_backdrop_container.add_child(_coastal_strip)
		_coastal_strip.build_continuous_coast(px_per_km, retiro_x, playa_x, retiro_y, self, foliage_mat)

		# 2. Distant Stormwreck main-island mountain massif on the INLAND flank behind Retiro (100% OPAQUE!)
		_west_island_atmo_mat = null
		var west_mist_sh := _load_shader("travel_retiro_mist_layer.gdshader")
		if west_mist_sh != null:
			_west_island_atmo_mat = ShaderMaterial.new()
			_west_island_atmo_mat.shader = west_mist_sh
			_west_island_atmo_mat.set_shader_parameter("use_depth_tex", false)
			_west_island_atmo_mat.set_shader_parameter("blur_px", 1.25)
			_west_island_atmo_mat.set_shader_parameter("haze_strength", 0.08)
			_west_island_atmo_mat.set_shader_parameter("valley_mist_strength", 0.12)
			_west_island_atmo_mat.set_shader_parameter("valley_mist_start_v", 0.52)
			_west_island_atmo_mat.set_shader_parameter("rim_strength", 0.22)
		var inland_dir := 1.0 if is_r1_left else -1.0
		var main_island_w := _spawn_v4_grounded(
			mid_landscape_container,
			"v4_retiro_hinterland.png",
			retiro_x + inland_dir * 937.0,
			562.0,
			0.02,
			Vector2(0.94, 0.88),
			-16,
			_west_island_atmo_mat,
			not is_r1_left,
			Color(0.92, 0.96, 1.0, 1.0)
		)
		if main_island_w:
			main_island_w.name = "StormwreckMainIslandWest"
	else:
		var hinter_main := _spawn_v4_grounded(
			mid_landscape_container,
			"v4_retiro_hinterland.png",
			220.0,
			484.0,
			0.02,
			Vector2(1.18, 0.90),
			-14,
			null,
			false,
			Color(0.84, 0.90, 0.95, 1.0)
		)
		if hinter_main:
			hinter_main.name = "StormwreckIslandHinterlandMain"

	# CORRECCIÓN 03 (Pass 3 — HD-2D Living Diorama): True Multi-Speed 12-Layer Parallax + Steep 3D POM on D1..D4,
	# per-row perspective parallax on D6 reef, defocused shallow-DOF D7 foreground framing rocks, inter-plane
	# volumetric god rays, tiny distant gulls behind Temple A5, drifting bay mist, bokeh motes, depth-synced
	# rippled reflections, turquoise cove shallows, and animated waterfall plunge spray! (100% 2D, 0 Node3D.)
	_retiro_depth_rig.clear()
	_retiro_depth_mat = null
	_retiro_emissive_depth_mat = null
	_retiro_atmo_mats.clear()
	_retiro_mist_mats.clear()
	_retiro_refl_entries.clear()
	_anchored_refl_mats.clear()
	_r1_rock_prop_mat = null
	_camp_cove_mat = null
	_pecio_hd2d_mats.clear()
	_breaking_wave_mats.clear()
	_pecio_mist_mat = null
	_r1_floating_debris.clear()
	_retiro_emissive_refl_mat = null
	_retiro_emissive_refl = null
	_retiro_d6_mat = null
	_retiro_d6_foam_mat = null
	_retiro_bokeh_mat = null
	_retiro_godray_mats.clear()
	_retiro_distant_gulls.clear()
	_retiro_rig_anchor_x = retiro_x
	_retiro_rig_anchor_y = retiro_y
	_retiro_rig_scale = retiro_sc.x
	_retiro_rig_tint = Color.WHITE
	_last_cam_x = retiro_x
	_last_cam_y = 450.0

	var mist_layer_sh := _load_shader("travel_retiro_mist_layer.gdshader")
	var mist_veil_sh := _load_shader("travel_retiro_mist_veil.gdshader")
	var godrays_sh := _load_shader("travel_retiro_godrays.gdshader")
	var ret_refl_sh := _load_shader("travel_retiro_water_reflection.gdshader")
	var em_refl_sh := _load_shader("travel_retiro_emissive_reflection.gdshader")
	var d6_par_sh := _load_shader("travel_retiro_d6_parallax.gdshader")
	var bokeh_sh := _load_shader("travel_retiro_diorama_bokeh.gdshader")
	if bokeh_sh != null:
		_retiro_bokeh_mat = ShaderMaterial.new()
		_retiro_bokeh_mat.shader = bokeh_sh
		_retiro_bokeh_mat.set_shader_parameter("blur_px", 2.2)
		_retiro_bokeh_mat.set_shader_parameter("darken_mult", 0.56)

	var d1_depth_tex := _load_art_v4("v4_retiro_d1_depth.png")
	var d2_depth_tex := _load_art_v4("v4_retiro_d2_depth.png")
	var d3_depth_tex := _load_art_v4("v4_retiro_d3_depth.png")
	var d4_depth_tex := _load_art_v4("v4_retiro_d4_depth.png")

	var make_atmo_mat := func(haze: float, valley: float, start_v: float, rim: float, blur_px: float, dtex: Texture2D, par_mult: float, pivot: float, depth_haze: float, cloud_sh: float, cloud_spd: float) -> ShaderMaterial:
		if mist_layer_sh == null:
			return null
		var m := ShaderMaterial.new()
		m.shader = mist_layer_sh
		m.set_shader_parameter("haze_strength", haze)
		m.set_shader_parameter("valley_mist_strength", valley)
		m.set_shader_parameter("valley_mist_start_v", start_v)
		m.set_shader_parameter("rim_strength", rim)
		m.set_shader_parameter("blur_px", blur_px)
		m.set_shader_parameter("depth_haze_boost", depth_haze)
		m.set_shader_parameter("cloud_shadow_strength", cloud_sh)
		m.set_shader_parameter("cloud_speed_mult", cloud_spd)
		if dtex != null:
			m.set_shader_parameter("use_depth_tex", true)
			m.set_shader_parameter("depth_tex", dtex)
			m.set_shader_parameter("depth_pivot", pivot)
			m.set_shader_parameter("relief_strength", 1.0)
		_retiro_atmo_mats.append({
			"mat": m,
			"base_haze": haze,
			"base_valley": valley,
			"base_rim": rim,
			"base_cloud": cloud_sh,
			"par_mult": par_mult if dtex != null else 0.0,
		})
		return m

	var spawn_mist_rect := func(parent: Node2D, node_name: String, mode_id: int, kind_id: String, base_size: Vector2, x_off: float, y_off: float, z_idx: int, scroll_eff: float, tint: Color, base_opacity: float, spd: float, seed_off: float) -> void:
		if mist_veil_sh == null:
			return
		var vm := ShaderMaterial.new()
		vm.shader = mist_veil_sh
		vm.set_shader_parameter("mode", mode_id)
		vm.set_shader_parameter("tint_color", tint)
		vm.set_shader_parameter("opacity", base_opacity)
		vm.set_shader_parameter("speed", spd)
		vm.set_shader_parameter("seed_offset", seed_off)
		var cr := ColorRect.new()
		cr.name = node_name
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.color = Color.WHITE
		cr.material = vm
		cr.z_index = z_idx
		cr.size = base_size * retiro_sc.x
		cr.position = Vector2(retiro_x + x_off * retiro_sc.x - cr.size.x * 0.5, retiro_y + 12.0 + y_off * retiro_sc.x - cr.size.y * 0.5)
		parent.add_child(cr)
		_retiro_mist_mats.append({"mat": vm, "kind": kind_id, "base_opacity": base_opacity})
		_retiro_depth_rig.append({"node": cr, "scroll_eff": scroll_eff, "is_rect": true, "base_size": base_size, "x_offset": x_off, "y_offset": y_off})

	var spawn_godray_rect := func(parent: Node2D, node_name: String, mode_id: int, kind_id: String, base_size: Vector2, x_off: float, y_off: float, z_idx: int, scroll_eff: float, tint: Color, base_opacity: float, spd: float, seed_off: float) -> void:
		if godrays_sh == null:
			return
		var gm := ShaderMaterial.new()
		gm.shader = godrays_sh
		gm.set_shader_parameter("mode", mode_id)
		gm.set_shader_parameter("tint_color", tint)
		gm.set_shader_parameter("opacity", base_opacity)
		gm.set_shader_parameter("speed", spd)
		gm.set_shader_parameter("seed_offset", seed_off)
		var cr := ColorRect.new()
		cr.name = node_name
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.color = Color.WHITE
		cr.material = gm
		cr.z_index = z_idx
		cr.size = base_size * retiro_sc.x
		cr.position = Vector2(retiro_x + x_off * retiro_sc.x - cr.size.x * 0.5, retiro_y + 12.0 + y_off * retiro_sc.x - cr.size.y * 0.5)
		parent.add_child(cr)
		_retiro_godray_mats.append({"mat": gm, "node": cr, "kind": kind_id, "base_opacity": base_opacity})
		_retiro_depth_rig.append({"node": cr, "scroll_eff": scroll_eff, "is_rect": true, "base_size": base_size, "x_offset": x_off, "y_offset": y_off})

	var spawn_retiro_refl := func(parent: Node2D, node_name: String, tex_name: String, z_idx: int, scroll_eff: float, wl_px: float, refl_sy: float, base_alpha: float, wave_freq: float, dtex: Texture2D, par_mult: float, pivot: float) -> Sprite2D:
		if ret_refl_sh == null:
			return null
		var rtex := _load_art_v4(tex_name)
		if rtex == null:
			return null
		var rmat := ShaderMaterial.new()
		rmat.shader = ret_refl_sh
		rmat.set_shader_parameter("waterline_uv", wl_px / maxf(1.0, float(rtex.get_height())))
		rmat.set_shader_parameter("wave_freq", wave_freq)
		rmat.set_shader_parameter("reflection_strength", base_alpha)
		if dtex != null:
			rmat.set_shader_parameter("use_depth_parallax", true)
			rmat.set_shader_parameter("depth_tex", dtex)
			rmat.set_shader_parameter("depth_pivot", pivot)
			rmat.set_shader_parameter("relief_strength", 1.0)
		var rsp := Sprite2D.new()
		rsp.name = node_name
		rsp.texture = rtex
		rsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rsp.centered = true
		# Positive scale.y + top-edge offset: shader flips vertically internally around waterline_uv!
		rsp.offset = Vector2(0.0, float(rtex.get_height()) * 0.5)
		rsp.position = Vector2(retiro_x, retiro_y + 12.0 - (float(rtex.get_height()) - wl_px) * retiro_sc.x)
		rsp.scale = Vector2(retiro_sc.x, retiro_sc.x * refl_sy)
		rsp.z_index = z_idx
		rsp.material = rmat
		rsp.set_meta("env_motion_class", "dynamic")
		rsp.set_meta("env_tex_name", tex_name)
		parent.add_child(rsp)
		_retiro_refl_entries.append({"mat": rmat, "base_alpha": base_alpha, "par_mult": par_mult if dtex != null else 0.0})
		_retiro_depth_rig.append({"node": rsp, "scroll_eff": scroll_eff, "is_refl": true, "refl_sy": refl_sy, "wl_px": wl_px, "tex_h": float(rtex.get_height())})
		return rsp

	# D1 — Montañas interiores (scroll_eff = 0.46, smooth remapped 3D Z-depth warp, gentle tilt-shift DOF 1.15px, 100% opaque!)
	var d1_mat: ShaderMaterial = make_atmo_mat.call(0.11, 0.14, 0.54, 0.24, 1.15, d1_depth_tex, 0.42, 0.50, 0.18, 0.12, 0.55)
	if d1_mat != null:
		d1_mat.set_shader_parameter("depth_remap_min", 0.68)
		d1_mat.set_shader_parameter("depth_remap_max", 0.98)
	var d1_mountains := _spawn_v4_grounded(
		trail_backdrop_container,
		"v4_retiro_d1_mountains.png",
		retiro_x,
		retiro_y,
		0.0,
		retiro_sc,
		-26,
		d1_mat,
		false,
		Color(0.94, 0.97, 1.0, 1.0)
	)
	if d1_mountains != null:
		d1_mountains.name = "RetiroInteriorMountains"
		_retiro_depth_rig.append({"node": d1_mountains, "scroll_eff": 0.46, "y_offset": 0.0, "is_foam": false, "tint_bias": Color(0.94, 0.97, 1.0, 1.0)})

	# Volumetric valley mist & slanted additive sun/moon shafts sandwiched between D1 mountains -> D2 back forest!
	spawn_mist_rect.call(trail_backdrop_container, "RetiroMistVeil12", 0, "veil_12", Vector2(2150.0, 126.0), 0.0, -128.0, -24, 0.56, Color("#a8c8d6"), 0.20, 0.30, 1.3)
	spawn_godray_rect.call(trail_backdrop_container, "RetiroGodRays12", 0, "rays_12", Vector2(1850.0, 340.0), -20.0, -245.0, -23, 0.59, Color("#fff0cc"), 0.36, 0.32, 0.8)

	# D2 — Bosque posterior y cresta norte (scroll_eff = 0.68, smooth 3D Z-depth warp, gentle DOF 0.35px, full hidden backing!)
	var d2_mat: ShaderMaterial = make_atmo_mat.call(0.06, 0.12, 0.56, 0.22, 0.35, d2_depth_tex, 0.32, 0.50, 0.14, 0.14, 0.72)
	var d2_forest := _spawn_v4_grounded(
		trail_backdrop_container,
		"v4_retiro_d2_back_forest.png",
		retiro_x,
		retiro_y,
		0.0,
		retiro_sc,
		-21,
		d2_mat,
		false,
		Color(0.96, 0.98, 1.0, 1.0)
	)
	if d2_forest != null:
		d2_forest.name = "RetiroBackForest"
		_retiro_depth_rig.append({"node": d2_forest, "scroll_eff": 0.68, "y_offset": 0.0, "is_foam": false, "tint_bias": Color(0.96, 0.98, 1.0, 1.0)})

	# Drifting mist veil + tiny animated distant seabirds + volumetric god rays BETWEEN D2/D3 and D4 (occluded by Temple A5!)
	spawn_mist_rect.call(trail_backdrop_container, "RetiroMistVeil23", 0, "veil_23", Vector2(1660.0, 98.0), 0.0, -90.0, -19, 0.77, Color("#b6d4de"), 0.12, 0.38, 7.1)
	var gull_sheet := _load_art("wildlife_gull_sheet.png")
	var gull_tex := gull_sheet if gull_sheet != null else _load_art("wildlife_gull.png")
	var gull_is_sheet := (gull_sheet != null)
	if gull_tex != null:
		var gull_specs := [
			{"x": -185.0, "y": -258.0, "sc": 0.34, "ph": 0.4, "amp": 36.0},
			{"x": -105.0, "y": -238.0, "sc": 0.28, "ph": 2.1, "amp": 30.0},
			{"x":  255.0, "y": -248.0, "sc": 0.32, "ph": 4.3, "amp": 40.0},
		]
		for gi in range(gull_specs.size()):
			var gs: Dictionary = gull_specs[gi]
			var gsp := Sprite2D.new()
			gsp.name = "RetiroDistantGull_%d" % gi
			gsp.texture = gull_tex
			if gull_is_sheet:
				gsp.hframes = 6
				gsp.vframes = 1
				gsp.frame = gi % 6
			gsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var bsc: float = float(gs["sc"]) * (1.18 if gull_is_sheet else 1.0)
			gsp.scale = Vector2(bsc, bsc)
			gsp.z_index = -17
			gsp.modulate = Color(0.90, 0.94, 0.98, 0.86)
			gsp.set_meta("env_motion_class", "dynamic")
			gsp.set_meta("env_tex_name", "wildlife_gull_sheet.png" if gull_is_sheet else "wildlife_gull.png")
			trail_backdrop_container.add_child(gsp)
			_retiro_distant_gulls.append({
				"node": gsp,
				"x_off": float(gs["x"]),
				"y_off": float(gs["y"]),
				"base_sc": bsc,
				"phase": float(gs["ph"]),
				"amp": float(gs["amp"]),
				"scroll_eff": 0.80,
				"is_sheet": gull_is_sheet,
			})
	spawn_godray_rect.call(trail_backdrop_container, "RetiroGodRays23", 0, "rays_23", Vector2(1480.0, 310.0), 40.0, -220.0, -16, 0.84, Color("#fff2d4"), 0.28, 0.28, 4.9)

	# D3 — Laderas y relieve intermedio (scroll_eff = 0.88, razor-sharp + smooth remapped 3D Z-depth warp + synced reflection!)
	var d3_refl: Sprite2D = spawn_retiro_refl.call(trail_backdrop_container, "RetiroMidSlopesReflection", "v4_retiro_d3_mid_slopes.png", -15, 0.88, 307.0, 0.34, 0.72, 36.0, d3_depth_tex, 0.42, 0.55)
	var d3_foam := _spawn_v4_grounded(
		trail_backdrop_container,
		"v4_retiro_d3_shore_foam.png",
		retiro_x,
		retiro_y + 2.0,
		0.0,
		retiro_sc,
		-14,
		shore_foam_mat,
		false,
		Color.WHITE
	)
	if d3_foam != null:
		d3_foam.name = "RetiroMidSlopesShoreFoam"
		d3_foam.set_meta("env_motion_class", "dynamic")
		_retiro_depth_rig.append({"node": d3_foam, "scroll_eff": 0.88, "y_offset": 2.0, "is_foam": true, "tint_bias": Color.WHITE})

	var d3_mat: ShaderMaterial = make_atmo_mat.call(0.03, 0.08, 0.68, 0.16, 0.0, d3_depth_tex, 0.42, 0.55, 0.12, 0.15, 0.90)
	if d3_mat != null:
		d3_mat.set_shader_parameter("depth_remap_min", 0.52)
		d3_mat.set_shader_parameter("depth_remap_max", 0.98)
	var d3_slopes := _spawn_v4_grounded(
		trail_backdrop_container,
		"v4_retiro_d3_mid_slopes.png",
		retiro_x,
		retiro_y,
		0.0,
		retiro_sc,
		-13,
		d3_mat,
		false,
		Color(0.98, 0.99, 1.0, 1.0)
	)
	if d3_slopes != null:
		d3_slopes.name = "RetiroMidSlopes"
		_retiro_depth_rig.append({"node": d3_slopes, "scroll_eff": 0.88, "y_offset": 0.0, "is_foam": false, "tint_bias": Color(0.98, 0.99, 1.0, 1.0)})

	# Translucent turquoise-emerald cove shallows inside the expanded west breakwater bay
	spawn_mist_rect.call(trail_backdrop_container, "RetiroCoveShallows", 2, "shallows", Vector2(680.0, 96.0), -260.0, -22.0, -12, 0.95, Color("#20c4bc"), 0.52, 0.45, 3.7)

	# D4 — Templo A5, terrazas A1-A4, cabrestante A2, escaleras, acantilados, río/cascada, laguna y playa ampliada
	#      (scroll_eff = 0.95 + 12-step Steep 3D POM + Contact AO + cloud shadows + rim + depth-synced reflections!)
	var d4_refl: Sprite2D = spawn_retiro_refl.call(trail_backdrop_container, "RetiroSanctuaryReflection", "v4_retiro_maritime.png", -11, 0.95, 318.0, 0.48, 1.00, 38.0, d4_depth_tex, 1.0, 0.62)
	if em_refl_sh != null:
		var er_tex := _load_art_v4("v4_retiro_maritime_emissive.png")
		if er_tex != null:
			_retiro_emissive_refl_mat = ShaderMaterial.new()
			_retiro_emissive_refl_mat.shader = em_refl_sh
			_retiro_emissive_refl_mat.set_shader_parameter("waterline_uv", 318.0 / maxf(1.0, float(er_tex.get_height())))
			_retiro_emissive_refl_mat.set_shader_parameter("strength", 0.0)
			if d4_depth_tex != null:
				_retiro_emissive_refl_mat.set_shader_parameter("use_depth_parallax", true)
				_retiro_emissive_refl_mat.set_shader_parameter("depth_tex", d4_depth_tex)
				_retiro_emissive_refl_mat.set_shader_parameter("depth_pivot", 0.62)
				_retiro_emissive_refl_mat.set_shader_parameter("relief_strength", 1.0)
			_retiro_emissive_refl = Sprite2D.new()
			_retiro_emissive_refl.name = "RetiroEmissiveReflection"
			_retiro_emissive_refl.texture = er_tex
			_retiro_emissive_refl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_retiro_emissive_refl.centered = true
			_retiro_emissive_refl.offset = Vector2(0.0, float(er_tex.get_height()) * 0.5)
			_retiro_emissive_refl.position = Vector2(retiro_x, retiro_y + 12.0 - (float(er_tex.get_height()) - 318.0) * retiro_sc.x)
			_retiro_emissive_refl.scale = Vector2(retiro_sc.x, retiro_sc.x * 0.48)
			_retiro_emissive_refl.z_index = -10
			_retiro_emissive_refl.material = _retiro_emissive_refl_mat
			_retiro_emissive_refl.visible = false
			_retiro_emissive_refl.set_meta("env_motion_class", "dynamic")
			_retiro_emissive_refl.set_meta("env_tex_name", "v4_retiro_maritime_emissive.png")
			trail_backdrop_container.add_child(_retiro_emissive_refl)
			_retiro_depth_rig.append({"node": _retiro_emissive_refl, "scroll_eff": 0.95, "is_refl": true, "refl_sy": 0.48, "wl_px": 318.0, "tex_h": float(er_tex.get_height())})

	var d4_depth_sh := _load_shader("travel_retiro_depth_25d.gdshader")
	if d4_depth_tex != null and d4_depth_sh != null:
		_retiro_depth_mat = ShaderMaterial.new()
		_retiro_depth_mat.shader = d4_depth_sh
		_retiro_depth_mat.set_shader_parameter("depth_tex", d4_depth_tex)
		_retiro_depth_mat.set_shader_parameter("cam_parallax_uv", 0.0)
		_retiro_depth_mat.set_shader_parameter("depth_pivot", 0.62)
		_retiro_depth_mat.set_shader_parameter("relief_strength", 1.0)
		_retiro_depth_mat.set_shader_parameter("haze_amount", 0.16)
		_retiro_depth_mat.set_shader_parameter("ao_strength", 0.48)
		_retiro_depth_mat.set_shader_parameter("cloud_shadow_strength", 0.15)
		_retiro_depth_mat.set_shader_parameter("waterfall_anim_strength", 0.56)

	var retiro_sea := _spawn_v4_grounded(
		trail_backdrop_container,
		"v4_retiro_maritime.png",
		retiro_x,
		retiro_y,
		0.0,
		retiro_sc,
		-8,
		_retiro_depth_mat,
		false,
		Color(0.99, 0.995, 1.0, 1.0),
		"v4_retiro_maritime_emissive.png",
		"warm_building"
	)
	var shore_foam: Sprite2D = null
	if retiro_sea:
		retiro_sea.name = "RetiroMaritimeSanctuary"
		# Pixel-lock nocturnal EmissiveOverlay to the exact same 12-step Steep POM parallax warp as D4!
		var em_node := retiro_sea.get_node_or_null("EmissiveOverlay") as Sprite2D
		var em_depth_sh := _load_shader("travel_retiro_emissive_depth_25d.gdshader")
		if em_node != null and d4_depth_tex != null and em_depth_sh != null:
			_retiro_emissive_depth_mat = ShaderMaterial.new()
			_retiro_emissive_depth_mat.shader = em_depth_sh
			_retiro_emissive_depth_mat.set_shader_parameter("depth_tex", d4_depth_tex)
			_retiro_emissive_depth_mat.set_shader_parameter("cam_parallax_uv", 0.0)
			_retiro_emissive_depth_mat.set_shader_parameter("depth_pivot", 0.62)
			_retiro_emissive_depth_mat.set_shader_parameter("relief_strength", 1.0)
			em_node.material = _retiro_emissive_depth_mat
		_attach_point_light(retiro_sea, Vector2(40.0, -140.0), Color("#ff9838"), 2.4, "campfire", 0.56, retiro_x, 380.0, false)
		# Nocturnal warm lantern & sanctuary halos on Temple of Bahamut (A5), courtyard/cells (A1) & winch house (A2)
		# plus subtle warm golden water shimmer reflections directly beneath Z1 pier, A5 temple & A1 cells!
		var ret_halo_specs := [
			{"pos": Vector2(-118.0, -252.0), "sc": Vector2(1.15, 0.98), "col": Color(2.4, 1.58, 0.62, 0.72), "z": 3}, # Temple A5 warm golden interior glow
			{"pos": Vector2( -88.0, -244.0), "sc": Vector2(0.76, 0.68), "col": Color(2.5, 1.66, 0.68, 0.68), "z": 3}, # Temple A5 porch braziers
			{"pos": Vector2(  64.0, -138.0), "sc": Vector2(1.05, 0.72), "col": Color(2.1, 1.40, 0.56, 0.56), "z": 3}, # A1 courtyard & hearth glow
			{"pos": Vector2( 228.0, -136.0), "sc": Vector2(0.95, 0.76), "col": Color(2.2, 1.44, 0.60, 0.58), "z": 3}, # A1 eastern cells lanterns
			{"pos": Vector2( 480.0, -162.0), "sc": Vector2(1.00, 0.84), "col": Color(2.4, 1.56, 0.64, 0.66), "z": 3}, # A2 winch house warm windows
			# Subtle warm golden water-surface reflections beneath A5 temple, A1 cells & A2 winch house at night
			{"pos": Vector2(-110.0,   14.0), "sc": Vector2(1.55, 0.62), "col": Color(1.9, 1.18, 0.44, 0.44), "z": -1},
			{"pos": Vector2( 165.0,   16.0), "sc": Vector2(2.05, 0.58), "col": Color(1.7, 1.06, 0.40, 0.38), "z": -1},
			{"pos": Vector2( 472.0,   12.0), "sc": Vector2(1.30, 0.52), "col": Color(1.8, 1.12, 0.42, 0.42), "z": -1},
		]
		for rhs in ret_halo_specs:
			var rh := Sprite2D.new()
			rh.texture = _get_warm_halo_tex()
			rh.position = rhs["pos"] as Vector2
			rh.scale = rhs["sc"] as Vector2
			rh.self_modulate = rhs["col"] as Color
			rh.modulate = Color(1.0, 1.0, 1.0, 0.0)
			rh.z_index = int(rhs["z"])
			retiro_sea.add_child(rh)
			_lantern_halos.append(rh)
		_retiro_depth_rig.append({"node": retiro_sea, "scroll_eff": 0.95, "y_offset": 0.0, "is_foam": false, "tint_bias": Color(0.99, 0.995, 1.0, 1.0)})
		shore_foam = _spawn_v4_grounded(
			trail_backdrop_container,
			"v4_retiro_maritime_shore_foam.png",
			retiro_x,
			retiro_y + 3.0,
			0.0,
			retiro_sc,
			-9,
			shore_foam_mat,
			false,
			Color.WHITE
		)
		if shore_foam:
			shore_foam.name = "RetiroMaritimeShoreFoam"
			shore_foam.set_meta("env_motion_class", "dynamic")
			_retiro_depth_rig.append({"node": shore_foam, "scroll_eff": 0.95, "y_offset": 3.0, "is_foam": true, "tint_bias": Color.WHITE})

	# Rising animated waterfall plunge-pool mist plume + whisper-soft low bay mist hugging the cliff base
	spawn_mist_rect.call(trail_backdrop_container, "RetiroWaterfallMist", 1, "waterfall", Vector2(104.0, 82.0), -224.0, -80.0, -6, 0.95, Color("#ddf2f8"), 0.64, 0.85, 2.4)
	spawn_mist_rect.call(trail_backdrop_container, "RetiroBayMistLow", 0, "bay_low", Vector2(1520.0, 60.0), -40.0, -48.0, -5, 0.98, Color("#c2dde6"), 0.20, 0.44, 11.6)

	# D5 — Muelle de madera Z1 y pasarela de la laguna (scroll_eff = 1.00, distinct parent props_container)
	var d5_refl: Sprite2D = spawn_retiro_refl.call(props_container, "RetiroPierReflection", "v4_retiro_pier_3d.png", 2, 1.00, 320.0, 0.36, 0.78, 40.0, null, 0.0, 0.5)
	var pier_foam := _spawn_v4_grounded(
		props_container,
		"v4_retiro_d5_pier_foam.png",
		retiro_x,
		retiro_y + 2.0,
		0.0,
		retiro_sc,
		3,
		shore_foam_mat,
		false,
		Color.WHITE
	)
	if pier_foam != null:
		pier_foam.name = "RetiroPierShoreFoam"
		pier_foam.set_meta("env_motion_class", "dynamic")
		_retiro_depth_rig.append({"node": pier_foam, "scroll_eff": 1.00, "y_offset": 2.0, "is_foam": true, "tint_bias": Color.WHITE})

	var pier := _spawn_v4_grounded(
		props_container,
		"v4_retiro_pier_3d.png",
		retiro_x,
		retiro_y,
		0.0,
		retiro_sc,
		4
	)
	if pier:
		pier.name = "RetiroPierOrigin"
		var pier_halo := Sprite2D.new()
		pier_halo.texture = _get_warm_halo_tex()
		# Measured exact 3D pier lantern post tip (x=636, y=310 -> -244, -48 relative to bottom-center 880, 358)
		pier_halo.position = Vector2(-244.0, -48.0)
		pier_halo.scale = Vector2(1.22, 1.22)
		pier_halo.self_modulate = Color(2.6, 1.78, 0.78, 1.0)
		pier_halo.modulate.a = 0.0
		pier.add_child(pier_halo)
		_lantern_halos.append(pier_halo)
		# Subtle warm golden water reflection directly below Z1 pier lantern at night!
		var pier_water_glow := Sprite2D.new()
		pier_water_glow.texture = _get_warm_halo_tex()
		pier_water_glow.position = Vector2(-244.0, 16.0)
		pier_water_glow.scale = Vector2(1.35, 0.72)
		pier_water_glow.self_modulate = Color(2.1, 1.38, 0.56, 1.0)
		pier_water_glow.modulate.a = 0.0
		pier_water_glow.z_index = -1
		pier.add_child(pier_water_glow)
		_lantern_halos.append(pier_water_glow)
		_attach_point_light(pier, Vector2(-244.0, -48.0), Color("#ff9c3a"), 1.35, "lantern", 0.42, retiro_x - 200.0, 280.0, false)
		_retiro_depth_rig.append({"node": pier, "scroll_eff": 1.00, "y_offset": 0.0, "is_foam": false, "tint_bias": Color.WHITE})

	# Delicate drifting sunlit sea-spray / golden diorama bokeh motes floating between D5 pier & D6 reef!
	spawn_godray_rect.call(props_container, "RetiroAirMotes", 1, "motes", Vector2(1560.0, 240.0), 0.0, -108.0, 6, 1.07, Color("#fff3d6"), 0.34, 0.65, 3.2)

	# D6 — Rocas costeras próximas y escollera ampliada (scroll_eff = 1.15 + per-row perspective spread 1.08..1.23, behind boat z=18!)
	if d6_par_sh != null:
		_retiro_d6_mat = ShaderMaterial.new()
		_retiro_d6_mat.shader = d6_par_sh
		_retiro_d6_mat.set_shader_parameter("is_foam", false)
		_retiro_d6_foam_mat = ShaderMaterial.new()
		_retiro_d6_foam_mat.shader = d6_par_sh
		_retiro_d6_foam_mat.set_shader_parameter("is_foam", true)
	var rocks_foam := _spawn_v4_grounded(
		props_container,
		"v4_retiro_d6_rocks_foam.png",
		retiro_x,
		retiro_y + 2.0,
		0.0,
		retiro_sc,
		8,
		_retiro_d6_foam_mat if _retiro_d6_foam_mat != null else shore_foam_mat,
		false,
		Color.WHITE
	)
	if rocks_foam != null:
		rocks_foam.name = "RetiroNearRocksFoam"
		rocks_foam.set_meta("env_motion_class", "dynamic")
		_retiro_depth_rig.append({"node": rocks_foam, "scroll_eff": 1.15, "y_offset": 2.0, "is_foam": true, "tint_bias": Color.WHITE})

	var near_rocks := _spawn_v4_grounded(
		props_container,
		"v4_retiro_d6_near_rocks.png",
		retiro_x,
		retiro_y,
		0.0,
		retiro_sc,
		9,
		_retiro_d6_mat
	)
	if near_rocks != null:
		near_rocks.name = "RetiroNearCoastalRocks"
		_retiro_depth_rig.append({"node": near_rocks, "scroll_eff": 1.15, "y_offset": 0.0, "is_foam": false, "tint_bias": Color.WHITE})

	# D7 — Softly defocused (bokeh DOF) foreground framing shoal rocks gliding swiftly at 1.44x along the extreme
	#      bottom corners of the bay (strictly low, below boat keel & HUD pill; never twin-stacked!)
	var fg_specs := [
		{"name": "RetiroFgDioramaRockWest", "x_off": -720.0, "y_abs": 968.0, "sc": Vector2(1.04, 0.48), "flip": true,  "scroll": 1.44},
		{"name": "RetiroFgDioramaRockEast", "x_off":  860.0, "y_abs": 976.0, "sc": Vector2(0.88, 0.44), "flip": false, "scroll": 1.44},
	]
	for fgs in fg_specs:
		var fsp := _spawn_v3_grounded(props_container, "v3_flora_boulders.png", retiro_x + float(fgs["x_off"]), float(fgs["y_abs"]), 0.08, fgs["sc"] as Vector2, 26, _retiro_bokeh_mat, bool(fgs["flip"]), Color(0.86, 0.92, 0.96, 0.94))
		if fsp != null:
			fsp.name = String(fgs["name"])
			fsp.set_meta("env_motion_class", "dynamic")
			_retiro_depth_rig.append({
				"node": fsp,
				"scroll_eff": float(fgs["scroll"]),
				"is_fg": true,
				"x_off_world": float(fgs["x_off"]),
				"y_abs": float(fgs["y_abs"]),
				"base_sc": fgs["sc"] as Vector2,
			})

	var ret_sprites: Array[Sprite2D] = []
	for sp_r in [d1_mountains, d2_forest, d3_slopes, retiro_sea, pier, near_rocks]:
		if sp_r != null:
			ret_sprites.append(sp_r)
	var ret_foam: Array[Dictionary] = []
	if d3_foam != null:
		ret_foam.append({"node": d3_foam, "y_offset": 2.0})
	if shore_foam != null:
		ret_foam.append({"node": shore_foam, "y_offset": 3.0})
	if pier_foam != null:
		ret_foam.append({"node": pier_foam, "y_offset": 2.0})
	if rocks_foam != null:
		ret_foam.append({"node": rocks_foam, "y_offset": 2.0})
	var ret_refls: Array[Dictionary] = []
	for rf in [d3_refl, d4_refl, d5_refl]:
		if rf != null:
			ret_refls.append({"node": rf})
	_maritime_landmarks["retiro_pier"] = {
		"anchor_x": retiro_x,
		"sprites": ret_sprites,
		"foam_sprites": ret_foam,
		"reflections": ret_refls,
		"uses_depth_rig": true,
	}

	# Configure far_islands_container honestly for R1: OPEN NORTHERN SEA behind the peninsula & islet chain,
	# showing ONLY the lone tiny remote NE islet from the top-right corner of the official Stormwreck map!
	if far_islands_container != null:
		for ch in far_islands_container.get_children():
			if ch is Sprite2D:
				var sp := ch as Sprite2D
				if is_r1:
					if sp.position.x > 400.0 and sp.position.x < 900.0:
						sp.visible = true
						sp.scale = Vector2(0.24, 0.18)
						sp.position = Vector2(720.0 if is_r1_left else 1280.0, 4.0)
						sp.modulate = Color(0.76, 0.84, 0.91, 1.0)
						sp.name = "StormwreckRemoteNEIslet"
					else:
						sp.visible = false
				else:
					if sp.position.x > -760.0 and sp.position.x < 1760.0:
						sp.visible = false

	# Subtle low dark foreground coastal shoal rocks in extreme bottom corners (anchored relative to retiro_x!)
	var fg_rock_r := _spawn_v3_grounded(foreground_container, "v3_flora_boulders.png", (retiro_x + 1420.0) if is_r1 else 1090.0, 968.0 if is_r1 else 912.0, 0.08, Vector2(0.80, 0.46), 52, _retiro_bokeh_mat, false, Color(0.76, 0.84, 0.90, 0.92))
	if fg_rock_r:
		fg_rock_r.name = "HarborForegroundShoalEast"
		var fg_sh := Sprite2D.new()
		fg_sh.texture = _get_trail_shadow_tex()
		fg_sh.position = Vector2(0.0, 2.0)
		fg_sh.scale = Vector2(3.4, 1.3)
		fg_sh.modulate = Color(0.75, 0.92, 0.96, 0.34)
		fg_sh.z_index = -1
		fg_rock_r.add_child(fg_sh)
	var fg_rock_l := _spawn_v3_grounded(foreground_container, "v3_flora_boulders.png", (retiro_x - 1480.0) if is_r1 else -435.0, 972.0 if is_r1 else 922.0, 0.08, Vector2(0.74, 0.44), 52, _retiro_bokeh_mat, true, Color(0.74, 0.82, 0.88, 0.92))
	if fg_rock_l:
		fg_rock_l.name = "HarborForegroundShoalWest"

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

	# Subtle coastal wildlife (6-frame realistic animated herring gulls gliding high, crabs on sandy coves)
	var seed_base := seg.id.hash()
	var g_sheet := _load_art("wildlife_gull_sheet.png")
	for g in range(0 if seg.id in ["P1.1","P1.2"] else 2):
		var gx := lerpf(x0 + 220.0, x1 - 220.0, float(g + 1) / 3.0)
		var gy_base := sample_ground_y(gx) - 340.0 + float(g) * 38.0
		var gull: Sprite2D = null
		if g_sheet != null:
			gull = Sprite2D.new()
			gull.texture = g_sheet
			gull.hframes = 6
			gull.vframes = 1
			gull.frame = (g * 2) % 6
			gull.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			gull.position = Vector2(gx, gy_base)
			gull.scale = Vector2(0.62, 0.62)
			gull.z_index = 25
			wildlife_container.add_child(gull)
		else:
			gull = _spawn_prop(wildlife_container, "wildlife_gull.png", Vector2(gx, gy_base), Vector2(0.85, 0.85), 25)
		if gull:
			_wildlife_items.append({"node": gull, "kind": "gull", "anchor": gull.position, "phase": float(g) * 2.1 + float(seed_base % 5), "is_sheet": g_sheet != null, "base_sc": 0.62 if g_sheet != null else 0.85})
	if seg.biome_id == "tidal_coves" and not boat_mode:
		var cx := lerpf(x0, x1, 0.48)
		var crab := _spawn_prop(wildlife_container, "wildlife_crab.png", Vector2(cx, sample_ground_y(cx) + 18.0), Vector2(0.95, 0.95), 22)
		if crab:
			_wildlife_items.append({"node": crab, "kind": "crab", "anchor": crab.position, "phase": 0.6})
	if living_world != null:
		living_world.populate_for_segment(seg, x0, x1, boat_mode)

# ------------------------------------------------------------------------------
# PILOT SCENE: P1.3 — GRAN MIRADOR DE LOS ACANTILADOS Y CRESTA BASÁLTICA
# ------------------------------------------------------------------------------
func _populate_p1_3_pilot(x0: float, x1: float) -> void:
	var px := active_px_per_km

	# --- BEAT 1 (km 4.50..5.05): Emergence from Pine Woods onto Basalt Ridge ---
	_place_grounded_rock(4.56 * px, "v3_flora_boulders.png", 0.56, -2, false, -18.0)
	_place_grounded_tree(4.62 * px, "v3_pine_sweeping.png", 0.88, -12, false, -26.0)
	_place_grounded_flora(4.74 * px, "v3_flora_fern.png", 0.36, -1, false, -12.0)
	_place_grounded_flora(4.84 * px, "v3_flora_heather.png", 0.38, -2, true, -18.0)
	_place_grounded_rock(4.94 * px, "v3_cliff_stepped.png", 0.64, -16, false, 32.0, cliffs_trees_container)

	# --- BEAT 2 (km 5.05..5.48): First Open Overlook & Bahamut Traveler Cairn ---
	_place_grounded_tree(5.12 * px, "v3_pine_young_snag.png", 0.72, -11, true, -22.0)
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 5.30 * px, sample_ground_y(5.30 * px) - 18.0, 0.14, Vector2(0.42, 0.42), -3)
	_spawn_v3_grounded(props_container, "v3_bahamut_cairn.png", 5.44 * px, sample_ground_y(5.44 * px) - 14.0, 0.10, Vector2(0.40, 0.40), -2)
	_place_grounded_flora(5.48 * px, "v3_flora_seagrass.png", 0.34, -1, false, -10.0)

	# --- BEAT 3 (km 5.52..6.35): GRAN MIRADOR DE LOS ACANTILADOS (PILOT SHOWCASE around km 6.0!) ---
	# Strong asymmetrical left cliff bastion + windswept pine anchored on trail_backdrop_container (1.0 plane)
	_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_buttress.png", 5.58 * px, sample_ground_y(5.58 * px) + 42.0, 0.05, Vector2(0.86, 0.84), -18, null, false, Color(0.95, 0.96, 0.98))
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

	# Right frame of the vista (km 6.32..6.52): stepped volcanic promontory & ancient pine (same 1.0 plane)
	_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_stepped.png", 6.40 * px, sample_ground_y(6.40 * px) + 38.0, 0.05, Vector2(0.78, 0.76), -16, null, true, Color(0.95, 0.96, 0.98))
	_place_grounded_tree(6.46 * px, "v3_pine_ancient.png", 0.86, -10, true, -24.0)
	_place_grounded_rock(6.35 * px, "v3_flora_boulders.png", 0.42, -2, true, -14.0)

	# --- BEAT 4 (km 6.55..6.95): Wind-Scoured Cresta & Fallen Drift Trunk ---
	_spawn_v3_grounded(props_container, "v3_fallen_log.png", 6.66 * px, sample_ground_y(6.66 * px) - 14.0, 0.14, Vector2(0.42, 0.40), -2)
	_place_grounded_flora(6.72 * px, "v3_flora_heather.png", 0.36, -2, false, -14.0)
	_place_grounded_tree(6.80 * px, "v3_pine_young_snag.png", 0.74, -10, false, -20.0)
	_place_grounded_rock(6.88 * px, "v3_flora_boulders.png", 0.50, -2, false, -16.0)

	# --- BEAT 5 (km 6.98..7.45): Basalt Arch Promontory, Trail Lantern & Stairhead Sign ---
	_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_arch.png", 7.06 * px, sample_ground_y(7.06 * px) + 28.0, 0.06, Vector2(0.86, 0.82), -15)
	_spawn_trail_lantern(props_container, 7.18 * px, sample_ground_y(7.18 * px) - 14.0, 0.52, -2)
	_place_grounded_tree(7.30 * px, "v3_pine_double.png", 0.80, -11, false, -22.0)
	_spawn_dragon_signpost(props_container, 7.42 * px, sample_ground_y(7.42 * px) - 14.0, "Escaleras\nPleamar 60m", 0.66, -2)

	# --- FOREGROUND ORGANIC FRAMING (L7_ForegroundFoliage, shrub wind shader!) ---
	var fg_tint := Color(0.38, 0.46, 0.50, 0.90)
	_spawn_v3_grounded(foreground_container, "v3_flora_fern.png",     4.78 * px, sample_ground_y(4.78 * px) + 332.0, 0.08, Vector2(0.68, 0.64), 42, shrub_foliage_mat, true,  fg_tint)
	_spawn_v3_grounded(foreground_container, "v3_flora_seagrass.png", 5.56 * px, sample_ground_y(5.56 * px) + 336.0, 0.08, Vector2(0.62, 0.58), 42, shrub_foliage_mat, true,  fg_tint)
	_spawn_v3_grounded(foreground_container, "v3_flora_fern.png",     6.48 * px, sample_ground_y(6.48 * px) + 334.0, 0.08, Vector2(0.70, 0.66), 42, shrub_foliage_mat, false, fg_tint)
	_spawn_v3_grounded(foreground_container, "v3_flora_seagrass.png", 7.26 * px, sample_ground_y(7.26 * px) + 334.0, 0.08, Vector2(0.64, 0.60), 42, shrub_foliage_mat, true,  fg_tint)

# ------------------------------------------------------------------------------
# P1.1 — SALIDA ALTA DEL RETIRO Y ENTRADA AL PINAR (km 0.0 .. 1.5)
# ------------------------------------------------------------------------------
func _populate_p1_1(x0: float, x1: float) -> void:
	var px := active_px_per_km
	# Real 3D->2D Retiro del Dragón anchored on 1.0 trail_backdrop_container (never slides against stone wall/lanterns!)
	var retiro_land := _spawn_v4_grounded(
		trail_backdrop_container,
		"v4_retiro_terrestrial.png",
		-0.18 * px,
		sample_ground_y(-0.18 * px) + 8.0,
		0.08,
		Vector2(0.59, 0.59),
		-14,
		null,
		false,
		Color(0.74, 0.83, 0.82),
		"v4_retiro_terrestrial_emissive.png",
		"warm_building"
	)
	if retiro_land:
		retiro_land.name = "RetiroTerrestrialSanctuary"
		_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_buttress.png", -0.48 * px, sample_ground_y(0.0) + 54.0, 0.08, Vector2(0.86, 0.80), -19, null, false, Color(0.88, 0.92, 0.95))
		_spawn_v3_grounded(trail_backdrop_container, "v3_pine_sweeping.png", -0.44 * px, sample_ground_y(0.0) - 46.0, 0.06, Vector2(0.64, 0.62), -18, foliage_mat, false, Color(0.88, 0.93, 0.96))
		_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_buttress.png", 0.92 * px, sample_ground_y(0.92 * px) + 52.0, 0.08, Vector2(0.76, 0.72), -19, null, true, Color(0.88, 0.92, 0.95))
		_attach_point_light(retiro_land, Vector2(28.0, -140.0), Color("#ffad48"), 5.2, "campfire", 0.95, -0.18 * px, 380.0, false)
	_spawn_v3_grounded(walk_path_container, "v3_stone_wall.png", 0.22 * px, sample_ground_y(0.22 * px) - 24.0, 0.14, Vector2(0.46, 0.44), -3)
	_spawn_v3_grounded(walk_path_container, "v3_stone_wall.png", 0.46 * px, sample_ground_y(0.46 * px) - 22.0, 0.14, Vector2(0.45, 0.43), -3, null, true)
	_spawn_trail_lantern(props_container, 0.13 * px, sample_ground_y(0.13 * px) - 20.0, 0.50, -2)
	_spawn_dragon_signpost(props_container, 0.80 * px, sample_ground_y(0.80 * px) - 18.0, "Bosque →\nPleamar", 0.88, -2)
	_spawn_v3_grounded(props_container, "v3_bahamut_cairn.png", 0.56 * px, sample_ground_y(0.56 * px) - 18.0, 0.10, Vector2(0.38, 0.38), -2)

	# El último pino abierto da paso a las coníferas del barranco.
	_place_grounded_tree(0.02 * px, "v3_pine_ancient.png", 0.84, -16, false, -26.0)
	_place_grounded_tree(0.90 * px, "v3_pine_cluster.png", 1.13, -12, false, -26.0)
	_place_grounded_flora(0.67 * px, "v3_flora_wildflowers.png", 0.30, -2, false, -18.0)
	_place_grounded_flora(0.94 * px, "v3_flora_fern.png", 0.38, -2, true, -18.0)
	_spawn_v3_grounded(walk_path_container, "v3_rail_weathered.png", 1.06 * px, sample_ground_y(1.06 * px) - 20.0, 0.15, Vector2(0.44, 0.44), -3)
	_place_grounded_tree(1.20 * px, "v3_pine_double.png", 0.90, -12, true, -24.0)
	_place_grounded_rock(1.28 * px, "v3_flora_boulders.png", 0.46, -2, false, -18.0)
	_place_grounded_tree(1.42 * px, "v3_pine_cluster.png", 0.94, -11, false, -24.0)

	_spawn_v3_grounded(foreground_container, "v3_flora_fern.png", 1.08 * px, sample_ground_y(1.08 * px) + 322.0, 0.08, Vector2(0.68, 0.64), 42, shrub_foliage_mat, false, Color(0.42, 0.48, 0.50, 0.88))

# ------------------------------------------------------------------------------
# P1.2 — PINAR INTERIOR Y CLARO DEL CAMPAMENTO (km 1.5 .. 4.5)
# ------------------------------------------------------------------------------
func _populate_p1_2(x0: float, x1: float) -> void:
	var px := active_px_per_km


	# Pinos junto al camino y dos huecos de luz antes del claro.
	var forest_trees := [
		[1.58, "v3_pine_ancient.png",   1.02, false, -28.0],
		[1.76, "v3_pine_cluster.png",   1.19, true,  -34.0],
		[1.94, "v3_pine_young_snag.png",0.76, false, -26.0],
		[2.18, "v3_pine_cluster.png",   1.27, true,  -32.0],
		[2.32, "v3_pine_windbent.png",  0.90, false, -24.0],
		[2.52, "v3_pine_cluster.png",   0.92, false, -30.0],
		# Sunlit clearing around km 2.68..3.18 for Campamento del Bosque!
		[3.26, "v3_pine_ancient.png",   1.00, true,  -28.0],
		[3.49, "v3_pine_cluster.png",   1.13, false, -34.0],
		[3.64, "v3_pine_young_snag.png",0.84, false, -24.0],
		[3.86, "v3_pine_sweeping.png",  0.73, true,  -26.0],
		[4.02, "v3_pine_cluster.png",   0.94, false, -30.0],
		[4.24, "v3_pine_windbent.png",  0.88, false, -24.0],
	]
	for i in range(forest_trees.size()):
		var ft: Array = forest_trees[i]
		_place_grounded_tree(float(ft[0]) * px, String(ft[1]), float(ft[2]), -14 + (i % 3), bool(ft[3]), float(ft[4]))

	# El desvío sigue disponible, pero el grupo aún no ha montado el campamento.
	_spawn_dragon_signpost(props_container, 2.74 * px, sample_ground_y(2.74 * px) - 18.0, "Claro del\nBosque", 0.68, -2)
	var lamp := _spawn_trail_lantern(props_container, 3.24 * px, sample_ground_y(3.24 * px) - 16.0, 0.48, -2)
	if lamp: forest_lamp = lamp.to_global(Vector2(-34.,-148.))

	# Forest floor details: mossy fallen logs, ferns, heather, boulders, wildflowers
	_spawn_v3_grounded(props_container, "v3_fallen_log.png", 2.04 * px, sample_ground_y(2.04 * px) - 14.0, 0.14, Vector2(0.46, 0.44), -2)
	_spawn_v3_grounded(props_container, "v3_fallen_log.png", 3.56 * px, sample_ground_y(3.56 * px) - 14.0, 0.14, Vector2(0.44, 0.42), -2, null, true)
	for km_f in [1.68, 2.22, 2.58, 3.30, 3.74, 4.16]:
		var ftex := "v3_flora_fern.png" if int(round(km_f * 10)) % 2 == 0 else "v3_flora_wildflowers.png"
		_place_grounded_flora(km_f * px, ftex, 0.38, -2, int(round(km_f * 10)) % 3 == 0, -18.0)
	for km_r in [1.88, 2.46, 3.40, 4.00, 4.38]:
		_place_grounded_rock(km_r * px, "v3_flora_boulders.png", 0.48, -2, int(round(km_r * 10)) % 2 == 0, -18.0)

	# El talud cercano avanza a otra velocidad. Las hierbas a ras de las
	# botas, en cambio, siguen ancladas al camino del grupo.
	var thicket := RandomNumberGenerator.new()
	thicket.seed = 861
	var species := ["v3_flora_fern.png","v3_flora_heather.png","v3_flora_seagrass.png","v3_flora_wildflowers.png"]
	for i in 26:
		var x := px*(.57+i*.148+thicket.randf_range(-.047,.047))
		var gy := sample_ground_y(x)
		var sprout := _spawn_v3_grounded(props_container,species[thicket.randi()%4],x,gy+thicket.randf_range(24,49),
			.10,Vector2.ONE*thicket.randf_range(.10,.19),25,shrub_foliage_mat,i%2==1,Color("d9d59e"))
		if sprout: sprout.set_instance_shader_parameter("brush",true)
		if i%3==1: continue
		var scale_fg := thicket.randf_range(.47,.80)
		_spawn_v3_grounded(foreground_container,species[thicket.randi()%4],x+33,gy+thicket.randf_range(244,302),
			.10,Vector2.ONE*scale_fg,12,shrub_foliage_mat,i%2==0,Color("64816b"))
	# Foreground organic shadowy ferns & coastal shrubs (flexible shrub wind shader)
	var fg_tint := Color(0.34, 0.44, 0.46, 0.90)
	for km_fg in [1.84, 2.50, 3.38, 4.04]:
		var f_tex := "v3_flora_fern.png" if int(round(km_fg * 10)) % 2 == 0 else "v3_flora_heather.png"
		_spawn_v3_grounded(foreground_container, f_tex, km_fg * px, sample_ground_y(km_fg * px) + 324.0, 0.08, Vector2(0.74, 0.70), 42, shrub_foliage_mat, int(round(km_fg * 10)) % 2 == 0, fg_tint)

# ------------------------------------------------------------------------------
# P1.4 — ESCALERAS DE 60 M TALLADAS EN BASALTO Y BOCA DE PLEAMAR (km 7.5 .. 10.5)
# ------------------------------------------------------------------------------
func _populate_p1_4(x0: float, x1: float) -> void:
	var px := active_px_per_km
	# Monumental varied basalt cliff wall anchored directly behind the carved stairs (1.0 plane: ZERO sliding!)
	var cliff_tint := Color(0.84, 0.89, 0.94)
	var p14_cliffs := [
		[7.70, "v3_cliff_buttress.png", 1.06, 1.12, false],
		[8.20, "v3_cliff_seastack.png", 1.08, 1.04, false],
		[8.68, "v3_cliff_buttress.png", 0.96, 1.02, true],
		[9.18, "v3_cliff_stepped.png",  1.12, 1.06, true],

	]
	for cf in p14_cliffs:
		var cx: float = float(cf[0]) * px
		var gy: float = sample_ground_y(cx)
		_spawn_v3_grounded(trail_backdrop_container, String(cf[1]), cx, gy + 16.0, 0.06, Vector2(float(cf[2]), float(cf[3])), -20, null, bool(cf[4]), cliff_tint)

	# Sculpted carved basalt stair flights following the actual descending terrain spline!
	var step_kms: Array[float] = [7.66, 7.98, 8.56, 8.88, 9.32]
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



	pleamar = Pleamar.new()
	pleamar.mount(trail_backdrop_container, Vector2(x1 - 120.0, Pleamar.LANDING_Y), -17)
	_spawn_dragon_signpost(props_container, 9.60 * px, sample_ground_y(9.60 * px) - 14.0, "Cuevas de\nPleamar →", 0.76, -2)
	# Deep carved basalt stair walls cast subtle cool shade over the descent
	_shade_zones.append({"x": 8.65 * px, "half_w": 520.0, "strength": 0.42})
	_shade_zones.append({"x": 9.55 * px, "half_w": 420.0, "strength": 0.48})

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
		# Real 3D->2D Retiro del Dragón anchored on 1.0 plane above the descending cove path!
		var retiro_p2 := _spawn_v4_grounded(
			trail_backdrop_container,
			"v4_retiro_terrestrial.png",
			0.26 * px,
			sample_ground_y(0.26 * px) - 6.0,
			0.08,
			Vector2(0.82, 0.82),
			-14,
			null,
			false,
			Color(0.97, 0.98, 1.0),
			"v4_retiro_terrestrial_emissive.png",
			"warm_building"
		)
		if retiro_p2:
			retiro_p2.name = "RetiroTerrestrialSanctuary"
		_spawn_v3_grounded(walk_path_container, "v3_stone_wall.png", 0.44 * px, sample_ground_y(0.44 * px) - 18.0, 0.14, Vector2(0.44, 0.42), -3)
		_spawn_dragon_signpost(props_container, 0.82 * px, sample_ground_y(0.82 * px) - 16.0, "Calas Bajas\nMarea 6h", 0.70, -2)
		_place_grounded_tree(1.06 * px, "v3_pine_sweeping.png", 0.82, -12, false, -26.0)
	elif seg.id == "P2.2":
		_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_arch.png", 3.35 * px, sample_ground_y(3.35 * px) + 18.0, 0.06, Vector2(0.94, 0.90), -10)
		var camp_x := 2.98 * px
		_spawn_camp_cluster(props_container, camp_x, sample_ground_y(camp_x) - 12.0, 0.66, -2)
		_spawn_dragon_signpost(props_container, 2.70 * px, sample_ground_y(2.70 * px) - 16.0, "Refugio\nCostero", 0.66, -2)
	elif seg.id == "P2.3":
		# Shared persistent Aguas Termales (`loc_hot_springs`): dark volcanic back cliff anchored on 1.0 plane + open crescent lagoon!
		var hs_x := 6.18 * px
		var hs_gy := sample_ground_y(hs_x)
		_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_buttress.png", hs_x - 240.0, hs_gy - 18.0, 0.06, Vector2(0.92, 0.86), -18, null, false, Color(0.86, 0.90, 0.92))
		_spawn_v3_grounded(trail_backdrop_container, "v3_cliff_stepped.png",  hs_x + 220.0, hs_gy - 14.0, 0.06, Vector2(0.90, 0.84), -18, null, true,  Color(0.86, 0.90, 0.92))
		var hs_pool := _spawn_v4_grounded(
			props_container,
			"v4_hot_springs_cove.png",
			hs_x,
			hs_gy + 34.0,
			0.14,
			Vector2(0.76, 0.72),
			-2,
			null,
			false,
			Color.WHITE,
			"v4_hot_springs_emissive.png",
			"geothermal"
		)
		if hs_pool != null:
			hs_pool.name = "HotSpringsSharedCove"
			_attach_point_light(hs_pool, Vector2(0.0, -72.0), Color("#46f2de"), 3.8, "biolum", 0.92, hs_x, 0.0, false)
		_spawn_dragon_signpost(props_container, 5.64 * px, sample_ground_y(5.64 * px) - 16.0, "Aguas\nTermales", 0.66, -2)
		_place_grounded_flora(hs_x - 360.0, "v3_flora_seagrass.png", 0.36, -2, false, -10.0)
		_place_grounded_flora(hs_x + 380.0, "v3_flora_fern.png", 0.38, -2, true, -10.0)
	elif seg.id == "P2.4":
		# La costa ya está representada en el acantilado de Pleamar.

		# Real navigable coastal basalt stepping causeway with dynamic tide-submersion shader!
		var walkway_kms: Array[float] = [8.76, 9.22, 9.68]
		for wi in range(walkway_kms.size()):
			var wkx := walkway_kms[wi] * px
			var wk_gy := sample_ground_y(wkx)
			var wmat: ShaderMaterial = null
			if tidal_walkway_shader != null:
				wmat = ShaderMaterial.new()
				wmat.shader = tidal_walkway_shader
				wmat.set_shader_parameter("tide_height", 0.12)
				_tidal_walkway_mats.append(wmat)
			var wk_sp := _spawn_v4_grounded(
				walk_path_container,
				"v4_pleamar_tidal_walkway.png",
				wkx,
				wk_gy + 34.0,
				0.22,
				Vector2(0.86, 0.78),
				2,
				wmat,
				wi % 2 == 1
			)
			if wk_sp != null:
				wk_sp.name = "PleamarTidalWalkway_%d" % wi

		pleamar = Pleamar.new()
		pleamar.mount(trail_backdrop_container, Vector2(x1 - 120.0, sample_ground_y(x1 - 120.0)), -17, false, true)
		_spawn_trail_lantern(props_container, 9.66 * px, sample_ground_y(9.66 * px) - 14.0, 0.48, -2)

	for km_f in [0.22, 0.48, 0.78]:
		var fx := lerpf(x0, x1, km_f)
		if fx > mid_x:
			_place_grounded_flora(fx, "v3_flora_seagrass.png", 0.36, -2, false, -14.0)
		else:
			# Rigid basalt boulders strictly use _place_grounded_rock (NEVER wind shader!)
			_place_grounded_rock(fx, "v3_flora_boulders.png", 0.36, -2, false, -14.0)

# ------------------------------------------------------------------------------
# P3 — TRAVESÍA COSTERA EN BOTE RETIRO ↔ PLEAMAR (km 0.0 .. 7.5)
# ------------------------------------------------------------------------------
func _populate_p3_segment(seg: TravelSegment, x0: float, x1: float) -> void:
	# Dos crestas y su reflejo continuo detrás de las ensenadas.
	if seg.id == "P3.1":
		_coastal_strip = CoastalStripScript.new()
		_coastal_strip.name = "PleamarCoastalStrip"
		trail_backdrop_container.add_child(_coastal_strip)
		var springs := active_route.get_segment_outbound_range("P3.3")
		_coastal_strip.build_continuous_coast(active_px_per_km, 340.0,
			lerpf(springs.x, springs.y, 0.54) * active_px_per_km, 564.0, self,
			foliage_mat, active_route.total_km * active_px_per_km)
	if seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID:
		var hs_x := lerpf(x0, x1, 0.54)
		var inlet := preload("res://core/travel_thermal_cove.gd").new()
		inlet.name = "HotSpringsSharedCove"
		inlet.position = Vector2(hs_x, 622.0)
		inlet.z_index = -4
		props_container.add_child(inlet)
		inlet.build(_load_art_v3("v3_terrain_basalt.png"))
		for i in 9:
			var px := -308.0 + i * 77.0
			var width := 0.21 + 0.072 * sin(i * 3.13 + i * 0.34)
			var py := -189.0 + absf(px) * 0.31 - 17.0 * sin(px * 0.024)
			_spawn_v3_grounded(inlet, "v3_pine_cluster.png", px, py, 0.14, Vector2.ONE * width, -2, foliage_mat, i % 2 == 0)
		for side in [-1.0, 1.0]:
			_spawn_v3_grounded(inlet, "v3_flora_fern.png", side * 285.0, -48.0, 0.13, Vector2.ONE * 0.15, 2, shrub_foliage_mat, side < 0)
			_spawn_v3_grounded(inlet, "v3_flora_seagrass.png", side * 242.0, -25.0, 0.09, Vector2.ONE * 0.12, 2, shrub_foliage_mat, side > 0)
		_thermal_pool = inlet.surface
		_attach_point_light(inlet, Vector2(0, -64), Color("#46f2de"), 3.4, "biolum", 0.88, hs_x, 0.0, false)
		for side in [-1.0, 1.0]:
			_spawn_breaking_waves_fx(props_container, "SpringSurf", hs_x + side * 283.0, 622.0, Vector2(249, 86), -2, 4.0 + side, -side, 0.55)
	if seg.id == "P3.4":
		# La costa ya está representada en el acantilado de Pleamar.
		pleamar = Pleamar.new()
		pleamar.mount(trail_backdrop_container, Vector2(x1 - 240.0, 608.0), -17, true)
		# Dos bandas independientes sobre el basalto, siempre detrás de la barca.
		_spawn_breaking_waves_fx(trail_backdrop_container, "PleamarOuterBreak", x1 - 1100.0, 764.0, Vector2(265, 152), -16, 2.4, 1.0, 0.48)
		_spawn_breaking_waves_fx(trail_backdrop_container, "PleamarStepWash", x1 - 480.0, 674.0, Vector2(270, 132), -15, 5.1, -1.0, 0.40)
		_maritime_landmarks["pleamar_b1"] = {
			"anchor_x": x1 - 240.0,
			"sprites": [pleamar],
			"foam_sprites": [],
			"reflections": [],
		}

# ------------------------------------------------------------------------------
# R1 — TRAVESÍA MARINA NORTE AL PECIO DEL ROSA DE LOS VIENTOS (km 0.0 .. 4.0)
# EXP01-R3 Official Map Redesign (PDF p.5 Stormwreck Isle):
# Complete unclipped Dragon's Rest peninsula (with main Stormwreck Isle ONLY on the far-left/west flank) ->
# Open northern sea + official NW Volcanic Islet Chain -> Campamento Playa cove islet (km 1.88) ->
# Outer rocky islets & clean Clyssavar bone spires -> Monumental 2.5D Z-stacked Pecio + Dragon Skull in open sea!
# ------------------------------------------------------------------------------
static func _default_waterline_px(tex_name: String, tex_h: float) -> float:
	match tex_name:
		"v4_camp_playa_cove.png":
			return 340.0
		"v4_pleamar_islet.png":
			return 428.0
		"v3_cliff_seastack.png":
			return 432.0
		"v3_cliff_arch.png":
			return 384.0
		"v3_cliff_buttress.png":
			return 440.0
		"v3_cliff_stepped.png":
			return 410.0
		"v4_pecio_ship.png", "v4_pecio_ship_ghost.png":
			return 356.0
		"v4_pecio_reefs.png":
			return 384.0
		"v4_pecio_bones.png":
			return 378.0
		"v4_pecio_approach_bones.png":
			return tex_h * 0.88
		"v4_r1_islet_a.png", "v4_r1_islet_b.png", "v4_r1_islet_c.png":
			return tex_h * 0.93
		_:
			return tex_h * 0.96

func spawn_anchored_water_reflection(
	parent: Node2D,
	node_name: String,
	tex_name: String,
	is_v4: bool,
	world_x: float,
	anchor_y: float,
	sink_frac: float,
	sc: Vector2,
	z_idx: int,
	flip_h: bool,
	wl_px: float = -1.0,
	refl_sy: float = 0.42,
	tint: Color = Color(0.90, 0.95, 0.98, 0.72),
	wave_freq: float = 34.0,
	fade_end: float = 0.78
) -> Dictionary:
	if parent == null or reflection_mat == null or reflection_mat.shader == null:
		return {}
	var tex: Texture2D = _load_art_v4(tex_name) if is_v4 else _load_art_v3(tex_name)
	if tex == null:
		return {}
	var tex_h := maxf(1.0, float(tex.get_height()))
	var eff_wl_px := wl_px if wl_px > 0.0 else _default_waterline_px(tex_name, tex_h)
	var wl_world_off := eff_wl_px - tex_h * (1.0 - sink_frac)
	var rmat := ShaderMaterial.new()
	rmat.shader = reflection_mat.shader
	rmat.set_shader_parameter("waterline_uv", clampf(eff_wl_px / tex_h, 0.12, 0.99))
	rmat.set_shader_parameter("wave_freq", wave_freq)
	rmat.set_shader_parameter("reflection_fade_end", fade_end)
	rmat.set_shader_parameter("wave_amp", 0.0085)
	rmat.set_shader_parameter("darkness", _last_darkness)
	var parallax_parent := parent.get_parent() as Parallax2D
	var sx := parallax_parent.scroll_scale.x if parallax_parent != null else 1.0
	var pos_sy := absf(refl_sy)
	var rsp := Sprite2D.new()
	rsp.name = node_name
	rsp.texture = tex
	rsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rsp.centered = true
	rsp.flip_h = flip_h
	# Positive scale.y + top-edge offset: shader flips vertically internally around waterline_uv with ZERO gap!
	rsp.offset = Vector2(0.0, tex_h * 0.5)
	rsp.position = Vector2(world_x * sx + (VIEWPORT_W * 0.5) * (1.0 - sx), anchor_y + wl_world_off * sc.y)
	rsp.scale = Vector2(sc.x, sc.y * pos_sy)
	rsp.z_index = z_idx
	rsp.modulate = tint
	rsp.material = rmat
	rsp.set_meta("env_motion_class", "dynamic")
	rsp.set_meta("env_tex_name", tex_name)
	parent.add_child(rsp)
	_anchored_refl_mats.append({"mat": rmat})
	return {
		"node": rsp,
		"mat": rmat,
		"wl_world_off": wl_world_off,
		"refl_sy": pos_sy,
	}

func _spawn_r1_volcanic_islet(parent: Node2D, node_name: String, tex_name: String, world_x: float, y_pos: float, sc: Vector2, z_idx: int, flip_h: bool, tint: Color, is_v4: bool = true, with_reflection: bool = true, mat: Material = null) -> Sprite2D:
	var sp: Sprite2D = _spawn_v4_grounded(parent, tex_name, world_x, y_pos, 0.08, sc, z_idx, mat, flip_h, tint) if is_v4 else _spawn_v3_grounded(parent, tex_name, world_x, y_pos, 0.08, sc, z_idx, mat, flip_h, tint)
	if sp != null:
		sp.name = node_name
		if with_reflection:
			spawn_anchored_water_reflection(
				parent,
				node_name + "_Refl",
				tex_name,
				is_v4,
				world_x,
				y_pos,
				0.08,
				sc,
				z_idx - 1,
				flip_h,
				-1.0,
				0.40,
				Color(tint.r, tint.g, tint.b, 0.66),
				34.0,
				0.72
			)
	return sp

static func _get_hd2d_floating_timber_tex(variant: int) -> Texture2D:
	var v := variant % 3
	if _floating_timber_texs.has(v):
		return _floating_timber_texs[v] as Texture2D
	var w := 96
	var h := 34
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		for x in range(w):
			var nx := (float(x) / float(w - 1)) * 2.0 - 1.0
			var ny := (float(y) / float(h - 1)) * 2.0 - 1.0
			# Subtle white foam ripple collar around the half-submerged timber waterline
			var foam_dist := sqrt(pow(nx / 0.92, 2.0) + pow((ny - 0.34) / 0.44, 2.0))
			if foam_dist > 0.62 and foam_dist < 1.04:
				var f_ring := sin((foam_dist - 0.62) / 0.42 * PI)
				var f_wave := 0.55 + 0.45 * sin(float(x) * 0.42 + float(v) * 2.1)
				var fa := clampf(f_ring * f_wave * 0.44 * smoothstep(-0.08, 0.38, ny), 0.0, 0.44)
				if fa > 0.02:
					img.set_pixel(x, y, Color(0.84, 0.93, 0.96, fa))
			# Painterly wood plank / broken spar / curved barrel-stave rib silhouette
			var half_len := 0.78 if v == 0 else (0.86 if v == 1 else 0.62)
			var half_thk := 0.24 if v == 0 else (0.17 if v == 1 else 0.32)
			var curve_y := (-0.06 * nx * nx) if v == 0 else (0.08 * nx if v == 1 else (0.28 * nx * nx - 0.12))
			var splinter := 0.06 * sin(float(y) * 1.4 + float(v) * 1.7) * (1.0 if absf(nx) > half_len - 0.14 else 0.0)
			if absf(nx) <= half_len + splinter:
				var dy := ny - (0.08 + curve_y)
				var thk_mod := half_thk * (1.0 - 0.24 * pow(absf(nx) / maxf(0.1, half_len), 2.0))
				if absf(dy) <= thk_mod:
					var edge_a := clampf((thk_mod - absf(dy)) / 0.075, 0.0, 1.0) * clampf((half_len + splinter - absf(nx)) / 0.09, 0.0, 1.0)
					var grain := 0.5 + 0.5 * sin(float(y) * 2.2 + sin(float(x) * 0.22 + float(v)) * 1.8)
					var shade := clampf(0.55 - (dy / maxf(0.05, thk_mod)) * 0.42, 0.12, 1.0)
					var oak_dark := Color(0.16, 0.13, 0.11, 1.0)
					var oak_mid := Color(0.38, 0.30, 0.22, 1.0)
					var oak_lit := Color(0.68, 0.59, 0.46, 1.0)
					var c := oak_dark.lerp(oak_mid, shade * 0.85 + grain * 0.15)
					if shade > 0.68:
						c = c.lerp(oak_lit, (shade - 0.68) * 1.8)
					# Rusted iron band or hemp lashing accent for unmistakable shipwreck storytelling
					if (v == 0 and absf(nx - 0.24) < 0.07) or (v == 1 and absf(nx + 0.18) < 0.08):
						c = Color(0.22, 0.19, 0.18, 1.0) if v == 0 else Color(0.52, 0.44, 0.30, 1.0)
					# Submerge lower edge smoothly into ocean water
					var submerge := smoothstep(0.16, 0.42, ny)
					c = c.lerp(Color(0.12, 0.26, 0.34, 1.0), submerge * 0.62)
					c.a = clampf(edge_a * (1.0 - submerge * 0.42), 0.0, 1.0)
					if c.a > 0.05:
						img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_floating_timber_texs[v] = tex
	return tex

func _spawn_r1_floating_timber(world_x: float, y_pos: float, sc: float, variant: int, flip_h: bool, z_idx: int) -> void:
	var tex := _get_hd2d_floating_timber_tex(variant)
	if tex == null or props_container == null:
		return
	var sp := Sprite2D.new()
	sp.name = "R1FloatingTimber_%d_%d" % [variant, int(round(world_x))]
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.centered = true
	sp.flip_h = flip_h
	sp.scale = Vector2(sc, sc)
	sp.position = Vector2(world_x, y_pos)
	sp.z_index = z_idx
	sp.modulate = Color(0.92, 0.95, 0.98, 0.94)
	sp.set_meta("env_motion_class", "dynamic")
	sp.set_meta("env_tex_name", "procedural_floating_timber_%d" % variant)
	props_container.add_child(sp)
	_r1_floating_debris.append({
		"node": sp,
		"base_y": y_pos,
		"phase": fposmod(world_x * 0.017 + float(variant) * 1.4, TAU),
		"amp": 2.2 + float(variant % 2) * 0.9,
		"rot_amp": 0.045,
	})

func _get_or_create_r1_rock_prop_mat() -> ShaderMaterial:
	if _r1_rock_prop_mat == null:
		var rsh := _load_shader("travel_coastal_rock_prop.gdshader")
		if rsh != null:
			_r1_rock_prop_mat = ShaderMaterial.new()
			_r1_rock_prop_mat.shader = rsh
			_r1_rock_prop_mat.set_shader_parameter("haze_strength", 0.12)
			_r1_rock_prop_mat.set_shader_parameter("rim_strength", 0.22)
			_r1_rock_prop_mat.set_shader_parameter("surf_foam_strength", 0.54)
	return _r1_rock_prop_mat

func _make_pecio_hd2d_mat(role_id: int, wl_uv: float) -> ShaderMaterial:
	var psh := _load_shader("travel_pecio_hd2d.gdshader")
	if psh == null:
		return null
	var pm := ShaderMaterial.new()
	pm.shader = psh
	pm.set_shader_parameter("layer_role", role_id)
	pm.set_shader_parameter("waterline_uv", wl_uv)
	pm.set_shader_parameter("haze_strength", 0.09)
	pm.set_shader_parameter("rim_strength", 0.24)
	_pecio_hd2d_mats.append(pm)
	return pm

func _spawn_breaking_waves_fx(parent: Node2D, node_name: String, world_x: float, wl_y: float, size_px: Vector2, z_idx: int, seed_phase: float, crash_side: float = -1.0, intensity: float = 1.0) -> ColorRect:
	if parent == null:
		return null
	var sh := _load_shader("travel_breaking_waves.gdshader")
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("seed_phase", seed_phase)
	mat.set_shader_parameter("crash_side", crash_side)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("choppiness", 0.48)
	mat.set_shader_parameter("darkness", _last_darkness)
	_breaking_wave_mats.append(mat)
	var cr := ColorRect.new()
	cr.name = node_name
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.color = Color.WHITE
	cr.material = mat
	cr.size = size_px
	cr.position = Vector2(world_x - size_px.x * 0.5, wl_y - size_px.y * 0.62)
	cr.z_index = z_idx
	parent.add_child(cr)
	return cr

func _populate_r1_segment(seg: TravelSegment, x0: float, x1: float, persistence: TravelPersistence) -> void:
	var islet_tint_mid := Color(0.75, 0.83, 0.90, 1.0)  # Atmospheric sea-horizon islet, 100% opaque
	var r1_x := func(km: float) -> float: return active_route.km_to_world_x(km, active_px_per_km) if active_route != null else (km * active_px_per_km)
	var is_left := (active_route != null and active_route.outbound_screen_dir < 0)
	if seg.id == "R1.1":
		# Continuous coastline between Retiro & Campamento Playa is rendered seamlessly by StormwreckContinuousCoastalStrip!
		# Remote open-sea islet strictly in the northern channel past the cape with atmospheric horizon base mist!
		_spawn_r1_volcanic_islet(mid_landscape_container, "StormwreckIsletChain_01", "v3_far_island_peak.png", r1_x.call(2.94), 462.0, Vector2(0.24, 0.19), -14, is_left, islet_tint_mid, false, false, mid_islet_atmo_mat)
	elif seg.id == "R1.2":
		# Campamento Playa integrated as a natural sheltered secondary coastal detour at km 2.04!
		# Placed at z=-12 (strictly IN FRONT of CoastalRockProp_* at z=-15) so ZERO rock cuts across the cove or stranded wreck!
		var playa_x: float = r1_x.call(2.04)
		var playa_y := 650.0
		var playa_sc := Vector2(0.335, 0.335)
		if _camp_cove_mat == null:
			var csh := _load_shader("travel_camp_cove_integration.gdshader")
			if csh != null:
				_camp_cove_mat = ShaderMaterial.new()
				_camp_cove_mat.shader = csh
				_camp_cove_mat.set_shader_parameter("haze_strength", 0.11)
				_camp_cove_mat.set_shader_parameter("rim_strength", 0.22)
		var playa_refl_info := spawn_anchored_water_reflection(
			trail_backdrop_container,
			"R1PlayaCoveReflection",
			"v4_camp_playa_cove.png",
			true,
			playa_x,
			playa_y,
			0.04,
			playa_sc,
			-16,
			false,
			520.0,
			0.38,
			Color(0.86, 0.91, 0.95, 0.62),
			38.0,
			0.74
		)
		var playa_refl: Sprite2D = playa_refl_info.get("node")
		var playa_foam := _spawn_v4_grounded(trail_backdrop_container, "v4_camp_playa_foam.png", playa_x, playa_y + 2.0, 0.04, playa_sc, -13, shore_foam_mat, false, Color.WHITE)
		if playa_foam != null:
			playa_foam.name = "R1PlayaCoveShoreFoam"
			playa_foam.set_meta("env_motion_class", "dynamic")
		var cove_headland := _spawn_v4_grounded(trail_backdrop_container, "v4_camp_playa_cove.png", playa_x, playa_y, 0.04, playa_sc, -12, _camp_cove_mat, false, Color.WHITE)
		if cove_headland != null:
			cove_headland.name = "R1PlayaCoveLandmark"
		var p_sprites: Array[Sprite2D] = []
		if cove_headland != null:
			p_sprites.append(cove_headland)
		var p_foams: Array[Dictionary] = []
		if playa_foam != null:
			p_foams.append({"node": playa_foam, "y_offset": 2.0})
		var p_refls: Array[Dictionary] = []
		if playa_refl != null:
			p_refls.append({
				"node": playa_refl,
				"wl_world_off": float(playa_refl_info["wl_world_off"]),
				"refl_sy": float(playa_refl_info["refl_sy"]),
			})
		_maritime_landmarks["camp_playa"] = {
			"anchor_x": playa_x,
			"sprites": p_sprites,
			"foam_sprites": p_foams,
			"reflections": p_refls,
		}
	elif seg.id == "R1.3":
		# AAA 3D->2D Sculpted Volcanic Sea-Stack Islets & semi-submerged Clyssavar reef shoals leading toward the Wreck,
		# each with real 3D lighting/cast shadows, anchored water reflections & animated breaking-wave surf + sea spray!
		var islet_hd_mat := _make_pecio_hd2d_mat(0, 0.94)
		var app_bone_mat := _make_pecio_hd2d_mat(2, 0.88)

		# FIRST VISIBLE CLYSSAVAR SHOAL & SEMI-SUBMERGED DRAGON VERTEBRAE RIGHT AT km 2.52 (visible where "Examinar los huesos de Clyssavar [E]" triggers at km 2.48!)
		var first_shoal_x: float = r1_x.call(2.52)
		var first_shoal_y := 634.0
		var first_shoal_sc := Vector2(0.245, 0.168)
		var first_reef := _spawn_v4_grounded(props_container, "v4_r1_islet_c.png", first_shoal_x, first_shoal_y, 0.10, first_shoal_sc, 2, islet_hd_mat, false, Color.WHITE)
		if first_reef != null:
			first_reef.name = "ClyssavarFirstShoalReef"
			spawn_anchored_water_reflection(props_container, "ClyssavarFirstShoalReef_Refl", "v4_r1_islet_c.png", true, first_shoal_x, first_shoal_y, 0.10, first_shoal_sc, 0, false, -1.0, 0.36, Color(0.84, 0.90, 0.95, 0.56), 36.0, 0.72)
		var first_bones := _spawn_v4_grounded(props_container, "v4_pecio_approach_bones.png", first_shoal_x + 6.0, 622.0, 0.14, Vector2(0.32, 0.27), 3, app_bone_mat, true, Color.WHITE)
		if first_bones != null:
			first_bones.name = "ClyssavarFirstBones"
			spawn_anchored_water_reflection(props_container, "ClyssavarFirstBones_Refl", "v4_pecio_approach_bones.png", true, first_shoal_x + 6.0, 622.0, 0.14, Vector2(0.32, 0.27), 1, true, -1.0, 0.36, Color(0.88, 0.93, 0.97, 0.58), 36.0, 0.70)
		_spawn_breaking_waves_fx(props_container, "ClyssavarFirstShoalWaves", first_shoal_x, 628.0, Vector2(340.0, 110.0), 4, 3.1, -1.0 if is_left else 1.0, 1.06)

		# Secondary low basalt skerry guiding the eye from km 2.52 shoal toward the outer sea-stacks
		var skerry_x: float = r1_x.call(2.67)
		var skerry := _spawn_v4_grounded(trail_backdrop_container, "v4_r1_islet_c.png", skerry_x, 614.0, 0.10, Vector2(0.185, 0.132), -15, islet_hd_mat, true, Color.WHITE)
		if skerry != null:
			skerry.name = "ClyssavarOuterSkerry"
		_spawn_breaking_waves_fx(trail_backdrop_container, "ClyssavarOuterSkerryWaves", skerry_x, 610.0, Vector2(230.0, 86.0), -14, 5.4, 1.0 if is_left else -1.0, 0.92)

		var ix2: float = r1_x.call(2.86)
		var ix3: float = r1_x.call(3.10)
		var ix5: float = r1_x.call(3.32)
		# High-res 960/840/980px 3D volcanic islets scaled proportionally for razor-sharp boat-matching detail!
		_spawn_r1_volcanic_islet(trail_backdrop_container, "StormwreckIsletChain_02", "v4_r1_islet_a.png", ix2, 604.0, Vector2(0.373, 0.360), -15, is_left, Color.WHITE, true, true, islet_hd_mat)
		_spawn_breaking_waves_fx(trail_backdrop_container, "Islet02BreakingWaves", ix2, 598.0, Vector2(440.0, 126.0), -14, 0.8, -1.0 if is_left else 1.0, 1.08)

		_spawn_r1_volcanic_islet(trail_backdrop_container, "StormwreckIsletChain_03", "v4_r1_islet_b.png", ix3, 598.0, Vector2(0.320, 0.307), -15, not is_left, Color.WHITE, true, true, islet_hd_mat)
		_spawn_breaking_waves_fx(trail_backdrop_container, "Islet03BreakingWaves", ix3, 592.0, Vector2(360.0, 118.0), -14, 2.7, 1.0 if is_left else -1.0, 1.04)

		_spawn_r1_volcanic_islet(trail_backdrop_container, "StormwreckIsletChain_05", "v4_r1_islet_c.png", ix5, 610.0, Vector2(0.347, 0.333), -15, false, Color.WHITE, true, true, islet_hd_mat)
		_spawn_breaking_waves_fx(trail_backdrop_container, "Islet05BreakingWaves", ix5, 604.0, Vector2(400.0, 114.0), -14, 4.9, -1.0 if is_left else 1.0, 1.06)

		_spawn_r1_volcanic_islet(mid_landscape_container, "StormwreckIsletChain_04", "v3_far_seastacks.png", r1_x.call(3.22), 478.0, Vector2(0.30, 0.26), -14, is_left, islet_tint_mid, false, false, mid_islet_atmo_mat)

		# Ancient Clyssavar approach bone spire grounded firmly onto a real sculpted 3D volcanic basalt reef + breaking waves!
		var reef_base_x: float = r1_x.call(3.36)
		var reef_base_y := 628.0
		var reef_base_sc := Vector2(0.305, 0.291)
		var app_reef := _spawn_v4_grounded(props_container, "v4_r1_islet_c.png", reef_base_x, reef_base_y, 0.08, reef_base_sc, 3, islet_hd_mat, true, Color.WHITE)
		if app_reef != null:
			app_reef.name = "PecioApproachReefBase"
			spawn_anchored_water_reflection(props_container, "PecioApproachReefBase_Refl", "v4_r1_islet_c.png", true, reef_base_x, reef_base_y, 0.08, reef_base_sc, 1, true, -1.0, 0.40, Color(0.84, 0.90, 0.95, 0.62), 36.0, 0.72)
		var app_bones_x := reef_base_x + 4.0
		var app_bones_y := 618.0
		var app_bones_sc := Vector2(0.37, 0.32)
		var app_bones := _spawn_v4_grounded(props_container, "v4_pecio_approach_bones.png", app_bones_x, app_bones_y, 0.14, app_bones_sc, 4, app_bone_mat, false, Color.WHITE)
		if app_bones != null:
			app_bones.name = "PecioApproachDragonBones"
			spawn_anchored_water_reflection(props_container, "PecioApproachDragonBones_Refl", "v4_pecio_approach_bones.png", true, app_bones_x, app_bones_y, 0.14, app_bones_sc, 2, false, -1.0, 0.38, Color(0.88, 0.93, 0.97, 0.62), 36.0, 0.70)
		_spawn_breaking_waves_fx(props_container, "PecioApproachBreakingWaves", reef_base_x, 622.0, Vector2(390.0, 122.0), 5, 6.2, -1.0 if is_left else 1.0, 1.12)
	elif seg.id == "R1.4":
		# Pixel-exact Z-stacked real 3D->2D Perspective Pecio composition aligned to pecio_south (km 3.74)!
		# Monumental 0.88x scale preserving exact canonical orientation (stern/skull left, mast/crow's-nest center, bow right)!
		var n_state := String(persistence.pecio_state.get("narrative_state", "undiscovered"))
		var wx: float = r1_x.call(3.74)
		var wy := 556.0
		var wsc := Vector2(0.88, 0.88)

		var pecio_reef_mat := _make_pecio_hd2d_mat(0, 0.95)
		var pecio_hull_mat := _make_pecio_hd2d_mat(1, 0.88) if n_state != "curse_broken_mist" else null
		var pecio_bone_mat := _make_pecio_hd2d_mat(2, 0.93)

		var reefs_refl_info := spawn_anchored_water_reflection(
			props_container,
			"PecioReefsReflection",
			"v4_pecio_reefs.png",
			true,
			wx,
			wy,
			0.06,
			wsc,
			-1,
			false,
			384.0,
			0.34,
			Color(0.84, 0.90, 0.95, 0.64),
			34.0,
			0.72
		)
		var bones_refl_info := spawn_anchored_water_reflection(
			props_container,
			"PecioBonesReflection",
			"v4_pecio_bones.png",
			true,
			wx,
			wy,
			0.06,
			wsc,
			0,
			false,
			378.0,
			0.38,
			Color(0.90, 0.94, 0.98, 0.68),
			34.0,
			0.74
		)

		var pfoam := _spawn_v4_grounded(props_container, "v4_pecio_water_foam.png", wx, wy, 0.06, wsc, 1, shore_foam_mat, false, Color.WHITE)
		if pfoam != null:
			pfoam.name = "PecioWaterFoamSprite"
			pfoam.set_meta("env_motion_class", "dynamic")

		var reefs := _spawn_v4_grounded(props_container, "v4_pecio_reefs.png", wx, wy, 0.06, wsc, 2, pecio_reef_mat, false, Color.WHITE)
		if reefs != null:
			reefs.name = "PecioReefsSprite"

		var bones_back := _spawn_v4_grounded(props_container, "v4_pecio_bones_back.png", wx, wy, 0.06, wsc, 3, pecio_bone_mat, false, Color.WHITE)
		if bones_back != null:
			bones_back.name = "PecioDragonBonesBackSprite"

		var refl: Sprite2D = null
		var refl_info: Dictionary = {}
		var wreck: Sprite2D = null
		if n_state != "vanished_forever":
			var wreck_tex_name := "v4_pecio_ship_ghost.png" if n_state == "curse_broken_mist" else "v4_pecio_ship.png"
			refl_info = spawn_anchored_water_reflection(
				props_container,
				"CompassRoseWreckReflection",
				wreck_tex_name,
				true,
				wx,
				wy,
				0.06,
				wsc,
				0,
				false,
				356.0,
				0.46,
				Color(0.94, 0.97, 1.0, 0.78),
				32.0,
				0.80
			)
			refl = refl_info.get("node")
			wreck = _spawn_v4_grounded(props_container, wreck_tex_name, wx, wy, 0.06, wsc, 5, pecio_hull_mat, false, Color.WHITE)
			if wreck != null:
				wreck.name = "CompassRoseWreckSprite"

		# Subtle drifting sea mist sandwiched between wrecked hull (z=5) and front dragon skull (z=7) — preserves B4-07!
		var pmist_sh := _load_shader("travel_retiro_mist_veil.gdshader")
		if pmist_sh != null:
			_pecio_mist_mat = ShaderMaterial.new()
			_pecio_mist_mat.shader = pmist_sh
			_pecio_mist_mat.set_shader_parameter("mode", 0)
			_pecio_mist_mat.set_shader_parameter("tint_color", Color("#b4ced8"))
			_pecio_mist_mat.set_shader_parameter("opacity", 0.16)
			_pecio_mist_mat.set_shader_parameter("speed", 0.36)
			_pecio_mist_mat.set_shader_parameter("seed_offset", 9.4)
			var pmist_rect := ColorRect.new()
			pmist_rect.name = "PecioReefMistLow"
			pmist_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pmist_rect.color = Color.WHITE
			pmist_rect.material = _pecio_mist_mat
			pmist_rect.z_index = 6
			pmist_rect.size = Vector2(1240.0, 126.0)
			pmist_rect.position = Vector2(wx - 620.0, wy - 88.0)
			props_container.add_child(pmist_rect)

			# Low creeping sea-surface mist ribbon in front of reefs & dragon ribs (active strongly in FOG weather!)
			_pecio_mist_front_mat = ShaderMaterial.new()
			_pecio_mist_front_mat.shader = pmist_sh
			_pecio_mist_front_mat.set_shader_parameter("mode", 0)
			_pecio_mist_front_mat.set_shader_parameter("tint_color", Color("#c6dce4"))
			_pecio_mist_front_mat.set_shader_parameter("opacity", 0.0)
			_pecio_mist_front_mat.set_shader_parameter("speed", 0.48)
			_pecio_mist_front_mat.set_shader_parameter("seed_offset", 17.2)
			var pmist_front := ColorRect.new()
			pmist_front.name = "PecioWaterlineMistFront"
			pmist_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pmist_front.color = Color.WHITE
			pmist_front.material = _pecio_mist_front_mat
			pmist_front.z_index = 10
			pmist_front.size = Vector2(1320.0, 108.0)
			pmist_front.position = Vector2(wx - 660.0, wy - 38.0)
			props_container.add_child(pmist_front)

		var bones := _spawn_v4_grounded(props_container, "v4_pecio_bones.png", wx, wy, 0.06, wsc, 7, pecio_bone_mat, false, Color.WHITE)
		if bones != null:
			bones.name = "PecioDragonBonesSprite"

		# Front wave-lap surf foam washing IN FRONT of hull & dragon rib bases (z=8, pixel-locked to wx/wy/wsc!)
		var front_foam := _spawn_v4_grounded(props_container, "v4_pecio_water_foam.png", wx, wy, 0.06, wsc, 8, shore_foam_mat, false, Color(0.96, 0.99, 1.0, 0.72))
		if front_foam != null:
			front_foam.name = "PecioFrontWaterlineFoam"
			front_foam.set_meta("env_motion_class", "dynamic")

		var pecio_sprites: Array[Sprite2D] = []
		for sp in [pfoam, reefs, bones_back, wreck, bones]:
			if sp != null:
				pecio_sprites.append(sp)
		var pecio_foams: Array[Dictionary] = []
		if front_foam != null:
			pecio_foams.append({"node": front_foam, "y_offset": 0.0})
		var pecio_refls: Array[Dictionary] = []
		for rinfo in [reefs_refl_info, bones_refl_info, refl_info]:
			var rn = rinfo.get("node")
			if rn is Sprite2D:
				pecio_refls.append({
					"node": rn,
					"wl_world_off": float(rinfo["wl_world_off"]),
					"refl_sy": float(rinfo["refl_sy"]),
				})
		# Organic breaking-wave surf & crashing sea-spray hugging SternReef, Center Hull/Ribs & BowReef (z=9, scaled for 0.88x wreck!)
		_spawn_breaking_waves_fx(props_container, "PecioSternReefBreakingWaves",  wx - 386.0, wy - 6.0,  Vector2(450.0, 134.0), 9, 1.4, -1.0, 1.12)
		_spawn_breaking_waves_fx(props_container, "PecioCenterRibsBreakingWaves", wx -  16.0, wy - 16.0, Vector2(470.0, 96.0),  9, 5.1, -0.4, 0.84)
		_spawn_breaking_waves_fx(props_container, "PecioBowReefBreakingWaves",    wx + 368.0, wy - 22.0, Vector2(400.0, 126.0), 9, 3.8,  1.0, 1.08)

		_maritime_landmarks["pecio_south"] = {
			"anchor_x": wx,
			"sprites": pecio_sprites,
			"foam_sprites": pecio_foams,
			"reflections": pecio_refls,
		}

func update_maritime_25d_projections(nav: Variant, boat_world_x: float) -> void:
	## CORRECCIÓN 01: Enforces strict geometric stability for the continuous coastline and all
	## registered maritime landmarks (Retiro, Campamento Playa, Pecio, Pleamar):
	##  - ZERO artificial landmark scaling during lateral sailing or fixed-camera approach.
	##  - Continuous coastal strip remains locked at 1.0x (never distorted independently!).
	##  - Ocean forward perspective shift follows ONLY the restrained Phase-2 camera dolly (never Phase-1 fixed camera).
	if nav == null or not boat_mode:
		return
	var cam_mods: Dictionary = nav.compute_camera_depth_modifiers() if nav.has_method("compute_camera_depth_modifiers") else {}
	_maritime_depth_ratio = float(cam_mods.get("dolly_t", 0.0)) * 0.22
	_maritime_heading_deg = nav.heading_deg
	if _coastal_strip != null and is_instance_valid(_coastal_strip) and _coastal_strip.has_method("apply_depth_transform"):
		_coastal_strip.call("apply_depth_transform", boat_world_x, 1.0, 608.0)
	for dest_id in _maritime_landmarks.keys():
		var entry: Dictionary = _maritime_landmarks[dest_id]
		var proj: Dictionary = nav.compute_landmark_projection(String(dest_id), boat_world_x)
		var sc := float(proj.get("scale", 1.0))
		var ay := float(proj.get("anchor_y", 608.0))
		var mist_f := float(proj.get("mist_factor", 0.0))
		var optic_t := float(proj.get("optic_t", 0.0))
		var ax := float(entry.get("anchor_x", proj.get("world_x", 0.0)))
		# Opaque atmospheric perspective ONLY (contrast/value tint toward coastal haze; alpha STRICTLY 1.0!)
		var haze_w := clampf(mist_f * (1.0 - optic_t * 0.70) * 0.28, 0.0, 0.22)
		var opaque_tint := Color.WHITE.lerp(Color(0.80, 0.87, 0.93, 1.0), haze_w)
		opaque_tint.a = 1.0
		if bool(entry.get("uses_depth_rig", false)):
			_retiro_rig_anchor_x = ax
			_retiro_rig_anchor_y = ay
			_retiro_rig_scale = sc
			_retiro_rig_tint = opaque_tint
			_update_retiro_depth_rig()
			continue
		var sprites: Array = entry.get("sprites", [])
		for sp_any in sprites:
			if sp_any is Sprite2D and is_instance_valid(sp_any):
				var sp := sp_any as Sprite2D
				sp.position = Vector2(ax, ay)
				if sp != pleamar:
					sp.scale = Vector2(sc, sc)
				sp.modulate = opaque_tint
		var foams: Array = entry.get("foam_sprites", [])
		for fi in foams:
			var fnode = fi.get("node")
			if fnode is Sprite2D and is_instance_valid(fnode):
				var fsp := fnode as Sprite2D
				fsp.position = Vector2(ax, ay + float(fi.get("y_offset", 3.0)) * sc)
				fsp.scale = Vector2(sc, sc)
		var refls: Array = entry.get("reflections", [])
		for ri in refls:
			var rnode = ri.get("node")
			if rnode is Sprite2D and is_instance_valid(rnode):
				var rsp := rnode as Sprite2D
				if ri.has("wl_world_off"):
					rsp.position = Vector2(ax, ay + float(ri["wl_world_off"]) * sc)
					rsp.scale = Vector2(sc, sc * absf(float(ri.get("refl_sy", 0.42))))
				else:
					rsp.position = Vector2(ax, ay + float(ri.get("y_offset_mult", 120.0)) * sc)
					rsp.scale = Vector2(sc, sc * float(ri.get("scale_y_mult", -0.40)))

func _update_retiro_depth_rig() -> void:
	## CORRECCIÓN 03 (Pass 3 — HD-2D Living Diorama): Camera-driven 12-speed bounded horizontal & vertical
	## spatial parallax + Steep 3D POM on D1..D4 + D6 ground-plane row parallax + D7 defocused bokeh framing!
	## At cam_x == retiro_x (cam_y == 450, approach_t == 0) all 6 core planes register exact 0.00px & 0.82x scale!
	if _retiro_depth_rig.is_empty():
		return
	var raw_dx := _last_cam_x - _retiro_rig_anchor_x
	var eff_dx := tanh(raw_dx / 760.0) * 760.0
	var dy_cam := clampf(_last_cam_y - 450.0, -90.0, 90.0)
	var approach_t := clampf(_maritime_depth_ratio / 0.22, 0.0, 1.0)
	var cam_parallax_uv := clampf((eff_dx / 760.0) * 0.026, -0.030, 0.030)
	var cam_parallax_y := clampf((-dy_cam / 90.0) * 0.010 + approach_t * 0.012, -0.018, 0.018)
	var fan_uv := approach_t * 0.024
	if _retiro_depth_mat != null:
		_retiro_depth_mat.set_shader_parameter("cam_parallax_uv", cam_parallax_uv)
		_retiro_depth_mat.set_shader_parameter("cam_parallax_y", cam_parallax_y)
		_retiro_depth_mat.set_shader_parameter("approach_fan", fan_uv)
		_retiro_depth_mat.set_shader_parameter("darkness", _last_darkness)
	if _retiro_emissive_depth_mat != null:
		_retiro_emissive_depth_mat.set_shader_parameter("cam_parallax_uv", cam_parallax_uv)
		_retiro_emissive_depth_mat.set_shader_parameter("cam_parallax_y", cam_parallax_y)
		_retiro_emissive_depth_mat.set_shader_parameter("approach_fan", fan_uv)
	for aitem in _retiro_atmo_mats:
		var pm := float(aitem.get("par_mult", 0.0))
		if pm <= 0.001:
			continue
		var amat: ShaderMaterial = aitem["mat"]
		if amat != null:
			amat.set_shader_parameter("cam_parallax_uv", cam_parallax_uv * pm)
			amat.set_shader_parameter("cam_parallax_y", cam_parallax_y * pm * 0.75)
			amat.set_shader_parameter("approach_fan", fan_uv * pm * 0.55)
	for ritem in _retiro_refl_entries:
		var pm_r := float(ritem.get("par_mult", 0.0))
		if pm_r <= 0.001:
			continue
		var rmat: ShaderMaterial = ritem["mat"]
		if rmat != null:
			rmat.set_shader_parameter("cam_parallax_uv", cam_parallax_uv * pm_r)
			rmat.set_shader_parameter("approach_fan", fan_uv * pm_r)
	if _retiro_emissive_refl_mat != null:
		_retiro_emissive_refl_mat.set_shader_parameter("cam_parallax_uv", cam_parallax_uv)
		_retiro_emissive_refl_mat.set_shader_parameter("approach_fan", fan_uv)
	var d6_y_uv := clampf((eff_dx / 760.0) * 0.011, -0.013, 0.013)
	var d6_fan := approach_t * 0.014
	for d6m in [_retiro_d6_mat, _retiro_d6_foam_mat]:
		if d6m != null:
			d6m.set_shader_parameter("y_parallax_uv", d6_y_uv)
			d6m.set_shader_parameter("approach_fan", d6_fan)

	var sc := _retiro_rig_scale
	var base_y := _retiro_rig_anchor_y + 12.0
	for item in _retiro_depth_rig:
		var node = item.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var scroll_eff := float(item.get("scroll_eff", 1.0))
		var dx_layer := eff_dx * (1.0 - scroll_eff)
		var dy_layer := dy_cam * (1.0 - scroll_eff) * 0.36 + approach_t * (1.0 - scroll_eff) * -12.0
		if bool(item.get("is_rect", false)):
			var cr := node as ColorRect
			if cr != null:
				var bsize: Vector2 = item.get("base_size", Vector2(200.0, 80.0))
				var x_off := float(item.get("x_offset", 0.0))
				var y_off_r := float(item.get("y_offset", 0.0))
				cr.size = bsize * sc
				cr.position = Vector2(_retiro_rig_anchor_x + dx_layer + x_off * sc - cr.size.x * 0.5, base_y + dy_layer + y_off_r * sc - cr.size.y * 0.5)
			continue
		if not (node is Sprite2D):
			continue
		var sp := node as Sprite2D
		if bool(item.get("is_fg", false)):
			var xw := float(item.get("x_off_world", 0.0))
			var ya := float(item.get("y_abs", 910.0))
			var bsc: Vector2 = item.get("base_sc", Vector2.ONE)
			sp.position = Vector2(_retiro_rig_anchor_x + xw + dx_layer, ya + dy_layer * 0.65)
			sp.scale = bsc
			continue
		if bool(item.get("is_refl", false)):
			var refl_sy := float(item.get("refl_sy", 0.36))
			var wl_px := float(item.get("wl_px", 318.0))
			var tex_h := float(item.get("tex_h", 358.0))
			sp.position = Vector2(_retiro_rig_anchor_x + dx_layer, base_y + dy_layer - (tex_h - wl_px) * sc)
			sp.scale = Vector2(sc, sc * refl_sy)
			continue
		var y_off := float(item.get("y_offset", 0.0))
		var is_foam := bool(item.get("is_foam", false))
		var tint_bias: Color = item.get("tint_bias", Color.WHITE)
		# +12px waterline seating compensates the shared-union bottom margin so cliffs, beach, pier & rocks sit directly on live ocean!
		sp.position = Vector2(_retiro_rig_anchor_x + dx_layer, base_y + dy_layer + y_off * sc)
		sp.scale = Vector2(sc, sc)
		if not is_foam:
			sp.modulate = Color(
				_retiro_rig_tint.r * tint_bias.r,
				_retiro_rig_tint.g * tint_bias.g,
				_retiro_rig_tint.b * tint_bias.b,
				1.0
			)

func _place_grounded_tree(world_x: float, tex_name: String, sc: float, z_idx: int, flip_h: bool = false, y_bias: float = -24.0) -> Sprite2D:
	var gy := sample_ground_y(world_x) + y_bias
	# Trail-side trees live on trail_backdrop_container (scroll_scale 1.0) so roots, nearby rocks & ground shadows stay 100% locked!
	var sp := _spawn_v3_grounded(trail_backdrop_container, tex_name, world_x, gy, 0.05, Vector2(sc, sc), z_idx, foliage_mat, flip_h)
	if not boat_mode and sp != null:
		# Register canopy shade zone + directional projected shadow on the trail surface
		_shade_zones.append({
			"x": world_x,
			"half_w": sc * 135.0,
			"strength": clampf(sc * 0.62, 0.35, 0.70),
		})
		var sh := Sprite2D.new()
		sh.texture = _get_trail_shadow_tex()
		sh.position = Vector2(world_x, sample_ground_y(world_x) + 4.0)
		var base_sx := sc * 2.15
		sh.scale = Vector2(base_sx, sc * 0.92)
		sh.z_index = -3
		walk_path_container.add_child(sh)
		_trail_shadows.append({
			"node": sh,
			"base_x": world_x,
			"base_y": sample_ground_y(world_x) + 4.0,
			"base_sx": base_sx,
		})
	return sp

func _place_grounded_rock(world_x: float, tex_name: String, sc: float, z_idx: int, flip_h: bool = false, y_bias: float = -16.0, container: Node2D = null) -> Sprite2D:
	var gy := sample_ground_y(world_x) + y_bias
	var target := container if container != null else props_container
	return _spawn_v3_grounded(target, tex_name, world_x, gy, 0.10, Vector2(sc, sc), z_idx, null, flip_h)

func _place_grounded_flora(world_x: float, tex_name: String, sc: float, z_idx: int, flip_h: bool = false, y_bias: float = -14.0) -> Sprite2D:
	var gy := sample_ground_y(world_x) + y_bias
	# Guard against rigid textures mistakenly routed through flora helper
	var mat_use: Material = shrub_foliage_mat if _classify_motion_asset(tex_name) == "flexible_shrub" else null
	return _spawn_v3_grounded(props_container, tex_name, world_x, gy, 0.10, Vector2(sc, sc), z_idx, mat_use, flip_h)

func get_walkable_lane_bounds(world_x: float) -> Vector2:
	# Returns Vector2(min_lane_y, max_lane_y) relative to sample_ground_y(world_x)
	if boat_mode:
		return Vector2(-4.0, 4.0)
	var slope := absf(sample_ground_slope(world_x))
	if slope > 0.10:
		# Narrower cliffside stairways (e.g. P1.4 60m stairs) keep actors cleanly within stone steps
		return Vector2(-12.0, 14.0)
	return Vector2(-22.0, 24.0)

func audit_environmental_motion() -> Dictionary:
	var counts := {
		"rigid": 0,
		"flexible_tree": 0,
		"flexible_shrub": 0,
		"dynamic": 0,
		"rigid_with_wind_shader": 0,
		"trail_trees_on_1x_plane": 0,
		"trail_trees_off_plane": 0,
		"rigid_positions": {},
	}
	for container in [mid_landscape_container, cliffs_trees_container, trail_backdrop_container, walk_path_container, props_container, foreground_container]:
		if container == null:
			continue
		var pnode := container.get_parent() as Parallax2D
		var sx := pnode.scroll_scale.x if pnode != null else 1.0
		for ch in container.get_children():
			if not (ch is Sprite2D):
				continue
			var sp := ch as Sprite2D
			var cls := String(sp.get_meta("env_motion_class", "rigid"))
			if counts.has(cls):
				counts[cls] = int(counts[cls]) + 1
			var has_wind := (sp.material == foliage_mat or sp.material == shrub_foliage_mat)
			if cls == "rigid":
				if has_wind:
					counts["rigid_with_wind_shader"] = int(counts["rigid_with_wind_shader"]) + 1
				var key := "%s@%d" % [String(sp.get_meta("env_tex_name", sp.name)), sp.get_instance_id()]
				counts["rigid_positions"][key] = sp.global_position
			elif cls == "flexible_tree" and container == trail_backdrop_container:
				if is_equal_approx(sx, 1.0):
					counts["trail_trees_on_1x_plane"] = int(counts["trail_trees_on_1x_plane"]) + 1
				else:
					counts["trail_trees_off_plane"] = int(counts["trail_trees_off_plane"]) + 1
	return counts

# ==============================================================================
# DYNAMIC SKY / CLOUDS / OCEAN / ARTISTIC 2D LIGHTING & WEATHER VFX (BLOQUE 3)
# ==============================================================================
func _compute_phase_lighting(hour: float, grad: Dictionary) -> Dictionary:
	# Continuous hour-interpolated artistic lighting (Dawn, Morning, Noon, Afternoon, Sunset, Dusk, Night).
	# Purely visual/cinematic — never modifies D&D 5e mechanical vision rules.
	var day_zen: Color = grad["zenith_day"]
	var day_mid: Color = grad.get("mid_day", day_zen.lerp(grad["horizon_day"], 0.48))
	var day_hor: Color = grad["horizon_day"]
	var day_tint: Color = grad["tint_day"]

	var h := fposmod(hour, 24.0)
	var zen := day_zen
	var mid_sky := day_mid
	var hor := day_hor
	var sun_col := Color("#fff3d4")
	var rim_col := Color("#fff0cc")
	var env_tint := day_tint
	var cel_uv := Vector2(0.52, 0.24)
	var light_dir_x := 0.0
	var warm_graze := 0.0
	var rim_base := 0.12
	var stars := 0.0
	var ray_col := Color("#ffe9b8")
	var ray_base := 0.14

	if h >= 5.0 and h < 7.5:
		# DAWN: progressive night -> warm grazing sunrise with cool shadow contrast
		var t := clampf((h - 5.0) / 2.5, 0.0, 1.0)
		var dawn_peak := sin(t * PI)
		zen = Color("#0c1428").lerp(Color("#2a3b6e"), clampf(t * 1.2, 0.0, 1.0)).lerp(day_zen, smoothstep(0.62, 1.0, t))
		mid_sky = Color("#1b2a46").lerp(Color("#c4727e"), dawn_peak * 0.85).lerp(day_mid, smoothstep(0.55, 1.0, t))
		hor = Color("#2e4466").lerp(Color("#f8ba7c"), clampf(t * 1.45, 0.0, 1.0)).lerp(day_hor, smoothstep(0.70, 1.0, t))
		sun_col = Color("#ffbe72").lerp(Color("#ffe8b0"), t)
		rim_col = Color("#ffbd78")
		env_tint = Color("#6c80a8").lerp(Color("#ffd4a8"), clampf(t * 1.25, 0.0, 1.0)).lerp(day_tint, smoothstep(0.75, 1.0, t))
		cel_uv = Vector2(lerpf(0.20, 0.34, t), lerpf(0.84, 0.56, t))
		light_dir_x = lerpf(0.92, 0.58, t)
		warm_graze = lerpf(0.45, 0.92, dawn_peak)
		rim_base = lerpf(0.38, 0.78, dawn_peak)
		stars = lerpf(0.68, 0.0, clampf(t * 1.35, 0.0, 1.0))
		ray_col = Color("#ffc882")
		ray_base = 0.34 * dawn_peak + 0.08
	elif h >= 7.5 and h < 11.5:
		# MORNING: crisp clear rising sunlight, fresh sky, gentle angled shadows
		var t := clampf((h - 7.5) / 4.0, 0.0, 1.0)
		zen = day_zen.lerp(Color("#1f5388"), 0.25 * (1.0 - t))
		mid_sky = day_mid.lerp(Color("#7eb2d0"), 0.22 * (1.0 - t))
		hor = day_hor.lerp(Color("#f2e4ca"), 0.28 * (1.0 - t))
		sun_col = Color("#ffecc0").lerp(Color("#fff8e4"), t)
		rim_col = Color("#fff2cc")
		env_tint = day_tint.lerp(Color("#fff4df"), 0.22 * (1.0 - t))
		cel_uv = Vector2(lerpf(0.34, 0.48, t), lerpf(0.56, 0.24, t))
		light_dir_x = lerpf(0.58, 0.12, t)
		warm_graze = lerpf(0.32, 0.04, t)
		rim_base = lerpf(0.36, 0.10, t)
		ray_col = Color("#fff1c8")
		ray_base = lerpf(0.20, 0.11, t)
	elif h >= 11.5 and h < 15.5:
		# NOON: clean high natural daylight, strong surface readability, compact shadows
		var t := clampf((h - 11.5) / 4.0, 0.0, 1.0)
		sun_col = Color("#fff9e8")
		rim_col = Color("#fff8e4")
		cel_uv = Vector2(lerpf(0.48, 0.60, t), lerpf(0.24, 0.34, t))
		light_dir_x = lerpf(0.12, -0.32, t)
		warm_graze = 0.02
		rim_base = 0.08
		ray_col = Color("#fff5d8")
		ray_base = 0.10
	elif h >= 15.5 and h < 18.2:
		# AFTERNOON: lateral golden warmth, lengthening shadows, richer ocean glint
		var t := clampf((h - 15.5) / 2.7, 0.0, 1.0)
		zen = day_zen.lerp(Color("#253764"), t * 0.55)
		mid_sky = day_mid.lerp(Color("#c47c68"), t * 0.62)
		hor = day_hor.lerp(Color("#f6b274"), t * 0.78)
		sun_col = Color("#fff2c8").lerp(Color("#ffb86c"), t)
		rim_col = Color("#ffc47e")
		env_tint = day_tint.lerp(Color("#ffd29c"), t * 0.46)
		cel_uv = Vector2(lerpf(0.60, 0.74, t), lerpf(0.34, 0.64, t))
		light_dir_x = lerpf(-0.32, -0.78, t)
		warm_graze = lerpf(0.08, 0.72, t)
		rim_base = lerpf(0.16, 0.62, t)
		ray_col = Color("#ffc97e")
		ray_base = lerpf(0.13, 0.25, t)
	elif h >= 18.2 and h < 20.4:
		# SUNSET -> DUSK: dramatic golden-crimson backlight, silhouettes, warm water path
		var t := clampf((h - 18.2) / 2.2, 0.0, 1.0)
		zen = Color("#242952").lerp(Color("#121530"), t)
		mid_sky = Color("#be5a5a").lerp(Color("#663354"), t)
		hor = Color("#f4884c").lerp(Color("#a84c4e"), t)
		sun_col = Color("#ff9848").lerp(Color("#e86c4e"), t)
		rim_col = Color("#ff9a52")
		env_tint = Color("#ffb87e").lerp(Color("#8c6884"), t)
		cel_uv = Vector2(lerpf(0.74, 0.82, t), lerpf(0.64, 0.88, t))
		light_dir_x = lerpf(-0.78, -0.92, t)
		warm_graze = lerpf(0.95, 0.35, t)
		rim_base = lerpf(0.86, 0.36, t)
		stars = smoothstep(0.45, 1.0, t) * 0.48
		ray_col = Color("#ff9e5a")
		ray_base = lerpf(0.24, 0.04, t)
	elif h >= 20.4 and h < 21.5:
		# TWILIGHT TRANSITION INTO NIGHT
		var t := clampf((h - 20.4) / 1.1, 0.0, 1.0)
		zen = Color("#121530").lerp(Color("#060c1a"), t)
		mid_sky = Color("#663354").lerp(Color("#0f1e38"), t)
		hor = Color("#a84c4e").lerp(Color("#1d3354"), t)
		sun_col = Color("#e86c4e").lerp(Color("#cce0ff"), t)
		rim_col = Color("#a8c8f4")
		env_tint = Color("#8c6884").lerp(Color("#4f6c9c"), t)
		cel_uv = Vector2(0.74, lerpf(0.66, 0.59, t))
		light_dir_x = -0.38
		warm_graze = lerpf(0.25, 0.0, t)
		rim_base = lerpf(0.22, 0.28, t)
		stars = lerpf(0.48, 0.96, t)
		ray_col = Color("#98b8e8")
		ray_base = 0.02
	else:
		# AUTHENTIC NIGHT: deep marine indigo sky, crisp stars, visible moon in upper-right sky, dark silhouettes
		zen = Color("#060c1a")
		mid_sky = Color("#0e1d36")
		hor = Color("#1c3152")
		sun_col = Color("#dcebff")
		rim_col = Color("#9ec0f2")
		env_tint = Color("#4c6998")
		cel_uv = Vector2(0.74, 0.59)
		light_dir_x = -0.38
		warm_graze = 0.0
		rim_base = 0.28
		stars = 0.98
		ray_col = Color("#88a8dc")
		ray_base = 0.0

	return {
		"zen": zen,
		"mid": mid_sky,
		"hor": hor,
		"sun_col": sun_col,
		"rim_col": rim_col,
		"env_tint": env_tint,
		"cel_uv": cel_uv,
		"light_dir_x": light_dir_x,
		"warm_graze": warm_graze,
		"rim_base": rim_base,
		"stars": stars,
		"ray_col": ray_col,
		"ray_base": ray_base,
	}

static func _lerp_biome_gradient(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var w := clampf(t, 0.0, 1.0)
	return {
		"zenith_day": (a["zenith_day"] as Color).lerp(b["zenith_day"] as Color, w),
		"mid_day": (a["mid_day"] as Color).lerp(b["mid_day"] as Color, w),
		"horizon_day": (a["horizon_day"] as Color).lerp(b["horizon_day"] as Color, w),
		"water_shallow": (a["water_shallow"] as Color).lerp(b["water_shallow"] as Color, w),
		"water_mid": (a["water_mid"] as Color).lerp(b["water_mid"] as Color, w),
		"water_deep": (a["water_deep"] as Color).lerp(b["water_deep"] as Color, w),
		"tint_day": (a["tint_day"] as Color).lerp(b["tint_day"] as Color, w),
	}

func _sample_continuous_biome_atmosphere(cam_world_x: float, seg: TravelSegment) -> Dictionary:
	var biome_id := seg.biome_id if seg else "retiro_cliffs"
	if boat_mode and active_route_id == "P3" and active_route != null:
		# El mismo punto tiene el mismo color tanto al salir como al regresar.
		var distance := active_route.world_x_to_km(cam_world_x, active_px_per_km)
		var bounds := active_route.get_segment_outbound_range("P3.3")
		var harbour := 1.0 - smoothstep(0.6, 1.95, distance)
		var springs := smoothstep(bounds.x - 0.65, bounds.x + 0.65, distance)
		var caves := smoothstep(bounds.y - 0.7, bounds.y + 0.7, distance)
		var sea := _lerp_biome_gradient(BIOME_GRADIENTS.open_sea, BIOME_GRADIENTS.hot_springs, springs * 0.54)
		return {
			"grad": _lerp_biome_gradient(sea, BIOME_GRADIENTS.pleamar_cavern, caves),
			"seg_mist": lerpf(lerpf(0.14 - 0.06 * harbour, 0.20, springs), 0.26, caves),
			"open_sea": 0.0, "cool_maritime": 0.25, "harbor_soft_w": harbour,
			"iridescence": lerpf(springs * 0.35, 0.78, caves), "tidal": caves,
		}
	if not boat_mode or active_route_id != "R1":
		return {
			"grad": BIOME_GRADIENTS.get(biome_id, BIOME_GRADIENTS["retiro_cliffs"]),
			"seg_mist": seg.mist_density if seg != null else 0.08,
			"open_sea": 0.0,
			"cool_maritime": 0.25 if boat_mode else 0.0,
			"harbor_soft_w": 1.0 if (boat_mode and seg != null and seg.id == "P3.1") else 0.0,
		}
	# Continuous distance-driven maritime atmosphere along R1 (respects outbound_screen_dir = -1 -> Retiro km=0.22, Pecio km=3.74!)
	var km := (active_route.total_km - cam_world_x / maxf(1.0, active_px_per_km)) if (active_route != null and active_route.outbound_screen_dir < 0) else (cam_world_x / maxf(1.0, active_px_per_km))
	km = clampf(km, -0.5, 4.5)
	var t_open := smoothstep(0.35, 1.55, km)
	var t_wreck := smoothstep(2.35, 3.55, km)
	var g_coast := _lerp_biome_gradient(BIOME_GRADIENTS["retiro_cliffs"], BIOME_GRADIENTS["open_sea"], t_open)
	var grad := _lerp_biome_gradient(g_coast, BIOME_GRADIENTS["northern_wreck_sea"], t_wreck)
	var seg_mist := lerpf(lerpf(0.10, 0.16, t_open), 0.28, t_wreck)
	var open_sea := smoothstep(2.15, 3.45, km)
	var cool_maritime := lerpf(0.45, 0.88, smoothstep(0.25, 3.10, km))
	var harbor_soft_w := 1.0 - smoothstep(0.35, 1.35, km)
	return {
		"grad": grad,
		"seg_mist": seg_mist,
		"open_sea": open_sea,
		"cool_maritime": cool_maritime,
		"harbor_soft_w": harbor_soft_w,
	}

func update_visuals(dt: float, cam_pos: Vector2, seg: TravelSegment, clock: TravelClock, weather: TravelWeather, tide: TravelTide, presentation: TravelPresentation, is_moving: bool = false) -> Dictionary:
	# Compute optically consistent horizon Y anchored smoothly to camera elevation
	var horizon_offset := -76.0
	if boat_mode:
		horizon_offset = -74.0
	elif seg != null and seg.id == "P1.3":
		horizon_offset = -92.0
	elif seg != null and (seg.biome_id in ["tidal_coves", "hot_springs", "pleamar_cavern"] or seg.id == "P1.4"):
		horizon_offset = -58.0
	if inland:
		var km := cam_pos.x / active_px_per_km
		horizon_offset = -76.0 - 16.0 * smoothstep(4.5, 5.2, km) + 34.0 * smoothstep(7.25, 7.95, km)
	var horizon_y := cam_pos.y + horizon_offset
	if boat_mode:
		horizon_y -= tide.water_height_norm * 10.0
	elif seg != null and seg.tidal_risk:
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
	var atmo_sample := _sample_continuous_biome_atmosphere(cam_pos.x, seg)
	var grad: Dictionary = atmo_sample["grad"]
	var cont_seg_mist: float = float(atmo_sample["seg_mist"])
	var open_sea_exposure: float = float(atmo_sample["open_sea"])
	var cool_maritime_base: float = float(atmo_sample["cool_maritime"])
	var harbor_soft_raw: float = float(atmo_sample["harbor_soft_w"])
	var darkness := clock.get_ambient_darkness()
	_last_darkness = darkness
	_last_fog_density = weather.fog_density
	_last_cam_x = cam_pos.x
	_last_cam_y = cam_pos.y
	if boat_mode and not _retiro_depth_rig.is_empty():
		_update_retiro_depth_rig()
	var phase := clock.get_day_phase()
	var hour_f := clock.get_hour_float()
	var pl := _compute_phase_lighting(hour_f, grad)

	var zen: Color = pl["zen"]
	var mid_sky: Color = pl["mid"]
	var hor: Color = pl["hor"]
	var sun_col: Color = pl["sun_col"]
	var rim_col: Color = pl["rim_col"]
	var env_tint: Color = pl["env_tint"]
	var cel_uv: Vector2 = pl["cel_uv"]
	var light_dir_x: float = float(pl["light_dir_x"])
	var warm_graze: float = float(pl["warm_graze"])
	var rim_base: float = float(pl["rim_base"])
	var stars: float = float(pl["stars"])
	var ray_col: Color = pl["ray_col"]
	var ray_base: float = float(pl["ray_base"])

	var storm_deck := weather.storm_deck
	var is_fog_only := weather.fog_density > 0.25 and weather.rain_amount < 0.12 and storm_deck < 0.15
	var overcast := clampf(weather.intensity * (0.28 if is_fog_only else 0.65) + weather.fog_density * (0.22 if is_fog_only else 0.35) + storm_deck * 0.35, 0.0, 1.0)
	var is_night := (phase == TravelTypes.DayPhase.NIGHT or darkness > 0.65)
	if is_fog_only:
		# EXP01-R2 Fase 7: Luminous coastal marine sea-fog (cool pale mist, NEVER flat dark storm mud!)
		var fog_sky_zen := Color("#16263c") if is_night else Color("#6e8b9c")
		var fog_sky_mid := Color("#1f344e") if is_night else Color("#94aebc")
		var fog_sky_hor := Color("#2a425e") if is_night else Color("#c2d6df")
		var f_mix := clampf(weather.fog_density * 0.85, 0.0, 0.88)
		zen = zen.lerp(fog_sky_zen, f_mix * 0.72)
		mid_sky = mid_sky.lerp(fog_sky_mid, f_mix * 0.78)
		hor = hor.lerp(fog_sky_hor, f_mix * 0.88)
	elif overcast > 0.04:
		var storm_sky := Color("#111a28") if is_night else Color("#3c4b5c")
		zen = zen.lerp(storm_sky * 0.68, overcast * 0.68)
		mid_sky = mid_sky.lerp(storm_sky, overcast * 0.65)
		hor = hor.lerp(storm_sky * 1.24, overcast * 0.56)

	# Contextual rim light ONLY when a directional sun/moon actually pierces the sky (zero artificial aura in storms!)
	var rim_strength := rim_base * clampf(1.0 - maxf(weather.rain_amount * 0.85, overcast * 0.72), 0.0, 1.0)
	warm_graze *= clampf(1.0 - weather.rain_amount * 0.85 - overcast * 0.55, 0.0, 1.0)
	var flash := 0.0 if weather.reduced_effects else weather.storm_flash

	if sky_mat:
		sky_mat.set_shader_parameter("zenith_color", zen)
		sky_mat.set_shader_parameter("mid_sky_color", mid_sky)
		sky_mat.set_shader_parameter("horizon_color", hor)
		sky_mat.set_shader_parameter("sun_color", sun_col)
		sky_mat.set_shader_parameter("celestial_uv", cel_uv)
		sky_mat.set_shader_parameter("celestial_radius", 0.022 if not is_night else 0.019)
		sky_mat.set_shader_parameter("aspect_ratio", 2800.0 / 680.0)
		sky_mat.set_shader_parameter("star_strength", stars * clampf(1.0 - maxf(weather.rain_amount, storm_deck) * 0.94, 0.0, 1.0))
		sky_mat.set_shader_parameter("overcast_amount", overcast)
		sky_mat.set_shader_parameter("storm_deck", storm_deck)
		sky_mat.set_shader_parameter("storm_flash", flash)

	var ws: Color = (grad["water_shallow"] as Color).lerp(Color("#081828"), darkness * 0.90)
	var wm: Color = (grad.get("water_mid", ws.lerp(grad["water_deep"], 0.5)) as Color).lerp(Color("#050f1c"), darkness * 0.92)
	var wd: Color = (grad["water_deep"] as Color).lerp(Color("#020811"), darkness * 0.94)
	if phase == TravelTypes.DayPhase.DAWN:
		ws = ws.lerp(Color("#7a6b6e"), 0.28)
		wm = wm.lerp(Color("#464e64"), 0.26)
	elif phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK]:
		ws = ws.lerp(Color("#7c5350"), 0.36)
		wm = wm.lerp(Color("#3d3048"), 0.34)
	if overcast > 0.25:
		ws = ws.lerp(Color("#2a3b48") if not is_night else Color("#060e18"), overcast * 0.48)
		wm = wm.lerp(Color("#1a2835") if not is_night else Color("#040912"), overcast * 0.52)

	if ocean_mat:
		ocean_mat.set_shader_parameter("shallow_color", ws)
		ocean_mat.set_shader_parameter("mid_sea_color", wm)
		ocean_mat.set_shader_parameter("deep_color", wd)
		ocean_mat.set_shader_parameter("horizon_mist_color", hor)
		ocean_mat.set_shader_parameter("sun_reflect_color", sun_col)
		ocean_mat.set_shader_parameter("sky_top_color", zen.lerp(mid_sky, 0.45))
		ocean_mat.set_shader_parameter("darkness", darkness)
		ocean_mat.set_shader_parameter("warm_graze", warm_graze)
		ocean_mat.set_shader_parameter("choppiness", weather.get_wave_choppiness() + 0.24 * float(atmo_sample.get("tidal", 1.0 if seg and seg.tidal_risk else 0.0)))
		ocean_mat.set_shader_parameter("tide_height", tide.water_height_norm)
		ocean_mat.set_shader_parameter("sun_glint", clampf((1.12 if phase in [TravelTypes.DayPhase.DAWN, TravelTypes.DayPhase.SUNSET] else 0.92) - weather.rain_amount * 0.75 - darkness * 0.38, 0.14, 1.25))
		ocean_mat.set_shader_parameter("pleamar_iridescence", atmo_sample.get("iridescence", 0.78 if (seg and seg.id in ["P2.4", "P1.4"]) else (0.35 if seg and seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID else 0.0)))
		ocean_mat.set_shader_parameter("horizon_sun_x", cel_uv.x)
		ocean_mat.set_shader_parameter("world_scroll_x", cam_pos.x)
		ocean_mat.set_shader_parameter("mist_amount", clampf(weather.fog_density + cont_seg_mist, 0.12, 0.85))
		ocean_mat.set_shader_parameter("shore_foam_amount", 0.0 if boat_mode else (0.55 if (seg and seg.tidal_risk) else 0.15))
		ocean_mat.set_shader_parameter("storm_flash", flash)
		ocean_mat.set_shader_parameter("depth_ratio", _maritime_depth_ratio if boat_mode else 0.0)
		ocean_mat.set_shader_parameter("open_sea_exposure", open_sea_exposure)
	if shore_foam_mat:
		shore_foam_mat.set_shader_parameter("choppiness", weather.get_wave_choppiness())
		shore_foam_mat.set_shader_parameter("darkness", darkness)
		shore_foam_mat.set_shader_parameter("tint_color", env_tint)
	var r_wave_gen := 0.0075 + weather.get_wave_choppiness() * 0.011
	var r_tint_gen := Color(wm.r, wm.g, wm.b, lerpf(0.68, 0.40, darkness))
	if reflection_mat:
		reflection_mat.set_shader_parameter("water_tint", r_tint_gen)
		reflection_mat.set_shader_parameter("wave_amp", r_wave_gen)
		reflection_mat.set_shader_parameter("darkness", darkness)
	for ar in _anchored_refl_mats:
		var amat_r: ShaderMaterial = ar["mat"]
		if amat_r != null:
			amat_r.set_shader_parameter("water_tint", r_tint_gen)
			amat_r.set_shader_parameter("wave_amp", r_wave_gen)
			amat_r.set_shader_parameter("darkness", darkness)
	var horizon_uv_live := clampf((horizon_y - (cam_pos.y - VIEWPORT_H * 0.5)) / VIEWPORT_H, 0.25, 0.68)
	if cloud_mat:
		cloud_mat.set_shader_parameter("rim_color", sun_col)
		cloud_mat.set_shader_parameter("horizon_color", hor)
		cloud_mat.set_shader_parameter("rim_strength", clampf(0.42 + warm_graze * 0.45, 0.14, 0.96))
		cloud_mat.set_shader_parameter("sun_dir_x", light_dir_x)
		cloud_mat.set_shader_parameter("darkness", darkness)
		cloud_mat.set_shader_parameter("cool_maritime_mix", cool_maritime_base * clampf(1.0 - warm_graze * 1.35, 0.0, 1.0))
		cloud_mat.set_shader_parameter("horizon_uv_y", horizon_uv_live)
	if mid_islet_atmo_mat:
		mid_islet_atmo_mat.set_shader_parameter("horizon_color", hor)
		mid_islet_atmo_mat.set_shader_parameter("sea_mist_color", wm.lerp(hor, 0.38))
		mid_islet_atmo_mat.set_shader_parameter("sun_color", sun_col)
		mid_islet_atmo_mat.set_shader_parameter("haze_strength", clampf(0.36 + weather.fog_density * 0.30, 0.28, 0.78))
		mid_islet_atmo_mat.set_shader_parameter("base_mist_strength", clampf(0.42 + weather.fog_density * 0.24, 0.34, 0.78))
		mid_islet_atmo_mat.set_shader_parameter("darkness", darkness)

	if weather.current_kind in [TravelTypes.WeatherKind.RAIN, TravelTypes.WeatherKind.STORM]:
		env_tint = env_tint.lerp(Color("#70849c") if not is_night else Color("#30435c"), 0.44)
	elif is_fog_only:
		env_tint = env_tint.lerp(Color("#b6ccd6") if not is_night else Color("#3b5272"), clampf(weather.fog_density * 0.40, 0.0, 0.38))

	# Unified atmospheric grade across ALL parallax planes (authentic night value hierarchy + depth-stratified fog!)
	var dark_scale := lerpf(1.0, 0.34, darkness)
	var blue_lift := lerpf(1.0, 0.54, darkness)
	var world_grade := Color(
		clampf(env_tint.r * dark_scale + flash * 0.24, 0.0, 1.0),
		clampf(env_tint.g * dark_scale + flash * 0.28, 0.0, 1.0),
		clampf(env_tint.b * blue_lift + flash * 0.36, 0.0, 1.0),
		1.0
	)
	# El sotobosque y el sendero han de seguir separados a la luz de la luna.
	if inland:
		world_grade = world_grade.lerp(Color("526b92"), 0.62 * darkness)
	var fog_scatter_col := hor.lerp(Color("#1d3048"), darkness * 0.72)
	var fog_depth_w := clampf(weather.fog_density * 0.85, 0.0, 0.78)
	if inland:
		ocean_rect.visible = cam_pos.x >= Inland.PASS_START * active_px_per_km
		inland.follow(cam_pos.x, Vector2(cam_pos.x, horizon_y), world_grade, fog_depth_w, weather.reduced_effects)
	if pleamar:
		pleamar.set_sea(tide.water_height_norm,weather.get_wave_choppiness(),darkness,weather.reduced_effects)

	if far_islands_container:
		var far_col := hor.lerp(mid_sky, 0.30).lerp(Color("#121f36"), darkness * 0.64).lerp(fog_scatter_col, clampf(fog_depth_w * 0.90, 0.0, 0.90))
		if is_fog_only:
			# Lift distant horizon peaks smoothly into pale marine fog so they NEVER read as dark cutouts behind the Pecio mast!
			far_col = far_col.lerp(Color("#c4d6de") if not is_night else Color("#283c56"), clampf(weather.fog_density * 0.76, 0.35, 0.76))
		# EXP01-R3 Fase 8.1: STRICTLY 1.0 opaque alpha! Never let sky/clouds bleed through distant mountains!
		far_islands_container.modulate = Color(far_col.r, far_col.g, far_col.b, 1.0)
		var ne_islet := far_islands_container.get_node_or_null("StormwreckRemoteNEIslet") as Sprite2D
		if ne_islet != null:
			# In dense marine fog, a remote horizon islet >15 km offshore is physically obscured by sea fog!
			ne_islet.visible = not (is_fog_only and weather.fog_density >= 0.42)
	if mid_landscape_container:
		var mid_col := world_grade.lerp(hor, 0.34).lerp(fog_scatter_col, fog_depth_w * 0.44)
		mid_landscape_container.modulate = Color(mid_col.r, mid_col.g, mid_col.b, 1.0)
	if cliffs_trees_container:
		cliffs_trees_container.modulate = world_grade.lerp(hor, 0.11).lerp(fog_scatter_col, fog_depth_w * 0.26)
	if trail_backdrop_container:
		# EXP01-R2 P0 FIX: Modulate RetiroMaritimeSanctuary & trail backdrops so night/dusk/fog light ALL planes coherently!
		trail_backdrop_container.modulate = world_grade.lerp(fog_scatter_col, fog_depth_w * 0.20)
	if walk_path_container:
		walk_path_container.modulate = world_grade
	if props_container:
		props_container.modulate = world_grade.lerp(fog_scatter_col, fog_depth_w * 0.14)
	if wildlife_container:
		wildlife_container.modulate = world_grade
	if foreground_container:
		# Silhouetted deeper foreground foliage at twilight/night
		var fg_s := lerpf(0.86, 0.62, darkness)
		foreground_container.modulate = Color(world_grade.r * fg_s, world_grade.g * (fg_s + 0.02), world_grade.b * (fg_s + 0.06), 1.0)

	# Update terrain physical surface shaders (puddles, wetness darkening, grazing dawn/sunset warmth)
	for tmat in _terrain_mats:
		if tmat != null:
			tmat.set_shader_parameter("env_tint", Color.WHITE)
			tmat.set_shader_parameter("darkness", darkness * 0.35)
			tmat.set_shader_parameter("wetness", weather.rain_amount)
			tmat.set_shader_parameter("warm_graze", warm_graze)
			tmat.set_shader_parameter("puddle_sky_color", hor)
			tmat.set_shader_parameter("storm_flash", flash)

	# Update P2.4 dynamic submerged tidal basalt walkway shader (exposed stone -> foaming submerged causeway!)
	var chop := weather.get_wave_choppiness() + (0.22 if seg and seg.tidal_risk else 0.0)
	for wmat in _tidal_walkway_mats:
		if wmat != null:
			wmat.set_shader_parameter("tide_height", tide.water_height_norm)
			wmat.set_shader_parameter("choppiness", chop)
			wmat.set_shader_parameter("water_shallow_color", ws)
			wmat.set_shader_parameter("water_deep_color", wd)
			wmat.set_shader_parameter("sky_reflect_color", hor)
			wmat.set_shader_parameter("darkness", darkness)
			wmat.set_shader_parameter("storm_flash", flash)

	# Dynamic pixel-aligned night/storm emissive masks (Retiro warm windows/campfire/braziers, Pleamar B1, Hot Springs)
	var em_t := Time.get_ticks_msec() * 0.001
	var warm_em_base := clampf(darkness * 1.48 + weather.fog_density * 0.42 + (0.34 if phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK] else 0.0), 0.0, 0.96)
	for eitem in _emissive_overlays:
		var enode: Sprite2D = eitem["node"]
		if not is_instance_valid(enode):
			continue
		var ekind := String(eitem["kind"])
		var eph := float(eitem["phase"])
		var ea := 0.0
		if ekind == "warm_building":
			var eflick := 0.90 + 0.10 * sin(em_t * 5.8 + eph)
			ea = warm_em_base * eflick
			# Counteract cool blue nocturnal parent modulate with crisp luminous warm amber-gold sanctuary light!
			enode.self_modulate = Color(4.65, 2.25, 0.62, 1.0)
		elif ekind == "biolum":
			ea = lerpf(0.24, 0.92, darkness) * (0.88 + 0.12 * sin(em_t * 2.2 + eph))
			enode.self_modulate = Color(1.15, 1.55, 1.65, 1.0)
		elif ekind == "geothermal":
			ea = lerpf(0.10, 0.68, darkness) * (0.90 + 0.10 * sin(em_t * 2.6 + eph))
			enode.self_modulate = Color(0.95, 1.65, 1.55, 1.0)
		enode.modulate = Color(1.0, 1.0, 1.0, clampf(ea, 0.0, 0.98))
		enode.visible = ea > 0.02

	# CORRECCIÓN 03 (Pass 2): Sync Retiro 6-plane depth relief, aerial haze, mist veils & rippled water reflections
	if boat_mode and not _retiro_depth_rig.is_empty():
		var tb_mod := trail_backdrop_container.modulate if trail_backdrop_container != null else Color.WHITE
		var target_haze := hor.lerp(fog_scatter_col, fog_depth_w * 0.55)
		# Pre-compensate parent trail_backdrop_container.modulate so night/dusk haze matches sky horizon without double-darkening!
		var ret_haze_col := Color(
			clampf(target_haze.r / maxf(0.18, tb_mod.r), 0.16, 1.0),
			clampf(target_haze.g / maxf(0.18, tb_mod.g), 0.20, 1.0),
			clampf(target_haze.b / maxf(0.24, tb_mod.b), 0.28, 1.0)
		)
		var ret_sun_col := sun_col.lerp(rim_col, darkness * 0.75)
		var ret_sun_comp := Color(
			clampf(ret_sun_col.r * lerpf(1.0, 2.05, darkness), 0.0, 2.05),
			clampf(ret_sun_col.g * lerpf(1.0, 2.05, darkness), 0.0, 2.05),
			clampf(ret_sun_col.b * lerpf(1.0, 2.15, darkness), 0.0, 2.15)
		)
		if _retiro_depth_mat != null:
			_retiro_depth_mat.set_shader_parameter("haze_color", ret_haze_col)
			_retiro_depth_mat.set_shader_parameter("sun_color", ret_sun_comp)
			_retiro_depth_mat.set_shader_parameter("light_dir_x", light_dir_x)
			_retiro_depth_mat.set_shader_parameter("warm_graze", warm_graze)
			_retiro_depth_mat.set_shader_parameter("rim_strength", rim_strength)
			_retiro_depth_mat.set_shader_parameter("haze_amount", clampf(0.16 + fog_depth_w * 0.28, 0.12, 0.42))
			_retiro_depth_mat.set_shader_parameter("ao_strength", lerpf(0.48, 0.30, darkness))
			_retiro_depth_mat.set_shader_parameter("cloud_shadow_strength", 0.15 * (1.0 - maxf(overcast * 0.78, weather.rain_amount)))
			_retiro_depth_mat.set_shader_parameter("darkness", darkness)
		var cloud_vis := 1.0 - maxf(overcast * 0.78, weather.rain_amount)
		for aitem in _retiro_atmo_mats:
			var amat: ShaderMaterial = aitem["mat"]
			if amat == null:
				continue
			amat.set_shader_parameter("horizon_color", ret_haze_col)
			amat.set_shader_parameter("sun_color", ret_sun_comp)
			amat.set_shader_parameter("haze_strength", clampf(float(aitem["base_haze"]) + fog_depth_w * 0.34, 0.04, 0.62))
			amat.set_shader_parameter("valley_mist_strength", clampf(float(aitem["base_valley"]) + fog_depth_w * 0.26, 0.06, 0.56))
			amat.set_shader_parameter("rim_strength", float(aitem["base_rim"]) * clampf(0.35 + rim_strength * 0.95 + warm_graze * 0.55, 0.10, 1.45))
			amat.set_shader_parameter("cloud_shadow_strength", float(aitem.get("base_cloud", 0.12)) * cloud_vis)
			amat.set_shader_parameter("darkness", darkness)
		var mist_col_raw := hor.lerp(fog_scatter_col, 0.50).lerp(Color("#1a2f48") if is_night else Color("#b6cfd9"), 0.38)
		var wf_col_raw := Color("#dff4fa").lerp(sun_col, warm_graze * 0.38).lerp(Color("#5a7698"), darkness * 0.62)
		var shallow_col_raw := Color("#22b8b6").lerp(ws, 0.35).lerp(Color("#0c3442"), darkness * 0.78)
		for mitem in _retiro_mist_mats:
			var mmat: ShaderMaterial = mitem["mat"]
			if mmat == null:
				continue
			var mkind := String(mitem["kind"])
			var bop := float(mitem["base_opacity"])
			if mkind == "waterfall":
				mmat.set_shader_parameter("tint_color", wf_col_raw)
				mmat.set_shader_parameter("opacity", clampf(bop * (0.85 if weather.reduced_effects else 1.0), 0.15, 0.85))
			elif mkind == "shallows":
				mmat.set_shader_parameter("tint_color", shallow_col_raw)
				mmat.set_shader_parameter("opacity", clampf(bop * (1.0 - overcast * 0.42), 0.08, 0.52))
			elif mkind == "bay_low":
				mmat.set_shader_parameter("tint_color", mist_col_raw)
				mmat.set_shader_parameter("opacity", clampf(bop + fog_depth_w * 0.32, 0.05, 0.48) * (0.60 if weather.reduced_effects else 1.0))
			else:
				mmat.set_shader_parameter("tint_color", mist_col_raw)
				mmat.set_shader_parameter("opacity", clampf(bop + fog_depth_w * (0.28 if mkind == "veil_12" else 0.22), 0.08, 0.58) * (0.65 if weather.reduced_effects else 1.0))
			mmat.set_shader_parameter("darkness", darkness)
		# Inter-plane additive volumetric god rays & drifting bokeh motes
		var ray_clear := clampf((1.0 - weather.rain_amount * 0.90) * (1.0 - storm_deck * 0.85), 0.0, 1.0)
		var ray_tint_raw := ray_col.lerp(Color("#6b90c6"), darkness * 0.78).lerp(Color("#ffc076"), warm_graze * 0.55)
		var ray_slope := clampf(light_dir_x * 0.65 - 0.18, -0.85, 0.85)
		for gitem in _retiro_godray_mats:
			var gmat: ShaderMaterial = gitem["mat"]
			var gnode: ColorRect = gitem["node"]
			if gmat == null or not is_instance_valid(gnode):
				continue
			var gkind := String(gitem["kind"])
			var gbop := float(gitem["base_opacity"])
			if gkind == "motes":
				var m_vis := gbop * (1.0 - weather.rain_amount * 0.70) * (0.55 if weather.reduced_effects else 1.0)
				gmat.set_shader_parameter("tint_color", Color("#fff2d4").lerp(Color("#ffd27d"), warm_graze * 0.6).lerp(Color("#9ec0f2"), darkness * 0.75))
				gmat.set_shader_parameter("opacity", clampf(m_vis * lerpf(1.0, 0.45, darkness), 0.0, 0.55))
				gnode.visible = m_vis > 0.015
			else:
				var r_vis := gbop * ray_clear * lerpf(1.0 + warm_graze * 0.48, 0.42, darkness) * (0.55 if weather.reduced_effects else 1.0)
				gmat.set_shader_parameter("tint_color", ray_tint_raw)
				gmat.set_shader_parameter("ray_slope", ray_slope)
				gmat.set_shader_parameter("opacity", clampf(r_vis, 0.0, 0.46))
				gnode.visible = r_vis > 0.01
		# Tiny animated distant seabirds gliding between D2 forest & D4 sanctuary (behind Temple A5!)
		var dg_show := darkness < 0.46 and weather.rain_amount < 0.40
		var dg_eff_dx := tanh((_last_cam_x - _retiro_rig_anchor_x) / 760.0) * 760.0
		var dg_dy_cam := clampf(_last_cam_y - 450.0, -90.0, 90.0)
		var dg_sc := _retiro_rig_scale
		var dg_base_y := _retiro_rig_anchor_y + 12.0
		for dgi in _retiro_distant_gulls:
			var gsp: Sprite2D = dgi["node"]
			if not is_instance_valid(gsp):
				continue
			gsp.visible = dg_show
			if dg_show:
				var se := float(dgi["scroll_eff"])
				var ph := float(dgi["phase"])
				var amp := float(dgi["amp"])
				var bsc := float(dgi["base_sc"])
				var gx := _retiro_rig_anchor_x + dg_eff_dx * (1.0 - se) + float(dgi["x_off"]) * dg_sc + sin(em_t * 0.42 + ph) * amp
				var gy := dg_base_y + dg_dy_cam * (1.0 - se) * 0.36 + float(dgi["y_off"]) * dg_sc + cos(em_t * 0.84 + ph) * 8.0
				gsp.position = Vector2(gx, gy)
				if bool(dgi.get("is_sheet", false)):
					var cyc := fposmod(em_t * 1.15 + ph, 3.6)
					gsp.frame = 0 if cyc > 1.8 else (int(floor(cyc * 4.5)) % 6)
					gsp.flip_h = cos(em_t * 0.42 + ph) < 0.0
					gsp.scale = Vector2(bsc, bsc)
				else:
					gsp.scale = Vector2(bsc, bsc * (0.64 + 0.36 * sin(em_t * 5.6 + ph)))
		if _retiro_d6_mat != null:
			_retiro_d6_mat.set_shader_parameter("darkness", darkness)
		if _retiro_d6_foam_mat != null:
			_retiro_d6_foam_mat.set_shader_parameter("choppiness", weather.get_wave_choppiness())
			_retiro_d6_foam_mat.set_shader_parameter("darkness", darkness)
			_retiro_d6_foam_mat.set_shader_parameter("tint_color", env_tint)
		if _retiro_bokeh_mat != null:
			_retiro_bokeh_mat.set_shader_parameter("darkness", darkness)
			_retiro_bokeh_mat.set_shader_parameter("cool_tint", Color("#465868").lerp(Color("#1c2d46"), darkness))
		if _coastal_strip != null and is_instance_valid(_coastal_strip) and _coastal_strip.has_method("update_atmosphere"):
			_coastal_strip.call("update_atmosphere", ret_haze_col, ret_sun_comp, wm, darkness, fog_depth_w, weather.get_wave_choppiness())
		if _r1_rock_prop_mat != null:
			_r1_rock_prop_mat.set_shader_parameter("horizon_color", ret_haze_col)
			_r1_rock_prop_mat.set_shader_parameter("sun_color", ret_sun_comp)
			_r1_rock_prop_mat.set_shader_parameter("haze_strength", clampf(0.11 + fog_depth_w * 0.28, 0.08, 0.50))
			_r1_rock_prop_mat.set_shader_parameter("rim_strength", clampf(0.18 + rim_strength * 0.45, 0.10, 0.65))
			_r1_rock_prop_mat.set_shader_parameter("darkness", darkness)
		if _camp_cove_mat != null:
			_camp_cove_mat.set_shader_parameter("horizon_color", ret_haze_col)
			_camp_cove_mat.set_shader_parameter("sun_color", ret_sun_comp)
			_camp_cove_mat.set_shader_parameter("haze_strength", clampf(0.09 + fog_depth_w * 0.26, 0.06, 0.45))
			_camp_cove_mat.set_shader_parameter("rim_strength", clampf(0.18 + rim_strength * 0.45, 0.10, 0.62))
			_camp_cove_mat.set_shader_parameter("darkness", darkness)
		if not _pecio_hd2d_mats.is_empty():
			var pr_mod := props_container.modulate if props_container != null else Color.WHITE
			var pr_haze := Color(
				clampf(target_haze.r / maxf(0.18, pr_mod.r), 0.16, 1.0),
				clampf(target_haze.g / maxf(0.18, pr_mod.g), 0.20, 1.0),
				clampf(target_haze.b / maxf(0.24, pr_mod.b), 0.28, 1.0)
			)
			for pmat in _pecio_hd2d_mats:
				if pmat == null:
					continue
				pmat.set_shader_parameter("horizon_color", pr_haze)
				pmat.set_shader_parameter("sun_color", ret_sun_comp)
				pmat.set_shader_parameter("haze_strength", clampf(0.08 + fog_depth_w * 0.28, 0.06, 0.48))
				pmat.set_shader_parameter("rim_strength", clampf(0.22 + rim_strength * 0.55 + warm_graze * 0.30, 0.12, 0.85))
				pmat.set_shader_parameter("darkness", darkness)
		if _pecio_mist_mat != null:
			_pecio_mist_mat.set_shader_parameter("tint_color", mist_col_raw)
			_pecio_mist_mat.set_shader_parameter("opacity", clampf(0.14 + fog_depth_w * 0.54, 0.08, 0.66) * (0.60 if weather.reduced_effects else 1.0))
			_pecio_mist_mat.set_shader_parameter("darkness", darkness)
		if _pecio_mist_front_mat != null:
			_pecio_mist_front_mat.set_shader_parameter("tint_color", mist_col_raw.lerp(Color("#d2e4ec"), 0.35))
			var front_mist_op := clampf((weather.fog_density - 0.12) * 0.72, 0.0, 0.56) * (0.60 if weather.reduced_effects else 1.0)
			_pecio_mist_front_mat.set_shader_parameter("opacity", front_mist_op)
			_pecio_mist_front_mat.set_shader_parameter("darkness", darkness)
		for bw_mat in _breaking_wave_mats:
			if bw_mat != null:
				bw_mat.set_shader_parameter("sun_color", sun_col)
				bw_mat.set_shader_parameter("sea_tint", wm)
				bw_mat.set_shader_parameter("choppiness", weather.get_wave_choppiness() + 0.22)
				bw_mat.set_shader_parameter("darkness", darkness)
				bw_mat.set_shader_parameter("reduced_effects", 1.0 if weather.reduced_effects else 0.0)
		for fdeb in _r1_floating_debris:
			var fnode: Sprite2D = fdeb["node"]
			if not is_instance_valid(fnode):
				continue
			var fph := float(fdeb["phase"])
			var famp := float(fdeb["amp"]) * (1.0 + weather.get_wave_choppiness() * 0.65)
			fnode.position.y = float(fdeb["base_y"]) + sin(em_t * 1.75 + fph) * famp
			fnode.rotation = cos(em_t * 1.35 + fph) * float(fdeb["rot_amp"])
		if _west_island_atmo_mat != null:
			var ml_mod := mid_landscape_container.modulate if mid_landscape_container != null else Color.WHITE
			var ml_haze := Color(
				clampf(target_haze.r / maxf(0.18, ml_mod.r), 0.16, 1.0),
				clampf(target_haze.g / maxf(0.18, ml_mod.g), 0.20, 1.0),
				clampf(target_haze.b / maxf(0.24, ml_mod.b), 0.28, 1.0)
			)
			_west_island_atmo_mat.set_shader_parameter("horizon_color", ml_haze)
			_west_island_atmo_mat.set_shader_parameter("sun_color", ret_sun_comp)
			_west_island_atmo_mat.set_shader_parameter("haze_strength", clampf(0.08 + fog_depth_w * 0.26, 0.05, 0.52))
			_west_island_atmo_mat.set_shader_parameter("valley_mist_strength", clampf(0.12 + fog_depth_w * 0.20, 0.06, 0.44))
			_west_island_atmo_mat.set_shader_parameter("rim_strength", 0.22 * clampf(0.35 + rim_strength * 0.95 + warm_graze * 0.55, 0.10, 1.45))
			_west_island_atmo_mat.set_shader_parameter("darkness", darkness)
		var r_wave := 0.0065 + weather.get_wave_choppiness() * 0.009
		var r_tint := Color(wm.r, wm.g, wm.b, lerpf(0.76, 0.44, darkness))
		for ritem in _retiro_refl_entries:
			var rmat: ShaderMaterial = ritem["mat"]
			if rmat == null:
				continue
			rmat.set_shader_parameter("water_tint", r_tint)
			rmat.set_shader_parameter("wave_amp", r_wave)
			rmat.set_shader_parameter("reflection_strength", float(ritem["base_alpha"]) * lerpf(1.0, 0.62, darkness))
			rmat.set_shader_parameter("darkness", darkness)
		if _retiro_emissive_refl != null and is_instance_valid(_retiro_emissive_refl) and _retiro_emissive_refl_mat != null:
			var em_r_str := clampf(warm_em_base * 2.15 * (0.90 + 0.10 * sin(em_t * 4.9)), 0.0, 2.25)
			_retiro_emissive_refl.visible = em_r_str > 0.05
			_retiro_emissive_refl_mat.set_shader_parameter("strength", em_r_str)
			_retiro_emissive_refl_mat.set_shader_parameter("wave_amp", r_wave * 0.95)
			_retiro_emissive_refl_mat.set_shader_parameter("tint_color", Color("#ffaa3e").lerp(Color("#ffc86e"), 0.45 + 0.35 * warm_graze))

	# Animate & shade drifting 3-plane sky clouds:
	# CRITICAL: NEVER leave bright white fair-weather clouds at night or during storms!
	var cloud_tint := Color("#fffef8").lerp(hor, 0.34).lerp(sun_col, 0.30 if warm_graze > 0.25 else 0.08)
	var cloud_alpha_mult := 1.0
	if is_night:
		# Deep nocturnal slate-indigo clouds — readable silhouette against night sky, ZERO bright white!
		cloud_tint = Color("#16243d").lerp(Color("#25395c"), clampf(1.0 - overcast, 0.0, 1.0) * 0.45)
		cloud_alpha_mult = lerpf(0.46, 0.78, storm_deck)
	elif darkness > 0.25:
		cloud_tint = cloud_tint.lerp(Color("#1f2e48"), smoothstep(0.25, 0.72, darkness))
		cloud_alpha_mult = lerpf(1.0, 0.62, smoothstep(0.25, 0.72, darkness))
	if is_fog_only:
		# EXP01-R2 Fase 7: Cool luminous sea-fog clouds blending cleanly into pale marine mist (ZERO warm brown clouds!)
		var fog_cloud := Color("#1c2e48") if is_night else Color("#baccd6")
		cloud_tint = cloud_tint.lerp(fog_cloud, clampf(weather.fog_density * 0.86, 0.45, 0.86))
		cloud_alpha_mult = lerpf(cloud_alpha_mult, 0.50, clampf(weather.fog_density, 0.0, 1.0))
	elif overcast > 0.22 or storm_deck > 0.15:
		var storm_cloud := Color("#0d1522") if is_night else Color("#334152")
		cloud_tint = cloud_tint.lerp(storm_cloud, clampf(maxf(overcast * 0.75, storm_deck * 0.88), 0.0, 0.92))
		cloud_alpha_mult = maxf(cloud_alpha_mult, lerpf(0.76, 0.94, storm_deck))
	if flash > 0.02:
		cloud_tint = cloud_tint.lerp(Color("#7a94bc"), flash * 0.52)

	var wind_mult := 0.8 + (weather.wind_strength + weather.gust_strength) * 1.45
	# Continuous maritime harbor sky softening (ZERO 1-frame snap at km 0.75!)
	var harbor_soft_w := harbor_soft_raw * (0.0 if is_night else (1.0 - smoothstep(0.18, 0.36, overcast)))
	var final_cloud_tint := cloud_tint.lerp(hor, 0.28 * harbor_soft_w)
	var harbor_alpha_scale := lerpf(1.0, 0.68, harbor_soft_w)
	for citem in _cloud_items:
		var cnode: Sprite2D = citem["node"]
		var ctex := String(citem.get("tex", ""))
		var cirrus_fade := lerpf(1.0, 0.18, harbor_soft_w) if ctex == "v3_cloud_cirrus_wisp.png" else 1.0
		cnode.visible = true
		var lsx := float(citem["layer_sx"])
		var center_x := cam_pos.x * lsx
		cnode.position.x -= float(citem["speed"]) * wind_mult * dt
		if cnode.position.x < center_x - 2450.0:
			cnode.position.x += 4900.0
		elif cnode.position.x > center_x + 2450.0:
			cnode.position.x -= 4900.0
		cnode.position.y = horizon_y + float(citem["rel_y"])
		cnode.modulate = Color(final_cloud_tint.r, final_cloud_tint.g, final_cloud_tint.b, clampf(float(citem["base_alpha"]) * cloud_alpha_mult * harbor_alpha_scale * cirrus_fade, 0.0, 0.96))

	# Directional canopy trail cast shadows: stretch and shift smoothly with sun angle!
	var shadow_vis := clampf((1.0 - darkness * 1.25) * (1.0 - overcast * 0.75), 0.0, 1.0)
	var sh_shift_x := -light_dir_x * 68.0
	var sh_stretch := 1.0 + absf(light_dir_x) * 0.95
	for ts in _trail_shadows:
		var sh_node: Sprite2D = ts["node"]
		if is_instance_valid(sh_node):
			sh_node.position = Vector2(float(ts["base_x"]) + sh_shift_x, float(ts["base_y"]))
			sh_node.scale.x = float(ts["base_sx"]) * sh_stretch
			sh_node.modulate.a = shadow_vis * 0.78

	# Real PointLight2D sources (lanterns, campfires, Hot Springs & Pleamar B1 bioluminescence) + halos
	var t_sec := Time.get_ticks_msec() * 0.001
	var lantern_vis := clampf(darkness * 1.35 + weather.fog_density * 0.45, 0.0, 1.0)
	var pulse := 0.88 + 0.12 * sin(t_sec * 5.2)
	for halo in _lantern_halos:
		if is_instance_valid(halo):
			halo.modulate.a = clampf(lantern_vis * 0.92, 0.0, 0.92) * pulse
	for pitem in _point_lights:
		var pl_node: PointLight2D = pitem["light"]
		if not is_instance_valid(pl_node):
			continue
		var kind := String(pitem["kind"])
		var base_e := float(pitem["base_energy"])
		var ph := float(pitem["phase"])
		var flick := 0.90 + 0.10 * sin(t_sec * 6.8 + ph) + 0.04 * cos(t_sec * 13.4 + ph * 2.0)
		if kind == "campfire":
			pl_node.energy = base_e * lerpf(0.32, 1.28, clampf(darkness + weather.fog_density * 0.35, 0.0, 1.0)) * flick
		elif kind == "biolum":
			pl_node.energy = base_e * lerpf(0.28, 1.35, darkness) * (0.86 + 0.14 * sin(t_sec * 2.4 + ph))
		else:
			pl_node.energy = base_e * lantern_vis * flick
		# Cull inactive or far off-screen PointLight2D fixtures to avoid unnecessary Forward+ 2D light passes
		var in_range := absf(pl_node.global_position.x - cam_pos.x) < 1350.0
		pl_node.visible = (pl_node.energy > 0.02) and in_range

	# Multi-depth drifting fog/mist banks (mid, trail, foreground planes — luminous depth mist, restrained in CLEAR weather!)
	var mist_part := living_world.get_mist_parting_factor() if living_world != null else 0.0
	var seg_mist := cont_seg_mist
	var seg_mist_w := 0.20 if weather.current_kind == TravelTypes.WeatherKind.CLEAR else 0.58
	var fog_bank_vis := clampf((weather.fog_density * 1.15 + seg_mist * seg_mist_w) * (1.0 - mist_part), 0.0, 0.86)
	if weather.reduced_effects:
		fog_bank_vis *= 0.52
	var fog_tint := hor.lerp(Color("#1c2e48") if is_night else Color("#d2e2ea"), 0.52 if is_night else 0.42)
	for fb in _fog_banks:
		var fnode: Sprite2D = fb["node"]
		if not is_instance_valid(fnode):
			continue
		var lsx := float(fb["layer_sx"])
		var center_x := cam_pos.x * lsx
		fnode.position.x -= float(fb["speed"]) * (0.65 + weather.wind_strength * 0.8) * dt
		if fnode.position.x < center_x - 1650.0:
			fnode.position.x += 3300.0
		elif fnode.position.x > center_x + 1650.0:
			fnode.position.x -= 3300.0
		fnode.position.y = horizon_y + float(fb["rel_y"])
		var falpha := float(fb["base_alpha"]) * fog_bank_vis
		fnode.visible = falpha > 0.025
		fnode.modulate = Color(fog_tint.r, fog_tint.g, fog_tint.b, falpha)

	# Foliage sway, gusts, nocturnal silhouettes & directional crown rim light (trees & shrubs independently)
	var eff_wind := weather.wind_strength
	if weather.current_kind != TravelTypes.WeatherKind.CLEAR and seg != null:
		eff_wind = maxf(weather.wind_strength, seg.wind_strength * 0.65)
	var eff_gust := 0.0 if (weather.reduced_effects or eff_wind <= 0.08) else weather.gust_strength
	var w_dir := float(weather.get("wind_direction")) if weather.get("wind_direction") != null else -1.0
	for fmat in [foliage_mat, shrub_foliage_mat]:
		if fmat == null:
			continue
		fmat.set_shader_parameter("wind_strength", eff_wind)
		fmat.set_shader_parameter("gust_strength", eff_gust)
		fmat.set_shader_parameter("wind_dir", w_dir)
		fmat.set_shader_parameter("env_tint", Color.WHITE)
		fmat.set_shader_parameter("darkness", darkness * 0.58)
		fmat.set_shader_parameter("rim_strength", rim_strength * 0.88)
		fmat.set_shader_parameter("rim_color", rim_col)
		fmat.set_shader_parameter("light_dir_x", light_dir_x)
		fmat.set_shader_parameter("storm_flash", flash)
		fmat.set_shader_parameter("coastal_haze_color", hor)

	# Full-screen atmospheric post-grade: depth-stratified mist veil, directional crepuscular rays, post-rain rainbow, vignette
	var clear_cap := 0.12 if weather.current_kind == TravelTypes.WeatherKind.CLEAR else 0.46
	if atmo_mat:
		var horizon_uv := clampf((horizon_y - (cam_pos.y - VIEWPORT_H * 0.5)) / VIEWPORT_H, 0.25, 0.68)
		atmo_mat.set_shader_parameter("horizon_uv_y", horizon_uv)
		atmo_mat.set_shader_parameter("fog_veil", clampf((weather.fog_density * 0.78 + seg_mist * 0.50) * (1.0 - mist_part), 0.02, clear_cap))
		var post_fog_col := hor.lerp(Color("#1d3048") if is_night else Color("#c6d8e2"), 0.46 if is_fog_only else weather.intensity * 0.38)
		atmo_mat.set_shader_parameter("fog_color", post_fog_col)
		atmo_mat.set_shader_parameter("sun_screen_x", cel_uv.x)
		atmo_mat.set_shader_parameter("ray_color", ray_col)
		atmo_mat.set_shader_parameter("god_rays_strength", (0.0 if weather.reduced_effects else ray_base) * (1.0 - darkness) * (1.0 - weather.rain_amount) * (1.0 - storm_deck * 0.85))
		atmo_mat.set_shader_parameter("rainbow_strength", 0.0 if weather.reduced_effects else weather.rainbow_strength * (1.0 - darkness))
		atmo_mat.set_shader_parameter("storm_flash", flash)
		atmo_mat.set_shader_parameter("darkness", darkness)
		atmo_mat.set_shader_parameter("warm_graze", warm_graze)
		atmo_mat.set_shader_parameter("grade_tint", env_tint)
		atmo_mat.set_shader_parameter("color_grade_strength", 0.68)
		atmo_mat.set_shader_parameter("vignette_strength", 0.16 + (0.16 if darkness > 0.5 else 0.0) + (0.08 if weather.current_kind == TravelTypes.WeatherKind.STORM else 0.0))
		atmo_mat.set_shader_parameter("letterbox_ratio", presentation.letterbox_ratio * 0.11 if presentation else 0.0)

	# Biome / time / weather-gated particle emitters (respecting reduced_effects tabletop accessibility!)
	var red := weather.reduced_effects
	if _thermal_pool != null:
		_thermal_pool.set_shader_parameter("motion", 0.0 if red else 1.0)
	var wind_total := weather.wind_strength + weather.gust_strength
	var rain_dx := -0.18 - clampf(wind_total * 0.28, 0.0, 0.42)
	if rain_particles:
		rain_particles.emitting = weather.rain_amount > 0.18
		rain_particles.direction = Vector2(rain_dx, 1.0).normalized()
		rain_particles.modulate.a = clampf(weather.rain_amount * (0.58 if red else 1.0), 0.05, 1.0)
	if rain_far_particles:
		rain_far_particles.emitting = weather.rain_amount > 0.30 and not red
		rain_far_particles.direction = Vector2(rain_dx * 0.72, 1.0).normalized()
		rain_far_particles.modulate.a = clampf(weather.rain_amount * 0.85, 0.05, 0.85)
	if rain_splash_particles:
		rain_splash_particles.emitting = weather.rain_amount > 0.25 and not boat_mode and not red
		rain_splash_particles.modulate.a = clampf(weather.rain_amount * 0.90, 0.10, 0.90)
	if mist_particles:
		mist_particles.emitting = (weather.fog_density > 0.14 or seg_mist > 0.16) and not red
		mist_particles.color = Color(fog_tint.r, fog_tint.g, fog_tint.b, 0.09)
	if leaf_particles:
		var is_woodland := (not boat_mode) and (biome_id == "retiro_cliffs" or (seg != null and seg.id in ["P1.1", "P1.2"]))
		leaf_particles.emitting = is_woodland and wind_total > 0.32 and not red
		leaf_particles.initial_velocity_min = 38.0 + wind_total * 60.0
		leaf_particles.initial_velocity_max = 84.0 + wind_total * 95.0
	if pollen_particles:
		var is_sunlit_meadow := (not boat_mode) and darkness < 0.28 and weather.rain_amount < 0.15 and biome_id in ["retiro_cliffs", "tidal_coves"]
		pollen_particles.emitting = is_sunlit_meadow and not red
	if spray_particles:
		var is_coastal_wind := (boat_mode or biome_id in ["high_basalt_cliffs", "tidal_coves", "pleamar_cavern"]) and wind_total > 0.36
		spray_particles.emitting = is_coastal_wind and not red
		spray_particles.modulate.a = clampf(0.35 + weather.get_wave_choppiness() * 0.55, 0.25, 0.90)
	if spore_particles:
		var is_biolum_zone := seg != null and (seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID or biome_id == "pleamar_cavern")
		var is_night_woods := (not boat_mode) and darkness > 0.45 and weather.rain_amount < 0.25 and biome_id == "retiro_cliffs"
		spore_particles.emitting = (is_biolum_zone or is_night_woods) and not red
		spore_particles.color = Color(0.55, 0.98, 0.88, 0.54) if is_biolum_zone else Color(1.0, 0.86, 0.38, 0.62)

	# Animate ambient wildlife (wing-flapping gulls, darting crabs) + Living World subsystem
	var show_gulls := darkness < 0.48 and weather.rain_amount < 0.42
	for item in _wildlife_items:
		var node: Sprite2D = item["node"]
		if not is_instance_valid(node):
			continue
		var anchor: Vector2 = item["anchor"]
		var ph := float(item["phase"])
		if String(item["kind"]) == "gull":
			node.visible = show_gulls
			if show_gulls:
				var arc := t_sec * 0.36 + ph
				node.position = anchor + Vector2(sin(arc) * 184.0, cos(arc) * 30.0 + sin(arc * 2.0) * 6.0)
				var bsc_g := float(item.get("base_sc", 0.85))
				if bool(item.get("is_sheet", false)):
					var cyc_g := fposmod(t_sec + ph, 5.2)
					node.frame = 0 if cyc_g > 1.5 else (int(floor(cyc_g * 8.0)) % 6)
					node.flip_h = cos(arc) < 0.0
					node.rotation = sin(arc) * 0.16
					node.scale = Vector2(0.35 + 0.65 * absf(cos(arc)), 1.0) * bsc_g * (0.87 + 0.13 * cos(arc))
				else:
					node.scale = Vector2(bsc_g, bsc_g * (0.68 + 0.32 * sin(t_sec * 6.8 + ph)))
		elif String(item["kind"]) == "crab":
			var scurry := sin(t_sec * 1.1 + ph)
			node.position = anchor + Vector2(clampf(scurry * 22.0, -18.0, 18.0), 0.0)
	if living_world != null:
		living_world.update_living_world(dt, cam_pos, seg, clock, weather, boat_mode, is_moving)

	return {
		"env_tint": env_tint,
		"wetness": weather.rain_amount,
		"darkness": darkness,
		"rim_color": rim_col,
		"rim_strength": rim_strength,
		"light_dir_x": light_dir_x,
		"storm_flash": flash,
		"warm_graze": warm_graze,
		"day_phase": phase,
		"reduced_effects": red,
		"water_shallow": ws,
		"water_mid": wm,
		"water_deep": wd,
		"horizon_color": hor,
	}

func set_boat_lantern_water_glow(lantern_world_pos: Vector2, strength: float, _cam_pos: Vector2) -> void:
	if ocean_mat == null or ocean_rect == null:
		return
	if strength <= 0.01:
		ocean_mat.set_shader_parameter("lantern_glow", 0.0)
		return
	var local_uv_x := clampf((lantern_world_pos.x - ocean_rect.position.x) / maxf(1.0, ocean_rect.size.x), 0.02, 0.98)
	var local_uv_y := clampf((lantern_world_pos.y + 34.0 - ocean_rect.position.y) / maxf(1.0, ocean_rect.size.y), 0.08, 0.92)
	ocean_mat.set_shader_parameter("lantern_screen_x", local_uv_x)
	ocean_mat.set_shader_parameter("lantern_screen_y", local_uv_y)
	ocean_mat.set_shader_parameter("lantern_glow", clampf(strength * 1.08, 0.0, 1.35))
