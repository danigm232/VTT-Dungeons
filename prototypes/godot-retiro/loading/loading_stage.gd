extends Control
## Native 2D renderer for all 18 skill loading scenes and 2-player contests.
const ACROBATICS_POST := preload("res://loading/acrobatics-post.res")
const INSIGHT_FLOOR_Y := 210.0

var data: Dictionary = {}
var session
var scene: Dictionary = {}
var atlases: Array = []
var plates: Dictionary = {}
var ground_contacts: Dictionary = {}
var rope_feet: Dictionary = {}
var insight_stances: Dictionary = {}
var clock: float = 0.0
var progress: float = 0.0
var phase: String = "ambient"
var success: bool = false
var height: float = 85.0
var base := Transform2D.IDENTITY
var current := Transform2D.IDENTITY
var font: Font = ThemeDB.fallback_font
var title_font: Font = ThemeDB.fallback_font
var bold_font: Font = ThemeDB.fallback_font
var haze: GradientTexture2D
var prepared_skill := ""
var next_draw := 0.0
var wrapped_lines := {}
var role_clocks: Dictionary = {}
var reduced: bool = false
var override_elapsed: float = -1.0
var debug_overlay: bool = false
var last_debug_info: Dictionary = {}

func configure(catalog: Dictionary, model) -> void:
	data = catalog
	session = model
	var contacts = JSON.parse_string(FileAccess.get_file_as_string("res://loading/ground_contacts.json"))
	ground_contacts = contacts.get("frames", {}) if contacts is Dictionary else {}
	rope_feet = contacts.get("ropeFeet", {}) if contacts is Dictionary else {}
	insight_stances = contacts.get("insightStances", {}) if contacts is Dictionary else {}
	load_art()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["Georgia", "Liberation Serif", "serif"])
	title_font = load("res://assets/ui/fonts/Metamorphous-Regular.ttf") as Font
	if title_font == null: title_font = fallback
	font = load("res://assets/ui/fonts/Almendra-Regular.ttf") as Font
	if font == null: font = fallback
	bold_font = load("res://assets/ui/fonts/Almendra-Bold.ttf") as Font
	if bold_font == null: bold_font = font

func load_art() -> void:
	if atlases.is_empty():
		for i in int(data.atlasCount):
			atlases.append(load("res://loading/art/cast-v9-%d.webp" % i))
		plates.floor = load("res://loading/art/floor.webp")
		plates.chasm = load("res://loading/art/chasm.webp")
		plates.cloister = load("res://loading/art/cloister.png")
		haze = GradientTexture2D.new()
		haze.width = 64
		haze.height = 64
		haze.fill = GradientTexture2D.FILL_RADIAL
		haze.fill_from = Vector2(0.5, 0.5)
		haze.fill_to = Vector2(1.0, 0.5)
		haze.gradient = Gradient.new()
		haze.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	if session != null and not session.entry.is_empty(): _prepare_skill()

func _prepare_skill() -> void:
	var entry: Dictionary = session.entry
	for candidate in data.scenes:
		if candidate.id == entry.skill:
			scene = candidate
			break
	if scene.is_empty(): return
	prepared_skill = entry.skill

func release_art() -> void:
	atlases.clear()
	plates.clear()
	haze = null
	prepared_skill = ""
	scene = {}

func _process(delta: float) -> void:
	if not is_visible_in_tree() or atlases.is_empty(): return
	if not reduced: clock += delta
	next_draw -= delta
	if next_draw > 0.00001: return
	var rate := 12.0 if reduced else (60.0 if phase in ["prepare", "success", "failure"] else 30.0)
	next_draw = maxf(0.0, next_draw + 1.0 / rate)
	queue_redraw()

func _transform(pos: Vector2, tilt: float = 0, scale: Vector2 = Vector2.ONE) -> void:
	current = base * Transform2D(tilt, scale, 0.0, pos)
	draw_set_transform_matrix(current)

func _frame(id: int, scale: float, center: bool = false, tint: Color = Color.WHITE, flatten: float = 1.0) -> void:
	var f = data.frames[id]
	var origin = Vector2(-float(f.width) * 0.5 if center else -float(f.pivot), -float(f.height) * 0.5 if center else -float(f.floor)) * scale
	var size = Vector2(f.width, f.height) * scale
	origin.y *= flatten
	size.y *= flatten
	var r = f.region
	draw_texture_rect_region(atlases[int(f.atlas)], Rect2(origin, size), Rect2(r[0], r[1], r[2], r[3]), tint)

func _cell(group: String, index: int, scale: float, center: bool = false, tint: Color = Color.WHITE) -> void:
	_frame(int(data.groups[group].frames[index]), scale, center, tint)

func _shadow(pos: Vector2, width: float, opacity: float = 1.0) -> void:
	if opacity <= 0.005 or width <= 1.0: return
	_transform(pos, 0, Vector2(width, 4))
	draw_texture_rect(haze, Rect2(-1, -1, 2, 2), false, Color(0.015, 0.035, 0.04, 0.26 * opacity))

static func sample(track: Array, at: float) -> Dictionary:
	var defaults = {"x": 0.0, "y": 0.0, "tilt": 0.0, "scale": 1.0, "opacity": 1.0, "cue": 0.0, "facing": 1.0}
	if track.is_empty(): return defaults
	var a: Dictionary = track[0][1]
	var b: Dictionary = a
	var mix: float = 0.0
	for i in range(1, track.size()):
		if at < float(track[i][0]):
			a = track[i - 1][1]
			b = track[i][1]
			mix = smoothstep(float(track[i - 1][0]), float(track[i][0]), at)
			break
		a = track[i][1]
		b = a
	var result = {}
	for key in defaults: result[key] = lerpf(float(a.get(key, defaults[key])), float(b.get(key, defaults[key])), mix) if key != "facing" else float(a.get(key, 1) if mix < 0.5 else b.get(key, 1))
	return result

func _motion(prop: Dictionary, action: String) -> Dictionary:
	var track = prop.get(action, [])
	if phase in ["ambient", "roll", "prepare"] or track.is_empty():
		var idle = sample(prop.get("ambient", []), fmod(clock / 3.2, 1.0) if not reduced else 0.0)
		if phase != "prepare" or track.is_empty(): return idle
		var first = sample(track, 0.0)
		for key in first: first[key] = lerpf(idle[key], first[key], progress) if key != "facing" else first[key]
		return first
	return sample(track, progress)

func _set_phase(character: String) -> float:
	phase = "ambient"
	progress = 0
	success = session.success(character, int(scene.defaultDC))
	var action = scene.successAnimation if success else scene.failureAnimation
	var rolled = session.entry.rolls.get(character, {})
	if rolled.is_empty(): return -1.0
	var start = session.entry.resolved if session.entry.mode == "contest" else rolled.at
	if int(start) < 0: return -1.0
	var elapsed = override_elapsed if override_elapsed >= 0 else (Time.get_ticks_msec() - int(start)) / 1000.0
	if elapsed < 1.2:
		phase = "roll"
	elif elapsed < 1.6:
		phase = "prepare"
		progress = (elapsed - 1.2) / 0.4
	else:
		phase = "success" if success else "failure"
		progress = clampf((elapsed - 1.6) / (float(action.get("durationMs", 3800)) / 1000.0), 0, 1)
		if progress >= 1: phase = "settledSuccess" if success else "settledFailure"
		if reduced:
			progress = 1
			phase = "settledSuccess" if success else "settledFailure"
	return elapsed

# The rope and the sole use the same curve, including the release after a fall.
func _rope_y(x: float) -> float:
	var t := clampf((x - 324.0) / 137.0, -1.0, 1.0)
	var sag := 6.0
	if not reduced and phase in ["success", "failure"]:
		var duel: bool = session.entry.mode == "contest"
		var release := 0.53 if duel else (0.73 if success else 0.52)
		var loaded := smoothstep(0.18, 0.24, progress) * (1.0 - smoothstep(release, release + 0.08, progress))
		sag += loaded * (4.0 if duel else 6.0)
		var age := maxf(progress - release, 0.0)
		sag += sin(age * 88.0) * exp(-age * 13.0) * 4.0
	return 169.0 + sag * (1.0 - t * t)

static func _flight(a: Vector2, b: Vector2, u: float, lift: float) -> Vector2:
	return a.lerp(b, u) + Vector2.UP * (4.0 * lift * u * (1.0 - u))

func _crossing_point(actor_height: float) -> Vector2:
	var t := progress
	if scene.id == "athletics":
		if t < 0.265: return Vector2(116.0 + 65.0 * t / 0.265, 202)
		if t < 0.305: return Vector2(181.0 + 7.0 * (t - 0.265) / 0.04, 202)
		var height_limit := minf(79.0, 153.0 - actor_height * 0.88)
		if not success:
			if t < 0.48:
				return _flight(Vector2(188,202), Vector2(385,177), (t-0.305)/0.175, height_limit * 0.72)
			var u := clampf((t - 0.48) / 0.25, 0.0, 1.0)
			return Vector2(385 + 38 * u * (2 - u), 177 + 68 * u + 70 * u * u)
		if t < 0.495:
			return _flight(Vector2(188,202), Vector2(476,202), (t-0.305)/0.19, height_limit)
		var u := clampf((t - 0.495) / 0.265, 0.0, 1.0)
		return Vector2(476 + 38 * u * (2 - u), 202)
	if t < 0.065: return Vector2(164,202)
	if t < 0.195:
		return _flight(Vector2(164,202), Vector2(220,_rope_y(220)), (t-0.065)/0.13, 22.0)
	var leave := 0.70 if success else 0.52
	var end_x := 407.0 if success else 294.0
	if t < leave:
		var x := lerpf(220, end_x, clampf((t - 0.23) / (leave - 0.23), 0.0, 1.0))
		return Vector2(x, _rope_y(x))
	if not success:
		var u := clampf((t - leave) / 0.24, 0.0, 1.0)
		return Vector2(end_x + 16 * u, 169 + 12 * (1 - pow((end_x - 324.0)/137.0, 2)) + 125 * u * u)
	if t < 0.73: return Vector2(end_x, _rope_y(end_x))
	if t < 0.86:
		return _flight(Vector2(end_x, _rope_y(end_x)), Vector2(493,202), (t-0.73)/0.13, 30)
	return Vector2(493.0 + 7.0 * smoothstep(0.86, 0.92, t), 202)

# Reserve the first two drawings for the push and the last two for absorbing the landing.
static func _jump_pose(t: float, start: float, launch: float, land: float, finish: float) -> float:
	if t < launch: return lerpf(0.0, 0.25, clampf((t-start)/(launch-start),0,1))
	if t < land: return lerpf(0.25, 0.75, (t-launch)/(land-launch))
	return lerpf(0.75, 1, clampf((t-land)/(finish-land),0,1))

func _crossing_choice(character: String, config: Dictionary) -> Dictionary:
	var idle: Dictionary = data.actors[character].guest.idle
	if session.entry.mode == "contest":
		if phase == "settledFailure" or (phase == "failure" and progress >= 0.53):
			return config.failure[96]
		return config.success[64]
	if phase not in ["success","failure"]: return idle
	var t := progress
	if not success and t >= 0.80: return idle
	if scene.id == "athletics":
		if t < 0.265: return config.success[0]
		if not success and t >= 0.48: return config.failure[96]
		if t < 0.575:
			var pose := _jump_pose(t, 0.225, 0.305, 0.495 if success else 0.48, 0.575)
			return config.success[64].merged({"pose": pose}, true)
		if t < 0.76: return config.success[0].merged({"pose": (t - 0.575) * 3.9}, true)
		return idle
	if t < 0.23: return config.success[0].merged({"pose": _jump_pose(t, 0, 0.065, 0.195, 0.23)}, true)
	if not success and t >= 0.52: return config.failure[96]
	if t < 0.70: return config.success[64]
	if t < 0.92: return config.success[0].merged({"pose": _jump_pose(t, 0.67, 0.73, 0.86, 0.92)}, true)
	return idle

func _landing_dust() -> void:
	if reduced or phase != "success": return
	var running: bool = scene.id == "athletics"
	var age: float = (progress - (0.495 if running else 0.86)) * scene.successAnimation.get("durationMs", 3800) * 0.001
	if age < 0.0 or age > 0.32: return
	_transform(Vector2(476 if running else 493, 202))
	for i in 8:
		var u := age / 0.32
		var point := Vector2((i - 3.5) * (1.5 + 4.0 * u), -(8.0 + (i*19)%12) * 4.0 * u * (1.0-u))
		draw_circle(point, 1.35 - u, Color(0.97, 0.76, 0.42, 0.85 * (1-u)))

func _selection(character: String) -> Dictionary:
	var config = data.actors[character].scenes[scene.id]
	if scene.id in ["athletics", "acrobatics"]:
		return _crossing_choice(character, config)
	var choice: Dictionary
	if phase in ["success", "failure"]:
		choice = config[phase][clampi(int(progress * 128), 0, 128)]
	else:
		choice = config.get("ambient" if phase == "roll" else phase, config.ambient)
	if scene.id == "stealth" and choice.role == "idle_crouch":
		return choice.merged({"pose": 0.0}, true)
	return choice

static func animation_fps(choice: Dictionary, clip: Dictionary) -> float:
	var rate := maxf(8.0, float(clip.fps))
	if choice.role == "run_loop" and clip.loop:
		return maxf(rate, 12.0 if clip.frames.size() >= 6 else 10.0)
	return rate

static func playback_frame(count: int, fps: float, elapsed: float, looped: bool, pose: float = -1.0) -> int:
	if count < 1: return 0
	if pose >= 0: return clampi(int(pose * count), 0, count - 1)
	var index = int(maxf(0, elapsed) * fps)
	return index % count if looped else mini(count - 1, index)

func _contact_shadows(id: int, pose: Transform2D, sprite_scale: float, opacity: float, insight_stance := false) -> bool:
	var entry: Dictionary = (insight_stances if insight_stance else ground_contacts).get(str(id), {})
	if entry.is_empty(): return false
	var frame = data.frames[id]
	# A repacked atlas must regenerate its measured supports.
	if entry.region != [frame.atlas, frame.region[0], frame.region[1], frame.region[2], frame.region[3]]: return false
	for point in entry.points:
		var contact := pose * (Vector2(point[0], point[1]) * sprite_scale)
		_shadow(contact + Vector2(0, 0.65), maxf(9.0, float(point[2]) * sprite_scale * 0.64), opacity * 1.65)
		if debug_overlay:
			_transform(contact)
			draw_circle(Vector2.ZERO, 2.2, Color("48e59b"))
	return true

func _actor(character: String, pos: Vector2, motion: Dictionary, selected: Dictionary = {}) -> void:
	if float(motion.opacity) <= 0.001: return
	height = float(data.actors[character].height)
	var choice = _selection(character) if selected.is_empty() else selected
	var clip = data.selections[int(choice.clip)]
	var key = character + ":clip:" + str(choice.clip)
	if not role_clocks.has(key): role_clocks[key] = clock
	var time = clock - float(role_clocks[key])
	var index = playback_frame(clip.frames.size(), animation_fps(choice, clip), time, bool(clip.loop), float(choice.get("pose", -1)))
	if reduced and not choice.has("pose"): index = 0
	var scale = height / float(clip.referenceHeight)
	var sprite_pos := pos + Vector2(float(motion.x), float(motion.y))
	var id := int(clip.frames[index])
	if scene.id == "acrobatics" and choice.role == "walk_loop":
		var sole: Array = rope_feet.get(str(id), [0,0])
		sprite_pos.y = _rope_y(sprite_pos.x + float(sole[0])) - float(sole[1])
	var draw_opacity := float(motion.opacity)
	# Fade falling heroes naturally into chasm mist before they collide with the lower caption band.
	if scene.get("terrain", "") == "chasm" and sprite_pos.y > 206.0:
		draw_opacity *= clampf(1.0 - (sprite_pos.y - 206.0) / 34.0, 0.0, 1.0)
	if draw_opacity <= 0.002: return
	var facing := float(motion.facing) * (-1 if clip.mirror else 1)
	var sprite_size := Vector2(facing, 1.0) * float(motion.scale)
	if clip.paired:
		var pose := Transform2D(float(motion.tilt), sprite_size, 0.0, sprite_pos)
		if not _contact_shadows(id, pose, scale, draw_opacity):
			_shadow(Vector2(sprite_pos.x, 202), height * 0.36, draw_opacity)
			_shadow(Vector2(sprite_pos.x + 60, 202), 31, draw_opacity)
	elif scene.id == "insight":
		var pose := Transform2D(float(motion.tilt), sprite_size, 0.0, sprite_pos)
		if not _contact_shadows(id, pose, scale, draw_opacity, true):
			_shadow(Vector2(sprite_pos.x, pos.y), height * 0.36, draw_opacity)
	_transform(sprite_pos, float(motion.tilt), sprite_size)
	_frame(id, scale, false, Color(1, 1, 1, draw_opacity))
	if has_meta("review_actors") and draw_opacity > 0.001:
		var frame: Dictionary = data.frames[id]
		var bounds := Rect2(-Vector2(frame.pivot,frame.floor)*scale,Vector2(frame.width,frame.height)*scale)
		var box: Rect2 = get_global_transform_with_canvas()*current*bounds
		var screen_size := get_viewport_rect().size
		var actors: Array = get_meta("review_actors")
		actors.append({"character":character,"label":data.actors[character].label,
			"animation":str(choice.role),"phase":phase,"clip":int(choice.clip),"frame":index,
			"frame_id":id,"atlas":int(frame.atlas),"region":frame.region,
			"resource":atlases[int(frame.atlas)].resource_path,
			"bounds":[box.position.x/screen_size.x,box.position.y/screen_size.y,
				box.size.x/screen_size.x,box.size.y/screen_size.y]})
	if selected.is_empty():
		var f: Dictionary = data.frames[id]
		last_debug_info["hero"] = {"id": id, "atlas": int(f.atlas), "clip": int(choice.clip), "role": str(choice.role), "scale": scale, "pos": sprite_pos}
	if debug_overlay:
		_transform(sprite_pos)
		draw_line(Vector2(-8, 0), Vector2(8, 0), Color("ffcf54"), 1.2)
		draw_line(Vector2(0, -8), Vector2(0, 8), Color("ffcf54"), 1.2)

func _perception_visitor_text(text: String) -> String:
	var variant := str(session.entry.get("variant", "owl"))
	if variant == "owl" or scene.id != "perception": return text
	var names := {
		"goblin": ["el trasgo", "al trasgo", "al trasgo oculto"],
		"mouse": ["el ratón", "al ratón", "al ratón oculto"],
		"kobold": ["el kobold", "al kobold", "al kobold oculto"],
		"mike": ["Mike", "a Mike", "a Mike"],
		"mia": ["Mía", "a Mía", "a Mía"],
		"maria": ["Trinity", "a Trinity", "a Trinity"],
	}
	if not names.has(variant): return text
	var n: Array = names[variant]
	var out := text.replace("la lechuza oculta", str(n[2]))
	out = out.replace("descubre la lechuza", "descubre " + str(n[1]))
	out = out.replace("mientras la lechuza", "mientras " + str(n[0]))
	out = out.replace("la lechuza", str(n[0]))
	return out

func _draw_styled_rope(half_span: float, post_bottom: float) -> void:
	# Misma curva en los dos modos. La tensión termina en las vueltas del amarre.
	var rope := PackedVector2Array()
	var glints := PackedVector2Array()
	var twists := PackedVector2Array()
	for i in 97:
		var u := float(i) / 96.0
		var t := u * 2.0 - 1.0
		var p := Vector2(t * half_span, _rope_y(324.0 + t * half_span) - 169.0)
		rope.append(p)
		glints.append(p + Vector2.UP * 0.88)
		if i > 0 and i < 96:
			twists.append(p + Vector2(-0.74, 1.06))
			twists.append(p + Vector2(0.74, -1.02))
	draw_polyline(rope, Color("352319"), 3.75, true)
	draw_polyline(rope, Color("b8874e"), 2.95, true)
	draw_multiline(twists, Color("694326"), 0.66, true)
	draw_polyline(glints, Color("ffe4a49a"), 0.84, true)
	for side in [-1.0, 1.0]:
		var x := half_span * float(side)
		var foot := Vector2(x, post_bottom)
		# La luz viene del centro del barranco. La sombra se queda sobre cada repisa.
		for i in 4:
			var width := 7.6 - i * 1.1
			draw_line(foot, foot + Vector2(side * (21.0 - i * 2.4), -1.3), Color(0.06, 0.04, 0.06, 0.105), width, true)
			draw_line(foot - Vector2(3.0, 0.0), foot + Vector2(3.0, 0.0), Color(0.06, 0.04, 0.045, 0.17), width * 0.66, true)
		draw_texture_rect(ACROBATICS_POST, Rect2(x - 6.36, post_bottom - 41.6, 12.72, 42.4), false)
		# Contacto de la cuerda con el poste y chicote bajo el nudo.
		var knot := Vector2(x - side * 4.0, 0.0)
		var cord := PackedVector2Array([knot, knot + Vector2(-side * 1.8, 3.6), knot + Vector2(-side * 1.1, 7.8)])
		draw_polyline(cord, Color("3c2319"), 2.2, true)
		draw_polyline(cord, Color("ca995a"), 1.3, true)
		for j in 3:
			draw_line(cord[2], cord[2] + Vector2(j - 1.0, 2.0 + j * 0.3), Color("b78349"), 0.6, true)
	if not reduced:
		for i in 15:
			var life := fposmod(clock * 0.145 + i * 0.618, 1.0)
			var pos := Vector2(sin(i * 5.19) * (half_span + 28.0) + life * 9.0, post_bottom - life * (24.0 + i * 3.1))
			var light := sin(PI * life)
			draw_circle(pos, 1.45, Color(1.0, 0.72, 0.27, 0.07 * light))
			draw_circle(pos, 0.5, Color(1.0, 0.88, 0.53, 0.74 * light))

func _draw_musical_note(origin: Vector2, note_scale: float, alpha: float, beamed: bool = false) -> void:
	var glow := Color(0.95, 0.78, 0.42, alpha * 0.24)
	var col := Color(0.96, 0.84, 0.54, alpha)
	var edge := Color(0.16, 0.11, 0.06, alpha * 0.75)
	draw_circle(origin, 5.5 * note_scale, glow)
	if beamed:
		for dx in [-4.5, 4.5]:
			draw_circle(origin + Vector2(dx, 2.0) * note_scale, 3.0 * note_scale, edge)
			draw_circle(origin + Vector2(dx, 2.0) * note_scale, 2.3 * note_scale, col)
			draw_line(origin + Vector2(dx + 2.0, 1.5) * note_scale, origin + Vector2(dx + 2.0, -9.5) * note_scale, col, 1.6 * note_scale, true)
		draw_line(origin + Vector2(-2.5, -9.5) * note_scale, origin + Vector2(6.5, -11.5) * note_scale, col, 2.4 * note_scale, true)
	else:
		draw_circle(origin + Vector2(0, 2.0) * note_scale, 3.2 * note_scale, edge)
		draw_circle(origin + Vector2(0, 2.0) * note_scale, 2.5 * note_scale, col)
		draw_line(origin + Vector2(2.2, 1.5) * note_scale, origin + Vector2(2.2, -10.5) * note_scale, col, 1.7 * note_scale, true)
		draw_polyline(PackedVector2Array([
			origin + Vector2(2.2, -10.5) * note_scale,
			origin + Vector2(7.0, -8.0) * note_scale,
			origin + Vector2(6.2, -4.2) * note_scale,
		]), col, 1.7 * note_scale, true)

func _backdrop() -> void:
	# Keep the original stone and chasm silhouettes. Blend only in the mist above the horizon.
	var plate: Texture2D = plates[scene.get("terrain", "floor")]
	var tint := Color("fff0d6") if scene.ability in ["str","cha"] else Color("daecff") if scene.ability == "int" else Color.WHITE
	draw_texture_rect_region(plates.cloister, Rect2(0, 0, 1280, 440), Rect2(Vector2.ZERO, plates.cloister.get_size() * Vector2(1, 440.0 / 720.0)), tint)
	var uv := PackedVector2Array([Vector2(0,380.0/720),Vector2(1,380.0/720),Vector2(1,440.0/720),Vector2(0,440.0/720)])
	var clear := Color(1,1,1,0)
	draw_polygon(PackedVector2Array([Vector2(0,380),Vector2(1280,380),Vector2(1280,440),Vector2(0,440)]),
		PackedColorArray([clear,clear,Color.WHITE,Color.WHITE]),uv,plate)
	draw_texture_rect_region(plate, Rect2(0, 440, 1280, 280), Rect2(0, 550, 1600, 350))
	if reduced or scene.id == "acrobatics": return
	var sparks := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 16:
		var life := fposmod(clock * (0.09 + 0.014 * (i % 4)) + i * 0.618, 1.0)
		var p := Vector2(70 + (i * 347) % 1140 + sin(clock * 0.7 + i) * 11, 461 - life * (110 + i % 5 * 36))
		var glow := sin(life * PI)
		sparks.append(p)
		sparks.append(p + Vector2(0.7, -1.6))
		colors.append(Color("ffe6a5", glow * 0.8))
	draw_multiline_colors(sparks, colors, 1.8, true)

func _draw() -> void:
	if has_meta("review_actors"): get_meta("review_actors").clear()
	if data.is_empty() or session == null or session.entry.is_empty() or atlases.is_empty(): return
	last_debug_info = {"props": []}
	var entry = session.entry
	if prepared_skill != entry.skill: _prepare_skill()
	if scene.is_empty(): return
	var s = minf(size.x / 1280.0, size.y / 720.0)
	var offset = (size - Vector2(1280, 720) * s) / 2
	draw_set_transform(offset, 0, Vector2.ONE * s)
	_backdrop()
	var chasm: bool = scene.get("terrain", "") == "chasm"
	var title = scene.name
	if entry.mode == "contest": title = "Duelo de " + scene.name.to_lower()
	_text_titled(title, 96 if chasm else 132, 38 if chasm else 44, Color("f5e9ce"))
	var abilities = {"str": "Fuerza", "dex": "Destreza", "int": "Inteligencia", "wis": "Sabiduría", "cha": "Carisma"}
	_text(abilities[scene.ability] + (" · Tirada enfrentada" if entry.mode == "contest" else " · CD " + str(int(scene.defaultDC))), 51 if chasm else 83, 22 if chasm else 24, Color("e6c588"))
	_text_titled(entry.destination, 23 if chasm else 45, 14, Color("c7d8cf"))
	if not chasm:
		draw_line(Vector2(520, 186), Vector2(625, 186), Color("b79661"), 1)
		draw_line(Vector2(655, 186), Vector2(760, 186), Color("b79661"), 1)
		draw_polyline(PackedVector2Array([Vector2(640, 179), Vector2(646, 186), Vector2(640, 193), Vector2(634, 186), Vector2(640, 179)]), Color("cfad74"), 1.5, true)
	var desc = scene.description
	var participants = entry.participants
	if participants.is_empty():
		_text("Esperando a los jugadores…", 360, 24)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var zoom = 2.0 if scene.get("terrain", "") == "chasm" else 1.86
	base = Transform2D(0, Vector2.ONE * s, 0, offset) * Transform2D(0, Vector2.ONE * zoom, 0, Vector2(640 - 320 * zoom, 471 - 202 * zoom))
	var character = str(participants[0])
	if not data.actors.has(character): return
	var elapsed = _set_phase(character)
	var action_key = "success" if success else "failure"
	var action = scene.successAnimation if success else scene.failureAnimation
	var movement = _motion({"ambient": scene.actor.get("ambient", []), "success": scene.successAnimation.get("actor", []), "failure": scene.failureAnimation.get("actor", [])}, action_key)
	if scene.id == "animal-handling" and phase not in ["ambient", "roll", "prepare"]:
		var reach := smoothstep(0.0, 0.25, progress)
		if not success: reach *= 1.0 - smoothstep(0.54, 0.75, progress)
		movement.x += float({"mike":-6.0,"mia":7.0,"maria":19.0}[character]) * reach
	var actor_pos := Vector2(scene.actor.x, INSIGHT_FLOOR_Y if scene.id == "insight" else scene.actor.y)
	height = float(data.actors[character].height)
	if entry.mode == "contest":
		if scene.id == "performance":
			# Place an attentive / cheering crowd softly behind both duelists.
			var resolved_c := phase not in ["ambient", "roll", "prepare"]
			var aud_pos := Vector2(320, 200)
			_transform(aud_pos, 0.0, Vector2(0.88, 0.88))
			if resolved_c:
				var aidx := 2 * 8 + int(clock * 8.0) % 8
				var afid := int(data.groups.npcs.frames[aidx])
				var ascale := 102.0 / float(data.groups.npcs.rowHeights[2])
				_contact_shadows(afid, Transform2D(0.0, Vector2(0.88, 0.88), 0.0, aud_pos), ascale, 0.85)
				_transform(aud_pos, 0.0, Vector2(0.88, 0.88))
				_frame(afid, ascale, false, Color(0.92, 0.94, 0.96, 0.92))
			else:
				var aidx: int = 5 * 6 + int([0, 1, 0, 1][int(clock * 8.0) % 4])
				var afid := int(data.groups.people.frames[aidx])
				var ascale := 102.0 / float(data.frames[int(data.groups.people.frames[30])].height)
				_contact_shadows(afid, Transform2D(0.0, Vector2(0.88, 0.88), 0.0, aud_pos), ascale, 0.85)
				_transform(aud_pos, 0.0, Vector2(0.88, 0.88))
				_frame(afid, ascale, false, Color(0.92, 0.94, 0.96, 0.92))
		elif scene.id == "acrobatics":
			# Span a real braided tightrope over the chasm for the duel.
			_transform(Vector2(324, 169))
			_draw_styled_rope(137.0, 33.0)
		for i in range(participants.size()):
			character = participants[i]
			_set_phase(character)
			var pos: Vector2 = Vector2(262 + i * 124, 174 if scene.id == "acrobatics" else 202)
			var motion = sample([], 0)
			if scene.id == "acrobatics":
				var is_loser := phase in ["failure", "settledFailure"]
				pos.y = _rope_y(pos.x)
				if is_loser and progress >= 0.53:
					var fall_t := clampf((progress - 0.53) / 0.24, 0, 1)
					motion.y = 95.0 * fall_t * fall_t
					motion.tilt = lerpf(0.0, 0.30 if i == 0 else -0.30, fall_t)
			else:
				_shadow(Vector2(pos.x, 202), float(data.actors[character].height) * 0.34)
			_actor(character, pos, motion)
			if scene.id == "performance":
				var note_origin := pos + Vector2(28 if i == 0 else -28, -float(data.actors[character].height) * 0.84)
				_transform(note_origin)
				var is_win := phase in ["success", "settledSuccess"] or phase in ["ambient", "roll", "prepare"]
				var n_alpha := 0.95 if is_win else 0.45
				_draw_musical_note(Vector2(0, sin(clock * 4.2 + i) * 3.5), 1.0, n_alpha, false)
				if is_win:
					_draw_musical_note(Vector2(14, -5 + cos(clock * 4.2 + i) * 3.5), 0.95, n_alpha, true)
	else:
		if chasm and (phase == "settledFailure" or (phase == "failure" and progress >= 0.80)):
			# Recover on the near ledge while the mist is dispersing.
			movement = sample([], 0)
			movement.opacity = smoothstep(0.80, 0.96, progress)
		elif chasm and phase in ["success", "failure"]:
			var point := _crossing_point(height)
			movement.x = point.x - actor_pos.x
			movement.y = point.y - actor_pos.y
		var clip = data.selections[int(_selection(character).clip)]
		var paired = bool(clip.paired)
		# The rear legs of the stool sit behind the front foot in the painting.
		if paired and scene.id == "medicine": actor_pos.y += 4.0
		# Lift hero slightly when sneaking behind sleepy guard in Stealth success to separate heads.
		if scene.id == "stealth" and phase in ["success", "settledSuccess"] and movement.x > 130 and movement.x < 245:
			movement.y -= 3.5
		if not paired and scene.id != "insight" and (not scene.has("terrain") or actor_pos.x + movement.x < 196 or actor_pos.x + movement.x > 453):
			var lift := clampf(-float(movement.y) / 90.0, 0.0, 1.0)
			var sh_w := float(data.actors[character].height) * 0.36 * (1.0 - lift * 0.45)
			if scene.id == "nature" and phase in ["failure", "settledFailure"] and progress > 0.62:
				sh_w *= 1.48
			_shadow(Vector2(actor_pos.x + movement.x, 202), sh_w, float(movement.opacity) * (1.0 - lift * 0.72))
		for front in [false, true]:
			if front:
				_actor(character, actor_pos, movement)
				if chasm: _landing_dust()
			for prop in scene.props:
				if bool(prop.get("front", false)) != front: continue
				if paired and (prop.art in ["patient", "merchant"] or prop.id == "pocket-owner"): continue
				if prop.art in ["ledge-left", "ledge-right"]: continue
				_draw_prop(prop, _motion(prop, action_key), character)
	if debug_overlay:
		_transform(Vector2.ZERO)
		var floor_y := INSIGHT_FLOOR_Y if scene.id == "insight" else 202.0
		draw_line(Vector2(-20, floor_y), Vector2(660, floor_y), Color(0.25, 0.95, 0.75, 0.55), 1.0)
		if scene.id == "acrobatics":
			draw_line(Vector2(187, 169), Vector2(461, 169), Color(1.0, 0.85, 0.35, 0.55), 1.0)
	draw_set_transform(offset, 0, Vector2.ONE * s)
	# Silky hardware-interpolated dark lower scrim (zero banding) for text legibility over flagstones.
	draw_polygon(
		PackedVector2Array([Vector2(0, 476), Vector2(1280, 476), Vector2(1280, 594), Vector2(0, 594)]),
		PackedColorArray([Color(0.02, 0.06, 0.08, 0.0), Color(0.02, 0.06, 0.08, 0.0), Color(0.02, 0.06, 0.08, 0.54), Color(0.02, 0.06, 0.08, 0.54)])
	)
	draw_rect(Rect2(0, 594, 1280, 126), Color(0.02, 0.06, 0.08, 0.54))
	if elapsed >= 1.2:
		var total = entry.rolls[participants[0]].total
		var result_text = ("Éxito" if success else "Fallo") + " · " + str(total)
		if entry.mode == "contest": result_text = "%s: %d · %s: %d" % [data.actors[participants[0]].label, total, data.actors[participants[1]].label, entry.rolls[participants[1]].total]
		var hue := Color("f0cf93") if entry.mode == "contest" else (Color("95e6bf") if success else Color("ffac8c"))
		_text(result_text, 129 if chasm else 170, 21, hue, bold_font)
	var caption = scene.prompt if elapsed < 1.2 else action.caption
	caption = _perception_visitor_text(caption)
	if entry.mode == "contest":
		caption = "Cada participante tira desde su pantalla."
		if entry.get("cancelled", false): caption = "Demostración interrumpida · Sin ganador"
		if int(entry.resolved) >= 0 and elapsed >= 1.2:
			var a = entry.rolls[participants[0]].total
			var b = entry.rolls[participants[1]].total
			caption = "Empate amistoso" if a == b else data.actors[participants[0] if a > b else participants[1]].label + " gana la demostración"
	var caption_y := 526 if scene.id in ["persuasion", "investigation"] else 514
	_wrap(caption, caption_y, 23, 1080, Color("f5ead3"))
	_wrap(desc, 558, 18, 920, Color("d4ded7"))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _text(text: String, y: float, pixels: int, color: Color = Color("f1e4c6"), use_font: Font = null) -> void:
	var f: Font = font if use_font == null else use_font
	var x := (1280.0 - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x) * 0.5
	draw_string(f, Vector2(x + 1.5, y + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color(0.02, 0.05, 0.06, 0.85 * color.a))
	draw_string(f, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

func _text_titled(text: String, y: float, pixels: int, color: Color = Color("f1e4c6")) -> void:
	_text(text, y, pixels, color, title_font)

func _wrap(text: String, y: float, pixels: int, width: float, color: Color = Color("f1e4c6")) -> void:
	# Cache line breaks only. Positions and tint remain responsive to the current draw.
	var key := str(pixels, "/", width, "/", text)
	if not wrapped_lines.has(key):
		if wrapped_lines.size() >= 128: wrapped_lines.clear()
		var lines := PackedStringArray()
		var line := ""
		for word in text.split(" "):
			if font.get_string_size(line + word, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > width:
				lines.append(line.strip_edges())
				line = ""
			line += word + " "
		lines.append(line.strip_edges())
		wrapped_lines[key] = lines
	for line in wrapped_lines[key]:
		_text(line, y, pixels, color)
		y += pixels * 1.35

func _running_floor(offset: Vector2, s: float, elapsed: float) -> void:
	draw_set_transform(offset, 0, Vector2.ONE * s)
	# Crop strictly below the teal horizon (y=584 in 1600x900 -> y=467.2 in 1280x720)
	# using only the grass-free middle stone strip (x=220..1380, w=1160) mirrored seamlessly.
	var scroll_time := clock if elapsed < 0.0 else minf(clock, clock - maxf(0.0, elapsed - 1.2) * 0.7)
	var tile_w := 928.0 # 1160 * 0.8
	var travel := fmod(maxf(0.0, scroll_time) * 140.0, tile_w * 2.0)
	var edge := 1280.0 if elapsed < 0.0 else lerpf(1280.0, 392.0, smoothstep(0.0, 1.55, elapsed))
	var global_fade := 1.0 - smoothstep(2.05, 2.55, maxf(0.0, elapsed))
	if global_fade <= 0.005: return
	var feather := 72.0 if elapsed >= 0.0 else 0.0
	var solid_edge := maxf(0.0, edge - feather)
	for i in range(-1, 4):
		var left := float(i) * tile_w - travel
		var right := left + tile_w
		if right <= 0.0 or left >= edge: continue
		var flip := (i % 2) != 0
		# Solid body up to solid_edge (truly mirrored via canvas transform X=-s on odd tiles for seamless C0 stone join)
		var body_r := minf(right, solid_edge)
		if body_r > left:
			var d_l := maxf(0.0, left)
			var d_w := body_r - d_l
			if d_w > 0.0:
				var src_w := d_w * 1.25
				if flip:
					var src_x := 1380.0 - (d_l - left) * 1.25 - src_w
					draw_set_transform(offset + Vector2(d_l + d_w, 0.0) * s, 0.0, Vector2(-s, s))
					draw_texture_rect_region(plates.floor, Rect2(0.0, 467.2, d_w, 252.8), Rect2(src_x, 584.0, src_w, 316.0), Color(1, 1, 1, global_fade), false)
					draw_set_transform(offset, 0.0, Vector2.ONE * s)
				else:
					var src_x := 220.0 + (d_l - left) * 1.25
					draw_texture_rect_region(plates.floor, Rect2(d_l, 467.2, d_w, 252.8), Rect2(src_x, 584.0, src_w, 316.0), Color(1, 1, 1, global_fade), false)
		# Soft alpha feather across [solid_edge .. edge] so no harsh cliff curtain appears over chasm
		if feather > 1.0 and right > solid_edge and left < edge:
			var f_start := maxf(left, solid_edge)
			var f_end := minf(right, edge)
			var slices := 12
			var sw := (f_end - f_start) / float(slices)
			if sw > 0.2:
				for k in range(slices):
					var sl := f_start + float(k) * sw
					var alpha_k := global_fade * (1.0 - (float(k) + 0.5) / float(slices))
					var src_w := sw * 1.25
					if flip:
						var src_x := 1380.0 - (sl - left) * 1.25 - src_w
						draw_set_transform(offset + Vector2(sl + sw + 0.3, 0.0) * s, 0.0, Vector2(-s, s))
						draw_texture_rect_region(plates.floor, Rect2(0.0, 467.2, sw + 0.3, 252.8), Rect2(src_x, 584.0, src_w, 316.0), Color(1, 1, 1, alpha_k), false)
						draw_set_transform(offset, 0.0, Vector2.ONE * s)
					else:
						var src_x := 220.0 + (sl - left) * 1.25
						draw_texture_rect_region(plates.floor, Rect2(sl, 467.2, sw + 0.3, 252.8), Rect2(src_x, 584.0, src_w, 316.0), Color(1, 1, 1, alpha_k), false)

static func bandit_escape_frame(at: float) -> int:
	# The v5 escape row depicts another man. Keep the hooded bandit's own poses.
	return 14 if at < 0.35 else 15

static func prop_position(prop: Dictionary, motion: Dictionary) -> Vector2:
	var elevated = prop.art in ["crystal", "owl", "notes", "smoke", "spores", "fall-mist", "laughter", "sound", "spring", "loose-pages", "symbol-match", "rope"] or str(prop.art).begins_with("tracks-")
	# The plate's stone begins at the horizon behind the figures. Allow room
	# inside it for the farther feet of the furniture's painted perspective.
	var floor_y := 220.0 if prop.art == "table" else 216.0 if prop.art == "mechanism" else clampf(float(prop.get("y", 202.0)), 200.0, 206.0) if prop.art in ["bush", "plant-broad", "plant-narrow"] else 202.0
	return Vector2(prop.x + motion.x, (prop.y if elevated else floor_y) + motion.y)

static func horse_pose(hero: String, state: String, at: float, seconds: float) -> int:
	# Keep the muzzle still at the hand. The nudge has one downstroke and one recovery.
	var contact := 1 if hero == "mike" else 3
	if state in ["ambient", "roll", "prepare"]:
		# Graze, pause, then look up before the approach.
		var step := int(seconds * 8.0) % 40
		return clampi(mini(step - 5, 28 - step), 0, 7) if state == "ambient" else 0
	if state == "settledFailure": return 0
	if state == "settledSuccess": return contact
	if state == "failure" and at >= 0.52:
		if at < 0.60: return contact + 1
		return roundi(lerpf(contact + 1, 0, smoothstep(0.60, 0.83, at)))
	return roundi(lerpf(0, contact, smoothstep(0.22, 0.51, at)))

func _draw_prop(prop: Dictionary, motion: Dictionary, character: String) -> void:
	if motion.opacity < 0.001: return
	var art = str(prop.art)
	var floating = art in ["crystal", "owl", "notes", "smoke", "spores", "fall-mist", "laughter", "sound", "spring", "loose-pages", "symbol-match"]
	var pos: Vector2 = prop_position(prop, motion)
	if scene.id == "insight" and art == "traveler":
		pos.y = INSIGHT_FLOOR_Y + float(motion.y)
	if art == "crystal" and success and phase not in ["ambient", "roll", "prepare"]:
		_transform(Vector2(pos.x, 202), 0, Vector2(1, 0.16))
		for i in range(10, 0, -1): draw_circle(Vector2.ZERO, i * 8, Color(1, 0.8, 0.4, 0.014 * float(motion.cue)))
	var visitor_moving := false
	if art == "owl":
		art = session.entry.variant
		floating = art == "owl"
		if art != "owl":
			# Start terrestrial visitors directly at the bush when they emerge instead of teleporting mid-road.
			if success:
				var peek_p := clampf((progress - 0.33) / 0.67, 0.0, 1.0)
				pos = Vector2(float(prop.x) + 74.0 * smoothstep(0.0, 0.72, peek_p), 202.0)
				visitor_moving = peek_p > 0.02 and peek_p < 0.72 and not phase.begins_with("settled")
			else:
				var run_p := clampf((progress - 0.31) / 0.69, 0.0, 1.0)
				pos = Vector2(float(prop.x) + 320.0 * run_p, 202.0)
				visitor_moving = run_p > 0.01 and not phase.begins_with("settled")
	if not floating and art not in ["rope", "horse", "audience"] and not art.begins_with("tracks-"):
		var furniture = art in ["table", "mechanism"]
		var width := 43.0 if furniture else (12.0 if art == "pebble" else 35.0)
		var shadow_pos := Vector2(pos.x + 8, pos.y - 5) if furniture else Vector2(pos.x, pos.y)
		_shadow(shadow_pos, width * motion.scale, motion.opacity * (1.45 if furniture else 1.0))
	# Applause frames face right; the audience stands to the musician's right.
	var facing = -motion.facing if art == "audience" and success and phase not in ["ambient", "roll", "prepare"] else motion.facing
	var prop_tilt := float(motion.tilt)
	var prop_pos := pos
	if art == "bandit" and phase not in ["ambient", "roll", "prepare"] and success and progress >= 0.35:
		# Give the fleeing hooded bandit a crisp energetic stride bounce & forward lean.
		prop_pos.y -= absf(sin(clock * 14.0)) * 4.2
		prop_tilt += 0.07
	_transform(prop_pos, prop_tilt, Vector2(facing, 1) * motion.scale)
	var tint: Color = Color(1, 1, 1, float(motion.opacity))
	if art == "audience" and not success and phase not in ["ambient", "roll", "prepare"] and prop_pos.x > 560.0:
		tint.a *= clampf(1.0 - (prop_pos.x - 560.0) / 80.0, 0.0, 1.0)
	var cycle = int(clock * 8.0) % 4
	var cue = float(motion.cue)
	var resolved = phase not in ["ambient", "roll", "prepare"]
	var row = {"guard": 0, "sleepy-guard": 0, "merchant": 1, "bandit": 2, "traveler": 3, "patient": 4, "audience": 5}.get(art, -1)
	if row >= 0:
		var group = "people"
		var order: Array = [0, 1, 0, 1]
		var index = int(row) * 6 + order[cycle]
		if art == "merchant": order = [2, 3, 4, 3] if cue > 0.5 else [5, 5, 5, 5] if cue < -0.4 else order
		if art == "guard" and resolved and not success and progress >= 0.83:
			order = [4,4,4,4]
			_transform(prop_pos, 0, Vector2(-1, 1))
		if art == "bandit" and cue < -0.3: order = [4, 5, 4, 5]
		if art == "guard" and cue > 0.4: order = [2, 3, 2, 3]
		index = int(row) * 6 + order[cycle]
		var extended_row: int = -1
		var column: int = 0
		if art == "guard" and resolved and not success and progress < 0.83:
			extended_row = 0
			column = mini(1, int(progress / 0.19)) if progress < 0.38 else 2 + int(clock * 8.0) % 6
		if art == "bandit" and resolved and success:
			index = bandit_escape_frame(progress)
		if art == "audience" and resolved:
			extended_row = 2 if success else 5
			column = int(clock * 8.0) % 8
		if art == "traveler" and scene.id == "insight":
			extended_row = 3
			column = (3 if progress < 0.4 else 4 if progress < 0.7 else 5) if success and resolved else (2 if progress < 0.45 else 6 if progress < 0.75 else 7) if resolved else [0, 1, 2, 3][cycle]
		if art == "sleepy-guard":
			extended_row = 4
			column = (0 if progress < 0.42 else 4 if progress < 0.6 else 5 if progress < 0.8 else 7) if resolved and not success else cycle % 2
		var ref: float = float(data.groups.people.referenceHeight)
		if extended_row >= 0:
			group = "npcs"
			index = extended_row * 8 + column
			ref = float(data.groups.npcs.rowHeights[extended_row])
		elif art == "audience": ref = float(data.frames[int(data.groups.people.frames[30])].height)
		var fid := int(data.groups[group].frames[index])
		var sc_prop: float = (110.0 if art == "audience" else 82.0 if art == "patient" else 108.0) / ref
		if art == "audience":
			var apose := Transform2D(prop_tilt, Vector2(facing, 1) * motion.scale, 0.0, prop_pos)
			if not _contact_shadows(fid, apose, sc_prop, tint.a):
				_shadow(Vector2(prop_pos.x, 202), 61.0 * motion.scale, tint.a)
			_transform(prop_pos, prop_tilt, Vector2(facing, 1) * motion.scale)
		last_debug_info.props.append("%s:#%d" % [art, fid])
		_frame(fid, sc_prop, false, tint)
		return
	if data.actors.has(art):
		var guest_role = "idle" if phase.begins_with("settled") or (success and not visitor_moving) else ("walk" if success else "run")
		_actor(art, pos, motion.merged({"x": 0.0, "y": 0.0}, true), data.actors[art].guest[guest_role])
		return
	if art in ["goblin", "kobold", "mouse"]:
		var r = ["goblin", "kobold", "mouse"].find(art)
		var c_idx := 2 + int(clock * (10.0 if not success else 8.0)) % 6 if (resolved and (not success or visitor_moving)) else 1
		var fid := int(data.groups.creatures.frames[r * 8 + c_idx])
		last_debug_info.props.append("%s:#%d" % [art, fid])
		_frame(fid, (20.0 if art == "mouse" else 64.0) / float(data.groups.creatures.rowHeights[r]), false, tint)
		return
	if art == "horse":
		var id := int(data.groups.horse.frames[horse_pose(character, phase, progress, clock)])
		var scale := (147.0 if character == "mike" else 154.0) / float(data.groups.horse.referenceHeight)
		var sprite_size := Vector2(facing, 1) * float(motion.scale)
		var pose := Transform2D(float(motion.tilt), sprite_size, 0.0, pos)
		if not _contact_shadows(id, pose, scale, motion.opacity):
			_shadow(Vector2(pos.x, 202), 35 * motion.scale, motion.opacity)
		_transform(pos, motion.tilt, sprite_size)
		last_debug_info.props.append("horse:#%d" % id)
		_frame(id, scale, false, tint)
		return
	var environment = {"crystal": [0, 64], "table": [1, 96], "bush": [2, 89], "pebble": [3, 22], "sign": [4, 49], "heraldry": [5, 64]}
	if environment.has(art):
		var config = environment[art]
		var fid := int(data.groups.environment.frames[int(config[0])])
		var f = data.frames[fid]
		if art == "crystal" and success and resolved:
			for i in range(12, 0, -1): draw_circle(Vector2.ZERO, i * 6, Color(1, 0.8, 0.4, 0.015 * cue))
			tint = Color(1.0 + cue * 0.8, 1.0 + cue * 0.7, 1.0 + cue * 0.4, motion.opacity)
		if art == "heraldry":
			_transform(pos, motion.tilt, Vector2(-1, 1) * float(motion.scale))
			if success and resolved and cue > 0.45:
				for i in range(8, 0, -1): draw_circle(Vector2(0, -34), i * 5.0, Color(1.0, 0.86, 0.48, 0.018 * cue))
				tint = Color(1.0 + cue * 0.18, 1.0 + cue * 0.15, 1.0 + cue * 0.06, motion.opacity)
		if art == "bush":
			# Gentle horizontal foliage sway keeping roots planted flat on the ground.
			var sway := sin(clock * 2.4) * (0.018 + maxf(0.0, cue) * 0.045)
			var shear := Transform2D(Vector2(float(motion.facing) * float(motion.scale), 0.0), Vector2(sway, float(motion.scale)), pos)
			current = base * shear
			draw_set_transform_matrix(current)
		last_debug_info.props.append("%s:#%d" % [art, fid])
		_frame(fid, float(config[1]) / float(f.width), art == "crystal", tint)
	elif art.begins_with("tracks-"):
		var tidx := 0 if art == "tracks-boar" else 1
		var fid := int(data.groups.tracks.frames[tidx])
		var f = data.frames[fid]
		var scale = 132.0 / float(f.width)
		var target_h := 34.0
		var track_tint := tint
		if art == "tracks-boar" and cue > 0.35:
			track_tint = Color(1.0 + cue * 0.25, 1.0 + cue * 0.18, 1.0 + cue * 0.05, motion.opacity)
		_transform(Vector2(pos.x, 197.0), 0.0, Vector2(1.0, target_h / maxf(1.0, float(f.height) * scale)))
		last_debug_info.props.append("%s:#%d" % [art, fid])
		_frame(fid, scale, true, track_tint)
	elif art == "mechanism":
		var midx := 9 if cue < 0 else 8 + mini(3, int(cue * 3.99))
		var fid := int(data.groups.environment.frames[midx])
		last_debug_info.props.append("mechanism:#%d" % fid)
		if cue > 0.72:
			for i in range(8, 0, -1): draw_circle(Vector2(0, -34), i * 5.0, Color(1.0, 0.84, 0.42, 0.016 * cue))
		_frame(fid, 96.0 / float(data.frames[int(data.groups.environment.frames[8])].width), false, tint)
	elif art == "owl":
		var oidx: int = 13 + int([0, 1, 2, 1][int(clock * 9) % 4]) if cue > 0.6 else 12
		var fid := int(data.groups.environment.frames[oidx])
		last_debug_info.props.append("owl:#%d" % fid)
		_frame(fid, 28.0 / float(data.frames[int(data.groups.environment.frames[12])].height), false, tint)
	elif art in ["plant-broad", "plant-narrow", "altar"]:
		var index = 8 if art == "plant-broad" else 9 if art == "plant-narrow" else 10
		var fid := int(data.groups.objects.frames[index])
		var f = data.frames[fid]
		if art != "altar":
			var sway := sin(clock * 2.4 + pos.x * 0.05) * (0.028 + maxf(0.0, cue) * 0.08)
			current = base * Transform2D(Vector2(float(motion.scale), 0.0), Vector2(sway, float(motion.scale)), pos)
			draw_set_transform_matrix(current)
		else:
			_transform(pos, 0.0, Vector2.ONE * float(motion.scale))
		last_debug_info.props.append("%s:#%d" % [art, fid])
		_frame(fid, (47.0 if index == 8 else 38.0 if index == 9 else 90.0) / float(f.width), false, tint)
	elif art == "rope":
		_draw_styled_rope(137.0, 33.0)
	elif art == "laughter":
		var ly := sin(clock * 7.5) * 2.5
		draw_string(bold_font, Vector2(-41, ly + 1.5), "¡Ja, ja, ja!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.05, 0.07, 0.08, 0.85 * motion.opacity))
		draw_string(bold_font, Vector2(-42, ly), "¡Ja, ja, ja!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.83, 0.56, motion.opacity))
	elif art == "notes":
		var n_count := 3 if cue > 0.35 else 1
		for i in range(n_count):
			var npos := Vector2(i * 19.0, -i * 7.5 + sin(clock * 4.2 + i) * 3.8)
			_draw_musical_note(npos, 1.0 if cue >= 0.0 else 0.88, float(motion.opacity), (i % 2 == 1) and cue > 0.35)
	elif art in ["smoke", "spores", "fall-mist"]:
		var col_base := Color(0.56, 0.55, 0.66)
		if art == "spores": col_base = Color(0.75, 0.52, 0.90)
		elif art == "fall-mist": col_base = Color(0.76, 0.68, 0.54) if prop.id == "chase-dust" else Color(0.42, 0.65, 0.70)
		for i in range(12):
			var center = Vector2(sin(clock * 0.9 + i * 2.1) * (10 + i * 1.2), -i * 3.2 + cos(clock + i) * 3.0)
			var r := 9.0 + i * 1.1
			draw_texture_rect(haze, Rect2(center - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(col_base, float(motion.opacity) * 0.31))
		if art == "spores":
			for m in range(10):
				var mp := Vector2(sin(clock * 1.8 + m * 1.7) * (14.0 + m * 2.0), -6.0 - fmod(clock * 14.0 + m * 6.0, 38.0))
				draw_circle(mp, 1.7, Color(0.92, 0.76, 1.0, float(motion.opacity) * 0.78))
	elif art == "spring":
		# Use the actual painted 3D metal coil spring sprite from groups.objects[7] (#571)!
		var fid := int(data.groups.objects.frames[7])
		var f = data.frames[fid]
		last_debug_info.props.append("spring:#%d" % fid)
		_frame(fid, 40.0 / float(f.width), true, tint)
	elif art == "symbol-match":
		var pulse := 0.85 + sin(clock * 5.0) * 0.15
		for x in [-18.0, 26.0]:
			draw_circle(Vector2(x, 0), 17.0 * pulse, Color(0.96, 0.80, 0.42, 0.14 * float(motion.opacity)))
			draw_circle(Vector2(x, 0), 10.0 * pulse, Color(1.0, 0.88, 0.55, 0.22 * float(motion.opacity)))
			var outer := PackedVector2Array([Vector2(x, -11), Vector2(x + 9, 0), Vector2(x, 11), Vector2(x - 9, 0), Vector2(x, -11)])
			var inner := PackedVector2Array([Vector2(x, -6), Vector2(x + 5, 0), Vector2(x, 6), Vector2(x - 5, 0), Vector2(x, -6)])
			draw_colored_polygon(outer.slice(0, 4), Color(0.95, 0.78, 0.40, 0.28 * float(motion.opacity)))
			draw_polyline(outer, Color(0.98, 0.86, 0.56, 0.95 * float(motion.opacity)), 1.9, true)
			draw_polyline(inner, Color(1.0, 0.95, 0.78, 0.85 * float(motion.opacity)), 1.2, true)
		draw_line(Vector2(-6, 0), Vector2(14, 0), Color(0.96, 0.84, 0.52, 0.45 * float(motion.opacity) * pulse), 1.4, true)
	elif art == "loose-pages":
		# Curved/tilted parchment sheets with script lines and dark paper edge instead of solid squares.
		var count := 4 if character == "mike" else 2
		for i in range(count):
			var t := fmod(clock * 0.24 + float(i) * 0.25, 1.0)
			var px := 12.0 + float(i) * 14.0 + sin(clock * 2.2 + i * 1.4) * 7.5
			var py := -28.0 + t * 82.0
			var rot := sin(clock * 2.6 + i * 1.9) * 0.45
			var a := float(motion.opacity) * sin(t * PI)
			if a <= 0.02: continue
			_transform(pos + Vector2(px, py), rot, Vector2(1.0, 0.72 + absf(cos(clock * 2.4 + i)) * 0.28))
			var poly := PackedVector2Array([Vector2(-6, -8), Vector2(3.5, -8), Vector2(6, -5), Vector2(6, 8), Vector2(-6, 8)])
			draw_colored_polygon(poly, Color(0.95, 0.88, 0.72, a))
			var outline := poly.duplicate(); outline.append(poly[0])
			draw_polyline(outline, Color(0.28, 0.19, 0.11, a * 0.9), 1.15, true)
			draw_polyline(PackedVector2Array([Vector2(3.5, -8), Vector2(3.5, -5), Vector2(6, -5)]), Color(0.35, 0.24, 0.14, a * 0.85), 0.9, true)
			for ly in [-3.5, 0.0, 3.5]:
				draw_line(Vector2(-3.6, ly), Vector2(3.6, ly), Color(0.34, 0.23, 0.14, a * 0.82), 1.0, true)
		_transform(pos, motion.tilt, Vector2(facing, 1) * motion.scale)
	elif art == "sound":
		for i in range(3):
			var r := 7.0 + float(i) * 6.5 + fmod(clock * 10.0, 4.0)
			var a := float(motion.opacity) * (1.0 - float(i) * 0.24)
			draw_arc(Vector2.ZERO, r, -1.35, -0.25, 16, Color(0.12, 0.09, 0.05, a * 0.5), 3.0, true)
			draw_arc(Vector2.ZERO, r, -1.35, -0.25, 16, Color(0.95, 0.85, 0.62, a), 1.7, true)
