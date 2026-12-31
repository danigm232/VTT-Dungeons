class_name TacticalGridOverlay
extends "res://player/walkable_grid.gd"
var cutout_mode := "exterior"
var _last_clip_mat_id: int = 0
var _last_clip_mode: String = ""

var _base_source_cells: Array = []

func _ready() -> void:
	var source: Array=[]
	# Canonical hull bounds; physics rejects hatches, voids and furniture.
	for level in [0.0,3.0,-3.28,-6.4,15.0]:
		for col in range(-21,21):
			for row in range(-8,8):
				var x: float=(col+.5)*TILE; var z: float=(row+.5)*TILE
				if absf(z)>WreckStructure.get_beam_at(x): continue
				if level==3.0 and absf(x)<13.5: continue
				if level==15.0 and Vector2(x-.35,z+.48).length()>2.9: continue
				var cell:=square(col,row,level,"wood")
				for i in range(4): cell.corners[i].y+=WreckStructure.get_list_height(cell.corners[i].z)
				source.append(cell)
	# Existing HullBuilder collision ramp endpoints, including lower decks.
	for ends in [[10.2,13.5,0.0,3.0,-3.5,.85],[10.2,13.5,0.0,3.0,3.5,.85],[-10.2,-13.5,0.0,3.0,-3.5,.85],[-10.2,-13.5,0.0,3.0,3.5,.85],[-1.5,4.5,0.0,-3.28,5.25,.72],[12.75,18.75,-3.28,-6.4,2.25,.72]]:
		var steps:=ceili(absf(ends[1]-ends[0])/TILE)
		for i in range(steps):
			var a: float=float(i)/steps; var b: float=float(i+1)/steps
			var x0: float=lerpf(ends[0],ends[1],a); var x1: float=lerpf(ends[0],ends[1],b)
			var y0: float=lerpf(ends[2],ends[3],a); var y1: float=lerpf(ends[2],ends[3],b)
			source.append({"corners":[Vector3(x0,y0,ends[4]-ends[5]),Vector3(x1,y1,ends[4]-ends[5]),Vector3(x1,y1,ends[4]+ends[5]),Vector3(x0,y0,ends[4]+ends[5])],"material":"wood"})
	_base_source_cells = source.duplicate(true)
	configure(source)

func rebuild_dynamic_map(extra_cells: Array = [], excluded_holes: Array = []) -> void:
	# Recalcula WALKABLE_GRID en caliente tras caer el palo mayor, romper puertas o abrir boquetes en cubierta
	var merged: Array = []
	for cell in _base_source_cells:
		if not excluded_holes.is_empty():
			var c: Array = cell["corners"]
			var ctr: Vector3 = (c[0] + c[1] + c[2] + c[3]) * 0.25
			var skip := false
			for hole in excluded_holes:
				var hp: Vector3 = hole["pos"]
				var hr: float = float(hole.get("radius", 0.95))
				if absf(ctr.y - hp.y) < 0.75 and Vector2(ctr.x - hp.x, ctr.z - hp.z).length() <= hr:
					skip = true
					break
			if skip:
				continue
		merged.append(cell)
	for ec in extra_cells:
		merged.append(ec)
	configure(merged)

func _process(delta: float) -> void:
	super._process(delta)
	if material and (material.get_instance_id() != _last_clip_mat_id or _last_clip_mode != cutout_mode):
		_apply_cutout_clip()

func sync_cutout_mode(mode: String) -> void:
	cutout_mode = mode
	_apply_cutout_clip()

func _apply_cutout_clip() -> void:
	if not material:
		return
	_last_clip_mat_id = material.get_instance_id()
	_last_clip_mode = cutout_mode
	var y_min := -0.65
	var y_max := 20.0
	var hull_scale := 0.0
	var alpha_mul := 1.0
	match cutout_mode:
		"lower_c9_hold":
			y_min = -7.40
			y_max = -3.38
			hull_scale = 0.75
			alpha_mul = 0.42
		"lower_c8_bilge":
			y_min = -4.15
			y_max = -0.45
			hull_scale = 0.90
			alpha_mul = 0.85
		"lower_c8_c9":
			y_min = -7.40
			y_max = -0.45
			hull_scale = 0.90
			alpha_mul = 0.80
		"aft_c4_port", "aft_c5_stbd", "aft_c4_c5", "fore_c6_port", "fore_c7_stbd", "fore_c6_c7":
			y_min = -0.65
			y_max = 2.45
			hull_scale = 0.0
			alpha_mul = 0.90
		_:
			y_min = -0.65
			y_max = 20.0
			hull_scale = 0.0
			alpha_mul = 1.0
	material.set_shader_parameter("clip_y_min", y_min)
	material.set_shader_parameter("clip_y_max", y_max)
	material.set_shader_parameter("clip_hull_scale", hull_scale)
	material.set_shader_parameter("clip_alpha_mul", alpha_mul)
