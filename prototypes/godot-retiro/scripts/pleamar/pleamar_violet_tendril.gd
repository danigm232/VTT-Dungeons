extends MeshInstance3D
## Short-lived extension of the leading arm. No collider, damage or extra rolls.
const SEGMENTS := 16
const SIDES := 8
var tube := ImmediateMesh.new()
var tendril_material := StandardMaterial3D.new()

func _init() -> void:
	name = "VioletTendril"
	mesh = tube
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tendril_material.vertex_color_use_as_albedo = true
	tendril_material.roughness = 0.39
	tendril_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tendril_material.emission_enabled = true
	tendril_material.emission = Color("5b1d49")
	hide()

func trace(start: Vector3, end: Vector3, amount: float, phase: float, hit: bool) -> void:
	tube.clear_surfaces()
	visible = amount > 0.01 and start.distance_squared_to(end) > 0.01
	if not visible: return
	var origin := to_local(start)
	var aim := to_local(end) - origin
	var axis := aim.normalized()
	var lateral := axis.cross(Vector3.UP).normalized()
	if lateral.is_zero_approx(): lateral = Vector3.RIGHT
	var previous := PackedVector3Array()
	var previous_normals := PackedVector3Array()
	tendril_material.emission_energy_multiplier = 0.35 + (0.65 if hit else 0.0)*amount
	tube.surface_begin(Mesh.PRIMITIVE_TRIANGLES,tendril_material)
	for i in SEGMENTS+1:
		var u := float(i)/SEGMENTS
		var curl := lateral*0.18*sin(u*TAU-phase*6.0)+Vector3.UP*0.14
		var center := origin + aim*(u*amount)+curl*sin(PI*u)*amount
		var radius := lerpf(0.062,0.038,u)*smoothstep(0.0,0.2,amount)
		if i == SEGMENTS: radius = 0.001
		var ring := PackedVector3Array()
		var normals := PackedVector3Array()
		for j in SIDES:
			var normal := lateral.rotated(axis,TAU*j/SIDES)
			ring.append(center + normal*radius)
			normals.append(normal)
		if i > 0:
			for j in SIDES:
				var k := (j+1)%SIDES
				_vertex(previous[j],previous_normals[j])
				_vertex(previous[k],previous_normals[k])
				_vertex(ring[j],normals[j])
				_vertex(ring[j],normals[j])
				_vertex(previous[k],previous_normals[k])
				_vertex(ring[k],normals[k])
		previous = ring
		previous_normals = normals
	tube.surface_end()

func _vertex(pos: Vector3, normal: Vector3) -> void:
	tube.surface_set_color(Color("6b3058").lerp(Color("d28cb4"),normal.y*0.5+0.5))
	tube.surface_set_normal(normal)
	tube.surface_add_vertex(pos)
