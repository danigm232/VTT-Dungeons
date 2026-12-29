extends RefCounted

var table
var layer
var viewport: Viewport

func _init(owner,overlay):
	table = owner
	layer = overlay
	viewport = overlay.get_viewport()

func camera():
	if table.scene_id == "travel": return viewport.get_camera_2d()
	var cam = viewport.get_camera_3d()
	return cam if cam else viewport.get_camera_2d()

func loading() -> bool:
	var loader = table.loader
	return "panel" in loader and is_instance_valid(loader.panel) and loader.panel.is_visible_in_tree()

func snapshot() -> Dictionary:
	var on_load := loading()
	var cam = null if on_load else camera()
	var view := {}
	if cam is Camera3D:
		view = {"type":"3D","position":array3(cam.global_position),"rotation":array3(cam.global_rotation),
			"size":cam.size,"fov":cam.fov,"projection":cam.projection}
		if cam.has_method("get_view_state"):
			var state: Dictionary = cam.get_view_state().duplicate()
			state.erase("target")
			state.focus = array3(state.focus)
			view.state = state
	elif cam is Camera2D:
		view = {"type":"2D","position":array2(cam.global_position),"rotation":cam.global_rotation,
			"zoom":array2(cam.zoom),"offset":array2(cam.offset)}
	var map = null if on_load else table.active_map
	var ui = null if on_load else table.ui
	var combat: bool = is_instance_valid(ui) and is_instance_valid(ui.combat_controller) and ui.combat_controller.rules.active
	var characters := []
	if is_instance_valid(ui) and "tokens_by_node" in ui:
		for token in ui.tokens_by_node.values():
			if is_instance_valid(token) and "current_anim" in token and "anim_frame_idx" in token:
				characters.append({"node":str(token.get_path()),"character":str(token.name),
					"animation":token.current_anim,"frame":token.anim_frame_idx,
					"position":array3(token.global_position)})
	var active_actor: String = str(table.selected_actor)
	if is_instance_valid(ui) and "selected_actor_id" in ui and not str(ui.selected_actor_id).is_empty():
		active_actor = str(ui.selected_actor_id)
	var data := {"map":table.scene_id,"scene":map.scene_file_path if is_instance_valid(map) else "",
		"characters":characters,
		"location":table.last_arrival_spawn_id,"camera":view,"actor":active_actor,
		"combat":combat,"clock":table.clock,"epoch":table.epoch,"viewport":array2(viewport.get_visible_rect().size),
		"fps":Engine.get_frames_per_second(),"process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000,
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"engine":Engine.get_version_info().string,"commit":table.lan.review_version,
		"created":Time.get_datetime_string_from_system(true)+"Z"}
	if not on_load and is_instance_valid(ui):
		if ui.has_method("get_env_weather"): data.weather = str(ui.get_env_weather())
		if ui.has_method("get_env_time"): data.env_time = str(ui.get_env_time())
		if "selected_zone_id" in ui and not str(ui.selected_zone_id).is_empty(): data.zone = str(ui.selected_zone_id)
	if not on_load and table.scene_id == "travel" and is_instance_valid(map) and map.has_method("export_snapshot"):
		var snap: Dictionary = map.export_snapshot()
		var nav: Dictionary = snap.get("maritime_nav", {}) if snap.get("maritime_nav") is Dictionary else {}
		var clk: Dictionary = snap.get("clock", {}) if snap.get("clock") is Dictionary else {}
		var wth: Dictionary = snap.get("weather", {}) if snap.get("weather") is Dictionary else {}
		var prog: Dictionary = snap.get("progress", {}) if snap.get("progress") is Dictionary else {}
		data.travel = {
			"route_id": str(snap.get("route_id", "")),
			"direction": str(snap.get("direction", "outbound")),
			"outbound_km": float(snap.get("outbound_km", 0.0)),
			"segment_id": str(snap.get("segment_id", "")),
			"segment_name": str(snap.get("segment_name", "")),
			"weather": str(wth.get("weather_str", "clear")),
			"clock_seconds": int(clk.get("clock_seconds", table.clock)),
			"day_count": int(clk.get("day_count", 1)),
			"active_actor_id": str(snap.get("active_actor_id", "")),
			"expedition_manual": bool(snap.get("expedition_manual", false)),
			"boat_facing": int(snap.get("boat_facing", 0)),
			"boat_auto_sail": bool(snap.get("boat_auto_sail", false)),
			"paused": bool(prog.get("paused", false)),
		}
		if not nav.is_empty():
			data.travel.maritime_pose = {
				"dest_id": str(nav.get("dest_id", "")),
				"heading_deg": float(nav.get("heading_deg", 0.0)),
				"depth_ratio": float(nav.get("depth_ratio", 0.0)),
			}
		data.actor = str(snap.get("active_actor_id", active_actor))
		data.clock = int(clk.get("clock_seconds", table.clock))
		data.weather = str(wth.get("weather_str", "clear"))
	if on_load:
		var loader = table.loader
		var entry: Dictionary = loader.session.entry
		data.map = "Carga"
		data.scene = loader.get_script().resource_path
		data.location = entry.get("destination","")
		data.loading = {"destination":loader.loading_path,"skill":entry.get("skill",""),
			"variant":entry.get("variant",""),"mode":entry.get("mode",""),
			"elapsed_ms":Time.get_ticks_msec()-int(entry.get("started",Time.get_ticks_msec())),
			"pending":loader.map_pending,"phase":loader.attach_phase_text}
		for scene in loader.catalog.scenes:
			if scene.id==data.loading.skill:
				data.loading.name = scene.name
				break
	return data

func restore(view: Dictionary) -> void:
	var cam = camera()
	if cam is Camera3D and view.get("type") == "3D":
		if view.has("state") and cam.has_method("apply_view_state"):
			var state: Dictionary = view.state.duplicate()
			state.focus = v3(state.focus)
			cam.apply_view_state(state,true)
		else:
			cam.global_position = v3(view.position)
			cam.global_rotation = v3(view.rotation)
			cam.projection = int(view.projection)
			cam.size = view.size
			cam.fov = view.fov
	elif cam is Camera2D and view.get("type") == "2D":
		cam.global_position = v2(view.position)
		cam.global_rotation = view.rotation
		cam.zoom = v2(view.zoom)
		cam.offset = v2(view.offset)
		cam.force_update_scroll()

func array2(p: Vector2) -> Array: return [p.x,p.y]
func array3(p: Vector3) -> Array: return [p.x,p.y,p.z]
func v2(p: Array) -> Vector2: return Vector2(p[0],p[1])
func v3(p: Array) -> Vector3: return Vector3(p[0],p[1],p[2])

func find_ui(node: Node, p: Vector2):
	if node == layer or (node is Viewport and node != viewport): return null
	if node is CanvasItem and not node.is_visible_in_tree(): return null
	if node is CanvasLayer and not node.visible: return null
	for i in range(node.get_child_count()-1,-1,-1):
		var hit = find_ui(node.get_child(i),p)
		if hit: return hit
	if node is Control and node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		if Rect2(Vector2.ZERO,node.size).has_point(node.get_global_transform_with_canvas().affine_inverse()*p):
			return node
	return null

func describe(m: Dictionary,node: Node) -> void:
	m.node = str(node.get_path())
	m.object = str(node.name)
	m.class_name_godot = node.get_class()
	var resource = node.get_script()
	if node is MeshInstance3D and node.mesh: resource = node.mesh
	if node is AnimatedSprite3D or node is AnimatedSprite2D:
		m.animation = node.animation
		m.frame = node.frame
		resource = node.sprite_frames
	elif node is Sprite3D or node is Sprite2D:
		m.frame = node.frame
		resource = node.texture
	var parent = node.get_parent()
	var actor = node if "current_anim" in node else parent
	if actor and "current_anim" in actor and "anim_frame_idx" in actor:
		m.character = str(actor.name)
		m.animation = actor.current_anim
		m.frame = actor.anim_frame_idx
	if parent:
		for child in parent.get_children():
			if child is AnimationPlayer and child.is_playing():
				m.animation = child.current_animation
				m.animation_seconds = child.current_animation_position
				break
	if resource: m.resource = resource.resource_path

func anchor(m: Dictionary,space: String) -> void:
	var p := v2(m.points[0])*viewport.get_visible_rect().size
	var cam = camera()
	m.space = "UI"
	if space != "Mundo":
		var control = find_ui(viewport,p)
		if control and (space=="UI" or control.size != viewport.get_visible_rect().size):
			describe(m,control)
			m.local = array2(control.get_global_transform_with_canvas().affine_inverse()*p)
			return
		if space=="UI": return
	if cam is Camera3D:
		var origin: Vector3 = cam.project_ray_origin(p)
		var ray: Vector3 = cam.project_ray_normal(p)
		var query := PhysicsRayQueryParameters3D.create(origin,origin+ray*cam.far)
		query.collide_with_areas = true
		var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(query)
		var point = hit.get("position",Plane(Vector3.UP,0).intersects_ray(origin,ray))
		if hit:
			describe(m,hit.collider)
			m.local = array3(hit.collider.to_local(point))
		elif m.kind == "Objeto":
			var best := 48.0
			for node in viewport.find_children("*","SpriteBase3D",true,false):
				if node.get_viewport()!=viewport or not node.is_visible_in_tree() or cam.is_position_behind(node.global_position): continue
				var distance: float = cam.unproject_position(node.global_position).distance_to(p)
				if distance < best:
					best = distance
					describe(m,node)
					point = origin + ray * ray.dot(node.global_position-origin)
					m.local = array3(node.to_local(point))
		if point != null:
			m.space = "3D"
			m.world = array3(point)
			m.estimated = hit.is_empty()
	else:
		var point := viewport.get_canvas_transform().affine_inverse()*p
		m.space = "2D"
		m.world = array2(point)
		var query := PhysicsPointQueryParameters2D.new()
		query.position = point
		query.collide_with_areas = true
		var hits := viewport.world_2d.direct_space_state.intersect_point(query,1)
		if hits:
			describe(m,hits[0].collider)
			m.local = array2(hits[0].collider.to_local(point))
		elif m.kind=="Objeto":
			for node in viewport.find_children("*","Node2D",true,false):
				if not (node is AnimatedSprite2D or node is Sprite2D): continue
				if node.get_viewport()!=viewport or not node.is_visible_in_tree(): continue
				if node is Sprite2D and not node.texture: continue
				var local: Vector2 = node.get_global_transform_with_canvas().affine_inverse()*p
				var rect: Rect2
				if node is Sprite2D: rect = node.get_rect()
				elif node.sprite_frames:
					var texture = node.sprite_frames.get_frame_texture(node.animation,node.frame)
					if texture:
						rect = Rect2(node.offset-texture.get_size()*.5 if node.centered else node.offset,texture.get_size())
				if rect.has_point(local):
					describe(m,node)
					m.local = array2(local)

func project(m: Dictionary):
	var node = viewport.get_node_or_null(m.node) if m.has("node") else null
	if m.space=="3D":
		var cam = camera()
		var p = node.to_global(v3(m.local)) if node is Node3D else v3(m.world)
		if not cam is Camera3D or cam.is_position_behind(p): return null
		return cam.unproject_position(p)
	if m.space=="2D":
		if node is Node2D: return node.get_global_transform_with_canvas()*v2(m.local)
		return viewport.get_canvas_transform()*v2(m.world)
	if node is Control and node.is_visible_in_tree(): return node.get_global_transform_with_canvas()*v2(m.local)
	if m.has("node"): return null
	return v2(m.points[-1] if m.get("tip_anchor",false) else m.points[0])*viewport.get_visible_rect().size
