extends SceneTree
## Clean Chroma-Key Extractor & HD-2D Compositor for Bloque 4 Localized Landmarks:
##  - v4_pleamar_islet.png (from v4_pleamar_islet_walkway_raw left prop)
##  - v4_pleamar_tidal_walkway.png (from v4_pleamar_islet_walkway_raw right prop, leveled horizontal for P2.4!)
##  - v4_pleamar_b1_headland.png + v4_pleamar_b1_emissive.png (from generated raw OR curated HD-2D headland composite)
##  - v4_hot_springs_cove.png + v4_hot_springs_emissive.png (from generated raw OR curated crescent cove composite)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := ProjectSettings.globalize_path("res://assets/art/v4_3d2d")
	var v3_dir := ProjectSettings.globalize_path("res://assets/art/v3")
	var art_dir := ""
	var islet_path := ""
	var b1_path := ""
	var hs_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
		elif arg.begins_with("--islet-sheet="):
			islet_path = arg.trim_prefix("--islet-sheet=")
		elif arg.begins_with("--b1-raw="):
			b1_path = arg.trim_prefix("--b1-raw=")
		elif arg.begins_with("--hs-raw="):
			hs_path = arg.trim_prefix("--hs-raw=")
		elif arg.begins_with("--art-dir="):
			art_dir = arg.trim_prefix("--art-dir=")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Extract Pleamar Offshore Sea Islet + Leveled Horizontal Tidal Basalt Walkway
	var islet_img: Image = null
	if not islet_path.is_empty() and FileAccess.file_exists(islet_path):
		var sheet := _load_rgba(islet_path)
		if sheet != null:
			var clean := _chroma_key_magenta(sheet)
			var w := clean.get_width()
			var h := clean.get_height()
			var split_x := int(float(w) * 0.455)

			var left_reg := clean.get_region(Rect2i(0, 0, split_x, h))
			var l_crop := _crop_tight(left_reg, 8)
			l_crop = _fit_max(l_crop, 420, 440)
			l_crop.save_png(out_dir.path_join("v4_pleamar_islet.png"))
			islet_img = l_crop
			print("EXTRACTED v4_pleamar_islet.png ", l_crop.get_size())

			var right_reg := clean.get_region(Rect2i(split_x, 0, w - split_x, h))
			var r_crop := _crop_tight(right_reg, 12)
			# Gently level the diagonal stepping-stone walkway (-21 deg) into a clean horizontal causeway!
			var leveled := _rotate_image(r_crop, deg_to_rad(-21.0))
			leveled = _crop_tight(leveled, 6)
			leveled = _fit_max(leveled, 760, 260)
			leveled.save_png(out_dir.path_join("v4_pleamar_tidal_walkway.png"))
			print("EXTRACTED v4_pleamar_tidal_walkway.png ", leveled.get_size())

	# 2. Pleamar B1 Unified Coastal Headland (either generated raw OR layered HD-2D headland upgrade)
	var b1_img: Image = null
	if not b1_path.is_empty() and FileAccess.file_exists(b1_path):
		var raw_b1 := _load_rgba(b1_path)
		if raw_b1 != null:
			b1_img = _fit_max(_crop_tight(_chroma_key_magenta(raw_b1), 8), 960, 620)
	if b1_img == null:
		b1_img = _compose_pleamar_b1_headland(v3_dir, islet_img)
	if b1_img != null:
		b1_img.save_png(out_dir.path_join("v4_pleamar_b1_headland.png"))
		print("SAVED v4_pleamar_b1_headland.png ", b1_img.get_size())
		var b1_em := _build_cyan_violet_emissive(b1_img, true)
		b1_em.save_png(out_dir.path_join("v4_pleamar_b1_emissive.png"))
		print("SAVED v4_pleamar_b1_emissive.png ", b1_em.get_size())

	# 3. Hot Springs Open Crescent Lagoon (`Agitación aguas termales - Dia.jpg` faithful!)
	var hs_img: Image = null
	if not hs_path.is_empty() and FileAccess.file_exists(hs_path):
		var raw_hs := _load_rgba(hs_path)
		if raw_hs != null:
			hs_img = _fit_max(_crop_tight(_chroma_key_magenta(raw_hs), 8), 1020, 560)
	if hs_img == null:
		hs_img = _compose_hot_springs_cove(v3_dir, islet_img)
	if hs_img != null:
		hs_img.save_png(out_dir.path_join("v4_hot_springs_cove.png"))
		print("SAVED v4_hot_springs_cove.png ", hs_img.get_size())
		var hs_em := _build_cyan_violet_emissive(hs_img, false)
		hs_em.save_png(out_dir.path_join("v4_hot_springs_emissive.png"))
		print("SAVED v4_hot_springs_emissive.png ", hs_em.get_size())

	print("EXTRACT_V4_LANDMARKS_DONE")
	quit(0)

func _load_rgba(p: String) -> Image:
	var im := Image.load_from_file(p)
	if im == null or im.is_empty():
		return null
	im.convert(Image.FORMAT_RGBA8)
	return im

func _chroma_key_magenta(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := src.duplicate() as Image
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()

	# Seed BFS from all 4 image borders where pixel is strongly magenta
	for x in range(w):
		for y in [0, h - 1]:
			var idx: int = int(y) * w + x
			if visited[idx] == 0 and _is_magenta_bg(out.get_pixel(x, int(y))):
				visited[idx] = 1
				queue.append(idx)
	for y in range(h):
		for x in [0, w - 1]:
			var idx: int = y * w + int(x)
			if visited[idx] == 0 and _is_magenta_bg(out.get_pixel(int(x), y)):
				visited[idx] = 1
				queue.append(idx)

	var head := 0
	var dirs: Array[int] = [-1, 1, -w, w]
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % w
		var cy: int = cur / w
		out.set_pixel(cx, cy, Color(0, 0, 0, 0))
		for d in dirs:
			var nxt: int = cur + d
			if nxt < 0 or nxt >= w * h:
				continue
			var nx: int = nxt % w
			if abs(nx - cx) > 1:
				continue
			if visited[nxt] == 0 and _is_magenta_bg(out.get_pixel(nx, nxt / w)):
				visited[nxt] = 1
				queue.append(nxt)

	# Also remove any tiny enclosed pure-magenta pockets (e.g., sky holes inside tree branches)
	for y in range(h):
		for x in range(w):
			var cp := out.get_pixel(x, y)
			if cp.a > 0.05 and _is_magenta_bg(cp):
				out.set_pixel(x, y, Color(0, 0, 0, 0))

	# Soft edge despill & alpha feather on 2px perimeter touching cleared background
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := out.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var mag_score := minf(c.r, c.b) - c.g
			if mag_score > 0.14:
				var touch_bg := false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var nx := clampi(x + dx, 0, w - 1)
						var ny := clampi(y + dy, 0, h - 1)
						if out.get_pixel(nx, ny).a < 0.05:
							touch_bg = true
							break
					if touch_bg:
						break
				if touch_bg:
					if mag_score > 0.36:
						out.set_pixel(x, y, Color(0, 0, 0, 0))
					else:
						# Suppress magenta spill cleanly toward dark neutral edge
						var nr := minf(c.r, c.g + 0.08)
						var nb := minf(c.b, c.g + 0.08)
						var na := clampf(1.0 - (mag_score - 0.14) / 0.24, 0.12, 1.0)
						out.set_pixel(x, y, Color(nr, c.g, nb, na))
	out.fix_alpha_edges()
	return out

func _is_magenta_bg(c: Color) -> bool:
	# Pure/JPEG-compressed #FF00FF has high R & B, very low G
	return c.r > 0.62 and c.b > 0.62 and c.g < 0.36 and (minf(c.r, c.b) - c.g) > 0.34

func _crop_tight(im: Image, pad: int) -> Image:
	var r := im.get_used_rect()
	if r.size.x < 4 or r.size.y < 4:
		return im
	var x0 := maxi(0, r.position.x - pad)
	var y0 := maxi(0, r.position.y - pad)
	var x1 := mini(im.get_width(), r.position.x + r.size.x + pad)
	var y1 := mini(im.get_height(), r.position.y + r.size.y + pad)
	return im.get_region(Rect2i(x0, y0, maxi(4, x1 - x0), maxi(4, y1 - y0)))

func _fit_max(im: Image, max_w: int, max_h: int) -> Image:
	var sc := minf(float(max_w) / float(maxi(1, im.get_width())), float(max_h) / float(maxi(1, im.get_height())))
	if sc >= 0.99:
		return im
	var out := im.duplicate() as Image
	out.resize(maxi(16, int(round(im.get_width() * sc))), maxi(16, int(round(im.get_height() * sc))), Image.INTERPOLATE_LANCZOS)
	return out

func _rotate_image(src: Image, angle_rad: float) -> Image:
	var sw := src.get_width()
	var sh := src.get_height()
	var ca := cos(angle_rad)
	var sa := sin(angle_rad)
	var nw := int(ceil(absf(sw * ca) + absf(sh * sa))) + 8
	var nh := int(ceil(absf(sw * sa) + absf(sh * ca))) + 8
	var out := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	var cx := float(sw) * 0.5
	var cy := float(sh) * 0.5
	var ncx := float(nw) * 0.5
	var ncy := float(nh) * 0.5
	for y in range(nh):
		var dy := float(y) - ncy
		for x in range(nw):
			var dx := float(x) - ncx
			var sx := dx * ca + dy * sa + cx
			var sy := -dx * sa + dy * ca + cy
			if sx >= 0.0 and sx < float(sw - 1) and sy >= 0.0 and sy < float(sh - 1):
				var ix := int(floor(sx))
				var iy := int(floor(sy))
				var fx := sx - float(ix)
				var fy := sy - float(iy)
				var c00 := src.get_pixel(ix, iy)
				var c10 := src.get_pixel(ix + 1, iy)
				var c01 := src.get_pixel(ix, iy + 1)
				var c11 := src.get_pixel(ix + 1, iy + 1)
				var c0 := c00.lerp(c10, fx)
				var c1 := c01.lerp(c11, fx)
				var c := c0.lerp(c1, fy)
				if c.a > 0.06:
					out.set_pixel(x, y, c)
	out.fix_alpha_edges()
	return out

func _blit_scaled(dst: Image, src: Image, dst_pos: Vector2i, target_w: int, target_h: int, flip_h: bool = false, tint: Color = Color.WHITE) -> void:
	if src == null:
		return
	var tmp := src.duplicate() as Image
	if flip_h:
		tmp.flip_x()
	tmp.resize(maxi(4, target_w), maxi(4, target_h), Image.INTERPOLATE_LANCZOS)
	var dw := dst.get_width()
	var dh := dst.get_height()
	for y in range(tmp.get_height()):
		var dy := dst_pos.y + y
		if dy < 0 or dy >= dh:
			continue
		for x in range(tmp.get_width()):
			var dx := dst_pos.x + x
			if dx < 0 or dx >= dw:
				continue
			var sc := tmp.get_pixel(x, y)
			if sc.a <= 0.02:
				continue
			sc = Color(sc.r * tint.r, sc.g * tint.g, sc.b * tint.b, sc.a * tint.a)
			var dc := dst.get_pixel(dx, dy)
			var oa := sc.a + dc.a * (1.0 - sc.a)
			if oa > 0.001:
				var nr := (sc.r * sc.a + dc.r * dc.a * (1.0 - sc.a)) / oa
				var ng := (sc.g * sc.a + dc.g * dc.a * (1.0 - sc.a)) / oa
				var nb := (sc.b * sc.a + dc.b * dc.a * (1.0 - sc.a)) / oa
				dst.set_pixel(dx, dy, Color(nr, ng, nb, oa))

func _compose_pleamar_b1_headland(v3_dir: String, islet_img: Image) -> Image:
	# Reference-faithful layered HD-2D coastal headland matching Cuevas de Pleamar - Dia Grid:
	# Stratified warm brown-grey coastal rock flanks + lush mossy green fern/bush crown +
	# vaulted natural B1 sea cleft + restrained turquoise water & subtle cyan/violet interior glow!
	var cave := _load_rgba(v3_dir.path_join("v3_pleamar_b1_cave.png"))
	var fern := _load_rgba(v3_dir.path_join("v3_flora_fern.png"))
	var heather := _load_rgba(v3_dir.path_join("v3_flora_heather.png"))
	var cliff := _load_rgba(v3_dir.path_join("v3_cliff_buttress.png"))
	if cave == null:
		return null

	var canvas := Image.create(960, 620, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))

	# 1. Warm-grey stratified coastal headland shoulders flanking B1 (matching reference rocks)
	if islet_img != null:
		_blit_scaled(canvas, islet_img, Vector2i(14, 148), 330, 390, false, Color(0.95, 0.94, 0.92, 1.0))
		_blit_scaled(canvas, islet_img, Vector2i(618, 128), 330, 410, true, Color(0.94, 0.94, 0.93, 1.0))
	elif cliff != null:
		_blit_scaled(canvas, cliff, Vector2i(20, 140), 340, 400, false, Color(0.92, 0.90, 0.86, 1.0))
		_blit_scaled(canvas, cliff, Vector2i(600, 120), 340, 420, true, Color(0.90, 0.90, 0.88, 1.0))

	# 2. Central vaulted Pleamar B1 sea cleft (tinted slightly warmer brown-grey to unify with reference headlands)
	_blit_scaled(canvas, cave, Vector2i(120, 96), 720, 480, false, Color(0.97, 0.95, 0.91, 1.0))

	# 3. Lush emerald-green coastal moss, ferns & bushes crowning the upper headland ridge (faithful to Dia Grid!)
	if fern != null:
		_blit_scaled(canvas, fern, Vector2i(195, 130), 175, 130, false, Color(0.94, 1.04, 0.88, 1.0))
		_blit_scaled(canvas, fern, Vector2i(330, 74), 210, 145, true, Color(0.92, 1.02, 0.86, 1.0))
		_blit_scaled(canvas, fern, Vector2i(490, 56), 215, 150, false, Color(0.95, 1.04, 0.88, 1.0))
		_blit_scaled(canvas, fern, Vector2i(635, 108), 185, 135, true, Color(0.92, 1.00, 0.86, 1.0))
	if heather != null:
		_blit_scaled(canvas, heather, Vector2i(270, 118), 145, 98, false, Color(0.86, 1.02, 0.84, 0.94))
		_blit_scaled(canvas, heather, Vector2i(565, 92), 150, 102, true, Color(0.88, 1.00, 0.84, 0.94))

	# 4. Subtle restrained violet/amber depth cue deep inside the shadowed cleft (NO spoilers of B2-B6!)
	var cw := canvas.get_width()
	var ch := canvas.get_height()
	for y in range(280, 520):
		for x in range(365, 595):
			var c := canvas.get_pixel(x, y)
			if c.a < 0.2:
				continue
			# Only subtly enrich the dark shadowed interior mouth
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if l < 0.30 and c.b >= c.r:
				var dx := (float(x) - 480.0) / 115.0
				var dy := (float(y) - 385.0) / 100.0
				var rad := clampf(1.0 - (dx * dx + dy * dy), 0.0, 1.0)
				if rad > 0.05:
					# Deep mystical violet-cyan interior hint + faint warm amber sparkle far inside
					var vr := clampf(c.r + rad * 0.08, 0.0, 1.0)
					var vg := clampf(c.g + rad * 0.06, 0.0, 1.0)
					var vb := clampf(c.b + rad * 0.14, 0.0, 1.0)
					canvas.set_pixel(x, y, Color(vr, vg, vb, c.a))

	return _crop_tight(canvas, 6)

func _compose_hot_springs_cove(v3_dir: String, islet_img: Image) -> Image:
	# Strictly faithful to `Agitación aguas termales - Dia.jpg` in lateral 2.5D HD-2D:
	# - Sweeping crescent/horseshoe enclosure of irregular mossy pale-grey layered boulders
	# - Crowned along the upper rim with vibrant turquoise-teal foliage, shrubs & wind-bent pines
	# - WIDE OPEN along the front/ocean edge so the luminous turquoise lagoon flows toward the sea!
	# - 4 white foaming hot-water streams cascading over the rim into concentric turquoise ripples!
	# - ZERO creatures/drakes visible (spoiler-free until Perception succeeds!)
	var boulders := _load_rgba(v3_dir.path_join("v3_flora_boulders.png"))
	var cliff_step := _load_rgba(v3_dir.path_join("v3_cliff_stepped.png"))
	var pine_sw := _load_rgba(v3_dir.path_join("v3_pine_sweeping.png"))
	var pine_wb := _load_rgba(v3_dir.path_join("v3_pine_windbent.png"))
	var fern := _load_rgba(v3_dir.path_join("v3_flora_fern.png"))
	var seagrass := _load_rgba(v3_dir.path_join("v3_flora_seagrass.png"))

	var w := 1020
	var h := 520
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# 1. Back sweeping crescent boulder barrier (left arm -> curved back wall -> right arm, OPEN front!)
	var stone_pale := Color(1.06, 1.04, 1.00, 1.0)
	var stone_mid := Color(0.96, 0.96, 0.94, 1.0)
	if cliff_step != null:
		_blit_scaled(img, cliff_step, Vector2i(140, 128), 320, 220, false, stone_mid)
		_blit_scaled(img, cliff_step, Vector2i(560, 126), 320, 220, true, stone_mid)
	if islet_img != null:
		_blit_scaled(img, islet_img, Vector2i(320, 112), 240, 240, false, stone_pale)
		_blit_scaled(img, islet_img, Vector2i(468, 114), 240, 240, true, stone_pale)
	if boulders != null:
		# Left curving rocky horn
		_blit_scaled(img, boulders, Vector2i(42, 232), 230, 170, false, stone_pale)
		_blit_scaled(img, boulders, Vector2i(130, 198), 240, 165, true, stone_mid)
		# Back horseshoe rim boulders
		_blit_scaled(img, boulders, Vector2i(260, 182), 245, 165, false, stone_pale)
		_blit_scaled(img, boulders, Vector2i(490, 180), 255, 168, true, stone_pale)
		# Right curving rocky horn
		_blit_scaled(img, boulders, Vector2i(655, 200), 235, 165, false, stone_mid)
		_blit_scaled(img, boulders, Vector2i(745, 236), 232, 168, true, stone_pale)

	# 2. Vibrant turquoise-teal foliage crown along the crescent boulder rim (hallmark of reference!)
	var teal_tree := Color(0.56, 1.12, 1.06, 1.0)
	var teal_bush := Color(0.52, 1.14, 1.08, 1.0)
	if pine_wb != null:
		_blit_scaled(img, pine_wb, Vector2i(118, 28), 195, 215, false, teal_tree)
		_blit_scaled(img, pine_wb, Vector2i(695, 34), 195, 210, true, teal_tree)
	if pine_sw != null:
		_blit_scaled(img, pine_sw, Vector2i(278, 18), 210, 225, false, teal_tree)
		_blit_scaled(img, pine_sw, Vector2i(525, 24), 205, 220, true, teal_tree)
	if fern != null:
		for fpos in [Vector2i(95, 188), Vector2i(225, 152), Vector2i(392, 134), Vector2i(556, 138), Vector2i(700, 156), Vector2i(804, 192)]:
			_blit_scaled(img, fern, fpos, 140, 98, fpos.x > 480, teal_bush)
	if seagrass != null:
		for spos in [Vector2i(150, 220), Vector2i(325, 178), Vector2i(615, 178), Vector2i(770, 224)]:
			_blit_scaled(img, seagrass, spos, 115, 76, spos.x > 480, teal_bush)

	# 3. Luminous crystal-clear turquoise-emerald geothermal lagoon (WIDE OPEN to the ocean at the bottom!)
	var cx := 510.0
	var cy := 366.0
	var rx := 348.0
	var ry := 102.0
	for y in range(256, 488):
		for x in range(118, 902):
			var nx := (float(x) - cx) / rx
			var ny := (float(y) - cy) / ry
			# Open horseshoe mouth at front-bottom: extend gently toward ocean with soft feathered alpha!
			var mouth := clampf((ny - 0.15) * (1.0 - absf(nx) * 1.15), 0.0, 1.0)
			var dist := sqrt(nx * nx + ny * ny)
			if dist < 1.06 or (ny > 0.20 and absf(nx) < 0.72 and y < 482):
				var rim_d := clampf(1.0 - dist, 0.0, 1.0)
				var alpha := smoothstep(1.06, 0.88, dist)
				if ny > 0.25 and absf(nx) < 0.72:
					# Soft blend open to ocean water along bottom edge
					var open_a := smoothstep(482.0, 422.0, float(y)) * smoothstep(0.74, 0.42, absf(nx))
					alpha = maxf(alpha, open_a * 0.92)
				if alpha <= 0.02:
					continue
				# Concentric geothermal ripples & luminous cyan-turquoise gradient
				var rip := 0.5 + 0.5 * sin(dist * 26.0 - nx * 4.0)
				var glow := clampf(0.42 + rim_d * 0.65 - mouth * 0.28, 0.0, 1.0)
				var col_deep := Color(0.10, 0.56, 0.64, 1.0)
				var col_mid := Color(0.18, 0.84, 0.82, 1.0)
				var col_bright := Color(0.56, 0.98, 0.94, 1.0)
				var wc := col_deep.lerp(col_mid, glow).lerp(col_bright, clampf(rip * 0.28 + rim_d * 0.25, 0.0, 0.55))
				# Pale mineral sinter edge where pool meets the back/side boulders (not the open ocean mouth!)
				if dist > 0.85 and ny < 0.35:
					var sinter := smoothstep(0.85, 0.96, dist) * (1.0 - smoothstep(0.97, 1.05, dist))
					wc = wc.lerp(Color(0.84, 0.94, 0.92, 1.0), sinter * 0.65)
				var dst := img.get_pixel(x, y)
				var oa := alpha + dst.a * (1.0 - alpha)
				var out_c := Color(
					(wc.r * alpha + dst.r * dst.a * (1.0 - alpha)) / maxf(0.001, oa),
					(wc.g * alpha + dst.g * dst.a * (1.0 - alpha)) / maxf(0.001, oa),
					(wc.b * alpha + dst.b * dst.a * (1.0 - alpha)) / maxf(0.001, oa),
					oa
				)
				img.set_pixel(x, y, out_c)

	# 4. Four frothy white foaming hot-water streams cascading from the rocky rim into concentric splash rings!
	var streams := [
		[282.0, 248.0, 316.0, 326.0],
		[430.0, 232.0, 444.0, 314.0],
		[578.0, 232.0, 566.0, 314.0],
		[736.0, 248.0, 702.0, 326.0],
	]
	for st in streams:
		var x0: float = st[0]
		var y0: float = st[1]
		var x1: float = st[2]
		var y1: float = st[3]
		var steps := 48
		for s in range(steps + 1):
			var t := float(s) / float(steps)
			var px := lerpf(x0, x1, t) + sin(t * 9.0) * 3.0
			var py := lerpf(y0, y1, t * t * 0.35 + t * 0.65)
			var rad := lerpf(5.0, 10.5, t)
			for dy in range(-int(rad) - 2, int(rad) + 3):
				for dx in range(-int(rad) - 2, int(rad) + 3):
					var ix := int(px) + dx
					var iy := int(py) + dy
					if ix < 0 or ix >= w or iy < 0 or iy >= h:
						continue
					var d := sqrt(float(dx * dx + dy * dy)) / rad
					if d < 1.0:
						var fa := (1.0 - d * d) * (0.68 + 0.24 * sin(t * 22.0 + float(dx) * 0.6))
						var foam_c := Color(0.92, 0.99, 0.99, 1.0).lerp(Color(0.58, 0.96, 0.94, 1.0), d * 0.55)
						var prev := img.get_pixel(ix, iy)
						var na := clampf(fa + prev.a * (1.0 - fa), 0.0, 1.0)
						img.set_pixel(ix, iy, Color(
							lerpf(prev.r, foam_c.r, fa),
							lerpf(prev.g, foam_c.g, fa),
							lerpf(prev.b, foam_c.b, fa),
							na
						))
		# Concentric white-turquoise splash ring where cascade meets the lagoon
		for dy in range(-22, 23):
			for dx in range(-44, 45):
				var ix := int(x1) + dx
				var iy := int(y1) + dy
				if ix < 0 or ix >= w or iy < 0 or iy >= h:
					continue
				var rd := sqrt(pow(float(dx) / 38.0, 2.0) + pow(float(dy) / 15.0, 2.0))
				if rd < 1.1:
					var ring := exp(-pow((rd - 0.55) * 6.5, 2.0)) * 0.65 + exp(-pow((rd - 0.92) * 8.0, 2.0)) * 0.42 + exp(-pow(rd * 4.0, 2.0)) * 0.72
					if ring > 0.05:
						var prev := img.get_pixel(ix, iy)
						img.set_pixel(ix, iy, prev.lerp(Color(0.93, 0.99, 1.0, maxf(prev.a, ring)), clampf(ring, 0.0, 0.85)))

	# 5. Front-left & front-right framing horn boulders anchoring the crescent arms (keeping center WIDE OPEN!)
	if boulders != null:
		_blit_scaled(img, boulders, Vector2i(28, 302), 195, 148, false, Color(0.94, 0.96, 0.95, 1.0))
		_blit_scaled(img, boulders, Vector2i(796, 302), 195, 148, true, Color(0.94, 0.96, 0.95, 1.0))

	img.fix_alpha_edges()
	return _crop_tight(img, 6)

func _build_cyan_violet_emissive(src: Image, is_pleamar: bool) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var em := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c := src.get_pixel(x, y)
			if c.a < 0.15:
				continue
			# Detect natural glowing cyan/turquoise/bioluminescent spots cleanly
			var cyan_score := ((c.g * 0.55 + c.b * 0.45) - c.r * 0.85)
			if is_pleamar:
				var violet_score := (c.b * 0.65 + c.r * 0.35 - c.g * 0.90)
				var s := maxf((cyan_score - 0.14) * 2.2, (violet_score - 0.18) * 1.4)
				if s > 0.06 and y > int(h * 0.34):
					em.set_pixel(x, y, Color(c.r * 0.8 + 0.1, c.g * 0.95 + 0.05, c.b * 0.95 + 0.05, clampf(s * 0.78, 0.0, 0.85)))
			else:
				# Hot Springs luminous turquoise lagoon & cascades glow gently at night!
				var s := (cyan_score - 0.08) * 2.0
				if s > 0.06 and y > int(h * 0.38):
					em.set_pixel(x, y, Color(0.24, 0.92, 0.88, clampf(s * 0.68, 0.0, 0.76)))
	return em
