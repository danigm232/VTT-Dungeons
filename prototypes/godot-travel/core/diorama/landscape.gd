extends Node2D
const Surface = preload("res://core/diorama/surface.gd")
static func camp_texture(file: String) -> String:
	var folder := "res:" + "//campamentos/assets/textures/" if TravelResourceResolver.is_unified_table() else "res://../godot-campamentos/assets/textures/"
	return ProjectSettings.globalize_path(folder + file)

var surface: Surface
var ground: ShaderMaterial
var occluders: Array[Dictionary] = []
var horizon: Node2D
var markers: Node2D
var art_root: String
var rng := RandomNumberGenerator.new()
var debug := false
var focused: Array[Vector2] = []
var selected := 0
var goal := Vector2.INF

func tex(id: String) -> Texture2D:
	var file := "v3/v3_"+id
	if id.begins_with("v4_"): file = "v4_3d2d/"+id
	return TravelResourceResolver.load_image_texture_safe(art_root+file+".png")

func sprite(parent: Node, id: String, anchor: Vector2, height: float, z: int, tint := Color.WHITE) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex(id)
	sp.scale = Vector2.ONE*height/sp.texture.get_height()
	sp.offset.y = -sp.texture.get_height()*0.49
	sp.position = anchor
	sp.z_as_relative = false
	sp.z_index = z
	sp.modulate = tint
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(sp)
	return sp

func build(s: Surface, assets: String) -> void:
	z_index = -1400
	surface = s
	art_root = assets
	rng.seed = 131226
	var backdrop := CanvasLayer.new()
	backdrop.layer = -2
	add_child(backdrop)
	for sky in [true,false]:
		var rect := ColorRect.new()
		rect.position = Vector2(-1200,-300 if sky else 230)
		rect.size = Vector2(4000,532 if sky else 1200)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/travel_sky.gdshader") if sky else preload("res://shaders/travel_ocean_2d.gdshader")
		rect.material = mat
		backdrop.add_child(rect)
	horizon = Node2D.new()
	backdrop.add_child(horizon)
	for i in range(-2,10):
		var island := sprite(horizon,"far_bluff",Vector2(i*690,243),133,0,Color(.71,.85,.93,.84))
		island.scale.x = 690.0/island.texture.get_width()
		island.flip_h = i%2==0
		sprite(horizon,"cloud_cumulus_wide" if i%2 else "cloud_strato_long",Vector2(i*680,155+rng.randf_range(-35,20)),182,-1,Color(1,1,1,.85))
	sprite(self,"v4_retiro_terrestrial",s.project(Vector2(-2,-.4)),378,-1450)
	sprite(self,"v4_pleamar_b1_headland",s.project(Vector2(s.end+4,-.25)),430,-1450)
	_build_mesh()
	_populate()
	markers = Node2D.new()
	markers.z_as_relative = false
	markers.z_index = 1800
	markers.draw.connect(_draw_marks)
	add_child(markers)

func _build_mesh() -> void:
	var rect := surface.grid.region
	var size := Vector2(rect.size)*Surface.STEP
	var start := Vector2(rect.position)*Surface.STEP
	var img := Image.create_from_data(rect.size.x,rect.size.y,false,Image.FORMAT_RF,surface.field.to_byte_array())
	ground = ShaderMaterial.new()
	ground.shader = preload("res://core/diorama/ground.gdshader")
	ground.set_shader_parameter("distance_map",ImageTexture.create_from_image(img))
	ground.set_shader_parameter("field_size",size)
	ground.set_shader_parameter("field_origin",start-Vector2.ONE*Surface.STEP/2)
	ground.set_shader_parameter("edge",surface.end)
	ground.set_shader_parameter("wall_art",tex("terrain_basalt"))
	for id in ["dirt","rock","roots"]:
		var file: String = {"dirt":"path.jpg","rock":"basalt-coastal-albedo-v1.webp","roots":"moss.jpg"}[id]
		var src := camp_texture(file)
		ground.set_shader_parameter(id,TravelResourceResolver.load_image_texture_safe(src))
	# Tiras de malla estáticas. Solo se dibujan las visibles.
	for block in range(-12,int(surface.end)+12,12):
		var mesh := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector2Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i in 25:
			for z in [start.y,start.y+size.y]:
				var p := Vector2(block+i*0.5,z)
				verts.append(surface.project(p))
				uv.append(p)
			if i>0:
				var a := i*2
				idx.append_array(PackedInt32Array([a-2,a-1,a,a,a-1,a+1]))
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		var tile := MeshInstance2D.new()
		tile.mesh = mesh
		tile.material = ground
		tile.z_as_relative = false
		tile.z_index = -1500
		add_child(tile)

func _populate() -> void:
	var trees := ["pine_ancient","pine_double","pine_windbent","pine_sweeping","pine_cluster"]
	var plants := ["flora_fern","flora_heather","flora_seagrass","flora_wildflowers","flora_boulders"]
	# La línea de árboles se deriva del límite transitable. No ocupa el cauce.
	for x in range(7,int(surface.end)-5,2):
		var woods := smoothstep(25,65,x)*(1-smoothstep(151,212,x))
		var low := INF
		var high := -INF
		for z in range(-32,27):
			if surface.clearance(Vector2(x,z)) > 0:
				low = minf(low,z)
				high = maxf(high,z)
		if low == INF: continue
		var p := Vector2(x,low-1.6-rng.randf()*1.3)
		if not surface.in_water(surface.local(p),1.0):
			if rng.randf()<0.20+woods*.75:
				var id: String = trees[rng.randi()%trees.size()]
				sprite(self,id,surface.project(p),rng.randf_range(245,475),-1000+roundi(p.y*10),Color(.66,.79,.71))
			elif rng.randf()<.32:
				sprite(self,"flora_boulders",surface.project(p),rng.randf_range(85,165),-1000+roundi(p.y*10),Color(.83,.88,.93))
		for y in [low,high]:
			for i in 3:
				var v := Vector2(x+rng.randf_range(-1,1),y+signf(y-(high+low)*.5)*rng.randf_range(.8,2.1))
				if surface.in_water(surface.local(v),0.6) or surface.clearance(v)>.25: continue
				var plant: String = plants[rng.randi()%plants.size()]
				if x>230 and rng.randf()<.46: plant = "flora_boulders"
				sprite(self,plant,surface.project(v),rng.randf_range(30,81),roundi(v.y*24),Color(.85,.89,.73))
		if x%10==7 and rng.randf()<.32+woods*.6:
			var front := Vector2(x,high+2.35)
			if not surface.in_water(surface.local(front),.6):
				_occluder(trees[rng.randi()%trees.size()],front,rng.randf_range(260,440),Color(.54,.65,.59))
	for x in [-9,-6,-3,0,2,4,416,418,427,429,431]:
		sprite(self,"flora_boulders",surface.project(Vector2(x,-2.45)),rng.randf_range(120,169),-880,Color(.83,.88,.81))
	for ob in surface.props:
		var variant: String = {"pine":"pine_ancient","log":"fallen_log","rock":"flora_boulders","tent":"camp_pleamar","cairn":"bahamut_cairn","fire":"trail_lantern"}[ob.kind]
		var height: float = {"pine":332,"log":102,"rock":120,"tent":153,"cairn":93,"fire":85}[ob.kind]
		if ob.kind=="pine": variant = trees[rng.randi()%trees.size()]
		_occluder(variant,ob.p,height,Color.WHITE)
	# Escalonado sobre los cambios de rasante, sin imponer carriles.
	queue_redraw()

func _occluder(id: String,p: Vector2,h: float,tint: Color) -> void:
	var sp := sprite(self,id,surface.project(p),h,roundi(p.y*24),tint)
	occluders.append({"pos":p,"node":sp,"width":sp.texture.get_width()*sp.scale.x,"height":h})

func _draw() -> void:
	if not surface: return
	var stream := TravelResourceResolver.load_image_texture_safe(camp_texture("stream.jpg"))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for sample in surface.river:
		var v := Vector2(sample[0],sample[1])
		left.append(surface.project(surface.from_local(v-Vector2(sample[2],0))))
		right.append(surface.project(surface.from_local(v+Vector2(sample[2],0))))
	for i in range(1,left.size()):
		var band := PackedVector2Array([left[i-1],left[i],right[i],right[i-1]])
		var t1 := (i-1)/5.0
		var t2 := i/5.0
		draw_colored_polygon(band,Color(1.08,1.42,1.42),PackedVector2Array([Vector2(0,t1),Vector2(0,t2),Vector2(1,t2),Vector2(1,t1)]),stream)
		draw_colored_polygon(band,Color(.12,.48,.42,.4))
		for j in 4:
			var t := fmod(i*.31+j*.22,.83)+.08
			draw_line(left[i].lerp(right[i],t),left[i-1].lerp(right[i-1],t+.05),Color(.51,.89,.82,.22),2,true)
	for edge in [left,right]:
		draw_polyline(edge,Color("344637"),13,true)
		draw_polyline(edge,Color(.68,.85,.7,.56),2,true)
		for j in range(1,edge.size(),2):
			var base: Vector2 = edge[j]
			if absf(j+surface.river[0][1]-surface.bridge.y)<2: continue
			draw_texture_rect(tex("flora_boulders"),Rect2(base-Vector2(25,34),Vector2(55,43)),false,Color(.76,.88,.81))
	var length := surface.deck.x+.95
	for i in 13:
		var plank := PackedVector2Array()
		for c in [Vector2(0,-1),Vector2(1,-1),Vector2(1,1),Vector2(0,1)]:
			var pos := surface.bridge+Vector2(((i+c.x)/13.0-.5)*length,c.y*surface.deck.z/2)
			plank.append(surface.project(surface.from_local(pos)))
		draw_colored_polygon(plank,Color(["96623f","b57b4e","a47049"][i%3]))
		plank.append(plank[0])
		draw_polyline(plank,Color("493329"),2,true)
	for sign_z in [-1,1]:
		var rail := PackedVector2Array()
		for i in 4:
			var at := surface.project(surface.from_local(surface.bridge+Vector2((i/3.0-.5)*length,sign_z*.86)))
			draw_line(at,at-Vector2(0,26),Color("523728"),7)
			rail.append(at-Vector2(0,21))
		draw_polyline(rail,Color("d3b280"),3,true)
	for i in range(1,surface.paths[0].size()):
		var a := surface.point(surface.paths[0][i-1])
		var b := surface.point(surface.paths[0][i])
		if a.x<300 or b.x>406: continue
		var side := (b-a).normalized().orthogonal()*1.6
		for j in range(0,int(a.distance_to(b))):
			var at := a.lerp(b,j/a.distance_to(b))
			var line := surface.project(at-side)
			var to := surface.project(at+side)
			draw_line(line,to,Color(.12,.10,.08,.56),5,true)
			draw_line(line-Vector2(3,0),to-Vector2(3,0),Color(.98,.89,.75,.49),2,true)
	for ob in surface.props:
		_ellipse(self,surface.project(ob.p),Vector2(46,12)*ob.r,Color(.08,.08,.04,.31))

func _ellipse(node: Node2D, pos: Vector2, radii: Vector2, tint: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(pos+Vector2.from_angle(i*TAU/24)*radii)
	node.draw_colored_polygon(pts,tint)

func update_view(camera: Vector2, actors: Array[Vector2], focus: int, dt: float) -> void:
	horizon.position.x = -camera.x*.16
	focused = actors
	selected = focus
	for item in occluders:
		var sp: Sprite2D = item.node
		var cover := false
		for p in actors:
			var gap: Vector2 = sp.position - surface.project(p)
			if p.y < item.pos.y and absf(gap.x)<item.width*.38+20 and gap.y<item.height and gap.y> -38:
				cover = true
				break
		sp.modulate.a = move_toward(sp.modulate.a,.36 if cover else 1.,dt*6)
	markers.queue_redraw()

func _draw_marks() -> void:
	if debug:
		var deck := PackedVector2Array()
		for c in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
			deck.append(surface.project(surface.from_local(surface.bridge+c*Vector2(surface.deck.x*.5+.4,surface.deck.z*.5-Surface.RADIUS))))
		markers.draw_colored_polygon(deck,Color(.1,.98,.69,.45))
		for ob in surface.props:
			_ellipse(markers,surface.project(ob.p),Surface.SCALE*(ob.r+Surface.RADIUS),Color(1,.17,.1,.56))
	if goal.is_finite():
		markers.draw_arc(surface.project(goal),20,0,TAU,32,Color("ffdb87"),3,true)
	for i in focused.size():
		var c := surface.project(focused[i])
		if debug: _ellipse(markers,c,Surface.SCALE*Surface.RADIUS,Color(.8,1,.4,.7))
		if i==selected:
			markers.draw_polyline(PackedVector2Array([c+Vector2(-7,22),c+Vector2(0,27),c+Vector2(7,22)]),Color("ffe2a1"),3,true)
