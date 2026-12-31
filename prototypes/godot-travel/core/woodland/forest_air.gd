extends Node2D
## La iluminación, los insectos y las pisadas usan las mismas coordenadas del mundo.
## La cámara solo recorta la zona visible. La interfaz queda fuera de esta pasada.
static var _noise: Texture2D
static var _soft: GradientTexture2D
static var _pollen: GradientTexture2D
var light := ShaderMaterial.new()
var veil := ColorRect.new()
var fire := Vector2(-1e5,-1e5)
var lantern := Vector2(-1e5,-1e5)
var clock := 0.
var amount := 0.
var day := 1.
var side := false
var calm := false
var feet := PackedVector2Array()
var stride := PackedFloat32Array()
var prints: Array[Vector3] = []
var habitat := PackedVector2Array()

static func noise_texture() -> Texture2D:
	if _noise == null:
		var noise := FastNoiseLite.new()
		noise.seed = 17903
		noise.noise_type = FastNoiseLite.TYPE_PERLIN
		noise.frequency = .028
		noise.fractal_octaves = 4
		_noise = ImageTexture.create_from_image(noise.get_seamless_image(256,256))
	return _noise

static func soft() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.gradient = Gradient.new()
		_soft.gradient.offsets = PackedFloat32Array([0.,.39,1.])
		_soft.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.48),Color(1,1,1,0)])
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(.5,.5)
		_soft.fill_to = Vector2(.5,1.)
		_soft.width = 96
		_soft.height = 96
	return _soft

static func pollen() -> Texture2D:
	if _pollen == null:
		_pollen = soft().duplicate()
		_pollen.gradient = Gradient.new()
		_pollen.gradient.offsets = PackedFloat32Array([0.,.20,.32,1.])
		_pollen.gradient.colors = PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,.29),Color(1,1,1,0)])
	return _pollen

func build(lateral: bool) -> void:
	side = lateral
	visible = false
	z_as_relative = false
	z_index = 92 if side else 1500
	light.shader = preload("res://core/woodland/canopy.gdshader")
	light.set_shader_parameter("clouds",noise_texture())
	light.set_shader_parameter("side_view",side)
	veil.material = light
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.z_index = -1
	add_child(veil)
	feet.resize(3)
	feet.fill(Vector2.INF)
	stride.resize(3)

func follow(km: float, party: PackedVector4Array, daylight: float, humidity: float, reduced := false, direction := .52) -> void:
	amount = (.25+.75*smoothstep(.04,1.52,km))*(1.-smoothstep(4.02,4.87,km))
	visible = amount>.003
	if not visible:
		feet.fill(Vector2.INF)
		prints.clear()
		return
	day = clampf(daylight,0.,1.)
	calm = reduced
	var masks := PackedVector4Array()
	masks.resize(3)
	for i in mini(3,party.size()):
		var p := party[i]
		if p.z<=0.: continue
		var point := Vector2(p.x,p.y)
		masks[i] = Vector4(p.x,p.y,p.z,1.)
		var distance := point.distance_to(feet[i])
		if distance<95. and not reduced:
			stride[i] += distance
			if stride[i] > 34. and prints.size()<24:
				stride[i] = 0.
				prints.append(Vector3(point.x,point.y,clock))
		else:
			stride[i] = 0.
		feet[i] = point
	light.set_shader_parameter("people",masks)
	light.set_shader_parameter("strength",amount*(.54 if calm else 1.))
	light.set_shader_parameter("sun",day)
	light.set_shader_parameter("moisture",humidity)
	light.set_shader_parameter("wind",0. if calm else 1.)
	light.set_shader_parameter("slope",direction)
	light.set_shader_parameter("fire",fire)
	light.set_shader_parameter("lantern",lantern)

func _process(dt: float) -> void:
	if not visible: return
	var window := get_canvas_transform().affine_inverse()*get_viewport_rect()
	veil.position = window.position-Vector2(100,100)
	veil.size = window.size+Vector2(200,200)
	clock += dt
	while not prints.is_empty() and clock-prints.front().z>.49:
		prints.pop_front()
	queue_redraw()

func _draw() -> void:
	if not visible or calm: return
	var window := Rect2(veil.position,veil.size)
	# Celdas persistentes para que el viento no arrastre las hojas con la cámara.
	var a := Vector2i((window.position/330.).floor())
	var b := Vector2i((window.end/330.).ceil())
	for x in range(a.x,b.x):
		for y in range(a.y,b.y):
			var base := Vector2(x,y)*330.
			for i in 7:
				var seed_value := float(posmod(x*719+y*131+i*433,977))
				var t := clock+seed_value
				var fall := i==0
				var phase := fposmod(t/(8.3 if fall else 13.1),1.)
				var pos := base+Vector2(fmod(seed_value*37.,330.)+22.*sin(t*1.36),330.*phase if fall else fmod(seed_value*21.,330.)+15.*sin(t*.72))
				if side and (pos.y<205 or pos.y>700): continue
				var alpha := amount*sin(PI*phase)*(.68+.3*sin(t*3.))
				if fall:
					draw_set_transform(pos,t*1.5,Vector2(.6+.4*sin(t*4.),1.))
					draw_colored_polygon(PackedVector2Array([Vector2(-2,0),Vector2(1,-7),Vector2(3,0),Vector2(0,6)]),Color(.95,.60,.16,alpha*day))
					draw_set_transform(Vector2.ZERO)
				else:
					var hue := Color(1.,.89,.52,alpha)
					draw_texture_rect(pollen(),Rect2(pos-Vector2(7,7),Vector2(14,14)),false,hue)
	if window.has_point(fire):
		for j in 11:
			var u := fposmod(clock*.68+j*.17,1.)
			draw_circle(fire+Vector2(sin(j*6.6+clock*4.)*11.+u*17.,-u*85.),1.8-u,Color(1.,.68,.22,(1.-u)*amount))
	for puff in prints:
		var age := (clock-puff.z)*2.
		var size := Vector2(19.,7.)*(.6+age)
		var center := Vector2(puff.x+7.*age,puff.y-11.*age)
		draw_texture_rect(soft(),Rect2(center-size,size*2.),false,Color(.94,.73,.47,(1.-age)*.57*amount*day))
	if not side: _wildlife(window)

func _wildlife(window: Rect2) -> void:
	for i in habitat.size():
		var p := habitat[i]
		if not window.has_point(p): continue
		var t := clock+i*13.7
		var alarm := 0.
		for foot in feet:
			alarm = maxf(alarm,1.-smoothstep(26.,135.,p.distance_to(foot)))
		var alpha := amount*day
		if i%7==3:
			var arc := fposmod(t,18.)/4.
			if arc>1.: continue
			for j in 3:
				var pos := p+Vector2(840.*(arc-.5)+j*46.,-138.-arc*375.+(j%2)*52.)
				var wings := Vector2(30,8.+17.*absf(sin(t*8.+j)))
				draw_texture_rect(TravelLivingWorld._get_bird_sil_tex(),Rect2(pos-wings*.5,wings),false,Color(.13,.25,.31,sin(arc*PI)*alpha))
		elif i%4==1:
			var step := fposmod(t,16.)/2.5
			if step>=1.: continue
			var base := p+Vector2(86.*(step-.5),0.)
			var fade := sin(step*PI)*(1.-alarm)*alpha
			draw_texture_rect(soft(),Rect2(base-Vector2(17,4),Vector2(34,8)),false,Color(.05,.06,.02,.8*fade))
			draw_texture_rect(TravelLivingWorld._get_critter_tex(),Rect2(base-Vector2(16,18+absf(sin(step*TAU*4))*6.),Vector2(32,19)),false,Color(1,1,1,fade))
		else:
			var wing := Vector2(6.+12.*absf(sin(t*11.)),15.)
			var at := p+Vector2(43.*sin(t),-41.+18.*cos(t*1.7)-alarm*45.)
			draw_texture_rect(TravelLivingWorld._get_butterfly_tex(),Rect2(at-wing*.5,wing),false,Color(1.,.89,.77,alpha))
