extends SceneTree

## Prueba headless de la gaviota compartida.
## Godot --headless --path prototypes/<proyecto> -s res://fauna/test_gull.gd

const Model = preload("res://fauna/gull_model.gd")
const Brain = preload("res://fauna/gull_brain.gd")

var passed := 0
var failed: Array[String] = []

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed.append(msg)
		printerr("FAIL: ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _vertex_count(n: Node) -> int:
	var total := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh := (n as MeshInstance3D).mesh
		for s in range(mesh.get_surface_count()):
			total += mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size()
	for c in n.get_children():
		total += _vertex_count(c)
	return total

func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)

	# --- Modelo ---
	var g := Model.create({"name": "TestGull"})
	holder.add_child(g)
	var parts: Dictionary = g.get_meta("parts", {})
	for k in ["body", "tail", "head", "jaw", "eyes", "wings", "hands", "legs", "tarsi", "feet"]:
		check(parts.has(k), "model exposes part '%s'" % k)
	var verts := _vertex_count(g)
	check(verts > 900 and verts < 9000, "gull mesh budget reasonable (%d verts)" % verts)
	check(g.find_child("Primaries", true, false) != null, "wing hand (primaries) mesh present")
	check(g.find_child("OrbitalRing", true, false) != null, "red orbital ring present")
	Model.set_pose(g, {"spread": 1.0, "flap": 0.8, "hand_flap": 0.6, "pitch": 0.1, "tuck": 1.0})
	var wl: Node3D = parts["wings"][0]
	check(wl.rotation.y < 0.35, "open wing sweeps forward-ish (%.2f)" % wl.rotation.y)
	Model.set_pose(g, {})
	check(wl.rotation.y > 1.0, "folded wing sweeps back (%.2f)" % wl.rotation.y)
	check(absf((parts["body"] as Node3D).rotation.x + 0.30) < 0.01, "default perched pitch")

	# --- Planeadora ---
	var r := Model.create({"name": "Roamer"})
	holder.add_child(r)
	var roam = Brain.create_roamer(r, {"center": Vector3(0, 18, 0), "rx": 14.0, "rz": 10.0, "omega": 0.3, "phase": 0.4, "dir": 1.0, "amp_y": 1.4}, {}, 3.0)
	var min_y := 1e9
	var max_y := -1e9
	var max_roll := 0.0
	for i in range(1200):
		roam.update(1.0 / 60.0)
		min_y = minf(min_y, r.position.y)
		max_y = maxf(max_y, r.position.y)
		max_roll = maxf(max_roll, absf((r.get_meta("parts")["body"] as Node3D).rotation.z))
	check(min_y > 14.0 and max_y < 22.0, "roamer holds altitude band (%.1f..%.1f)" % [min_y, max_y])
	check(max_roll > 0.08, "roamer banks into turns (%.2f rad)" % max_roll)

	# --- Posada: amenaza -> despegue -> vuelo -> aterrizaje ---
	var p := Model.create({"name": "Perched"})
	holder.add_child(p)
	var home := Vector3(5.0, 1.0, 4.0)
	var br = Brain.create_perched(p, home, 0.7, {"flee_radius": 3.4, "alert_radius": 7.0}, 5.0)
	for i in range(300):
		br.update(1.0 / 60.0, [Vector3(60, 0, 60)])
	check(br.state in ["perched", "walking"], "gull idles with no threat (%s)" % br.state)
	check(p.position.distance_to(home) < 0.01, "idle gull stays at its perch")
	var saw_alert := false
	var saw_flight := false
	var max_alt := 0.0
	var max_dist := 0.0
	var landed := false
	var threat := Vector3(home.x + 5.5, 0.0, home.z)
	for i in range(60 * 60):
		var t := threat if i < 60 * 6 else Vector3(300, 0, 300)
		br.update(1.0 / 60.0, [t])
		if br.state == "alert":
			saw_alert = true
		if br.is_airborne():
			saw_flight = true
			max_alt = maxf(max_alt, p.position.y - home.y)
			max_dist = maxf(max_dist, Vector2(p.position.x - home.x, p.position.z - home.z).length())
		if saw_flight and br.state == "perched":
			landed = true
			break
	check(saw_alert, "gull gets alert when someone approaches")
	# acercar de verdad para provocar el despegue
	var br2 = Brain.create_perched(p, home, 0.7, {"flee_radius": 3.4, "alert_radius": 7.0}, 9.0)
	var close := Vector3(home.x + 2.0, 0.0, home.z)
	for i in range(30):
		br2.update(1.0 / 60.0, [close])
	check(br2.is_airborne(), "gull takes off when threat is close (%s)" % br2.state)
	var saw2 := false
	var alt2 := 0.0
	var dist2 := 0.0
	var landed2 := false
	for i in range(60 * 70):
		br2.update(1.0 / 60.0, [Vector3(300, 0, 300)])
		if br2.is_airborne():
			saw2 = true
			alt2 = maxf(alt2, p.position.y - home.y)
			dist2 = maxf(dist2, Vector2(p.position.x - home.x, p.position.z - home.z).length())
		if saw2 and br2.state == "perched":
			landed2 = true
			break
	check(saw2 and alt2 > 5.0, "flight climbs well above the perch (%.1f m)" % alt2)
	check(dist2 > 6.0, "flight travels away from the perch (%.1f m)" % dist2)
	check(landed2, "gull returns and lands (%s)" % br2.state)
	check(p.position.distance_to(home) < 0.02, "landed exactly on its perch (%.3f)" % p.position.distance_to(home))

	# --- Ausencia / llegada ---
	br2.set_present(false)
	var left := false
	for i in range(60 * 40):
		br2.update(1.0 / 60.0)
		if br2.state == "away":
			left = true
			break
	check(left and not p.visible, "gull departs and hides when no longer present")
	br2.set_present(true)
	var back := false
	for i in range(60 * 50):
		br2.update(1.0 / 60.0)
		if br2.state == "perched":
			back = true
			break
	check(back and p.visible, "gull arrives and lands when present again (%s)" % br2.state)

	# --- Caminar ---
	var w := Model.create({"name": "Walker"})
	holder.add_child(w)
	var br3 = Brain.create_perched(w, Vector3(0, 0, 0), 0.0, {"wander_radius": 2.0, "flee_radius": 3.0}, 11.0)
	var moved := 0.0
	for i in range(60 * 90):
		br3.update(1.0 / 60.0)
		moved = maxf(moved, w.position.length())
	check(moved > 0.3, "ground gull strolls around its spot (%.2f m)" % moved)
	check(moved < 2.6, "stroll stays inside the wander radius (%.2f m)" % moved)

	print("GULL_TESTS PASSED=%d FAILED=%d" % [passed, failed.size()])
	quit(0 if failed.is_empty() else 1)

