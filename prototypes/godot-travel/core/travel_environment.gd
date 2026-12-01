class_name TravelEnvironment
extends Node2D
## 9-layer HD-2D Parallax2D scenic renderer with seamless biome transitions,
## dynamic water/sky/foliage shaders, environmental wildlife, and viewport-culled particles.

const VIEWPORT_W := 1600.0
const VIEWPORT_H := 900.0
const HORIZON_Y := 445.0
const PATH_Y := 655.0

const BIOME_GRADIENTS := {
	"retiro_cliffs": {
		"zenith_day": Color("#2a5b88"),
		"horizon_day": Color("#b4d4de"),
		"water_shallow": Color("#2b8f9c"),
		"water_deep": Color("#11344a"),
		"tint_day": Color("#fffaf0"),
	},
	"high_basalt_cliffs": {
		"zenith_day": Color("#224f7c"),
		"horizon_day": Color("#9ec1cf"),
		"water_shallow": Color("#237a8c"),
		"water_deep": Color("#0e2b40"),
		"tint_day": Color("#f3f6f8"),
	},
	"tidal_coves": {
		"zenith_day": Color("#2c668b"),
		"horizon_day": Color("#c2dfd8"),
		"water_shallow": Color("#2ea69e"),
		"water_deep": Color("#124452"),
		"tint_day": Color("#faf5ea"),
	},
	"hot_springs": {
		"zenith_day": Color("#275b73"),
		"horizon_day": Color("#a9ddd6"),
		"water_shallow": Color("#38dccb"),
		"water_deep": Color("#13646e"),
		"tint_day": Color("#ebfff9"),
	},
	"pleamar_cavern": {
		"zenith_day": Color("#1c3c5c"),
		"horizon_day": Color("#7aa2b0"),
		"water_shallow": Color("#1c878f"),
		"water_deep": Color("#0b2333"),
		"tint_day": Color("#ddeaf0"),
	},
	"open_sea": {
		"zenith_day": Color("#23507d"),
		"horizon_day": Color("#99bfd1"),
		"water_shallow": Color("#257e91"),
		"water_deep": Color("#0c2b42"),
		"tint_day": Color("#eff6fa"),
	},
	"northern_wreck_sea": {
		"zenith_day": Color("#223447"),
		"horizon_day": Color("#7d8f9e"),
		"water_shallow": Color("#245969"),
		"water_deep": Color("#0d2230"),
		"tint_day": Color("#dce4ea"),
	},
}

var world_length_px: float = 8400.0
var boat_mode: bool = false

var layer_sky: Parallax2D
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
var _water_level_px: float = 0.0

func _ready() -> void:
	_build_layers()

func _load_art(name: String) -> Texture2D:
	if _textures.has(name):
		return _textures[name]
	var p := TravelResourceResolver.resolve_travel_asset("assets/art/" + name)
	var tex := TravelResourceResolver.load_image_texture_safe(p, false, true)
	if tex != null:
		_textures[name] = tex
	return tex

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

func _build_layers() -> void:
	for ch in get_children():
		ch.queue_free()

	layer_sky = _make_parallax("L0_Sky", Vector2(1.0, 1.0), Vector2(0, 0), -100)
	layer_far_islands = _make_parallax("L1_FarIslands", Vector2(0.14, 1.0), Vector2(1280, 0), -80)
	layer_ocean_far = _make_parallax("L2_OceanFar", Vector2(1.0, 1.0), Vector2(0, 0), -65)
	layer_mid_landscape = _make_parallax("L3_MidLandscape", Vector2(0.45, 1.0), Vector2(0, 0), -45)
	layer_cliffs_trees = _make_parallax("L4_CliffsTrees", Vector2(0.75, 1.0), Vector2(0, 0), -25)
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

	# Sky backdrop pinned to camera viewport size
	sky_rect = ColorRect.new()
	sky_rect.size = Vector2(2600, 960)
	sky_rect.position = Vector2(-1300, -480)
	sky_rect.material = sky_mat
	sky_rect.color = Color.WHITE
	layer_sky.add_child(sky_rect)

	# Ocean band pinned horizontally with animated shader waves
	ocean_rect = ColorRect.new()
	ocean_rect.size = Vector2(2600, 560)
	ocean_rect.position = Vector2(-1300, 0)
	ocean_rect.material = ocean_mat
	ocean_rect.color = Color.WHITE
	layer_ocean_far.add_child(ocean_rect)

	# Far tiled archipelago / ridge / clouds
	far_islands_container = Node2D.new()
	layer_far_islands.add_child(far_islands_container)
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

	# Screen-space grade + god rays + letterbox + particles on CanvasLayer (layer = 1 for Player/Projector)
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

func _populate_far_skyline() -> void:
	for ch in far_islands_container.get_children():
		ch.queue_free()
	var cloud_tex := _load_art("clouds_strip.png")
	if cloud_tex:
		for rep in range(2):
			var cs := Sprite2D.new()
			cs.texture = cloud_tex
			cs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			cs.scale = Vector2(1.0, 1.0)
			cs.position = Vector2(320 + rep * 640, 165)
			cs.modulate = Color(1, 1, 1, 0.84)
			far_islands_container.add_child(cs)
	var arch_tex := _load_art("distant_archipelago.png")
	if arch_tex:
		for rep in range(2):
			var ar := Sprite2D.new()
			ar.texture = arch_tex
			ar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ar.position = Vector2(320 + rep * 640, 388)
			ar.modulate = Color(0.86, 0.92, 0.98, 0.85)
			far_islands_container.add_child(ar)
	var ridge_tex := _load_art("island_ridge_far.png")
	if ridge_tex:
		for rep in range(2):
			var rg := Sprite2D.new()
			rg.texture = ridge_tex
			rg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rg.position = Vector2(320 + rep * 640, 396)
			rg.modulate = Color(0.92, 0.95, 1.0, 0.92)
			far_islands_container.add_child(rg)

func _build_particles() -> void:
	rain_particles = CPUParticles2D.new()
	rain_particles.name = "RainParticles"
	rain_particles.amount = 140
	rain_particles.lifetime = 0.85
	rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_particles.emission_rect_extents = Vector2(960, 20)
	rain_particles.position = Vector2(800, -10)
	rain_particles.direction = Vector2(-0.25, 1.0)
	rain_particles.spread = 4.0
	rain_particles.initial_velocity_min = 640.0
	rain_particles.initial_velocity_max = 820.0
	rain_particles.scale_amount_min = 2.0
	rain_particles.scale_amount_max = 3.5
	rain_particles.color = Color(0.78, 0.88, 0.98, 0.45)
	rain_particles.emitting = false
	fx_layer.add_child(rain_particles)

	mist_particles = CPUParticles2D.new()
	mist_particles.name = "MistParticles"
	mist_particles.amount = 28
	mist_particles.lifetime = 4.2
	mist_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist_particles.emission_rect_extents = Vector2(900, 140)
	mist_particles.position = Vector2(800, 620)
	mist_particles.direction = Vector2(0.8, -0.15)
	mist_particles.spread = 15.0
	mist_particles.initial_velocity_min = 12.0
	mist_particles.initial_velocity_max = 28.0
	mist_particles.scale_amount_min = 12.0
	mist_particles.scale_amount_max = 24.0
	mist_particles.color = Color(0.88, 0.96, 0.98, 0.14)
	mist_particles.emitting = true
	fx_layer.add_child(mist_particles)

	spore_particles = CPUParticles2D.new()
	spore_particles.name = "SporeFireflyParticles"
	spore_particles.amount = 36
	spore_particles.lifetime = 3.2
	spore_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spore_particles.emission_rect_extents = Vector2(860, 180)
	spore_particles.position = Vector2(800, 560)
	spore_particles.direction = Vector2(0.0, -1.0)
	spore_particles.spread = 40.0
	spore_particles.initial_velocity_min = 6.0
	spore_particles.initial_velocity_max = 18.0
	spore_particles.scale_amount_min = 3.0
	spore_particles.scale_amount_max = 6.0
	spore_particles.color = Color(0.55, 0.98, 0.86, 0.55)
	spore_particles.emitting = false
	fx_layer.add_child(spore_particles)

func clear_route_props() -> void:
	for container in [mid_landscape_container, cliffs_trees_container, walk_path_container, props_container, foreground_container, wildlife_container]:
		for ch in container.get_children():
			ch.queue_free()
	_wildlife_items.clear()

func build_scenery_for_route(route: TravelRoute, px_per_km: float, persistence: TravelPersistence) -> void:
	clear_route_props()
	if route == null:
		return
	boat_mode = (route.transport_mode == TravelTypes.TransportMode.BOAT)
	world_length_px = maxf(2400.0, route.total_km * px_per_km)

	if not boat_mode:
		_build_continuous_land_strip(route, px_per_km)
	else:
		_build_continuous_boat_harbor_and_sea(route, px_per_km)

	# Build per-segment asymmetric non-repeating props & landmarks across world X
	var acc_km := 0.0
	for seg in route.segments:
		var start_x := acc_km * px_per_km
		var end_x := (acc_km + seg.km) * px_per_km
		_populate_segment_elements(route, seg, start_x, end_x, persistence)
		acc_km += seg.km

func _build_continuous_land_strip(route: TravelRoute, px_per_km: float) -> void:
	var acc_km := 0.0
	var total_segs := route.segments.size()
	var prev_tex_name := ""
	for s_idx in range(total_segs):
		var seg := route.segments[s_idx]
		var start_x := acc_km * px_per_km - (1280.0 if s_idx == 0 else 0.0)
		var width_px := seg.km * px_per_km + (1280.0 if s_idx == 0 else 0.0) + (1280.0 if s_idx == total_segs - 1 else 0.0)
		var path_tex_name := "path_dirt_cliff.png"
		if route.id == "P2" or seg.biome_id in ["tidal_coves", "pleamar_cavern"]:
			path_tex_name = "path_sand_cove.png"
		elif seg.biome_id == "high_basalt_cliffs" and seg.index_in_route >= 2:
			path_tex_name = "path_rock_ledge.png"
		var draw_start_x := start_x
		var draw_width := width_px
		if s_idx > 0 and path_tex_name != prev_tex_name:
			draw_start_x -= 36.0
			draw_width += 36.0
		var tex := _load_art(path_tex_name)
		if tex:
			var tiles := maxi(1, int(ceil(draw_width / 512.0)))
			for i in range(tiles):
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sp.centered = false
				sp.position = Vector2(draw_start_x + float(i) * 512.0, PATH_Y - 26.0)
				sp.scale = Vector2(1.02, 2.55)
				walk_path_container.add_child(sp)
		if s_idx > 0 and prev_tex_name != "" and path_tex_name != prev_tex_name:
			for j in range(3):
				var blend_tex := "fern_cluster.png" if j % 2 == 0 else "coastal_shrub.png"
				var bx := start_x + (-22.0 + float(j) * 18.0)
				var by := PATH_Y + (14.0 + float(j) * 24.0)
				var bsp := _spawn_prop(props_container, blend_tex, Vector2(bx, by), Vector2(0.75 + float(j) * 0.12, 0.75 + float(j) * 0.12), -1)
				if bsp:
					bsp.modulate.a = 0.90
		prev_tex_name = path_tex_name
		acc_km += seg.km

func _build_continuous_boat_harbor_and_sea(route: TravelRoute, px_per_km: float) -> void:
	# Boat routes share Retiro pier at origin x=0..420
	var pier := _spawn_prop(props_container, "retiro_pier.png", Vector2(110, 622), Vector2(1.5, 1.5), 4)
	if pier:
		pier.name = "RetiroPierOrigin"
	# Foreground sea shimmer / gentle drifting wave crests along boat lane
	var sea_span := int(route.total_km * px_per_km)
	for wx in range(320, sea_span - 240, 340):
		var kind := "wreck_debris_a.png" if (route.id == "R1" and wx > sea_span * 0.35 and (wx / 340) % 2 == 0) else ""
		if not kind.is_empty():
			var d := _spawn_prop(props_container, kind, Vector2(float(wx), 668.0 + float((wx % 3) * 8)), Vector2(1.15, 1.15), 6)
			if d:
				d.modulate.a = 0.85

func _populate_segment_elements(route: TravelRoute, seg: TravelSegment, x0: float, x1: float, persistence: TravelPersistence) -> void:
	var span := x1 - x0
	var seed_base := seg.id.hash()
	# Background coastal cliffs anchored smoothly behind path horizon
	if not boat_mode or route.id == "P3":
		var cliff_count := maxi(2, int(span / 460.0))
		for i in range(cliff_count):
			var cx := lerpf(x0 + 120.0, x1 - 120.0, (float(i) + 0.35) / float(cliff_count))
			var sc := 1.25 + 0.30 * sin(float(seed_base + i) * 1.7)
			var cliff := _spawn_prop(mid_landscape_container if boat_mode else cliffs_trees_container, "basalt_cliff_tall.png", Vector2(cx, 588.0 if not boat_mode else 528.0), Vector2(sc, sc), -18)
			if cliff and i % 3 == 1:
				cliff.modulate = Color(0.90, 0.93, 0.96)
			if route.id == "P1" and i % 2 == 0 and not boat_mode:
				# Safety rail perched along cliff-edge behind party (z_index -3 so heroes walk unobstructed in front)
				_spawn_prop(walk_path_container, "rail_wooden.png", Vector2(cx, PATH_Y - 18.0), Vector2(1.22, 1.22), -3)

	# 4 varied pine archetypes anchored solidly behind the path horizon (skip open northern sea R1.2-R1.4)
	if seg.biome_id in ["retiro_cliffs", "high_basalt_cliffs", "tidal_coves", "hot_springs"]:
		var tree_count := maxi(3, int(span / 260.0))
		for t in range(tree_count):
			var frac := (float(t) + 0.25 + 0.35 * fmod(absf(sin(float(seed_base + t * 13))), 1.0)) / float(tree_count)
			var tx := lerpf(x0 + 90.0, x1 - 90.0, clampf(frac, 0.05, 0.95))
			var arch: int = (t + absi(seed_base)) % 4
			var sc := 0.92 + 0.32 * fmod(absf(cos(float(seed_base + t))), 1.0)
			var pine := _spawn_prop(cliffs_trees_container, "pine_tree_%d.png" % arch, Vector2(tx, 585.0), Vector2(sc, sc), -12 + (t % 3), foliage_mat)
			if pine and t % 4 == 0 and not boat_mode:
				_spawn_prop(props_container, "fern_cluster.png", Vector2(tx + 46.0, 650.0), Vector2(0.95, 0.95), 4, foliage_mat)

		# Sparse low foreground foliage (leaves generous open center so heroes are never blocked!)
		if not boat_mode:
			var fg_count := maxi(2, int(span / 480.0))
			for f in range(fg_count):
				var fx := lerpf(x0 + 180.0, x1 - 180.0, (float(f) + 0.5) / float(fg_count))
				var fg_name := "reeds_tuft.png" if seg.biome_id == "tidal_coves" else ("fern_cluster.png" if f % 2 == 0 else "coastal_shrub.png")
				var fg := _spawn_prop(foreground_container, fg_name, Vector2(fx, 818.0 + float((f % 2) * 16)), Vector2(1.35, 1.35), 42, foliage_mat)
				if fg:
					fg.modulate.a = 0.86

	# Route/segment specific canonical landmarks (NEVER mirrored!)
	if seg.index_in_route == 0 and not boat_mode:
		_spawn_prop(cliffs_trees_container, "retiro_cloister.png", Vector2(210, 520), Vector2(1.62, 1.62), -10)
		_spawn_prop(props_container, "retiro_waypost.png", Vector2(360, 618), Vector2(1.18, 1.18), 5)

	if not seg.allow_camp_id.is_empty():
		var camp_x := lerpf(x0, x1, 0.42)
		_spawn_prop(props_container, "camp_canvas_props.png", Vector2(camp_x, 588), Vector2(1.1, 1.1), 3)

	if seg.biome_id == "tidal_coves" and not boat_mode:
		_spawn_prop(cliffs_trees_container, "sea_arch.png", Vector2(lerpf(x0, x1, 0.62), 558), Vector2(1.35, 1.35), -8)
		var wf_x := lerpf(x0, x1, 0.28)
		_spawn_prop(walk_path_container, "basalt_cliff_tall.png", Vector2(wf_x, 540), Vector2(1.25, 1.25), -9)
		_spawn_prop(walk_path_container, "cliff_waterfall.png", Vector2(wf_x, 545), Vector2(1.05, 1.05), -7)

	if seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID:
		var hs_x := lerpf(x0, x1, 0.52)
		var hs_y := 590.0 if boat_mode else 622.0
		_spawn_prop(props_container, "hot_springs_pool.png", Vector2(hs_x, hs_y), Vector2(1.35, 1.35), 2)

	# P1.4 Pleamar cliff 60m stairs descent seated into path edge
	if seg.id == "P1.4":
		_spawn_prop(walk_path_container, "pleamar_stairs_60m.png", Vector2(x1 - 240.0, 566.0), Vector2(1.50, 1.50), -2)

	# P2.4 or P3.4 Pleamar B1 sea cave entrance at destination
	if seg.id in ["P2.4", "P3.4"]:
		_spawn_prop(props_container, "pleamar_b1_cave.png", Vector2(x1 - 210.0, 520.0), Vector2(1.5, 1.5), 4)

	# R1.3 Dragon bones reef & R1.4 Compass Rose wreck obeying 8 narrative states!
	if seg.id == "R1.3":
		_spawn_prop(props_container, "dragon_bones_reef.png", Vector2(lerpf(x0, x1, 0.55), 535.0), Vector2(1.45, 1.45), 4)
	if seg.id == "R1.4":
		var n_state := String(persistence.pecio_state.get("narrative_state", "undiscovered"))
		if n_state != "vanished_forever":
			var wreck_tex_name := "compass_rose_ghost_mist.png" if n_state == "curse_broken_mist" else "compass_rose_wreck.png"
			var wreck := _spawn_prop(props_container, wreck_tex_name, Vector2(x1 - 260.0, 485.0), Vector2(1.55, 1.55), 5)
			if wreck:
				wreck.name = "CompassRoseWreckSprite"
			# Subtle reflection below hull in water
			var refl := _spawn_prop(props_container, wreck_tex_name, Vector2(x1 - 260.0, 745.0), Vector2(1.55, 0.65), 1, reflection_mat)
			if refl:
				refl.modulate.a = 0.42

	# Ambient coastal wildlife (gulls / crabs)
	for g in range(2):
		var gx := lerpf(x0 + 180.0, x1 - 180.0, float(g + 1) / 3.0)
		var gull := _spawn_prop(wildlife_container, "wildlife_gull.png", Vector2(gx, 220.0 + float(g) * 42.0), Vector2(0.95, 0.95), 25)
		if gull:
			_wildlife_items.append({"node": gull, "kind": "gull", "anchor": gull.position, "phase": float(g) * 2.1 + float(seed_base % 5)})
	if seg.biome_id == "tidal_coves" and not boat_mode:
		var crab := _spawn_prop(wildlife_container, "wildlife_crab.png", Vector2(lerpf(x0, x1, 0.48), 702.0), Vector2(1.0, 1.0), 22)
		if crab:
			_wildlife_items.append({"node": crab, "kind": "crab", "anchor": crab.position, "phase": 0.6})

func _spawn_prop(parent: Node2D, tex_name: String, pos: Vector2, sc: Vector2, z_idx: int, mat: Material = null) -> Sprite2D:
	var tex := _load_art(tex_name)
	if tex == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var parallax_parent := parent.get_parent() as Parallax2D
	var sx := parallax_parent.scroll_scale.x if parallax_parent != null else 1.0
	sp.position = Vector2(pos.x * sx, pos.y)
	sp.scale = sc
	sp.z_index = z_idx
	if mat != null:
		sp.material = mat
	parent.add_child(sp)
	return sp

func update_visuals(dt: float, cam_pos: Vector2, seg: TravelSegment, clock: TravelClock, weather: TravelWeather, tide: TravelTide, presentation: TravelPresentation) -> Dictionary:
	# Sky and ocean live on scroll_scale=1 layers tracked cleanly to active Camera2D world X
	if sky_rect:
		sky_rect.position = Vector2(cam_pos.x - 1300.0, cam_pos.y - 520.0)
	if ocean_rect:
		var tide_shift_y := 0.0
		if boat_mode:
			tide_shift_y = HORIZON_Y + 22.0 - tide.water_height_norm * 14.0
		elif seg and seg.tidal_risk:
			tide_shift_y = HORIZON_Y + 95.0 - tide.water_height_norm * 58.0
		else:
			tide_shift_y = HORIZON_Y + 12.0
		ocean_rect.position = Vector2(cam_pos.x - 1300.0, tide_shift_y)
		_water_level_px = tide_shift_y

	var biome_id := seg.biome_id if seg else "retiro_cliffs"
	var grad: Dictionary = BIOME_GRADIENTS.get(biome_id, BIOME_GRADIENTS["retiro_cliffs"])
	var darkness := clock.get_ambient_darkness()
	var phase := clock.get_day_phase()

	var zen: Color = grad["zenith_day"]
	var hor: Color = grad["horizon_day"]
	var sun_col := Color(1.0, 0.94, 0.78)
	var cel_uv := Vector2(0.72, 0.28)
	var stars := 0.0
	if phase == TravelTypes.DayPhase.DAWN:
		zen = zen.lerp(Color("#4c4678"), 0.55)
		hor = hor.lerp(Color("#f3a878"), 0.68)
		sun_col = Color("#ffcf84")
		cel_uv = Vector2(0.24, 0.52)
		stars = 0.25
	elif phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK]:
		zen = zen.lerp(Color("#2a2448"), 0.72)
		hor = hor.lerp(Color("#e87c54"), 0.75)
		sun_col = Color("#ff9852")
		cel_uv = Vector2(0.78, 0.56)
		stars = 0.35 if phase == TravelTypes.DayPhase.DUSK else 0.1
	elif phase == TravelTypes.DayPhase.NIGHT:
		zen = Color("#0c1324")
		hor = Color("#1e314d")
		sun_col = Color("#cfe2ff")
		cel_uv = Vector2(0.66, 0.24)
		stars = 0.92

	if sky_mat:
		sky_mat.set_shader_parameter("zenith_color", zen)
		sky_mat.set_shader_parameter("horizon_color", hor)
		sky_mat.set_shader_parameter("sun_color", sun_col)
		sky_mat.set_shader_parameter("celestial_uv", cel_uv)
		sky_mat.set_shader_parameter("star_strength", stars * (1.0 - weather.rain_amount * 0.8))
		sky_mat.set_shader_parameter("overcast_amount", clampf(weather.intensity * 0.7 + weather.fog_density * 0.4, 0.0, 1.0))
		sky_mat.set_shader_parameter("storm_flash", weather.storm_flash)

	var ws: Color = (grad["water_shallow"] as Color).lerp(Color("#153546"), darkness * 0.65)
	var wd: Color = (grad["water_deep"] as Color).lerp(Color("#071420"), darkness * 0.75)
	if ocean_mat:
		ocean_mat.set_shader_parameter("shallow_color", ws)
		ocean_mat.set_shader_parameter("deep_color", wd)
		ocean_mat.set_shader_parameter("choppiness", weather.get_wave_choppiness() + (0.25 if seg and seg.tidal_risk else 0.0))
		ocean_mat.set_shader_parameter("tide_height", tide.water_height_norm)
		ocean_mat.set_shader_parameter("sun_glint", clampf(1.0 - weather.rain_amount * 0.7 - darkness * 0.4, 0.25, 1.0))
		ocean_mat.set_shader_parameter("pleamar_iridescence", 0.78 if (seg and seg.id in ["P2.4", "P3.4"]) else (0.35 if seg and seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID else 0.0))
		ocean_mat.set_shader_parameter("horizon_sun_x", cel_uv.x)

	var env_tint: Color = grad["tint_day"]
	if phase in [TravelTypes.DayPhase.SUNSET, TravelTypes.DayPhase.DUSK]:
		env_tint = env_tint.lerp(Color("#ffb98a"), 0.45)
	elif phase == TravelTypes.DayPhase.DAWN:
		env_tint = env_tint.lerp(Color("#ffd6b8"), 0.35)
	elif phase == TravelTypes.DayPhase.NIGHT:
		env_tint = env_tint.lerp(Color("#6a82ad"), 0.58)
	if weather.current_kind in [TravelTypes.WeatherKind.RAIN, TravelTypes.WeatherKind.STORM]:
		env_tint = env_tint.lerp(Color("#8ca0b5"), 0.35)

	if foliage_mat:
		foliage_mat.set_shader_parameter("wind_strength", maxf(weather.wind_strength, seg.wind_strength if seg else 0.25))
		foliage_mat.set_shader_parameter("env_tint", env_tint)
		foliage_mat.set_shader_parameter("darkness", darkness)

	if atmo_mat:
		atmo_mat.set_shader_parameter("fog_veil", clampf(weather.fog_density + (seg.mist_density if seg else 0.08), 0.04, 0.55))
		atmo_mat.set_shader_parameter("fog_color", hor.lerp(Color("#8899aa"), weather.intensity * 0.5))
		atmo_mat.set_shader_parameter("god_rays_strength", 0.20 * (1.0 - darkness) * (1.0 - weather.rain_amount))
		atmo_mat.set_shader_parameter("vignette_strength", 0.22 + (0.14 if darkness > 0.5 else 0.0))
		atmo_mat.set_shader_parameter("letterbox_ratio", presentation.letterbox_ratio * 0.11 if presentation else 0.0)

	# Viewport-culled particles
	if rain_particles:
		rain_particles.emitting = weather.rain_amount > 0.2
		rain_particles.modulate.a = clampf(weather.rain_amount, 0.05, 1.0)
	if mist_particles:
		mist_particles.emitting = weather.fog_density > 0.12 or (seg != null and seg.mist_density > 0.15)
	if spore_particles:
		spore_particles.emitting = darkness > 0.35 or (seg != null and seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID)

	# Animate environmental wildlife
	var t_sec := Time.get_ticks_msec() * 0.001
	for item in _wildlife_items:
		var node: Sprite2D = item["node"]
		var anchor: Vector2 = item["anchor"]
		var ph := float(item["phase"])
		if String(item["kind"]) == "gull":
			node.position = anchor + Vector2(sin(t_sec * 0.65 + ph) * 34.0, cos(t_sec * 1.3 + ph) * 9.0)
		elif String(item["kind"]) == "crab":
			node.position = anchor + Vector2(sin(t_sec * 0.9 + ph) * 18.0, 0.0)

	return {
		"env_tint": env_tint,
		"wetness": weather.rain_amount,
		"darkness": darkness,
		"rim_color": sun_col,
	}
