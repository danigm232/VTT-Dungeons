extends SceneTree
## Stage B of Reusable 3D-to-2D Pipeline:
## Adapts raw transparent orthographic 3D renders into cohesive HD-2D painterly/pixel-art sprites
## matching the Dungeons Travel V3 art contract:
##  - Crisp edge-aware dark warm-ink silhouettes & interior structural creases (Sobel + alpha outline)
##  - Cohesive pixel grain / painterly tonal quantization (never raw 3D blur or naive mosaic!)
##  - Neutral balanced albedo ready for 24h dynamic relighting (Dawn/Noon/Sunset/Night/Storm)
##  - Shared union-rect cropping for multi-layer compositions (Pecio Ship + Dragon Bones + Reefs align pixel-for-pixel!)
##  - Exact same-ship Curse-Broken Mist variant (`v4_pecio_ship_ghost.png`) & aligned night emissive masks!

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var raw_dir := ""
	var out_dir := ""
	var retiro_maritime_only := false
	var skip_retiro := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--raw-dir="):
			raw_dir = arg.trim_prefix("--raw-dir=")
		elif arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
		elif arg == "--retiro-maritime-only":
			retiro_maritime_only = true
		elif arg == "--skip-retiro":
			skip_retiro = true
	if raw_dir.is_empty():
		raw_dir = ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b4/raw_3d2d")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://../../prototypes/godot-travel/assets/art/v4_3d2d")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. RETIRO MARITIME — CORRECCIÓN 03: TRUE 6-DEPTH-PLANE SHARED-UNION REGISTRATION + LINEAR 3D Z-DEPTH MAP!
	var r_mar: Image = null if skip_retiro else _load_rgba(raw_dir.path_join("retiro_maritime_raw.png"))
	var r_pier := _load_rgba(raw_dir.path_join("retiro_pier_3d_raw.png"))
	var r_d1 := _load_rgba(raw_dir.path_join("retiro_d1_mountains_raw.png"))
	var r_d2 := _load_rgba(raw_dir.path_join("retiro_d2_back_forest_raw.png"))
	var r_d3 := _load_rgba(raw_dir.path_join("retiro_d3_mid_slopes_raw.png"))
	var r_d6 := _load_rgba(raw_dir.path_join("retiro_d6_near_rocks_raw.png"))
	var r_d1_depth := _load_rgba(raw_dir.path_join("retiro_d1_depth_raw.png"))
	var r_d2_depth := _load_rgba(raw_dir.path_join("retiro_d2_depth_raw.png"))
	var r_d3_depth := _load_rgba(raw_dir.path_join("retiro_d3_depth_raw.png"))
	var r_depth := _load_rgba(raw_dir.path_join("retiro_d4_depth_raw.png"))
	if r_mar != null:
		var rect_m := _padded_used_rect(r_mar, 14)
		for opt_layer in [r_pier, r_d2, r_d3, r_d6]:
			if opt_layer != null and opt_layer.get_size() == r_mar.get_size():
				var rl := _padded_used_rect(opt_layer, 14)
				if rl.size.x > 4 and rl.size.y > 4:
					rect_m = rect_m.merge(rl)
		if r_d1 != null and r_d1.get_size() == r_mar.get_size():
			var rd1 := _padded_used_rect(r_d1, 14)
			if rd1.size.y > 4:
				# Include D1 summit in vertical span ONLY so D1..D6 share exact identical height & waterline Y!
				var new_y0 := mini(rect_m.position.y, rd1.position.y)
				var new_y1 := maxi(rect_m.end.y, rd1.end.y)
				rect_m = Rect2i(rect_m.position.x, new_y0, rect_m.size.x, new_y1 - new_y0)
		rect_m = rect_m.intersection(Rect2i(Vector2i.ZERO, r_mar.get_size()))

		var sc_m := minf(1760.0 / float(maxi(1, rect_m.size.x)), 780.0 / float(maxi(1, rect_m.size.y)))
		var nw := maxi(16, int(round(float(rect_m.size.x) * sc_m)))
		var nh := maxi(16, int(round(float(rect_m.size.y) * sc_m)))
		print("RETIRO_SHARED_UNION rect=", rect_m, " target=", Vector2i(nw, nh), " sc=", snappedf(sc_m, 0.0001))

		# D4: Physically unified sanctuary massif (Temple A5, Cloister A1-A4, Winch A2, Stairs, Cliffs, Waterfall & Expanded Beach!)
		var out_m := _stylize_retiro_maritime_hd2d(r_mar, rect_m, nw, nh, true)
		if r_d3 != null and r_d3.get_size() == r_mar.get_size():
			var d3_fill_ref := _stylize_retiro_maritime_hd2d(r_d3, rect_m, nw, nh, true, 0.55, 0.0)
			_ground_observatory_balcony_from_d3(out_m, d3_fill_ref)
			_graft_river_lip_to_d4(out_m, d3_fill_ref)
		_enrich_retiro_d4_painterly(out_m)
		out_m.save_png(out_dir.path_join("v4_retiro_maritime.png"))
		print("STYLIZED v4_retiro_maritime.png (D4 Pass 2 HD-2D) ", out_m.get_size())

		# D4-DEPTH: Smooth bilateral-filtered, generously edge-dilated linear 3D Z-depth map (24 iters for steep POM!)
		if r_depth != null and r_depth.get_size() == r_mar.get_size():
			var out_depth := _build_dilated_depth_map(r_depth, out_m, rect_m, nw, nh, 24, false)
			out_depth.save_png(out_dir.path_join("v4_retiro_d4_depth.png"))
			print("GENERATED v4_retiro_d4_depth.png (D4 smooth Z-depth 24-iter) ", out_depth.get_size())

		# D4-EMISSIVE: Pixel-aligned nocturnal warm lights (stays pixel-locked via twin depth shader!)
		var e_mar := _load_rgba(raw_dir.path_join("retiro_maritime_emissive_raw.png"))
		if e_mar != null:
			var out_em := _extract_emissive_mask_soft(e_mar, rect_m, nw, nh)
			out_em.save_png(out_dir.path_join("v4_retiro_maritime_emissive.png"))
			print("STYLIZED v4_retiro_maritime_emissive.png ", out_em.get_size())

		# D4-FOAM: Refined lacy coastal surf foam + dark cliff-base water contact AO + soft waterfall plunge splash!
		var out_foam := _generate_retiro_surf_contact(out_m, 0.90, true, false)
		out_foam.save_png(out_dir.path_join("v4_retiro_maritime_shore_foam.png"))
		print("GENERATED v4_retiro_maritime_shore_foam.png (D4 Pass 2 foam) ", out_foam.get_size())

		# D5: Sunlit amber-oak Pier Z1 + Lagoon Outlet Footbridge + dedicated pier waterline foam & shadow!
		if r_pier != null and r_pier.get_size() == r_mar.get_size():
			var out_p := _stylize_retiro_pier_hd2d(r_pier, rect_m, nw, nh)
			out_p.save_png(out_dir.path_join("v4_retiro_pier_3d.png"))
			print("STYLIZED v4_retiro_pier_3d.png (D5 shared union) ", out_p.get_size())
			var out_pfoam := _generate_pier_only_foam(out_p)
			out_pfoam.save_png(out_dir.path_join("v4_retiro_d5_pier_foam.png"))
			print("GENERATED v4_retiro_d5_pier_foam.png (D5 foam) ", out_pfoam.get_size())
		elif r_pier != null:
			var rect_p := _padded_used_rect(r_pier, 10)
			var out_p := _stylize_crop(r_pier, rect_p, 560, 290, 1.14, 0.38)
			out_p.save_png(out_dir.path_join("v4_retiro_pier_3d.png"))
			print("STYLIZED v4_retiro_pier_3d.png ", out_p.get_size())

		# D6: Expanded Breakwater Arc "Dragon Teeth" + WinchSeaRocks + rich surf wash foam collars & dark AO!
		if r_d6 != null and r_d6.get_size() == r_mar.get_size():
			var out_d6 := _stylize_retiro_near_rocks_hd2d(r_d6, rect_m, nw, nh)
			out_d6.save_png(out_dir.path_join("v4_retiro_d6_near_rocks.png"))
			print("STYLIZED v4_retiro_d6_near_rocks.png (D6 shared union) ", out_d6.get_size())
			var out_d6foam := _generate_retiro_surf_contact(out_d6, 0.62, false, true)
			out_d6foam.save_png(out_dir.path_join("v4_retiro_d6_rocks_foam.png"))
			print("GENERATED v4_retiro_d6_rocks_foam.png (D6 Pass 2 foam) ", out_d6foam.get_size())

		# D3: West/East coastal mid-slopes, West Coastal Trail & Rear Rock Backing (river stripped to D4, capes grounded!) + dedicated surf foam!
		if r_d3 != null and r_d3.get_size() == r_mar.get_size():
			var out_d3 := _stylize_retiro_depth_plane(r_d3, rect_m, nw, nh, 0.06, false)
			_polish_retiro_d3_mid_slopes(out_d3)
			out_d3.save_png(out_dir.path_join("v4_retiro_d3_mid_slopes.png"))
			print("STYLIZED v4_retiro_d3_mid_slopes.png (D3 Pass 2 shared union) ", out_d3.get_size())
			var out_d3foam := _generate_retiro_surf_contact(out_d3, 0.64, false, false)
			out_d3foam.save_png(out_dir.path_join("v4_retiro_d3_shore_foam.png"))
			print("GENERATED v4_retiro_d3_shore_foam.png (D3 Pass 2 foam) ", out_d3foam.get_size())
			if r_d3_depth != null and r_d3_depth.get_size() == r_mar.get_size():
				var out_d3d := _build_dilated_depth_map(r_d3_depth, out_d3, rect_m, nw, nh, 20, true)
				out_d3d.save_png(out_dir.path_join("v4_retiro_d3_depth.png"))
				print("GENERATED v4_retiro_d3_depth.png (D3 smooth Z-depth) ", out_d3d.get_size())

		# D2: Back Pine Forest & High Northern Mountain Ridge (soft cool aerial ink, organic crown variation, full hidden backing!)
		if r_d2 != null and r_d2.get_size() == r_mar.get_size():
			var out_d2 := _stylize_retiro_depth_plane(r_d2, rect_m, nw, nh, 0.10, true)
			out_d2.save_png(out_dir.path_join("v4_retiro_d2_back_forest.png"))
			print("STYLIZED v4_retiro_d2_back_forest.png (D2 Pass 2 shared union) ", out_d2.get_size())
			if r_d2_depth != null and r_d2_depth.get_size() == r_mar.get_size():
				var out_d2d := _build_dilated_depth_map(r_d2_depth, out_d2, rect_m, nw, nh, 18, true)
				out_d2d.save_png(out_dir.path_join("v4_retiro_d2_depth.png"))
				print("GENERATED v4_retiro_d2_depth.png (D2 smooth Z-depth) ", out_d2d.get_size())

		# D1: Stormwreck Interior Mountains (ZERO black ink, moody misty slate-blue painterly integration!)
		if r_d1 != null and r_d1.get_size() == r_mar.get_size():
			var out_d1 := _stylize_retiro_d1_aligned(r_d1, rect_m, sc_m, nh)
			out_d1.save_png(out_dir.path_join("v4_retiro_d1_mountains.png"))
			print("STYLIZED v4_retiro_d1_mountains.png (D1 Pass 2 camera-aligned) ", out_d1.get_size())
			if r_d1_depth != null and r_d1_depth.get_size() == r_mar.get_size():
				var out_d1d := _build_dilated_depth_d1_aligned(r_d1_depth, out_d1, rect_m, sc_m, nh, 18)
				out_d1d.save_png(out_dir.path_join("v4_retiro_d1_depth.png"))
				print("GENERATED v4_retiro_d1_depth.png (D1 smooth Z-depth) ", out_d1d.get_size())

		var r_hint := _load_rgba(raw_dir.path_join("retiro_hinterland_raw.png"))
		if r_hint != null:
			var rh_rect := _padded_used_rect(r_hint, 14)
			var out_h := _stylize_hinterland_hd2d(r_hint, rh_rect, 1920, 620)
			out_h.save_png(out_dir.path_join("v4_retiro_hinterland.png"))
			print("STYLIZED v4_retiro_hinterland.png ", out_h.get_size())

	if retiro_maritime_only:
		print("STYLIZE_3D2D_DONE (retiro_maritime_only)")
		quit(0)
		return

	# 2. RETIRO TERRESTRIAL + ALIGNED EMISSIVE MASK
	var r_ter: Image = null if skip_retiro else _load_rgba(raw_dir.path_join("retiro_terrestrial_raw.png"))
	if r_ter != null:
		var rect_t := _padded_used_rect(r_ter, 10)
		var out_t := _stylize_crop(r_ter, rect_t, 1120, 600, 1.18, 0.34)
		out_t.save_png(out_dir.path_join("v4_retiro_terrestrial.png"))
		print("STYLIZED v4_retiro_terrestrial.png ", out_t.get_size())
		var e_ter := _load_rgba(raw_dir.path_join("retiro_terrestrial_emissive_raw.png"))
		if e_ter != null:
			var out_et := _extract_emissive_mask(e_ter, rect_t, out_t.get_width(), out_t.get_height())
			out_et.save_png(out_dir.path_join("v4_retiro_terrestrial_emissive.png"))
			print("STYLIZED v4_retiro_terrestrial_emissive.png ", out_et.get_size())

	# 3. RETIRO PIER 3D already stylized in step 1 with pixel-exact shared union rect!

	# 4. PECIO SHIP + DRAGON BONES (BACK/FULL + Z-OCCLUDED FRONT) + REEFS + WATER FOAM (SHARED UNION RECT!)
	var p_ship := _load_rgba(raw_dir.path_join("pecio_ship_raw.png"))
	var p_bones := _load_rgba(raw_dir.path_join("pecio_bones_raw.png"))
	var p_bones_full := _load_rgba(raw_dir.path_join("pecio_bones_full_raw.png"))
	var p_reefs := _load_rgba(raw_dir.path_join("pecio_reefs_raw.png"))
	if p_ship != null:
		var urect := _padded_used_rect(p_ship, 16)
		for opt_im in [p_bones, p_bones_full, p_reefs]:
			if opt_im != null:
				var rb := _padded_used_rect(opt_im, 16)
				if rb.size.x > 4 and rb.size.y > 4:
					urect = urect.merge(rb)
		urect = urect.intersection(Rect2i(Vector2i.ZERO, p_ship.get_size()))

		var out_ship := _stylize_crop(p_ship, urect, 1440, 720, 1.18, 0.28, false, 0.045, false)
		_strip_pecio_yellow_ring(out_ship)
		_apply_waterline_wetness(out_ship, 20, false)
		out_ship.save_png(out_dir.path_join("v4_pecio_ship.png"))
		print("STYLIZED v4_pecio_ship.png ", out_ship.get_size())

		var out_ghost := _make_ghost_variant(out_ship)
		out_ghost.save_png(out_dir.path_join("v4_pecio_ship_ghost.png"))
		print("STYLIZED v4_pecio_ship_ghost.png ", out_ghost.get_size())

		var out_bones: Image = null
		if p_bones != null:
			out_bones = _stylize_pecio_bones_hd2d(p_bones, urect, out_ship.get_width(), out_ship.get_height())
			out_bones.save_png(out_dir.path_join("v4_pecio_bones.png"))
			print("STYLIZED v4_pecio_bones.png (Z-occluded front) ", out_bones.get_size())

		if p_bones_full != null:
			var out_bf := _stylize_pecio_bones_hd2d(p_bones_full, urect, out_ship.get_width(), out_ship.get_height())
			out_bf.save_png(out_dir.path_join("v4_pecio_bones_back.png"))
			print("STYLIZED v4_pecio_bones_back.png (full/back) ", out_bf.get_size())

		var out_reefs: Image = null
		if p_reefs != null:
			out_reefs = _stylize_volcanic_rock_hd2d(p_reefs, urect, out_ship.get_width(), out_ship.get_height(), true)
			_strip_center_speck(out_reefs)
			out_reefs.save_png(out_dir.path_join("v4_pecio_reefs.png"))
			print("STYLIZED v4_pecio_reefs.png (AAA sculpted volcanic basalt) ", out_reefs.get_size())

		var out_pfoam := _generate_pecio_water_foam(out_ship, out_reefs, out_bones)
		out_pfoam.save_png(out_dir.path_join("v4_pecio_water_foam.png"))
		print("GENERATED v4_pecio_water_foam.png ", out_pfoam.get_size())

	# 5. PECIO APPROACH SHOALS & PARTIAL BONE SPIRES (R1.3 — rocks + wet semi-submerged bones, ZERO floating spine!)
	var p_app := _load_rgba(raw_dir.path_join("pecio_approach_bones_raw.png"))
	if p_app != null:
		var ra := _padded_used_rect(p_app, 14)
		var out_app := _stylize_pecio_approach_hd2d(p_app, ra, 920, 440)
		out_app.save_png(out_dir.path_join("v4_pecio_approach_bones.png"))
		print("STYLIZED v4_pecio_approach_bones.png ", out_app.get_size())

	# 5b. AAA 3D Sculpted Stormwreck R1.3 Volcanic Sea-Stack Islets (Review 20d0b1ba: High-Res crisp ink & eroded cracks matching boat!)
	for islet_pair in [
		["r1_islet_a_raw.png", "v4_r1_islet_a.png", 960, 620],
		["r1_islet_b_raw.png", "v4_r1_islet_b.png", 840, 660],
		["r1_islet_c_raw.png", "v4_r1_islet_c.png", 980, 480],
	]:
		var r_is := _load_rgba(raw_dir.path_join(String(islet_pair[0])))
		if r_is != null:
			var ris_rect := _padded_used_rect(r_is, 12)
			var out_is := _stylize_volcanic_rock_hd2d(r_is, ris_rect, int(islet_pair[2]), int(islet_pair[3]))
			out_is.save_png(out_dir.path_join(String(islet_pair[1])))
			print("STYLIZED ", String(islet_pair[1]), " ", out_is.get_size())

	# 6. CAMPAMENTO PLAYA (R1.2 real 3D->2D High-Res lateral cove — Review 7fa0616a & b56c1c18!)
	var r_playa := _load_rgba(raw_dir.path_join("camp_playa_raw.png"))
	if r_playa != null:
		var rp := _padded_used_rect(r_playa, 14)
		var out_playa := _stylize_camp_playa_hd2d(r_playa, rp, 1560, 780)
		out_playa.save_png(out_dir.path_join("v4_camp_playa_cove.png"))
		print("STYLIZED v4_camp_playa_cove.png ", out_playa.get_size())
		var playa_foam := _generate_coastal_shore_contact(out_playa, null)
		_feather_horizontal_coast_edges(playa_foam, 96)
		playa_foam.save_png(out_dir.path_join("v4_camp_playa_foam.png"))
		print("GENERATED v4_camp_playa_foam.png ", playa_foam.get_size())

	print("STYLIZE_3D2D_DONE")
	quit(0)

func _strip_magenta_holdout(im: Image) -> void:
	# Keys out pure magenta depth-holdout pixels (1,0,1) cleanly and desaturates 1px magenta fringes.
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.02:
				continue
			var mag_excess := minf(c.r, c.b) - c.g
			if mag_excess > 0.34 and c.r > 0.55 and c.b > 0.55:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			elif mag_excess > 0.14 and c.r > 0.32 and c.b > 0.32:
				var spill := clampf((mag_excess - 0.14) / 0.22, 0.0, 1.0)
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var na := c.a * (1.0 - spill * 0.92)
				im.set_pixel(x, y, Color(lerpf(c.r, l * 0.85, spill), lerpf(c.g, l * 0.92, spill), lerpf(c.b, l * 0.95, spill), na))

func _load_rgba(p: String) -> Image:
	if not FileAccess.file_exists(p):
		return null
	var im := Image.load_from_file(p)
	if im == null or im.is_empty():
		return null
	im.convert(Image.FORMAT_RGBA8)
	_strip_magenta_holdout(im)
	return im

func _padded_used_rect(im: Image, pad: int) -> Rect2i:
	var r := im.get_used_rect()
	if r.size.x < 4 or r.size.y < 4:
		return Rect2i(Vector2i.ZERO, im.get_size())
	var x0 := maxi(0, r.position.x - pad)
	var y0 := maxi(0, r.position.y - pad)
	var x1 := mini(im.get_width(), r.position.x + r.size.x + pad)
	var y1 := mini(im.get_height(), r.position.y + r.size.y + pad)
	return Rect2i(x0, y0, maxi(4, x1 - x0), maxi(4, y1 - y0))

func _stylize_crop(src: Image, rect: Rect2i, max_w: int, max_h: int, sat_boost: float, ink_strength: float, force_exact_size: bool = false, shadow_lift: float = 0.02, bone_ivory: bool = false) -> Image:
	var crop := src.get_region(rect)
	var nw := max_w
	var nh := max_h
	if not force_exact_size:
		var sc := minf(float(max_w) / float(maxi(1, rect.size.x)), float(max_h) / float(maxi(1, rect.size.y)))
		nw = maxi(16, int(round(float(rect.size.x) * sc)))
		nh = maxi(16, int(round(float(rect.size.y) * sc)))

	# Step 1: Painterly pixel-art grain downscale (0.62x -> crisp upscale to target) to match HD-2D brushwork
	var mid_w := maxi(16, int(round(float(nw) * 0.66)))
	var mid_h := maxi(16, int(round(float(nh) * 0.66)))
	var mid := crop.duplicate() as Image
	mid.resize(mid_w, mid_h, Image.INTERPOLATE_LANCZOS)
	crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	mid.resize(nw, nh, Image.INTERPOLATE_BILINEAR)

	# Precompute luma grid for crisp Sobel structural ink lines
	var lumas := PackedFloat32Array()
	lumas.resize(nw * nh)
	for y in range(nh):
		for x in range(nw):
			var c := crop.get_pixel(x, y)
			lumas[y * nw + x] = (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) if c.a > 0.15 else 0.0

	var out := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	var ink_col := Color(0.08, 0.10, 0.14, 1.0)
	for y in range(nh):
		for x in range(nw):
			var hi := crop.get_pixel(x, y)
			var lo := mid.get_pixel(x, y)
			var a := hi.a
			if a > 0.14:
				# Blend 62% crisp detail + 38% simplified painterly brush pass
				var r := lerpf(hi.r, lo.r, 0.36)
				var g := lerpf(hi.g, lo.g, 0.36)
				var b := lerpf(hi.b, lo.b, 0.36)
				# Gentle tonal step quantization (16 rich painterly steps, zero muddy banding)
				r = lerpf(r, round(r * 16.0) / 16.0, 0.42)
				g = lerpf(g, round(g * 16.0) / 16.0, 0.42)
				b = lerpf(b, round(b * 16.0) / 16.0, 0.42)
				# Saturation, subtle shadow lift & warm midtone contrast matching V3 HD-2D art contract
				var l := r * 0.299 + g * 0.587 + b * 0.114
				r = clampf(lerpf(l, r, sat_boost) * 1.04 + shadow_lift, 0.0, 1.0)
				g = clampf(lerpf(l, g, sat_boost) * 1.03 + shadow_lift, 0.0, 1.0)
				b = clampf(lerpf(l, b, sat_boost) * 1.01 + shadow_lift * 1.05, 0.0, 1.0)
				if bone_ivory:
					# Warm ancient sun-bleached dragon ivory without greenish shadow mud
					var bi_l := clampf(l * 1.18 + 0.14, 0.0, 1.0)
					r = clampf(lerpf(r, bi_l * 0.96, 0.42), 0.0, 1.0)
					g = clampf(lerpf(g, bi_l * 0.90, 0.42), 0.0, 1.0)
					b = clampf(lerpf(b, bi_l * 0.76, 0.42), 0.0, 1.0)

				# Interior Sobel structural crease ink line
				if x > 0 and x < nw - 1 and y > 0 and y < nh - 1:
					var gx := -lumas[(y - 1) * nw + (x - 1)] + lumas[(y - 1) * nw + (x + 1)] \
						- 2.0 * lumas[y * nw + (x - 1)] + 2.0 * lumas[y * nw + (x + 1)] \
						- lumas[(y + 1) * nw + (x - 1)] + lumas[(y + 1) * nw + (x + 1)]
					var gy := -lumas[(y - 1) * nw + (x - 1)] - 2.0 * lumas[(y - 1) * nw + x] - lumas[(y - 1) * nw + (x + 1)] \
						+ lumas[(y + 1) * nw + (x - 1)] + 2.0 * lumas[(y + 1) * nw + x] + lumas[(y + 1) * nw + (x + 1)]
					var edge := clampf((sqrt(gx * gx + gy * gy) - 0.24) * 1.45, 0.0, 1.0)
					if edge > 0.02:
						r = lerpf(r, ink_col.r, edge * ink_strength)
						g = lerpf(g, ink_col.g, edge * ink_strength)
						b = lerpf(b, ink_col.b, edge * ink_strength)
				out.set_pixel(x, y, Color(r, g, b, clampf((a - 0.10) / 0.85, 0.0, 1.0)))
			else:
				# Crisp 1px silhouette ink outline around solid edges
				var max_na := 0.0
				for dy in range(-1, 2):
					var ny := y + dy
					if ny < 0 or ny >= nh:
						continue
					for dx in range(-1, 2):
						var nx := x + dx
						if nx < 0 or nx >= nw:
							continue
						max_na = maxf(max_na, crop.get_pixel(nx, ny).a)
				if max_na > 0.45:
					out.set_pixel(x, y, Color(ink_col.r, ink_col.g, ink_col.b, clampf(max_na * 0.88, 0.0, 0.92)))
				else:
					out.set_pixel(x, y, Color(0, 0, 0, 0))
	out.fix_alpha_edges()
	return out

func _extract_emissive_mask(src: Image, rect: Rect2i, out_w: int, out_h: int) -> Image:
	var crop := src.get_region(rect)
	crop.resize(out_w, out_h, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	for y in range(out_h):
		for x in range(out_w):
			var c := crop.get_pixel(x, y)
			var strength := clampf((c.r * 0.65 + c.g * 0.35 - 0.14) * 1.65, 0.0, 1.0)
			if strength > 0.04:
				out.set_pixel(x, y, Color(1.0, 0.78, 0.36, strength))
			else:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	return out

func _stylize_retiro_pier_hd2d(src: Image, rect: Rect2i, out_w: int, out_h: int) -> Image:
	# Dedicated HD-2D pass for the SW wooden pier: warm sunlit oak deck clarity + wet darkened pilings at waterline
	var im := _stylize_crop(src, rect, out_w, out_h, 1.20, 0.28, true, 0.025, false)
	var min_y := out_h
	var max_y := 0
	for y in range(out_h):
		for x in range(out_w):
			if im.get_pixel(x, y).a > 0.2:
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
	var span := maxi(1, max_y - min_y)
	for y in range(min_y, max_y + 1):
		var rel := float(y - min_y) / float(span)
		for x in range(out_w):
			var c := im.get_pixel(x, y)
			if c.a > 0.15:
				if rel < 0.52:
					# Sunlit deck planks & mooring cleats read clearly against dark rocks
					c.r = clampf(c.r * 1.24 + 0.03, 0.0, 1.0)
					c.g = clampf(c.g * 1.18 + 0.02, 0.0, 1.0)
					c.b = clampf(c.b * 1.06, 0.0, 1.0)
				elif rel > 0.72:
					# Wet darkened lower pilings entering the water
					var wet := (rel - 0.72) / 0.28
					c.r *= (1.0 - wet * 0.28)
					c.g *= (1.0 - wet * 0.22)
					c.b *= (1.0 - wet * 0.14)
				im.set_pixel(x, y, c)
	return im

func _generate_coastal_shore_contact(cliff_img: Image, pier_img: Image) -> Image:
	# Generates pixel-exact shoreline turquoise shallows, cliff-base dark water reflection, and organic white coastal surf
	# hugging the REAL 3D Retiro basalt cliff, SW cove rocks, WinchSeaRocks, and pier pilings!
	var w := cliff_img.get_width()
	var h := cliff_img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bot_cliff := PackedInt32Array()
	var bot_pier := PackedInt32Array()
	bot_cliff.resize(w)
	bot_pier.resize(w)
	for x in range(w):
		bot_cliff[x] = -1
		bot_pier[x] = -1
		for y in range(h):
			if cliff_img.get_pixel(x, y).a > 0.35:
				bot_cliff[x] = y
			if pier_img != null and pier_img.get_pixel(x, y).a > 0.35:
				bot_pier[x] = y

	# Smooth column bottom contour gently so surf wraps organically around rocks without jagged 1px spikes
	var smooth_bot := PackedFloat32Array()
	smooth_bot.resize(w)
	for x in range(w):
		if bot_cliff[x] < int(h * 0.52):
			smooth_bot[x] = -1.0
			continue
		var s := 0.0
		var cnt := 0.0
		var bc0 := bot_cliff[x]
		for dx in range(-4, 5):
			var nx := clampi(x + dx, 0, w - 1)
			if bot_cliff[nx] >= int(h * 0.52) and absi(bot_cliff[nx] - bc0) <= 10:
				s += float(bot_cliff[nx])
				cnt += 1.0
		smooth_bot[x] = s / maxf(1.0, cnt)

	for x in range(w):
		var vx := float(x) / float(maxi(1, w - 1))
		var by := smooth_bot[x]
		if by > 0.0:
			# Crisp, delicate coastal surf-contact meniscus ONLY (NO tall 34px blocky grey shadow slab that
			# jumps vertically around foreground sea rocks — lets the live animated 2D ocean shader shine!)
			var foam_thick := 3.6 + 1.4 * sin(vx * 78.0 + 0.6) * cos(vx * 33.0)
			var y_start := maxi(0, int(by) - 3)
			var y_end := mini(h - 1, int(by + foam_thick + 6.0))
			for y in range(y_start, y_end + 1):
				var dy := float(y) - by
				if dy < -2.5:
					continue
				var wave_break := 0.52 + 0.48 * sin(vx * 94.0 + 1.2) * cos(vx * 41.0 - 0.5)
				var foam_a := 0.0
				if dy >= -2.0 and dy <= foam_thick:
					var f_env := 1.0 - absf(dy - 0.8) / maxf(1.5, foam_thick)
					foam_a = clampf(pow(maxf(0.0, f_env), 1.25) * wave_break * 0.72, 0.0, 0.72)
				if dy > foam_thick + 1.0 and dy < foam_thick + 5.5:
					var r2 := 1.0 - absf(dy - (foam_thick + 3.2)) / 2.4
					foam_a = maxf(foam_a, clampf(r2 * wave_break * 0.24, 0.0, 0.26))
				if foam_a > 0.02:
					var edge_f := clampf(float(x) / 14.0, 0.0, 1.0) * clampf(float(w - 1 - x) / 14.0, 0.0, 1.0)
					var col := Color(0.84, 0.94, 0.96, clampf(foam_a * edge_f, 0.0, 0.74))
					out.set_pixel(x, y, col)

		# 4. Crisp little water-contact foam ripples around the wooden pier pilings!
		if bot_pier[x] > int(h * 0.60):
			var py := bot_pier[x]
			for dy_i in range(-2, 7):
				var yy := clampi(py + dy_i, 0, h - 1)
				var prev := out.get_pixel(x, yy)
				var ring := clampf((1.0 - absf(float(dy_i) - 1.0) / 4.5) * 0.72, 0.0, 0.72)
				var ncol := prev.lerp(Color(0.90, 0.96, 0.98, 1.0), ring)
				out.set_pixel(x, yy, Color(ncol.r, ncol.g, ncol.b, maxf(prev.a, ring)))
	return out

func _strip_center_speck(im: Image) -> void:
	# Removes tiny isolated floating starfish artifact in the center mid-channel gap between stern & bow ribs
	var w := im.get_width()
	var h := im.get_height()
	for y in range(int(h * 0.45), int(h * 0.72)):
		for x in range(int(w * 0.49), int(w * 0.59)):
			im.set_pixel(x, y, Color(0, 0, 0, 0))

func _strip_underwater_reef_corals(im: Image) -> void:
	# Strips bright pink/cream submerged sea-fan corals along the bottom waterline while keeping dark mossy basalt reefs intact!
	var w := im.get_width()
	var h := im.get_height()
	_strip_center_speck(im)
	for y in range(int(h * 0.66), h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			# Basalt reefs are dark cool slate/moss (l < 0.38); submerged pink/yellow coral fans are bright warm pastel!
			if l > 0.44 or (c.r > 0.48 and c.r - c.g > 0.08):
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			elif y > int(h * 0.85) and x > int(w * 0.28) and x < int(w * 0.86) and (x < int(w * 0.52) or x > int(w * 0.63)):
				# Clear isolated underwater corals below mid-channel waterline
				if l > 0.28:
					im.set_pixel(x, y, Color(0, 0, 0, 0))
	# Clear stray 1px dark outline remnants left around removed coral fans in the open mid-channel bottom
	for _pass in range(2):
		for y in range(int(h * 0.70), h - 1):
			for x in range(1, w - 1):
				if im.get_pixel(x, y).a > 0.05:
					var nb := 0
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							if im.get_pixel(clampi(x + dx, 0, w - 1), clampi(y + dy, 0, h - 1)).a > 0.2:
								nb += 1
					if nb < 8:
						im.set_pixel(x, y, Color(0, 0, 0, 0))

func _make_ghost_variant(ship: Image) -> Image:
	var w := ship.get_width()
	var h := ship.get_height()
	var g := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var vy := float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var c := ship.get_pixel(x, y)
			if c.a > 0.05:
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var gr := clampf(lerpf(l, 0.70, 0.62), 0.0, 1.0)
				var gg := clampf(lerpf(l, 0.88, 0.62), 0.0, 1.0)
				var gb := clampf(lerpf(l, 0.96, 0.65), 0.0, 1.0)
				var mist_fade := clampf(0.42 + 0.38 * sin(vy * PI), 0.18, 0.78)
				g.set_pixel(x, y, Color(gr, gg, gb, c.a * mist_fade))
			else:
				g.set_pixel(x, y, Color(0, 0, 0, 0))
	return g

func _stylize_retiro_maritime_hd2d(src: Image, rect: Rect2i, max_w: int, max_h: int, force_exact_size: bool = false, ink_mult: float = 1.0, sil_alpha: float = 0.40, sil_tint: Color = Color(0.11, 0.15, 0.19, 1.0), foliage_max_vy: float = 0.62) -> Image:
	# Dedicated HD-2D maritime Retiro pass preserving 100% of real 3D geometry & perspective while
	# applying color-harmonized painterly ink (NO harsh black cutout outlines!),
	# rich warm-vs-cool chiaroscuro matching the hand-painted rowboat & V3 basalt cliffs!
	var crop := src.get_region(rect)
	var nw := max_w
	var nh := max_h
	if not force_exact_size:
		var sc := minf(float(max_w) / float(maxi(1, rect.size.x)), float(max_h) / float(maxi(1, rect.size.y)))
		nw = maxi(16, int(round(float(rect.size.x) * sc)))
		nh = maxi(16, int(round(float(rect.size.y) * sc)))

	var mid_w := maxi(16, int(round(float(nw) * 0.72)))
	var mid_h := maxi(16, int(round(float(nh) * 0.72)))
	var mid := crop.duplicate() as Image
	mid.resize(mid_w, mid_h, Image.INTERPOLATE_LANCZOS)
	crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	mid.resize(nw, nh, Image.INTERPOLATE_BILINEAR)

	# Precompute luma & lowest-solid-Y per column (for wet basalt waterline darkening!)
	var lumas := PackedFloat32Array()
	lumas.resize(nw * nh)
	var bottom_y := PackedInt32Array()
	bottom_y.resize(nw)
	for x in range(nw):
		bottom_y[x] = -1
	for y in range(nh):
		for x in range(nw):
			var c := crop.get_pixel(x, y)
			# Clean isolated pinkish submerged coral specks below SW beach rocks (no hard box crops!)
			if c.a > 0.08:
				var is_coral := (x < int(nw * 0.24) and y > int(nh * 0.80) and c.r > c.g * 1.16 and c.b > c.g * 1.05)
				if is_coral:
					crop.set_pixel(x, y, Color(0, 0, 0, 0))
					c = Color(0, 0, 0, 0)
			if c.a > 0.25:
				lumas[y * nw + x] = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				bottom_y[x] = y
			else:
				lumas[y * nw + x] = 0.0

	var out := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	var ink_col := Color(0.06, 0.09, 0.13, 1.0)
	for y in range(nh):
		var vy := float(y) / float(maxi(1, nh - 1))
		for x in range(nw):
			var vx := float(x) / float(maxi(1, nw - 1))
			var hi := crop.get_pixel(x, y)
			var lo := mid.get_pixel(x, y)
			var a := hi.a
			if a > 0.14:
				# Crisp HD-2D painterly blend (72% sharp detail + 28% painterly brush)
				var r := lerpf(hi.r, lo.r, 0.28)
				var g := lerpf(hi.g, lo.g, 0.28)
				var b := lerpf(hi.b, lo.b, 0.28)
				# Subtle tonal cohesion (20 steps, zero banding)
				r = lerpf(r, round(r * 20.0) / 20.0, 0.30)
				g = lerpf(g, round(g * 20.0) / 20.0, 0.30)
				b = lerpf(b, round(b * 20.0) / 20.0, 0.30)

				var l := r * 0.299 + g * 0.587 + b * 0.114
				var is_foliage := (g > r * 1.045) and (g > b * 1.04) and (vy < foliage_max_vy)
				var is_warm_stone := (r > b * 1.12) and (l > 0.28) and not is_foliage
				if is_foliage:
					# P1.4: Deep rich organic multi-plane woodland (eliminate pale chalky mint highlights -> warm olive sunlit crowns + deep cool spruce shadows!)
					var w1 := sin(vx * 36.0 + vy * 21.0) * cos(vx * 19.0 - vy * 26.0)
					var w2 := sin(vx * 78.0 - vy * 48.0) * 0.5
					var var_f := clampf(w1 * 0.62 + w2 * 0.38, -1.0, 1.0)
					# Deepen washed-out high-luma foliage tips into lush natural pine-olive while keeping crown separation crisp
					var chalk_damp := clampf((l - 0.34) * 0.65, 0.0, 0.24)
					var warm_crown := clampf((0.38 - vy) * 1.4, 0.0, 0.42) * maxf(0.0, var_f)
					r = clampf((r - chalk_damp * 0.72) * (0.96 + var_f * 0.14 + warm_crown * 0.18), 0.0, 1.0)
					g = clampf((g - chalk_damp * 0.48) * (1.02 + var_f * 0.12 + warm_crown * 0.10), 0.0, 1.0)
					b = clampf((b - chalk_damp * 0.85) * (0.86 - var_f * 0.09), 0.0, 1.0)
					# Subtle coastal atmospheric depth on back-most upper mountain crest
					var crest_haze := clampf((0.20 - vy) * 1.15, 0.0, 0.14)
					r = lerpf(r, 0.38, crest_haze)
					g = lerpf(g, 0.48, crest_haze)
					b = lerpf(b, 0.56, crest_haze)
				elif is_warm_stone:
					# Rich sculpted golden-ivory limestone (compress blown-out highlights so Temple A5 columns pop with warm/cool depth!)
					var sat_s := 1.24
					var hi_comp := l
					if l > 0.62:
						hi_comp = 0.62 + (l - 0.62) * 0.56
					var scale_l := hi_comp / maxf(0.05, l)
					r = clampf(lerpf(l, r, sat_s) * scale_l * 1.07 + 0.012, 0.0, 0.96)
					g = clampf(lerpf(l, g, sat_s) * scale_l * 1.01 + 0.006, 0.0, 0.93)
					b = clampf(lerpf(l, b, sat_s) * scale_l * 0.89, 0.0, 0.84)
					if l < 0.36:
						var sh_t := (0.36 - l) / 0.36
						r *= (1.0 - sh_t * 0.22)
						g *= (1.0 - sh_t * 0.26)
						b *= (1.0 - sh_t * 0.20)
				else:
					# Rich deep volcanic basalt cliffs harmonized with V3/V4 dark Stormwreck stone (cool indigo shadows + crisp sunlit rims!)
					var sat_r := 1.12
					var br := lerpf(l, r, sat_r)
					var bg := lerpf(l, g, sat_r)
					var bb := lerpf(l, b, sat_r)
					var is_water_bright := (b > r * 1.06 and l > 0.50)
					if not is_water_bright:
						var deep_t := clampf((0.46 - l) / 0.38, 0.0, 1.0)
						var lit_t := clampf((l - 0.44) / 0.32, 0.0, 1.0)
						r = clampf(br * (0.90 - deep_t * 0.30 + lit_t * 0.14) + lit_t * 0.012, 0.0, 1.0)
						g = clampf(bg * (0.93 - deep_t * 0.24 + lit_t * 0.12) + 0.004, 0.0, 1.0)
						b = clampf(bb * (0.99 - deep_t * 0.14 + lit_t * 0.08) + 0.012, 0.0, 1.0)
					else:
						r = clampf(br * 1.04, 0.0, 1.0)
						g = clampf(bg * 1.06 + 0.01, 0.0, 1.0)
						b = clampf(bb * 1.08 + 0.02, 0.0, 1.0)

				# Natural wet-basalt darkening along the immediate coastal waterline (lowest 24px of cliff/rocks)
				var dist_bot := bottom_y[x] - y
				if bottom_y[x] > int(nh * 0.58) and dist_bot >= 0 and dist_bot < 24:
					var wet_f := pow(1.0 - float(dist_bot) / 24.0, 1.15) * 0.42
					r *= (1.0 - wet_f * 1.08)
					g *= (1.0 - wet_f * 0.90)
					b *= (1.0 - wet_f * 0.68)

				# Color-harmonized interior Sobel structural crease ink (never harsh flat pure black!)
				if ink_mult > 0.01 and x > 0 and x < nw - 1 and y > 0 and y < nh - 1:
					var gx := -lumas[(y - 1) * nw + (x - 1)] + lumas[(y - 1) * nw + (x + 1)] \
						- 2.0 * lumas[y * nw + (x - 1)] + 2.0 * lumas[y * nw + (x + 1)] \
						- lumas[(y + 1) * nw + (x - 1)] + lumas[(y + 1) * nw + (x + 1)]
					var gy := -lumas[(y - 1) * nw + (x - 1)] - 2.0 * lumas[(y - 1) * nw + x] - lumas[(y - 1) * nw + (x + 1)] \
						+ lumas[(y + 1) * nw + (x - 1)] + 2.0 * lumas[(y + 1) * nw + x] + lumas[(y + 1) * nw + (x + 1)]
					var edge := clampf((sqrt(gx * gx + gy * gy) - 0.24) * 1.32, 0.0, 1.0)
					var local_ink := Color(0.10, 0.17, 0.12) if is_foliage else (Color(0.20, 0.14, 0.09) if is_warm_stone else Color(0.08, 0.12, 0.17))
					var ink_w := (0.14 if is_foliage else (0.24 if is_warm_stone else 0.19)) * ink_mult
					if edge > 0.02:
						r = lerpf(r, local_ink.r, edge * ink_w)
						g = lerpf(g, local_ink.g, edge * ink_w)
						b = lerpf(b, local_ink.b, edge * ink_w)

				# 100% solid opaque coastal peninsula silhouette down to sea level on BOTH flanks
				var solid_a := 1.0 if a > 0.55 else clampf((a - 0.10) / 0.45, 0.0, 1.0)
				out.set_pixel(x, y, Color(r, g, b, solid_a))
			else:
				# Soft, color-matched 1px silhouette outline (scaled by sil_alpha so distant layers NEVER show hard black cutout edges!)
				if sil_alpha > 0.02 and x >= 6:
					var max_na := 0.0
					var sr := 0.0; var sg := 0.0; var sb := 0.0; var sw := 0.0
					for dy in range(-1, 2):
						var ny := y + dy
						if ny < 0 or ny >= nh:
							continue
						for dx in range(-1, 2):
							var nx := x + dx
							if nx < 0 or nx >= nw:
								continue
							var nc := crop.get_pixel(nx, ny)
							if nc.a > 0.35:
								max_na = maxf(max_na, nc.a)
								sr += nc.r * nc.a; sg += nc.g * nc.a; sb += nc.b * nc.a; sw += nc.a
					if max_na > 0.52 and sw > 0.01:
						var or_c := lerpf((sr / sw) * 0.42, sil_tint.r, 0.55)
						var og_c := lerpf((sg / sw) * 0.44, sil_tint.g, 0.55)
						var ob_c := lerpf((sb / sw) * 0.48, sil_tint.b, 0.55)
						out.set_pixel(x, y, Color(or_c, og_c, ob_c, clampf(max_na * sil_alpha, 0.0, sil_alpha)))
					else:
						out.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					out.set_pixel(x, y, Color(0, 0, 0, 0))
	out.fix_alpha_edges()
	_strip_floating_aerial_islands(out, int(float(nh) * 0.76))
	return out

func _strip_floating_aerial_islands(im: Image, waterline_keep_y: int) -> void:
	# Removes any disconnected floating tree/debris pixel islands above waterline_keep_y
	# while preserving 100% of the main connected Retiro massif AND low coastal sea rocks below waterline_keep_y!
	var w := im.get_width()
	var h := im.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var comps: Array = []
	var max_size := 0
	var max_idx := -1
	for sy in range(h):
		for sx in range(w):
			var idx := sy * w + sx
			if visited[idx] != 0 or im.get_pixel(sx, sy).a < 0.15:
				continue
			var q := PackedInt32Array([idx])
			visited[idx] = 1
			var head := 0
			var max_y := sy
			while head < q.size():
				var cur := q[head]
				head += 1
				var cx := cur % w
				var cy := cur / w
				if cy > max_y:
					max_y = cy
				for dy in range(-1, 2):
					var ny := cy + dy
					if ny < 0 or ny >= h:
						continue
					for dx in range(-1, 2):
						var nx := cx + dx
						if nx < 0 or nx >= w:
							continue
						var nidx := ny * w + nx
						if visited[nidx] == 0 and im.get_pixel(nx, ny).a >= 0.15:
							visited[nidx] = 1
							q.append(nidx)
			var c_idx := comps.size()
			comps.append({"pixels": q, "max_y": max_y})
			if q.size() > max_size:
				max_size = q.size()
				max_idx = c_idx
	var stripped_cnt := 0
	for i in range(comps.size()):
		if i == max_idx:
			continue
		var c: Dictionary = comps[i]
		# Keep sea rocks sitting along the coastal waterline; strip disconnected floating aerial trees!
		if int(c["max_y"]) < waterline_keep_y:
			var px_arr: PackedInt32Array = c["pixels"]
			for p_idx in px_arr:
				im.set_pixel(p_idx % w, p_idx / w, Color(0, 0, 0, 0))
			stripped_cnt += 1
	if stripped_cnt > 0:
		print("STRIPPED_AERIAL_ISLANDS count=", stripped_cnt, " waterline_keep_y=", waterline_keep_y)

func _extract_emissive_mask_soft(src: Image, rect: Rect2i, out_w: int, out_h: int) -> Image:
	# Multi-pass diffused warm lantern/window/brazier bloom (eliminates hard solid yellow orb edges at night!)
	var base := _extract_emissive_mask(src, rect, out_w, out_h)
	var mid_g := base.duplicate() as Image
	mid_g.resize(maxi(16, out_w / 7), maxi(16, out_h / 7), Image.INTERPOLATE_BILINEAR)
	mid_g.resize(out_w, out_h, Image.INTERPOLATE_CUBIC)
	var wide_g := base.duplicate() as Image
	wide_g.resize(maxi(16, out_w / 14), maxi(16, out_h / 14), Image.INTERPOLATE_BILINEAR)
	wide_g.resize(out_w, out_h, Image.INTERPOLATE_CUBIC)
	var out := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	for y in range(out_h):
		for x in range(out_w):
			var c0 := base.get_pixel(x, y)
			var cm := mid_g.get_pixel(x, y)
			var cw := wide_g.get_pixel(x, y)
			# Soft warm core + smooth radial amber halo (never flat opaque circles!)
			var a := clampf(c0.a * 0.30 + cm.a * 0.52 + cw.a * 0.56, 0.0, 0.82)
			if a > 0.02:
				var hot := clampf(c0.a * 0.65 + cm.a * 0.35, 0.0, 1.0)
				out.set_pixel(x, y, Color(1.0, lerpf(0.52, 0.76, hot), lerpf(0.12, 0.28, hot), a))
			else:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	return out


func _apply_waterline_wetness(im: Image, band_px: int = 24, add_algae: bool = true) -> void:
	# EXP01-R2 Fase 4.1: Darkens lower submerged/splash contact edges with wet brine, marine algae and soft water occlusion!
	var w := im.get_width()
	var h := im.get_height()
	for x in range(w):
		var by := -1
		for y in range(h - 1, -1, -1):
			if im.get_pixel(x, y).a > 0.25:
				by = y
				break
		if by < int(h * 0.42):
			continue
		var y0 := maxi(0, by - band_px)
		for y in range(y0, by + 1):
			var c := im.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var d := float(by - y) / float(maxi(1, band_px))
			var wet := pow(1.0 - d, 1.35)
			var r := c.r * (1.0 - wet * 0.44)
			var g := c.g * (1.0 - wet * 0.34)
			var b := c.b * (1.0 - wet * 0.26)
			if add_algae:
				var alg := pow(1.0 - clampf(d / 0.65, 0.0, 1.0), 1.4) * (0.55 + 0.45 * sin(float(x) * 0.28 + float(y) * 0.16))
				r = lerpf(r, 0.14, alg * 0.42)
				g = lerpf(g, 0.24, alg * 0.42)
				b = lerpf(b, 0.20, alg * 0.42)
			var occl := smoothstep(0.0, 4.5, float(by - y))
			im.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), c.a * lerpf(0.28, 1.0, occl)))

func _strip_pecio_yellow_ring(im: Image) -> void:
	# Removes the bright yellow active-token selection ring on C1 deck (x=53..58%, y=68..76%) by blending nearby deck timber
	var w := im.get_width()
	var h := im.get_height()
	for y in range(int(h * 0.67), int(h * 0.77)):
		for x in range(int(w * 0.52), int(w * 0.59)):
			var c := im.get_pixel(x, y)
			if c.a > 0.1 and c.r > 0.72 and c.g > 0.62 and c.b < 0.38:
				var rep := im.get_pixel(x, maxi(0, y - 6))
				im.set_pixel(x, y, Color(rep.r, rep.g, rep.b, c.a))

func _apply_unsharp_hd2d(im: Image, amount: float = 0.55) -> void:
	## Crisp local unsharp-mask pass so 3D->2D rocks & coves match the razor-sharp illustrated linework of the rowboat!
	var w := im.get_width()
	var h := im.get_height()
	var copy := im.duplicate() as Image
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := copy.get_pixel(x, y)
			if c.a < 0.25:
				continue
			var n0 := copy.get_pixel(x - 1, y)
			var n1 := copy.get_pixel(x + 1, y)
			var n2 := copy.get_pixel(x, y - 1)
			var n3 := copy.get_pixel(x, y + 1)
			if n0.a < 0.25 or n1.a < 0.25 or n2.a < 0.25 or n3.a < 0.25:
				continue
			var avg_r := (n0.r + n1.r + n2.r + n3.r) * 0.25
			var avg_g := (n0.g + n1.g + n2.g + n3.g) * 0.25
			var avg_b := (n0.b + n1.b + n2.b + n3.b) * 0.25
			im.set_pixel(x, y, Color(
				clampf(c.r + (c.r - avg_r) * amount, 0.0, 1.0),
				clampf(c.g + (c.g - avg_g) * amount, 0.0, 1.0),
				clampf(c.b + (c.b - avg_b) * amount, 0.0, 1.0),
				c.a
			))

func _stylize_volcanic_rock_hd2d(src: Image, rect: Rect2i, max_w: int, max_h: int, force_exact_size: bool = false) -> Image:
	## Review 20d0b1ba AAA Sculpted Volcanic Basalt HD-2D pass:
	## Razor-sharp eroded rock texture with crisp Voronoi cracks, olive moss ledges & hand-inked
	## Sobel structural linework matching the illustrated clarity of the rowboat (ZERO blurry softness!).
	var im := _stylize_crop(src, rect, max_w, max_h, 1.12, 0.44, force_exact_size, 0.020, false)
	_apply_unsharp_hd2d(im, 0.68)
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.08:
				continue
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			# Lift only extreme pitch-black shadows slightly into cool deep Stormwreck slate-blue
			var lift := clampf((0.12 - l) / 0.12, 0.0, 1.0)
			# Tame any hot specular spots so basalt stays rich stony volcanic rock while keeping moss vivid
			var is_moss := (c.g > c.r * 1.06 and c.g > c.b * 1.04)
			var r := clampf(c.r * (0.98 if is_moss else 0.94) + lift * 0.036, 0.0, 0.84)
			var g := clampf(c.g * (1.04 if is_moss else 0.97) + lift * 0.050, 0.0, 0.86)
			var b := clampf(c.b * (0.94 if is_moss else 1.01) + lift * 0.068, 0.0, 0.88)
			im.set_pixel(x, y, Color(r, g, b, c.a))
	_apply_waterline_wetness(im, 28, true)
	return im

func _stylize_pecio_bones_hd2d(src: Image, rect: Rect2i, out_w: int, out_h: int) -> Image:
	# AAA Sea-Weathered Ancient Dragon Ivory: preserves rich warm fossilized parchment-ivory tones,
	# dark horn keratin contrast, deep orbital/nasal cavities, sculptural chiaroscuro & wet algae bases.
	var im := _stylize_crop(src, rect, out_w, out_h, 1.06, 0.24, true, 0.015, false)
	for y in range(out_h):
		for x in range(out_w):
			var c := im.get_pixel(x, y)
			if c.a < 0.05:
				continue
			# Strip tiny center selection ring speck in open mid-channel gap + tiny bow holdout floaters above bow ribs
			if x > int(out_w * 0.52) and x < int(out_w * 0.59) and y > int(out_h * 0.64) and y < int(out_h * 0.76):
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if x > int(out_w * 0.80) and y < int(out_h * 0.70):
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var sh := 1.0 - smoothstep(0.06, 0.34, l)
			var r := clampf(c.r * 1.02 - sh * 0.02, 0.0, 0.92)
			var g := clampf(c.g * 0.99 - sh * 0.01, 0.0, 0.89)
			var b := clampf(c.b * 0.94 + sh * 0.02, 0.0, 0.84)
			im.set_pixel(x, y, Color(r, g, b, c.a))
	_apply_waterline_wetness(im, 26, true)
	return im

func _stylize_pecio_approach_hd2d(src: Image, rect: Rect2i, max_w: int, max_h: int) -> Image:
	# AAA R1.3 emergent dragon bone spires rising out of foaming shoals (clean waterline wetness ONLY, ZERO mid-air foam shadow!)
	var im := _stylize_crop(src, rect, max_w, max_h, 1.06, 0.24, false, 0.015, false)
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var hi := smoothstep(0.42, 0.86, l)
			im.set_pixel(x, y, Color(clampf(c.r * (1.02 + hi * 0.10), 0.0, 0.96), clampf(c.g * (1.00 + hi * 0.09), 0.0, 0.94), clampf(c.b * (0.96 + hi * 0.07), 0.0, 0.90), c.a))
	# Apply tidal wetness ONLY to pixels near the true bottom waterline (y > h * 0.72) so the upper bone arch stays dry & crisp!
	var wl_start := int(float(h) * 0.72)
	for y in range(wl_start, h):
		var wt := clampf(float(y - wl_start) / maxf(1.0, float(h - wl_start)), 0.0, 1.0)
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var wet := pow(wt, 1.3)
			var r := lerpf(c.r * (1.0 - wet * 0.42), 0.14, wet * 0.28)
			var g := lerpf(c.g * (1.0 - wet * 0.32), 0.24, wet * 0.28)
			var b := lerpf(c.b * (1.0 - wet * 0.22), 0.22, wet * 0.28)
			im.set_pixel(x, y, Color(r, g, b, c.a))
	return im

func _generate_pecio_water_foam(ship_img: Image, reefs_img: Image, bones_img: Image) -> Image:
	var ref_im: Image = ship_img if ship_img != null else (reefs_img if reefs_img != null else bones_img)
	var w := ref_im.get_width()
	var h := ref_im.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bot := PackedInt32Array()
	bot.resize(w)
	for x in range(w):
		bot[x] = -1
		for im in [ship_img, reefs_img, bones_img]:
			if im == null:
				continue
			for y in range(h - 1, -1, -1):
				if im.get_pixel(x, y).a > 0.30:
					bot[x] = maxi(bot[x], y)
					break
	for x in range(w):
		if bot[x] < int(h * 0.45):
			continue
		var by := float(bot[x])
		var vx := float(x) / float(maxi(1, w - 1))
		var surf_w := 5.5 + 2.6 * sin(vx * 72.0 + 0.8) * cos(vx * 31.0)
		var y0 := maxi(0, int(by) - 4)
		var y1 := mini(h - 1, int(by) + 26)
		for y in range(y0, y1 + 1):
			var dy := float(y) - by
			var sh_a := pow(clampf(1.0 - maxf(0.0, dy) / 24.0, 0.0, 1.0), 1.45) * 0.56 if dy >= 0.0 else 0.0
			var wb := 0.54 + 0.46 * sin(vx * 88.0 + 1.1) * cos(vx * 37.0 - 0.4)
			var f_a := 0.0
			if dy >= -2.5 and dy <= surf_w:
				f_a = clampf((1.0 - absf(dy - 1.0) / maxf(1.5, surf_w)) * wb * 0.82, 0.0, 0.82)
			elif dy > surf_w + 2.0 and dy < surf_w + 9.0:
				f_a = clampf((1.0 - absf(dy - (surf_w + 5.5)) / 3.5) * wb * 0.34, 0.0, 0.36)
			var col := Color(0.03, 0.09, 0.14, sh_a)
			var alpha := sh_a
			if f_a > 0.02:
				col = col.lerp(Color(0.88, 0.95, 0.98, 1.0), clampf(f_a * 1.15, 0.0, 1.0))
				alpha = maxf(alpha, f_a)
			if alpha > 0.01:
				out.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(alpha, 0.0, 0.88)))
	return out

func _feather_horizontal_coast_edges(im: Image, fade_px: int = 88) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var fp := float(maxi(8, fade_px))
	for y in range(h):
		for x in range(w):
			if x >= fade_px and x < w - fade_px:
				continue
			var c := im.get_pixel(x, y)
			if c.a < 0.01:
				continue
			var fx := smoothstep(0.0, fp, float(x)) * smoothstep(0.0, fp, float(w - 1 - x))
			im.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * fx))

func _stylize_camp_playa_hd2d(src: Image, rect: Rect2i, max_w: int, max_h: int) -> Image:
	# EXP01-R3 + Review 7fa0616a & b56c1c18: High-Resolution crisp HD-2D Campamento Playa cove
	# with continuous hillside foliage shading (foliage_max_vy=0.98 -> ZERO horizontal band at 62%!)
	# and clean seamless lateral hillside framing without rectangular cuts!
	var im := _stylize_retiro_maritime_hd2d(src, rect, max_w, max_h, false, 1.08, 0.34, Color(0.11, 0.15, 0.19, 1.0), 0.98)
	_apply_unsharp_hd2d(im, 0.54)
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.04:
				continue
			var r := c.r
			var g := c.g
			var b := c.b
			var l := r * 0.299 + g * 0.587 + b * 0.114
			var sat := maxf(r, maxf(g, b)) - minf(r, minf(g, b))
			# Keep bright beach sand warm & natural without neon highlight blowout while keeping basalt & pines crisp
			if l > 0.54 and sat < 0.24 and not (r > b * 1.38 and r - g > 0.08):
				var sand_t := clampf((l - 0.54) / 0.36, 0.0, 1.0)
				r = lerpf(r, r * 0.86 + 0.015, sand_t * 0.54)
				g = lerpf(g, g * 0.87 + 0.015, sand_t * 0.54)
				b = lerpf(b, b * 0.90 + 0.025, sand_t * 0.48)
			# Solid opaque terrain silhouette (never see-through against sky or ocean!)
			var solid_a := 1.0 if c.a > 0.52 else c.a
			im.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), solid_a))
	# Strip ONLY detached foreground marine reef boulders far below the sandy waterline (y > 86%, x < 14%)
	for y in range(int(float(h) * 0.86), h):
		for x in range(0, int(float(w) * 0.14)):
			im.set_pixel(x, y, Color(0, 0, 0, 0))
	var tight := _padded_used_rect(im, 4)
	if tight.size.x > 64 and tight.size.y > 64 and (tight.size.y < h - 16):
		im = im.get_region(tight)
	return im

func _stylize_hinterland_hd2d(src: Image, rect: Rect2i, max_w: int, max_h: int) -> Image:
	# EXP01-R3 Fase 8.1 & 8.2: 100% PHYSICALLY OPAQUE Stormwreck Island mountain silhouette
	# with naturally sculpted volcanic coastal slopes descending to sea level at both lateral ends
	# (ZERO vertical cutoffs and ZERO translucent blurred sky bleed!).
	var im := _stylize_crop(src, rect, max_w, max_h, 0.84, 0.10, false, 0.04, false)
	var w := im.get_width()
	var h := im.get_height()
	var taper_px := float(w) * 0.17
	for y in range(h):
		var vy := float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.12:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# Sculpt opaque volcanic cape slope down to sea level (y = h - 1) on extreme left/right flanks
			var edge_d := minf(float(x), float(w - 1 - x))
			if edge_d < taper_px:
				var et := edge_d / maxf(1.0, taper_px) # 0 at outer edge -> 1 inside massif
				var organic := sin(float(x) * 0.045) * 0.035 + cos(float(x) * 0.11) * 0.018
				var slope_top_vy := clampf(1.0 - smoothstep(0.0, 1.0, et) * 0.96 + organic * (1.0 - et), 0.0, 0.995)
				if vy < slope_top_vy:
					im.set_pixel(x, y, Color(0, 0, 0, 0))
					continue
			# Smooth atmospheric perspective color grading (cool blue-slate mist lift, zero translucent clouds bleeding through!)
			var haze := clampf(0.36 + (1.0 - vy) * 0.18, 0.30, 0.58)
			var r := lerpf(clampf(c.r * 1.08, 0.0, 1.0), 0.42, haze)
			var g := lerpf(clampf(c.g * 1.12, 0.0, 1.0), 0.52, haze)
			var b := lerpf(clampf(c.b * 1.18, 0.0, 1.0), 0.62, haze)
			var solid_a := 1.0 if c.a > 0.38 else smoothstep(0.12, 0.38, c.a)
			im.set_pixel(x, y, Color(r, g, b, solid_a))
	return im

func _trim_d2_stalactites(im: Image) -> void:
	## Cleans thin vertical dangling triangle tails along the lower clipped skirt of D2 back forest,
	## removes the duplicate upper-river cyan patch (which belongs exclusively to D3!), and trims
	## the 1 stray polygonal rock corner above the NE tree canopy so D2's skyline is pure organic pines.
	var w := im.get_width()
	var h := im.get_height()
	# 1. Strip duplicate cyan MountainRiverStream patch on left edge of D2 (river lives exclusively in D3!)
	for y in range(int(float(h) * 0.40), int(float(h) * 0.62)):
		for x in range(int(float(w) * 0.34), int(float(w) * 0.42)):
			var c := im.get_pixel(x, y)
			if c.a > 0.02 and (c.b > c.r * 1.12 or (c.b > 0.50 and c.g > 0.55)):
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	# 2. Trim stray sharp grey rock polygon spike poking above pine canopy at top-right (x=70..73%, y=18..27%)
	for y in range(int(float(h) * 0.17), int(float(h) * 0.27)):
		for x in range(int(float(w) * 0.70), int(float(w) * 0.735)):
			var c := im.get_pixel(x, y)
			if c.a > 0.02 and c.g <= c.r * 1.08:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	# 3. Clean thin dangling vertical skirt tails below main solid mountain backing
	var y_start := int(float(h) * 0.62)
	for y in range(y_start, h):
		var x := 0
		while x < w:
			if im.get_pixel(x, y).a < 0.02:
				x += 1
				continue
			var x0 := x
			while x < w and im.get_pixel(x, y).a >= 0.02:
				x += 1
			var run_len := x - x0
			if run_len < 36:
				for cx in range(x0, x):
					im.set_pixel(cx, y, Color(0, 0, 0, 0))

func _ground_observatory_balcony_from_d3(out_m: Image, d3_ref: Image) -> void:
	## Guarantees zero transparent gap underneath the upper Observatory stair balcony (x = 62..74% of D4)
	## by filling strictly under-balcony enclosed pockets from the exact camera-aligned 3D hillside (D3).
	var w := out_m.get_width()
	var h := out_m.get_height()
	var x_min := int(float(w) * 0.62)
	var x_max := int(float(w) * 0.74)
	var y_min := int(float(h) * 0.28)
	var y_max := int(float(h) * 0.56)
	for x in range(x_min, x_max):
		var top_solid := -1
		for y in range(y_min, y_max):
			if out_m.get_pixel(x, y).a > 0.65:
				top_solid = y
				break
		if top_solid < 0:
			continue
		for y in range(top_solid + 1, y_max):
			var cur := out_m.get_pixel(x, y)
			if cur.a < 0.85:
				var fill_c := d3_ref.get_pixel(x, y)
				if fill_c.a > 0.35:
					out_m.set_pixel(x, y, Color(fill_c.r, fill_c.g, fill_c.b, 1.0))

func _graft_river_lip_to_d4(out_m: Image, d3_ref: Image) -> void:
	## Copies the exact real-3D upper MountainRiverStream lip directly onto D4's waterfall crest
	## and bridges any tiny transparent lip seam into the cascade head with foaming turquoise spill.
	var w := out_m.get_width()
	var h := out_m.get_height()
	var x0 := maxi(0, int(w * 0.354))
	var x1 := mini(w, int(w * 0.394))
	var y0 := maxi(0, int(h * 0.445))
	var y1 := mini(h, int(h * 0.565))
	var grafted_bot := PackedInt32Array()
	grafted_bot.resize(w)
	grafted_bot.fill(-1)
	for y in range(y0, y1):
		for x in range(x0, x1):
			if out_m.get_pixel(x, y).a > 0.55:
				continue
			var sc := d3_ref.get_pixel(x, y)
			if sc.a > 0.25 and (sc.b > sc.r * 1.10 or (sc.b > 0.48 and sc.g > 0.52)):
				var dx := absf(float(x) - float(w) * 0.374) / (float(w) * 0.020)
				if dx < 1.0:
					out_m.set_pixel(x, y, Color(lerpf(sc.r, 0.56, 0.34), lerpf(sc.g, 0.76, 0.34), lerpf(sc.b, 0.86, 0.34), clampf(sc.a * (1.0 - dx * 0.30), 0.0, 1.0)))
					grafted_bot[x] = y
	# Fill tiny 1..8px gap below grafted river pixels down to solid D4 rock/waterfall so the crest never floats!
	for x in range(maxi(0, int(w * 0.360)), mini(w, int(w * 0.388))):
		if grafted_bot[x] < 0:
			continue
		var solid_y := -1
		for yy in range(grafted_bot[x] + 1, mini(h, grafted_bot[x] + 10)):
			if out_m.get_pixel(x, yy).a > 0.65:
				solid_y = yy
				break
		if solid_y > grafted_bot[x] + 1:
			for yy in range(grafted_bot[x] + 1, solid_y):
				var t := float(yy - grafted_bot[x]) / float(solid_y - grafted_bot[x])
				var foam_c := Color(lerpf(0.60, 0.80, t), lerpf(0.79, 0.91, t), lerpf(0.88, 0.96, t), 1.0)
				out_m.set_pixel(x, yy, foam_c)

func _enrich_retiro_d4_painterly(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		var vy := float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.12:
				continue
			var vx := float(x) / float(maxi(1, w - 1))
			var r := c.r; var g := c.g; var b := c.b
			var l := r * 0.299 + g * 0.587 + b * 0.114
			var in_west_dome := (vx >= 0.21 and vx <= 0.345 and vy >= 0.50 and vy <= 0.84)
			var in_obs_patch := (vx >= 0.58 and vx <= 0.745 and vy >= 0.31 and vy <= 0.48)
			if (in_west_dome or in_obs_patch) and g > b * 1.02 and g >= r * 0.90 and l > 0.12 and l < 0.58:
				var p1 := sin(vx * 290.0 + sin(vy * 95.0) * 1.6) * cos(vy * 210.0 - vx * 85.0)
				var p2 := sin(vx * 610.0 + vy * 140.0) * 0.45
				var strata := sin(vy * 185.0 + sin(vx * 68.0) * 2.8)
				var grain := clampf(p1 * 0.52 + p2 * 0.28 + strata * 0.20, -1.0, 1.0)
				var rib := smoothstep(0.56, 0.92, sin(vx * 220.0 + sin(vy * 60.0) * 1.2) * (1.0 - vy * 0.35))
				var mult := 1.0 + grain * 0.19
				r = clampf(lerpf(r * mult, 0.16, rib * 0.44), 0.0, 1.0)
				g = clampf(lerpf(g * (mult + 0.03), 0.20, rib * 0.40), 0.0, 1.0)
				b = clampf(lerpf(b * (mult - 0.02), 0.25, rib * 0.34), 0.0, 1.0)
				if in_west_dome:
					var ravine_sh := smoothstep(0.285, 0.342, vx) * 0.24
					r *= (1.0 - ravine_sh); g *= (1.0 - ravine_sh * 0.92); b *= (1.0 - ravine_sh * 0.78)
				im.set_pixel(x, y, Color(r, g, b, c.a))
			elif vx >= 0.18 and vx <= 0.43 and vy >= 0.79 and vy <= 0.93 and r > b * 1.18 and r > 0.26:
				var sand_grain := 0.92 + 0.08 * sin(vx * 420.0 + vy * 180.0)
				r = clampf(r * 1.22 * sand_grain + 0.04, 0.0, 0.92)
				g = clampf(g * 1.16 * sand_grain + 0.025, 0.0, 0.80)
				b = clampf(b * 1.04 * sand_grain + 0.008, 0.0, 0.58)
				im.set_pixel(x, y, Color(r, g, b, c.a))
			elif x >= 630 and x <= 684 and y >= 274 and y <= 300 and b > r * 0.98 and l > 0.42:
				var sp_t := smoothstep(274.0, 294.0, float(y))
				r = lerpf(r, 0.90, sp_t * 0.45)
				g = lerpf(g, 0.97, sp_t * 0.48)
				b = lerpf(b, 0.99, sp_t * 0.50)
				im.set_pixel(x, y, Color(r, g, b, c.a))

func _polish_retiro_d3_mid_slopes(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	for y in range(maxi(0, int(h * 0.40)), mini(h, int(h * 0.60))):
		for x in range(maxi(0, int(w * 0.33)), mini(w, int(w * 0.415))):
			var c := im.get_pixel(x, y)
			if c.a > 0.02 and (c.b > c.r * 1.10 or (c.b > 0.48 and c.g > 0.52)):
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	for y in range(h):
		var vy := float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.a < 0.08:
				continue
			var vx := float(x) / float(maxi(1, w - 1))
			if x >= 35 and x <= 530 and y >= 252 and y <= 302 and c.r > c.b * 1.10 and c.r > 0.24:
				im.set_pixel(x, y, Color(clampf(c.r * 1.18 + 0.03, 0.0, 0.88), clampf(c.g * 1.12 + 0.02, 0.0, 0.76), clampf(c.b * 0.98, 0.0, 0.56), c.a))
			elif vx >= 0.32 and vx <= 0.48 and vy >= 0.28 and vy <= 0.62:
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				if l > 0.28 and absf(c.r - c.b) < 0.10:
					im.set_pixel(x, y, Color(lerpf(c.r, 0.21, 0.45), lerpf(c.g, 0.28, 0.45), lerpf(c.b, 0.35, 0.45), c.a))
	var target_wl := 305
	for x in range(14, 215):
		var by := -1
		for y in range(h - 1, 200, -1):
			if im.get_pixel(x, y).a > 0.45:
				by = y
				break
		if by >= 282 and by < target_wl:
			var t_edge := smoothstep(14.0, 72.0, float(x))
			var goal_y := int(round(lerpf(float(by + 10), float(target_wl), t_edge)))
			var src_c := im.get_pixel(x, maxi(0, by - 2))
			for y in range(by, mini(h, goal_y + 1)):
				var d := float(y - by) / float(maxi(1, goal_y - by))
				var wet := 0.58 + 0.30 * (1.0 - d)
				im.set_pixel(x, y, Color(clampf(src_c.r * wet * 0.85, 0.0, 1.0), clampf(src_c.g * wet * 0.90, 0.0, 1.0), clampf(src_c.b * wet * 1.02 + 0.01, 0.0, 1.0), 1.0))
	_strip_floating_aerial_islands(im, int(float(h) * 0.78))

func _stylize_retiro_depth_plane(src: Image, rect: Rect2i, out_w: int, out_h: int, atm_haze: float, is_d2_forest: bool) -> Image:
	var ink_m := 0.38 if is_d2_forest else 0.60
	var sil_a := 0.18 if is_d2_forest else 0.28
	var sil_c := Color(0.14, 0.24, 0.28, 1.0) if is_d2_forest else Color(0.13, 0.19, 0.24, 1.0)
	var im := _stylize_retiro_maritime_hd2d(src, rect, out_w, out_h, true, ink_m, sil_a, sil_c)
	if is_d2_forest:
		_trim_d2_stalactites(im)
		# Strip stray faint far-left speckle dashes & single sharp angular non-foliage wedge on upper-right D2 ridge
		for y in range(mini(out_h, 148)):
			for x in range(mini(out_w, 610)):
				if im.get_pixel(x, y).a > 0.0:
					im.set_pixel(x, y, Color(0, 0, 0, 0))
		for y in range(int(out_h * 0.17), mini(out_h, int(out_h * 0.252))):
			for x in range(int(out_w * 0.702), mini(out_w, int(out_w * 0.736))):
				var wc := im.get_pixel(x, y)
				if wc.a > 0.05 and not (wc.g > wc.r * 1.08 and wc.g > wc.b * 1.08):
					im.set_pixel(x, y, Color(0, 0, 0, 0))
		_strip_floating_aerial_islands(im, out_h)
		for x in range(out_w):
			var top_y := -1
			for y in range(out_h):
				if im.get_pixel(x, y).a > 0.35:
					top_y = y
					break
			if top_y < 0:
				continue
			var vx := float(x) / float(maxi(1, out_w - 1))
			if vx > 0.41 and vx < 0.68:
				var dip_w := sin(vx * 86.0) * 0.5 + 0.5
				var dip_w2 := cos(vx * 195.0 + 1.4) * 0.5 + 0.5
				var notch := int(round(dip_w * dip_w2 * 3.0 * sin(clampf((vx - 0.41) / 0.27, 0.0, 1.0) * PI)))
				for dy in range(notch):
					var yy := top_y + dy
					if yy < out_h:
						im.set_pixel(x, yy, Color(0, 0, 0, 0))
	var haze_col := Color(0.42, 0.57, 0.69, 1.0) if is_d2_forest else Color(0.46, 0.59, 0.69, 1.0)
	for y in range(out_h):
		var vy := float(y) / float(maxi(1, out_h - 1))
		for x in range(out_w):
			var c := im.get_pixel(x, y)
			if c.a < 0.08:
				continue
			var r := c.r; var g := c.g; var b := c.b
			if is_d2_forest:
				var is_green := g > r * 1.02 and g > b * 1.02
				if not is_green and vy > 0.34:
					r = lerpf(r * 0.72, 0.16, 0.45)
					g = lerpf(g * 0.78, 0.25, 0.45)
					b = lerpf(b * 0.84, 0.28, 0.45)
				elif is_green:
					var vx := float(x) / float(maxi(1, out_w - 1))
					var dapple := 0.90 + 0.18 * (sin(vx * 112.0 + vy * 58.0) * cos(vx * 48.0 - vy * 82.0))
					r = clampf(r * 0.88 * dapple, 0.0, 1.0)
					g = clampf(g * 1.04 * dapple, 0.0, 1.0)
					b = clampf(b * 0.90, 0.0, 1.0)
			var h_mix := clampf(atm_haze + (1.0 - vy) * atm_haze * 0.35, 0.0, 0.40)
			r = lerpf(r, haze_col.r, h_mix)
			g = lerpf(g, haze_col.g, h_mix)
			b = lerpf(b, haze_col.b, h_mix)
			var solid_a := 1.0 if c.a > 0.48 else c.a
			im.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), solid_a))
	return im

func _stylize_retiro_d1_aligned(src: Image, rect_m: Rect2i, sc_m: float, out_h: int) -> Image:
	## Builds D1 Interior Mountains with EXACT same vertical framing (y0..y1 -> out_h) and horizontal center cx_m
	## as D2..D6 while keeping full wide tapered Stormwreck mountain flanks so panning never clips an edge!
	var src_w := src.get_width()
	var cx_m := float(rect_m.position.x) + float(rect_m.size.x) * 0.5
	var half_span := int(ceil(maxf(cx_m, float(src_w) - cx_m)))
	var canvas_w := half_span * 2
	var canvas_h := rect_m.size.y
	var canvas := Image.create(canvas_w, canvas_h, false, Image.FORMAT_RGBA8)
	var dst_x0 := half_span - int(round(cx_m))
	canvas.blit_rect(src, Rect2i(0, rect_m.position.y, src_w, canvas_h), Vector2i(dst_x0, 0))
	var out_w := maxi(32, int(round(float(canvas_w) * sc_m)))
	var im := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	var soft := canvas.duplicate() as Image
	soft.resize(maxi(32, int(out_w * 0.56)), maxi(16, int(out_h * 0.56)), Image.INTERPOLATE_LANCZOS)
	soft.resize(out_w, out_h, Image.INTERPOLATE_CUBIC)
	canvas.resize(out_w, out_h, Image.INTERPOLATE_LANCZOS)
	var mist_low := Color(0.40, 0.53, 0.63, 1.0)
	var mist_high := Color(0.36, 0.50, 0.62, 1.0)
	var shadow_indigo := Color(0.19, 0.30, 0.41, 1.0)
	for y in range(out_h):
		var vy := float(y) / float(maxi(1, out_h - 1))
		for x in range(out_w):
			var hi := canvas.get_pixel(x, y)
			var lo := soft.get_pixel(x, y)
			var a := hi.a
			if a < 0.14:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var r := lerpf(hi.r, lo.r, 0.56)
			var g := lerpf(hi.g, lo.g, 0.56)
			var b := lerpf(hi.b, lo.b, 0.56)
			var l := r * 0.299 + g * 0.587 + b * 0.114
			# Keep distant pine crowns rich muted dark spruce-indigo (never pale frosty white!)
			if g > r * 1.04 and l > 0.22:
				r = lerpf(r, shadow_indigo.r * 0.95, 0.58)
				g = lerpf(g, shadow_indigo.g * 1.08, 0.58)
				b = lerpf(b, shadow_indigo.b * 0.98, 0.58)
				l = r * 0.299 + g * 0.587 + b * 0.114
			var base_col := shadow_indigo.lerp(mist_high, clampf((l - 0.12) / 0.48, 0.0, 1.0))
			r = lerpf(r, base_col.r, 0.72)
			g = lerpf(g, base_col.g, 0.72)
			b = lerpf(b, base_col.b, 0.72)
			var valley_mist := smoothstep(0.54, 0.88, vy) * 0.18
			var peak_haze := smoothstep(0.45, 0.06, vy) * 0.11
			r = lerpf(lerpf(r, mist_low.r, valley_mist), mist_high.r * 1.08, peak_haze)
			g = lerpf(lerpf(g, mist_low.g, valley_mist), mist_high.g * 1.08, peak_haze)
			b = lerpf(lerpf(b, mist_low.b, valley_mist), mist_high.b * 1.06, peak_haze)
			var solid_a := 1.0 if a > 0.46 else smoothstep(0.14, 0.46, a)
			im.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), solid_a))
	return im

func _surf_hash2(ix: float, iy: float) -> float:
	var n := sin(ix * 127.1 + iy * 311.7) * 43758.5453
	return n - floorf(n)

func _surf_vnoise(px: float, py: float) -> float:
	var ix: float = floorf(px); var iy: float = floorf(py)
	var fx: float = px - ix; var fy: float = py - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _surf_hash2(ix, iy)
	var b := _surf_hash2(ix + 1.0, iy)
	var c := _surf_hash2(ix, iy + 1.0)
	var d := _surf_hash2(ix + 1.0, iy + 1.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

func _generate_retiro_surf_contact(src_img: Image, strength: float = 1.0, add_waterfall_froth: bool = false, is_rocks: bool = false) -> Image:
	## Refined painterly coastal surf & wet-contact AO with smooth horizontal end-tapering
	## and organic 2D mottled noise (ZERO boxy rectangular blocks or diagonal zebra stripes!).
	var w := src_img.get_width()
	var h := src_img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bot := PackedInt32Array()
	bot.resize(w)
	for x in range(w):
		bot[x] = -1
		for y in range(h - 1, -1, -1):
			if src_img.get_pixel(x, y).a > 0.35:
				bot[x] = y
				break
	# Compute contiguous run-edge distance so every isolated rock & cape tip tapers into a graceful crescent ripple!
	var min_wl := int(float(h) * 0.62)
	var taper_rad := 7 if is_rocks else 12
	for x in range(w):
		if bot[x] < min_wl:
			continue
		var by := bot[x]
		var dl := taper_rad
		for k in range(1, taper_rad + 1):
			if x - k < 0 or bot[x - k] < min_wl or abs(bot[x - k] - by) > 9:
				dl = k - 1
				break
		var dr := taper_rad
		for k in range(1, taper_rad + 1):
			if x + k >= w or bot[x + k] < min_wl or abs(bot[x + k] - by) > 9:
				dr = k - 1
				break
		var end_taper := smoothstep(0.0, float(taper_rad), float(mini(dl, dr)))
		# Keep tiny 6..12px pebbles readable with a gentle elliptical peak at their center
		if is_rocks:
			var half_span := maxf(1.0, float(dl + dr) * 0.5)
			var center_u := clampf((float(mini(dl, dr)) + 0.6) / minf(float(taper_rad), half_span + 0.8), 0.0, 1.0)
			end_taper = sin(center_u * PI * 0.5)
		var canvas_edge := clampf(float(x) / 14.0, 0.0, 1.0) * clampf(float(w - 1 - x) / 14.0, 0.0, 1.0)
		var h_mask := end_taper * canvas_edge
		if h_mask < 0.02:
			continue
		var fx := float(x)
		var n_coarse := _surf_vnoise(fx * 0.055, float(by) * 0.08)
		var n_fine := _surf_vnoise(fx * 0.24 + 13.7, float(by) * 0.19)
		var wb := clampf(0.32 + 0.68 * (n_coarse * 0.62 + n_fine * 0.38), 0.0, 1.0)
		var foam_h := (2.2 + 1.2 * wb) if is_rocks else (2.4 + 1.8 * wb)
		var sh_depth := (5.2 if is_rocks else 11.5) * clampf(strength, 0.55, 1.15)
		var y0 := maxi(0, by - 2)
		var y1 := mini(h - 1, int(ceil(float(by) + sh_depth + 3.0)))
		for y in range(y0, y1 + 1):
			var dy := float(y - by)
			var sh_a := 0.0
			if dy >= -0.5:
				sh_a = pow(clampf(1.0 - maxf(0.0, dy) / sh_depth, 0.0, 1.0), 1.85) * (0.44 if is_rocks else 0.40) * strength * h_mask
			var f_a := 0.0
			if dy >= -1.2 and dy <= foam_h:
				var f_env := 1.0 - absf(dy - 0.55) / maxf(1.1, foam_h)
				var lace := 0.55 + 0.45 * _surf_vnoise(fx * 0.38 + float(y) * 0.22, float(y) * 0.55)
				f_a = pow(maxf(0.0, f_env), 1.45) * wb * lace * (0.48 if is_rocks else 0.68) * strength * h_mask
			elif (not is_rocks) and dy > foam_h + 1.4 and dy < foam_h + 4.8:
				var r2 := 1.0 - absf(dy - (foam_h + 3.1)) / 1.7
				var break_n := smoothstep(0.42, 0.82, _surf_vnoise(fx * 0.14 + 5.1, float(y) * 0.35))
				f_a = maxf(f_a, pow(maxf(0.0, r2), 1.5) * break_n * 0.22 * strength * h_mask)
			var a := maxf(sh_a, f_a)
			if a > 0.015:
				var col := Color(0.03, 0.10, 0.15, 1.0).lerp(Color(0.86, 0.95, 0.98, 1.0), clampf(f_a / maxf(0.02, a), 0.0, 1.0))
				out.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a, 0.0, 0.78)))
	# Soft 1..3px tapered outer-wing horizontal whiskers beside isolated D6 boulders so ripples cradle each rock organically
	if is_rocks:
		for x in range(1, w - 1):
			if bot[x] >= min_wl:
				continue
			for side: int in [-1, 1]:
				var nx: int = x + side
				if bot[nx] < min_wl:
					continue
				var by := bot[nx]
				for ext in range(1, 5):
					var ex: int = x - side * (ext - 1)
					if ex < 0 or ex >= w or bot[ex] >= min_wl:
						break
					var wt := pow(1.0 - float(ext) / 5.0, 1.6) * 0.30 * strength
					for dy_i: int in [0, 1]:
						var yy := clampi(by + dy_i, 0, h - 1)
						var prev := out.get_pixel(ex, yy)
						var na := maxf(prev.a, wt * (1.0 if dy_i == 0 else 0.55))
						if na > prev.a:
							out.set_pixel(ex, yy, Color(0.76, 0.90, 0.95, na))
	if add_waterfall_froth:
		var cx := 657.0
		var cy := 297.0
		for y in range(maxi(0, 282), mini(h, 314)):
			for x in range(maxi(0, 616), mini(w, 698)):
				var d := Vector2((float(x) - cx) / 39.0, (float(y) - cy) / 12.0).length()
				if d < 1.0:
					var mottle := 0.52 + 0.48 * _surf_vnoise(float(x) * 0.22 + 3.1, float(y) * 0.28 + 7.4)
					var froth := pow(1.0 - d, 1.75) * mottle
					var prev := out.get_pixel(x, y)
					var fc := Color(0.88, 0.97, 0.99, 1.0)
					var na := clampf(maxf(prev.a, froth * 0.82), 0.0, 0.85)
					var mix_f := clampf(froth * 1.15, 0.0, 1.0)
					out.set_pixel(x, y, Color(lerpf(prev.r, fc.r, mix_f), lerpf(prev.g, fc.g, mix_f), lerpf(prev.b, fc.b, mix_f), na))
	return out

func _stylize_retiro_near_rocks_hd2d(src: Image, rect: Rect2i, out_w: int, out_h: int) -> Image:
	## Dedicated HD-2D pass for D6 near coastal breakwater rocks ("Dragon Teeth" + WinchSeaRocks):
	## sunlit cool basalt facets + wet dark brine/algae base + crisp silhouette ink.
	var im := _stylize_crop(src, rect, out_w, out_h, 1.12, 0.24, true, 0.015, false)
	for y in range(out_h):
		for x in range(out_w):
			var c := im.get_pixel(x, y)
			if c.a < 0.10:
				continue
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var lit := clampf((l - 0.34) * 1.4, 0.0, 0.35)
			im.set_pixel(x, y, Color(clampf(c.r * 0.94 + lit * 0.14, 0.0, 1.0), clampf(c.g * 0.97 + lit * 0.14, 0.0, 1.0), clampf(c.b * 1.04 + lit * 0.12, 0.0, 1.0), c.a))
	_apply_waterline_wetness(im, 12, true)
	return im

func _generate_pier_only_foam(pier_img: Image) -> Image:
	var w := pier_img.get_width()
	var h := pier_img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in range(w):
		var by := -1
		for y in range(h - 1, -1, -1):
			if pier_img.get_pixel(x, y).a > 0.32:
				by = y
				break
		if by < int(float(h) * 0.55):
			continue
		var n_w := 0.55 + 0.45 * _surf_vnoise(float(x) * 0.28, float(by) * 0.20)
		for dy_i in range(-1, 6):
			var yy := clampi(by + dy_i, 0, h - 1)
			var sh := pow(clampf(1.0 - maxf(0.0, float(dy_i)) / 5.5, 0.0, 1.0), 1.6) * 0.36 if dy_i >= 0 else 0.0
			var ring := clampf((1.0 - absf(float(dy_i) - 0.6) / 2.2) * 0.48 * n_w, 0.0, 0.52)
			var a := maxf(sh, ring)
			if a > 0.02:
				var col := Color(0.03, 0.09, 0.14).lerp(Color(0.88, 0.96, 0.99), clampf(ring / maxf(0.02, a), 0.0, 1.0))
				out.set_pixel(x, yy, Color(col.r, col.g, col.b, a))
	return out

func _build_dilated_depth_from_crop(crop: Image, alpha_mask_img: Image, out_w: int, out_h: int, dilate_iters: int, auto_stretch: bool) -> Image:
	var cur := PackedFloat32Array()
	var nxt := PackedFloat32Array()
	cur.resize(out_w * out_h)
	nxt.resize(out_w * out_h)
	var d_min: float = 1.0
	var d_max: float = 0.0
	for y in range(out_h):
		var row: int = y * out_w
		for x in range(out_w):
			var ma: float = alpha_mask_img.get_pixel(x, y).a
			var dc: Color = crop.get_pixel(x, y)
			# Exclude magenta sea-holdout chroma pixels (r high, g near 0, b high)
			var is_holdout: bool = (dc.r > 0.72 and dc.b > 0.72 and dc.g < 0.28)
			if ma > 0.16 and dc.a > 0.12 and not is_holdout:
				var zv: float = clampf((dc.r + dc.g + dc.b) / 3.0, 0.03, 1.0)
				cur[row + x] = zv
				if zv < d_min:
					d_min = zv
				if zv > d_max:
					d_max = zv
			else:
				cur[row + x] = 0.0
	if auto_stretch and (d_max - d_min) > 0.04:
		var inv_span: float = 1.0 / (d_max - d_min)
		for i in range(out_w * out_h):
			var v: float = cur[i]
			if v > 0.01:
				cur[i] = clampf(0.05 + (v - d_min) * inv_span * 0.92, 0.04, 0.98)
	# 1-pass gentle edge-preserving bilateral smooth to eliminate 8-bit quantization stair-stepping on slopes!
	for y in range(out_h):
		var row: int = y * out_w
		for x in range(out_w):
			var v0: float = cur[row + x]
			if v0 <= 0.01:
				nxt[row + x] = 0.0
				continue
			var acc: float = v0 * 2.0
			var wsum: float = 2.0
			for dy in range(-1, 2):
				var ny: int = y + dy
				if ny < 0 or ny >= out_h:
					continue
				var nrow: int = ny * out_w
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					if nx < 0 or nx >= out_w:
						continue
					var vn: float = cur[nrow + nx]
					if vn > 0.01:
						var diff: float = absf(vn - v0)
						var w_r: float = exp(-(diff * diff) / 0.010)
						acc += vn * w_r
						wsum += w_r
			nxt[row + x] = acc / wsum
	var swap_b := cur
	cur = nxt
	nxt = swap_b
	for _it in range(dilate_iters):
		for y in range(out_h):
			var row: int = y * out_w
			for x in range(out_w):
				var v: float = cur[row + x]
				if v > 0.01:
					nxt[row + x] = v
					continue
				var best: float = 0.0
				for dy in range(-1, 2):
					var ny: int = y + dy
					if ny < 0 or ny >= out_h:
						continue
					var nrow: int = ny * out_w
					for dx in range(-1, 2):
						var nx: int = x + dx
						if nx < 0 or nx >= out_w:
							continue
						var nv: float = cur[nrow + nx]
						if nv > best:
							best = nv
				nxt[row + x] = best
		var tmp := cur
		cur = nxt
		nxt = tmp
	var out := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	for y in range(out_h):
		var row: int = y * out_w
		for x in range(out_w):
			var v: float = cur[row + x]
			var orig_a: float = 1.0 if alpha_mask_img.get_pixel(x, y).a > 0.16 else 0.0
			if v > 0.01:
				out.set_pixel(x, y, Color(v, orig_a, v, 1.0))
			else:
				out.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
	return out

func _build_dilated_depth_map(depth_raw: Image, alpha_mask_img: Image, rect: Rect2i, out_w: int, out_h: int, dilate_iters: int = 24, auto_stretch: bool = false) -> Image:
	## Converts raw linear 3D world-Z depth render into a smooth edge-dilated depth map
	## (R=dilated depth [0..1], G=exact original silhouette mask [0/1]) for steep POM parallax!
	var crop := depth_raw.get_region(rect)
	crop.resize(out_w, out_h, Image.INTERPOLATE_BILINEAR)
	return _build_dilated_depth_from_crop(crop, alpha_mask_img, out_w, out_h, dilate_iters, auto_stretch)

func _build_dilated_depth_d1_aligned(depth_raw: Image, alpha_mask_img: Image, rect_m: Rect2i, sc_m: float, out_h: int, dilate_iters: int = 18) -> Image:
	var src_w: int = depth_raw.get_width()
	var cx_m: float = float(rect_m.position.x) + float(rect_m.size.x) * 0.5
	var half_span: int = int(ceil(maxf(cx_m, float(src_w) - cx_m)))
	var canvas_w: int = half_span * 2
	var canvas_h: int = rect_m.size.y
	var canvas := Image.create(canvas_w, canvas_h, false, Image.FORMAT_RGBA8)
	var dst_x0: int = half_span - int(round(cx_m))
	canvas.blit_rect(depth_raw, Rect2i(0, rect_m.position.y, src_w, canvas_h), Vector2i(dst_x0, 0))
	var out_w: int = alpha_mask_img.get_width()
	canvas.resize(out_w, out_h, Image.INTERPOLATE_BILINEAR)
	return _build_dilated_depth_from_crop(canvas, alpha_mask_img, out_w, out_h, dilate_iters, true)
