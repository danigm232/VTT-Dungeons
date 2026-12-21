extends Control

var marks := []
var project := Callable()

func _draw() -> void:
	var n := 0
	for m in marks:
		n += 1
		var points := PackedVector2Array()
		var shift := Vector2.ZERO
		if project.is_valid():
			var target = project.call(m)
			if target == null: continue
			shift = target - Vector2(m.points[0][0],m.points[0][1])*size
		for xy in m.points: points.append(Vector2(xy[0],xy[1])*size + shift)
		var a := points[0]
		var b := points[-1]
		var ink := Color("ffce58")
		var shadow := Color("161627")
		match m.kind:
			"Zona","Luz":
				var rect := Rect2(a,b-a).abs()
				draw_rect(rect,Color(ink,0.35 if m.kind=="Luz" else 0.08))
				draw_rect(rect,ink,false,3,true)
			"Trazo":
				if points.size()>1: draw_polyline(points,ink,4,true)
			"Flecha":
				var d := a.direction_to(b)
				for tip in [a,b-d.rotated(.5)*21,b-d.rotated(-.5)*21]:
					draw_line(tip,b,shadow,6,true)
					draw_line(tip,b,ink,3,true)
			_:
				draw_circle(a,18,shadow,true,-1,true)
				draw_circle(a,15,ink,true,-1,true)
				draw_string(ThemeDB.fallback_font,a+Vector2(-15,6),str(n),HORIZONTAL_ALIGNMENT_CENTER,30,17,shadow)
