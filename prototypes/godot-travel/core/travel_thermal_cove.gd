extends Node2D
## Columnas de basalto en dos planos y poza abierta al mar.
## Una sola malla por plano. El frente queda debajo de la barca.

var surface := ShaderMaterial.new()

func build(basalt: Texture2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42035
	var back := SurfaceTool.new()
	var front := SurfaceTool.new()
	for tool in [back, front]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		for i in 45:
			var u := float(i) / 44.0
			var x := lerpf(-381.0, 381.0, u) + rng.randf_range(-4.0, 4.0)
			var radius := absf(x / 381.0)
			if row == 2 and radius < 0.53:
				continue
			var y := -99.0 + 65.0 * radius * radius + row * 28.0 + rng.randf_range(-6.0, 6.0)
			var h := 148.0 - 92.0 * radius + 16.0 * sin(x * 0.053) + 22.0 * sin(x * 0.024)
			if row == 1:
				h = h * 0.56 + 8.0
			elif row == 2:
				y += 21.0 - 82.0 * (radius - 0.53)
				h = 31.0 + 43.0 * (radius - 0.53)
			_column(front if row == 2 else back, Vector2(x, y), rng.randf_range(14.0, 22.0), h + rng.randf_range(-14.0, 12.0), rng)
	for i in 2:
		var stone := MeshInstance2D.new()
		stone.name = "Shore" if i else "Caldera"
		stone.mesh = front.commit() if i else back.commit()
		stone.texture = basalt
		stone.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		stone.modulate = Color(2.16, 2.14, 2.08)
		stone.z_index = 1 if i else -1
		add_child(stone)
	var pool := ColorRect.new()
	pool.name = "SpringWater"
	pool.position = Vector2(-376, -246)
	pool.size = Vector2(752, 302)
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.shader = preload("res://shaders/travel_thermal_pool.gdshader")
	pool.material = surface
	add_child(pool)

static func _column(tool: SurfaceTool, base: Vector2, width: float, height: float, rng: RandomNumberGenerator) -> void:
	var top := base + Vector2(rng.randf_range(-4.0, 4.0), -height)
	var stone := Color("#555e62").lerp(Color("#8d826a"), rng.randf())
	var moss := Color("#597550").lerp(Color("#8c945a"), rng.randf())
	var wet := Color("#233843")
	var rim := [Vector2(-1,0), Vector2(-0.4,0.42), Vector2(0.52,0.33), Vector2(1,0)]
	var crown := top - Vector2(0, width * 0.42)
	for side in 3:
		var a: Vector2 = rim[side] * width
		var b: Vector2 = rim[side+1] * width
		var tint: Color = stone * [1.05, 0.79, 0.52][side]
		tint.a = 1.0
		var cap := moss if rng.randf() > 0.35 else stone.lightened(0.23)
		var lower := tint.lerp(wet, 0.74)
		_triangle(tool, Vector2(top.y, height), crown, top+a, top+b, cap.lightened(0.18), cap, cap.darkened(0.15))
		_triangle(tool, Vector2(top.y, height), top+a, base+a, base+b, tint, wet, lower)
		_triangle(tool, Vector2(top.y, height), top+a, base+b, top+b, tint, lower, tint.darkened(0.18))

# La parte superior del atlas es transparente. Reservar la banda de hierba
# para la coronación y desplegar la cara rocosa hasta la base de cada pilar.
static func _basalt_uv(v: Vector2, span: Vector2) -> Vector2:
	return Vector2(v.x / 480.0, clampf(0.35 + (v.y - span.x) * 0.53 / span.y, 0.27, 0.95))

static func _triangle(tool: SurfaceTool, span: Vector2, a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	tool.set_uv(_basalt_uv(a, span))
	tool.set_color(ca)
	tool.add_vertex(Vector3(a.x, a.y, 0))
	tool.set_uv(_basalt_uv(b, span))
	tool.set_color(cb)
	tool.add_vertex(Vector3(b.x, b.y, 0))
	tool.set_uv(_basalt_uv(c, span))
	tool.set_color(cc)
	tool.add_vertex(Vector3(c.x, c.y, 0))
