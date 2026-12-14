extends SceneTree
const Surface = preload("res://core/diorama/surface.gd")
const PLAN = "res://campaigns/stormwreck/p1/"
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)

func _initialize() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN+"plano.json"))
	plan.merge(JSON.parse_string(FileAccess.get_file_as_string(PLAN+"features.json")))
	var s := Surface.new(plan)
	var route: TravelRoute = StormwreckRoutes.build_all_routes().P1
	check(route.total_km*plan.unitsPerKm == s.end and route.base_minutes==140, "distancia y duración")
	for path in s.paths:
		for i in range(1,path.size()):
			var a := s.point(path[i-1])
			var b := s.point(path[i])
			var steps := s.route(a,b)
			check(not steps.is_empty() and steps.size()<130,"unión %s a %s" % [a,b])
			for p in steps:
				check(s.valid(p),"trayecto %s" % p)
				check(s.unproject(s.project(p)).distance_to(p)<0.02, "proyección")
	for x in [0,420]:
		var through := s.route(Vector2(x,0),Vector2(420-x,0))
		check(through.size()>1000,"ida o vuelta")
		var crossed := false
		var clearing := false
		for p in through:
			if s.local(p).distance_to(s.bridge)<0.65: crossed=true
			if p.distance_to(s.origin)<7.3-Surface.RADIUS: clearing=true
		check(crossed,"puente")
		check(clearing,"claro")
		print("paso ",through.size()," puente ",crossed," claro ",clearing)
	for ob in s.props:
		check(not s.valid(ob.p),ob.id)
	check(not s.valid(s.from_local(s.bridge+Vector2(0,1.2))),"orilla")
	check(is_equal_approx(s.altitude(s.from_local(s.bridge)),27.16),"tablero")
	check(s.move(Vector2(53,-4),Vector2(0,6)).y < -2,"sin túnel")
	check(not s.valid(Vector2(28,-3)) and not s.valid(Vector2(210,3)),"separación de ramas")
	print("SUPERFICIE ",checks," controles, ",failures," fallos")
	quit(1 if failures else 0)
