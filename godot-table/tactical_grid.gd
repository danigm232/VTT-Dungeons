extends RefCounted
## Coordinates in cells, world units in metres. Only the terrain provider knows the map.
const STEP := 1.5
const DIRS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP,
	Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]
const AREAS := {"cone":"Cono","circle":"Círculo","sphere":"Esfera","square":"Cuadrado",
	"cube":"Cubo","cylinder":"Cilindro","line":"Línea","mask":"Plantilla en cruz"}
var cells := {}
var blocks := {}
var surfaces := []
var solids: Array[AABB] = []

func greybox() -> void:
	cells.clear()
	solids.clear()
	surfaces.clear()
	blocks = {Vector2i(5,2):3.0,Vector2i(5,3):3.0,Vector2i(5,4):3.0,
		Vector2i(7,6):1.0,Vector2i(3,6):0.7,Vector2i(10,4):2.4}
	for x in 13:
		for z in 9:
			var c := Vector2i(x,z)
			var top := 1.8 if x >= 9 and z <= 3 else 0.0
			var slope := x == 8 and z in [1,2]
			var steps := x >= 9 and z == 4 and x in [11,12]
			if slope or steps: top = 0.9
			cells[c] = Vector3(x*STEP,top,z*STEP)
			var n := 6 if slope or steps else 1
			for i in n:
				var p: Vector3 = cells[c]
				var size := Vector2(STEP,STEP)
				if steps:
					size.y /= n
					p.z += (i+0.5)*size.y - STEP/2
					p.y = (n-i)*1.8/n
				if slope:
					size.x /= n
					p.x += (i+0.5)*size.x - STEP/2
					p.y = (i+0.5)*1.8/n
				surfaces.append([c,p,size,0.3 if slope else 0.0])
				solids.append(AABB(Vector3(p.x-size.x/2,-0.5,p.z-size.y/2),Vector3(size.x,p.y+0.5,size.y)))
	for c in blocks:
		solids.append(AABB(cells[c]-Vector3(.75,0,.75),Vector3(STEP,blocks[c],STEP)))

func cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x/STEP),roundi(p.z/STEP))

static func distance(a: Vector3,b: Vector3) -> float:
	var d := (a-b).abs()
	return maxf(maxf(d.x,d.z),d.y)

func occupants(actors: Dictionary) -> Dictionary:
	var out := {}
	for a in actors.values():
		if not a.dead: out[cell(a.position)] = a.id
	return out

func routes(actor: Dictionary,actors: Dictionary,budget: float) -> Dictionary:
	var origin := cell(actor.position)
	var occupied := occupants(actors)
	var todo := [origin]
	var paths := {origin:[]}
	var cost := {origin:0.0}
	var factor := 2 if "derribada" in actor.conditions else 1
	while not todo.is_empty():
		var a: Vector2i = todo.pop_front()
		for d in DIRS:
			var b: Vector2i = a+d
			if not cells.has(b) or blocks.has(b) or absf(cells[b].y-cells[a].y)>0.91: continue
			if d.x and d.y:
				var side := Vector2i(a.x,b.y)
				var other := Vector2i(b.x,a.y)
				if blocks.has(side) or blocks.has(other) or not cells.has(side) or not cells.has(other): continue
				if absf(cells[side].y-cells[a].y)>0.91 or absf(cells[other].y-cells[a].y)>0.91: continue
			if occupied.has(b) and not actor.traits.get("nimble",false) and actors[occupied[b]].kind!=actor.kind: continue
			var total: float = cost[a]+STEP*(factor+int(occupied.has(b)))
			if total>budget or total>=cost.get(b,INF): continue
			paths[b] = paths[a]+[b]
			cost[b] = total
			todo.append(b)
	for c in occupied: paths.erase(c)
	return {"paths":paths,"cost":cost}

func sight(start: Vector3,finish: Vector3) -> Dictionary:
	var stop := finish
	var blocked := false
	var cover := 0
	var low := finish-Vector3.UP*.57
	for box in solids:
		var hit = box.intersects_segment(start,finish)
		if hit != null and start.distance_squared_to(hit)<start.distance_squared_to(stop):
			blocked = true
			stop = hit
		elif box.end.y>minf(start.y,low.y) and box.intersects_segment(start,low)!=null:
			cover = 2
	return {"blocked":blocked,"cover":cover,"start":start,"end":stop}

static func contains(spec: Dictionary,from: Vector3,to: Vector3,p: Vector3) -> bool:
	var r := float(spec.radius)
	var v := p-to
	var flat := Vector2(v.x,v.z)
	match spec.shape:
		"circle": return flat.length()<=r
		"sphere": return v.length()<=r
		"cylinder": return flat.length()<=r and v.y>=-0.01 and v.y<=spec.height
		"square": return maxf(absf(v.x),absf(v.z))<=r
		"cube": return distance(to,p)<=r
		"mask": return Vector2i(roundi(v.x/STEP),roundi(v.z/STEP)) in spec.offsets
		"line","cone":
			var axis := Vector2(to.x-from.x,to.z-from.z).normalized()
			var w := Vector2(p.x-from.x,p.z-from.z)
			var along := w.dot(axis)
			if along<=0 or along>r+.001 or absf(p.y-from.y)>spec.height: return false
			return absf(w.cross(axis)) <= (along*.5 if spec.shape=="cone" else spec.width*.5)+.001
	return false

func preview(actor: Dictionary,actors: Dictionary,spec: Dictionary,c: Vector2i) -> Dictionary:
	if not cells.has(c): return {}
	var p: Vector3 = cells[c]
	var from: Vector3 = actor.position
	var meters := distance(from,p)
	var target: String = occupants(actors).get(c,"")
	var ray := sight(from+Vector3.UP*actor.eye,p+Vector3.UP*(actors[target].eye if target!="" else 1.1))
	var ok: bool = not blocks.has(c) and not ray.blocked and meters<=spec.limit+.001
	var area: bool = AREAS.has(spec.shape)
	var affected := []
	var footprint := []
	if area:
		var directed: bool = spec.shape in ["line","cone"]
		if directed and meters==0: ok = false
		var center := from if directed else p
		for k in cells:
			if blocks.has(k) or not contains(spec,from,p,cells[k]): continue
			if not sight(center+Vector3.UP*1.1,cells[k]+Vector3.UP*1.1).blocked:
				footprint.append(k)
		for a in actors.values():
			if not a.dead and cell(a.position) in footprint: affected.append(a.id)
	else:
		if spec.get("ally",false):
			ok = ok and target!="" and actors[target].kind==actor.kind and not actors[target].dead
		else:
			ok = ok and target!="" and target!=actor.id and actors[target].kind!=actor.kind and not actors[target].defeated
		if ok:
			affected.append(target)
			footprint.append(c)
	return {"ok":ok,"ray":ray,"target":target,"affected":affected,"footprint":footprint,
		"meters":meters,"long":meters>spec.normal+.001,"area":area,"cell":c,"spec":spec}
