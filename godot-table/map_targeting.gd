extends Node3D
## Bridge for the native encounter controller. Keep authored navigation and character transforms.
const Grid = preload("res://table/tactical_grid.gd")
const Board = preload("res://table/tactical_board.gd")
const Targeting = preload("res://combat/action_targeting.gd")
var combat
var grid
var previous: Control
var paint := MeshInstance3D.new()
var mat := StandardMaterial3D.new()
var key := []
var timer := 0.0
var drawn := false

func setup(ui) -> void:
	combat = ui.combat_controller
	grid = ui.grid_node
	if not is_instance_valid(grid) or not grid.has_method("_floor_hit") or not is_instance_valid(combat):
		queue_free()
		return
	for node in combat.layer.get_children():
		if node.get_script() and node.get_script().resource_path.ends_with("/combat_overlay.gd"):
			previous = node
			break
	combat.rules.sight_check = trace
	var motion = preload("res://table/combat_motion.gd")
	for id in motion.data().characters:
		var actor = combat.token(id)
		if is_instance_valid(actor) and actor.char_key==motion.data().characters[id].source.key:
			motion.install(actor.char_profile,actor.char_key)
	for id in combat.rules.actors:
		var actor = combat.token(id)
		if not is_instance_valid(actor): continue
		# Hidden sailors load their profile in the token's visibility_changed handler.
		if actor.char_profile.is_empty():
			actor.visibility_changed.connect(_install_idle.bind(actor))
		else:
			_install_idle(actor)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.material_override = mat
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paint)
	paint.top_level = true
	paint.global_transform = Transform3D.IDENTITY

func trace(id: String,target: String) -> Dictionary:
	var source = combat.token(id)
	var dest = combat.token(target)
	if not is_instance_valid(source) or not is_instance_valid(dest) or source==dest: return {}
	var start: Vector3 = source.global_position+Vector3.UP*minf(1.35,source.get_meta("eye_height",1.05))
	var end: Vector3 = dest.global_position+Vector3.UP*minf(1.35,dest.get_meta("eye_height",1.05))
	var query := PhysicsRayQueryParameters3D.create(start,end)
	query.exclude = grid._excluded
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	query.to = end-Vector3.UP*.66
	var cover := 2 if hit.is_empty() and not space.intersect_ray(query).is_empty() else 0
	return {"blocked":not hit.is_empty(),"cover":cover,"start":start,"end":hit.get("position",end)}

func _install_idle(actor) -> void:
	if not actor.char_profile.has("clips") or actor.char_profile.get("idle_hd",false): return
	preload("res://table/idle_motion.gd").install(actor.char_profile,actor.char_key)
	if actor.char_profile.get("idle_hd",false) and actor.current_anim in ["idle","combat_idle"]:
		actor._resolve_and_apply_clip(actor.current_anim,actor.facing_dir,true)

func _process(delta: float) -> void:
	if not is_instance_valid(combat) or not is_instance_valid(grid): return
	var enabled: bool = combat.rules.active and not combat.armed.is_empty() and not grid.verified_cells.is_empty() and not combat.dialog.visible
	if is_instance_valid(previous) and previous.is_processing()==enabled:
		previous.set_process(not enabled)
		if enabled: previous.hide()
	paint.visible = enabled
	if not enabled:
		key.clear()
		return
	timer -= delta
	if timer>0: return
	timer = .08
	var id: String = combat.acting_id()
	var body = combat.token(id)
	if not is_instance_valid(body): return
	var frame: Node3D = body.get_parent()
	var origin := frame.to_local(body.global_position)
	var action: Dictionary = combat.armed
	var hovered: String = combat.preview_target
	var dest = combat.token(hovered)
	var point := frame.to_local(dest.global_position if is_instance_valid(dest) else combat.preview_point)
	var stamp := [id,action.id,origin.snapped(Vector3.ONE*.025),point.snapped(Vector3.ONE*.05),hovered,
		grid.revision,grid.verified_cells.size(),combat.preview_valid]
	if key==stamp: return
	key = stamp
	var spec := Targeting.geometry(action)
	var r: Dictionary = action.get("range",{})
	var normal := float(r.get("normalMeters",0))
	var limit := float(r.get("longMeters",normal))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	drawn = false
	var ray := trace(id,hovered) if is_instance_valid(dest) and dest.is_visible_in_tree() and Targeting.mode(action)=="enemy" else {}
	if not ray.is_empty():
		var color := Board.INVALID if ray.blocked or not combat.preview_valid else Board.LONG if ray.cover or Grid.distance(origin,point)>normal+.15 else Board.ACTIVE
		var side: Vector3 = (ray.end-ray.start).normalized().cross(Vector3.UP)*.027
		quad(st,[ray.start-side,ray.end-side,ray.end+side,ray.start+side],color)
		if ray.blocked: combat.preview_valid = false
	if spec.get("placement","")=="self": point = origin
	if not spec.is_empty(): spec.height = spec.radius
	for i in grid.verified_cells.size():
		var center := frame.to_local(grid.to_global(grid._centers[i]))
		var meters := Grid.distance(origin,center)
		var affected: bool = (combat.preview_valid or spec.get("placement","")=="self") and not spec.is_empty() and (Grid.distance(center,point)<=.75 if spec.shape=="cell" else Grid.contains(spec,origin,point,center))
		var marked := not ray.is_empty() and Grid.distance(center,point)<=.8
		if not affected and not marked and (meters>limit+.15 or normal==0 or spec.get("placement")=="direction"): continue
		var col := Color(Board.NORMAL if meters<=normal+.15 else Board.LONG,.16)
		if affected: col = Color(Board.DANGER,.39)
		if marked: col = Color(Board.ACTIVE if combat.preview_valid else Board.INVALID,.56)
		var corners: Array = grid.verified_cells[i].corners
		var points := []
		for v in corners:
			var support: Dictionary = grid._floor_hit(v)
			if support.is_empty(): break
			points.append(support.position.lerp(grid.to_global(grid._centers[i]),.035)+Vector3.UP*.052)
		if points.size()==4: quad(st,points,col)
	paint.mesh = st.commit() if drawn else null

func quad(st: SurfaceTool,points: Array,col: Color) -> void:
	st.set_color(col)
	for i in [0,1,2,0,2,3]: st.add_vertex(points[i])
	drawn = true
