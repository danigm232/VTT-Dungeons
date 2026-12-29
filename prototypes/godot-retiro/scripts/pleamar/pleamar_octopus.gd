extends Node3D
## Presentación de B1. Las acciones nunca resuelven daño, movimiento táctico ni condiciones.
signal strike_contact(side: int)
signal hero_contact(hero: Node3D, avoided: bool)
const Coast = preload("res://scripts/pleamar/pleamar_structure.gd")
var defender: Node3D
var hero_move := ""
var arm_origin := Vector3.ZERO
var defender_start := Vector3.ZERO
var original_offset := Vector2.ZERO
var original_facing := ""
var incoming_facing := ""
var return_to_stalk := false
var _on_contact := Callable()
var contact_target := Vector3.INF
const AUDIO := "res://assets/audio/pleamar-octopus/"
const FRONT_YAW := -22.0
const BEARINGS := [0.0, 30.0, 60.0, 90.0, 135.0, 180.0, 225.0, 270.0, 300.0, 330.0]
const VIEWS := ["wide", "quarter", "flank", "profile", "aft", "back", "aft", "profile", "flank", "quarter"]
var bearing_index := -1
const FRAME_TIMES := [0.0, 0.12, 0.23, 0.34, 0.47, 0.68, 0.76, 0.85, 1.02, 1.20]
const SHOTS := {
	"front": Vector3(8.7, 26, -22),
	"side": Vector3(9.2, 39, 68),
	"rear": Vector3(9.6, 42, 158),
	"high": Vector3(8.7, 51, -22),
}
var actor: Dictionary
var builder: Node
var sprite: Sprite3D
var foam: MeshInstance3D
var spray: CPUParticles3D
var sounds: Dictionary = {}
var state := "hidden"
var clock := 0.0
var routine_in := 14.0
var routines := true
var side := 1
var repeat_hit := false
var paired := false
var ocean: ShaderMaterial
var wave := Vector4.ZERO
var shelves := PackedVector3Array()
var spores: CPUParticles3D
var glow: OmniLight3D
var reaction_at := -1.0
var from_cover := false
var previous_step := -1
var rng := RandomNumberGenerator.new()
const DEEP := ["stalk", "rake", "trap"]
var arms: Array[Sprite3D] = []
var tips := PackedVector4Array()
var arm_clip: Dictionary
var swim_time := 0.0
var depth_weight := 0.0
var attack_axis := Vector3.RIGHT

func setup(host: Node, entry: Dictionary) -> void:
	builder = host
	actor = entry
	sprite = actor.sprite
	foam = actor.node.get_node("Waterline")
	spray = CPUParticles3D.new()
	spray.name = "Spray"
	spray.emitting = false
	spray.one_shot = true
	spray.amount = 56
	spray.explosiveness = 0.94
	spray.lifetime = 0.88
	spray.direction = Vector3.UP
	spray.spread = 62.0
	spray.gravity = Vector3.DOWN * 11.5
	spray.initial_velocity_min = 2.2
	spray.initial_velocity_max = 5.9
	spray.scale_amount_min = 0.4
	spray.scale_amount_max = 1.2
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spray.emission_sphere_radius = 0.32
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bead := SphereMesh.new()
	bead.radius = 0.038
	bead.height = 0.14
	bead.radial_segments = 6
	bead.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.65, 0.95, 1.0)
	bead.material = mat
	spray.mesh = bead
	add_child(spray)
	var scene := host.get_parent()
	var cave := scene.get_node_or_null("PleamarCaveBuilder")
	if cave:
		ocean = cave.get("mat_ocean_water")
	var art := scene.get_node_or_null("PleamarPhase2ArtBuilder")
	if art:
		shelves = art.get("b1_shelf_centers")
	spores = spray.duplicate() as CPUParticles3D
	spores.name = "WallSpores"
	spores.amount = 32
	spores.initial_velocity_min = 0.6
	spores.initial_velocity_max = 2.4
	spores.gravity = Vector3.DOWN * 1.8
	spores.lifetime = 1.3
	spores.mesh = bead.duplicate()
	var spore_mat := mat.duplicate() as StandardMaterial3D
	spore_mat.albedo_color = Color(1.0, 0.55, 0.91)
	spores.mesh.material = spore_mat
	add_child(spores)
	glow = OmniLight3D.new()
	glow.light_color = Color(0.55, 0.88, 1.0)
	glow.omni_range = 3.8
	glow.light_energy = 0.0
	glow.visible = false
	add_child(glow)
	for cue in ["rise", "whip", "impact", "dive"]:
		var path := AUDIO + str(cue) + ".wav"
		if not FileAccess.file_exists(path):
			continue
		var sound := AudioStreamPlayer.new()
		sound.name = "Octopus_" + str(cue)
		sound.stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
		sound.volume_db = -6.0 if cue != "dive" else -10.0
		if AudioServer.get_bus_index("SFX") >= 0:
			sound.bus = "SFX"
		add_child(sound)
		sounds[cue] = sound
	set_process(false)

func _in_water() -> bool:
	return actor.node.position.y <= float(builder.get("_sea_level_y")) + 0.05

func _cue(key: String) -> void:
	if key in ["rise", "dive"] and not _in_water():
		return
	if not is_visible_in_tree() or not sounds.has(key):
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.is_position_in_frustum(sprite.global_position + Vector3.UP):
		sounds[key].play()

func _burst(offset: float, impact := false, source := Vector3.INF) -> void:
	if not _in_water():
		return
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	spray.position = (source if source.is_finite() else sprite.position + right * offset) + Vector3.UP * 0.16
	spray.restart()
	spray.emitting = true
	var hit := spray.global_position
	wave = Vector4(hit.x, hit.z, 0.0, 1.0 if impact else 0.48)
	if ocean:
		ocean.set_shader_parameter("b1_impact", wave)
	glow.hide()
	reaction_at = -1.0
	if not impact or shelves.is_empty():
		return
	# La onda llega al hongo real más cercano por encima de la marea.
	var nearest := 6.4
	for point in shelves:
		var distance := point.distance_to(hit)
		if point.y > global_position.y + 0.035 and distance < nearest:
			nearest = distance
			glow.global_position = point
			reaction_at = distance / 3.8

func _water_step(delta: float) -> void:
	if wave.w == 0.0:
		return
	wave.z += delta
	if reaction_at >= 0.0 and wave.z >= reaction_at:
		if not glow.visible:
			glow.show()
			spores.global_position = glow.global_position
			spores.restart()
			spores.emitting = true
		glow.light_energy = 4.0 * (1.0 - smoothstep(reaction_at, reaction_at + 0.6, wave.z))
	if wave.z >= maxf(1.5, reaction_at + 0.6):
		wave = Vector4.ZERO
		glow.hide()
		reaction_at = -1.0
	if ocean:
		ocean.set_shader_parameter("b1_impact", wave)

func reveal(active: bool, submerged := false) -> void:
	_clear_depth()
	_on_contact = Callable()
	_reset_target()
	repeat_hit = false
	from_cover = submerged
	sprite.visible = not submerged
	foam.visible = not submerged
	glow.hide()
	reaction_at = -1.0
	wave = Vector4.ZERO
	if ocean:
		ocean.set_shader_parameter("b1_impact", wave)
	set_process(active)
	if submerged and active:
		_start("submerged")
		return
	if active:
		_start("rise")
		sprite.flip_h = false
		_pose("wide")
		_draw(0, 0.04)
		_cue("rise")
		_burst(0.0)
	else:
		state = "hidden"
		sprite.region_enabled = false
		sprite.flip_h = false
		spray.emitting = false
		spores.emitting = false
		for sound in sounds.values():
			sound.stop()

func _start(action: String, effect := Callable()) -> void:
	if state in DEEP and action not in DEEP:
		_clear_depth()
	if action not in ["sink", "breach"]:
		_reset_target()
	_on_contact = effect
	clock = 0.0
	previous_step = -1
	state = action
	if action == "rest":
		routine_in = rng.randf_range(14.0, 32.0)

func _reset_target() -> void:
	if state == "duel":
		if is_instance_valid(defender):
			defender.sprite.offset = original_offset
			if defender.facing_dir == incoming_facing:
				defender.facing_dir = original_facing
		_clear_depth()
	defender = null
	hero_move = ""
	contact_target = Vector3.INF
	sprite.position = Vector3.ZERO
	foam.position = Vector3.ZERO

func _place_arm() -> void:
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	sprite.position = to_local(contact_target) - right * (side * 2.27)
	sprite.position.y = 0.0
	foam.position = sprite.position

func strike_from_water(direction: int, effect: Callable, target := Vector3.INF) -> bool:
	if not command("deep_left" if direction < 0 else "deep_right"):
		return false
	_on_contact = effect
	if target.is_finite():
		contact_target = target
		if state == "breach":
			_place_arm()
			_burst(0.0)
	return true

func _contact() -> void:
	var effect := _on_contact
	_on_contact = Callable()
	if effect.is_valid():
		effect.call()
	strike_contact.emit(side)

func command(action: String) -> bool:
	if state == "duel" and action != "rest":
		return false
	if action in ["orbit_left", "orbit_right"]:
		var scene := builder.get_parent()
		var cam := scene.get_node_or_null("TacticalCamera")
		if not cam:
			return false
		var focus: Vector3 = actor.node.global_position
		if contact_target.is_finite():
			focus = contact_target
		focus.y = builder.get("_sea_level_y") + 1.065
		var yaw: float = cam.get("target_yaw")
		var index := _nearest_view(yaw - FRONT_YAW, -1)
		var direction := 1 if action == "orbit_right" else -1
		var next := wrapi(index + direction, 0, BEARINGS.size())
		var centered := focus.distance_to(cam.get("target_focus")) < 0.35
		if not centered:
			scene.call("_set_manual_camera", focus, 9.2, 39.0, yaw, true, "b1")
		cam.set("target_yaw", wrapf(FRONT_YAW + BEARINGS[next], -180.0, 180.0))
		return true
	if action in SHOTS:
		var frame: Vector3 = SHOTS[action]
		var scene := builder.get_parent()
		var target: Vector3 = actor.node.global_position
		if contact_target.is_finite():
			target = contact_target
		target.y = builder.get("_sea_level_y") + 1.065
		scene.call("_set_manual_camera", target, frame.x, frame.y, frame.z, true, "b1")
		return true
	if state == "hidden" or not actor.node.visible:
		return false
	if action == "routine":
		routines = not routines
		return true
	if action == "rest":
		sprite.show()
		repeat_hit = false
		from_cover = false
		_start("rest")
		return true
	if state in ["strike", "dive", "breach", "sink", "recoil"]:
		return false
	if state in ["rake", "trap"]:
		return false
	if action in DEEP:
		if not _in_water() or not _prepare_arms():
			return false
		var cam := get_viewport().get_camera_3d()
		attack_axis = cam.global_basis.x if cam else Vector3.RIGHT
		if not from_cover:
			_cue("dive")
		_start(action)
		return true
	if state == "stalk" and action == "dive":
		builder.call("set_octopus_ambushed", false)
		return true
	if state == "stalk" and action in ["show", "left", "right", "double", "recoil"]:
		from_cover = false
		sprite.show()
	match action:
		"recoil":
			_start("recoil")
			_cue("impact")
			_burst(0.0)
		"deep_left", "deep_right", "pincer", "surge":
			paired = action == "surge"
			side = 0 if paired else (-1 if action == "deep_left" else 1)
			repeat_hit = action == "pincer"
			if from_cover:
				_start("breach")
				_burst(0.0)
			else:
				_start("sink")
				_cue("dive")
		"left", "right", "double":
			side = -1 if action == "left" else 1
			repeat_hit = action == "double"
			_start("strike")
		"show":
			_start("display")
			_cue("rise")
			_burst(0.0)
		"dive":
			_start("dive")
			_cue("dive")
		_:
			return false
	return true

func _nearest_view(angle: float, previous: int) -> int:
	# Margen de tres grados para que el sprite no oscile en las fronteras.
	var best := 0
	var distance := INF
	for i in BEARINGS.size():
		var error := absf(wrapf(angle - BEARINGS[i], -180.0, 180.0))
		if i == previous:
			error -= 3.0
		if error < distance:
			distance = error
			best = i
	return best

func _angle() -> String:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return "wide"
	var to_eye := cam.global_position - global_position
	var angle := rad_to_deg(atan2(to_eye.x, to_eye.z)) - FRONT_YAW
	bearing_index = _nearest_view(angle, bearing_index)
	sprite.flip_h = BEARINGS[bearing_index] > 180.0
	return VIEWS[bearing_index]

func _pose(key: String) -> void:
	if actor.pose == key:
		return
	sprite.region_enabled = false
	if builder.call("_switch_pose", actor, key):
		# La altura parcial se calibra solo para el plano frontal cortado en el agua.
		var size_m: float = actor.visual_height if key == "wide" else actor.height_m * 1.26
		# La silueta horizontal mide 1,5 veces su alto. Conservar su envergadura
		# sin agrandar el manto por el encuadre más bajo de la lámina lateral.
		if key == "profile":
			size_m = actor.height_m * 1.08
		builder.call("_fit_sprite", sprite, builder.call("_load_character_asset", actor.char_id, key), size_m)

func _draw(index: int, fraction: float) -> void:
	var tex: Texture2D = actor.frames[index % actor.frames.size()]
	if tex != sprite.texture:
		builder.call("_set_frame", sprite, tex)
	var h := float(tex.get_height())
	var w := float(tex.get_width())
	var bottom := h * float(builder.call("_load_character_asset", actor.char_id, actor.pose).pivot.y)
	# wide ya termina en la línea de agua. breach y surge solo contienen brazos.
	var wet := _in_water()
	var limit := bottom
	if wet and actor.pose not in ["wide", "breach", "surge"]:
		limit = floorf(bottom * 0.5)
	var visible_h := clampf(roundf(limit * fraction), 1.0, limit)
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, w, visible_h)
	sprite.offset = Vector2(0, visible_h * 0.5)
	foam.visible = wet and fraction > 0.08
	if foam.visible:
		_sync_contact(sprite, foam, 0.72 if actor.pose in ["breach","surge"] else 1.16)

func _sync_contact(part: Sprite3D, line: MeshInstance3D, mass: float) -> void:
	var tex := part.texture
	var meters := tex.get_size() * part.pixel_size
	var ratio := part.region_rect.size.y / tex.get_height()
	var sign_x := -1.0 if part.flip_h else 1.0
	var mat := line.material_override as ShaderMaterial
	# El ancla está sumergida. El agua escribe profundidad y su cresta sube 8,5 cm.
	var depth := maxf(0.0, float(builder.get("_sea_level_y")) - actor.node.position.y)
	line.position.y = depth + 0.10
	line.scale.x = meters.x + 0.68
	mat.set_shader_parameter("immersion", depth)
	mat.set_shader_parameter("skin", tex)
	mat.set_shader_parameter("cut", Vector4(meters.x,meters.y,ratio,sign_x))
	mat.set_shader_parameter("mass", mass)
	# Ajustar el relieve y la humedad a la fracción visible del dibujo.
	var skin := part.material_override as ShaderMaterial
	skin.set_shader_parameter("flip_sign",sign_x)
	skin.set_shader_parameter("silhouette",Vector4(0,0,1,ratio))

func _process(delta: float) -> void:
	if state in ["hidden", "submerged"]:
		return
	clock += delta
	_water_step(delta)
	if state == "duel":
		_duel_step(delta)
		return
	if state in DEEP:
		_swim(delta)
		return
	sprite.flip_h = false
	var key := _angle()
	var wet := _in_water()
	if not wet and key == "wide":
		key = "body"
	var fraction := 0.91 if wet else 1.0
	if state == "sink":
		_draw(0, 1.0 - smoothstep(0.0, 0.62, clock))
		if clock >= 0.62:
			_start("breach", _on_contact)
			if contact_target.is_finite():
				_place_arm()
			_burst(0.0)
		return
	if state == "breach":
		_underwater_attack()
		return
	if state == "recoil":
		_pose("recoil")
		sprite.flip_h = false
		var phase := clampf(clock / 1.25, 0.0, 1.0)
		var depth := 0.82 - 0.22 * sin(phase * PI)
		_draw(mini(9, floori(phase * 10.0)), depth)
		if phase >= 1.0:
			_start("rest")
		return
	if state == "strike":
		_pose("slam")
		sprite.flip_h = side < 0
		var step := 0
		while step < FRAME_TIMES.size() - 1 and clock >= FRAME_TIMES[step + 1]:
			step += 1
		if previous_step < 5 and step >= 5:
			_cue("whip")
		if previous_step < 6 and step >= 6:
			_cue("impact")
			_burst(float(side) * 0.98, true)
			_contact()
		previous_step = step
		_draw(step, 0.85 + 0.15 * smoothstep(0.0, 0.36, clock) - 0.15 * smoothstep(1.0, 1.35, clock))
		if clock >= 1.36:
			if repeat_hit:
				repeat_hit = false
				side *= -1
				_start("strike")
			else:
				_start("rest")
		return
	if state == "display":
		# Solo mostrar el cuerpo completo fuera del agua (not wet); en el canal permanece medio sumergido (5e058bc9)
		if not wet and key == "wide":
			key = "body"
			fraction = 1.0
		else:
			fraction = 0.94
		if clock >= 4.2:
			_start("rest")
	elif state == "rise":
		fraction *= smoothstep(0.0, 0.92, clock)
		if clock >= 0.92:
			_start("rest")
	elif state == "dive":
		fraction *= 1.0 - smoothstep(0.0, 1.12, clock)
		if clock >= 1.12:
			builder.call("set_octopus_ambushed", false)
			return
	elif state == "watch":
		# Baja casi hasta los ojos, espera y vuelve a tomar altura.
		fraction *= 1.0 - 0.53 * (smoothstep(0.0, 0.94, clock) - smoothstep(2.1, 3.5, clock))
		if clock >= 3.5:
			_start("rest")
	elif wet and routines and clock >= routine_in and is_visible_in_tree():
		if rng.randf() < 0.5:
			_start("display")
			_burst(0.0)
			_cue("rise")
		else:
			_start("watch")
	_pose(key)
	_draw(floori(clock * actor.fps), fraction)

func _prepare_arms() -> bool:
	if not arms.is_empty():
		return true
	arm_clip = builder.call("_load_character_asset", actor.char_id, "breach")
	if arm_clip.get("pose") != "breach" or arm_clip.frames.size() != 10:
		return false
	tips.resize(8)
	for i in 8:
		var arm := sprite.duplicate(0) as Sprite3D
		arm.name = "Tentacle%d" % (i+1)
		arm.hide()
		arm.material_override = sprite.material_override.duplicate()
		add_child(arm)
		var line := foam.duplicate(0) as MeshInstance3D
		line.material_override = foam.material_override.duplicate()
		line.position = Vector3.ZERO
		line.show()
		arm.add_child(line)
		builder.call("_fit_sprite", arm, arm_clip, 2.85 + 0.23 * (i % 3))
		arms.append(arm)
	return true

func _clear_depth() -> void:
	for arm in arms:
		arm.hide()
	if ocean and depth_weight > 0.0:
		ocean.set_shader_parameter("b1_mantle", Vector4.ZERO)
	depth_weight = 0.0
	swim_time = 0.0

func _tip(i: int, pos: Vector3, frame: int, height: float, flip: bool) -> void:
	var arm := arms[i]
	arm.visible = height > 0.01
	if not arm.visible:
		return
	var tex: Texture2D = arm_clip.frames[frame]
	if arm.texture != tex:
		builder.call("_set_frame", arm, tex)
	arm.position = pos
	arm.flip_h = flip
	var h := roundf(tex.get_height() * arm_clip.pivot.y * height)
	arm.region_enabled = true
	arm.region_rect = Rect2(0, 0, tex.get_width(), h)
	arm.offset = Vector2(0, h * 0.5)
	_sync_contact(arm, arm.get_node("Waterline"), 0.68)

func _swim(delta: float) -> void:
	if not _in_water():
		command("rest")
		return
	swim_time += delta
	var t := swim_time
	if not from_cover:
		_draw(0, 0.91 * (1.0 - smoothstep(0.0, 0.54, clock)))
		if clock >= 0.54:
			from_cover = true
	sprite.visible = not from_cover
	foam.visible = sprite.visible
	var attack := state != "stalk"
	var closing := smoothstep(0.0, 0.75, clock) if attack else 0.0
	var drift := Vector3(0.78*sin(t*0.91),0,0.54*sin(t*1.53)) * (1.0-closing)
	var center := global_position + drift
	depth_weight = smoothstep(0.0,0.65,t) * (0.89 + 0.1*sin(t*1.45))
	# Entre dos pasadas sólo quedan la silueta y el desplazamiento del agua.
	var surface := smoothstep(-0.74,0.04,sin(t*1.08-0.74))
	for i in 8:
		var phase := t*(0.78+0.053*i)+i*2.39
		var angle := TAU*i/8.0 + 0.22*sin(phase) + 0.27*sin(t*0.72)
		var ray := Vector3(cos(angle),0,sin(angle))*(2.15+0.48*sin(phase*1.36))
		var pulse := maxf(0.0, sin(phase))
		var lift := smoothstep(0.72,1.0,pulse)*smoothstep(0.45,1.6,t)*surface
		var frame := 1 if pulse < 0.94 else 2
		var flip := ray.dot(attack_axis) < 0.0
		var ripple := pulse * pulse * depth_weight
		if attack:
			lift = 0.0
			var trap := state == "trap"
			if i < (2 if trap else 3):
				var local := clock - (0.0 if trap else 0.52*i)
				var sign_x := float(1-2*i) if trap else float(i-1)
				var slot := attack_axis * sign_x * (1.49 if trap else 1.48)
				if trap:
					# Asomar dentro del canal, lejos de la roca en primer término.
					slot -= attack_axis.cross(Vector3.UP) * 0.42
				if not trap:
					slot += attack_axis.cross(Vector3.UP) * (0.58 if i == 1 else -0.42)
				ray = ray.lerp(slot, closing)
				flip = sign_x > 0.0 if trap else i == 2
				ripple = smoothstep(0.1,0.67,local)*(1.0-smoothstep(1.7,2.4,local))
				lift = smoothstep(0.55,0.82,local)*(1.0-smoothstep(1.88,2.18,local))
				frame = clampi(floori((local-0.65)*8.0),0,9)
		_tip(i, drift+ray, frame, lift, flip)
		tips[i] = Vector4(ray.x,ray.z,0.54*cos(phase),ripple)
	if ocean:
		ocean.set_shader_parameter("b1_arms", tips)
		ocean.set_shader_parameter("b1_mantle", Vector4(center.x,center.z,t,depth_weight))
	if attack:
		var count := 1 if state == "trap" else 3
		for i in count:
			var hit := 1.525 + 0.52*i
			if clock-delta < hit-0.20 and clock >= hit-0.20:
				_cue("whip")
			if previous_step < i and clock >= hit:
				previous_step = i
				side = 0 if count == 1 else i-1
				_cue("impact")
				var source := arms[0].position.lerp(arms[1].position, 0.5) if count == 1 else arms[i].position
				_burst(0.0, true, source)
				_contact()
		if clock >= 2.55 + 0.52*(count-1):
			_start("stalk")

func _available(hero: Node3D) -> bool:
	return is_instance_valid(hero) and hero.is_visible_in_tree() and not (
		hero.is_defeated or hero.is_prone or hero.is_sitting or hero.is_transitioning
		or hero.is_jumping or hero.aquatic.submerged or not hero.resting_on.is_empty()
		or not str(hero.get_meta("npc_condition_pose", "")).is_empty())

# La raíz debe quedar dentro del canal. La casilla de la víctima nunca cambia.
func _water_origin(pos: Vector3) -> Vector3:
	if Coast.get_zone_at(pos).get("id") != "b1":
		return Vector3.INF
	var sea := float(builder.get("_sea_level_y"))
	if pos.y > sea + 1.05:
		return Vector3.INF
	for angle in [0, -30, 30, -60, 60, -90, 90, -120, 120, -150, 150, 180]:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(FRONT_YAW + angle))
		var point := pos - ray * 1.73
		point.y = sea
		var cell := Coast.world_to_cell(point)
		var kind := Coast.get_cell_kind(cell.x, cell.y)
		if kind == Coast.CellKind.B1_CHANNEL or (kind == Coast.CellKind.TIDAL_WALKWAY and sea > Coast.ELEV_WALKWAY_SUBMERGED):
			return point
	return Vector3.INF

func can_target(hero: Node3D) -> bool:
	return state in ["hidden","rest","watch","display","stalk","submerged","rise"] and _available(hero) and _water_origin(hero.global_position).is_finite()

func attack_hero(hero: Node3D, move: String) -> bool:
	if move not in ["lash","double_lash","miss"] or not can_target(hero) or not _prepare_arms():
		return false
	var scene := builder.get_parent()
	if scene.vtt_ui.current_role != "dm" or not scene.party.has(hero):
		return false
	if state == "hidden":
		scene.interactables_controller.trigger_b1_octopus_ambush(true, true)
	return_to_stalk = state == "stalk"
	_start("duel")
	defender = hero
	hero_move = move
	defender_start = hero.global_position
	arm_origin = _water_origin(defender_start)
	original_offset = hero.sprite.offset
	original_facing = hero.facing_dir
	incoming_facing = preload("res://sprites/sprite_facing.gd").world_octant(arm_origin-defender_start)
	hero.facing_dir = incoming_facing
	contact_target = defender_start
	var axis := defender_start - arm_origin
	axis.y = 0.0
	var yaw := rad_to_deg(atan2(-axis.z,axis.x))
	side = 1
	if absf(wrapf(yaw-FRONT_YAW,-180.0,180.0)) > 90.0:
		side = -1
		yaw = wrapf(yaw+180.,-180.,180.)
	var focus := arm_origin + axis*0.56 + Vector3.UP*1.13
	scene.call("_set_manual_camera",focus,6.6,29.0,yaw,true,"b1")
	if not from_cover:
		_cue("dive")
	_burst(0.0,false,to_local(arm_origin))
	return true

func _finish_duel() -> void:
	if return_to_stalk:
		_start("stalk")
	elif from_cover:
		builder.call("set_octopus_ambushed",false)
	else:
		sprite.show()
		_start("rise")

func _duel_step(delta: float) -> void:
	if not _available(defender) or defender.global_position.distance_to(defender_start) > 0.65:
		_finish_duel()
		return
	if not from_cover and clock < 0.42:
		_draw(0,0.91*(1.0-smoothstep(0.0,0.42,clock)))
	else:
		sprite.hide()
		foam.hide()
	var count := 2 if hero_move == "double_lash" else 1
	var miss := hero_move == "miss"
	var root_pos := to_local(arm_origin)
	root_pos.y = 0.0
	var response := Vector2.ZERO
	for i in count:
		var t := clock - 0.87*i
		var origin := root_pos
		if i == 1:
			origin += (arm_origin-defender_start).normalized()*0.16
			origin.y = 0.0
		var frame := 0
		for at in [0.54,0.65,0.77,0.92,1.10,1.24,1.39,1.51,1.64]:
			if t >= at: frame += 1
		var lift := smoothstep(0.36,0.54,t)*(1.0-smoothstep(1.63,1.86,t))
		if miss:
			origin += (arm_origin-defender_start).normalized()*smoothstep(0.92,1.28,t)*0.82
			origin.y = 0.0
		_tip(i,origin,frame,lift,side<0)
		if t-delta < 0.42 and t >= 0.42:
			_cue("rise")
			_burst(0.0,false,origin)
		if t-delta < 1.03 and t >= 1.03:
			_cue("whip")
			if miss:
				defender.play_action_animation("dodge",0.58)
		var contact_time := 1.10 if defender.char_key == "wizard" and not miss else 1.24
		if previous_step < i and t >= contact_time:
			previous_step = i
			if not miss:
				var pose := "hit_physical" if defender.char_profile.clips.has("hit_physical") else "hit"
				defender.play_action_animation(pose,0.54)
				defender.hit_flash_timer = minf(defender.hit_flash_timer,0.075)
				_cue("impact")
			var splash := origin.lerp(to_local(defender_start),0.38 if miss else 0.73)
			splash.y = 0.0
			_burst(0.0,true,splash)
			hero_contact.emit(defender,miss)
		# Desplazamiento visual en metros. Ni la colisión ni la ficha se mueven.
		var age := t - (0.97 if miss else contact_time)
		var lean := smoothstep(0.,0.17 if miss else 0.105,age)*(1.-smoothstep(0.21,0.59,age))
		var reach := 0.48 if miss else (0.13 if defender.char_key == "cleric" else 0.25)
		response += Vector2(side*reach, -0.07 if miss else 0.045)*lean
	defender.sprite.offset = original_offset + response / maxf(defender.sprite.pixel_size,0.0001)
	if clock >= 2.26+0.87*(count-1):
		_finish_duel()

func _underwater_attack() -> void:
	if contact_target.is_finite():
		_place_arm()
	# Amago en el agua, extensión, latigazo, contacto, retirada. Nunca asoma la cabeza.
	var step := -1
	for t in [0.32, 0.42, 0.52, 0.63, 0.76, 0.97, 1.05, 1.12, 1.36, 1.48]:
		if clock >= t:
			step += 1
	sprite.visible = step >= 0 and clock < 1.66
	foam.visible = sprite.visible
	if previous_step < 0 and step >= 0:
		_cue("rise")
	if previous_step < 5 and step >= 5:
		_cue("whip")
	if previous_step < 7 and step >= 7:
		_cue("impact")
		_burst(side * 2.27, true)
		_contact()
	previous_step = step
	if sprite.visible:
		_pose("surge" if paired else "breach")
		sprite.flip_h = side < 0
		_draw(step, 1.0 - smoothstep(1.52, 1.66, clock))
	if clock >= 1.68 and repeat_hit:
		side *= -1
		repeat_hit = false
		_start("breach")
	elif clock >= 3.48 and from_cover:
		builder.call("set_octopus_ambushed", false)
	elif clock >= 2.7 and not from_cover:
		sprite.show()
		_start("rise")
		_cue("rise")

