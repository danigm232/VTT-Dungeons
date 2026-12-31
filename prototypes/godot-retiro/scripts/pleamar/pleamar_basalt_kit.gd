class_name PleamarBasaltKit
extends RefCounted

## Generador procedural modular de arquitectura volcánica de basalto gris oscuro (6 caras)
## para Las Cuevas de Pleamar (Godot 4.7.2 Forward+ · optimizado para GeForce MX350 con MultiMesh).
## Incluye:
## - Prismas hexagonales escalonados con repisas/apoyos naturales (paredes escalables sin CD)
## - Arcos colgantes de columnas hexagonales (boca de 12 m de B1 y túneles de 4,5 m)
## - Pasarelas hundidas de cabezas hexagonales de basalto (1,5 m de ancho)
## - Escaleras naturales de columnas de basalto con colisionadores transitables suaves

static func make_basalt_material(tint: Color = Color("#3e444c"), roughness_val: float = 0.86, wet_sea_y: float = 0.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.24, 0.27, 0.30, 1.0);
uniform vec4 wet_tint : source_color = vec4(0.08, 0.11, 0.14, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.19, 0.29, 0.17, 1.0);
uniform float base_roughness : hint_range(0.05, 1.0) = 0.86;
uniform float sea_level_y = 0.0;
uniform float allow_coastal_moss : hint_range(0.0, 1.0) = 0.0;
uniform vec3 cutaway_cam_dir = vec3(0.0, 0.42, 0.90);
uniform vec3 cutaway_focus = vec3(0.0, -9999.0, 0.0);
uniform float cutaway_radius = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec4 v_inst_color;

float bayer4x4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	const float m[16] = float[16](
		0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
		3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[x + y * 4];
}

vec3 triplanar_sample(sampler2D tex, vec3 wp, vec3 blend, float sc) {
	return texture(tex, wp.zy * sc).rgb * blend.x
		+ texture(tex, wp.xz * sc).rgb * blend.y
		+ texture(tex, wp.xy * sc).rgb * blend.z;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Corte arquitectónico suave en vértices: rebaja limpiamente las columnas situadas entre la cámara y la sala enfocada
	if (cutaway_radius > 0.1 && cutaway_focus.y > -900.0 && VERTEX.y > 0.15) {
		vec3 delta = wp - cutaway_focus;
		float along = dot(vec2(delta.x, delta.z), normalize(vec2(cutaway_cam_dir.x, cutaway_cam_dir.z) + vec2(0.0001)));
		if (along > 2.2) {
			vec2 fwd2 = normalize(vec2(cutaway_cam_dir.x, cutaway_cam_dir.z) + vec2(0.0001));
			float lat = abs(delta.x * fwd2.y - delta.z * fwd2.x);
			float mask_lat = 1.0 - smoothstep(cutaway_radius * 0.68, cutaway_radius * 1.28, lat);
			float mask_fwd = smoothstep(2.2, 6.0, along) * (1.0 - smoothstep(32.0, 48.0, along));
			float cut_w = mask_lat * mask_fwd;
			if (cut_w > 0.01) {
				float max_y = cutaway_focus.y + mix(14.0, 1.15, cut_w);
				if (wp.y > max_y) {
					wp.y = max_y;
					VERTEX = ( inverse(MODEL_MATRIX) * vec4(wp, 1.0) ).xyz;
				}
			}
		}
	}
	v_world_pos = wp;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_inst_color = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_norm);
	vec3 blend = pow(abs(wn), vec3(3.5));
	blend /= max(0.0001, blend.x + blend.y + blend.z);

	vec3 tex_a = triplanar_sample(albedo_tex, v_world_pos, blend, 0.24);
	vec3 tex_b = triplanar_sample(albedo_tex, v_world_pos + vec3(2.3, 1.1, -1.7), blend, 0.85);
	float lum = dot(tex_a * 0.58 + tex_b * 0.42, vec3(0.299, 0.587, 0.114));

	// Grietas horizontales de enfriamiento del basalto (apoyos de manos y pies escalables)
	float step_groove = pow(abs(sin(v_world_pos.y * 4.188 + v_inst_color.r * 6.28)), 10.0);
	float edge_bevel = smoothstep(0.35, 0.92, wn.y) * 0.16;

	vec3 base_col = base_tint.rgb * v_inst_color.rgb * mix(0.64, 1.28, lum);
	base_col *= (1.0 - step_groove * 0.34);
	base_col += vec3(edge_bevel * 0.48);

	// Banda húmeda mareal dinámica ligada a sea_level_y (Pleamar / Bajamar)
	float h_sea = v_world_pos.y - sea_level_y;
	float wet_band = 1.0 - smoothstep(-0.15, 1.55, h_sea);
	base_col = mix(base_col, mix(base_col * 0.42, wet_tint.rgb, 0.48), wet_band * 0.92);

	// Liquen costero sutil y roto por ruido solo en repisas exteriores altas (sin teñir tapas enteras de verde)
	if (allow_coastal_moss > 0.01) {
		float patch = smoothstep(0.54, 0.82, sin(v_world_pos.x * 0.37 + v_world_pos.z * 0.29) * 0.5 + 0.5);
		float moss_h = smoothstep(5.5, 10.5, h_sea);
		float moss_top = smoothstep(0.72, 0.95, wn.y) * moss_h * patch * allow_coastal_moss;
		base_col = mix(base_col, moss_tint.rgb * mix(0.75, 1.15, lum), moss_top * 0.46);
	}

	vec3 n_map = triplanar_sample(normal_tex, v_world_pos, blend, 0.65);
	ALBEDO = base_col;
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = 1.55;
	ROUGHNESS = clamp(mix(base_roughness, 0.22, wet_band) + step_groove * 0.08, 0.16, 0.98);
	SPECULAR = mix(0.24, 0.62, wet_band);
	METALLIC = 0.03;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var alb := load("res://assets/textures/basalt-coastal-albedo-v1.webp") as Texture2D
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if alb:
		sm.set_shader_parameter("albedo_tex", alb)
	if nrm:
		sm.set_shader_parameter("normal_tex", nrm)
	sm.set_shader_parameter("base_tint", tint)
	sm.set_shader_parameter("base_roughness", roughness_val)
	sm.set_shader_parameter("sea_level_y", wet_sea_y)
	return sm

## Construye un prisma hexagonal biselado unitario (radio=1, altura=1, pivote en y=0..1 o centrado)
## con muescas laterales de fractura basáltica para lectura clara en cámara cenital-oblicua HD-2D.
static func create_hex_column_mesh(radius: float = 0.46, height: float = 1.0, bevel_top: float = 0.08, pivot_at_base: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var y0 := 0.0 if pivot_at_base else -height * 0.5
	var y1 := height if pivot_at_base else height * 0.5
	var ym := y1 - minf(bevel_top, height * 0.22)
	var r_outer := radius
	var r_top := radius * 0.88

	var bot_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i in range(6):
		var ang := deg_to_rad(float(i) * 60.0 + 15.0)
		var cs := cos(ang)
		var sn := sin(ang)
		bot_pts.append(Vector3(cs * r_outer, y0, sn * r_outer))
		mid_pts.append(Vector3(cs * r_outer, ym, sn * r_outer))
		top_pts.append(Vector3(cs * r_top, y1, sn * r_top))

	var top_center := Vector3(0.0, y1, 0.0)
	var bot_center := Vector3(0.0, y0, 0.0)

	for i in range(6):
		var ni := (i + 1) % 6
		var b0 := bot_pts[i]
		var b1 := bot_pts[ni]
		var m0 := mid_pts[i]
		var m1 := mid_pts[ni]
		var t0 := top_pts[i]
		var t1 := top_pts[ni]

		# Cara vertical plana del prisma hexagonal (normales facetadas nítidas estilo HD-2D)
		var n_side := (m0 - b0).cross(b1 - b0).normalized()
		if n_side.dot((b0 + b1) * 0.5) < 0.0:
			n_side = -n_side
		_add_quad(st, b0, b1, m1, m0, n_side)

		# Chaflán superior biselado (capta el rim-light bioluminiscente y solar)
		var n_bev := (t0 - m0).cross(m1 - m0).normalized()
		if n_bev.y < 0.0:
			n_bev = -n_bev
		_add_quad(st, m0, m1, t1, t0, n_bev)

		# Tapa superior hexagonal plana
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(top_center)
		st.set_uv(Vector2(1.0, 0.5))
		st.add_vertex(t1)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(t0)

		# Tapa inferior (necesaria para columnas colgantes en arcos de cueva B1 y túneles)
		st.set_normal(Vector3.DOWN)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(bot_center)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(b0)
		st.set_uv(Vector2(1.0, 0.5))
		st.add_vertex(b1)

	return st.commit()

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d)

## Empaqueta una lista de transformaciones + colores en un único MultiMeshInstance3D (1 draw call).
static func spawn_hex_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	colors: Array[Color] = [],
	cast_shadows: bool = true
) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		var col := colors[i] if i < colors.size() else Color.WHITE
		mm.set_instance_color(i, col)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

## Construye una escalera natural de columnas hexagonales de basalto a lo largo de una polilínea 3D,
## generando peldaños visuales escalonados Y una rampa/escalera física transitable por CharacterBody3D y WalkableGrid.
static func build_basalt_staircase(
	parent: Node3D,
	stair_name: String,
	waypoints: Array[Vector3],
	width_m: float,
	hex_mesh: Mesh,
	material: Material,
	rng: RandomNumberGenerator
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = stair_name
	body.set_meta("climbable_basalt", true)
	parent.add_child(body)

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []

	for seg_i in range(waypoints.size() - 1):
		var p0 := waypoints[seg_i]
		var p1 := waypoints[seg_i + 1]
		var delta := p1 - p0
		var horiz := Vector3(delta.x, 0.0, delta.z)
		var seg_len := horiz.length()
		if seg_len < 0.15:
			continue
		var dir := horiz / seg_len
		var right := Vector3(-dir.z, 0.0, dir.x)

		# Colisionador de rampa orientado continuo (garantiza movimiento fluido sin atascos de cápsula)
		var slope_vec := p1 - p0
		var slope_len := slope_vec.length()
		var mid := (p0 + p1) * 0.5
		var ramp_col := CollisionShape3D.new()
		ramp_col.name = "Safe_Ramp_%s_%d" % [stair_name, seg_i]
		var box := BoxShape3D.new()
		box.size = Vector3(width_m, 0.44, slope_len + 0.24)
		ramp_col.shape = box

		var z_axis := slope_vec.normalized()
		var x_axis := right.normalized()
		var y_axis := z_axis.cross(x_axis).normalized()
		if y_axis.y < 0.0:
			y_axis = -y_axis
			x_axis = -x_axis
		ramp_col.transform = Transform3D(Basis(x_axis, y_axis, z_axis), mid - y_axis * 0.22)
		body.add_child(ramp_col)

		# Peldaños visuales de cabezas de columnas hexagonales de basalto
		var step_count := maxi(3, roundi(seg_len / 0.55))
		var lat_count := maxi(2, roundi(width_m / 0.68))
		for s in range(step_count + 1):
			var t := float(s) / float(step_count)
			var center_pt := p0.lerp(p1, t)
			for l in range(lat_count):
				var lt := (float(l) + 0.5) / float(lat_count) - 0.5
				var jitter := Vector3(rng.randf_range(-0.07, 0.07), 0.0, rng.randf_range(-0.07, 0.07))
				var col_top_y := center_pt.y + rng.randf_range(-0.025, 0.025)
				var col_base_y := minf(-4.6, col_top_y - 3.6)
				var col_h := maxf(1.2, col_top_y - col_base_y)
				var pos := Vector3(center_pt.x, col_base_y, center_pt.z) + right * (lt * width_m) + jitter
				var rad_sc := rng.randf_range(0.78, 1.06)
				var rot_y := rng.randf_range(0.0, TAU)
				var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(rad_sc, col_h, rad_sc))
				xforms.append(Transform3D(basis, pos))
				var shade := rng.randf_range(0.84, 1.14)
				cols.append(Color(rng.randf_range(0.75, 1.0) * shade, shade, shade * 1.03, 1.0))

	spawn_hex_multimesh(body, stair_name + "_HexSteps", hex_mesh, material, xforms, cols, true)
	return body

## Construye un arco monumental o de túnel con columnas hexagonales de basalto colgantes
## (fiel al concept de la boca de 12 m de B1 y a los túneles conectores de 4,5 m).
static func append_basalt_portal_arch(
	from_world: Vector3,
	to_world: Vector3,
	floor_y: float,
	clear_height: float,
	crown_thickness: float,
	xforms: Array[Transform3D],
	cols: Array[Color],
	rng: RandomNumberGenerator
) -> void:
	var span_vec := to_world - from_world
	span_vec.y = 0.0
	var span_len := span_vec.length()
	if span_len < 0.5:
		return
	var tangent := span_vec / span_len
	var normal := Vector3(-tangent.z, 0.0, tangent.x)
	var arch_cols := maxi(6, roundi(span_len / 0.68))

	for i in range(arch_cols + 1):
		var u := float(i) / float(arch_cols) # 0..1 de jamba a jamba
		var arch_profile := sin(u * PI)      # 0 en jambas -> 1 en clave central
		var base_pt := from_world.lerp(to_world, u)
		var soffit_y := floor_y + clear_height * (0.48 + 0.52 * pow(arch_profile, 0.68))
		var top_y := floor_y + clear_height + crown_thickness + (1.0 - arch_profile) * 1.2
		for row_d in range(3):
			var depth_off := (float(row_d) - 1.0) * 0.68
			var drop := rng.randf_range(0.0, 0.65) + absf(float(row_d) - 1.0) * 0.25
			var y_low := soffit_y - drop
			var h := maxf(0.9, top_y - y_low)
			var pos := Vector3(base_pt.x, y_low, base_pt.z) + normal * depth_off
			var r_sc := rng.randf_range(0.82, 1.18)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc))
			xforms.append(Transform3D(basis, pos))
			var sh := rng.randf_range(0.76, 1.08)
			cols.append(Color(sh, sh * 1.02, sh * 1.06, 1.0))
