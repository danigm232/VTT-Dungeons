class_name CampShipwreckBuilder
extends RefCounted

## AAA Procedural 3D Weathered Stranded Shipwreck Builder for Campamento Playa (`wreck-beach`).
## Builds a full-detail 17th-century coastal brigantine/caravel wreck grounded on the eastern basalt reef:
##  - Sculpted curved carvel-planked hull with authentic sheer, tumblehome, raised quarterdeck & bow stempost
##  - Stove-in seaward midship hull breach revealing curved oak ribs (cuadernas), jagged snapped strakes & dark bilge
##  - Raised stern castle with carved transom, leaded mullioned cabin windows, turned rail stanchions & iron lantern bracket
##  - Cambered planked weather deck, broken cargo hatch coaming, capstan, windlass, barrels & crates
##  - Splintered mainmast with iron hoops & tilted crow's nest, snapped foremast + fallen spar, sweeping bowsprit & iron anchor
##  - Full shroud & ratline ladder rigging anchored to projecting chainwales, stays & slack broken cables
##  - High-subdivision draped tattered sailcloth with alpha-torn edges, stitched seams & subtle coastal wind billow
##  - Custom weathered marine timber spatial shader (caulked oak planks, sun-bleached driftwood highlights,
##    dark waterlogged lower hull, intertidal marine algae & calcareous barnacles).
## Reuses existing Campamento PBR textures (`oak-v4.webp`, `wood-normal-v1.png`, `linen-v4.webp`, `metal-normal-v1.png`, `moss.jpg`).

const MatKit = preload("res://scripts/camp_material_kit.gd")
const CoastalKit = preload("res://scripts/camp_coastal_kit.gd")

const HULL_LEN := 13.4      # Local X: -6.7 (Bow) .. +6.7 (Stern)
const HALF_LEN := 6.7
const MAX_HALF_BEAM := 2.08
const KEEL_BASE_Y := -0.42

static func build_offshore_shipwreck(parent: Node3D, wreck_pos: Vector3, sea_level_y: float) -> Node3D:
	var root := Node3D.new()
	root.name = "OffshoreShipwreck"
	root.position = wreck_pos
	# Dramatic 3/4 broadside presentation facing seaward (+Z):
	# - rot.x = +0.21 lists the hull ~12 deg toward the sea/viewer so broadside + breach + deck read together
	# - rot.y = +0.28 angles bow (-X) slightly seaward toward the cove mouth while stern (+X) rests high on the eastern reef
	# - rot.z = -0.10 dips prow into the surf and elevates the stern castle cleanly
	root.rotation = Vector3(0.21, 0.28, -0.10)
	parent.add_child(root)

	var mat_hull_outer := _create_weathered_ship_timber_shader(sea_level_y, Color(0.36, 0.28, 0.21), Color(0.56, 0.50, 0.42), 1.0)
	var mat_hull_inner := _create_weathered_ship_timber_shader(sea_level_y, Color(0.22, 0.17, 0.13), Color(0.36, 0.30, 0.24), 0.72)
	var mat_ribs := _create_weathered_ship_timber_shader(sea_level_y, Color(0.32, 0.24, 0.17), Color(0.52, 0.43, 0.33), 0.85)
	var mat_deck := _create_weathered_ship_timber_shader(sea_level_y, Color(0.42, 0.36, 0.29), Color(0.62, 0.57, 0.49), 0.90)
	var mat_wales := _create_weathered_ship_timber_shader(sea_level_y, Color(0.18, 0.15, 0.12), Color(0.30, 0.26, 0.22), 0.55)
	var mat_mast := _create_weathered_ship_timber_shader(sea_level_y, Color(0.34, 0.27, 0.20), Color(0.58, 0.52, 0.44), 0.75)
	var mat_splinter := MatKit.make_textured_mat("oak-v4.webp", Color("#9a7e5c"), 0.88, "timber", Vector3(2.4, 2.4, 2.4), false, true)
	var mat_iron := _create_rusted_iron_mat()
	var mat_cordage := MatKit.make_textured_mat("linen-v4.webp", Color("#7c6d53"), 0.92, "cloth", Vector3(1.0, 5.0, 1.0), false, true)
	var mat_sail := _create_tattered_sail_shader()
	var mat_glass := _create_cabin_glass_mat()
	var mat_bilge := StandardMaterial3D.new()
	mat_bilge.albedo_color = Color("#120e0b")
	mat_bilge.roughness = 0.96
	mat_bilge.cull_mode = BaseMaterial3D.CULL_DISABLED

	_build_sculpted_hull_and_breach(root, mat_hull_outer, mat_hull_inner, mat_wales, mat_bilge, mat_splinter)
	_build_internal_ribs_and_keel(root, mat_ribs, mat_wales, mat_splinter)
	_build_decks_hatches_and_superstructure(root, mat_deck, mat_wales, mat_hull_outer, mat_iron, mat_glass, mat_bilge)
	_build_masts_spars_and_rigging(root, mat_mast, mat_wales, mat_splinter, mat_iron, mat_cordage, mat_sail)
	_build_ironwork_anchor_and_clutter(root, mat_iron, mat_hull_outer, mat_deck, mat_cordage)

	return root

# ------------------------------------------------------------------------------
# Hull Parametric Cross-Section Functions (u in [0.0 = Bow (-X) .. 1.0 = Stern (+X)])
# ------------------------------------------------------------------------------
static func _station_x(u: float) -> float:
	return lerpf(-HALF_LEN, HALF_LEN, u)

static func _half_beam(u: float) -> float:
	# Sharp sleek clipper/caravel bow tapering smoothly to full midship beam & proud narrower square stern
	if u < 0.01:
		return 0.05
	var bow_curve := pow(clampf(u / 0.36, 0.0, 1.0), 0.62)
	var stern_curve := 1.0 - 0.36 * pow(clampf((u - 0.56) / 0.44, 0.0, 1.0), 1.65)
	return maxf(0.06, MAX_HALF_BEAM * bow_curve * stern_curve)

static func _keel_y(u: float) -> float:
	var rocker := 0.38 * pow(maxf(0.0, (0.24 - u) / 0.24), 1.8) + 0.22 * pow(maxf(0.0, (u - 0.78) / 0.22), 1.6)
	return KEEL_BASE_Y + rocker

static func _gunwale_y(u: float) -> float:
	# Sweeping sheer line: high forecastle at bow, graceful low waist midship, commanding raised stern quarterdeck!
	var waist := 2.02
	var bow_sheer := 1.08 * pow(clampf((0.36 - u) / 0.36, 0.0, 1.0), 1.65)
	var stern_sheer := 1.38 * smoothstep(0.56, 0.94, u) + 0.32 * smoothstep(0.76, 1.0, u)
	return waist + bow_sheer + stern_sheer

static func _deck_y(u: float) -> float:
	var base := 1.34 + 0.46 * pow(clampf((0.32 - u) / 0.32, 0.0, 1.0), 1.8)
	var qdeck := 0.88 * smoothstep(0.62, 0.70, u) + 0.42 * smoothstep(0.84, 0.90, u)
	return base + qdeck

static func _hull_point(u: float, v_ring: float, side: float) -> Vector3:
	# v_ring: 0.0 = keel rabbet -> 0.48 = full bilge/turn -> 1.0 = upper gunwale rail (with classic tumblehome!)
	var x := _station_x(u)
	var ky := _keel_y(u)
	var gy := _gunwale_y(u)
	var hb := _half_beam(u)
	var y := lerpf(ky, gy, v_ring)
	# Cross-section fullness: rounded bilge below, gentle inward tumblehome above waterline (v > 0.62)
	var bilge := pow(sin(clampf(v_ring, 0.0, 1.0) * PI * 0.72), 0.56)
	var tumblehome := 1.0 - 0.16 * smoothstep(0.58, 1.0, v_ring) * smoothstep(0.18, 0.85, u)
	var flare_bow := 1.0 + 0.24 * smoothstep(0.60, 1.0, v_ring) * (1.0 - smoothstep(0.0, 0.26, u))
	var z := side * hb * bilge * tumblehome * flare_bow
	return Vector3(x, y, z)

static func _is_in_seaward_breach(u: float, v_ring: float, side: float) -> bool:
	# Dramatic ragged stove-in hull breach on the seaward broadside (+Z) midships (u in 0.26..0.60)
	if side < 0.0:
		return false
	if u < 0.25 or u > 0.61:
		return false
	var du := (u - 0.43) / 0.18
	var jag := sin(u * 47.0) * 0.12 + cos(u * 83.0) * 0.07
	var v_min := 0.22 + du * du * 0.32 + jag * 0.45
	var v_max := 0.94 - du * du * 0.26 + jag * 0.55
	return v_ring > v_min and v_ring < v_max

# ------------------------------------------------------------------------------
# 1. Sculpted Carvel-Planked Hull, Wales, Breached Strakes & Dark Bilge Cavity
# ------------------------------------------------------------------------------
static func _build_sculpted_hull_and_breach(
	root: Node3D,
	mat_outer: Material,
	mat_inner: Material,
	mat_wales: Material,
	mat_bilge: Material,
	mat_splinter: Material
) -> void:
	var n_u := 26
	var n_v := 10
	var st_out := SurfaceTool.new(); st_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_in := SurfaceTool.new(); st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_spl := SurfaceTool.new(); st_spl.begin(Mesh.PRIMITIVE_TRIANGLES)

	for side: float in [-1.0, 1.0]:
		for iu in range(n_u):
			var u0 := float(iu) / float(n_u)
			var u1 := float(iu + 1) / float(n_u)
			var um := (u0 + u1) * 0.5
			for iv in range(n_v):
				var v0 := float(iv) / float(n_v)
				var v1 := float(iv + 1) / float(n_v)
				var vm := (v0 + v1) * 0.5

				# Carve 3 authentic square gunports along intact waist & quarterdeck
				var is_gunport := (iv == 7) and (iu in [17, 20] or (side < 0.0 and iu in [9, 13, 17]))
				if is_gunport:
					continue

				if _is_in_seaward_breach(um, vm, side):
					# Spawn jagged splintered plank teeth sticking into the breach at its edges!
					var edge_l := not _is_in_seaward_breach(um - 1.0 / float(n_u), vm, side)
					var edge_r := not _is_in_seaward_breach(um + 1.0 / float(n_u), vm, side)
					if edge_l or edge_r:
						var base_u := u0 if edge_l else u1
						var dir_u := (1.0 if edge_l else -1.0) * (0.28 + fmod(float(iv * 7 + iu * 3), 5.0) * 0.08) / float(n_u)
						var p_a := _hull_point(base_u, v0 + 0.015, side)
						var p_b := _hull_point(base_u, v1 - 0.015, side)
						var p_tip := _hull_point(base_u + dir_u, vm + sin(float(iv) * 2.1) * 0.03, side) + Vector3(0.0, 0.0, side * 0.07)
						_add_thick_tri(st_spl, p_a, p_b, p_tip, Vector3(0.0, 0.0, -side * 0.06))
					continue

				var p00 := _hull_point(u0, v0, side)
				var p10 := _hull_point(u1, v0, side)
				var p11 := _hull_point(u1, v1, side)
				var p01 := _hull_point(u0, v1, side)

				# Subtle clinker/strake ridge step on every plank ring
				var uv00 := Vector2(u0 * 6.5, v0 * 3.8)
				var uv10 := Vector2(u1 * 6.5, v0 * 3.8)
				var uv11 := Vector2(u1 * 6.5, v1 * 3.8)
				var uv01 := Vector2(u0 * 6.5, v1 * 3.8)

				if side > 0.0:
					_add_quad_uv(st_out, p00, p10, p11, p01, uv00, uv10, uv11, uv01)
				else:
					_add_quad_uv(st_out, p00, p01, p11, p10, uv00, uv01, uv11, uv10)

				# Inner hull wall offset inward by 0.13 m so the broken hull & bulwarks have real solid thickness!
				var wall_thk := 0.13
				var i00 := p00 + Vector3(0.0, 0.0, -side * minf(wall_thk, absf(p00.z) * 0.45))
				var i10 := p10 + Vector3(0.0, 0.0, -side * minf(wall_thk, absf(p10.z) * 0.45))
				var i11 := p11 + Vector3(0.0, 0.0, -side * minf(wall_thk, absf(p11.z) * 0.45))
				var i01 := p01 + Vector3(0.0, 0.0, -side * minf(wall_thk, absf(p01.z) * 0.45))
				if side > 0.0:
					_add_quad_uv(st_in, i00, i01, i11, i10, uv00, uv01, uv11, uv10)
				else:
					_add_quad_uv(st_in, i00, i10, i11, i01, uv00, uv10, uv11, uv01)

				# Top cap along gunwale rail (iv == n_v - 1)
				if iv == n_v - 1:
					if side > 0.0:
						_add_quad_uv(st_in, p01, p11, i11, i01, uv01, uv11, uv10, uv00)
					else:
						_add_quad_uv(st_in, p01, i01, i11, p11, uv01, uv00, uv10, uv11)

	st_out.generate_normals(); st_out.generate_tangents()
	var mi_out := MeshInstance3D.new()
	mi_out.name = "HullOuterPlanking"
	mi_out.mesh = st_out.commit()
	mi_out.material_override = mat_outer
	mi_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_out)

	st_in.generate_normals(); st_in.generate_tangents()
	var mi_in := MeshInstance3D.new()
	mi_in.name = "HullInnerCeiling"
	mi_in.mesh = st_in.commit()
	mi_in.material_override = mat_inner
	mi_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_in)

	st_spl.generate_normals(); st_spl.generate_tangents()
	var mi_spl := MeshInstance3D.new()
	mi_spl.name = "HullBreachSplinters"
	mi_spl.mesh = st_spl.commit()
	mi_spl.material_override = mat_splinter
	mi_spl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_spl)

	# Heavy projecting tarred oak rub-wales (cintas) hugging both flanks (broken cleanly across the seaward breach!)
	var wales_node := Node3D.new()
	wales_node.name = "HullWalesAndTrim"
	root.add_child(wales_node)
	var st_w := SurfaceTool.new(); st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for v_wale: float in [0.46, 0.72, 0.96]:
			var thk := 0.13 if v_wale < 0.8 else 0.11
			var h_band := 0.16 if v_wale < 0.8 else 0.12
			for iu in range(n_u):
				var u0 := float(iu) / float(n_u)
				var u1 := float(iu + 1) / float(n_u)
				if _is_in_seaward_breach((u0 + u1) * 0.5, v_wale, side):
					continue
				var a := _hull_point(u0, v_wale, side) + Vector3(0.0, 0.0, side * 0.035)
				var b := _hull_point(u1, v_wale, side) + Vector3(0.0, 0.0, side * 0.035)
				_append_beam_box(st_w, a, b, thk, h_band)
	st_w.generate_normals(); st_w.generate_tangents()
	var mi_w := MeshInstance3D.new()
	mi_w.name = "HullWalesMesh"
	mi_w.mesh = st_w.commit()
	mi_w.material_override = mat_wales
	mi_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	wales_node.add_child(mi_w)

	# Dark interior bilge shadow bulkhead + lower bilge floor behind the breach so exposed ribs read with dramatic AAA depth!
	var st_bg := SurfaceTool.new(); st_bg.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iu in range(4, 23):
		var u0 := float(iu) / float(n_u)
		var u1 := float(iu + 1) / float(n_u)
		var x0 := _station_x(u0); var x1 := _station_x(u1)
		var y0 := _keel_y(u0) + 0.08; var y1 := _deck_y(u0) - 0.04
		var y2 := _keel_y(u1) + 0.08; var y3 := _deck_y(u1) - 0.04
		_add_quad_uv(st_bg, Vector3(x0, y0, -0.55), Vector3(x1, y2, -0.55), Vector3(x1, y3, -0.55), Vector3(x0, y1, -0.55), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		# Dark recessed bilge floor under the breach so sand never glares through lower ribs
		_add_quad_uv(st_bg, Vector3(x0, y0 + 0.22, -0.55), Vector3(x1, y2 + 0.22, -0.55), Vector3(x1, y2 + 0.22, _half_beam(u1) * 0.68), Vector3(x0, y0 + 0.22, _half_beam(u0) * 0.68), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
	st_bg.generate_normals()
	var mi_bg := MeshInstance3D.new()
	mi_bg.name = "BilgeShadowBacking"
	mi_bg.mesh = st_bg.commit()
	mi_bg.material_override = mat_bilge
	mi_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi_bg)

# ------------------------------------------------------------------------------
# 2. Curved Exposed Oak Ribs (Cuadernas), Keel, Cutwater Stempost & Rudder
# ------------------------------------------------------------------------------
static func _build_internal_ribs_and_keel(root: Node3D, mat_ribs: Material, mat_wales: Material, mat_splinter: Material) -> void:
	var frame_node := Node3D.new()
	frame_node.name = "ExposedRibsAndKeel"
	root.add_child(frame_node)

	var st_r := SurfaceTool.new(); st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_k := SurfaceTool.new(); st_k.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_s := SurfaceTool.new(); st_s.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 17 curved structural timber frames (cuadernas) running along the entire hull — prominently visible through the breach!
	for ri in range(17):
		var u := lerpf(0.08, 0.94, float(ri) / 16.0)
		for side: float in [-1.0, 1.0]:
			var in_breach_mid := (side > 0.0 and u > 0.30 and u < 0.56)
			# Some breach ribs are snapped cleanly mid-height for authentic shipwreck battle-damage silhouette!
			var max_v := 0.99
			var snapped := false
			if in_breach_mid and (ri % 3 == 1):
				max_v = 0.64 + fmod(float(ri) * 0.19, 0.18)
				snapped = true
			var segs := 8
			for si in range(segs):
				var va := lerpf(0.04, max_v, float(si) / float(segs))
				var vb := lerpf(0.04, max_v, float(si + 1) / float(segs))
				var pa := _hull_point(u, va, side) + Vector3(0.0, 0.0, -side * 0.19)
				var pb := _hull_point(u, vb, side) + Vector3(0.0, 0.0, -side * 0.19)
				_append_beam_box(st_r, pa, pb, 0.125, 0.145)
			if snapped:
				var top_p := _hull_point(u, max_v, side) + Vector3(0.0, 0.0, -side * 0.19)
				_append_beam_box(st_s, top_p, top_p + Vector3(0.03, 0.24, side * 0.04), 0.095, 0.085)

		# Heavy transverse deck beams tying port & starboard ribs together across the open breach!
		if u > 0.22 and u < 0.72:
			var by := _deck_y(u) - 0.10
			var bz := _half_beam(u) * 0.86
			var bx := _station_x(u)
			if ri % 3 != 1 or u < 0.34 or u > 0.54:
				_append_beam_box(st_r, Vector3(bx, by, -bz), Vector3(bx, by, bz), 0.18, 0.16)
			else:
				# Broken half-beam hanging down into the dark bilge
				_append_beam_box(st_r, Vector3(bx, by, -bz), Vector3(bx, by - 0.28, 0.15), 0.16, 0.14)

	# Heavy main keel beam + sweeping curved cutwater stempost (prow knee) + sternpost
	var keel_pts: Array[Vector3] = []
	for ki in range(14):
		var ku := float(ki) / 13.0
		keel_pts.append(Vector3(_station_x(ku), _keel_y(ku) - 0.14, 0.0))
	for ki in range(keel_pts.size() - 1):
		_append_beam_box(st_k, keel_pts[ki], keel_pts[ki + 1], 0.28, 0.34)

	# Curved prow cutwater stempost rising proudly forward of local -X
	var stem_pts: Array[Vector3] = [
		Vector3(-HALF_LEN + 0.35, _keel_y(0.03) - 0.08, 0.0),
		Vector3(-HALF_LEN - 0.22, 0.65, 0.0),
		Vector3(-HALF_LEN - 0.68, 1.72, 0.0),
		Vector3(-HALF_LEN - 1.05, 2.86, 0.0),
		Vector3(-HALF_LEN - 1.24, 3.45, 0.0),
	]
	for si in range(stem_pts.size() - 1):
		_append_beam_box(st_k, stem_pts[si], stem_pts[si + 1], 0.26, 0.36)
	# Sweeping decorative bow headrails flanking the cutwater
	for side: float in [-1.0, 1.0]:
		_append_beam_box(st_k, Vector3(-HALF_LEN + 1.05, 2.65, side * 0.92), Vector3(-HALF_LEN - 1.10, 3.22, side * 0.18), 0.09, 0.12)
		_append_beam_box(st_k, Vector3(-HALF_LEN + 1.15, 2.24, side * 0.98), Vector3(-HALF_LEN - 0.85, 2.75, side * 0.22), 0.08, 0.10)

	# Heavy sternpost & angled canted wooden rudder
	_append_beam_box(st_k, Vector3(HALF_LEN, _keel_y(1.0) - 0.10, 0.0), Vector3(HALF_LEN + 0.18, _gunwale_y(1.0) - 0.25, 0.0), 0.28, 0.32)
	_append_beam_box(st_k, Vector3(HALF_LEN + 0.44, _keel_y(1.0) - 0.05, 0.14), Vector3(HALF_LEN + 0.36, 1.78, 0.08), 0.20, 0.68)

	st_r.generate_normals(); st_r.generate_tangents()
	var mi_r := MeshInstance3D.new(); mi_r.name = "CurvedOakRibsMesh"
	mi_r.mesh = st_r.commit(); mi_r.material_override = mat_ribs
	mi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	frame_node.add_child(mi_r)

	st_k.generate_normals(); st_k.generate_tangents()
	var mi_k := MeshInstance3D.new(); mi_k.name = "KeelStemAndRudderMesh"
	mi_k.mesh = st_k.commit(); mi_k.material_override = mat_wales
	mi_k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	frame_node.add_child(mi_k)

	st_s.generate_normals(); st_s.generate_tangents()
	var mi_s := MeshInstance3D.new(); mi_s.name = "SnappedRibTipsMesh"
	mi_s.mesh = st_s.commit(); mi_s.material_override = mat_splinter
	frame_node.add_child(mi_s)

# ------------------------------------------------------------------------------
# 3. Cambered Planked Weather Decks, Stern Castle Transom, Cabin Windows & Hatch
# ------------------------------------------------------------------------------
static func _build_decks_hatches_and_superstructure(
	root: Node3D,
	mat_deck: Material,
	mat_wales: Material,
	mat_hull: Material,
	mat_iron: Material,
	mat_glass: Material,
	mat_bilge: Material
) -> void:
	var super_node := Node3D.new()
	super_node.name = "DeckAndSuperstructure"
	root.add_child(super_node)

	# Cambered main weather deck + raised stern quarterdeck & poop deck (open across the broken midship hatch)
	var st_d := SurfaceTool.new(); st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_u := 24
	for iu in range(n_u):
		var u0 := float(iu) / float(n_u)
		var u1 := float(iu + 1) / float(n_u)
		var x0 := _station_x(u0); var x1 := _station_x(u1)
		var y0 := _deck_y(u0); var y1 := _deck_y(u1)
		var w0 := _half_beam(u0) * 0.90; var w1 := _half_beam(u1) * 0.90
		# Leave realistic broken deck hole over central cargo hold (u in 0.36..0.52)
		var is_hatch_hole := (iu >= 9 and iu <= 12)
		if is_hatch_hole:
			for s: float in [-1.0, 1.0]:
				var z_in0 := s * 0.62; var z_in1 := s * 0.62
				var z_out0 := s * w0; var z_out1 := s * w1
				if s > 0.0:
					_add_quad_uv(st_d, Vector3(x0, y0, z_in0), Vector3(x1, y1, z_in1), Vector3(x1, y1 - 0.04, z_out1), Vector3(x0, y0 - 0.04, z_out0), Vector2(u0 * 5.0, 0.3), Vector2(u1 * 5.0, 0.3), Vector2(u1 * 5.0, 1.0), Vector2(u0 * 5.0, 1.0))
				else:
					_add_quad_uv(st_d, Vector3(x0, y0 - 0.04, z_out0), Vector3(x1, y1 - 0.04, z_out1), Vector3(x1, y1, z_in1), Vector3(x0, y0, z_in0), Vector2(u0 * 5.0, 0.0), Vector2(u1 * 5.0, 0.0), Vector2(u1 * 5.0, 0.7), Vector2(u0 * 5.0, 0.7))
			continue
		# Cambered center crown (+0.07m)
		_add_quad_uv(st_d, Vector3(x0, y0 - 0.05, -w0), Vector3(x1, y1 - 0.05, -w1), Vector3(x1, y1 + 0.06, 0.0), Vector3(x0, y0 + 0.06, 0.0), Vector2(u0 * 5.0, 0.0), Vector2(u1 * 5.0, 0.0), Vector2(u1 * 5.0, 0.5), Vector2(u0 * 5.0, 0.5))
		_add_quad_uv(st_d, Vector3(x0, y0 + 0.06, 0.0), Vector3(x1, y1 + 0.06, 0.0), Vector3(x1, y1 - 0.05, w1), Vector3(x0, y0 - 0.05, w0), Vector2(u0 * 5.0, 0.5), Vector2(u1 * 5.0, 0.5), Vector2(u1 * 5.0, 1.0), Vector2(u0 * 5.0, 1.0))
	st_d.generate_normals(); st_d.generate_tangents()
	var mi_d := MeshInstance3D.new(); mi_d.name = "WeatherDecksMesh"
	mi_d.mesh = st_d.commit(); mi_d.material_override = mat_deck
	mi_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	super_node.add_child(mi_d)

	# Carved angled stern transom wall closing u = 1.0 cleanly, with cabin windows, pilasters & stern gallery!
	var stern_x := HALF_LEN
	var st_tr := SurfaceTool.new(); st_tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_steps := 8
	for iv in range(v_steps):
		var v0 := float(iv) / float(v_steps)
		var v1 := float(iv + 1) / float(v_steps)
		var p_l0 := _hull_point(1.0, v0, -1.0) + Vector3(v0 * 0.34, 0.0, 0.0)
		var p_r0 := _hull_point(1.0, v0, 1.0) + Vector3(v0 * 0.34, 0.0, 0.0)
		var p_r1 := _hull_point(1.0, v1, 1.0) + Vector3(v1 * 0.34, 0.0, 0.0)
		var p_l1 := _hull_point(1.0, v1, -1.0) + Vector3(v1 * 0.34, 0.0, 0.0)
		_add_quad_uv(st_tr, p_l0, p_l1, p_r1, p_r0, Vector2(0.0, v0 * 2.5), Vector2(0.0, v1 * 2.5), Vector2(2.0, v1 * 2.5), Vector2(2.0, v0 * 2.5))
	st_tr.generate_normals(); st_tr.generate_tangents()
	var mi_tr := MeshInstance3D.new(); mi_tr.name = "SternTransomMesh"
	mi_tr.mesh = st_tr.commit(); mi_tr.material_override = mat_hull
	mi_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	super_node.add_child(mi_tr)

	# Quarterdeck forward bulkhead (at u = 0.65) with recessed cabin door & companionway steps
	var q_x := _station_x(0.65)
	var q_hb := _half_beam(0.65) * 0.88
	var q_bot := _deck_y(0.60)
	var q_top := _deck_y(0.71)
	var q_wall := _make_box_mi("QuarterdeckBulkhead", Vector3(0.18, q_top - q_bot + 0.06, q_hb * 1.94), Vector3(q_x, (q_bot + q_top) * 0.5, 0.0), mat_hull)
	super_node.add_child(q_wall)
	super_node.add_child(_make_box_mi("CabinDoorRecess", Vector3(0.22, 1.15, 0.72), Vector3(q_x - 0.02, q_bot + 0.58, 0.0), mat_bilge))
	super_node.add_child(_make_box_mi("CabinDoorLeafBroken", Vector3(0.08, 1.10, 0.64), Vector3(q_x - 0.30, q_bot + 0.56, 0.28), mat_wales, Vector3(0.0, 0.58, 0.06)))

	# Raised quarterdeck & stern transom ornate railing balustrade + cabin windows (visible from side & stern!)
	var st_rail := SurfaceTool.new(); st_rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var u_start := 0.65
		for k in range(7):
			var uk := lerpf(u_start, 0.99, float(k) / 6.0)
			var p_bot := _hull_point(uk, 0.98, side)
			var p_top := p_bot + Vector3(0.0, 0.62, 0.0)
			_append_beam_box(st_rail, p_bot, p_top, 0.09, 0.09)
			if k < 6:
				var uk2 := lerpf(u_start, 0.99, float(k + 1) / 6.0)
				var p_top2 := _hull_point(uk2, 0.98, side) + Vector3(0.0, 0.62, 0.0)
				_append_beam_box(st_rail, p_top, p_top2, 0.10, 0.11)
				_append_beam_box(st_rail, p_bot + Vector3(0.0, 0.32, 0.0), _hull_point(uk2, 0.98, side) + Vector3(0.0, 0.32, 0.0), 0.06, 0.07)
		# Stern quarter gallery windows along the upper seaward/landward stern flanks
		for wi in range(2):
			var wu := 0.80 + float(wi) * 0.095
			var wp := _hull_point(wu, 0.82, side) + Vector3(0.0, 0.0, side * 0.03)
			var pane := _make_box_mi("QuarterWindow_%d_%d" % [int(side + 1), wi], Vector3(0.46, 0.52, 0.06), wp, mat_glass)
			super_node.add_child(pane)
			# Wooden window frame & cross mullions
			_append_beam_box(st_rail, wp + Vector3(-0.24, -0.27, side * 0.02), wp + Vector3(0.24, -0.27, side * 0.02), 0.06, 0.06)
			_append_beam_box(st_rail, wp + Vector3(-0.24, 0.27, side * 0.02), wp + Vector3(0.24, 0.27, side * 0.02), 0.06, 0.06)
			_append_beam_box(st_rail, wp + Vector3(0.0, -0.26, side * 0.03), wp + Vector3(0.0, 0.26, side * 0.03), 0.04, 0.04)

	# 3 leaded stern transom windows + carved taffrail crown
	for sw in [-0.62, 0.0, 0.62]:
		var swp := Vector3(stern_x + 0.32, 3.02, sw)
		super_node.add_child(_make_box_mi("SternWindow_%d" % int(sw * 10), Vector3(0.08, 0.58, 0.44), swp, mat_glass))
		_append_beam_box(st_rail, swp + Vector3(0.04, -0.30, -0.24), swp + Vector3(0.04, 0.30, -0.24), 0.07, 0.07)
		_append_beam_box(st_rail, swp + Vector3(0.04, -0.30, 0.24), swp + Vector3(0.04, 0.30, 0.24), 0.07, 0.07)
		_append_beam_box(st_rail, swp + Vector3(0.04, 0.0, -0.24), swp + Vector3(0.04, 0.0, 0.24), 0.05, 0.05)
	_append_beam_box(st_rail, Vector3(stern_x + 0.38, 3.74, -1.26), Vector3(stern_x + 0.38, 3.74, 1.26), 0.14, 0.16)
	_append_beam_box(st_rail, Vector3(stern_x + 0.38, 4.30, -1.22), Vector3(stern_x + 0.38, 4.30, 1.22), 0.12, 0.14)

	# Broken midship cargo hatch coaming + half-collapsed wooden grating
	var hx := _station_x(0.44)
	var hy := _deck_y(0.44) + 0.14
	_append_beam_box(st_rail, Vector3(hx - 1.15, hy, -0.66), Vector3(hx + 1.15, hy, -0.66), 0.14, 0.22)
	_append_beam_box(st_rail, Vector3(hx - 1.15, hy, 0.66), Vector3(hx + 1.15, hy, 0.66), 0.14, 0.22)
	_append_beam_box(st_rail, Vector3(hx - 1.15, hy, -0.66), Vector3(hx - 1.15, hy, 0.66), 0.14, 0.22)
	_append_beam_box(st_rail, Vector3(hx + 1.15, hy, -0.66), Vector3(hx + 1.15, hy, 0.66), 0.14, 0.22)
	for gi in range(5):
		var gx := lerpf(hx - 0.95, hx + 0.25, float(gi) / 4.0)
		_append_beam_box(st_rail, Vector3(gx, hy + 0.05, -0.60), Vector3(gx + 0.08, hy - 0.14, 0.56), 0.06, 0.05)

	st_rail.generate_normals(); st_rail.generate_tangents()
	var mi_rail := MeshInstance3D.new(); mi_rail.name = "BalustradeAndHatchCoaming"
	mi_rail.mesh = st_rail.commit(); mi_rail.material_override = mat_wales
	mi_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	super_node.add_child(mi_rail)

	# Wrought-iron admiral stern lantern cage tilted heroically on stern taffrail
	var lan_pos := Vector3(stern_x + 0.68, 4.62, 0.0)
	CoastalKit.add_oriented_cyl(super_node, Vector3(stern_x + 0.36, 4.18, 0.0), lan_pos + Vector3(0.0, -0.22, 0.0), 0.04, 0.03, mat_iron, 6, true, "SternLanternBracket")
	var lan_cap := MeshInstance3D.new(); lan_cap.name = "SternLanternCage"
	var lcm := CylinderMesh.new(); lcm.top_radius = 0.24; lcm.bottom_radius = 0.16; lcm.height = 0.54; lcm.radial_segments = 6
	lan_cap.mesh = lcm; lan_cap.material_override = mat_iron; lan_cap.position = lan_pos; lan_cap.rotation = Vector3(0.12, 0.0, -0.16)
	super_node.add_child(lan_cap)

# ------------------------------------------------------------------------------
# 4. Splintered Masts, Fighting Top (Cofa), Broken Yardarm, Ratlines & Tattered Sail
# ------------------------------------------------------------------------------
static func _build_masts_spars_and_rigging(
	root: Node3D,
	mat_mast: Material,
	mat_wales: Material,
	mat_splinter: Material,
	mat_iron: Material,
	mat_cordage: Material,
	mat_sail: Material
) -> void:
	var rig_node := Node3D.new()
	rig_node.name = "MastsAndRigging"
	root.add_child(rig_node)

	# A. Hero Splintered Mainmast rising with dramatic aft rake & iron mast-bands
	var mm_base := Vector3(0.55, _deck_y(0.54) - 0.25, 0.0)
	var mm_top := Vector3(1.12, 8.35, -0.28)
	CoastalKit.add_oriented_cyl(rig_node, mm_base, mm_top, 0.26, 0.145, mat_mast, 10, true, "BrokenMainMast")
	# Jagged wood-splinter crown at snapped masthead (NO blunt flat cylinder top!)
	for si in range(5):
		var a := float(si) * (TAU / 5.0) + 0.3
		var sp_len := 0.45 + fmod(float(si) * 0.37, 0.55)
		var sb := mm_top + Vector3(cos(a) * 0.09, -0.18, sin(a) * 0.09)
		var st := mm_top + Vector3(cos(a) * 0.04, sp_len, sin(a) * 0.04)
		CoastalKit.add_oriented_cyl(rig_node, sb, st, 0.065, 0.014, mat_splinter, 5, true, "MainMastSplinter_%d" % si)
	# Iron mast hoops banding the mainmast
	for hi in range(5):
		var ht := lerpf(0.18, 0.78, float(hi) / 4.0)
		var hp := mm_base.lerp(mm_top, ht)
		var hr := lerpf(0.24, 0.17, ht)
		var hoop := MeshInstance3D.new(); hoop.name = "MastHoop_%d" % hi
		var hm := CylinderMesh.new(); hm.top_radius = hr + 0.02; hm.bottom_radius = hr + 0.02; hm.height = 0.08; hm.radial_segments = 10
		hoop.mesh = hm; hoop.material_override = mat_iron; hoop.position = hp; hoop.rotation = Vector3(-0.04, 0.0, -0.08)
		rig_node.add_child(hoop)

	# Tilted Wooden Crow's Nest / Fighting Top (Cofa) perched on trestletrees at y ~ 6.1m!
	var cofa_pos := mm_base.lerp(mm_top, 0.68)
	var cofa := Node3D.new(); cofa.name = "CrowsNestPlatform"
	cofa.position = cofa_pos; cofa.rotation = Vector3(0.08, 0.14, -0.12)
	rig_node.add_child(cofa)
	cofa.add_child(_make_box_mi("CofaDeck", Vector3(1.26, 0.12, 1.48), Vector3.ZERO, mat_wales))
	cofa.add_child(_make_box_mi("CofaRimA", Vector3(1.30, 0.32, 0.10), Vector3(0.0, 0.20, 0.70), mat_mast))
	cofa.add_child(_make_box_mi("CofaRimB", Vector3(1.30, 0.32, 0.10), Vector3(0.0, 0.20, -0.70), mat_mast))
	cofa.add_child(_make_box_mi("CofaRimC", Vector3(0.10, 0.32, 1.44), Vector3(-0.62, 0.20, 0.0), mat_mast))
	cofa.add_child(_make_box_mi("CofaRimD", Vector3(0.10, 0.24, 1.10), Vector3(0.62, 0.16, -0.12), mat_mast))

	# B. Angled Broken Main Yardarm lashed below the crow's nest (with splintered tip!)
	var y_center := mm_base.lerp(mm_top, 0.56) + Vector3(-0.18, 0.0, 0.18)
	var yard_l := y_center + Vector3(-2.65, -0.92, 1.55)
	var yard_r := y_center + Vector3(2.35, 0.84, -1.35)
	CoastalKit.add_oriented_cyl(rig_node, yard_l, yard_r, 0.075, 0.095, mat_mast, 8, true, "BrokenMainYardarm")
	CoastalKit.add_oriented_cyl(rig_node, yard_l, yard_l + Vector3(-0.42, -0.22, 0.22), 0.06, 0.015, mat_splinter, 5, false, "YardSplinter")

	# C. Snapped Foremast Stump near bow + fallen broken upper foremast spar draped across the gunwale!
	var fm_base := Vector3(-3.35, _deck_y(0.25) - 0.15, 0.0)
	var fm_top := Vector3(-3.62, 4.45, 0.12)
	CoastalKit.add_oriented_cyl(rig_node, fm_base, fm_top, 0.21, 0.15, mat_mast, 9, true, "SnappedForemastStump")
	for fi in range(4):
		var fa := float(fi) * (TAU / 4.0) + 0.5
		CoastalKit.add_oriented_cyl(rig_node, fm_top + Vector3(cos(fa) * 0.08, -0.14, sin(fa) * 0.08), fm_top + Vector3(cos(fa) * 0.03, 0.42 + float(fi % 2) * 0.26, sin(fa) * 0.03), 0.055, 0.012, mat_splinter, 5, false, "ForeSplinter_%d" % fi)
	# Fallen snapped topmast resting diagonally from foremast stump down onto the seaward rail & water!
	var fallen_a := Vector3(-3.45, 2.90, 0.24)
	var fallen_b := Vector3(-1.35, 1.15, 2.75)
	CoastalKit.add_oriented_cyl(rig_node, fallen_a, fallen_b, 0.12, 0.065, mat_mast, 8, true, "FallenForeSpar")

	# D. Sweeping Weathered Bowsprit extending heroically from the prow cutwater (-X)
	var bs_base := Vector3(-5.15, 2.48, 0.0)
	var bs_tip := Vector3(-10.15, 4.18, 0.0)
	CoastalKit.add_oriented_cyl(rig_node, bs_base, bs_tip, 0.18, 0.075, mat_mast, 9, true, "SweepingBowsprit")
	CoastalKit.add_oriented_cyl(rig_node, Vector3(-7.65, 3.25, -0.95), Vector3(-7.65, 3.38, 0.95), 0.055, 0.055, mat_wales, 6, true, "SpritsailYard")

	# E. Mizzen Stump on the raised quarterdeck (+X) for authentic 3-mast / 2.5-mast caravel silhouette
	var miz_base := Vector3(4.45, _deck_y(0.84) - 0.10, 0.0)
	var miz_top := Vector3(4.92, 6.25, -0.15)
	CoastalKit.add_oriented_cyl(rig_node, miz_base, miz_top, 0.16, 0.095, mat_mast, 8, true, "BrokenMizzenMast")
	CoastalKit.add_oriented_cyl(rig_node, Vector3(4.62, 4.95, 0.0), Vector3(6.95, 3.95, 0.45), 0.065, 0.045, mat_wales, 6, true, "MizzenLateenSpar")

	# F. Authentic Hemp Shrouds, Ratline Ladders (Obenques y Flechastes), Chainwales & Stays!
	#    (Named strictly without "Rope" so 3D->2D capture preserves 100% of rigging lines!)
	var st_rig := SurfaceTool.new(); st_rig.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		# Projecting chainwale timber shelf outside the hull
		var cw_u := 0.56
		var cw_p := _hull_point(cw_u, 0.88, side) + Vector3(0.0, 0.0, side * 0.20)
		rig_node.add_child(_make_box_mi("Chainwale_%d" % int(side + 1), Vector3(1.55, 0.12, 0.36), cw_p, mat_wales))
		var shroud_bots: Array[Vector3] = []
		var shroud_tops: Array[Vector3] = []
		for shi in range(4):
			var sx := lerpf(cw_p.x - 0.62, cw_p.x + 0.62, float(shi) / 3.0)
			var bot_p := Vector3(sx, cw_p.y + 0.06, cw_p.z + side * 0.10)
			var top_p := cofa_pos + Vector3(lerpf(-0.22, 0.22, float(shi) / 3.0), -0.12, side * 0.24)
			shroud_bots.append(bot_p)
			shroud_tops.append(top_p)
			_append_cable(st_rig, bot_p, top_p, 0.026, 0.04)
		# Horizontal ratline ladder rungs across the 4 shrouds
		for rung_i in range(1, 10):
			var rt := float(rung_i) / 10.5
			var ra := shroud_bots[0].lerp(shroud_tops[0], rt)
			var rb := shroud_bots[3].lerp(shroud_tops[3], rt)
			_append_cable(st_rig, ra, rb, 0.015, 0.015)

	# Heavy forestay, mainstay, backstays, bowsprit bobstay & slack draped broken lines
	var stays := [
		[cofa_pos + Vector3(-0.15, -0.05, 0.0), bs_tip.lerp(bs_base, 0.25), 0.034, 0.22],
		[cofa_pos + Vector3(-0.12, 0.10, 0.0), fm_top + Vector3(0.0, -0.35, 0.0), 0.030, 0.18],
		[fm_top + Vector3(-0.08, -0.28, 0.0), bs_tip + Vector3(0.45, -0.14, 0.0), 0.026, 0.26],
		[Vector3(-HALF_LEN - 0.45, 1.32, 0.0), bs_tip + Vector3(1.10, -0.36, 0.0), 0.032, 0.08],
		[cofa_pos + Vector3(0.18, -0.08, 0.0), miz_top + Vector3(-0.05, -0.30, 0.0), 0.026, 0.24],
		[miz_top + Vector3(0.10, -0.25, 0.0), Vector3(HALF_LEN + 0.25, 4.18, 0.88), 0.024, 0.20],
		[miz_top + Vector3(0.10, -0.25, 0.0), Vector3(HALF_LEN + 0.25, 4.18, -0.88), 0.024, 0.20],
		[yard_l.lerp(yard_r, 0.16), Vector3(-1.45, 2.25, 1.68), 0.020, 0.42],
		[yard_l.lerp(yard_r, 0.84), Vector3(3.15, 2.65, -1.65), 0.020, 0.36],
		# Broken slack rigging line trailing into the surf
		[mm_top + Vector3(0.0, -0.45, 0.0), Vector3(-0.65, 0.40, 2.45), 0.020, 0.65],
	]
	for st_def in stays:
		_append_cable(st_rig, st_def[0], st_def[1], float(st_def[2]), float(st_def[3]))

	st_rig.generate_normals(); st_rig.generate_tangents()
	var mi_rig := MeshInstance3D.new(); mi_rig.name = "RiggingShroudsAndStays"
	mi_rig.mesh = st_rig.commit(); mi_rig.material_override = mat_cordage
	mi_rig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig_node.add_child(mi_rig)

	# G. High-Subdivision Draped & Torn Salt-Stained Canvas Sail hanging organically from the broken main yardarm!
	var sail_mesh := _build_draped_tattered_sail_mesh(yard_l.lerp(yard_r, 0.08), yard_l.lerp(yard_r, 0.90), 2.55)
	var mi_sail := MeshInstance3D.new()
	mi_sail.name = "WreckTatteredSail"
	mi_sail.mesh = sail_mesh
	mi_sail.material_override = mat_sail
	mi_sail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	rig_node.add_child(mi_sail)

	# Secondary smaller frayed mizzen sail remnant clinging to the lateen spar
	var miz_sail_mesh := _build_draped_tattered_sail_mesh(Vector3(4.78, 4.88, 0.04), Vector3(6.65, 4.08, 0.38), 1.42)
	var mi_msail := MeshInstance3D.new()
	mi_msail.name = "WreckTatteredMizzenSail"
	mi_msail.mesh = miz_sail_mesh
	mi_msail.material_override = mat_sail
	mi_msail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	rig_node.add_child(mi_msail)

# ------------------------------------------------------------------------------
# 5. Wrought-Iron Anchor, Capstan, Deck Clutter & Floating Splintered Wreckage
# ------------------------------------------------------------------------------
static func _build_ironwork_anchor_and_clutter(
	root: Node3D,
	mat_iron: Material,
	mat_hull: Material,
	mat_deck: Material,
	mat_cordage: Material
) -> void:
	var clut := Node3D.new()
	clut.name = "DeckClutterAndIronwork"
	root.add_child(clut)

	# Heavy Wrought-Iron Admiralty Anchor lashed against the seaward prow cathead (-X/+Z)!
	var anc := Node3D.new(); anc.name = "WreckIronAnchor"
	anc.position = Vector3(-5.05, 1.92, 1.34)
	anc.rotation = Vector3(0.18, 0.25, -0.32)
	clut.add_child(anc)
	CoastalKit.add_oriented_cyl(anc, Vector3(0.0, 0.65, 0.0), Vector3(0.0, -0.78, 0.0), 0.06, 0.07, mat_iron, 7, true, "AnchorShank")
	anc.add_child(_make_box_mi("AnchorStock", Vector3(0.95, 0.14, 0.14), Vector3(0.0, 0.48, 0.0), mat_hull))
	CoastalKit.add_oriented_cyl(anc, Vector3(-0.56, -0.46, 0.0), Vector3(0.0, -0.78, 0.0), 0.03, 0.07, mat_iron, 6, true, "AnchorFlukeL")
	CoastalKit.add_oriented_cyl(anc, Vector3(0.56, -0.46, 0.0), Vector3(0.0, -0.78, 0.0), 0.03, 0.07, mat_iron, 6, true, "AnchorFlukeR")

	# Wooden Ship's Capstan on the quarterdeck
	var cap_pos := Vector3(2.85, _deck_y(0.71) + 0.42, 0.0)
	var cap := MeshInstance3D.new(); cap.name = "ShipCapstan"
	var cm := CylinderMesh.new(); cm.top_radius = 0.34; cm.bottom_radius = 0.42; cm.height = 0.86; cm.radial_segments = 10
	cap.mesh = cm; cap.material_override = mat_hull; cap.position = cap_pos
	clut.add_child(cap)
	var cap_head := MeshInstance3D.new(); cap_head.name = "CapstanHead"
	var chm := CylinderMesh.new(); chm.top_radius = 0.46; chm.bottom_radius = 0.46; chm.height = 0.22; chm.radial_segments = 10
	cap_head.mesh = chm; cap_head.material_override = mat_iron; cap_head.position = cap_pos + Vector3(0.0, 0.44, 0.0)
	clut.add_child(cap_head)

	# Ship's wheel silhouette behind quarterdeck railing
	var wh_pos := Vector3(5.35, _deck_y(0.90) + 0.68, 0.0)
	var wh := MeshInstance3D.new(); wh.name = "ShipsWheelRim"
	var wm := TorusMesh.new(); wm.inner_radius = 0.42; wm.outer_radius = 0.50; wm.rings = 14; wm.ring_segments = 6
	wh.mesh = wm; wh.material_override = mat_hull; wh.position = wh_pos; wh.rotation = Vector3(0.0, 0.0, PI * 0.5)
	clut.add_child(wh)
	for spi in range(4):
		var a := float(spi) * PI * 0.25
		CoastalKit.add_oriented_cyl(clut, wh_pos + Vector3(0.0, -cos(a) * 0.62, -sin(a) * 0.62), wh_pos + Vector3(0.0, cos(a) * 0.62, sin(a) * 0.62), 0.025, 0.025, mat_hull, 5, false)

	# Slumped weathered cargo barrels & splintered crates on the leaning deck
	for b_cfg in [
		[Vector3(-1.85, _deck_y(0.36) + 0.34, 0.92), Vector3(0.18, 0.4, 0.08)],
		[Vector3(-1.32, _deck_y(0.40) + 0.26, 1.05), Vector3(1.48, 0.8, 0.12)],
		[Vector3(2.05, _deck_y(0.65) + 0.34, 0.88), Vector3(0.05, 0.2, -0.14)],
	]:
		var bar := MeshInstance3D.new(); bar.name = "DeckCargoBarrel"
		var bm := CylinderMesh.new(); bm.top_radius = 0.25; bm.bottom_radius = 0.25; bm.height = 0.68; bm.radial_segments = 9
		bar.mesh = bm; bar.material_override = mat_hull
		bar.position = b_cfg[0]; bar.rotation = b_cfg[1]
		clut.add_child(bar)

	clut.add_child(_make_box_mi("DeckCargoCrateA", Vector3(0.76, 0.62, 0.68), Vector3(-2.45, _deck_y(0.31) + 0.30, -0.78), mat_deck, Vector3(0.0, 0.32, 0.0)))
	clut.add_child(_make_box_mi("DeckCargoCrateB", Vector3(0.58, 0.50, 0.54), Vector3(1.58, _deck_y(0.62) + 0.26, -0.82), mat_deck, Vector3(0.0, -0.44, 0.0)))

	# Coiled deck hawser line
	var coil := MeshInstance3D.new(); coil.name = "DeckHawserCoil"
	var tm := TorusMesh.new(); tm.inner_radius = 0.22; tm.outer_radius = 0.38; tm.rings = 12; tm.ring_segments = 6
	coil.mesh = tm; coil.material_override = mat_cordage
	coil.position = Vector3(-4.15, _deck_y(0.19) + 0.10, 0.52)
	clut.add_child(coil)

	# Half-submerged splintered oak debris timbers washed alongside the hull in the reef shallows
	for d_cfg in [
		[Vector3(-3.8, 0.04, 2.85), Vector3(2.4, 0.08, 0.24), Vector3(0.06, 0.42, -0.05)],
		[Vector3(1.8, -0.06, 3.15), Vector3(2.8, 0.09, 0.28), Vector3(-0.04, -0.28, 0.07)],
		[Vector3(-0.6, 0.14, 2.45), Vector3(1.9, 0.07, 0.22), Vector3(0.12, 0.85, -0.08)],
	]:
		clut.add_child(_make_box_mi("WreckFlotsamPlank", d_cfg[1], d_cfg[0], mat_hull, d_cfg[2]))

# ------------------------------------------------------------------------------
# Geometry & Mesh Primitives
# ------------------------------------------------------------------------------
static func _build_draped_tattered_sail_mesh(top_a: Vector3, top_b: Vector3, drop_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 18
	var nv := 10
	var pts: Array = []
	for iv in range(nv + 1):
		var v := float(iv) / float(nv)
		var row: Array[Vector3] = []
		for iu in range(nu + 1):
			var u := float(iu) / float(nu)
			var p_top := top_a.lerp(top_b, u)
			# Asymmetric wind-caught drape: hangs lower on the torn middle-left and gathers slightly toward yard ends
			var span_env := 0.72 + 0.38 * sin(u * PI)
			var sag := drop_h * v * span_env
			var billow := sin(v * PI * 0.88) * (0.48 + 0.18 * sin(u * 14.0))
			var wind_drift := Vector3(-0.32 * v, -sag, 0.55 * billow + 0.18 * v)
			# Crisp natural fabric folds running vertically down the canvas
			var fold := sin(u * TAU * 4.5 + v * 1.4) * 0.11 * v
			row.append(p_top + wind_drift + Vector3(fold * 0.4, 0.0, fold))
		pts.append(row)

	for iv in range(nv):
		var v0 := float(iv) / float(nv)
		var v1 := float(iv + 1) / float(nv)
		for iu in range(nu):
			var u0 := float(iu) / float(nu)
			var u1 := float(iu + 1) / float(nu)
			_add_quad_uv(st, pts[iv][iu], pts[iv][iu + 1], pts[iv + 1][iu + 1], pts[iv + 1][iu], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _append_cable(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sag: float) -> void:
	var segs := 6
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var cur := a.lerp(b, t) - Vector3(0.0, sin(t * PI) * sag, 0.0)
		_append_beam_box(st, prev, cur, r * 2.0, r * 2.0)
		prev = cur

static func _append_beam_box(st: SurfaceTool, a: Vector3, b: Vector3, width: float, height: float) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.01:
		return
	var fwd := d / length
	var up_ref := Vector3.UP if absf(fwd.y) < 0.94 else Vector3.RIGHT
	var side := fwd.cross(up_ref).normalized() * (width * 0.5)
	var up := side.normalized().cross(fwd).normalized() * (height * 0.5)
	var a0 := a - side - up; var a1 := a + side - up; var a2 := a + side + up; var a3 := a - side + up
	var b0 := b - side - up; var b1 := b + side - up; var b2 := b + side + up; var b3 := b - side + up
	var ulen := length * 0.65
	_add_quad_uv(st, a0, b0, b3, a3, Vector2(0, 0), Vector2(ulen, 0), Vector2(ulen, 1), Vector2(0, 1))
	_add_quad_uv(st, a1, a2, b2, b1, Vector2(0, 0), Vector2(0, 1), Vector2(ulen, 1), Vector2(ulen, 0))
	_add_quad_uv(st, a3, b3, b2, a2, Vector2(0, 0), Vector2(ulen, 0), Vector2(ulen, 1), Vector2(0, 1))
	_add_quad_uv(st, a0, a1, b1, b0, Vector2(0, 0), Vector2(0, 1), Vector2(ulen, 1), Vector2(ulen, 0))
	_add_quad_uv(st, a0, a3, a2, a1, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
	_add_quad_uv(st, b0, b1, b2, b3, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))

static func _add_quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2) -> void:
	st.set_uv(uva); st.add_vertex(a)
	st.set_uv(uvb); st.add_vertex(b)
	st.set_uv(uvc); st.add_vertex(c)
	st.set_uv(uva); st.add_vertex(a)
	st.set_uv(uvc); st.add_vertex(c)
	st.set_uv(uvd); st.add_vertex(d)

static func _add_thick_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, off: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(0, 1)); st.add_vertex(b)
	st.set_uv(Vector2(1, 0.5)); st.add_vertex(c)
	var a2 := a + off; var b2 := b + off; var c2 := c + off
	st.set_uv(Vector2(0, 0)); st.add_vertex(a2)
	st.set_uv(Vector2(1, 0.5)); st.add_vertex(c2)
	st.set_uv(Vector2(0, 1)); st.add_vertex(b2)

static func _make_box_mi(node_name: String, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.material_override = mat
	mi.position = pos; mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

# ------------------------------------------------------------------------------
# AAA PBR Marine Timber, Rusted Iron, Cabin Glass & Tattered Sail Shaders
# ------------------------------------------------------------------------------
static func _create_weathered_ship_timber_shader(sea_y: float, dark_oak: Color, bleach_oak: Color, plank_strength: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D tex_wood : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D norm_wood : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 oak_dark : source_color = vec3(0.32, 0.25, 0.18);
uniform vec3 oak_bleach : source_color = vec3(0.56, 0.51, 0.44);
uniform float sea_level_y = -0.25;
uniform float plank_contrast = 1.0;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 puv = UV * vec2(1.35, 1.65);
	vec3 wtex = texture(tex_wood, puv).rgb;
	vec3 wtex2 = texture(tex_wood, puv * 2.3 + vec2(0.41, 0.19)).rgb;
	vec3 wood_raw = mix(wtex, wtex2, 0.32);
	float luma = dot(wood_raw, vec3(0.299, 0.587, 0.114));

	// Authentic horizontal carvel plank strakes + staggered caulked butt joints + individual board tone variation
	float row_id = floor(UV.y * 5.5);
	float row_f = fract(UV.y * 5.5);
	float seam_h = (1.0 - smoothstep(0.02, 0.095, row_f)) + smoothstep(0.905, 0.98, row_f);
	float butt_x = fract(UV.x * 1.4 + hash21(vec2(row_id, 3.7)) * 4.0);
	float butt_id = floor(UV.x * 1.4 + hash21(vec2(row_id, 3.7)) * 4.0);
	float seam_v = (1.0 - smoothstep(0.008, 0.028, butt_x)) + smoothstep(0.972, 0.992, butt_x);
	float plank_var = hash21(vec2(row_id * 3.1, butt_id * 7.3));
	float caulk = clamp(max(seam_h, seam_v * 0.80) * plank_contrast, 0.0, 1.0);

	// Weather-beaten maritime timber palette (aged walnut + drift silver-oak, NEVER toy orange!)
	float grain_var = vnoise(wpos.xz * 2.4 + vec2(wpos.y * 4.2));
	vec3 board_col = mix(oak_dark * 0.72, oak_bleach, clamp(plank_var * 0.58 + grain_var * 0.42, 0.0, 1.0));
	vec3 col = board_col * mix(0.68, 1.24, luma);
	// Dark tarred caulk seams + nail-row rust micro-stains at plank butts
	col = mix(col, vec3(0.05, 0.04, 0.035), caulk * 0.84);
	// Sun-bleached driftwood silver patina on upper wind-exposed surfaces
	float sun_bleach = smoothstep(0.25, 0.85, wnrm.y) * smoothstep(1.2, 4.2, wpos.y - sea_level_y);
	col = mix(col, oak_bleach * vec3(1.06, 1.08, 1.08), sun_bleach * 0.44);

	// Waterline brine soaking, green-brown marine kelp slime & pale barnacle crust near sea_level_y!
	float h_sea = wpos.y - sea_level_y;
	float wave_n = (vnoise(wpos.xz * 1.4) - 0.5) * 0.28;
	float wet_band = 1.0 - smoothstep(-0.08, 0.95, h_sea + wave_n);
	float algae_band = (1.0 - smoothstep(-0.12, 0.72, h_sea + wave_n * 0.7)) * smoothstep(0.32, 0.76, vnoise(wpos.xz * 3.2 + wpos.y * 2.8));
	float barnacle = smoothstep(-0.18, 0.14, h_sea) * (1.0 - smoothstep(0.36, 0.78, h_sea)) * smoothstep(0.66, 0.86, vnoise(wpos.xz * 9.5 + wpos.y * 8.2));
	vec3 moss_tex = texture(tex_moss, wpos.xz * 0.65).rgb;

	col = mix(col, col * vec3(0.38, 0.42, 0.44), wet_band * 0.82);
	col = mix(col, moss_tex * vec3(0.28, 0.42, 0.26), algae_band * 0.72);
	col = mix(col, vec3(0.68, 0.67, 0.61), barnacle * 0.58);

	// Rain wetness & coastal frost integration
	float eff_wet = clamp(max(wet_band, wetness * 0.85), 0.0, 1.0);
	col = mix(col, col * vec3(0.66, 0.70, 0.76), wetness * (1.0 - wet_band * 0.5) * 0.75);
	col = mix(col, vec3(0.84, 0.88, 0.92), snow_cover * smoothstep(0.45, 0.85, wnrm.y) * 0.55);

	ALBEDO = col;
	NORMAL_MAP = texture(norm_wood, puv * 1.2).rgb;
	NORMAL_MAP_DEPTH = 0.88;
	ROUGHNESS = clamp(mix(0.84, 0.24, eff_wet) + barnacle * 0.18 + caulk * 0.10, 0.22, 0.96);
	SPECULAR = mix(0.28, 0.56, eff_wet);
	METALLIC = 0.03;
	AO = clamp(1.0 - caulk * 0.45 - wet_band * 0.18, 0.40, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("oak_dark", dark_oak)
	mat.set_shader_parameter("oak_bleach", bleach_oak)
	mat.set_shader_parameter("sea_level_y", sea_y)
	mat.set_shader_parameter("plank_contrast", plank_strength)
	var tw := MatKit.load_tex("oak-v4.webp")
	var nw := MatKit.load_tex("wood-normal-v1.png")
	var tm := MatKit.load_tex("moss.jpg")
	if tw: mat.set_shader_parameter("tex_wood", tw)
	if nw: mat.set_shader_parameter("norm_wood", nw)
	if tm: mat.set_shader_parameter("tex_moss", tm)
	MatKit._exposed_shaders.append(mat)
	return mat

static func _create_tattered_sail_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D tex_linen : source_color, filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	// Subtle organic coastal breeze billow along the lower free hem (UV.y > 0.15)
	float sway = sin(TIME * 2.1 + UV.x * 7.5 + UV.y * 3.2) * 0.09 + cos(TIME * 3.4 - UV.x * 11.0) * 0.035;
	VERTEX.z += sway * smoothstep(0.08, 0.92, UV.y);
}

void fragment() {
	// Organic torn scalloped lower hem & weathered vertical wind rips (real alpha cutout!)
	float rip_noise = vnoise(vec2(UV.x * 11.0, 1.7)) * 0.42 + vnoise(vec2(UV.x * 26.0, 4.3)) * 0.24;
	float bottom_cut = 0.62 + rip_noise * 0.45 - 0.18 * sin(UV.x * 9.4 + 0.6);
	float hole1 = smoothstep(0.09, 0.03, length((UV - vec2(0.32, 0.56)) * vec2(1.0, 0.72)));
	float hole2 = smoothstep(0.075, 0.025, length((UV - vec2(0.71, 0.48)) * vec2(1.0, 0.65)));
	float side_fray = smoothstep(0.0, 0.055, UV.x + (vnoise(vec2(0.0, UV.y * 16.0)) - 0.5) * 0.06)
		* smoothstep(0.0, 0.055, (1.0 - UV.x) + (vnoise(vec2(5.0, UV.y * 16.0)) - 0.5) * 0.06);
	float keep_mask = (1.0 - smoothstep(bottom_cut - 0.04, bottom_cut + 0.015, UV.y)) * (1.0 - max(hole1, hole2)) * side_fray;
	if (keep_mask < 0.35) {
		discard;
	}

	vec3 lin = texture(tex_linen, UV * vec2(3.5, 2.8)).rgb;
	// Stitched horizontal reef-band & vertical cloth panel seams
	float seam_v = 1.0 - smoothstep(0.015, 0.05, abs(fract(UV.x * 5.0) - 0.5));
	float seam_h = 1.0 - smoothstep(0.015, 0.045, abs(fract(UV.y * 3.0) - 0.5));
	float stain = vnoise(UV * vec2(6.0, 4.5));
	vec3 base_cloth = mix(vec3(0.56, 0.50, 0.40), vec3(0.39, 0.35, 0.29), stain * 0.68 + UV.y * 0.32);
	// Salt-mildew darkening near torn frayed hem
	float edge_fray = smoothstep(bottom_cut - 0.18, bottom_cut, UV.y);
	vec3 col = base_cloth * mix(0.80, 1.12, dot(lin, vec3(0.333)));
	col = mix(col, col * vec3(0.52, 0.49, 0.43), clamp(max(seam_v, seam_h) * 0.48 + edge_fray * 0.56, 0.0, 0.82));
	col = mix(col, col * vec3(0.65, 0.70, 0.76), wetness * 0.70);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.55, wetness);
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var tl := MatKit.load_tex("linen-v4.webp")
	if tl: mat.set_shader_parameter("tex_linen", tl)
	MatKit._exposed_shaders.append(mat)
	return mat

static func _create_rusted_iron_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#342c28")
	mat.metallic = 0.74
	mat.roughness = 0.52
	var nm := MatKit.load_tex("metal-normal-v1.png")
	if nm:
		mat.normal_enabled = true
		mat.normal_texture = nm
		mat.normal_scale = 0.55
	MatKit.register_exposed(mat)
	return mat

static func _create_cabin_glass_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#18252c")
	mat.metallic = 0.18
	mat.roughness = 0.22
	mat.metallic_specular = 0.72
	mat.rim_enabled = true
	mat.rim = 0.28
	return mat
