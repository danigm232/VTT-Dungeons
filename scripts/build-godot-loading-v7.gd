extends SceneTree
## Rebuilds the native Godot loading atlases, catalog.json, and ground_contacts.json:
## - Integrates validated high-res canonical definitions (Mike talk/open-door/open-chest + retouched Medicine,
##   Mía v6 medicine/pickpocket/deception/performance/scroll/scroll-walk + idle8/open-door/open-chest,
##   Trinity v6 scroll + idle8/open-door/open-chest).
## - Fixes Perception Mike mirror=true, Persuasion crossed-arms failure order, paired NPC scale balance,
##   Stealth/Nature/Deception/Investigation tracks, and Mía accent label.
## - Purges 100% of unused dead frames (including legacy atlas-0), eliminates region!=frame downscaling,
##   cleans low stray alpha residue, and regenerates ground_contacts.json across all 3 projects.

const ROOT := "C:/Users/User/Desktop/Dungeons/"
const PROJECTS := ["pecio", "retiro", "campamentos"]

var old_catalog: Dictionary = {}
var old_atlases: Array[Image] = []

var new_frames: Array = []
var new_images: Array[Image] = []
var frame_cache: Dictionary = {} # key -> new_frame_id

var new_selections: Array = []
var selection_cache: Dictionary = {} # json_key -> new_sel_id

var img_file_cache: Dictionary = {} # path -> Image

func _initialize() -> void:
	run_build()
	quit()

func read_json(rel_path: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(ROOT + rel_path)
	if txt.is_empty():
		push_error("Missing JSON: " + rel_path)
		return {}
	var parsed = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}

func load_image_cached(rel_path: String) -> Image:
	if not img_file_cache.has(rel_path):
		var im := Image.load_from_file(ROOT + rel_path)
		if im == null:
			push_error("Failed to load image: " + rel_path)
			return null
		im.convert(Image.FORMAT_RGBA8)
		img_file_cache[rel_path] = im
	return img_file_cache[rel_path]

func clean_stray_alpha(im: Image) -> void:
	# Fast PackedByteArray pass: zero isolated low-alpha haze (< 20/255) not adjacent to alpha >= 64/255
	var w := im.get_width(); var h := im.get_height()
	var bytes: PackedByteArray = im.get_data()
	var out: PackedByteArray = bytes.duplicate()
	var changed := false
	for y in range(h):
		var row_off := y * w * 4
		for x in range(w):
			var idx := row_off + x * 4 + 3
			var a: int = bytes[idx]
			if a > 0 and a < 20:
				var near_solid := false
				var y0 := maxi(0, y - 1); var y1 := mini(h - 1, y + 1)
				var x0 := maxi(0, x - 1); var x1 := mini(w - 1, x + 1)
				for ny in range(y0, y1 + 1):
					var nrow := ny * w * 4
					for nx in range(x0, x1 + 1):
						if bytes[nrow + nx * 4 + 3] >= 64:
							near_solid = true
							break
					if near_solid: break
				if not near_solid:
					out[idx - 3] = 0; out[idx - 2] = 0; out[idx - 1] = 0; out[idx] = 0
					changed = true
	if changed:
		im.set_data(w, h, false, Image.FORMAT_RGBA8, out)

func register_existing_frame(old_id: int) -> int:
	var key := "old:" + str(old_id)
	if frame_cache.has(key):
		return int(frame_cache[key])
	var f: Dictionary = old_catalog.frames[old_id]
	var r: Array = f.region
	var src_atlas: Image = old_atlases[int(f.atlas)]
	var crop := src_atlas.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	var fw := int(f.width); var fh := int(f.height)
	var pivot := float(f.pivot); var floor_y := float(f.floor)
	# If the old frame came from an external source file we can reload at 1:1 native resolution!
	var reloaded := false
	if f.has("source") and f.source is Dictionary and f.source.has("file"):
		var sfile := str(f.source.file)
		if FileAccess.file_exists(ROOT + sfile):
			var src_im := load_image_cached(sfile)
			if src_im != null:
				var sx := int(f.source.get("x", 0)); var sy := int(f.source.get("y", 0))
				var sw := int(f.source.get("width", src_im.get_width())); var sh := int(f.source.get("height", src_im.get_height()))
				var cell := src_im.get_region(Rect2i(sx, sy, sw, sh))
				var res := extract_tight_frame(cell, float(f.source.get("anchorX", 0.5)), float(f.source.get("anchorY", 0.92)))
				crop = res.image
				fw = res.width; fh = res.height; pivot = res.pivot; floor_y = res.floor
				reloaded = true
	if not reloaded and (crop.get_width() != fw or crop.get_height() != fh):
		# Keep region == frame exact 1:1 (adjust metadata to match actual pixel dimensions so no distortion)
		var sx_f := float(crop.get_width()) / maxf(1.0, float(fw))
		var sy_f := float(crop.get_height()) / maxf(1.0, float(fh))
		pivot *= sx_f
		floor_y *= sy_f
		fw = crop.get_width()
		fh = crop.get_height()
	clean_stray_alpha(crop)
	var new_id := new_frames.size()
	var meta := {"width": fw, "height": fh, "pivot": pivot, "floor": floor_y}
	if f.has("source"): meta["source"] = f.source
	new_frames.append(meta)
	new_images.append(crop)
	frame_cache[key] = new_id
	return new_id

func extract_tight_frame(im: Image, anchor_x: float, anchor_y: float, max_dim: int = 512) -> Dictionary:
	var w := im.get_width(); var h := im.get_height()
	var bytes: PackedByteArray = im.get_data()
	var used: Rect2i = im.get_used_rect()
	var left := w; var right := 0; var top := h; var bottom := 0
	if used.size.x > 0 and used.size.y > 0:
		var uy0 := used.position.y; var uy1 := used.position.y + used.size.y
		var ux0 := used.position.x; var ux1 := used.position.x + used.size.x
		for y in range(uy0, uy1):
			var row_off := y * w * 4
			for x in range(ux0, ux1):
				if bytes[row_off + x * 4 + 3] >= 32:
					if x < left: left = x
					if x + 1 > right: right = x + 1
					if y < top: top = y
					if y + 1 > bottom: bottom = y + 1
	if bottom <= top:
		left = 0; top = 0; right = w; bottom = h
	var floor_abs := mini(bottom, roundi(anchor_y * h))
	if floor_abs >= bottom - 8:
		for y in range(bottom - 1, top - 1, -1):
			var row_off := y * w * 4
			var solid := 0
			for x in range(left, right):
				if bytes[row_off + x * 4 + 3] >= 158:
					solid += 1
			if solid >= 3:
				floor_abs = y + 1
				break
	var cw := right - left; var ch := bottom - top
	var crop := im.get_region(Rect2i(left, top, cw, ch))
	var piv := w * anchor_x - left
	var fl := float(floor_abs - top)
	if cw > max_dim or ch > max_dim:
		var factor := minf(float(max_dim) / float(cw), float(max_dim) / float(ch))
		var nw := maxi(1, roundi(cw * factor)); var nh := maxi(1, roundi(ch * factor))
		crop.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		piv *= float(nw) / float(cw)
		fl *= float(nh) / float(ch)
		cw = nw; ch = nh
	return {"image": crop, "width": cw, "height": ch, "pivot": piv, "floor": fl}

func register_file_frame(rel_path: String, anchor_x: float, anchor_y: float) -> int:
	var key := "file:" + rel_path
	if frame_cache.has(key):
		return int(frame_cache[key])
	var src := load_image_cached(rel_path)
	var res := extract_tight_frame(src, anchor_x, anchor_y, 512)
	var crop: Image = res.image
	clean_stray_alpha(crop)
	var new_id := new_frames.size()
	new_frames.append({
		"width": res.width, "height": res.height,
		"pivot": res.pivot, "floor": res.floor,
		"source": {"file": rel_path, "x": 0, "y": 0, "width": src.get_width(), "height": src.get_height(), "anchorX": anchor_x, "anchorY": anchor_y}
	})
	new_images.append(crop)
	frame_cache[key] = new_id
	return new_id

func load_def_frames(def_id: String) -> Dictionary:
	var def := read_json("prototypes/godot-shared/characters/definitions/animations/" + def_id + ".json")
	var pivot: Array = def.get("pivot", [0.5, 0.92])
	var ids: Array = []
	for entry in def.frames:
		var fp := str(entry) if entry is String else str(entry.file)
		var p: Array = entry.get("pivot", pivot) if entry is Dictionary else pivot
		ids.append(register_file_frame(fp, float(p[0]), float(p[1])))
	return {
		"ids": ids,
		"ref": float(def.referenceHeight),
		"paired": bool(def.get("production", {}).get("paired", false)),
		"def_path": "prototypes/godot-shared/characters/definitions/animations/" + def_id + ".json"
	}

func register_clip(frames: Array, ref_h: float, fps: float, looped: bool, mirror: bool = false, paired: bool = false, src_def: String = "") -> int:
	var clip := {
		"frames": frames,
		"referenceHeight": ref_h,
		"fps": fps,
		"loop": looped,
		"mirror": mirror,
		"paired": paired,
	}
	if not src_def.is_empty():
		clip["sourceDefinition"] = src_def
	var key := JSON.stringify(clip)
	if selection_cache.has(key):
		return int(selection_cache[key])
	var cid := new_selections.size()
	new_selections.append(clip)
	selection_cache[key] = cid
	return cid

func remap_old_clip(old_cid: int, override_ref_h: float = -1.0, override_mirror: int = -1, override_fps: float = -1.0) -> int:
	var oc: Dictionary = old_catalog.selections[old_cid]
	var mapped_frames: Array = []
	var old_scale_ratio := 1.0
	for fid in oc.frames:
		var of: Dictionary = old_catalog.frames[int(fid)]
		var nfid := register_existing_frame(int(fid))
		var nf: Dictionary = new_frames[nfid]
		if of.height > 0:
			old_scale_ratio = float(nf.height) / float(of.height)
		mapped_frames.append(nfid)
	var ref_h := override_ref_h if override_ref_h > 0.0 else float(oc.referenceHeight) * old_scale_ratio
	var mir := bool(oc.mirror) if override_mirror < 0 else (override_mirror == 1)
	var fps := float(oc.fps) if override_fps <= 0.0 else override_fps
	return register_clip(mapped_frames, ref_h, fps, bool(oc.loop), mir, bool(oc.paired), str(oc.get("sourceDefinition", "")))

func ch(cid: int, role: String, pose: float = -1.0) -> Dictionary:
	var d := {"clip": cid, "role": role}
	if pose >= 0.0:
		d["pose"] = pose
	return d

func seq_129(fn: Callable) -> Array:
	var arr: Array = []
	for i in range(129):
		arr.append(fn.call(float(i) / 128.0))
	return arr

func measure_support(im: Image, start_x: int, end_x: int, frame: Dictionary, limit_vertical := true) -> Array:
	var w := im.get_width(); var h := im.get_height()
	var y_found := -1
	for y in range(h - 1, -1, -1):
		var count := 0
		for x in range(start_x, end_x):
			if im.get_pixel(x, y).a >= 0.62:
				count += 1
		if count >= 2:
			y_found = y
			break
	if y_found < 0:
		# Fallback lower threshold
		for y in range(h - 1, -1, -1):
			for x in range(start_x, end_x):
				if im.get_pixel(x, y).a >= 0.25:
					y_found = y
					break
			if y_found >= 0: break
	if y_found < 0: y_found = h - 1
	var band := maxi(3, roundi(float(h) * 0.026))
	var min_x := end_x; var max_x := start_x
	for yy in range(maxi(0, y_found - band), y_found + 1):
		for x in range(start_x, end_x):
			if im.get_pixel(x, yy).a >= 0.62:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
	if max_x < min_x:
		min_x = start_x; max_x = end_x - 1
	var horiz := float(frame.width) / float(w)
	var vert := float(frame.height) / float(h)
	var cx := snappedf(((min_x + max_x + 1) * 0.5) * horiz - float(frame.pivot), 0.01)
	var height_from_pivot := (y_found + 1) * vert - float(frame.floor)
	var cy := snappedf(clampf(height_from_pivot, -5.0, 5.0) if limit_vertical else height_from_pivot, 0.01)
	var cw := snappedf(maxf(4.0, (max_x - min_x + 1) * horiz), 0.01)
	return [cx, cy, cw]

func insight_stance_ids(actors: Dictionary, selections: Array) -> Array:
	var ids := {}
	for actor: Dictionary in actors.values():
		for phase in actor.scenes.insight.values():
			var choices: Array = phase if phase is Array else [phase]
			for choice: Dictionary in choices:
				if not str(choice.role).begins_with("idle_"):
					continue
				for id in selections[int(choice.clip)].frames:
					ids[int(id)] = true
	var sorted := ids.keys()
	sorted.sort()
	return sorted

func measure_insight_stance(im: Image, frame: Dictionary) -> Dictionary:
	var w := im.get_width()
	return {
		"region": [int(frame.atlas), int(frame.region[0]), int(frame.region[1]), int(frame.region[2]), int(frame.region[3])],
		"points": [
			measure_support(im, 0, roundi(w * 0.48), frame, false),
			measure_support(im, roundi(w * 0.52), w, frame, false),
		]
	}

func run_build() -> void:
	old_catalog = read_json("prototypes/godot-pecio/loading/catalog.json")
	for i in range(int(old_catalog.atlasCount)):
		var im := Image.load_from_file(ROOT + "prototypes/godot-pecio/loading/art/atlas-%d.webp" % i)
		im.convert(Image.FORMAT_RGBA8)
		old_atlases.append(im)
	print("Loaded baseline catalog: ", old_catalog.frames.size(), " frames across ", old_atlases.size(), " atlases.")

	# 1. Load validated high-res canonical animations for Mike, Mía, Trinity
	var mike_idle := load_def_frames("sw-mike-idle8")
	var mike_talk := load_def_frames("sw-mike-loading-talk-v6")
	var mike_door := load_def_frames("sw-mike-open-door-e")
	var mike_chest := load_def_frames("sw-mike-open-chest-e")
	var mike_med := load_def_frames("sw-mike-loading-medicine-v6")
	var mike_pick := load_def_frames("sw-mike-loading-pickpocket-v6")
	var mike_hand := load_def_frames("sw-mike-loading-handshake-v6")
	var mike_dec := load_def_frames("sw-mike-loading-deception-v6")
	var mike_perf := load_def_frames("sw-mike-loading-performance-v6")
	var mike_scroll := load_def_frames("sw-mike-loading-scroll-v6")
	var mike_swalk := load_def_frames("sw-mike-loading-scroll-walk-v6")
	var mike_rel := load_def_frames("sw-mike-loading-religion-v6")
	var mike_nat := load_def_frames("sw-mike-loading-nature-v6")

	var mia_idle := load_def_frames("sw-mia-idle8")
	var mia_door := load_def_frames("sw-mia-open-door-e")
	var mia_chest := load_def_frames("sw-mia-open-chest-e")
	var mia_med := load_def_frames("sw-mia-loading-medicine-v6")
	var mia_pick := load_def_frames("sw-mia-loading-pickpocket-v6")
	var mia_hand := load_def_frames("sw-mia-loading-handshake-v6")
	var mia_dec := load_def_frames("sw-mia-loading-deception-v6")
	var mia_perf := load_def_frames("sw-mia-loading-performance-v6")
	var mia_scroll := load_def_frames("sw-mia-loading-scroll-v6")
	var mia_swalk := load_def_frames("sw-mia-loading-scroll-walk-v6")

	var maria_idle := load_def_frames("sw-maria-idle8")
	var maria_door := load_def_frames("sw-maria-open-door-e")
	var maria_chest := load_def_frames("sw-maria-open-chest-e")
	var maria_hand := load_def_frames("sw-maria-loading-handshake-v6")
	var maria_scroll := load_def_frames("sw-maria-loading-scroll-v6")

	# Helper to build single-frame clip from loaded def
	var def_part := func(d: Dictionary, idxs: Array, fps: float, looped: bool, ref_override: float = -1.0, mir: bool = false) -> int:
		var fs: Array = []
		for ix in idxs: fs.append(d.ids[ix])
		return register_clip(fs, ref_override if ref_override > 0.0 else d.ref, fps, looped, mir, d.paired, d.def_path)

	# 2. Rebuild actors cleanly
	var new_actors: Dictionary = {}
	for hero in ["mike", "mia", "maria"]:
		var old_a: Dictionary = old_catalog.actors[hero]
		var label := "Mía" if hero == "mia" else str(old_a.label)
		var new_scenes: Dictionary = {}
		# Remap every scene first from baseline (preserving working legacy locomotion/acrobatics/athletics/stealth/nature/religion)
		for sc in old_catalog.scenes:
			var sid := str(sc.id)
			var osc: Dictionary = old_a.scenes[sid]
			var nsc := {}
			for k in ["ambient", "prepare", "settledSuccess", "settledFailure"]:
				var oc: Dictionary = osc[k]
				nsc[k] = ch(remap_old_clip(int(oc.clip)), str(oc.role), float(oc.get("pose", -1.0)))
			for k in ["success", "failure"]:
				var arr: Array = []
				for oc in osc[k]:
					arr.append(ch(remap_old_clip(int(oc.clip)), str(oc.role), float(oc.get("pose", -1.0))))
				nsc[k] = arr
			new_scenes[sid] = nsc

		# Common canonical clips per hero
		var h_idle: Dictionary = mike_idle if hero == "mike" else (mia_idle if hero == "mia" else maria_idle)
		var h_door: Dictionary = mike_door if hero == "mike" else (mia_door if hero == "mia" else maria_door)
		var h_chest: Dictionary = mike_chest if hero == "mike" else (mia_chest if hero == "mia" else maria_chest)
		var h_hand: Dictionary = mike_hand if hero == "mike" else (mia_hand if hero == "mia" else maria_hand)

		# Reference heights for open-door / open-chest match true standing height of those frames
		var door_ref := 379.0 if hero == "mike" else (353.0 if hero == "mia" else 396.0)
		var chest_ref := 402.0 if hero == "mike" else (396.0 if hero == "mia" else 396.0)
		var idle_ref := 400.0 if hero == "mike" else (399.0 if hero == "mia" else 404.0)

		var c_idle: int = def_part.call(h_idle, [0,1,2,3,4,5,6,7], 2.5, true, idle_ref, false)
		var c_idle_away: int = def_part.call(h_idle, [0,1,2,3,4,5,6,7], 2.5, true, idle_ref, true)
		var c_reach_anim: int = def_part.call(h_door, [0,1,2,3,4,5], 6.0, false, door_ref, false)
		var c_reach_hold: int = def_part.call(h_door, [3,4,5,4], 3.2, true, door_ref, false)
		var c_point_hold: int = def_part.call(h_door, [4,5], 2.6, true, door_ref, false)
		var c_chest_work: int = def_part.call(h_chest, [0,1,2,3,4,5,6,7], 6.0, false, chest_ref, false)
		var c_chest_kneel: int = def_part.call(h_chest, [3,4], 2.4, true, chest_ref, false)

		# --- ARCANA: crisp outstretched hand casting/identifying (no purple book!) ---
		new_scenes["arcana"]["ambient"] = ch(c_idle, "idle_inspect")
		new_scenes["arcana"]["prepare"] = ch(c_idle, "idle_listen")
		new_scenes["arcana"]["success"] = seq_129(func(p):
			if p < 0.35: return ch(c_reach_anim, "point", p / 0.35)
			return ch(c_point_hold, "point")
		)
		new_scenes["arcana"]["settledSuccess"] = ch(c_idle, "idle_breath")
		if hero == "mike":
			var c_talk: int = def_part.call(mike_talk, [0,1,2,3,4,5,6,7], 4.0, true, 400.0, false)
			new_scenes["arcana"]["failure"] = seq_129(func(p): return ch(c_talk if p > 0.35 else c_idle, "idle_inspect"))
		else:
			new_scenes["arcana"]["failure"] = seq_129(func(p): return ch(c_idle, "idle_inspect"))
		new_scenes["arcana"]["settledFailure"] = ch(c_idle, "idle_breath")

		# --- PERCEPTION: Mike mirror=true in failure + crisp pointing in success ---
		new_scenes["perception"]["ambient"] = ch(c_idle, "idle_listen")
		new_scenes["perception"]["prepare"] = ch(c_idle, "idle_listen")
		new_scenes["perception"]["success"] = seq_129(func(p):
			if p < 0.28: return ch(c_idle, "idle_listen")
			if p < 0.55: return ch(c_reach_anim, "point", (p - 0.28) / 0.27)
			return ch(c_point_hold, "point")
		)
		new_scenes["perception"]["failure"] = seq_129(func(p):
			return ch(c_idle_away if p >= 0.12 else c_idle, "idle_listen_away")
		)
		new_scenes["perception"]["settledSuccess"] = ch(c_point_hold, "point")
		new_scenes["perception"]["settledFailure"] = ch(c_idle_away, "idle_listen_away")

		# --- INTIMIDATION: active commanding gesture for all 3 heroes ---
		new_scenes["intimidation"]["ambient"] = ch(c_idle, "idle_brace")
		new_scenes["intimidation"]["prepare"] = ch(c_idle, "idle_prepare")
		new_scenes["intimidation"]["success"] = seq_129(func(p):
			if p < 0.25: return ch(c_reach_anim, "idle_brace", p / 0.25)
			return ch(c_point_hold, "idle_brace")
		)
		new_scenes["intimidation"]["failure"] = seq_129(func(p):
			if p < 0.38: return ch(c_reach_anim, "idle_brace", p / 0.38)
			return ch(c_idle, "idle_brace")
		)
		new_scenes["intimidation"]["settledSuccess"] = ch(c_idle, "idle_breath")
		new_scenes["intimidation"]["settledFailure"] = ch(c_idle, "idle_breath")

		# --- INSIGHT: Mike uses talk-v6 (gesturing/listening), Mía/Trinity use high-res idle8 ---
		var walk_clip: int = int(new_scenes["insight"]["success"][0].clip)
		if hero == "mike":
			var c_talk: int = def_part.call(mike_talk, [0,1,2,3,4,5,6,7], 4.0, true, 400.0, false)
			new_scenes["insight"]["ambient"] = ch(c_idle, "idle_listen")
			new_scenes["insight"]["prepare"] = ch(c_talk, "idle_listen")
			new_scenes["insight"]["success"] = seq_129(func(p): return ch(walk_clip, "walk_loop") if p < 0.23 else ch(c_talk, "idle_listen"))
			new_scenes["insight"]["failure"] = seq_129(func(p): return ch(c_talk if p < 0.55 else c_idle, "idle_talk"))
			new_scenes["insight"]["settledSuccess"] = ch(c_talk, "idle_listen")
			new_scenes["insight"]["settledFailure"] = ch(c_idle, "idle_talk")
		else:
			new_scenes["insight"]["ambient"] = ch(c_idle, "idle_listen")
			new_scenes["insight"]["prepare"] = ch(c_idle, "idle_listen")
			new_scenes["insight"]["success"] = seq_129(func(p): return ch(walk_clip, "walk_loop") if p < 0.23 else ch(c_idle, "idle_listen"))
			new_scenes["insight"]["failure"] = seq_129(func(_p): return ch(c_idle, "idle_talk"))
			new_scenes["insight"]["settledSuccess"] = ch(c_idle, "idle_listen")
			new_scenes["insight"]["settledFailure"] = ch(c_idle, "idle_talk")

		# --- INVESTIGATION: kneel & pull lever with both hands (open-chest-e) ---
		var inv_walk: int = int(new_scenes["investigation"]["success"][0].clip)
		new_scenes["investigation"]["ambient"] = ch(c_idle, "idle_inspect")
		new_scenes["investigation"]["prepare"] = ch(c_idle, "idle_listen")
		new_scenes["investigation"]["success"] = seq_129(func(p):
			if p < 0.24: return ch(inv_walk, "walk_loop")
			if p < 0.85: return ch(c_chest_work, "hand_interact", (p - 0.24) / 0.61)
			return ch(c_idle, "idle_inspect")
		)
		new_scenes["investigation"]["failure"] = seq_129(func(p):
			if p < 0.24: return ch(inv_walk, "walk_loop")
			if p < 0.58: return ch(c_chest_work, "hand_interact", (p - 0.24) / 0.34 * 0.65)
			return ch(c_idle, "idle_breath")
		)
		new_scenes["investigation"]["settledSuccess"] = ch(c_idle, "idle_inspect")
		new_scenes["investigation"]["settledFailure"] = ch(c_idle, "idle_inspect")

		# --- ANIMAL HANDLING: reach gloved hand cleanly to horse muzzle (open-door-e) ---
		var ah_walk: int = int(new_scenes["animal-handling"]["success"][0].clip)
		new_scenes["animal-handling"]["ambient"] = ch(c_idle, "idle_reach")
		new_scenes["animal-handling"]["prepare"] = ch(c_idle, "idle_listen")
		new_scenes["animal-handling"]["success"] = seq_129(func(p):
			if p < 0.24: return ch(ah_walk, "walk_loop")
			if p < 0.52: return ch(c_reach_anim, "reach", (p - 0.24) / 0.28)
			return ch(c_reach_hold, "reach")
		)
		new_scenes["animal-handling"]["settledSuccess"] = ch(c_reach_hold, "reach")
		if hero == "mike":
			var c_talk: int = def_part.call(mike_talk, [0,1,2,3,4,5,6,7], 4.5, true, 400.0, false)
			new_scenes["animal-handling"]["failure"] = seq_129(func(p):
				if p < 0.25: return ch(ah_walk, "walk_loop")
				if p < 0.56: return ch(c_reach_anim, "reach", (p - 0.25) / 0.31)
				return ch(c_talk, "idle_breath")
			)
			new_scenes["animal-handling"]["settledFailure"] = ch(c_idle, "idle_breath")

		# --- SURVIVAL: kneel low examining tracks with open-chest-e ---
		var surv_walk: int = int(new_scenes["survival"]["success"][40].clip)
		new_scenes["survival"]["ambient"] = ch(c_chest_kneel, "idle_crouch")
		new_scenes["survival"]["prepare"] = ch(c_idle, "idle_listen")
		new_scenes["survival"]["success"] = seq_129(func(p): return ch(c_chest_kneel, "idle_crouch") if p < 0.20 else ch(surv_walk, "walk_loop"))
		new_scenes["survival"]["failure"] = seq_129(func(p):
			if p < 0.16: return ch(c_chest_kneel, "idle_crouch")
			if p < 0.94: return ch(surv_walk, "walk_loop")
			return ch(c_chest_kneel, "idle_crouch")
		)
		new_scenes["survival"]["settledSuccess"] = ch(c_idle, "idle_listen")
		new_scenes["survival"]["settledFailure"] = ch(c_chest_kneel, "idle_crouch")

		# --- STEALTH failure: step back upright with hands visible instead of frozen crouched p=0 ---
		var st_sneak: int = int(new_scenes["stealth"]["ambient"].clip)
		var st_hands: int = int(def_part.call(mike_talk, [3,4,5], 3.0, true, 400.0, false)) if hero == "mike" else c_idle
		new_scenes["stealth"]["failure"] = seq_129(func(p):
			if p < 0.45: return ch(st_sneak, "sneak_loop")
			return ch(st_hands, "idle_breath")
		)
		new_scenes["stealth"]["settledFailure"] = ch(st_hands, "idle_breath")

		# --- PERSUASION: balanced adult merchant scale + FIXED failure order (settles on CROSSED ARMS col 2!) ---
		var p_ref := 420.0 if hero == "mike" else (252.0 if hero == "mia" else 218.0)
		var p0: int = def_part.call(h_hand, [0], 4.0, false, p_ref)
		var p1: int = def_part.call(h_hand, [1], 4.0, false, p_ref)
		var p2_cross: int = def_part.call(h_hand, [2], 4.0, false, p_ref) # Merchant CROSSED ARMS!
		var p3_shake: int = def_part.call(h_hand, [3], 4.0, false, p_ref) # Merchant shaking head / gesture
		var p4: int = def_part.call(h_hand, [4], 4.0, false, p_ref)
		var p5: int = def_part.call(h_hand, [5], 4.0, false, p_ref)
		var p6: int = def_part.call(h_hand, [6], 4.0, false, p_ref)
		var p7: int = def_part.call(h_hand, [7], 4.0, false, p_ref)
		new_scenes["persuasion"]["ambient"] = ch(p0, "idle_talk")
		new_scenes["persuasion"]["prepare"] = ch(p1, "idle_listen")
		new_scenes["persuasion"]["success"] = seq_129(func(p):
			if p < 0.22: return ch(p1, "walk_loop")
			if p < 0.45: return ch(p4, "reach")
			if p < 0.70: return ch(p5, "reach")
			if p < 0.90: return ch(p6, "reach")
			return ch(p7, "reach")
		)
		new_scenes["persuasion"]["failure"] = seq_129(func(p):
			if p < 0.35: return ch(p3_shake, "idle_talk")
			return ch(p2_cross, "idle_talk") # Crosses arms and rejects!
		)
		new_scenes["persuasion"]["settledSuccess"] = ch(p7, "reach")
		new_scenes["persuasion"]["settledFailure"] = ch(p2_cross, "idle_breath")

		# --- MEDICINE: retouched Mike + high-res v6 Mía + balanced Trinity patient scale ---
		if hero == "mike" or hero == "mia":
			var h_med: Dictionary = mike_med if hero == "mike" else mia_med
			var m_ref := 285.0 if hero == "mike" else 338.0
			var m0: int = def_part.call(h_med, [0], 4.0, false, m_ref)
			var m1: int = def_part.call(h_med, [1], 4.0, false, m_ref)
			var m2: int = def_part.call(h_med, [2], 4.0, false, m_ref)
			var m3: int = def_part.call(h_med, [3], 4.0, false, m_ref)
			var m4: int = def_part.call(h_med, [4], 4.0, false, m_ref)
			var m5: int = def_part.call(h_med, [5], 4.0, false, m_ref)
			var m6: int = def_part.call(h_med, [6], 4.0, false, m_ref)
			var m7: int = def_part.call(h_med, [7], 4.0, false, m_ref)
			new_scenes["medicine"]["ambient"] = ch(m0, "idle_inspect")
			new_scenes["medicine"]["prepare"] = ch(m1, "idle_prepare")
			new_scenes["medicine"]["success"] = seq_129(func(p):
				if p < 0.25: return ch(m1, "hand_interact")
				if p < 0.55: return ch(m2, "hand_interact")
				if p < 0.80: return ch(m3, "hand_interact")
				return ch(m4, "hand_interact")
			)
			new_scenes["medicine"]["failure"] = seq_129(func(p):
				if p < 0.30: return ch(m1, "hand_interact")
				if p < 0.60: return ch(m5, "hand_interact")
				if p < 0.85: return ch(m6, "hand_interact")
				return ch(m7, "hand_interact")
			)
			new_scenes["medicine"]["settledSuccess"] = ch(m4, "hand_interact")
			new_scenes["medicine"]["settledFailure"] = ch(m7, "hand_interact")
		else:
			# Trinity Medicine: rebalance referenceHeight 154 -> 122 so adult seated patient isn't miniature
			var osc: Dictionary = old_a.scenes["medicine"]
			for k in ["ambient", "prepare", "settledSuccess", "settledFailure"]:
				var oc: Dictionary = osc[k]
				new_scenes["medicine"][k] = ch(remap_old_clip(int(oc.clip), 122.0), str(oc.role), float(oc.get("pose", -1.0)))
			for k in ["success", "failure"]:
				var arr: Array = []
				for oc in osc[k]:
					arr.append(ch(remap_old_clip(int(oc.clip), 122.0), str(oc.role), float(oc.get("pose", -1.0))))
				new_scenes["medicine"][k] = arr

		# --- SLEIGHT OF HAND: balanced Mike + high-res v6 Mía + balanced Trinity traveler scale ---
		if hero == "mike" or hero == "mia":
			var h_pick: Dictionary = mike_pick if hero == "mike" else mia_pick
			var pk_ref := 430.0 if hero == "mike" else 246.0
			var k0: int = def_part.call(h_pick, [0], 4.0, false, pk_ref)
			var k1: int = def_part.call(h_pick, [1], 4.0, false, pk_ref)
			var k2: int = def_part.call(h_pick, [2], 4.0, false, pk_ref)
			var k3: int = def_part.call(h_pick, [3], 4.0, false, pk_ref)
			var k4: int = def_part.call(h_pick, [4], 4.0, false, pk_ref)
			var k5: int = def_part.call(h_pick, [5], 4.0, false, pk_ref)
			var k6: int = def_part.call(h_pick, [6], 4.0, false, pk_ref)
			var k7: int = def_part.call(h_pick, [7], 4.0, false, pk_ref)
			new_scenes["sleight-of-hand"]["ambient"] = ch(k0, "hand_interact")
			new_scenes["sleight-of-hand"]["prepare"] = ch(k0, "idle_prepare")
			new_scenes["sleight-of-hand"]["success"] = seq_129(func(p):
				if p < 0.25: return ch(k0, "hand_interact")
				if p < 0.50: return ch(k1, "hand_interact")
				if p < 0.75: return ch(k2, "hand_interact")
				return ch(k3, "hand_interact")
			)
			new_scenes["sleight-of-hand"]["failure"] = seq_129(func(p):
				if p < 0.25: return ch(k1, "reach")
				if p < 0.50: return ch(k4, "reach")
				if p < 0.70: return ch(k5, "reach")
				if p < 0.90: return ch(k6, "reach")
				return ch(k7, "reach")
			)
			new_scenes["sleight-of-hand"]["settledSuccess"] = ch(k3, "idle_breath")
			new_scenes["sleight-of-hand"]["settledFailure"] = ch(k7, "idle_breath")
		else:
			# Trinity Sleight of Hand: rebalance referenceHeight 163 -> 150 so traveler renders at canonical 109.5 px
			var osc: Dictionary = old_a.scenes["sleight-of-hand"]
			for k in ["ambient", "prepare", "settledSuccess", "settledFailure"]:
				var oc: Dictionary = osc[k]
				new_scenes["sleight-of-hand"][k] = ch(remap_old_clip(int(oc.clip), 150.0), str(oc.role), float(oc.get("pose", -1.0)))
			for k in ["success", "failure"]:
				var arr: Array = []
				for oc in osc[k]:
					arr.append(ch(remap_old_clip(int(oc.clip), 150.0), str(oc.role), float(oc.get("pose", -1.0))))
				new_scenes["sleight-of-hand"][k] = arr

		# --- DECEPTION: Mike calm walk vs urgent sprint; Mía upgraded to high-res v6 ---
		if hero == "mike" or hero == "mia":
			var h_dec: Dictionary = mike_dec if hero == "mike" else mia_dec
			var d_ref := 401.0 if hero == "mike" else 406.0
			var d_talk: int = def_part.call(h_dec, [0,1], 2.5, true, d_ref)
			var d_walk: int = def_part.call(h_dec, [2,3,4,5,6,7], 4.2, true, d_ref)
			var d_run: int = def_part.call(h_dec, [2,3,4,5,6,7], 8.5, true, d_ref)
			new_scenes["deception"]["ambient"] = ch(d_talk, "idle_talk")
			new_scenes["deception"]["prepare"] = ch(d_talk, "idle_listen")
			new_scenes["deception"]["success"] = seq_129(func(p): return ch(d_talk, "idle_talk") if p < 0.35 else ch(d_walk, "walk_loop"))
			new_scenes["deception"]["failure"] = seq_129(func(p): return ch(d_talk, "idle_talk") if p < 0.14 else ch(d_run, "run_loop"))
			new_scenes["deception"]["settledSuccess"] = ch(d_walk, "walk_loop")
			new_scenes["deception"]["settledFailure"] = ch(d_run, "run_loop")

		# --- PERFORMANCE: Mía upgraded to high-res v6 (6 lute loop + 2 fail poses) ---
		if hero == "mia":
			var pf_play: int = def_part.call(mia_perf, [0,1,2,3,4,5], 4.8, true, 408.0)
			var pf_f0: int = def_part.call(mia_perf, [6], 4.8, false, 408.0)
			var pf_f1: int = def_part.call(mia_perf, [7], 4.8, false, 408.0)
			new_scenes["performance"]["ambient"] = ch(pf_play, "idle_play")
			new_scenes["performance"]["prepare"] = ch(pf_play, "idle_prepare")
			new_scenes["performance"]["success"] = seq_129(func(_p): return ch(pf_play, "idle_play"))
			new_scenes["performance"]["failure"] = seq_129(func(p): return ch(pf_f0 if p < 0.60 else pf_f1, "idle_play"))
			new_scenes["performance"]["settledSuccess"] = ch(pf_play, "idle_play")
			new_scenes["performance"]["settledFailure"] = ch(pf_f1, "idle_play")

		# --- HISTORY: Mía & Trinity upgraded to high-res v6 scroll (+ Mía scroll-walk) ---
		if hero == "mia" or hero == "maria":
			var h_sc: Dictionary = mia_scroll if hero == "mia" else maria_scroll
			var s_ref := 372.0 if hero == "mia" else 414.0
			var sc0: int = def_part.call(h_sc, [0], 4.0, false, s_ref)
			var sc1: int = def_part.call(h_sc, [1], 4.0, false, s_ref)
			var sc3: int = def_part.call(h_sc, [3], 4.0, false, s_ref)
			var sc4: int = def_part.call(h_sc, [4], 4.0, false, s_ref)
			var sc5: int = def_part.call(h_sc, [5], 4.0, false, s_ref)
			var sc6: int = def_part.call(h_sc, [6], 4.0, false, s_ref)
			var sc7: int = def_part.call(h_sc, [7], 4.0, false, s_ref)
			var sc_walk: int = def_part.call(mia_swalk, [0,1,2,3,4,5,6,7], 5.0, true, 377.0) if hero == "mia" else int(new_scenes["history"]["success"][0].clip)
			new_scenes["history"]["ambient"] = ch(sc0, "idle_read")
			new_scenes["history"]["prepare"] = ch(sc1, "idle_inspect")
			new_scenes["history"]["success"] = seq_129(func(p):
				if p < 0.30: return ch(sc_walk, "walk_loop")
				if p < 0.65: return ch(sc3, "point")
				return ch(sc4, "point")
			)
			new_scenes["history"]["failure"] = seq_129(func(p):
				if p < 0.45: return ch(sc5, "idle_read")
				if p < 0.80: return ch(sc6, "idle_read")
				return ch(sc7, "idle_read")
			)
			new_scenes["history"]["settledSuccess"] = ch(sc4, "point")
			new_scenes["history"]["settledFailure"] = ch(sc7, "idle_read")

		# Guest (Perception visitor) clips
		var old_g: Dictionary = old_a.guest
		var new_guest := {
			"idle": ch(c_idle, "idle_breath"),
			"walk": ch(remap_old_clip(int(old_g.walk.clip)), "walk_loop"),
			"run": ch(remap_old_clip(int(old_g.run.clip)), "run_loop"),
		}
		new_actors[hero] = {
			"label": label,
			"height": float(old_a.height),
			"scenes": new_scenes,
			"guest": new_guest,
			"identityVersion": 7,
			"identityScope": "all"
		}

	# 3. Remap ALL groups cleanly (preserving exact indices used by loading_stage.gd, INCLUDING objects[7] painted spring!)
	var new_groups: Dictionary = {}
	for gk in old_catalog.groups.keys():
		var og: Dictionary = old_catalog.groups[gk]
		var ng := {}
		var mapped: Array = []
		var scale_ratio := 1.0
		for fid in og.frames:
			var of: Dictionary = old_catalog.frames[int(fid)]
			var nfid := register_existing_frame(int(fid))
			var nf: Dictionary = new_frames[nfid]
			if of.height > 0:
				scale_ratio = float(nf.height) / float(of.height)
			mapped.append(nfid)
		ng["frames"] = mapped
		if og.has("referenceHeight"):
			# Compute accurate scaled referenceHeight matching 1:1 crop heights
			var avg_ratio := 0.0
			for i in range(og.frames.size()):
				avg_ratio += float(new_frames[mapped[i]].height) / maxf(1.0, float(old_catalog.frames[int(og.frames[i])].height))
			avg_ratio /= maxf(1.0, float(og.frames.size()))
			ng["referenceHeight"] = snappedf(float(og.referenceHeight) * avg_ratio, 0.01)
		if og.has("rowHeights"):
			var rhs: Array = []
			var rh_count: int = (og.rowHeights as Array).size()
			var per_row: int = int((og.frames as Array).size()) / maxi(1, rh_count)
			for r in range(rh_count):
				var r_ratio := 0.0
				for c in range(per_row):
					var idx: int = r * per_row + c
					r_ratio += float(new_frames[mapped[idx]].height) / maxf(1.0, float(old_catalog.frames[int(og.frames[idx])].height))
				r_ratio /= maxf(1.0, float(per_row))
				rhs.append(snappedf(float(og.rowHeights[r]) * r_ratio, 0.01))
			ng["rowHeights"] = rhs
		new_groups[gk] = ng

	# 4. Update scene motion tracks cleanly (Nature boot clearance, Deception chase-dust, Stealth guard turn & hero step-back, Investigation opening)
	var new_scenes_list: Array = old_catalog.scenes.duplicate(true)
	for sc in new_scenes_list:
		if sc.id == "nature":
			sc.failureAnimation.actor = [[0.0, {}], [0.22, {"x": 24}], [0.56, {"x": 24}], [0.8, {"x": -4}], [1.0, {"x": -30}]]
		elif sc.id == "deception":
			for p in sc.props:
				if p.id == "chase-dust":
					p.x = 340
					p.y = 200
					p.failure = [[0.0, {"opacity": 0}], [0.32, {"opacity": 0, "x": 0}], [0.52, {"opacity": 0.9, "x": 75}], [0.85, {"opacity": 0.75, "x": 220}], [1.0, {"opacity": 0.0, "x": 290}]]
		elif sc.id == "stealth":
			sc.failureAnimation.actor = [[0.0, {}], [0.42, {"x": 117}], [0.52, {"x": 112}], [0.78, {"x": 78}], [1.0, {"x": 74}]]
			for p in sc.props:
				if p.id == "sleepy-guard":
					p.failure = [[0.0, {"cue": -1, "facing": -1}], [0.40, {"cue": -1, "facing": -1}], [0.43, {"cue": 0.45, "facing": 1}], [0.65, {"cue": 0.70, "facing": 1}], [1.0, {"cue": 0.78, "facing": 1}]]
		elif sc.id == "investigation":
			for p in sc.props:
				if p.id == "lever-box":
					p.success = [[0.0, {}], [0.34, {}], [0.64, {"cue": 1}], [1.0, {"cue": 1}]]

	# 4b. Prune & compact unreferenced clips and frames so ZERO dead frames enter any atlas!
	var used_clip_ids: Dictionary = {}
	for hero_k in new_actors.keys():
		var act: Dictionary = new_actors[hero_k]
		for sc_k in act.scenes.keys():
			var sc_d: Dictionary = act.scenes[sc_k]
			for ph in ["ambient", "prepare", "settledSuccess", "settledFailure"]:
				used_clip_ids[int(sc_d[ph].clip)] = true
			for ph in ["success", "failure"]:
				for entry in sc_d[ph]:
					used_clip_ids[int(entry.clip)] = true
		for gk in act.guest.keys():
			used_clip_ids[int(act.guest[gk].clip)] = true

	var clip_remap: Dictionary = {}
	var compact_selections: Array = []
	var sorted_clip_keys: Array = used_clip_ids.keys()
	sorted_clip_keys.sort()
	for old_cid in sorted_clip_keys:
		clip_remap[int(old_cid)] = compact_selections.size()
		compact_selections.append(new_selections[int(old_cid)])

	var used_frame_ids: Dictionary = {}
	for sel in compact_selections:
		for fid in sel.frames:
			used_frame_ids[int(fid)] = true
	for gk in new_groups.keys():
		for fid in new_groups[gk].frames:
			used_frame_ids[int(fid)] = true

	var frame_remap: Dictionary = {}
	var compact_frames: Array = []
	var compact_images: Array[Image] = []
	var sorted_frame_keys: Array = used_frame_ids.keys()
	sorted_frame_keys.sort()
	for old_fid in sorted_frame_keys:
		frame_remap[int(old_fid)] = compact_frames.size()
		compact_frames.append(new_frames[int(old_fid)])
		compact_images.append(new_images[int(old_fid)])

	# Apply remapped indices
	for sel in compact_selections:
		var rf: Array = []
		for fid in sel.frames: rf.append(int(frame_remap[int(fid)]))
		sel.frames = rf
	for gk in new_groups.keys():
		var rg: Array = []
		for fid in new_groups[gk].frames: rg.append(int(frame_remap[int(fid)]))
		new_groups[gk].frames = rg
	for hero_k in new_actors.keys():
		var act: Dictionary = new_actors[hero_k]
		for sc_k in act.scenes.keys():
			var sc_d: Dictionary = act.scenes[sc_k]
			for ph in ["ambient", "prepare", "settledSuccess", "settledFailure"]:
				sc_d[ph].clip = int(clip_remap[int(sc_d[ph].clip)])
			for ph in ["success", "failure"]:
				for entry in sc_d[ph]:
					entry.clip = int(clip_remap[int(entry.clip)])
		for gk in act.guest.keys():
			act.guest[gk].clip = int(clip_remap[int(act.guest[gk].clip)])

	print("Pruned frames: ", new_frames.size(), " -> ", compact_frames.size(), " live frames; clips: ", new_selections.size(), " -> ", compact_selections.size(), " live clips.")
	new_frames = compact_frames
	new_images = compact_images
	new_selections = compact_selections

	# 5. Shelf-pack all live new_images into 2048x2048 lossless WebP pages (NO closure capture!)
	var order: Array = []
	for i in range(new_images.size()): order.append(i)
	order.sort_custom(func(a, b): return new_images[a].get_height() > new_images[b].get_height())

	var pages: Array[Image] = []
	var first_pg := Image.create(2048, 2048, false, Image.FORMAT_RGBA8)
	first_pg.fill(Color(0, 0, 0, 0))
	pages.append(first_pg)
	var page_idx := 0
	var px := 2; var py := 2; var row_h := 0

	for fid in order:
		var im: Image = new_images[fid]
		var w := im.get_width(); var h := im.get_height()
		if px + w + 2 > 2048:
			px = 2
			py += row_h + 3
			row_h = 0
		if py + h + 2 > 2048:
			var pg := Image.create(2048, 2048, false, Image.FORMAT_RGBA8)
			pg.fill(Color(0, 0, 0, 0))
			pages.append(pg)
			page_idx = pages.size() - 1
			px = 2
			py = 2
			row_h = 0
		pages[page_idx].blit_rect(im, Rect2i(0, 0, w, h), Vector2i(px, py))
		new_frames[fid]["atlas"] = page_idx
		new_frames[fid]["region"] = [px, py, w, h]
		px += w + 3
		row_h = maxi(row_h, h)

	print("Packed ", new_frames.size(), " active frames (0 unused!) into ", pages.size(), " atlases (was 712 frames / 9 atlases).")

	# 6. Measure ground_contacts.json for ALL paired clips + horse + audience frames
	var contact_ids := {}
	for s in new_selections:
		if bool(s.paired):
			for fid in s.frames: contact_ids[int(fid)] = true
	for fid in new_groups["horse"].frames:
		contact_ids[int(fid)] = true
	for idx in range(30, 36):
		contact_ids[int(new_groups["people"].frames[idx])] = true
	for idx in range(16, 24):
		contact_ids[int(new_groups["npcs"].frames[idx])] = true
	for idx in range(40, 48):
		contact_ids[int(new_groups["npcs"].frames[idx])] = true
	var anchors: Dictionary = {}
	var sorted_cids := contact_ids.keys()
	sorted_cids.sort()
	for fid in sorted_cids:
		var f: Dictionary = new_frames[int(fid)]
		var im: Image = new_images[int(fid)]
		var w := im.get_width()
		anchors[str(fid)] = {
			"region": [int(f.atlas), int(f.region[0]), int(f.region[1]), int(f.region[2]), int(f.region[3])],
			"points": [
				measure_support(im, 0, roundi(w * 0.48), f),
				measure_support(im, roundi(w * 0.52), w, f),
			]
		}
	var insight_stances := {}
	for fid: int in insight_stance_ids(new_actors, new_selections):
		insight_stances[str(fid)] = measure_insight_stance(new_images[fid], new_frames[fid])
	var contacts_doc := {
		"version": 1,
		"units": "native offset from sprite pivot and floor",
		"frames": anchors,
		"insightStances": insight_stances,
	}

	# 7. Assemble final catalog.json
	var final_catalog := {
		"version": 1,
		"scenes": new_scenes_list,
		"actors": new_actors,
		"selections": new_selections,
		"frames": new_frames,
		"groups": new_groups,
		"atlasCount": pages.size(),
		"identityVersion": 7,
		"identityCoverage": ["mike", "mia", "maria"],
		"anatomyRegistry": {
			"scope": "loading-v7-20261128",
			"notes": "Retouched Mike Medicine bandages (05,06,08), integrated canonical v6 Mia/Trinity/Mike animations, balanced paired NPC scales, purged dead frames."
		}
	}

	var catalog_text := JSON.stringify(final_catalog) + "\n"
	var contacts_text := JSON.stringify(contacts_doc) + "\n"

	# 8. Write to all 3 Godot projects & remove any stale extra atlas-*.webp files
	for proj_v in PROJECTS:
		var proj: String = str(proj_v)
		var ldir: String = ROOT + "prototypes/godot-" + proj + "/loading/"
		var adir: String = ldir + "art/"
		# Save new atlases
		for i in range(pages.size()):
			var err := pages[i].save_webp(adir + "atlas-%d.webp" % i, false, 1.0)
			if err != OK:
				push_error("Failed saving atlas %d for %s" % [i, proj])
		# Remove any obsolete atlas pages beyond pages.size()-1
		var da := DirAccess.open(adir)
		if da != null:
			da.list_dir_begin()
			var fn := da.get_next()
			while not fn.is_empty():
				if fn.begins_with("atlas-"):
					var rest := fn.substr(6)
					var dot := rest.find(".")
					if dot > 0:
						var num_s := rest.substr(0, dot)
						if num_s.is_valid_int() and int(num_s) >= pages.size():
							DirAccess.remove_absolute(adir + fn)
				fn = da.get_next()
			da.list_dir_end()
		for pair in [[ldir + "catalog.json", catalog_text], [ldir + "ground_contacts.json", contacts_text]]:
			var fp: String = pair[0]
			var txt: String = pair[1]
			var fh := FileAccess.open(fp, FileAccess.WRITE)
			if fh == null:
				OS.delay_msec(100)
				fh = FileAccess.open(fp, FileAccess.WRITE)
			if fh == null:
				push_error("Failed to open %s for write (err=%d)" % [fp, FileAccess.get_open_error()])
				quit(1)
				return
			fh.store_string(txt)
			fh.close()
		print("Installed v7 loading art + catalog + contacts -> godot-", proj)
	print("GROUND_CONTACTS count=", anchors.size())
