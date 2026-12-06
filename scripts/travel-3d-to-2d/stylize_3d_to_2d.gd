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
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--raw-dir="):
			raw_dir = arg.trim_prefix("--raw-dir=")
		elif arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
		elif arg == "--retiro-maritime-only":
			retiro_maritime_only = true
	if raw_dir.is_empty():
		raw_dir = ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b4/raw_3d2d")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://../../prototypes/godot-travel/assets/art/v4_3d2d")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. RETIRO MARITIME + PIXEL-ALIGNED PIER + ALIGNED EMISSIVE MASK (SHARED UNION RECT!)
	var r_mar := _load_rgba(raw_dir.path_join("retiro_maritime_raw.png"))
	var r_pier := _load_rgba(raw_dir.path_join("retiro_pier_3d_raw.png"))
	if r_mar != null:
		var rect_m := _padded_used_rect(r_mar, 12)
		if r_pier != null and r_pier.get_size() == r_mar.get_size():
			var rp := _padded_used_rect(r_pier, 12)
			if rp.size.x > 4 and rp.size.y > 4:
				rect_m = rect_m.merge(rp)
		rect_m = rect_m.intersection(Rect2i(Vector2i.ZERO, r_mar.get_size()))
		# High-res HD-2D maritime Retiro (1560px wide) preserving crisp temple, terraces, stairs & forest relief!
		var out_m := _stylize_retiro_maritime_hd2d(r_mar, rect_m, 1560, 780)
		out_m.save_png(out_dir.path_join("v4_retiro_maritime.png"))
		print("STYLIZED v4_retiro_maritime.png ", out_m.get_size())

		var e_mar := _load_rgba(raw_dir.path_join("retiro_maritime_emissive_raw.png"))
		if e_mar != null:
			var out_em := _extract_emissive_mask_soft(e_mar, rect_m, out_m.get_width(), out_m.get_height())
			out_em.save_png(out_dir.path_join("v4_retiro_maritime_emissive.png"))
			print("STYLIZED v4_retiro_maritime_emissive.png ", out_em.get_size())

		if r_pier != null and r_pier.get_size() == r_mar.get_size():
			var out_p := _stylize_retiro_pier_hd2d(r_pier, rect_m, out_m.get_width(), out_m.get_height())
			out_p.save_png(out_dir.path_join("v4_retiro_pier_3d.png"))
			print("STYLIZED v4_retiro_pier_3d.png (shared union) ", out_p.get_size())
			var out_foam := _generate_coastal_shore_contact(out_m, out_p)
			out_foam.save_png(out_dir.path_join("v4_retiro_maritime_shore_foam.png"))
			print("GENERATED v4_retiro_maritime_shore_foam.png ", out_foam.get_size())
		elif r_pier != null:
			var rect_p := _padded_used_rect(r_pier, 10)
			var out_p := _stylize_crop(r_pier, rect_p, 560, 290, 1.14, 0.38)
			out_p.save_png(out_dir.path_join("v4_retiro_pier_3d.png"))
			print("STYLIZED v4_retiro_pier_3d.png ", out_p.get_size())

	if retiro_maritime_only:
		print("STYLIZE_3D2D_DONE (retiro_maritime_only)")
		quit(0)
		return

	# 2. RETIRO TERRESTRIAL + ALIGNED EMISSIVE MASK
	var r_ter := _load_rgba(raw_dir.path_join("retiro_terrestrial_raw.png"))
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

	# 4. PECIO SHIP + DRAGON BONES + REEFS (SHARED UNION BOUNDING RECT -> PIXEL-EXACT ALIGNMENT!)
	var p_ship := _load_rgba(raw_dir.path_join("pecio_ship_raw.png"))
	var p_bones := _load_rgba(raw_dir.path_join("pecio_bones_raw.png"))
	var p_reefs := _load_rgba(raw_dir.path_join("pecio_reefs_raw.png"))
	if p_ship != null:
		var urect := _padded_used_rect(p_ship, 14)
		if p_bones != null:
			var rb := _padded_used_rect(p_bones, 14)
			if rb.size.x > 4 and rb.size.y > 4:
				urect = urect.merge(rb)
		if p_reefs != null:
			var rr := _padded_used_rect(p_reefs, 14)
			if rr.size.x > 4 and rr.size.y > 4:
				urect = urect.merge(rr)
		urect = urect.intersection(Rect2i(Vector2i.ZERO, p_ship.get_size()))

		var out_ship := _stylize_crop(p_ship, urect, 1160, 580, 1.18, 0.34, false, 0.05, false)
		out_ship.save_png(out_dir.path_join("v4_pecio_ship.png"))
		print("STYLIZED v4_pecio_ship.png ", out_ship.get_size())

		# Exact same-ship Curse-Broken Mist variant (ZERO incompatible ship swap!)
		var out_ghost := _make_ghost_variant(out_ship)
		out_ghost.save_png(out_dir.path_join("v4_pecio_ship_ghost.png"))
		print("STYLIZED v4_pecio_ship_ghost.png ", out_ghost.get_size())

		if p_bones != null:
			var out_bones := _stylize_crop(p_bones, urect, out_ship.get_width(), out_ship.get_height(), 1.12, 0.36, true, 0.08, true)
			_strip_center_speck(out_bones)
			out_bones.save_png(out_dir.path_join("v4_pecio_bones.png"))
			print("STYLIZED v4_pecio_bones.png ", out_bones.get_size())

		if p_reefs != null:
			var out_reefs := _stylize_crop(p_reefs, urect, out_ship.get_width(), out_ship.get_height(), 1.16, 0.30, true, 0.07, false)
			_strip_underwater_reef_corals(out_reefs)
			out_reefs.save_png(out_dir.path_join("v4_pecio_reefs.png"))
			print("STYLIZED v4_pecio_reefs.png ", out_reefs.get_size())

	# 5. PECIO APPROACH BONES (R1.3 early skeletal spine & spires reveal)
	var p_app := _load_rgba(raw_dir.path_join("pecio_approach_bones_raw.png"))
	if p_app != null:
		var ra := _padded_used_rect(p_app, 12)
		var out_app := _stylize_crop(p_app, ra, 780, 380, 1.12, 0.36, false, 0.08, true)
		out_app.save_png(out_dir.path_join("v4_pecio_approach_bones.png"))
		print("STYLIZED v4_pecio_approach_bones.png ", out_app.get_size())

	print("STYLIZE_3D2D_DONE")
	quit(0)

func _load_rgba(p: String) -> Image:
	if not FileAccess.file_exists(p):
		return null
	var im := Image.load_from_file(p)
	if im == null or im.is_empty():
		return null
	im.convert(Image.FORMAT_RGBA8)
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
		for dx in range(-4, 5):
			var nx := clampi(x + dx, 0, w - 1)
			if bot_cliff[nx] >= int(h * 0.52):
				s += float(bot_cliff[nx])
				cnt += 1.0
		smooth_bot[x] = s / maxf(1.0, cnt)

	for x in range(w):
		var vx := float(x) / float(maxi(1, w - 1))
		var by := smooth_bot[x]
		if by > 0.0:
			var is_sw_cove := vx < 0.44
			# SW rocky cove has wider luminous turquoise shallows (matching Imagen B!); main sheer cliff has crisp tight surf + dark cliff shadow
			var shallow_depth := (52.0 if is_sw_cove else 24.0) * (0.85 + 0.15 * sin(vx * 29.0))
			var foam_thick := (5.5 if is_sw_cove else 4.2) + 2.2 * sin(vx * 78.0 + 0.6) * cos(vx * 33.0)
			var y_start := maxi(0, int(by) - 4)
			var y_end := mini(h - 1, int(by + shallow_depth + 12.0))
			for y in range(y_start, y_end + 1):
				var dy := float(y) - by
				if dy < -3.0:
					continue
				# 1. Soft dark cliff-base broken horizontal water shadow/reflection beneath sheer basalt face
				var sh_a := 0.0
				if dy >= 0.0 and dy < 34.0 and not is_sw_cove:
					var h_rip := 0.72 + 0.28 * sin(dy * 0.85 + vx * 44.0)
					sh_a = pow(1.0 - dy / 34.0, 1.4) * 0.54 * h_rip
				# 2. Luminous coastal turquoise shallows (strongest in SW cove like Imagen B, subtle along cliff & WinchSeaRocks)
				var turq_a := 0.0
				if dy >= -1.0 and dy < shallow_depth:
					var t_env := clampf(1.0 - maxf(0.0, dy) / shallow_depth, 0.0, 1.0)
					var cov_f := 0.52 if is_sw_cove else (0.34 if vx > 0.88 else 0.18)
					turq_a = pow(t_env, 1.35) * cov_f * (0.82 + 0.18 * sin(vx * 42.0 + dy * 0.18))
				# 3. Crisp broken white surf line hugging the exact rocky waterline!
				var foam_a := 0.0
				var wave_break := 0.58 + 0.42 * sin(vx * 94.0 + 1.2) * cos(vx * 41.0 - 0.5)
				if dy >= -2.5 and dy <= foam_thick:
					var f_env := 1.0 - absf(dy - 1.2) / maxf(1.5, foam_thick)
					foam_a = clampf(pow(maxf(0.0, f_env), 1.15) * wave_break * 0.88, 0.0, 0.88)
				# Secondary faint outer surf ripple 7..13px out from rocks
				if dy > foam_thick + 2.0 and dy < foam_thick + 9.0:
					var r2 := 1.0 - absf(dy - (foam_thick + 5.5)) / 3.5
					foam_a = maxf(foam_a, clampf(r2 * wave_break * 0.32, 0.0, 0.34))

				var col := Color(0.05, 0.14, 0.21, 0.0)
				var alpha := 0.0
				if turq_a > 0.01:
					col = Color(0.16, 0.62, 0.68, turq_a)
					alpha = turq_a
				if sh_a > 0.01:
					col = col.lerp(Color(0.03, 0.08, 0.13, 1.0), clampf(sh_a / maxf(0.01, alpha + sh_a), 0.0, 0.82))
					alpha = clampf(alpha + sh_a * 0.65, 0.0, 0.90)
				if foam_a > 0.02:
					col = col.lerp(Color(0.92, 0.97, 0.99, 1.0), clampf(foam_a * 1.15, 0.0, 1.0))
					alpha = maxf(alpha, foam_a)
				if alpha > 0.01:
					# Softly fade extreme far-left 10px edge
					var edge_f := clampf(float(x) / 10.0, 0.0, 1.0) if x < 10 else 1.0
					out.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(alpha * edge_f, 0.0, 0.94)))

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

func _stylize_retiro_maritime_hd2d(src: Image, rect: Rect2i, max_w: int, max_h: int) -> Image:
	# Dedicated HD-2D maritime Retiro pass preserving 100% of real 3D geometry & perspective while
	# clarifying terraces/stairs/architecture (P1.5), adding organic tonal variety & depth to the pine forest (P1.4),
	# grounding the wet dark basalt waterline, and stripping stray pink coral specks below the SW cove!
	var crop := src.get_region(rect)
	var sc := minf(float(max_w) / float(maxi(1, rect.size.x)), float(max_h) / float(maxi(1, rect.size.y)))
	var nw := maxi(16, int(round(float(rect.size.x) * sc)))
	var nh := maxi(16, int(round(float(rect.size.y) * sc)))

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
			# Clean isolated pinkish submerged coral specks & stray underwater twigs below SW beach rocks, plus tiny bird speck upper-right
			if c.a > 0.08:
				var is_coral := (x < int(nw * 0.24) and y > int(nh * 0.80) and c.r > c.g * 1.16 and c.b > c.g * 1.05)
				var is_twig := (x < int(nw * 0.16) and y > int(nh * 0.90) and (c.r + c.g + c.b) / 3.0 > 0.32)
				var is_bird := (x > int(nw * 0.77) and x < int(nw * 0.82) and y < int(nh * 0.18))
				if is_coral or is_twig or is_bird:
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
				var is_foliage := (g > r * 1.045) and (g > b * 1.04) and (vy < 0.62)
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
					# P1.5: Clarify architectural terraces, stairs, temple colonnade & A2 timber/stonework!
					var sat_s := 1.18
					r = clampf(lerpf(l, r, sat_s) * 1.10 + 0.018, 0.0, 1.0)
					g = clampf(lerpf(l, g, sat_s) * 1.06 + 0.012, 0.0, 1.0)
					b = clampf(lerpf(l, b, sat_s) * 0.98, 0.0, 1.0)
				else:
					# Rich volcanic basalt cliff facets (cool deep shadow crevices + crisp neutral-slate relief)
					var sat_r := 1.10
					r = clampf(lerpf(l, r, sat_r) * 0.98 + 0.012, 0.0, 1.0)
					g = clampf(lerpf(l, g, sat_r) * 1.01 + 0.015, 0.0, 1.0)
					b = clampf(lerpf(l, b, sat_r) * 1.06 + 0.020, 0.0, 1.0)

				# Natural wet-basalt darkening along the immediate coastal waterline (lowest 18px of cliff/rocks)
				var dist_bot := bottom_y[x] - y
				if bottom_y[x] > int(nh * 0.58) and dist_bot >= 0 and dist_bot < 20:
					var wet_f := (1.0 - float(dist_bot) / 20.0) * 0.28
					r *= (1.0 - wet_f * 1.05)
					g *= (1.0 - wet_f * 0.92)
					b *= (1.0 - wet_f * 0.72)

				# Crisp Sobel architectural & rock-facet crease ink
				if x > 0 and x < nw - 1 and y > 0 and y < nh - 1:
					var gx := -lumas[(y - 1) * nw + (x - 1)] + lumas[(y - 1) * nw + (x + 1)] \
						- 2.0 * lumas[y * nw + (x - 1)] + 2.0 * lumas[y * nw + (x + 1)] \
						- lumas[(y + 1) * nw + (x - 1)] + lumas[(y + 1) * nw + (x + 1)]
					var gy := -lumas[(y - 1) * nw + (x - 1)] - 2.0 * lumas[(y - 1) * nw + x] - lumas[(y - 1) * nw + (x + 1)] \
						+ lumas[(y + 1) * nw + (x - 1)] + 2.0 * lumas[(y + 1) * nw + x] + lumas[(y + 1) * nw + (x + 1)]
					var edge := clampf((sqrt(gx * gx + gy * gy) - 0.22) * 1.38, 0.0, 1.0)
					var ink_w := 0.24 if is_foliage else (0.30 if is_warm_stone else 0.26)
					if edge > 0.02:
						r = lerpf(r, ink_col.r, edge * ink_w)
						g = lerpf(g, ink_col.g, edge * ink_w)
						b = lerpf(b, ink_col.b, edge * ink_w)

				# Softly feather extreme far-left edge (first 24px) only if touching raw left border so return camera NEVER shows a vertical cut!
				var edge_a := 1.0
				if x < 24 and rect.position.x <= 4:
					edge_a = smoothstep(0.0, 24.0, float(x))
				out.set_pixel(x, y, Color(r, g, b, clampf((a - 0.10) / 0.85, 0.0, 1.0) * edge_a))
			else:
				# Crisp subtle 1px silhouette outline (softer on upper forest crest, crisper on architecture/cliff)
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
				if max_na > 0.48 and x >= 6:
					out.set_pixel(x, y, Color(ink_col.r, ink_col.g, ink_col.b, clampf(max_na * 0.72, 0.0, 0.78)))
				else:
					out.set_pixel(x, y, Color(0, 0, 0, 0))
	out.fix_alpha_edges()
	return out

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
