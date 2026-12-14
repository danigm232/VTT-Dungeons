extends RefCounted
## Superficies en planta. Las curvas definen áreas, nunca la posición de un actor.
## Campo de distancia compartido por representación, colisión y búsqueda de caminos.
const STEP := 0.32
const RADIUS := 0.30
const SCALE := Vector2(57, 32)
const RISE := 10.0
const UPSTREAM := -PI/4
var paths: Array
var center: Vector2
var origin: Vector2
var bridge: Vector2
var deck: Vector3
var river: Array
var heights: Array
var end: float
var props: Array[Dictionary] = []
var grid := AStarGrid2D.new()
var field := PackedFloat32Array()

func _init(plan: Dictionary) -> void:
	paths = [plan.main] + plan.branches
	end = plan.main.back()[0]
	heights = plan.heights
	var camp: Dictionary = plan.forest
	center = point(camp.center)
	origin = point(camp.origin)
	bridge = Vector2(camp.bridge[0], camp.bridge[2])
	deck = Vector3(camp.deck[0], camp.deck[1], camp.deck[2])
	river = camp.river
	var bounds := Rect2(Vector2.ZERO, Vector2.ZERO)
	for path in paths:
		for p in path:
			bounds = bounds.expand(point(p))
	grid.region = Rect2i(Rect2(bounds.position / STEP, bounds.size / STEP).grow(42))
	grid.cell_size = Vector2.ONE * STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	field.resize(grid.region.get_area())
	field.fill(-12)
	for path in paths:
		for i in range(1, path.size()):
			_stamp(path[i-1], path[i])
	for ob in camp.obstacles:
		var kind := "pine"
		if "seat" in ob.id: kind = "log"
		if "tent" in ob.id: kind = "tent"
		if "fire" in ob.id: kind = "fire"
		prop(ob.id, kind, from_local(point(ob.local)), 0.8 if kind != "tent" else 1.23)
	for obj in plan.props:
		prop(obj[0],obj[1],Vector2(obj[2],obj[3]),obj[4])
	for z in range(grid.region.position.y, grid.region.end.y):
		for x in range(grid.region.position.x, grid.region.end.x):
			var id := Vector2i(x,z)
			var solid := field[index(id)] < RADIUS + 0.08
			if not solid:
				solid = not valid(Vector2(id)*STEP, RADIUS + 0.08)
			if solid: grid.set_point_solid(id)

func point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

func prop(id: String, kind: String, p: Vector2, radius: float) -> void:
	props.append({"id":id, "kind":kind, "p":p, "r":radius})

func from_local(p: Vector2) -> Vector2:
	return origin + (p-center).rotated(-UPSTREAM)

func local(p: Vector2) -> Vector2:
	return center + (p-origin).rotated(UPSTREAM)

func index(i: Vector2i) -> int:
	var offset := i-grid.region.position
	return offset.y * grid.region.size.x + offset.x

func _stamp(a: Array, b: Array) -> void:
	var start := point(a)
	var delta := point(b) - start
	var rect := Rect2(start,delta).abs().grow(maxf(a[2],b[2])+4)
	var lo := Vector2i((rect.position/STEP).floor())
	var hi := Vector2i((rect.end/STEP).ceil())
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var v := Vector2(x,y)*STEP - start
			var t := clampf(v.dot(delta)/delta.length_squared(),0,1)
			var d := lerpf(a[2],b[2],t) - (v-delta*t).length()
			var n := index(Vector2i(x,y))
			field[n] = maxf(field[n],d)

func clearance(p: Vector2) -> float:
	var scaled := p/STEP
	var cell := Vector2i(scaled.floor())
	if not grid.region.has_point(cell) or not grid.region.has_point(cell+Vector2i.ONE):
		return -12
	var f := scaled - Vector2(cell)
	var i := index(cell)
	var j := i+grid.region.size.x
	return lerpf(lerpf(field[i],field[i+1],f.x),lerpf(field[j],field[j+1],f.x),f.y)

func in_water(l: Vector2, margin: float) -> bool:
	var t := l.y - float(river[0][1])
	if t < 0 or t >= river.size()-1: return false
	var a: Array = river[int(t)]
	var b: Array = river[int(t)+1]
	return absf(l.x-lerpf(a[0],b[0],fmod(t,1))) < lerpf(a[2],b[2],fmod(t,1))+margin

func valid(p: Vector2, radius := RADIUS) -> bool:
	if p.x < 0 or p.x > end or clearance(p) < radius: return false
	if absf(p.x-origin.x) < 33:
		var l := local(p)
		if in_water(l,radius) and absf(l.y-bridge.y) > deck.z/2-radius:
			return false
	for ob in props:
		if p.distance_squared_to(ob.p) < pow(float(ob.r)+radius,2): return false
	return true

func altitude(p: Vector2) -> float:
	var h := float(heights[0][1])
	for i in range(1, heights.size()):
		var b: Array = heights[i]
		var a: Array = heights[i-1]
		h = lerpf(a[1],b[1],smoothstep(a[0],b[0],p.x))
		if p.x <= b[0]: break
	var l := (local(p)-bridge).abs()
	if l.x < deck.x/2+1.5 and l.y < 1.45:
		h += deck.y*(1-smoothstep(deck.x/2-0.3,deck.x/2+1.5,l.x))
	return h

func project(p: Vector2) -> Vector2:
	return p*SCALE - Vector2(0,altitude(p)*RISE)

func unproject(pixel: Vector2) -> Vector2:
	var p := pixel/SCALE
	for i in 3:
		p.y = (pixel.y+altitude(p)*RISE)/SCALE.y
	return p

func move(p: Vector2, delta: Vector2) -> Vector2:
	# Barrido subpaso a subpaso, con deslizamiento por la tangente de la orilla.
	var n := maxi(1,ceili(delta.length()/0.12))
	var step := delta/n
	for i in n:
		if valid(p+step):
			p += step
			continue
		var candidate := Vector2.ZERO
		for a in [PI/6,-PI/6,PI/3,-PI/3]:
			var slide := step.rotated(a)*cos(a)
			if valid(p+slide):
				candidate = slide
				break
		p += candidate
	return p

func route(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var ends: Array[Vector2i] = []
	for p: Vector2 in [start,goal]:
		var cell := Vector2i((p/STEP).round())
		var best := INF
		var found := cell
		for i in range(-2,3):
			for j in range(-2,3):
				var test := cell+Vector2i(i,j)
				if grid.region.has_point(test) and not grid.is_point_solid(test):
					var d := (Vector2(test)*STEP).distance_squared_to(p)
					if d < best:
						best = d
						found = test
		if best == INF: return PackedVector2Array()
		ends.append(found)
	var result := grid.get_point_path(ends[0],ends[1])
	if valid(goal) and not result.is_empty(): result.append(goal)
	return result
