extends Node3D
## Restos visuales de B1. No crean objetivos, bloqueos ni tiradas.
var action: Node3D
var host: Node
var water: ShaderMaterial
var blood := false
var piece: Sprite3D
var frames: Array
var start: Vector3
var end: Vector3
var elapsed := 0.0
var quiet := false
var floor_y := -100.0
var heading := 0.0

func setup(owner_action: Node3D, builder: Node, ocean: ShaderMaterial) -> void:
	action = owner_action
	host = builder
	water = ocean
	set_process(false)

func spill(at: Vector3, reduced: bool) -> void:
	if blood or not water: return
	blood = true
	var spread := func(progress: float):
		water.set_shader_parameter("b1_ichor",Vector4(at.x,at.z,0.42+2.32*progress,1.0-0.18*progress))
	if reduced:
		spread.call(1.0)
	else:
		spread.call(0.0)
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_method(spread,0.0,1.0,3.8)

func _landing(origin: Vector3, direction: Vector3) -> Vector3:
	var scene := host.get_parent()
	var sea := float(host.get("_sea_level_y"))
	var afloat := Vector3.INF
	for angle in [0.0,0.7,-0.7,1.45,-1.45,PI]:
		var ray := direction.rotated(Vector3.UP,angle)
		for distance in [2.4,1.8,1.25]:
			var q: Vector3 = origin+ray*distance
			q.y = scene.tactical_environment._query_pleamar_floor_y(q,sea)
			if q.y>sea and q.y<sea+1.25 and action._supported(q):
				var tangent := ray.cross(Vector3.UP)*0.58
				if action._supported(q+tangent) and action._supported(q-tangent):
					floor_y = q.y
					heading = atan2(ray.x,ray.z)
					return q
			elif not afloat.is_finite() and action._open_water(q,0.92):
				afloat = Vector3(q.x,sea,q.z)
				heading = atan2(ray.x,ray.z)
	if not afloat.is_finite(): afloat = Vector3(origin.x,sea,origin.z)
	return afloat

func detach(origin: Vector3, source: Vector3, reduced: bool, wound_side: Vector3) -> void:
	if is_instance_valid(piece): return
	var clip: Dictionary = host.call("_load_character_asset","sw-spore-octopus","sever")
	if clip.pose != "sever" or clip.frames.size()!=6: return
	frames = clip.frames
	quiet = reduced
	var direction := (source-origin).slide(Vector3.UP).normalized()
	if direction.is_zero_approx(): direction = Vector3.RIGHT
	end = _landing(origin,direction)
	start = origin + wound_side * 1.65
	start.y = float(host.get("_sea_level_y"))+0.46
	piece = Sprite3D.new()
	piece.name = "SeveredTentacle"
	piece.axis = Vector3.AXIS_Y
	piece.shaded = true
	piece.double_sided = true
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.pixel_size = 1.88/float(frames[0].get_width())
	add_child(piece)
	elapsed = 1.1 if quiet else 0.0
	_process(0.0)
	set_process(true)

func _process(delta: float) -> void:
	if not is_instance_valid(piece): return
	var before := elapsed
	elapsed += delta
	var sea := float(host.get("_sea_level_y"))
	var floating := sea > floor_y
	var bob := 0.0 if quiet or not floating else sin(elapsed*2.7)*0.025
	end.y = sea+0.115+bob if floating else floor_y+0.055
	var flight := minf(1.0,elapsed/0.55)
	piece.global_position = start.lerp(end,flight)+Vector3.UP*(3.4*flight*(1.0-flight))
	piece.rotation = Vector3((1.0-flight)*1.02,heading+(1.0-flight)*1.65,0.0)
	var frame := mini(5,floori(elapsed*5.0))
	if piece.texture != frames[frame]: piece.texture = frames[frame]
	if before<0.55 and elapsed>=0.55 and floating and not quiet and is_instance_valid(action) and action.is_visible_in_tree():
		action._burst(0.0,false,action.to_local(end))
