extends SceneTree
## CORRECCIÓN 02 + VFX/WOOD UPGRADE: Offline Multi-Angle 3D-to-2D Rowboat Capture & Stylizer.
## Reuses the canonical 3D expedition oak rowboat (prototypes/godot-retiro/scripts/rowboat_model.gd)
## AND real CC0 Poly Haven wood grain textures from prototypes/godot-pecio/assets/textures/
## (`rough_wood_diff_1k.png`, `old_wood_floor_diff_1k.png`) to synthesize rich clinker-oak PBR
## materials (albedo + normal + roughness), welded smooth hull shading, forged iron rivets,
## wooden rowlock chocks, plus matching HD oak oar (`v4_rowboat_oar.png`) and maritime lantern
## (`v4_rowboat_lantern.png`) sprites harmonized directly with `v3_rowboat_hull.png`.

const RowboatModel = preload("res://scripts/rowboat_model.gd")

const ANGLES := [
	{"deg": 0.0,   "slug": "00", "yaw_deg": 0.0},
	{"deg": 11.25, "slug": "11", "yaw_deg": 11.25},
	{"deg": 22.5,  "slug": "22", "yaw_deg": 22.5},
	{"deg": 33.75, "slug": "33", "yaw_deg": 33.75},
	{"deg": 45.0,  "slug": "45", "yaw_deg": 45.0},
	{"deg": 56.25, "slug": "56", "yaw_deg": 56.25},
	{"deg": 67.5,  "slug": "67", "yaw_deg": 67.5},
	{"deg": 78.75, "slug": "78", "yaw_deg": 78.75},
	{"deg": 90.0,  "slug": "90", "yaw_deg": 90.0},
]

# Davit hook in canonical boat 3D space (bow +X, up +Y, starboard +Z)
const DAVIT_FOOT_3D := Vector3(1.88, 0.56, 0.0)
const DAVIT_HOOK_3D := Vector3(2.38, 1.38, 0.0)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := ProjectSettings.globalize_path("res://../godot-travel/assets/art/v4_3d2d/boat_angles")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
	DirAccess.make_dir_recursive_absolute(out_dir)

	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1.0
	root.transparent_bg = true
	root.size = Vector2i(640, 384)
	RenderingServer.set_default_clear_color(Color(0.0, 0.0, 0.0, 0.0))

	var stage := Node3D.new()
	stage.name = "BoatAngleStage"
	root.add_child(stage)
	current_scene = stage

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8d7e4")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	we.environment = env
	stage.add_child(we)

	# Warm directional maritime sun catching clinker strakes & gunwale bevels
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("#fff1da")
	key_light.light_energy = 1.95
	key_light.shadow_enabled = true
	key_light.shadow_opacity = 0.48
	key_light.shadow_bias = 0.02
	key_light.rotation_degrees = Vector3(-44.0, -34.0, 0.0)
	stage.add_child(key_light)

	# Cool sea-sky fill light illuminating shaded flank & cockpit interior planks
	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color("#8fb4d4")
	fill_light.light_energy = 0.52
	fill_light.rotation_degrees = Vector3(-22.0, 64.0, 0.0)
	stage.add_child(fill_light)

	# Subtle warm rim / back-edge catch so curved stern & bow flare separate cleanly
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color("#e8d3b3")
	rim_light.light_energy = 0.44
	rim_light.rotation_degrees = Vector3(-16.0, 148.0, 0.0)
	stage.add_child(rim_light)

	# Load genuine CC0 Poly Haven wood grain textures already present in the repository
	var rough_wood_img := _load_repo_image([
		"res://../godot-pecio/assets/textures/rough_wood_diff_1k.png",
		"res://assets/textures/wood-planks-dark.webp",
	])
	var floor_wood_img := _load_repo_image([
		"res://../godot-pecio/assets/textures/old_wood_floor_diff_1k.png",
		"res://../godot-pecio/assets/textures/rough_wood_diff_1k.png",
	])
	print("WOOD_SOURCES rough=", rough_wood_img != null, " floor=", floor_wood_img != null)

	# Synthesize clinker oak PBR maps (albedo + normal + roughness) harmonized with v3_rowboat_hull.png
	var hull_pbr := _build_clinker_hull_pbr(rough_wood_img, floor_wood_img, 512)
	var thwart_pbr := _build_plank_wood_pbr(rough_wood_img, floor_wood_img, 512, 3, Color("#987756"), 0.82)
	var inner_pbr := _build_plank_wood_pbr(rough_wood_img, floor_wood_img, 512, 5, Color("#7c5d41"), 0.90)
	var trim_pbr := _build_plank_wood_pbr(rough_wood_img, floor_wood_img, 256, 2, Color("#6e5137"), 0.72)

	var mat_hull := StandardMaterial3D.new()
	mat_hull.albedo_color = Color("#e8d5bd")
	mat_hull.albedo_texture = hull_pbr["albedo"]
	mat_hull.normal_enabled = true
	mat_hull.normal_texture = hull_pbr["normal"]
	mat_hull.normal_scale = 1.32
	mat_hull.roughness = 1.0
	mat_hull.roughness_texture = hull_pbr["roughness"]
	mat_hull.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat_hull.metallic = 0.02
	mat_hull.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var mat_thwart := StandardMaterial3D.new()
	mat_thwart.albedo_color = Color("#b49c80")
	mat_thwart.albedo_texture = thwart_pbr["albedo"]
	mat_thwart.normal_enabled = true
	mat_thwart.normal_texture = thwart_pbr["normal"]
	mat_thwart.normal_scale = 1.15
	mat_thwart.roughness = 0.78
	mat_thwart.metallic = 0.02
	mat_thwart.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var mat_inner := StandardMaterial3D.new()
	mat_inner.albedo_color = Color("#b89c7c")
	mat_inner.albedo_texture = inner_pbr["albedo"]
	mat_inner.normal_enabled = true
	mat_inner.normal_texture = inner_pbr["normal"]
	mat_inner.normal_scale = 1.25
	mat_inner.roughness = 0.84
	mat_inner.metallic = 0.02
	mat_inner.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_color = Color("#c8ad8d")
	mat_trim.albedo_texture = trim_pbr["albedo"]
	mat_trim.normal_enabled = true
	mat_trim.normal_texture = trim_pbr["normal"]
	mat_trim.normal_scale = 1.10
	mat_trim.roughness = 0.72
	mat_trim.metallic = 0.03
	mat_trim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color("#3e454e")
	mat_iron.roughness = 0.36
	mat_iron.metallic = 0.78

	var mat_rivet := StandardMaterial3D.new()
	mat_rivet.albedo_color = Color("#6b7480")
	mat_rivet.roughness = 0.28
	mat_rivet.metallic = 0.85

	# Also generate matching HD oak oar (`v4_rowboat_oar.png`) and brass/iron lantern (`v4_rowboat_lantern.png`)
	var hd_oar := _generate_hd_oar_image(rough_wood_img)
	hd_oar.save_png(out_dir.path_join("v4_rowboat_oar.png"))
	var hd_lantern := _generate_hd_lantern_image()
	hd_lantern.save_png(out_dir.path_join("v4_rowboat_lantern.png"))
	print("HD_PROPS_GENERATED oar=", hd_oar.get_size(), " lantern=", hd_lantern.get_size())

	var boat_root := Node3D.new()
	boat_root.name = "CanonicalRowboat3D"
	stage.add_child(boat_root)
	var oars := RowboatModel.populate(boat_root, mat_hull, mat_inner, mat_trim, mat_iron)
	# Hide 3D oars (animated dynamically in 2D synced with painted crew hands)
	for o in oars:
		o.visible = false
	# Hide static 3D yellow box lantern & apply dedicated rich plank material to thwarts/seats/decks
	for ch in boat_root.get_children():
		if ch.name == "BowLantern" or ch.name == "BowLanternCap":
			ch.visible = false
		elif ch is MeshInstance3D and (ch.name.begins_with("BoatThwart_") or ch.name == "BoatSternSeat" or ch.name == "BoatBowDeck"):
			var mi_seat := ch as MeshInstance3D
			mi_seat.scale.z *= 0.82
			mi_seat.material_override = mat_thwart

	# Smooth faceted hull triangles & enrich height-based oak patina (wet keel + cockpit AO + sunlit gunwale)
	_enhance_hull_mesh_for_capture(boat_root, mat_hull)

	# Curved solid stern transom panel matching exact stern cross-section with rich horizontal oak strakes
	var transom_mi := _build_curved_stern_transom(mat_inner, mat_trim)
	boat_root.add_child(transom_mi)

	# Bow & stern forged iron corner plates with raised rivets + wooden rowlock chocks matching v3_rowboat_hull.png
	_add_iron_fittings_and_chocks(boat_root, mat_iron, mat_rivet, mat_trim)

	# Single wooden bow lantern davit post + diagonal brace + top arm + iron bands (rotates faithfully in 3D!)
	var davit_root := _build_bow_davit(mat_trim, mat_thwart, mat_iron, mat_rivet)
	boat_root.add_child(davit_root)

	# Unshaded chroma-key holdout material (magenta -> alpha=0)
	var hold_mat := StandardMaterial3D.new()
	hold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hold_mat.albedo_color = Color(1.0, 0.0, 1.0, 1.0)
	hold_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Waterline holdout plane just below y = -0.015 so keel meets water smoothly with zero stray edge pixels
	var sea_cut := MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(28.0, 28.0)
	sea_cut.mesh = spm
	sea_cut.position = Vector3(0.0, -0.012, 0.0)
	sea_cut.material_override = hold_mat
	stage.add_child(sea_cut)

	# Volumetric interior holdout shell for Pass 2 (`_front.png`)
	var cockpit_hold := _build_interior_cockpit_holdout(hold_mat)
	cockpit_hold.visible = false
	boat_root.add_child(cockpit_hold)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 25.0
	cam.near = 0.2
	cam.far = 80.0
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 2.72, 10.2), Vector3(0.0, 0.28, 0.0), Vector3.UP)
	cam.make_current()

	var manifest := {
		"version": 3,
		"source_model": "prototypes/godot-shared/rowboat/rowboat_model.gd",
		"wood_sources": ["prototypes/godot-pecio/assets/textures/rough_wood_diff_1k.png", "prototypes/godot-pecio/assets/textures/old_wood_floor_diff_1k.png"],
		"hull_length_m": RowboatModel.HALF_LENGTH * 2.0,
		"hull_beam_m": RowboatModel.HALF_BEAM * 2.0,
		"canvas_size": [640, 384],
		"angle_step_deg": 11.25,
		"angles": {},
	}

	for spec in ANGLES:
		var slug: String = String(spec["slug"])
		var yaw_deg: float = float(spec["yaw_deg"])
		boat_root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

		# Pass 1: Full boat hull + textured interior + curved transom + 3D davit post
		cockpit_hold.visible = false
		davit_root.visible = true
		await _wait_frames(3)
		var full_img := _grab_clean()
		var stylized_full := _stylize_boat_hd2d(full_img)
		var full_name := "v4_boat_angle_%s.png" % slug
		stylized_full.save_png(out_dir.path_join(full_name))

		# Pass 2: Camera-side near hull gunwale + stern transom occlusion layer
		cockpit_hold.visible = true
		davit_root.visible = false
		await _wait_frames(3)
		var front_img := _grab_clean()
		var stylized_front := _stylize_boat_hd2d(front_img)
		var front_name := "v4_boat_angle_%s_front.png" % slug
		stylized_front.save_png(out_dir.path_join(front_name))

		var used := stylized_full.get_used_rect()
		var vp_sz := cam.get_viewport().get_visible_rect().size
		var img_sz := Vector2(stylized_full.get_size())
		var to_img := Vector2(img_sz.x / maxf(1.0, vp_sz.x), img_sz.y / maxf(1.0, vp_sz.y))
		var half_img := img_sz * 0.5

		var seat_px := []
		var bench_anchors: Array[Vector3] = [
			Vector3(0.0, 0.455, 0.0),    # [0] Center rowing thwart
			Vector3(-0.98, 0.425, 0.0),  # [1] Aft passenger thwart
			Vector3(0.76, 0.425, 0.0),   # [2] Bow passenger thwart
			Vector3(-1.72, 0.435, 0.0),  # [3] Stern seat
		]
		for sp3: Vector3 in bench_anchors:
			var w3 := boat_root.global_transform * sp3
			var p2 := cam.unproject_position(w3) * to_img - half_img
			var cam_d := cam.global_position.distance_to(w3)
			seat_px.append({"x": snappedf(p2.x, 0.1), "y": snappedf(p2.y, 0.1), "cam_dist": snappedf(cam_d, 0.01)})

		var hook_w := boat_root.global_transform * DAVIT_HOOK_3D
		var hook_p2 := cam.unproject_position(hook_w) * to_img - half_img
		var hook_d := cam.global_position.distance_to(hook_w)
		var foot_w := boat_root.global_transform * DAVIT_FOOT_3D
		var foot_p2 := cam.unproject_position(foot_w) * to_img - half_img

		var rp_w := boat_root.global_transform * Vector3(-0.42, 0.57, -RowboatModel.HALF_BEAM * 0.96)
		var rs_w := boat_root.global_transform * Vector3(-0.42, 0.57,  RowboatModel.HALF_BEAM * 0.96)
		var row_port_p2 := cam.unproject_position(rp_w) * to_img - half_img
		var row_stbd_p2 := cam.unproject_position(rs_w) * to_img - half_img
		var row_port_d := cam.global_position.distance_to(rp_w)
		var row_stbd_d := cam.global_position.distance_to(rs_w)

		var water_p2 := cam.unproject_position(boat_root.global_transform * Vector3(0.0, -0.02, 0.0)) * to_img - half_img
		var bow_w := boat_root.global_transform * Vector3(RowboatModel.HALF_LENGTH, 0.25, 0.0)
		var stern_w := boat_root.global_transform * Vector3(-RowboatModel.HALF_LENGTH, 0.25, 0.0)
		var bow_p2 := cam.unproject_position(bow_w) * to_img - half_img
		var stern_p2 := cam.unproject_position(stern_w) * to_img - half_img

		var c0 := cam.unproject_position(Vector3(0.0, 0.30, 0.0)) * to_img
		var c1 := cam.unproject_position(Vector3(1.0, 0.30, 0.0)) * to_img
		var px_per_m := absf(c1.x - c0.x)

		manifest["angles"][slug] = {
			"deg": float(spec["deg"]),
			"hull": full_name,
			"front": front_name,
			"seats": seat_px,
			"lantern": [snappedf(hook_p2.x, 0.1), snappedf(hook_p2.y, 0.1)],
			"lantern_hook": [snappedf(hook_p2.x, 0.1), snappedf(hook_p2.y, 0.1), snappedf(hook_d, 0.01)],
			"lantern_foot": [snappedf(foot_p2.x, 0.1), snappedf(foot_p2.y, 0.1)],
			"rowlock_port": [snappedf(row_port_p2.x, 0.1), snappedf(row_port_p2.y, 0.1), snappedf(row_port_d, 0.01)],
			"rowlock_stbd": [snappedf(row_stbd_p2.x, 0.1), snappedf(row_stbd_p2.y, 0.1), snappedf(row_stbd_d, 0.01)],
			"bow_px": [snappedf(bow_p2.x, 0.1), snappedf(bow_p2.y, 0.1)],
			"stern_px": [snappedf(stern_p2.x, 0.1), snappedf(stern_p2.y, 0.1)],
			"waterline_y": snappedf(water_p2.y, 0.1),
			"px_per_m": snappedf(px_per_m, 0.05),
			"used_width_px": used.size.x,
			"used_height_px": used.size.y,
		}
		print("BOAT_ANGLE_CAPTURED deg=", spec["deg"], " slug=", slug, " px_per_m=", snappedf(px_per_m, 0.05), " used=", used.size, " wl_y=", snappedf(water_p2.y, 0.1))

	var f := FileAccess.open(out_dir.path_join("boat_angles_manifest.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(manifest, "\t"))
		f.close()
	print("CAPTURE_BOAT_ANGLES_DONE dir=", out_dir, " count=", ANGLES.size())
	quit(0)

func _load_repo_image(candidates: Array) -> Image:
	for p_v in candidates:
		var ap := ProjectSettings.globalize_path(String(p_v))
		if FileAccess.file_exists(ap):
			var im := Image.load_from_file(ap)
			if im != null and not im.is_empty():
				im.convert(Image.FORMAT_RGBA8)
				return im
	return null

func _sample_grain_luma(img: Image, u: float, v: float, rotate_90: bool) -> float:
	if img == null:
		return 0.5
	var w := img.get_width()
	var h := img.get_height()
	var su := fposmod(v if rotate_90 else u, 1.0)
	var sv := fposmod(u if rotate_90 else v, 1.0)
	var x := clampi(int(su * float(w - 1)), 0, w - 1)
	var y := clampi(int(sv * float(h - 1)), 0, h - 1)
	var c := img.get_pixel(x, y)
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114

func _build_clinker_hull_pbr(rough_img: Image, floor_img: Image, sz: int) -> Dictionary:
	## Synthesizes rich weathered clinker oak strakes (albedo + normal + roughness) from real CC0 oak grain.
	## 8 overlapping horizontal strakes per UV tile -> ~5 visible clinker planks from gunwale to keel,
	## matching `v3_rowboat_hull.png` strakes, dark caulked seams, staggered vertical butt joints & forged nails.
	var albedo := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rough := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)

	const STRAKES := 8
	const STRAKE_TINTS: Array[Color] = [
		Color("#ab8662"), Color("#997654"), Color("#b58f69"), Color("#8e6c4c"),
		Color("#a5805d"), Color("#937150"), Color("#af8a65"), Color("#876648"),
	]
	const BUTT_POSITIONS: Array[float] = [0.27, 0.71, 0.44, 0.86, 0.18, 0.62, 0.35, 0.79]

	for y in range(sz):
		var v := float(y) / float(sz)
		var vf := v * float(STRAKES)
		var s_idx := clampi(int(floor(vf)), 0, STRAKES - 1)
		var sv := vf - float(s_idx) # 0 = top edge of strake, 1 = bottom overlapping lip
		var base_col: Color = STRAKE_TINTS[s_idx]
		var butt_u: float = BUTT_POSITIONS[s_idx]
		var u_shift := float(s_idx) * 0.317

		# Clinker overlap profile: sharp recessed caulk seam at sv ~ 0.0..0.09, raised bevel edge at sv ~ 0.82..0.94
		var seam_dark := 1.0 - smoothstep(0.0, 0.085, sv) + smoothstep(0.93, 1.0, sv) * 0.85
		seam_dark = clampf(seam_dark, 0.0, 1.0)
		var lip_bevel := exp(-pow((sv - 0.15) / 0.09, 2.0)) * 0.16 - exp(-pow((sv - 0.88) / 0.08, 2.0)) * 0.10
		var strake_slope_h := lerpf(0.28, 0.86, sv) - seam_dark * 0.58

		for x in range(sz):
			var u := float(x) / float(sz)
			# Sample genuine rotated oak grain (runs horizontally along plank length) + weathered floor patina
			var g_rough := _sample_grain_luma(rough_img, u * 1.15 + u_shift, sv * 0.22 + float(s_idx) * 0.13, true)
			var g_floor := _sample_grain_luma(floor_img, u * 0.90 + u_shift * 0.5, v * 0.85, false)
			var grain := clampf((g_rough - 0.44) * 2.15 + (g_floor - 0.38) * 0.65, -0.42, 0.42)
			# Fine horizontal wood fiber striations for crisp readability at 2D sprite scale
			var fine_fiber := sin((sv * 22.0 + sin(u * TAU * 2.0 + float(s_idx)) * 0.8) * PI) * 0.035

			# Vertical plank butt joint + pair of forged iron rivets on either side of the joint
			var du := absf(fposmod(u - butt_u + 0.5, 1.0) - 0.5)
			var butt_seam := 1.0 - smoothstep(0.002, 0.009, du)
			var nail := 0.0
			for nail_du: float in [-0.022, 0.022]:
				for nail_sv: float in [0.28, 0.72]:
					var nd := Vector2((fposmod(u - (butt_u + nail_du) + 0.5, 1.0) - 0.5) * 8.0, (sv - nail_sv) * 1.0).length()
					nail = maxf(nail, 1.0 - smoothstep(0.045, 0.085, nd))

			var shade := 1.0 + grain * 0.58 + fine_fiber + lip_bevel
			var col := Color(
				clampf(base_col.r * shade, 0.0, 1.0),
				clampf(base_col.g * shade * (1.0 - maxf(0.0, -grain) * 0.12), 0.0, 1.0),
				clampf(base_col.b * shade * (1.0 - maxf(0.0, -grain) * 0.18), 0.0, 1.0),
				1.0
			)
			# Dark pitch caulking inside clinker lap seams & vertical butt joints
			var caulk := clampf(maxf(seam_dark * 0.92, butt_seam * 0.82), 0.0, 1.0)
			col = col.lerp(Color("#1d1008"), caulk)
			# Forged iron nail heads
			if nail > 0.05:
				col = col.lerp(Color("#252324"), nail * 0.88)

			albedo.set_pixel(x, y, col)
			var h_val := strake_slope_h + grain * 0.26 + fine_fiber * 0.5 - butt_seam * 0.36 + nail * 0.22
			heights[y * sz + x] = h_val
			var r_val := clampf(0.76 - grain * 0.22 + caulk * 0.18 - nail * 0.35, 0.32, 0.96)
			rough.set_pixel(x, y, Color(r_val, r_val, r_val, 1.0))

	var normal_img := _height_to_normal(heights, sz, 2.35)
	return {
		"albedo": ImageTexture.create_from_image(albedo),
		"normal": ImageTexture.create_from_image(normal_img),
		"roughness": ImageTexture.create_from_image(rough),
	}

func _build_plank_wood_pbr(rough_img: Image, floor_img: Image, sz: int, plank_count: int, tint: Color, seam_strength: float) -> Dictionary:
	## Synthesizes rich weathered plank oak (for thwarts, interior floorboards, stern transom & davit post).
	var albedo := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)

	for y in range(sz):
		var v := float(y) / float(sz)
		var vf := v * float(plank_count)
		var p_idx := clampi(int(floor(vf)), 0, maxi(0, plank_count - 1))
		var pv := vf - float(p_idx)
		var p_var := 1.0 + (float((p_idx * 37) % 11) - 5.0) * 0.022
		var seam := clampf((1.0 - smoothstep(0.0, 0.055, pv)) + smoothstep(0.945, 1.0, pv), 0.0, 1.0) * seam_strength
		var u_shift := float(p_idx) * 0.41

		for x in range(sz):
			var u := float(x) / float(sz)
			var g_rough := _sample_grain_luma(rough_img, u + u_shift, pv * 0.30 + float(p_idx) * 0.17, true)
			var g_floor := _sample_grain_luma(floor_img, u + u_shift * 0.3, v, false)
			var grain := clampf((g_rough - 0.44) * 2.0 + (g_floor - 0.38) * 0.7, -0.40, 0.40)
			var edge_hi := exp(-pow((pv - 0.11) / 0.07, 2.0)) * 0.11
			var shade := p_var * (1.0 + grain * 0.52 + edge_hi)
			var col := Color(
				clampf(tint.r * shade, 0.0, 1.0),
				clampf(tint.g * shade, 0.0, 1.0),
				clampf(tint.b * shade, 0.0, 1.0),
				1.0
			).lerp(Color("#1f1209"), seam * 0.85)
			albedo.set_pixel(x, y, col)
			heights[y * sz + x] = 0.55 + grain * 0.30 - seam * 0.45

	var normal_img := _height_to_normal(heights, sz, 1.90)
	return {
		"albedo": ImageTexture.create_from_image(albedo),
		"normal": ImageTexture.create_from_image(normal_img),
	}

func _height_to_normal(heights: PackedFloat32Array, sz: int, strength: float) -> Image:
	var nimg := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var ym := (y - 1 + sz) % sz
		var yp := (y + 1) % sz
		for x in range(sz):
			var xm := (x - 1 + sz) % sz
			var xp := (x + 1) % sz
			var dx := (heights[y * sz + xp] - heights[y * sz + xm]) * strength
			var dy := (heights[yp * sz + x] - heights[ym * sz + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			nimg.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	return nimg

func _enhance_hull_mesh_for_capture(boat_root: Node3D, mat_hull: StandardMaterial3D) -> void:
	## Smooths flat-faceted normals on BoatHullMesh (preserving sharp gunwale/transom creases)
	## and enriches vertex colors with wet darkened lower waterline patina + warm sunlit gunwales + deep cockpit AO.
	var hull_mi := boat_root.get_node_or_null("BoatHullMesh") as MeshInstance3D
	if hull_mi == null or not (hull_mi.mesh is ArrayMesh):
		return
	var am := hull_mi.mesh as ArrayMesh
	if am.get_surface_count() == 0:
		return
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(am, 0) != OK:
		return

	# Group vertices by quantized 3D position to weld smooth normals where face angles agree (< 62 deg)
	var v_count := mdt.get_vertex_count()
	var buckets: Dictionary = {}
	for vi in range(v_count):
		var p := mdt.get_vertex(vi)
		var key := Vector3i(roundi(p.x * 200.0), roundi(p.y * 200.0), roundi(p.z * 200.0))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(vi)

	var smooth_normals: Array[Vector3] = []
	smooth_normals.resize(v_count)
	for vi in range(v_count):
		var n0 := mdt.get_vertex_normal(vi).normalized()
		var p := mdt.get_vertex(vi)
		var key := Vector3i(roundi(p.x * 200.0), roundi(p.y * 200.0), roundi(p.z * 200.0))
		var acc := n0
		var group: Array = buckets.get(key, [])
		for oi_v in group:
			var oi := int(oi_v)
			if oi == vi:
				continue
			var n1 := mdt.get_vertex_normal(oi).normalized()
			if n0.dot(n1) > 0.46:
				acc += n1
		smooth_normals[vi] = acc.normalized() if acc.length_squared() > 0.0001 else n0

	for vi in range(v_count):
		var p := mdt.get_vertex(vi)
		var n := smooth_normals[vi]
		mdt.set_vertex_normal(vi, n)
		# Determine outer vs inner surface via outward normal dot product with lateral position
		var outward := (p.z * n.z) >= -0.02
		var y_norm := clampf((p.y + 0.14) / 0.80, 0.0, 1.0)
		var col: Color
		if outward:
			# Wet salt-darkened keel bottom -> weathered driftwood oak flanks -> sunlit gunwale top (matches v3_rowboat_hull.png)
			var wet_dark := Color("#614834")
			var mid_oak := Color("#c6a47e")
			var sun_rail := Color("#dec09a")
			col = wet_dark.lerp(mid_oak, smoothstep(0.04, 0.42, y_norm)).lerp(sun_rail, smoothstep(0.65, 0.98, y_norm))
		else:
			# Deep shadowed interior cockpit planks grounding seated heroes inside the boat
			col = Color("#523c2a").lerp(Color("#a78868"), smoothstep(0.14, 0.95, y_norm))
		mdt.set_vertex_color(vi, col)

	var new_mesh := ArrayMesh.new()
	mdt.commit_to_surface(new_mesh)
	# Generate tangents so PBR normal map illuminates clinker strakes & oak wood fibers accurately!
	var st := SurfaceTool.new()
	st.create_from(new_mesh, 0)
	st.generate_tangents()
	hull_mi.mesh = st.commit()

	var hull_mat := mat_hull.duplicate() as StandardMaterial3D
	hull_mat.vertex_color_use_as_albedo = true
	hull_mat.vertex_color_is_srgb = true
	hull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hull_mi.material_override = hull_mat

func _generate_hd_oar_image(rough_img: Image) -> Image:
	## Generates a crisp 272x96 HD-2D wooden oak oar aligned 1:1 with OAR_GRIP=(32,24) -> OAR_TIP=(256,72),
	## complete with real rotated oak grain, ergonomic handle, oiled leather rowlock collar & carved blade spine!
	var w := 272
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var p0 := Vector2(32.0, 24.0)
	var p1 := Vector2(256.0, 72.0)
	var axis := (p1 - p0).normalized()
	var perp := Vector2(-axis.y, axis.x)
	var total_len := p0.distance_to(p1) # ~229.1 px
	var ink := Color("#1e110a")

	for y in range(h):
		for x in range(w):
			var pt := Vector2(float(x), float(y)) - p0
			var along := pt.dot(axis)
			var across := pt.dot(perp)
			var t := along / total_len
			if t < -0.055 or t > 1.035:
				continue

			# Half-width profile along oar length: handle -> loom -> collar -> tapered throat -> broad carved blade
			var half_w := 5.2
			if t < -0.048 or t > 1.018:
				continue
			if t < 0.0:
				# Rounded pommel cap closing cleanly to 0 at t = -0.048
				var et := clampf(-t / 0.048, 0.0, 1.0)
				half_w = 5.2 * sqrt(maxf(0.0, 1.0 - et * et))
			elif t < 0.16:
				# Ergonomic hand grip slightly narrower in middle
				half_w = lerpf(5.0, 5.8, smoothstep(0.04, 0.16, t))
			elif t < 0.65:
				# Sturdy tapered shaft loom + slightly thicker leather collar wrap at rowlock wear zone (0.34..0.46)
				half_w = lerpf(5.8, 6.2, smoothstep(0.16, 0.65, t))
				if t >= 0.33 and t <= 0.47:
					half_w += 1.45 * sin(clampf((t - 0.33) / 0.14, 0.0, 1.0) * PI)
			else:
				# Graceful nautical spoon paddle blade closing cleanly to 0 at t = 1.018
				var bt := clampf((t - 0.65) / 0.368, 0.0, 1.0)
				if bt < 0.72:
					half_w = lerpf(6.0, 17.8, smoothstep(0.0, 0.72, bt))
				else:
					var tip_t := clampf((bt - 0.72) / 0.28, 0.0, 1.0)
					half_w = 17.8 * sqrt(maxf(0.0, 1.0 - tip_t * tip_t))

			var dist_edge := half_w - absf(across)
			if dist_edge < -1.8:
				continue
			if dist_edge < 0.0:
				var out_a := clampf(1.0 + dist_edge / 1.8, 0.0, 1.0)
				img.set_pixel(x, y, Color(ink.r, ink.g, ink.b, out_a * 0.94))
				continue

			var nv := across / maxf(1.0, half_w) # -1 top sunlit edge, +1 bottom shadowed edge
			var cyl := clampf(1.0 - nv * 0.24 - nv * nv * 0.14, 0.56, 1.24)
			var g_luma := _sample_grain_luma(rough_img, t * 1.4, nv * 0.12 + 0.5, true)
			var grain := clampf((g_luma - 0.44) * 1.65, -0.28, 0.28)

			var col: Color
			if t >= 0.335 and t <= 0.465:
				# Dark oiled leather oar-collar wrap with subtle stitching rings at ends
				col = Color("#4a2d1b") * (cyl * (0.94 + grain * 0.25))
				if absf(t - 0.345) < 0.008 or absf(t - 0.455) < 0.008:
					col = col.lerp(Color("#8c6d46"), 0.55) # brass/cord whipping bands
			else:
				# Hand-crafted seasoned ash/oak wood matching v3_rowboat_hull.png
				var base_wood := Color("#a87b4d").lerp(Color("#8e623a"), smoothstep(0.55, 0.96, t))
				# Subtle center reinforcement spine along blade
				var spine := 0.0
				if t > 0.65:
					var bt2 := clampf((t - 0.65) / 0.35, 0.0, 1.0)
					spine = exp(-pow(across / 3.8, 2.0)) * (1.0 - bt2 * 0.72) * 0.18
				# Wet darkened weathered tip patina
				var tip_wet := smoothstep(0.80, 1.0, t) * 0.22
				col = Color(
					clampf(base_wood.r * (cyl + grain * 0.45 + spine) * (1.0 - tip_wet), 0.0, 1.0),
					clampf(base_wood.g * (cyl + grain * 0.42 + spine) * (1.0 - tip_wet * 0.92), 0.0, 1.0),
					clampf(base_wood.b * (cyl + grain * 0.38 + spine) * (1.0 - tip_wet * 0.80), 0.0, 1.0),
					1.0
				)
				# Warm highlight catch along top sunlit wood bevel
				if nv < -0.35 and nv > -0.82:
					col = col.lerp(Color("#d8b07e"), 0.22)

			# Crisp sepia-ink inner contour
			if dist_edge < 1.65:
				col = ink.lerp(col, clampf(dist_edge / 1.65, 0.0, 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0))

	img.fix_alpha_edges()
	return img

func _generate_hd_lantern_image() -> Image:
	## Generates a crisp 84x114 brass & wrought-iron storm lantern with clear beveled glass panes
	## (ZERO baked daytime glow aura — live dynamic halo/flame/PointLight2D handles lighting!).
	var w := 84
	var h := 114
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := 42.0
	var ink := Color("#1a1410")
	var iron_dark := Color("#2a2829")
	var iron_mid := Color("#4a4745")
	var brass_hi := Color("#b58b4e")
	var glass_cool := Color("#d8d5c2")
	var glass_warm := Color("#f0e3b8")

	for y in range(h):
		for x in range(w):
			var dx := float(x) - cx
			var adx := absf(dx)
			var col := Color(0, 0, 0, 0)

			# 1. Top iron bail ring (y = 8..22)
			var rd := Vector2(dx, float(y) - 15.0).length()
			if absf(rd - 6.0) <= 2.2 and y <= 21:
				var ring_s := clampf(1.0 - dx / 12.0, 0.5, 1.3)
				col = iron_mid * ring_s
				if absf(rd - 6.0) > 1.3:
					col = ink

			# 2. Vented conical chimney cap (y = 19..38)
			elif y >= 19 and y <= 38:
				var ct := float(y - 19) / 19.0
				var hw := lerpf(7.5, 25.5, pow(ct, 0.78))
				if y >= 33:
					hw = 26.5 # Wide rain brim
				if adx <= hw + 1.5:
					if adx > hw - 1.2 or y <= 20 or y == 38:
						col = ink
					else:
						var shade := clampf(1.05 - (dx / maxf(1.0, hw)) * 0.35 - ct * 0.12, 0.45, 1.25)
						col = iron_mid.lerp(brass_hi, 0.22 if y >= 33 else 0.08) * shade
						if y == 34:
							col = col.lerp(brass_hi, 0.45)

			# 3. Glass lantern body + protective iron cage bars (y = 39..84)
			elif y >= 39 and y <= 84:
				var gt := float(y - 39) / 45.0
				var hw := lerpf(19.5, 16.5, gt)
				if adx <= hw + 1.6:
					var on_outer_bar := adx >= hw - 2.6
					var on_mid_bar := absf(adx - hw * 0.44) <= 1.25
					var on_cross_bar := absf(gt - 0.52) <= 0.032
					if adx > hw + 0.1:
						col = ink
					elif on_outer_bar or on_mid_bar or on_cross_bar:
						var bs := 1.0 - (dx / maxf(1.0, hw)) * 0.30
						col = iron_dark.lerp(iron_mid, 0.55) * bs
						if adx >= hw - 0.9:
							col = ink
					else:
						# Beveled translucent storm-glass pane with subtle diagonal sky highlight & wick core
						var core := 1.0 - clampf(Vector2(dx / 12.0, (float(y) - 64.0) / 18.0).length(), 0.0, 1.0)
						col = glass_cool.lerp(glass_warm, core * 0.75)
						# Subtle diagonal glass sheen
						var glint := exp(-pow(((dx + 6.0) - (float(y) - 55.0) * 0.45) / 3.2, 2.0))
						col = col.lerp(Color("#fffef4"), glint * 0.45)
						col.a = 0.92

			# 4. Brass/iron oil reservoir base (y = 85..103)
			elif y >= 85 and y <= 103:
				var bt := float(y - 85) / 18.0
				var hw := lerpf(21.5, 18.5, bt)
				if y <= 89:
					hw = 22.5 # Rim collar
				elif y >= 99:
					hw = lerpf(18.5, 12.0, (bt - 0.75) / 0.25)
				if adx <= hw + 1.5:
					if adx > hw - 1.1 or y == 103:
						col = ink
					else:
						var bs := clampf(1.05 - (dx / maxf(1.0, hw)) * 0.38, 0.48, 1.25)
						col = iron_mid.lerp(brass_hi, 0.38 if y <= 90 else 0.16) * bs
						if y == 87:
							col = col.lerp(brass_hi, 0.5)

			if col.a > 0.01:
				img.set_pixel(x, y, Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0), col.a))

	img.fix_alpha_edges()
	return img

func _build_curved_stern_transom(mat_inner: Material, mat_trim: Material) -> Node3D:
	## Exact curved stern transom following RowboatModel's u=-1 cross-section with horizontal plank UVs.
	var holder := Node3D.new()
	holder.name = "BoatCurvedSternTransom"
	var u := -1.0
	var lx := -RowboatModel.HALF_LENGTH + 0.03
	var beam_env := maxf(0.32, pow(cos(u * PI * 0.38), 0.85))
	var hb := RowboatModel.HALF_BEAM * beam_env * 0.96
	var sheer_y := 0.56 + 0.08
	var keel_y := -0.14 + 0.06
	var n_prof := 8
	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	for i in range(n_prof + 1):
		var v := float(i) / float(n_prof)
		var py := lerpf(keel_y + 0.03, sheer_y - 0.01, pow(v, 1.38))
		var pz := hb * pow(v, 0.62)
		left_pts.append(Vector3(lx, py, -pz))
		right_pts.append(Vector3(lx, py, pz))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n_prof):
		var la := left_pts[i]
		var lb := left_pts[i + 1]
		var ra := right_pts[i]
		var rb := right_pts[i + 1]
		var vt := float(i) / float(n_prof)
		var c := Color("#543822").lerp(Color("#a87d55"), smoothstep(0.08, 0.92, vt))
		# Outward face (-X)
		st.set_color(c); st.set_uv(Vector2(0.0, vt)); st.add_vertex(la)
		st.set_color(c); st.set_uv(Vector2(1.0, vt)); st.add_vertex(ra)
		st.set_color(c); st.set_uv(Vector2(1.0, float(i + 1) / float(n_prof))); st.add_vertex(rb)
		st.set_color(c); st.set_uv(Vector2(0.0, vt)); st.add_vertex(la)
		st.set_color(c); st.set_uv(Vector2(1.0, float(i + 1) / float(n_prof))); st.add_vertex(rb)
		st.set_color(c); st.set_uv(Vector2(0.0, float(i + 1) / float(n_prof))); st.add_vertex(lb)
		# Inward face (+X)
		var xi := Vector3(0.05, 0.0, 0.0)
		var ci := c.darkened(0.22)
		st.set_color(ci); st.set_uv(Vector2(0.0, vt)); st.add_vertex(la + xi)
		st.set_color(ci); st.set_uv(Vector2(1.0, float(i + 1) / float(n_prof))); st.add_vertex(rb + xi)
		st.set_color(ci); st.set_uv(Vector2(1.0, vt)); st.add_vertex(ra + xi)
		st.set_color(ci); st.set_uv(Vector2(0.0, vt)); st.add_vertex(la + xi)
		st.set_color(ci); st.set_uv(Vector2(0.0, float(i + 1) / float(n_prof))); st.add_vertex(lb + xi)
		st.set_color(ci); st.set_uv(Vector2(1.0, float(i + 1) / float(n_prof))); st.add_vertex(rb + xi)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var tmat := (mat_inner as StandardMaterial3D).duplicate() as StandardMaterial3D
	tmat.vertex_color_use_as_albedo = true
	tmat.vertex_color_is_srgb = true
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = tmat
	holder.add_child(mi)

	# Top stern gunwale cap matching exact transom width
	var cap := MeshInstance3D.new()
	var cap_m := BoxMesh.new()
	cap_m.size = Vector3(0.11, 0.055, hb * 2.04)
	cap.mesh = cap_m
	cap.material_override = mat_trim
	cap.position = Vector3(lx + 0.02, sheer_y + 0.005, 0.0)
	holder.add_child(cap)
	return holder

func _add_iron_fittings_and_chocks(boat_root: Node3D, mat_iron: Material, mat_rivet: Material, mat_trim: Material) -> void:
	# Weathered forged iron corner brackets with raised rivets + wooden rowlock pads matching v3_rowboat_hull.png
	for side_z: float in [-1.0, 1.0]:
		var bow_plate := MeshInstance3D.new()
		var bpm := BoxMesh.new()
		bpm.size = Vector3(0.28, 0.095, 0.028)
		bow_plate.mesh = bpm
		bow_plate.material_override = mat_iron
		bow_plate.position = Vector3(1.82, 0.56, side_z * 0.278)
		bow_plate.rotation.y = -side_z * 0.54
		boat_root.add_child(bow_plate)
		for rx: float in [-0.08, 0.0, 0.08]:
			var rv := MeshInstance3D.new()
			var rsm := SphereMesh.new()
			rsm.radius = 0.015
			rsm.height = 0.03
			rv.mesh = rsm
			rv.material_override = mat_rivet
			rv.position = Vector3(rx, 0.0, side_z * 0.016)
			bow_plate.add_child(rv)

		var stern_plate := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.24, 0.092, 0.028)
		stern_plate.mesh = spm
		stern_plate.material_override = mat_iron
		stern_plate.position = Vector3(-2.06, 0.535, side_z * 0.345)
		stern_plate.rotation.y = side_z * 0.22
		boat_root.add_child(stern_plate)
		for rx: float in [-0.06, 0.06]:
			var rv2 := MeshInstance3D.new()
			var rsm2 := SphereMesh.new()
			rsm2.radius = 0.015
			rsm2.height = 0.03
			rv2.mesh = rsm2
			rv2.material_override = mat_rivet
			rv2.position = Vector3(rx, 0.0, side_z * 0.016)
			stern_plate.add_child(rv2)

		# Raised oak rowlock chock block beneath each iron rowlock pin (matches v3_rowboat_hull.png)
		var chock := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.24, 0.065, 0.095)
		chock.mesh = cm
		chock.material_override = mat_trim
		chock.position = Vector3(-0.42, 0.575, side_z * RowboatModel.HALF_BEAM * 0.94)
		boat_root.add_child(chock)

func _build_bow_davit(mat_trim: Material, mat_post: Material, mat_iron: Material, mat_rivet: Material) -> Node3D:
	## Authentic bow wooden lantern davit matching travel_boat_lantern.gd geometry & oak grain!
	var dr := Node3D.new()
	dr.name = "BowDavit3D"
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.088, 0.90, 0.088)
	post.mesh = pm
	post.material_override = mat_post
	post.position = Vector3(1.89, 0.98, 0.0)
	post.rotation.z = -0.08
	dr.add_child(post)

	var brace := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.055, 0.062)
	brace.mesh = bm
	brace.material_override = mat_trim
	brace.position = Vector3(2.04, 1.24, 0.0)
	brace.rotation.z = 0.78
	dr.add_child(brace)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.56, 0.072, 0.072)
	arm.mesh = am
	arm.material_override = mat_trim
	arm.position = Vector3(2.14, 1.42, 0.0)
	dr.add_child(arm)

	for cy: float in [0.58, 0.70]:
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.118, 0.034, 0.118)
		strap.mesh = sm
		strap.material_override = mat_iron
		strap.position = Vector3(1.88, cy, 0.0)
		dr.add_child(strap)

	var hook := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.026
	hm.bottom_radius = 0.026
	hm.height = 0.06
	hook.mesh = hm
	hook.material_override = mat_rivet
	hook.position = DAVIT_HOOK_3D
	dr.add_child(hook)
	return dr

func _build_interior_cockpit_holdout(hold_mat: Material) -> MeshInstance3D:
	var half_len := RowboatModel.HALF_LENGTH
	var max_hb := RowboatModel.HALF_BEAM
	var wall_t := 0.082
	var n_len := 18
	var n_prof := 6
	var top_y := 2.60

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings: Array = []
	for ix in range(n_len + 1):
		var u := lerpf(-0.95, 0.93, float(ix) / float(n_len))
		var lx := u * half_len
		var beam_env := maxf(0.04, pow(cos(u * PI * 0.5), 0.78)) if u >= 0.0 else maxf(0.32, pow(cos(u * PI * 0.38), 0.85))
		var hb := max_hb * beam_env
		var sheer_y := 0.56 + 0.14 * pow(maxf(0.0, u), 1.8) + 0.08 * pow(maxf(0.0, -u), 1.8)
		var keel_y := -0.14 + 0.06 * pow(absf(u), 2.4)
		var pts: Array[Vector3] = []
		var top_hb := maxf(0.02, hb - wall_t)
		pts.append(Vector3(lx, top_y, -top_hb))
		for s in range(-n_prof, n_prof + 1):
			var s_sign := signf(float(s))
			var v := absf(float(s)) / float(n_prof)
			var py := lerpf(keel_y + 0.07, sheer_y - 0.015, pow(v, 1.38))
			var pz := s_sign * maxf(0.0, hb * pow(v, 0.62) - wall_t * (0.65 + 0.35 * v))
			pts.append(Vector3(lx, py, pz))
		pts.append(Vector3(lx, top_y, top_hb))
		rings.append(pts)

	var ring_cnt: int = (rings[0] as Array).size() - 1
	for ix in range(n_len):
		var ra: Array = rings[ix]
		var rb: Array = rings[ix + 1]
		for j in range(ring_cnt):
			_quad(st, ra[j], rb[j], rb[j + 1], ra[j + 1])
		_quad(st, ra[0], rb[0], rb[ring_cnt], ra[ring_cnt])

	for cap_i in [0, n_len]:
		var rc: Array = rings[cap_i]
		var center := Vector3((rc[0] as Vector3).x, 0.85, 0.0)
		for j in range(ring_cnt):
			st.add_vertex(center); st.add_vertex(rc[j]); st.add_vertex(rc[j + 1])
		st.add_vertex(center); st.add_vertex(rc[ring_cnt]); st.add_vertex(rc[0])

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "CockpitHoldoutVolume"
	mi.mesh = st.commit()
	mi.material_override = hold_mat
	return mi

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame

func _grab_clean() -> Image:
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.04:
				continue
			var mag := minf(c.r, c.b) - c.g
			if mag > 0.28 and c.r > 0.48 and c.b > 0.48:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			elif mag > 0.11 and c.r > 0.28 and c.b > 0.28:
				var sp := clampf((mag - 0.11) / 0.20, 0.0, 1.0)
				im.set_pixel(x, y, Color(c.r * (1.0 - sp * 0.55), c.g, c.b * (1.0 - sp * 0.55), c.a * (1.0 - sp * 0.95)))
	return im

func _stylize_boat_hd2d(src: Image) -> Image:
	## Preserves crisp clinker wood-grain detail while adding warm hand-painted contrast
	## and fine sepia-brown HD-2D ink linework harmonized with `v3_rowboat_hull.png`.
	var w := src.get_width()
	var h := src.get_height()
	var lumas := PackedFloat32Array()
	lumas.resize(w * h)
	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			lumas[y * w + x] = (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) if c.a > 0.15 else 0.0
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ink := Color(0.115, 0.068, 0.048, 1.0)
	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			if c.a > 0.15:
				# Gentle S-curve contrast preserving wood grain micro-detail (minimal posterization!)
				var r := clampf(lerpf(c.r, round(c.r * 24.0) / 24.0, 0.08) * 1.04 + 0.014, 0.0, 1.0)
				var g := clampf(lerpf(c.g, round(c.g * 24.0) / 24.0, 0.08) * 1.06 + 0.016, 0.0, 1.0)
				var b := clampf(lerpf(c.b, round(c.b * 24.0) / 24.0, 0.08) * 1.05 + 0.012, 0.0, 1.0)
				# Subtle warm filmic contrast push so highlights glow honey-oak & crevices stay deep umber
				var lm := r * 0.299 + g * 0.587 + b * 0.114
				var c_boost := lerpf(0.88, 1.12, smoothstep(0.08, 0.65, lm))
				r = clampf(r * c_boost, 0.0, 1.0)
				g = clampf(g * c_boost, 0.0, 1.0)
				b = clampf(b * c_boost, 0.0, 1.0)
				if x > 0 and x < w - 1 and y > 0 and y < h - 1:
					var gx := -lumas[(y - 1) * w + (x - 1)] + lumas[(y - 1) * w + (x + 1)] - 2.0 * lumas[y * w + (x - 1)] + 2.0 * lumas[y * w + (x + 1)] - lumas[(y + 1) * w + (x - 1)] + lumas[(y + 1) * w + (x + 1)]
					var gy := -lumas[(y - 1) * w + (x - 1)] - 2.0 * lumas[(y - 1) * w + x] - lumas[(y - 1) * w + (x + 1)] + lumas[(y + 1) * w + (x - 1)] + 2.0 * lumas[(y + 1) * w + x] + lumas[(y + 1) * w + (x + 1)]
					var edge := clampf((sqrt(gx * gx + gy * gy) - 0.16) * 1.55, 0.0, 1.0)
					if edge > 0.02:
						r = lerpf(r, ink.r, edge * 0.44)
						g = lerpf(g, ink.g, edge * 0.44)
						b = lerpf(b, ink.b, edge * 0.44)
				out.set_pixel(x, y, Color(r, g, b, clampf((c.a - 0.10) / 0.85, 0.0, 1.0)))
			else:
				var max_na := 0.0
				for dy in range(-1, 2):
					var ny := y + dy
					if ny < 0 or ny >= h:
						continue
					for dx in range(-1, 2):
						var nx := x + dx
						if nx < 0 or nx >= w:
							continue
						max_na = maxf(max_na, src.get_pixel(nx, ny).a)
				if max_na > 0.40:
					out.set_pixel(x, y, Color(ink.r, ink.g, ink.b, clampf(max_na * 0.94, 0.0, 0.97)))
	out.fix_alpha_edges()
	return out
