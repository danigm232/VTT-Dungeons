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
			var anchor = m.points[-1] if m.get("tip_anchor",false) else m.points[0]
			shift = target - Vector2(anchor[0],anchor[1])*size
		for xy in m.points: points.append(Vector2(xy[0],xy[1])*size + shift)
		var a := points[0]
		var b := points[-1]
		var ink := Color.from_string(m.get("ink","ffce58"),Color.GOLD)
		var shadow := Color("161627")
		var width := clampf(float(m.get("width",5)),2,14)
		if a.distance_to(b)<1 and points.size()<=2 and m.kind not in ["Pin","Objeto"]:
			draw_circle(a,width*.5+2,shadow,true,-1,true)
			draw_circle(a,width*.5,ink,true,-1,true)
			continue
		match m.kind:
			"Zona","Luz":
				var rect := Rect2(a,b-a).abs()
				draw_rect(rect,Color(ink,0.35 if m.kind=="Luz" else 0.08))
				draw_rect(rect,shadow,false,width+4,true)
				draw_rect(rect,ink,false,width,true)
			"Trazo":
				if points.size()>1:
					draw_polyline(points,shadow,width+4,true)
					draw_polyline(points,ink,width,true)
					for end in [a,b]: draw_circle(end,width/2,ink,true,-1,true)
			"Flecha":
				var d := a.direction_to(b)
				var length := minf(18+width*2,a.distance_to(b)*.7)
				var base := b-d*length
				var side := d.orthogonal()*length*.48
				var head := PackedVector2Array([b,base+side,base-side])
				draw_line(a,base,shadow,width+5,true)
				draw_polyline(PackedVector2Array([b,base+side,base-side,b]),shadow,5,true)
				draw_line(a,base+d*2,ink,width,true)
				draw_colored_polygon(head,ink)
			_:
				draw_circle(a,18,shadow,true,-1,true)
				draw_circle(a,15,ink,true,-1,true)
				draw_string(ThemeDB.fallback_font,a+Vector2(-15,6),str(n),HORIZONTAL_ALIGNMENT_CENTER,30,17,Color.WHITE if ink.get_luminance()<.32 else shadow)
