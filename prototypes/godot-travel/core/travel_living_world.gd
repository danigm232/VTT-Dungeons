class_name TravelLivingWorld
extends Node2D
## V3 Living World Subsystem:
## Drives animated coastal wildlife (wing-flapping gulls, meadow butterflies, darting crabs,
## breaching sea fish, cliff waterfall shimmer, geothermal steam plumes) and non-blocking
## contemplative ambient micro-events (bird flock burst, wind gust, distant sea creature,
## cliff pebble fall, shy forest critter, mist parting, post-rain rainbow).

signal micro_event_triggered(event_id: String, description: String)

var _wildlife_container: Node2D = null
var _mid_container: Node2D = null
var _env: Node = null

var _butterflies: Array[Dictionary] = []
var _waterfalls: Array[Sprite2D] = []
var _steam_plumes: Array[Dictionary] = []
var _active_micro_nodes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _micro_cooldown: float = 16.0
var _active_micro_id: String = ""
var _mist_part_timer: float = 0.0
var _last_micro_caption: String = ""

static var _butterfly_tex: Texture2D = null
static var _bird_sil_tex: Texture2D = null
static var _pebble_tex: Texture2D = null
static var _critter_tex: Texture2D = null
static var _fin_tex: Texture2D = null
static var _steam_wisp_tex: Texture2D = null
static var _waterfall_tex: Texture2D = null

func _init() -> void:
	_rng.seed = 20261202

func bind(env_node: Node, wildlife_slot: Node2D, mid_slot: Node2D) -> void:
	_env = env_node
	_wildlife_container = wildlife_slot
	_mid_container = mid_slot

func clear_all() -> void:
	for entry in _active_micro_nodes:
		var n: Node = entry.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_active_micro_nodes.clear()
	_butterflies.clear()
	_waterfalls.clear()
	_steam_plumes.clear()
	_active_micro_id = ""
	_mist_part_timer = 0.0

static func _get_butterfly_tex() -> Texture2D:
	if _butterfly_tex != null:
		return _butterfly_tex
	var img := Image.create(16, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(2, 10):
		for x in range(1, 7):
			var d := Vector2(float(x - 4), float(y - 5.5)).length()
			if d < 3.1:
				img.set_pixel(x, y, Color("#f6d98a"))
				img.set_pixel(15 - x, y, Color("#f6d98a"))
	for y in range(3, 9):
		img.set_pixel(7, y, Color("#3a2a1a"))
		img.set_pixel(8, y, Color("#3a2a1a"))
	_butterfly_tex = ImageTexture.create_from_image(img)
	return _butterfly_tex

static func _get_bird_sil_tex() -> Texture2D:
	if _bird_sil_tex != null:
		return _bird_sil_tex
	var img := Image.create(28, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Crisp graceful gull wing silhouette
	for x in range(2, 26):
		var nx := (float(x) - 14.0) / 12.0
		var wing_y := int(round(8.0 - (1.0 - absf(nx)) * 3.5 + absf(nx) * absf(nx) * 2.4))
		var thick := 2 if absf(nx) < 0.35 else 1
		for dy in range(0, thick):
			var yy := clampi(wing_y + dy, 0, 13)
			img.set_pixel(x, yy, Color("#24303e") if dy == 0 else Color("#dce6f0"))
	_bird_sil_tex = ImageTexture.create_from_image(img)
	return _bird_sil_tex

static func _get_pebble_tex() -> Texture2D:
	if _pebble_tex != null:
		return _pebble_tex
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(2, 10):
		for x in range(2, 10):
			if Vector2(float(x - 6), float(y - 6)).length() < 3.8:
				img.set_pixel(x, y, Color("#56606b") if y < 6 else Color("#2f363e"))
	_pebble_tex = ImageTexture.create_from_image(img)
	return _pebble_tex

static func _get_critter_tex() -> Texture2D:
	if _critter_tex != null:
		return _critter_tex
	# Compact coastal fox / hare silhouette
	var img := Image.create(38, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(6, 20):
		for x in range(6, 30):
			var bx := (float(x) - 18.0) / 11.0
			var by := (float(y) - 13.0) / 6.0
			if bx * bx + by * by < 1.0:
				img.set_pixel(x, y, Color("#8b5a3c") if y < 14 else Color("#5a3926"))
	# Head + ears on right, bushy tail on left
	for y in range(3, 12):
		for x in range(24, 35):
			if Vector2(float(x - 29), float(y - 8)).length() < 4.5:
				img.set_pixel(x, y, Color("#9c6644"))
	for y in range(1, 6):
		img.set_pixel(28, y, Color("#6a422b"))
		img.set_pixel(31, y, Color("#6a422b"))
	for y in range(10, 17):
		for x in range(1, 10):
			if Vector2(float(x - 5), float(y - 13)).length() < 4.0:
				img.set_pixel(x, y, Color("#d8c2a6") if x < 4 else Color("#8b5a3c"))
	_critter_tex = ImageTexture.create_from_image(img)
	return _critter_tex

static func _get_fin_tex() -> Texture2D:
	if _fin_tex != null:
		return _fin_tex
	var img := Image.create(56, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(4, 27):
		for x in range(8, 48):
			var nx := (float(x) - 28.0) / 19.0
			var arch := 26.0 - 20.0 * exp(-pow((nx + 0.12) * 1.9, 2.0))
			if float(y) >= arch:
				var col := Color("#162838") if y < 22 else Color("#d2e8f2")
				img.set_pixel(x, y, col)
	_fin_tex = ImageTexture.create_from_image(img)
	return _fin_tex

static func _get_steam_wisp_tex() -> Texture2D:
	if _steam_wisp_tex != null:
		return _steam_wisp_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.92, 0.99, 0.99, 0.34), Color(0.84, 0.96, 0.96, 0.12), Color(0.84, 0.96, 0.96, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 96
	gt.height = 96
	_steam_wisp_tex = gt
	return _steam_wisp_tex

static func _get_waterfall_tex() -> Texture2D:
	if _waterfall_tex != null:
		return _waterfall_tex
	var img := Image.create(28, 140, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(140):
		var vy := float(y) / 139.0
		var half_w := 5.0 + vy * 5.5
		for x in range(28):
			var dx := absf(float(x) - 14.0)
			if dx < half_w:
				var streak := 0.55 + 0.45 * sin(float(x) * 1.4 + float(y) * 0.16)
				var alpha := (1.0 - dx / half_w) * (0.45 + 0.45 * streak) * sin(clampf(vy, 0.04, 0.96) * PI)
				img.set_pixel(x, y, Color(0.86, 0.96, 1.0, clampf(alpha, 0.0, 0.82)))
	_waterfall_tex = ImageTexture.create_from_image(img)
	return _waterfall_tex

func populate_for_segment(seg: TravelSegment, x0: float, x1: float, boat_mode: bool) -> void:
	if _wildlife_container == null or seg == null:
		return
	# Sunlit butterflies over meadows/woods (P1.1, P1.2)
	if not boat_mode and (seg.biome_id in ["retiro_cliffs", "tidal_coves"] or seg.id == "P1.2"):
		for i in range(3):
			var bx := lerpf(x0 + 200.0, x1 - 200.0, (float(i) + 0.35) / 3.0)
			var gy := float(_env.call("sample_ground_y", bx)) if _env and _env.has_method("sample_ground_y") else 655.0
			var sp := Sprite2D.new()
			sp.texture = _get_butterfly_tex()
			sp.position = Vector2(bx, gy - 58.0 - float(i % 2) * 24.0)
			sp.z_index = 26
			_wildlife_container.add_child(sp)
			_butterflies.append({"node": sp, "anchor": sp.position, "phase": float(i) * 2.1 + float(seg.id.hash() % 7)})

	# Animated shimmering cliff waterfall in P2.2 coastal cove
	if seg.id == "P2.2" and not boat_mode:
		var wx := lerpf(x0, x1, 0.54)
		var gy := float(_env.call("sample_ground_y", wx)) if _env and _env.has_method("sample_ground_y") else 728.0
		var wf := Sprite2D.new()
		wf.texture = _get_waterfall_tex()
		wf.position = Vector2(wx, gy - 84.0)
		wf.scale = Vector2(1.15, 1.25)
		wf.z_index = -6
		_wildlife_container.add_child(wf)
		_waterfalls.append(wf)

	# Rising animated geothermal steam plumes above Hot Springs (P2.3 & P3.3)
	if seg.shared_location_id == TravelTypes.SHARED_HOT_SPRINGS_ID:
		var hs_x := lerpf(x0, x1, 0.54) if boat_mode else (6.18 * 960.0)
		var base_y := 565.0 if boat_mode else (float(_env.call("sample_ground_y", hs_x)) - 52.0)
		for s in range(4):
			var plume := Sprite2D.new()
			plume.texture = _get_steam_wisp_tex()
			plume.position = Vector2(hs_x + (-110.0 + float(s) * 76.0), base_y)
			plume.scale = Vector2(1.4, 1.8)
			plume.z_index = 2
			_wildlife_container.add_child(plume)
			_steam_plumes.append({"node": plume, "anchor": plume.position, "phase": float(s) * 1.45})

func get_mist_parting_factor() -> float:
	return clampf(_mist_part_timer / 2.5, 0.0, 0.55) if _mist_part_timer > 0.0 else 0.0

func trigger_micro_event(event_id: String, cam_pos: Vector2, seg: TravelSegment, weather: TravelWeather, boat_mode: bool) -> bool:
	if _wildlife_container == null:
		return false
	_active_micro_id = event_id
	match event_id:
		"micro_bird_flock":
			for i in range(6):
				var b := Sprite2D.new()
				b.texture = _get_bird_sil_tex()
				var start_x := cam_pos.x + _rng.randf_range(-260.0, 220.0)
				var start_y := cam_pos.y + _rng.randf_range(-40.0, 60.0)
				b.position = Vector2(start_x, start_y)
				var sc := _rng.randf_range(0.75, 1.15)
				b.scale = Vector2(sc, sc)
				b.z_index = 28
				_wildlife_container.add_child(b)
				_active_micro_nodes.append({
					"kind": "bird",
					"node": b,
					"vel": Vector2(_rng.randf_range(120.0, 195.0), _rng.randf_range(-95.0, -45.0)),
					"life": 5.5,
					"max_life": 5.5,
					"phase": float(i) * 1.1,
				})
			_last_micro_caption = "Una bandada de aves costeras levanta el vuelo entre los pinos."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
		"micro_wind_gust":
			if weather != null:
				weather.trigger_wind_gust(1.05)
			_last_micro_caption = "Una ráfaga marina agita el pinar y arrastra briznas por el sendero."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
		"micro_sea_creature":
			var parent_c := _mid_container if _mid_container != null else _wildlife_container
			var fin := Sprite2D.new()
			fin.texture = _get_fin_tex()
			var sx := 0.42 if parent_c == _mid_container else 1.0
			var wx := cam_pos.x + _rng.randf_range(80.0, 340.0)
			fin.position = Vector2(wx * sx + 800.0 * (1.0 - sx), cam_pos.y + 72.0)
			fin.scale = Vector2(0.92, 0.92)
			fin.z_index = -34 if parent_c == _mid_container else 4
			parent_c.add_child(fin)
			_active_micro_nodes.append({
				"kind": "sea_creature",
				"node": fin,
				"anchor_y": fin.position.y,
				"vel": Vector2(-58.0, 0.0),
				"life": 4.8,
				"max_life": 4.8,
				"phase": 0.0,
			})
			_last_micro_caption = "Una silueta marina rompe brevemente la superficie a lo lejos."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
		"micro_pebble_fall":
			var base_x := cam_pos.x + _rng.randf_range(-120.0, 260.0)
			var gy := float(_env.call("sample_ground_y", base_x)) if _env and _env.has_method("sample_ground_y") else 620.0
			for i in range(7):
				var p := Sprite2D.new()
				p.texture = _get_pebble_tex()
				p.position = Vector2(base_x + _rng.randf_range(-42.0, 42.0), gy + _rng.randf_range(-8.0, 12.0))
				var sc := _rng.randf_range(0.6, 1.15)
				p.scale = Vector2(sc, sc)
				p.z_index = 24
				_wildlife_container.add_child(p)
				_active_micro_nodes.append({
					"kind": "pebble",
					"node": p,
					"vel": Vector2(_rng.randf_range(-28.0, 36.0), _rng.randf_range(25.0, 80.0)),
					"life": 2.4,
					"max_life": 2.4,
					"phase": float(i),
				})
			_last_micro_caption = "Piedras sueltas ruedan por la pared de basalto hacia el mar."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
		"micro_shy_critter":
			if boat_mode:
				return false
			var cx := cam_pos.x + 260.0
			var gy := float(_env.call("sample_ground_y", cx)) if _env and _env.has_method("sample_ground_y") else 655.0
			var cr := Sprite2D.new()
			cr.texture = _get_critter_tex()
			cr.position = Vector2(cx, gy - 14.0)
			cr.z_index = 14
			_wildlife_container.add_child(cr)
			_active_micro_nodes.append({
				"kind": "critter",
				"node": cr,
				"anchor_y": cr.position.y,
				"vel": Vector2(185.0, 0.0),
				"life": 3.4,
				"max_life": 3.4,
				"phase": 0.0,
			})
			_last_micro_caption = "Un pequeño zorro costero observa desde las rocas y huye entre los helechos."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
		"micro_mist_parting":
			_mist_part_timer = 5.5
			_last_micro_caption = "La bruma marina se abre brevemente dejando ver el horizonte."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
		"micro_rainbow":
			if weather != null:
				weather.rainbow_strength = 0.95
			_last_micro_caption = "Un suave arcoíris dibuja su arco sobre la bruma tras la lluvia."
			micro_event_triggered.emit(event_id, _last_micro_caption)
			return true
	return false

func update_living_world(dt: float, cam_pos: Vector2, seg: TravelSegment, clock: TravelClock, weather: TravelWeather, boat_mode: bool, is_moving: bool) -> void:
	var t_sec := Time.get_ticks_msec() * 0.001
	var darkness := clock.get_ambient_darkness() if clock else 0.0
	var show_day_insects := darkness < 0.35 and (weather == null or weather.rain_amount < 0.15)

	# 1. Sunlit butterflies
	for b in _butterflies:
		var sp: Sprite2D = b["node"]
		if not is_instance_valid(sp):
			continue
		sp.visible = show_day_insects
		if show_day_insects:
			var ph := float(b["phase"])
			var anch: Vector2 = b["anchor"]
			sp.position = anch + Vector2(sin(t_sec * 1.4 + ph) * 28.0, cos(t_sec * 2.6 + ph) * 14.0)
			sp.scale = Vector2(0.85, 0.55 + 0.45 * absf(sin(t_sec * 12.0 + ph)))

	# 2. Cliff waterfall shimmer
	for wf in _waterfalls:
		if is_instance_valid(wf):
			wf.modulate.a = 0.72 + 0.16 * sin(t_sec * 5.2)

	# 3. Geothermal steam plumes
	for p in _steam_plumes:
		var sp: Sprite2D = p["node"]
		if not is_instance_valid(sp):
			continue
		var ph := float(p["phase"])
		var cycle := fposmod(t_sec * 0.24 + ph, 1.0)
		var anch: Vector2 = p["anchor"]
		sp.position = anch + Vector2(sin(t_sec * 0.9 + ph) * 18.0 + (weather.wind_strength * 34.0 if weather else 0.0) * cycle, -cycle * 86.0)
		var sc := 0.85 + cycle * 1.25
		sp.scale = Vector2(sc, sc * 1.15)
		sp.modulate.a = sin(cycle * PI) * 0.42

	# 4. Mist parting timer
	if _mist_part_timer > 0.0:
		_mist_part_timer = maxf(0.0, _mist_part_timer - dt)

	# 5. Update active non-blocking micro-event actors
	for i in range(_active_micro_nodes.size() - 1, -1, -1):
		var item := _active_micro_nodes[i]
		var sp: Sprite2D = item["node"]
		var life := float(item["life"]) - dt
		item["life"] = life
		if life <= 0.0 or not is_instance_valid(sp):
			if is_instance_valid(sp):
				sp.queue_free()
			_active_micro_nodes.remove_at(i)
			continue
		var prog := 1.0 - (life / maxf(0.1, float(item["max_life"])))
		var kind := String(item["kind"])
		var vel: Vector2 = item["vel"]
		if kind == "bird":
			sp.position += vel * dt
			var ph := float(item["phase"])
			sp.scale.y = absf(sp.scale.x) * (0.45 + 0.55 * sin(t_sec * 11.5 + ph))
			sp.modulate.a = clampf((1.0 - prog) * 3.0, 0.0, 0.92)
		elif kind == "sea_creature":
			sp.position.x += vel.x * dt
			var arc := sin(prog * PI)
			sp.position.y = float(item["anchor_y"]) - arc * 26.0
			sp.rotation = lerpf(-0.22, 0.24, prog)
			sp.modulate.a = clampf(arc * 1.8, 0.0, 0.84)
		elif kind == "pebble":
			vel.y += 420.0 * dt
			item["vel"] = vel
			sp.position += vel * dt
			sp.rotation += 5.5 * dt
			sp.modulate.a = clampf(1.0 - prog * 0.9, 0.0, 1.0)
		elif kind == "critter":
			# Watch briefly for first 35%, then hop swiftly into the ferns
			if prog > 0.35:
				sp.position.x += vel.x * dt
				sp.position.y = float(item["anchor_y"]) - absf(sin(t_sec * 14.0)) * 12.0
			sp.modulate.a = clampf((1.0 - prog) * 3.5, 0.0, 1.0)

	# Los animales del bosque también salen cuando el grupo se detiene.
	var forest := seg != null and seg.id in ["P1.1","P1.2"]
	if (is_moving or forest) and seg != null and _active_micro_nodes.is_empty():
		_micro_cooldown -= dt
		if _micro_cooldown <= 0.0:
			_micro_cooldown = _rng.randf_range(22.0, 36.0)
			var pool: Array[String] = []
			if boat_mode:
				pool = ["micro_sea_creature", "micro_wind_gust"]
				if weather and weather.fog_density > 0.25:
					pool.append("micro_mist_parting")
			elif seg.biome_id == "high_basalt_cliffs":
				pool = ["micro_pebble_fall", "micro_wind_gust", "micro_sea_creature"]
				if darkness < 0.45:
					pool.append("micro_bird_flock")
			elif forest or seg.biome_id == "retiro_cliffs":
				pool = ["micro_shy_critter", "micro_wind_gust"]
				if darkness < 0.45:
					pool.append("micro_bird_flock")
			else:
				pool = ["micro_sea_creature", "micro_mist_parting", "micro_wind_gust"]
			if not pool.is_empty():
				var pick := pool[_rng.randi_range(0, pool.size() - 1)]
				trigger_micro_event(pick, cam_pos, seg, weather, boat_mode)
