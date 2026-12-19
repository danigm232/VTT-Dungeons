extends Node3D
## Transient world effects. The resolved event is the only input.
const Targeting = preload("res://combat/action_targeting.gd")
var profiles: Dictionary
var soft: Texture2D
var materials: Dictionary = {}

func _ready() -> void:
	profiles = JSON.parse_string(FileAccess.get_file_as_string("res://combat/visual_profiles.json"))

func color_for(action: Dictionary) -> Color:
	var action_id := str(action.get("id", "")).trim_suffix("-exploration")
	if profiles.actionColors.has(action_id): return Color(profiles.actionColors[action_id])
	var projectile: Dictionary = profiles.projectiles.get(action.get("animationType", ""), {})
	if projectile.has("color"): return Color(projectile.color)
	return Color("ffc68b") if action.get("damageType", "") == "fuego" else Color("f2dfb8")

func _material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[color] = material
	return materials[color]

func _part(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = position
	part.material_override = _material(color)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

func _projectile(animation: String, color: Color, reduced: bool) -> Node3D:
	var profile: Dictionary = profiles.projectiles[animation]
	var length: float = profile.length
	var model := Node3D.new()
	model.name = "CombatProjectile_" + str(profile.shape)
	if profile.shape == "arrow":
		var shaft := BoxMesh.new()
		shaft.size = Vector3(.035, .035, length)
		_part(model, shaft, Vector3.ZERO, Color("a98456"))
		var point := PrismMesh.new()
		point.size = Vector3(.13, .19, .035)
		var head := Node3D.new()
		head.position.z = -length * .48
		head.rotation.x = -PI * .5
		model.add_child(head)
		_part(head, point, Vector3.ZERO, color)
		var feather := BoxMesh.new()
		feather.size = Vector3(.14, .035, .13)
		_part(model, feather, Vector3(0, 0, length * .42), color)
	elif profile.shape == "blade":
		var blade := PrismMesh.new()
		blade.size = Vector3(.16, .04, length)
		_part(model, blade, Vector3(0, 0, -.08), color)
		var grip := BoxMesh.new()
		grip.size = Vector3(.05, .06, .18)
		_part(model, grip, Vector3(0, 0, .13), Color("9a6840"))
	else:
		var core := SphereMesh.new()
		core.radius = .11 if profile.shape == "ember" else .065
		core.height = length
		core.radial_segments = 10
		core.rings = 5
		var inner := Node3D.new()
		inner.rotation.x = PI * .5
		model.add_child(inner)
		_part(inner, core, Vector3.ZERO, color)
		if not reduced:
			var trail := BoxMesh.new()
			trail.size = Vector3(.038, .038, length * 1.5)
			_part(model, trail, Vector3(0, 0, length * .75), color.darkened(.46))
	add_child(model)
	return model

func launch(action: Dictionary, start: Vector3, finish: Vector3, flight: float, reduced: bool, contact: Callable) -> void:
	var animation := str(action.get("animationType", ""))
	if not profiles.projectiles.has(animation) or start.distance_squared_to(finish) < .02 or reduced:
		contact.call()
		return
	var id := str(action.get("id","")).trim_suffix("-exploration")
	if id in ["ray-of-frost","magic-missile"]:
		_bolt(id,start,finish,flight)
		var pulse := create_tween()
		pulse.tween_interval(flight)
		pulse.tween_callback(contact)
		return
	var model := _projectile(animation, color_for(action), reduced)
	model.global_position = start
	var direction := (finish - start).normalized()
	model.look_at(finish, Vector3.RIGHT if absf(direction.dot(Vector3.UP)) > .98 else Vector3.UP)
	var tween := model.create_tween()
	tween.tween_property(model, "global_position", finish, flight)
	tween.tween_callback(contact)
	tween.tween_callback(model.queue_free)

# A single translucent mesh per effect, with a moving front and tapered tail.
# UV.x is distance along a stroke and UV.y is signed distance from its centre.
static var stroke_shader: Shader

func _stroke(surface: SurfaceTool, path: PackedVector3Array, width: float, color: Color) -> void:
	var eye := get_viewport().get_camera_3d()
	var normal := eye.global_basis.z if eye else Vector3(0, .6, .8)
	var previous := Vector3.ZERO
	for i in range(1,path.size()):
		var side := (path[mini(i+1,path.size()-1)]-path[i-1]).cross(normal).normalized()
		if i==1: previous = side
		for corner in [0,1,2,2,1,3]:
			var index: int = i-1+(corner>>1)
			var edge := -1.0 if corner%2==0 else 1.0
			surface.set_uv(Vector2(float(index)/(path.size()-1),edge))
			surface.set_color(color)
			surface.add_vertex(path[index]+(side if index==i else previous)*width*edge)
		previous = side

func _trace(surface: SurfaceTool, origin: Vector3, id: String, seconds: float, tail: float) -> void:
	if not stroke_shader:
		stroke_shader = Shader.new()
		stroke_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float tail = 0.5;
void fragment() {
	float age = (progress - UV.x) / tail;
	float wave = smoothstep(-0.09,0.0,age) * (1.0 - smoothstep(0.0,1.0,age));
	float edge = abs(UV.y);
	float core = 1.0 - smoothstep(0.02,0.34,edge);
	ALBEDO = mix(COLOR.rgb,vec3(1.0),core * 0.68);
	ALPHA = COLOR.a * wave * (core * 0.72 + pow(max(0.0,1.0-edge),2.0) * 0.68);
}"""
	var ink := ShaderMaterial.new()
	ink.shader = stroke_shader
	ink.set_shader_parameter("tail",tail)
	var stroke := MeshInstance3D.new()
	stroke.name = "Spell_"+id
	stroke.set_meta("spell",id)
	stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stroke.mesh = surface.commit()
	stroke.material_override = ink
	add_child(stroke)
	stroke.global_position = origin
	var tween := stroke.create_tween()
	tween.tween_method(func(t): ink.set_shader_parameter("progress",t),0.0,1.0+tail,seconds*(1.0+tail))
	tween.tween_callback(stroke.queue_free)

func _bolt(id: String, start: Vector3, finish: Vector3, flight: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var delta := finish-start
	var side := delta.cross(Vector3.UP).normalized()
	var up := side.cross(delta).normalized()
	var ice := id=="ray-of-frost"
	var strength := minf(1.0,delta.length()/4.0)
	for strand in 3:
		var path := PackedVector3Array()
		for i in 41:
			var t := i/40.0
			var wave := sin(PI*t)*strength
			var p := delta*t
			if not ice: p += (up*.72+side*.36)*wave
			if strand:
				var phase := (TAU*t*(4.0 if ice else 2.0))+strand*PI
				p += (up*cos(phase)+side*sin(phase))*wave*(.091 if ice else .22)
			path.append(p)
		var tint := Color("40cfff") if ice else Color("7d41ff")
		_stroke(mesh,path,.065 if strand else .165 if ice else .22,tint if strand or ice else Color("cf65ff"))
	_trace(mesh,start,id,flight,1.05 if ice else .38)

func spell_impact(action: Dictionary, feet: Vector3, center: Vector3, reduced: bool) -> void:
	if reduced: return
	var id := str(action.get("id","")).trim_suffix("-exploration")
	if id not in ["sacred-flame","healing-word","ray-of-frost","magic-missile"]: return
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heal := id=="healing-word"
	if heal or id=="sacred-flame":
		# Braided rising ribbons for healing, a converging shaft and corona for radiance.
		for j in (3 if heal else 9):
			var path := PackedVector3Array()
			for i in 33:
				var t := i/32.0
				var angle := TAU*(j/3.0+t*.85) if heal else TAU*j/8.0+.45*t
				var radius := (.34+.21*sin(PI*t)) if heal else (.18+.34*t) if j else 0.0
				var y := .1+t*1.95 if heal else .12+3.0*(1-t)
				path.append(Vector3(cos(angle)*radius,y,sin(angle)*radius))
			var tint := Color("65ffd2") if heal else Color("ffac34") if j else Color("fff3b7")
			_stroke(mesh,path,.104 if heal else .069 if j else .42,tint)
		_trace(mesh,feet,id,.52 if heal else .22,.64 if heal else 1.42)
	else:
		var ice := id=="ray-of-frost"
		var count := 6 if ice else 10
		for i in count:
			var angle := TAU*i/count
			var axis := Vector3(cos(angle),sin(angle),0)
			var camera := get_viewport().get_camera_3d()
			if camera: axis = camera.global_basis*axis
			var tint := Color("60dfff") if ice else Color("d498ff")
			_stroke(mesh,[axis*.08,axis*(.88 if ice or i%2 else .56)],.092,tint)
			if ice:
				for sign_dir in [-1,1]:
					var normal := camera.global_basis.z if camera else Vector3.BACK
					_stroke(mesh,[axis*.45,axis*.65+axis.cross(normal)*.19*sign_dir],.062,tint)
		_trace(mesh,center,id,.17,1.16)

func has_projectile(animation: String) -> bool:
	return profiles.projectiles.has(animation)

func flash(point: Vector3, color: Color, diameter: float, reduced: bool, cue_name: String) -> void:
	var glow := Sprite3D.new()
	glow.name = cue_name
	glow.texture = soft
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = diameter / float(soft.get_width())
	glow.modulate = Color(color, .80)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	glow.global_position = point
	var tween := glow.create_tween().set_parallel()
	if not reduced: tween.tween_property(glow, "scale", Vector3.ONE * 1.4, .32)
	tween.tween_property(glow, "modulate:a", 0.0, .36)
	tween.chain().tween_callback(glow.queue_free)

func area(action: Dictionary, body: Node3D, point: Vector3, reduced: bool) -> void:
	var action_id := str(action.get("id", ""))
	if action_id not in ["burning-hands", "harpy-song", "detect-magic"]: return
	var frame := body.get_parent() as Node3D
	var origin := frame.to_local(body.global_position)
	var local_point := frame.to_local(point)
	var footprint := Targeting.footprint(action, origin, local_point)
	if footprint.size() < 3: return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color := color_for(action)
	var visible_radius := 2.3 if action_id == "harpy-song" else 2.9
	var height := .24 if action_id == "burning-hands" else .09
	for index in range(footprint.size()):
		var a := footprint[index]
		var b := footprint[(index + 1) % footprint.size()]
		if action_id == "burning-hands":
			_add_triangle(surface, origin, a, b, Color(color, .24), Color(color, .10), height)
		else:
			a = origin + (a - origin).normalized() * visible_radius
			b = origin + (b - origin).normalized() * visible_radius
			var inner_a := origin.lerp(a, .87)
			var inner_b := origin.lerp(b, .87)
			_add_triangle(surface, inner_a, a, b, Color(color, .45), Color(color, .10), height)
			_add_triangle(surface, inner_a, b, inner_b, Color(color, .45), Color(color, .20), height)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.name = "CombatArea_" + action_id
	mesh.mesh = surface.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_transform = frame.global_transform
	var tween := mesh.create_tween()
	var initial := material.albedo_color
	tween.tween_property(material, "albedo_color", Color(initial, 0), .35 if reduced else .65)
	tween.tween_callback(mesh.queue_free)

func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, near_color: Color, edge_color: Color, height: float) -> void:
	surface.set_color(near_color)
	surface.add_vertex(a + Vector3.UP * height)
	surface.set_color(edge_color)
	surface.add_vertex(b + Vector3.UP * height)
	surface.add_vertex(c + Vector3.UP * height)
