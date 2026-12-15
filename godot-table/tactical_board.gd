extends Node3D
## Batched world geometry, shared by every viewport. No screen-space targeting.
const Grid = preload("res://table/tactical_grid.gd")
const MOVE := Color("58b6e6")
const NORMAL := Color("68d5ac")
const LONG := Color("edab55")
const INVALID := Color("ef6d62")
const DANGER := Color("fa845d")
const ACTIVE := Color("ffe4a0")
var grid: Grid
var camera := Camera3D.new()
var paint := MeshInstance3D.new()
var time := 0.0
var yaw := -18.0
var pitch := 22.0
var zoom := 1.0
var center := Vector3(9,.65,6)
var overlay := StandardMaterial3D.new()
var surface := SurfaceTool.new()
var vertices := 0

func setup(g: Grid) -> void:
	grid = g
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101e24")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4d7de")
	env.ambient_light_energy = .72
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54,-33,0)
	sun.light_color = Color("ffebc5")
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	add_child(sun)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	orbit()
	var floor_mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .95
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in g.surfaces:
		var c: Vector2i = piece[0]
		var col := Color("536867") if piece[1].y==0 else Color("76796a")
		if (c.x+c.y)%2: col = col.lightened(.048)
		plate(piece,col,.012,true)
	for c in g.blocks:
		var pos: Vector3 = g.cells[c]+Vector3.UP*g.blocks[c]
		var col := Color("918168") if g.blocks[c]<2 else Color("495255")
		plate([c,pos,Vector2(1.5,1.5),0],col,.014,true)
		plate([c,pos+Vector3.UP*.025,Vector2(1.5,1.5),0],col.lightened(.17),.07,false)
	floor_mesh.mesh = surface.commit()
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	overlay.vertex_color_use_as_albedo = true
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.material_override = overlay
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paint)

func orbit() -> void:
	camera.rotation_degrees = Vector3(-pitch,yaw,0)
	camera.position = center+camera.basis.z*34
	camera.size = (21.5+absf(yaw)*.19)/zoom

func _process(delta: float) -> void:
	time += delta
	overlay.albedo_color.a = .91+.09*sin(time*3.0)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	surface.set_normal((b-a).cross(c-a).normalized())
	surface.set_color(col)
	for v in [a,b,c,a,c,d]: surface.add_vertex(v)
	vertices += 6

func plate(piece: Array,col: Color,inset: float,sides: bool,edge:=false) -> void:
	var p: Vector3 = piece[1]
	var half: Vector2 = piece[2]*.5-Vector2.ONE*inset
	var x := Vector3(half.x,piece[3]*half.x/piece[2].x,0)
	var z := Vector3(0,0,half.y)
	var points := [p-x-z,p-x+z,p+x+z,p+x-z]
	quad(points[0],points[1],points[2],points[3],col)
	if not sides and not edge: return
	for i in 4:
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i+1)%4]
		if sides:
			quad(b,a,Vector3(a.x,-.5,a.z),Vector3(b.x,-.5,b.z),col.darkened(.22))
		elif edge:
			if piece[2].x<1 and i in [0,2] and absf(a.x-grid.cells[piece[0]].x)<.66: continue
			if piece[2].y<1 and i in [1,3] and absf(a.z-grid.cells[piece[0]].z)<.66: continue
			var offset := (b-a).normalized().cross(Vector3.UP)*-.043
			quad(a,b,b+offset,a+offset,Color(col,.88))

func line(a: Vector3,b: Vector3,col: Color) -> void:
	if a.distance_squared_to(b)<.001: return
	var d := (b-a).normalized()
	var r := d.cross(Vector3.UP).normalized()*.026
	var u := d.cross(r)
	quad(a-r,b-r,b+r,a+r,col)
	quad(a-u,b-u,b+u,a+u,col)

func update_overlay(e) -> void:
	paint.mesh = null
	var a: Dictionary = e.current()
	if a.is_empty(): return
	var view: Dictionary = e.preview(e.aim)
	var move: bool = e.selection=="move"
	var paths: Dictionary = e.movement().paths if move else {}
	var spec: Dictionary = e.spec(a,e.selection)
	var occupied := grid.occupants(e.rules.actors)
	vertices = 0
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in grid.surfaces:
		var c: Vector2i = part[0]
		if grid.blocks.has(c): continue
		var distance := Grid.distance(a.position,grid.cells[c])
		var col := Color.TRANSPARENT
		var edge := false
		if move and paths.has(c):
			col = Color(MOVE,.23)
			if not e.opportunity(a,c).is_empty(): col = Color(DANGER,.34)
		elif not move and distance<=spec.limit:
			col = Color(LONG if distance>spec.normal else NORMAL,.14)
			if grid.sight(a.position+Vector3.UP*a.eye,grid.cells[c]+Vector3.UP*1.1).blocked:
				col = Color(INVALID,.09)
		if occupied.has(c):
			var id: String = occupied[c]
			edge = true
			if id==a.id: col = Color(ACTIVE,.36)
			elif move: col = Color(INVALID,.15)
			else:
				var candidate: Dictionary = e.preview(c)
				col = Color((LONG if candidate.long else NORMAL) if candidate.ok else INVALID,.33)
		if c in view.get("footprint",[]):
			col = Color(MOVE if move else DANGER,.47)
			edge = true
		if c==e.aim:
			col = Color(ACTIVE if view.get("ok",false) else INVALID,.5)
			edge = true
		if col.a>0:
			plate([c,part[1]+Vector3.UP*.026,part[2],part[3]],col,.025,false,edge)
	if view.has("ray"):
		var ray: Dictionary = view.ray
		var color := INVALID if not view.ok else LONG if view.long else ACTIVE
		line(ray.start,ray.end,color)
		if ray.blocked:
			line(ray.end-Vector3.UP*.32,ray.end+Vector3.UP*.32,INVALID)
			line(ray.end-camera.basis.x*.32,ray.end+camera.basis.x*.32,INVALID)
	if vertices: paint.mesh = surface.commit()

func pick(pixel: Vector2) -> Vector2i:
	var start := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	var nearest := INF
	var key := Vector2i(-1,-1)
	for piece in grid.surfaces:
		var p: Vector3 = piece[1]
		var n := Vector3(-piece[3]/piece[2].x,1,0).normalized()
		var hit = Plane(n,p).intersects_ray(start,direction)
		if hit==null or absf(hit.x-p.x)>piece[2].x*.5 or absf(hit.z-p.z)>piece[2].y*.5: continue
		var dist := start.distance_squared_to(hit)
		if dist<nearest:
			nearest = dist
			key = piece[0]
	for k in grid.blocks:
		var box := AABB(grid.cells[k]-Vector3(.75,0,.75),Vector3(1.5,grid.blocks[k],1.5))
		var hit = box.intersects_ray(start,direction)
		if hit!=null and start.distance_squared_to(hit)<nearest:
			nearest = start.distance_squared_to(hit)
			key = k
	return key
