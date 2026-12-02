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
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--raw-dir="):
			raw_dir = arg.trim_prefix("--raw-dir=")
		elif arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
	if raw_dir.is_empty():
		raw_dir = ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b4/raw_3d2d")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://../../prototypes/godot-travel/assets/art/v4_3d2d")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. RETIRO MARITIME + ALIGNED EMISSIVE MASK
	var r_mar := _load_rgba(raw_dir.path_join("retiro_maritime_raw.png"))
	if r_mar != null:
		var rect_m := _padded_used_rect(r_mar, 10)
		var out_m := _stylize_crop(r_mar, rect_m, 1180, 620, 1.18, 0.34)
		out_m.save_png(out_dir.path_join("v4_retiro_maritime.png"))
		print("STYLIZED v4_retiro_maritime.png ", out_m.get_size())
		var e_mar := _load_rgba(raw_dir.path_join("retiro_maritime_emissive_raw.png"))
		if e_mar != null:
			var out_em := _extract_emissive_mask(e_mar, rect_m, out_m.get_width(), out_m.get_height())
			out_em.save_png(out_dir.path_join("v4_retiro_maritime_emissive.png"))
			print("STYLIZED v4_retiro_maritime_emissive.png ", out_em.get_size())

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

	# 3. RETIRO PIER 3D (foreground parallax layer)
	var r_pier := _load_rgba(raw_dir.path_join("retiro_pier_3d_raw.png"))
	if r_pier != null:
		var rect_p := _padded_used_rect(r_pier, 10)
		var out_p := _stylize_crop(r_pier, rect_p, 560, 290, 1.14, 0.38)
		out_p.save_png(out_dir.path_join("v4_retiro_pier_3d.png"))
		print("STYLIZED v4_retiro_pier_3d.png ", out_p.get_size())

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
