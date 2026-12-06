extends SceneTree
## Surgical V3 Art Sheet Processor & Textured Landmark Compositor.
## Converts our hand-painted JPG sheets into razor-clean, zero-fringe transparent PNGs
## in prototypes/godot-travel/assets/art/v3/, blends seamless terrain wraps,
## and composites faithful architectural/maritime landmarks using real repo textures
## (ashlar-v4, limestone-v3, oak-v4, linen-v4, sign_dragon_*) + generated basalt/flora art.

const ARTIFACT_DIR := "C:/Users/User/.gemini/antigravity/brain/0c92cb32-0b5f-4818-837f-afdaec2b982a"
const OUT_DIR := "res://assets/art/v3"
const RETIRO_TEX := "res://../godot-retiro/assets/textures"
const SHARED_SIGNS := "res://../godot-shared/ui/signs"

func _initialize() -> void:
	_run.call_deferred()

func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p)

func _load_img(abs_path: String) -> Image:
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		printerr("FAILED_LOAD: ", abs_path)
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img

func _magenta_score(c: Color) -> float:
	# Pure magenta is R=1, G=0, B=1. Score measures how strongly pixel is magenta vs content.
	var rb_min := minf(c.r, c.b)
	var rb_diff := absf(c.r - c.b)
	return (rb_min - c.g) - rb_diff * 0.65

func _key_magenta_floodfill(src: Image, soft_despill: bool = true, is_cloud: bool = false) -> Image:
	var img := src.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var bg_mask := PackedByteArray()
	bg_mask.resize(w * h)

	var queue := PackedInt32Array()
	# Seed all 4 border edges where magenta_score > 0.14
	for x in range(w):
		for y_val in [0, h - 1]:
			var y: int = int(y_val)
			var idx: int = y * w + x
			if visited[idx] == 0 and _magenta_score(img.get_pixel(x, y)) > 0.14:
				visited[idx] = 1
				bg_mask[idx] = 1
				queue.append(idx)
	for y in range(h):
		for x_val in [0, w - 1]:
			var x: int = int(x_val)
			var idx: int = y * w + x
			if visited[idx] == 0 and _magenta_score(img.get_pixel(x, y)) > 0.14:
				visited[idx] = 1
				bg_mask[idx] = 1
				queue.append(idx)

	# BFS flood-fill exterior magenta (and internal magenta pockets in tree branches!)
	var head := 0
	var thresh := 0.12 if not is_cloud else 0.08
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var cx := cur % w
		var cy := cur / w
		for d in dirs:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or nx >= w or ny < 0 or ny >= h:
				continue
			var nidx: int = ny * w + nx
			if visited[nidx] == 1:
				continue
			var c := img.get_pixel(nx, ny)
			if _magenta_score(c) > thresh:
				visited[nidx] = 1
				bg_mask[nidx] = 1
				queue.append(nidx)

	# Also clear interior bright magenta holes (between pine branches & rock arches)
	for y in range(h):
		for x in range(w):
			var idx := y * w + x
			if bg_mask[idx] == 1:
				continue
			var c := img.get_pixel(x, y)
			if _magenta_score(c) > 0.28 and c.r > 0.62 and c.b > 0.62 and c.g < 0.42:
				bg_mask[idx] = 1

	# Apply alpha & anti-fringe despill
	for y in range(h):
		for x in range(w):
			var idx := y * w + x
			var c := img.get_pixel(x, y)
			if bg_mask[idx] == 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			# Check if within 2px of background -> smooth edge feather + chroma despill!
			var near_bg := false
			for oy in range(-2, 3):
				var ny := y + oy
				if ny < 0 or ny >= h: continue
				for ox in range(-2, 3):
					var nx := x + ox
					if nx < 0 or nx >= w: continue
					if bg_mask[ny * w + nx] == 1:
						near_bg = true
						break
				if near_bg: break

			var ms := _magenta_score(c)
			if near_bg or (soft_despill and ms > 0.04):
				if is_cloud:
					# Soft alpha feathering for painterly clouds on magenta
					if ms > 0.02:
						var a := clampf(1.0 - (ms - 0.02) / 0.14, 0.0, 1.0)
						var lum := maxf(c.g, 0.55)
						var r_clean := minf(c.r, lum * 1.08)
						var b_clean := minf(c.b, lum * 1.12)
						img.set_pixel(x, y, Color(r_clean, c.g, b_clean, a))
				else:
					if ms > 0.09 and near_bg:
						img.set_pixel(x, y, Color(0, 0, 0, 0))
					elif ms > 0.015:
						var a := clampf(1.0 - maxf(0.0, ms - 0.02) / 0.10, 0.0, 1.0) if near_bg else 1.0
						var cap := c.g + 0.04
						var r_c := minf(c.r, cap) if (c.r > c.g and c.b > c.g) else c.r
						var b_c := minf(c.b, cap) if (c.r > c.g and c.b > c.g) else c.b
						img.set_pixel(x, y, Color(r_c, c.g, b_c, a))
	return img

func _crop_and_trim(img: Image, rect: Rect2i, pad: int = 2) -> Image:
	var sub := img.get_region(rect)
	var used := sub.get_used_rect()
	if used.size.x < 4 or used.size.y < 4:
		return sub
	var rx := maxi(0, used.position.x - pad)
	var ry := maxi(0, used.position.y - pad)
	var rw := mini(sub.get_width() - rx, used.size.x + pad * 2)
	var rh := mini(sub.get_height() - ry, used.size.y + pad * 2)
	return sub.get_region(Rect2i(rx, ry, rw, rh))

func _resize_max(img: Image, max_dim: int) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	if w <= max_dim and h <= max_dim:
		return img
	var sc := float(max_dim) / float(maxi(w, h))
	var out := img.duplicate() as Image
	out.resize(maxi(4, int(round(w * sc))), maxi(4, int(round(h * sc))), Image.INTERPOLATE_LANCZOS)
	return out

func _make_seamless_horizontal(img: Image, blend_frac: float = 0.14) -> Image:
	# Cross-fades left & right borders cleanly into a horizontally tileable strip!
	var w := img.get_width()
	var h := img.get_height()
	var blend_w := maxi(16, int(round(float(w) * blend_frac)))
	var new_w := w - blend_w
	var out := Image.create(new_w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(new_w):
			if x < blend_w:
				var t := float(x) / float(blend_w)
				t = t * t * (3.0 - 2.0 * t)
				var c_left := img.get_pixel(x, y)
				var c_right := img.get_pixel(x + new_w, y)
				out.set_pixel(x, y, c_right.lerp(c_left, t))
			else:
				out.set_pixel(x, y, img.get_pixel(x, y))
	return out

func _save(img: Image, name: String) -> void:
	var out_abs := _abs(OUT_DIR.path_join(name))
	img.fix_alpha_edges()
	var err := img.save_png(out_abs)
	if err == OK:
		print("SAVED_V3=", name, " ", img.get_width(), "x", img.get_height())
	else:
		printerr("SAVE_ERR=", name, " code=", err)

func _sample_tiled(tex: Image, x: int, y: int) -> Color:
	return tex.get_pixel(posmod(x, tex.get_width()), posmod(y, tex.get_height()))

func _blit_scaled(dst: Image, src: Image, dx: int, dy: int, sw: int, sh: int, tint: Color = Color.WHITE) -> void:
	var tmp := src.duplicate() as Image
	tmp.resize(maxi(2, sw), maxi(2, sh), Image.INTERPOLATE_LANCZOS)
	for y in range(tmp.get_height()):
		var ty := dy + y
		if ty < 0 or ty >= dst.get_height(): continue
		for x in range(tmp.get_width()):
			var tx := dx + x
			if tx < 0 or tx >= dst.get_width(): continue
			var s := tmp.get_pixel(x, y) * tint
			if s.a <= 0.01: continue
			var d := dst.get_pixel(tx, ty)
			var out_a := s.a + d.a * (1.0 - s.a)
			if out_a <= 0.001: continue
			var out_rgb := (Vector3(s.r, s.g, s.b) * s.a + Vector3(d.r, d.g, d.b) * d.a * (1.0 - s.a)) / out_a
			dst.set_pixel(tx, ty, Color(out_rgb.x, out_rgb.y, out_rgb.z, out_a))

func _fill_textured_rect(dst: Image, rx: int, ry: int, rw: int, rh: int, tex: Image, tint: Color, shade_top: float = 1.08, shade_bot: float = 0.78, outline: Color = Color(0.10, 0.09, 0.08, 0.85)) -> void:
	for y in range(ry, ry + rh):
		if y < 0 or y >= dst.get_height(): continue
		var vt := float(y - ry) / float(maxi(1, rh - 1))
		var sh := lerpf(shade_top, shade_bot, vt)
		for x in range(rx, rx + rw):
			if x < 0 or x >= dst.get_width(): continue
			var border := (x == rx or x == rx + rw - 1 or y == ry or y == ry + rh - 1)
			var c := _sample_tiled(tex, x, y) * tint
			c = Color(clampf(c.r * sh, 0, 1), clampf(c.g * sh, 0, 1), clampf(c.b * sh, 0, 1), 1.0)
			if border:
				c = c.lerp(outline, outline.a * 0.7)
			dst.set_pixel(x, y, c)

func _fill_textured_poly_arch(dst: Image, cx: int, bottom_y: int, half_w: int, straight_h: int, col: Color) -> void:
	for y in range(bottom_y - straight_h - half_w, bottom_y + 1):
		if y < 0 or y >= dst.get_height(): continue
		for x in range(cx - half_w, cx + half_w + 1):
			if x < 0 or x >= dst.get_width(): continue
			var inside := false
			if y >= bottom_y - straight_h:
				inside = true
			else:
				var dx := float(x - cx)
				var dy := float(y - (bottom_y - straight_h))
				inside = (dx * dx + dy * dy) <= float(half_w * half_w)
			if inside:
				var depth := clampf(float(bottom_y - y) / float(maxi(1, straight_h + half_w)), 0.0, 1.0)
				dst.set_pixel(x, y, col.lerp(Color(0.05, 0.06, 0.08, 1.0), depth * 0.55))

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_abs(OUT_DIR))

	# 1. Extract Basalt Cliffs (2x2)
	var cliff_sheet := _load_img(ARTIFACT_DIR.path_join("sheet_basalt_cliffs_1796153761032.jpg"))
	var cliffs: Array[Image] = []
	if cliff_sheet:
		var k := _key_magenta_floodfill(cliff_sheet, true, false)
		var hw := k.get_width() / 2
		var hh := k.get_height() / 2
		var names := ["v3_cliff_buttress.png", "v3_cliff_seastack.png", "v3_cliff_stepped.png", "v3_cliff_arch.png"]
		var rects := [Rect2i(0, 0, hw, hh), Rect2i(hw, 0, hw, hh), Rect2i(0, hh, hw, hh), Rect2i(hw, hh, hw, hh)]
		for i in range(4):
			var piece := _resize_max(_crop_and_trim(k, rects[i], 3), 560)
			cliffs.append(piece)
			_save(piece, names[i])

	# 2. Extract Pines A (2x2) & Pines B (2x2) -> 8 unique tree/woodland assets!
	var pines_a := _load_img(ARTIFACT_DIR.path_join("sheet_pines_a_1796153763003.jpg"))
	var pine_imgs: Array[Image] = []
	if pines_a:
		var k := _key_magenta_floodfill(pines_a, true, false)
		var hw := k.get_width() / 2
		var hh := k.get_height() / 2
		var names := ["v3_pine_ancient.png", "v3_pine_windbent.png", "v3_pine_double.png", "v3_pine_young_snag.png"]
		var rects := [Rect2i(0, 0, hw, hh), Rect2i(hw, 0, hw, hh), Rect2i(0, hh, hw, hh), Rect2i(hw, hh, hw, hh)]
		for i in range(4):
			var piece := _resize_max(_crop_and_trim(k, rects[i], 3), 520)
			pine_imgs.append(piece)
			_save(piece, names[i])

	var pines_b := _load_img(ARTIFACT_DIR.path_join("sheet_pines_b_v3_1796153795215.jpg"))
	if pines_b:
		var k := _key_magenta_floodfill(pines_b, true, false)
		var hw := k.get_width() / 2
		var hh := k.get_height() / 2
		var names := ["v3_pine_sweeping.png", "v3_pine_cluster.png", "v3_fallen_log.png", "v3_pine_grove_mid.png"]
		var rects := [Rect2i(0, 0, hw, hh), Rect2i(hw, 0, hw, hh), Rect2i(0, hh, hw, hh), Rect2i(hw, hh, hw, hh)]
		for i in range(4):
			var piece := _resize_max(_crop_and_trim(k, rects[i], 3), 520)
			pine_imgs.append(piece)
			_save(piece, names[i])

	# 3. Extract 6 Distinct Painted Clouds (+ split twin puff = 7-8 distinct clouds!)
	var cloud_sheet := _load_img(ARTIFACT_DIR.path_join("sheet_clouds_final_1796153799930.jpg"))
	if cloud_sheet:
		var k := _key_magenta_floodfill(cloud_sheet, true, true)
		var cw := k.get_width() / 3
		var ch := k.get_height() / 2
		var cnames := [
			"v3_cloud_cumulus_tall.png", "v3_cloud_strato_long.png", "v3_cloud_cirrus_wisp.png",
			"v3_cloud_cumulus_wide.png", "v3_cloud_puffs.png", "v3_cloud_seamist.png"
		]
		for row in range(2):
			for col in range(3):
				var idx := row * 3 + col
				var piece := _resize_max(_crop_and_trim(k, Rect2i(col * cw, row * ch, cw, ch), 4), 520)
				_save(piece, cnames[idx])
		# Split the twin puff cell into 2 individual drifting puff clouds for 8 total distinct shapes!
		var puff_a := _resize_max(_crop_and_trim(k, Rect2i(cw, ch, cw / 2 + 20, ch / 2 + 20), 4), 280)
		var puff_b := _resize_max(_crop_and_trim(k, Rect2i(cw + cw / 3, ch + ch / 3, cw * 2 / 3, ch * 2 / 3), 4), 300)
		_save(puff_a, "v3_cloud_puff_small.png")
		_save(puff_b, "v3_cloud_puff_low.png")

	# 4. Extract 3 Distinct Distant Atmospheric Island/Sea-Stack Horizons
	var isl_sheet := _load_img(ARTIFACT_DIR.path_join("sheet_far_islands_1796153766961.jpg"))
	if isl_sheet:
		var k := _key_magenta_floodfill(isl_sheet, true, false)
		var w := k.get_width()
		var h3 := k.get_height() / 3
		var inames := ["v3_far_island_peak.png", "v3_far_seastacks.png", "v3_far_bluff.png"]
		for i in range(3):
			var piece := _resize_max(_crop_and_trim(k, Rect2i(0, i * h3, w, h3), 2), 960)
			_save(piece, inames[i])

	# 5. Extract 6 Distinct Flora & Foreground Props
	var flora_sheet := _load_img(ARTIFACT_DIR.path_join("sheet_flora_props_1796153808661.jpg"))
	var flora_imgs: Array[Image] = []
	if flora_sheet:
		var k := _key_magenta_floodfill(flora_sheet, true, false)
		var fw := k.get_width() / 3
		var fh := k.get_height() / 2
		var fnames := [
			"v3_flora_fern.png", "v3_flora_heather.png", "v3_flora_seagrass.png",
			"v3_flora_boulders.png", "v3_fg_canopy_frame.png", "v3_flora_wildflowers.png"
		]
		for row in range(2):
			for col in range(3):
				var idx := row * 3 + col
				var piece := _resize_max(_crop_and_trim(k, Rect2i(col * fw, row * fh, fw, fh), 2), 360)
				flora_imgs.append(piece)
				_save(piece, fnames[idx])

	# 6. Extract & Seamlessly Blend 3 Terrain Cross-Section Strips
	var terrains := [
		["terrain_basalt_cliff_1796153803611.jpg", "v3_terrain_basalt.png"],
		["terrain_forest_earth_1796153808021.jpg", "v3_terrain_forest.png"],
		["terrain_sand_cove_1796153805965.jpg", "v3_terrain_cove.png"],
	]
	var basalt_terrain_img: Image = null
	for tspec in terrains:
		var raw := _load_img(ARTIFACT_DIR.path_join(tspec[0]))
		if raw:
			var keyed := _key_magenta_floodfill(raw, true, false)
			var seamless := _make_seamless_horizontal(keyed, 0.14)
			var resized := _resize_max(seamless, 1024)
			if tspec[1] == "v3_terrain_basalt.png":
				basalt_terrain_img = resized
			_save(resized, tspec[1])

	# 7. High-craft Textured Architectural, Human & Maritime Landmarks
	#    using real repo textures (ashlar-v4, limestone-v3, oak-v4, linen-v4, basalt) + generated basalt/flora!
	var ashlar := _load_img(_abs(RETIRO_TEX.path_join("ashlar-v4.webp")))
	var limestone := _load_img(_abs(RETIRO_TEX.path_join("limestone-v3.webp")))
	var oak := _load_img(_abs(RETIRO_TEX.path_join("oak-v4.webp")))
	var linen := _load_img(_abs(RETIRO_TEX.path_join("linen-v4.webp")))
	var basalt_tex := _load_img(_abs(RETIRO_TEX.path_join("basalt-coastal-albedo-v1.webp")))
	var sign_post := _load_img(_abs(SHARED_SIGNS.path_join("sign_dragon_post.png")))
	var sign_plaque := _load_img(_abs(SHARED_SIGNS.path_join("sign_dragon_plaque.png")))

	if sign_post:
		_save(_resize_max(sign_post, 220), "v3_sign_dragon_post.png")
	if sign_plaque:
		_save(_resize_max(sign_plaque, 220), "v3_sign_dragon_plaque.png")

	# 7A. Retiro del Dragón (faithful to retiro-overview.png: limestone cloister terraced on dark basalt cliff!)
	if ashlar and limestone and oak and cliffs.size() >= 3:
		var ret := Image.create(760, 480, false, Image.FORMAT_RGBA8)
		# Volcanic cliff foundation built from our painted basalt cliff buttresses!
		_blit_scaled(ret, cliffs[0], 10, 210, 390, 265, Color(0.88, 0.90, 0.94))
		_blit_scaled(ret, cliffs[2], 320, 235, 420, 240, Color(0.90, 0.92, 0.95))
		# Lower terraced cloister gallery (4 dark arched alcoves A1 + warm ashlar parapet)
		_fill_textured_rect(ret, 72, 200, 560, 118, ashlar, Color(1.06, 0.97, 0.84), 1.06, 0.82)
		for ai in range(4):
			_fill_textured_poly_arch(ret, 145 + ai * 130, 314, 34, 52, Color(0.16, 0.14, 0.13, 1.0))
			# Warm interior lantern glow inside arches
			for gy in range(268, 294):
				for gx in range(134 + ai * 130, 156 + ai * 130):
					var d := Vector2(gx - (145 + ai * 130), gy - 280).length()
					if d < 12.0:
						var cur := ret.get_pixel(gx, gy)
						ret.set_pixel(gx, gy, cur.lerp(Color(1.0, 0.78, 0.42, 1.0), (1.0 - d / 12.0) * 0.55))
		# Upper sanctuary hall (A3/A4) + stone cornice
		_fill_textured_rect(ret, 150, 96, 390, 108, limestone, Color(1.08, 1.00, 0.88), 1.10, 0.88)
		_fill_textured_rect(ret, 62, 194, 580, 12, limestone, Color(1.12, 1.05, 0.94), 1.15, 0.85)
		# Terracotta tiled gable roof (warm clay tiles matching Retiro architecture)
		for ry in range(38, 100):
			var t := float(ry - 38) / 62.0
			var x0 := int(lerpf(210.0, 122.0, t))
			var x1 := int(lerpf(485.0, 568.0, t))
			for rx in range(x0, x1):
				var tile := 0.88 + 0.12 * sin(float(rx) * 0.45) * sin(float(ry) * 0.55)
				var base := Color(0.68, 0.30, 0.22, 1.0).lerp(Color(0.46, 0.20, 0.16, 1.0), t * 0.65)
				ret.set_pixel(rx, ry, Color(base.r * tile, base.g * tile, base.b * tile, 1.0))
		# Upper warm arched windows
		for wi in range(3):
			var wx := 220 + wi * 120
			_fill_textured_poly_arch(ret, wx, 174, 18, 28, Color(0.24, 0.19, 0.15, 1.0))
			for wy in range(138, 170):
				for wx2 in range(wx - 12, wx + 13):
					ret.set_pixel(wx2, wy, Color(0.98, 0.82, 0.46, 1.0).lerp(Color(0.84, 0.54, 0.24, 1.0), float(wy - 138) / 32.0))
		# Winding timber-railed cobble approach ramp & flowerbox greenery on right
		_fill_textured_rect(ret, 540, 294, 195, 22, ashlar, Color(1.05, 0.96, 0.82), 1.05, 0.80)
		if flora_imgs.size() >= 6:
			_blit_scaled(ret, flora_imgs[5], 95, 180, 96, 42, Color(0.95, 1.0, 0.92))
			_blit_scaled(ret, flora_imgs[5], 240, 180, 96, 42, Color(0.95, 1.0, 0.92))
			_blit_scaled(ret, flora_imgs[5], 410, 180, 96, 42, Color(0.95, 1.0, 0.92))
			_blit_scaled(ret, flora_imgs[0], 560, 260, 80, 66, Color(0.92, 0.98, 0.90))
		_save(ret, "v3_retiro_monastery.png")

	# 7B. Weathered Wooden Rail with rope repair, Bahamut Stone Cairn, Trail Lantern Post, Monastery Stone Wall
	if oak and limestone and basalt_tex:
		# Weathered uneven cliff railing
		var rail := Image.create(320, 118, false, Image.FORMAT_RGBA8)
		var post_xs := [28, 126, 224, 294]
		for pi in range(post_xs.size()):
			var px: int = post_xs[pi]
			var tilt := -3 if pi == 1 else (2 if pi == 2 else 0)
			_fill_textured_rect(rail, px + tilt, 22 + (pi % 2) * 5, 16, 86, oak, Color(0.82, 0.72, 0.60), 1.08, 0.70)
		_fill_textured_rect(rail, 20, 34, 286, 11, oak, Color(0.86, 0.76, 0.64), 1.12, 0.76)
		_fill_textured_rect(rail, 22, 66, 282, 10, oak, Color(0.76, 0.67, 0.56), 1.05, 0.72)
		# Hemp rope repair lashing on post #2
		for ly in range(30, 50):
			for lx in range(118, 146):
				if ((lx + ly) % 4) < 2:
					rail.set_pixel(lx, ly, Color(0.78, 0.68, 0.48, 1.0))
		if flora_imgs.size() >= 4:
			_blit_scaled(rail, flora_imgs[3], 8, 84, 58, 34, Color(0.9, 0.92, 0.9))
			_blit_scaled(rail, flora_imgs[5], 246, 88, 66, 28, Color(0.9, 0.95, 0.88))
		_save(rail, "v3_rail_weathered.png")

		# Bahamut Stone Cairn Waymarker
		var cairn := Image.create(140, 180, false, Image.FORMAT_RGBA8)
		_fill_textured_rect(cairn, 24, 134, 92, 34, basalt_tex, Color(0.95, 0.96, 1.0), 1.05, 0.75)
		_fill_textured_rect(cairn, 36, 92, 68, 44, limestone, Color(0.98, 0.94, 0.86), 1.08, 0.80)
		_fill_textured_rect(cairn, 46, 46, 48, 48, limestone, Color(1.04, 0.98, 0.90), 1.12, 0.84)
		_fill_textured_rect(cairn, 56, 26, 28, 22, limestone, Color(1.08, 1.02, 0.94), 1.14, 0.86)
		# Platinum-blue inlaid dragon emblem
		for y in range(56, 82):
			for x in range(58, 82):
				var d := Vector2(x - 70, y - 69).length()
				if d < 10.0 and d > 5.5:
					cairn.set_pixel(x, y, Color(0.68, 0.86, 0.96, 1.0))
		if flora_imgs.size() >= 6:
			_blit_scaled(cairn, flora_imgs[5], 12, 146, 62, 30, Color(0.95, 1.0, 0.92))
		_save(cairn, "v3_bahamut_cairn.png")

		# Trail Lantern Post
		var lant := Image.create(128, 210, false, Image.FORMAT_RGBA8)
		_fill_textured_rect(lant, 32, 24, 18, 172, oak, Color(0.76, 0.64, 0.52), 1.06, 0.70)
		_fill_textured_rect(lant, 36, 30, 56, 10, oak, Color(0.74, 0.62, 0.50), 1.08, 0.74)
		_fill_textured_rect(lant, 78, 40, 4, 18, basalt_tex, Color(0.45, 0.48, 0.52), 1.0, 0.8)
		_fill_textured_rect(lant, 68, 56, 24, 30, limestone, Color(1.0, 0.82, 0.42), 1.25, 0.95)
		for y in range(44, 104):
			for x in range(48, 112):
				var d := Vector2(x - 80, y - 71).length()
				if d < 28.0:
					var cur := lant.get_pixel(x, y)
					var g := (1.0 - d / 28.0) * 0.42
					var col := Color(1.0, 0.82, 0.40, g)
					var oa := col.a + cur.a * (1.0 - col.a)
					if oa > 0.001:
						var rgb := (Vector3(col.r, col.g, col.b) * col.a + Vector3(cur.r, cur.g, cur.b) * cur.a * (1.0 - col.a)) / oa
						lant.set_pixel(x, y, Color(rgb.x, rgb.y, rgb.z, oa))
		_save(lant, "v3_trail_lantern.png")

		# Low Mediterranean Stone Terrace Wall (P1.1 near Retiro)
		var wall := Image.create(320, 96, false, Image.FORMAT_RGBA8)
		_fill_textured_rect(wall, 8, 22, 304, 68, ashlar, Color(1.04, 0.96, 0.84), 1.08, 0.76)
		_fill_textured_rect(wall, 4, 14, 312, 12, limestone, Color(1.12, 1.04, 0.92), 1.15, 0.85)
		if flora_imgs.size() >= 6:
			_blit_scaled(wall, flora_imgs[5], 190, 56, 110, 38, Color(0.94, 0.98, 0.90))
		_save(wall, "v3_stone_wall.png")

	# 7C. Faithful Bosque camino a Pleamar Camp Clearing (matching camp-forest-pleamar.png!)
	if oak and linen and flora_imgs.size() >= 4:
		var camp := Image.create(520, 290, false, Image.FORMAT_RGBA8)
		# Timber lean-to poles & pitched weathered canvas tarp shelter
		_fill_textured_rect(camp, 58, 72, 14, 182, oak, Color(0.75, 0.62, 0.48), 1.05, 0.70)
		_fill_textured_rect(camp, 252, 92, 14, 162, oak, Color(0.72, 0.58, 0.46), 1.05, 0.70)
		# Sloped weathered linen canvas roof
		for y in range(62, 150):
			var t := float(y - 62) / 88.0
			var x0 := int(lerpf(46.0, 28.0, t))
			var x1 := int(lerpf(278.0, 266.0, t))
			for x in range(x0, x1):
				var fold := 0.90 + 0.10 * sin(float(x) * 0.08 + t * 2.4)
				var c := _sample_tiled(linen, x, y) * Color(0.86, 0.76, 0.60, 1.0)
				camp.set_pixel(x, y, Color(clampf(c.r * fold, 0, 1), clampf(c.g * fold, 0, 1), clampf(c.b * fold, 0, 1), 1.0))
		# Bedrolls tucked beneath shelter
		_fill_textured_rect(camp, 96, 224, 62, 22, linen, Color(0.62, 0.36, 0.28), 1.05, 0.72)
		_fill_textured_rect(camp, 168, 228, 58, 18, linen, Color(0.32, 0.44, 0.56), 1.05, 0.72)
		# Campfire rock ring + iron tripod + cauldron + warm glowing embers
		_blit_scaled(camp, flora_imgs[3], 314, 212, 98, 48, Color(0.72, 0.68, 0.66))
		# Tripod legs
		for step in range(110):
			var f := float(step) / 110.0
			for dx in [-1, 0, 1]:
				camp.set_pixel(int(lerpf(364, 326, f)) + dx, int(lerpf(134, 246, f)), Color(0.18, 0.16, 0.16, 1.0))
				camp.set_pixel(int(lerpf(364, 404, f)) + dx, int(lerpf(134, 246, f)), Color(0.18, 0.16, 0.16, 1.0))
				camp.set_pixel(int(lerpf(364, 366, f)) + dx, int(lerpf(134, 240, f)), Color(0.24, 0.22, 0.22, 1.0))
		# Hanging cast-iron cauldron
		for cy in range(180, 212):
			for cx in range(348, 380):
				if Vector2(cx - 364, cy - 196).length() < 15.0:
					camp.set_pixel(cx, cy, Color(0.14, 0.14, 0.16, 1.0))
		# Fire glow & flames
		for fy in range(185, 250):
			for fx in range(324, 406):
				var d := Vector2((fx - 364) * 0.9, fy - 226).length()
				if d < 36.0:
					var cur := camp.get_pixel(fx, fy)
					var glow := pow(1.0 - d / 36.0, 1.6)
					var fc := Color(1.0, 0.76, 0.26, glow * 0.85).lerp(Color(1.0, 0.36, 0.08, glow * 0.7), clampf(d / 28.0, 0.0, 1.0))
					var oa := fc.a + cur.a * (1.0 - fc.a)
					if oa > 0.001:
						var rgb := (Vector3(fc.r, fc.g, fc.b) * fc.a + Vector3(cur.r, cur.g, cur.b) * cur.a * (1.0 - fc.a)) / oa
						camp.set_pixel(fx, fy, Color(rgb.x, rgb.y, rgb.z, oa))
		# Log bench on right
		_fill_textured_rect(camp, 418, 224, 88, 26, oak, Color(0.70, 0.56, 0.42), 1.08, 0.68)
		_save(camp, "v3_camp_pleamar.png")

	# 7D. Carved Volcanic Cliff Staircase (P1.4 real stone stairs embedded in columnar basalt!)
	if cliffs.size() >= 3 and basalt_tex and oak:
		var st := Image.create(680, 420, false, Image.FORMAT_RGBA8)
		# Massive cliff backing from real painted columnar basalt & stepped cliff
		_blit_scaled(st, cliffs[0], 0, 20, 420, 390, Color(0.84, 0.88, 0.92))
		_blit_scaled(st, cliffs[2], 230, 110, 440, 305, Color(0.86, 0.90, 0.94))
		# Carved stone stairs descending smoothly left-top (x=28, y=72) -> right-bottom (x=642, y=354)
		var num_steps := 18
		for si in range(num_steps):
			var f := float(si) / float(num_steps - 1)
			var sx := int(lerpf(22.0, 610.0, f))
			var sy := int(lerpf(68.0, 352.0, f))
			# Wider switchback landing mid-descent
			var sw := 78 if (si == 8 or si == 9) else 48
			_fill_textured_rect(st, sx, sy, sw, 20, basalt_tex, Color(1.06, 1.08, 1.12), 1.18, 0.72)
			# Side guide timber post & rope rail every 4th step
			if si % 4 == 0:
				_fill_textured_rect(st, sx + 10, sy - 42, 9, 44, oak, Color(0.76, 0.68, 0.56), 1.08, 0.72)
		if flora_imgs.size() >= 6:
			_blit_scaled(st, flora_imgs[0], 115, 195, 76, 60, Color(0.78, 0.90, 0.84))
			_blit_scaled(st, flora_imgs[5], 340, 285, 84, 38, Color(0.72, 0.92, 0.88))
		_save(st, "v3_pleamar_stairs_carved.png")

	# 7E. Pleamar B1 Sea Cavern Mouth (from painted basalt arch + glowing turquoise cave depths!)
	if cliffs.size() >= 4:
		var cav := Image.create(580, 390, false, Image.FORMAT_RGBA8)
		# Deep shadowed sea cave interior
		_fill_textured_poly_arch(cav, 290, 376, 155, 140, Color(0.04, 0.08, 0.12, 1.0))
		# Subtle bioluminescent turquoise/violet cave water reflections inside mouth
		for y in range(260, 372):
			for x in range(155, 425):
				if cav.get_pixel(x, y).a > 0.5:
					var wave := 0.5 + 0.5 * sin(float(x) * 0.07 + float(y) * 0.18)
					var glow := clampf((float(y) - 260.0) / 112.0, 0.0, 1.0)
					var cur := cav.get_pixel(x, y)
					var bio := Color(0.14, 0.64, 0.68, 1.0).lerp(Color(0.38, 0.34, 0.78, 1.0), wave)
					cav.set_pixel(x, y, cur.lerp(bio, glow * 0.42 * wave))
		# Wrap painted volcanic rock arch & flanking buttresses around cavern mouth
		_blit_scaled(cav, cliffs[3], 35, 22, 510, 358, Color(0.76, 0.82, 0.88))
		_blit_scaled(cav, cliffs[0], 0, 76, 190, 305, Color(0.72, 0.78, 0.84))
		_blit_scaled(cav, cliffs[1], 405, 86, 170, 295, Color(0.70, 0.76, 0.82))
		# Subtle bioluminescent mushroom accents on cavern ledges (canonical Pleamar fungi hints)
		var mpts: Array[Vector2i] = [Vector2i(148, 290), Vector2i(162, 296), Vector2i(412, 276), Vector2i(428, 284)]
		for pt in mpts:
			for oy in range(-12, 13):
				for ox in range(-12, 13):
					var d := Vector2(ox, oy).length()
					if d < 10.0:
						var px: int = pt.x + ox
						var py: int = pt.y + oy
						var cur := cav.get_pixel(px, py)
						var mc := Color(0.45, 0.95, 0.88, 1.0) if pt.x < 250 else Color(0.72, 0.55, 0.98, 1.0)
						cav.set_pixel(px, py, cur.lerp(mc, (1.0 - d / 10.0) * 0.75))
		_save(cav, "v3_pleamar_b1_cave.png")

	# 7F. Steaming Hot Springs Cove Pool (P2.3/P3.3 — ringed with real painted boulders & colorful fungi!)
	if flora_imgs.size() >= 4:
		var hs := Image.create(480, 210, false, Image.FORMAT_RGBA8)
		# Natural irregular turquoise mineral pool
		for y in range(52, 186):
			for x in range(36, 444):
				var nx := (float(x) - 240.0) / 192.0
				var ny := (float(y) - 122.0) / 56.0
				var wob := 0.08 * sin(atan2(ny, nx) * 5.0)
				var r := sqrt(nx * nx + ny * ny) + wob
				if r <= 1.0:
					var rim := smoothstep(0.75, 1.0, r)
					var ripple := 0.5 + 0.5 * sin(r * 16.0 + float(x) * 0.06)
					var col := Color(0.24, 0.86, 0.80, 0.96).lerp(Color(0.08, 0.44, 0.48, 0.98), r * 0.75)
					col = col.lerp(Color(0.76, 0.96, 0.92, 0.95), ripple * 0.18 + rim * 0.25)
					hs.set_pixel(x, y, col)
		# Ring rim with real painted mossy basalt boulders
		_blit_scaled(hs, flora_imgs[3], 6, 78, 130, 90, Color(0.84, 0.88, 0.90))
		_blit_scaled(hs, flora_imgs[3], 345, 82, 128, 86, Color(0.84, 0.88, 0.90))
		_blit_scaled(hs, flora_imgs[3], 158, 34, 150, 68, Color(0.78, 0.84, 0.88))
		# Multicolored official wind-spore fungi clusters (magenta/amber/turquoise)
		var fpts := [
			[Vector2i(88, 102), Color(0.95, 0.42, 0.68)],
			[Vector2i(112, 92), Color(0.98, 0.76, 0.28)],
			[Vector2i(368, 98), Color(0.32, 0.96, 0.84)],
			[Vector2i(392, 108), Color(0.76, 0.48, 0.98)],
		]
		for fp in fpts:
			var p: Vector2i = fp[0]
			var fc: Color = fp[1]
			for oy in range(-10, 12):
				for ox in range(-12, 13):
					if oy < 2 and Vector2(ox * 0.8, oy * 1.3).length() < 9.5:
						hs.set_pixel(p.x + ox, p.y + oy, fc)
					elif oy >= 2 and abs(ox) < 3:
						hs.set_pixel(p.x + ox, p.y + oy, Color(0.88, 0.84, 0.74, 1.0))
		_save(hs, "v3_hot_springs_pool.png")

	# 7G. Retiro Pier & Weathered Oak Rowboat (matching retiro-pier-boat.png) + Compass Rose Wreck (matching pecio-compass-rose.png)
	if oak and linen and basalt_tex:
		# Retiro Wooden Pier
		var pier := Image.create(440, 210, false, Image.FORMAT_RGBA8)
		for px in [38, 134, 230, 326, 404]:
			_fill_textured_rect(pier, px, 64, 20, 136, oak, Color(0.68, 0.56, 0.44), 1.02, 0.58)
		_fill_textured_rect(pier, 12, 76, 416, 22, oak, Color(0.86, 0.74, 0.58), 1.12, 0.78)
		_fill_textured_rect(pier, 16, 98, 408, 14, oak, Color(0.62, 0.50, 0.38), 0.95, 0.68)
		# Mooring ropes & lantern bollard
		_fill_textured_rect(pier, 396, 42, 24, 34, oak, Color(0.78, 0.66, 0.52), 1.08, 0.74)
		_save(pier, "v3_retiro_pier.png")

		# Detailed Oak Rowboat Hull (matching retiro-pier-boat.png weathered clinker planks!)
		var boat := Image.create(320, 128, false, Image.FORMAT_RGBA8)
		for y in range(20, 112):
			var t := float(y - 20) / 92.0
			var x0 := int(lerpf(12.0, 74.0, pow(t, 1.45)))
			var x1 := int(lerpf(308.0, 246.0, pow(t, 1.45)))
			for x in range(x0, x1):
				var plank := 0.84 + 0.16 * (1.0 if ((y / 14) % 2 == 0) else 0.78)
				if y % 14 == 0: plank *= 0.58
				var shade := lerpf(1.12, 0.62, t)
				var c := _sample_tiled(oak, x, y) * Color(0.88, 0.74, 0.56, 1.0)
				boat.set_pixel(x, y, Color(clampf(c.r * plank * shade, 0, 1), clampf(c.g * plank * shade, 0, 1), clampf(c.b * plank * shade, 0, 1), 1.0))
		# Gunwale rail & timber benches
		_fill_textured_rect(boat, 10, 16, 300, 10, oak, Color(0.96, 0.82, 0.64), 1.15, 0.82)
		_save(boat, "v3_rowboat_hull.png")

		# Compass Rose Wreck & Ghost Mist (faithful to pecio-compass-rose.png: mossy green-brown hull, tattered beige sail, C1 shrouds & C9 hull breach!)
		for is_ghost in [false, true]:
			var ship := Image.create(680, 440, false, Image.FORMAT_RGBA8)
			var hull_tint := Color(0.54, 0.78, 0.84, 0.72) if is_ghost else Color(0.58, 0.62, 0.48, 1.0)
			# Main mast, foremast & broken bowsprit
			_fill_textured_rect(ship, 302, 46, 22, 232, oak, hull_tint * Color(0.75, 0.72, 0.68, 1.0), 1.0, 0.68)
			_fill_textured_rect(ship, 498, 128, 16, 150, oak, hull_tint * Color(0.72, 0.70, 0.66, 1.0), 1.0, 0.68)
			_fill_textured_rect(ship, 164, 96, 286, 12, oak, hull_tint * Color(0.78, 0.74, 0.68, 1.0), 1.05, 0.72)
			# Tattered weathered beige main sail
			for sy in range(108, 224):
				for sx in range(190, 422):
					var t := float(sy - 108) / 116.0
					var tear := sin(float(sx) * 0.09) * 18.0 + cos(float(sx) * 0.21) * 10.0
					if sy > int(202.0 + tear): continue
					if abs(sx - 275) < 16 and sy > 154 and sy < 188: continue
					var c := _sample_tiled(linen, sx, sy) * (Color(0.68, 0.92, 0.96, 0.62) if is_ghost else Color(0.88, 0.84, 0.72, 1.0))
					var fold := 0.88 + 0.12 * sin(float(sx) * 0.06 + t * 2.0)
					ship.set_pixel(sx, sy, Color(clampf(c.r * fold, 0, 1), clampf(c.g * fold, 0, 1), clampf(c.b * fold, 0, 1), c.a))
			# C1 Rigging shrouds (rope ladder leading up main mast!)
			for ry in range(100, 268):
				var t := float(ry - 100) / 168.0
				var rx0 := int(lerpf(304.0, 242.0, t))
				var rx1 := int(lerpf(316.0, 312.0, t))
				ship.set_pixel(rx0, ry, Color(0.32, 0.28, 0.22, 0.9))
				ship.set_pixel(rx1, ry, Color(0.32, 0.28, 0.22, 0.9))
				if ry % 12 == 0:
					for rx in range(rx0, rx1 + 1):
						ship.set_pixel(rx, ry, Color(0.36, 0.30, 0.24, 0.88))
			# Mossy weathered sailing ship hull with raised forecastle & stern poopdeck
			for hy in range(248, 396):
				var t := float(hy - 248) / 148.0
				var x0 := int(lerpf(76.0, 168.0, pow(t, 1.35)))
				var x1 := int(lerpf(602.0, 536.0, pow(t, 1.2)))
				for hx in range(x0, x1):
					# C9 jagged stern hull breach!
					var bdist := Vector2((hx - 488) * 0.82, (hy - 332) * 1.1).length()
					if bdist < 38.0 + 6.0 * sin(atan2(hy - 332, hx - 488) * 7.0):
						ship.set_pixel(hx, hy, Color(0.05, 0.07, 0.09, 0.96))
						continue
					var plank := 0.86 if ((hy / 12) % 2 == 0) else 0.96
					if hy % 12 == 0: plank *= 0.62
					var shade := lerpf(1.08, 0.56, t)
					var c := _sample_tiled(oak, hx, hy) * hull_tint
					ship.set_pixel(hx, hy, Color(clampf(c.r * plank * shade, 0, 1), clampf(c.g * plank * shade, 0, 1), clampf(c.b * plank * shade, 0, 1), hull_tint.a))
			# Raised stern castle & rails
			_fill_textured_rect(ship, 444, 212, 160, 42, oak, hull_tint * Color(0.84, 0.80, 0.72, 1.0), 1.05, 0.74)
			_fill_textured_rect(ship, 74, 232, 128, 22, oak, hull_tint * Color(0.84, 0.80, 0.72, 1.0), 1.05, 0.74)
			_save(ship, "v3_compass_rose_ghost.png" if is_ghost else "v3_compass_rose_wreck.png")

		# Colossal Ancient Dragon Bones Reef (R1.3 — built over painted basalt sea stack!)
		if cliffs.size() >= 2:
			var db := Image.create(520, 290, false, Image.FORMAT_RGBA8)
			_blit_scaled(db, cliffs[1], 16, 98, 220, 186, Color(0.76, 0.82, 0.88))
			_blit_scaled(db, cliffs[2], 240, 128, 255, 158, Color(0.74, 0.80, 0.86))
			# Massive curved ivory-weathered dragon ribs arching out of volcanic reef
			for ri in range(6):
				var base_x := 84 + ri * 62
				var rib_h: int = 135 - absi(ri - 2) * 18
				for stp in range(120):
					var f := float(stp) / 120.0
					var rx := int(base_x + sin(f * PI * 0.85) * 44.0)
					var ry := int(228.0 - f * float(rib_h))
					var rad := int(lerpf(11.0, 3.5, f))
					for oy in range(-rad, rad + 1):
						for ox in range(-rad, rad + 1):
							if ox * ox + oy * oy <= rad * rad:
								var px := rx + ox
								var py := ry + oy
								if px >= 0 and px < 520 and py >= 0 and py < 290:
									var shade := 0.82 + 0.22 * (1.0 - float(ox + rad) / float(maxi(1, rad * 2)))
									var bone := Color(0.84, 0.81, 0.73, 1.0).lerp(Color(0.56, 0.60, 0.58, 1.0), f * 0.25)
									db.set_pixel(px, py, Color(clampf(bone.r * shade, 0, 1), clampf(bone.g * shade, 0, 1), clampf(bone.b * shade, 0, 1), 1.0))
			_save(db, "v3_dragon_bones_reef.png")

	print("V3_ART_PIPELINE_COMPLETE")
	quit(0)
