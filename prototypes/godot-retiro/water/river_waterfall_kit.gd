class_name RiverWaterfallKit
extends RefCounted

## Sistema modular y reutilizable de agua avanzada (río cristalino de montaña, labio de cascada,
## cortina volumétrica orgánica con desplazamiento de vértices, poza de espuma PBR y audio espacial 3D).
## Separado del contenido específico del Retiro para reutilizarse en Cuevas de Pleamar y futuras campañas.

static func _make_soft_radial_texture(inner_col: Color, mid_col: Color, outer_col: Color, size: int = 64) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([inner_col, mid_col, outer_col])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(0.5, 0.0)
	rtex.width = size
	rtex.height = size
	return rtex

static func create_river_material(norm_tex: Texture2D, opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform float flow_speed = 1.18;
uniform vec3 color_shallow = vec3(0.115, 0.315, 0.305);
uniform vec3 color_deep = vec3(0.035, 0.145, 0.185);
uniform vec3 foam_color = vec3(0.86, 0.92, 0.94);
uniform float foam_intensity = 0.78;
uniform float storm_factor = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm3(vec2 p) {
	float v = 0.56 * vnoise(p);
	p = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p * 2.07 + vec2(11.3, 5.1);
	v += 0.29 * vnoise(p);
	p = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p * 2.11 + vec2(4.7, 17.9);
	v += 0.15 * vnoise(p);
	return v;
}

void vertex() {
	float edge_w = smoothstep(0.0, 0.22, min(UV.x, 1.0 - UV.x));
	float spd = flow_speed * (1.0 + COLOR.g * 0.85) * (1.0 + storm_factor * 0.35);
	float ripple = sin(UV.y * 14.0 - TIME * spd * 3.8 + UV.x * 7.0) * 0.024 * (0.35 + COLOR.r * 0.85) * edge_w;
	VERTEX.y += ripple;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge_dist = min(UV.x, 1.0 - UV.x);
	float edge_fade = smoothstep(0.0, 0.14, edge_dist);
	// Perfil laminar real: más rápido en el centro y acelerando al acercarse al borde de la cascada (COLOR.g)
	float center_boost = mix(0.62, 1.28, smoothstep(0.0, 0.44, edge_dist));
	float lip_accel = 1.0 + COLOR.g * 1.15;
	float spd = flow_speed * center_boost * lip_accel * (1.0 + storm_factor * 0.42);

	// Domain warping orgánico en 3 capas con relación de aspecto isotrópica (cero rayado vertical)
	vec2 warp_uv = vec2(UV.x * 2.1, UV.y * 1.45 - TIME * spd * 0.45);
	vec2 warp = vec2(fbm3(warp_uv) - 0.5, fbm3(warp_uv + vec2(7.4, 3.1)) - 0.5) * 0.55;

	vec2 uv1 = vec2(UV.x * 1.65, UV.y * 1.25 - TIME * spd * 0.82) + warp * 0.38;
	vec2 uv2 = vec2(UV.x * 3.10 + 0.31, UV.y * 2.40 - TIME * spd * 1.35) - warp * 0.28;
	vec2 uv3 = vec2(UV.x * 4.80 - 0.19, UV.y * 3.80 - TIME * spd * 1.85) + warp * 0.22;
	vec3 n1 = texture(normal_tex, uv1).xyz * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, uv2).xyz * 2.0 - 1.0;
	vec3 n3 = texture(normal_tex, uv3).xyz * 2.0 - 1.0;

	vec2 n_comb = (n1.xy * 0.48 + n2.xy * 0.34 + n3.xy * 0.18) * (0.44 + COLOR.r * 0.34 + COLOR.g * 0.22);
	NORMAL_MAP = vec3(clamp(n_comb * 0.5 + 0.5, 0.14, 0.86), 1.0);
	NORMAL_MAP_DEPTH = mix(0.52, 0.94, clamp(COLOR.r + COLOR.g * 0.50 + storm_factor * 0.25, 0.0, 1.0));

	// Profundidad óptica real (Beer-Lambert sobre el lecho rocoso sumergido)
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 0.65;
	if (depth_raw > 0.0001) {
		vec4 view_d = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
		if (abs(view_d.w) > 0.0001) {
			view_d.xyz /= view_d.w;
			water_depth = clamp(distance(VERTEX, view_d.xyz), 0.0, 2.8);
		}
	}
	float depth_t = clamp(water_depth * 0.52 + smoothstep(0.06, 0.42, edge_dist) * 0.44, 0.0, 1.0);

	// Estelas de espuma fina y encaje orgánico sobre cantos sumergidos (COLOR.r), orillas y labio de caída (COLOR.g)
	float stream_a = fbm3(vec2(UV.x * 3.4 + warp.x * 2.4 + n1.x * 0.85, UV.y * 2.1 - TIME * spd * 1.28));
	float stream_b = fbm3(vec2(UV.x * 6.2 - warp.y * 2.2 - n2.y * 0.95, UV.y * 4.2 - TIME * spd * 1.92));
	float current_filaments = smoothstep(0.58, 0.88, stream_a * 0.60 + stream_b * 0.40) * smoothstep(0.08, 0.34, edge_dist);
	float bank_lace = (1.0 - smoothstep(0.02, 0.22, edge_dist)) * smoothstep(0.40, 0.78, stream_a * 0.64 + stream_b * 0.36);
	float rapids_foam = smoothstep(0.14, 0.82, COLOR.r) * smoothstep(0.32, 0.74, stream_a * 0.52 + stream_b * 0.48);
	float lip_foam = smoothstep(0.12, 0.94, COLOR.g) * smoothstep(0.24, 0.72, stream_b * 0.65 + stream_a * 0.35);
	float foam = clamp((current_filaments * 0.32 + bank_lace * 0.58 + rapids_foam * 0.85 + lip_foam * 0.84) * foam_intensity, 0.0, 0.94);

	// Cáusticas sutiles sobre el lecho somero de cantos rodados
	float caust = smoothstep(0.60, 0.90, stream_b * 0.65 + (0.5 + 0.5 * n1.x * n2.y) * 0.35) * (1.0 - depth_t * 0.72) * (1.0 - storm_factor * 0.6);

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);
	vec3 water_col = mix(color_shallow, color_deep, depth_t);
	water_col += vec3(0.065, 0.15, 0.135) * caust * 0.58;
	water_col = mix(water_col, water_col * vec3(0.68, 0.75, 0.82), storm_factor * 0.60);
	vec3 sky_tint = mix(vec3(0.42, 0.58, 0.65), vec3(0.22, 0.28, 0.34), storm_factor);
	water_col = mix(water_col, sky_tint, fresnel * 0.40 * (1.0 - foam * 0.75));

	ALBEDO = mix(water_col, foam_color, smoothstep(0.18, 0.82, foam));
	ROUGHNESS = mix(0.08, 0.66, foam);
	METALLIC = 0.02;
	SPECULAR = mix(0.58, 0.14, foam);
	ALPHA = clamp(edge_fade * mix(0.56, 0.92, max(depth_t * 0.78, foam)), 0.0, 0.95);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if norm_tex:
		sm.set_shader_parameter("normal_tex", norm_tex)
	if opts.has("flow_speed"): sm.set_shader_parameter("flow_speed", float(opts["flow_speed"]))
	if opts.has("color_shallow"): sm.set_shader_parameter("color_shallow", opts["color_shallow"])
	if opts.has("color_deep"): sm.set_shader_parameter("color_deep", opts["color_deep"])
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	return sm

static func create_waterfall_material(norm_tex: Texture2D, opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float flow_speed = 1.65;
uniform vec3 color_core = vec3(0.075, 0.225, 0.265);
uniform vec3 foam_color = vec3(0.84, 0.90, 0.92);
uniform float foam_intensity = 0.84;
uniform float layer_opacity = 0.86;
uniform float billow_amp = 0.16;
uniform float storm_factor = 0.0;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm3(vec2 p) {
	float v = 0.55 * vnoise(p);
	p = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p * 2.04 + vec2(9.1, 14.3);
	v += 0.30 * vnoise(p);
	p = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p * 2.08 + vec2(3.7, 8.5);
	v += 0.15 * vnoise(p);
	return v;
}

void vertex() {
	// Ondulación física descendente de la lámina de agua por gravedad y turbulencia de la repisa media
	float fall_mask = smoothstep(0.02, 0.18, UV.y) * smoothstep(1.0, 0.88, UV.y);
	float edge_mask = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	float spd = flow_speed * (1.0 + storm_factor * 0.35);
	float wave_a = sin(UV.y * 12.5 - TIME * spd * 3.6 + UV.x * 5.2);
	float wave_b = cos(UV.y * 21.0 - TIME * spd * 5.1 - UV.x * 9.4);
	float ledge_bump = exp(-pow((UV.y - 0.48) * 6.5, 2.0)) * 0.22;
	float disp = ((wave_a * 0.65 + wave_b * 0.35) * billow_amp + ledge_bump) * fall_mask * edge_mask;
	VERTEX += NORMAL * disp;
}

void fragment() {
	float spd = flow_speed * (1.0 + storm_factor * 0.35);
	// Aceleración gravitatoria no lineal a lo largo de la caída
	float grav_v = pow(max(UV.y, 0.001), 1.32) * 1.35 + UV.y * 0.35;

	vec2 uv_n1 = vec2(UV.x * 2.4, grav_v * 2.0 - TIME * spd * 1.15);
	vec2 uv_n2 = vec2(UV.x * 5.2 + 0.37, grav_v * 3.8 - TIME * spd * 1.82);
	vec3 na = texture(normal_tex, uv_n1).xyz * 2.0 - 1.0;
	vec3 nb = texture(normal_tex, uv_n2).xyz * 2.0 - 1.0;

	// Deformación lateral orgánica que destruye cualquier apariencia de franjas verticales rígidas
	float lateral_warp = (fbm3(vec2(UV.x * 4.5, grav_v * 2.6 - TIME * spd * 0.95)) - 0.5) * 0.24 + (na.x * 0.08 + nb.y * 0.06);
	float ux = clamp(UV.x + lateral_warp * (0.45 + UV.y * 0.75), 0.0, 1.0);
	float edge_x = smoothstep(0.01, 0.22, ux) * smoothstep(0.99, 0.78, ux);
	float edge_y = smoothstep(0.0, 0.045, UV.y) * smoothstep(0.98, 0.78, UV.y);

	// 3 escalas de turbulencia aireada: masas tumbando, hebras rotas y micro-gotas
	float clumps = fbm3(vec2(ux * 5.8 + na.x * 1.1, grav_v * 3.8 - TIME * spd * 1.35));
	float strands = fbm3(vec2(ux * 12.5 - nb.x * 1.6, grav_v * 8.2 - TIME * spd * 2.25));
	float mist_grain = vnoise(vec2(ux * 24.0 + na.y * 2.0, grav_v * 16.0 - TIME * spd * 3.10));

	float flow_density = smoothstep(0.24, 0.80, clumps * 0.52 + strands * 0.34 + mist_grain * 0.14);
	// Aireación física en el labio superior (curvatura), golpe sobre repisa media e impacto final
	float lip_foam = (1.0 - smoothstep(0.0, 0.13, UV.y)) * smoothstep(0.28, 0.74, clumps * 0.6 + strands * 0.4) * 0.58;
	float ledge_burst = exp(-pow((UV.y - 0.47) * 6.0, 2.0)) * (0.42 + 0.58 * strands) * 0.74;
	float impact_burst = smoothstep(0.74, 0.98, UV.y) * (0.48 + 0.52 * mist_grain) * 0.82;
	float foam = clamp((flow_density * 0.54 + lip_foam + ledge_burst + impact_burst) * foam_intensity, 0.0, 0.95);

	NORMAL_MAP = vec3(clamp((na.xy * 0.52 + nb.xy * 0.48) * 0.48 + 0.5, 0.12, 0.88), 1.0);
	NORMAL_MAP_DEPTH = 0.80;

	// Sombreado PBR real integrado con sol/atardecer/noche/tormenta (jamás emisivo ni neón)
	vec3 deep_body = mix(color_core * 0.72, color_core * 1.18, smoothstep(0.20, 0.80, clumps));
	deep_body = mix(deep_body, deep_body * vec3(0.72, 0.78, 0.84), storm_factor * 0.50);
	vec3 col = mix(deep_body, foam_color, smoothstep(0.24, 0.84, foam));
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	col = mix(col, foam_color * 0.92, fresnel * 0.22);

	ALBEDO = col;
	ROUGHNESS = mix(0.16, 0.76, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.46, 0.12, foam);
	float alpha_body = clamp(0.16 + flow_density * 0.46 + foam * 0.40, 0.0, 0.92);
	ALPHA = edge_x * edge_y * alpha_body * layer_opacity;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if norm_tex:
		sm.set_shader_parameter("normal_tex", norm_tex)
	if opts.has("flow_speed"): sm.set_shader_parameter("flow_speed", float(opts["flow_speed"]))
	if opts.has("color_core"): sm.set_shader_parameter("color_core", opts["color_core"])
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	if opts.has("layer_opacity"): sm.set_shader_parameter("layer_opacity", float(opts["layer_opacity"]))
	if opts.has("billow_amp"): sm.set_shader_parameter("billow_amp", float(opts["billow_amp"]))
	return sm

static func create_plunge_foam_material(opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform float foam_intensity = 0.88;
uniform vec3 water_tint = vec3(0.065, 0.245, 0.255);
uniform vec3 foam_color = vec3(0.85, 0.91, 0.93);
uniform float storm_factor = 0.0;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.62 + vnoise(p * 2.15 + vec2(5.3, 9.7)) * 0.38;
}

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	if (r > 1.0) discard;
	float ang = atan(d.y, d.x);
	float spd = 1.0 + storm_factor * 0.32;

	// Ebullición central irregular + 2 ondas concéntricas expansivas + encaje de burbujas disipándose hacia la laguna
	float n_ang = fbm2(vec2(cos(ang) * 2.4 + TIME * 0.35 * spd, sin(ang) * 2.4 - TIME * 0.28 * spd));
	float r_warp = r + (n_ang - 0.5) * 0.18;
	float n_boil = fbm2(d * 6.5 - normalize(d + vec2(0.0001)) * TIME * 1.45 * spd);
	float n_lace = fbm2(d * 13.5 - normalize(d + vec2(0.0001)) * TIME * 2.10 * spd);

	float ring_a = pow(sin(r_warp * 16.0 - TIME * 3.1 * spd + n_boil * 2.6) * 0.5 + 0.5, 2.2);
	float ring_b = pow(sin(r_warp * 24.0 - TIME * 4.2 * spd - n_lace * 2.2) * 0.5 + 0.5, 2.8);
	float core_boil = (1.0 - smoothstep(0.05, 0.44, r_warp)) * (0.58 + 0.42 * n_boil);
	float mid_rings = smoothstep(0.14, 0.36, r_warp) * (1.0 - smoothstep(0.45, 0.90, r_warp)) * smoothstep(0.32, 0.78, ring_a * 0.58 + ring_b * 0.42) * (0.55 + 0.45 * n_lace);
	float outer_bubbles = smoothstep(0.28, 0.54, r_warp) * (1.0 - smoothstep(0.58, 0.98, r_warp)) * smoothstep(0.52, 0.84, n_lace * 0.65 + n_boil * 0.35) * 0.52;

	float foam = clamp((core_boil * 0.92 + mid_rings * 0.72 + outer_bubbles) * foam_intensity, 0.0, 0.95);
	float soft_outer = 1.0 - smoothstep(0.52, 0.98, r);

	ALBEDO = mix(water_tint, foam_color, smoothstep(0.18, 0.80, foam));
	ROUGHNESS = mix(0.20, 0.74, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.34, 0.14, foam);
	ALPHA = clamp(foam * soft_outer * 0.82, 0.0, 0.84);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 2
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	return sm

static func create_impact_vfx(parent: Node3D, base_pos: Vector3, width: float, opts: Dictionary = {}) -> Node3D:
	var vfx_root := Node3D.new()
	vfx_root.name = "WaterfallImpactVFX"
	vfx_root.position = base_pos
	parent.add_child(vfx_root)

	var quality: String = str(opts.get("quality_profile", "medium"))
	var q_mul := 0.55 if quality == "low" else (1.25 if quality == "high" else 1.0)
	var mist_amt := maxi(8, int(round(float(opts.get("particle_count", 22)) * q_mul)))
	var drop_amt := maxi(20, int(round(float(opts.get("drop_count", 54)) * q_mul)))
	var mist_alpha := clampf(float(opts.get("mist_intensity", 0.17)), 0.05, 0.30)

	var mist_tex := _make_soft_radial_texture(
		Color(0.90, 0.95, 0.98, 0.22),
		Color(0.84, 0.91, 0.95, 0.07),
		Color(0.80, 0.89, 0.93, 0.0),
		64
	)
	var drop_tex := _make_soft_radial_texture(
		Color(0.95, 0.98, 1.0, 0.92),
		Color(0.86, 0.94, 0.98, 0.42),
		Color(0.82, 0.92, 0.96, 0.0),
		32
	)

	# 1. Bruma baja ultra-suave pegada al impacto (cero bolas grises visibles)
	var mist := GPUParticles3D.new()
	mist.name = "WaterfallPlungeMist"
	mist.position = Vector3(0.0, 0.28, 0.85)
	mist.amount = mist_amt
	mist.lifetime = 3.0
	mist.preprocess = 1.5
	var mpm := ParticleProcessMaterial.new()
	mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mpm.emission_box_extents = Vector3(width * 0.58, 0.30, 1.35)
	mpm.direction = Vector3(0.0, 0.28, 0.92).normalized()
	mpm.spread = 44.0
	mpm.initial_velocity_min = 0.35
	mpm.initial_velocity_max = 0.95
	mpm.gravity = Vector3(0.0, -0.06, 0.0)
	mpm.scale_min = 1.35
	mpm.scale_max = 2.60
	var alpha_curve := Gradient.new()
	alpha_curve.colors = PackedColorArray([
		Color(0.88, 0.94, 0.97, 0.0),
		Color(0.88, 0.94, 0.97, mist_alpha),
		Color(0.85, 0.92, 0.96, mist_alpha * 0.55),
		Color(0.82, 0.90, 0.94, 0.0)
	])
	alpha_curve.offsets = PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
	var alpha_ramp := GradientTexture1D.new()
	alpha_ramp.gradient = alpha_curve
	mpm.color_ramp = alpha_ramp
	mist.process_material = mpm

	var mq := QuadMesh.new()
	mq.size = Vector2(2.15, 1.55)
	var mm := StandardMaterial3D.new()
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.vertex_color_use_as_albedo = true
	mm.albedo_texture = mist_tex
	mm.albedo_color = Color(0.92, 0.96, 0.98, 0.72)
	mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mq.material = mm
	mist.draw_pass_1 = mq
	vfx_root.add_child(mist)

	# 2. Gotas balísticas y pulverización viva en la base de la caída
	var drops := GPUParticles3D.new()
	drops.name = "WaterfallSplashDrops"
	drops.position = Vector3(0.0, 0.22, 0.30)
	drops.amount = drop_amt
	drops.lifetime = 0.92
	drops.preprocess = 0.55
	var dpm := ParticleProcessMaterial.new()
	dpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dpm.emission_box_extents = Vector3(width * 0.52, 0.20, 0.90)
	dpm.direction = Vector3(0.0, 0.84, 0.54).normalized()
	dpm.spread = 56.0
	dpm.initial_velocity_min = 1.9
	dpm.initial_velocity_max = 4.2
	dpm.gravity = Vector3(0.0, -8.8, 0.0)
	dpm.scale_min = 0.08
	dpm.scale_max = 0.22
	var d_curve := Gradient.new()
	d_curve.colors = PackedColorArray([
		Color(0.94, 0.98, 1.0, 0.85),
		Color(0.88, 0.95, 0.98, 0.60),
		Color(0.84, 0.92, 0.96, 0.0)
	])
	d_curve.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var d_ramp := GradientTexture1D.new()
	d_ramp.gradient = d_curve
	dpm.color_ramp = d_ramp
	drops.process_material = dpm

	var dq := QuadMesh.new()
	dq.size = Vector2(0.26, 0.36)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.vertex_color_use_as_albedo = true
	dm.albedo_texture = drop_tex
	dm.albedo_color = Color(0.92, 0.97, 0.99, 0.90)
	dm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dq.material = dm
	drops.draw_pass_1 = dq
	vfx_root.add_child(drops)

	return vfx_root

static func create_cliff_wave_spray_emitter(parent: Node3D, node_name: String, world_pos: Vector3, outward_dir: Vector3, width: float = 2.8, amount: int = 16) -> GPUParticles3D:
	var sp := GPUParticles3D.new()
	sp.name = node_name
	sp.position = world_pos
	sp.amount = amount
	sp.lifetime = 1.35
	sp.preprocess = 0.8
	sp.add_to_group("cliff_wave_spray")
	sp.set_meta("base_amount", amount)
	sp.set_meta("base_y", world_pos.y)
	sp.set_meta("outward_dir", outward_dir.normalized())

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(width * 0.52, 0.14, width * 0.32)
	pm.direction = (outward_dir.normalized() * 0.62 + Vector3(0.0, 0.78, 0.0)).normalized()
	pm.spread = 48.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.35
	pm.gravity = Vector3(0.0, -9.2, 0.0)
	pm.scale_min = 0.28
	pm.scale_max = 0.72
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.94, 0.98, 1.0, 0.0),
		Color(0.94, 0.98, 1.0, 0.54),
		Color(0.88, 0.94, 0.98, 0.20),
		Color(0.84, 0.92, 0.96, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.14, 0.52, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	sp.process_material = pm

	var tex := _make_soft_radial_texture(
		Color(0.95, 0.98, 1.0, 0.62),
		Color(0.88, 0.94, 0.98, 0.16),
		Color(0.84, 0.92, 0.96, 0.0),
		48
	)
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.94, 0.97, 1.0, 0.72)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mat
	sp.draw_pass_1 = q
	parent.add_child(sp)
	return sp

static func attach_spatial_water_audio(parent: Node3D, river_pos: Vector3, fall_pos: Vector3, plunge_pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	var audio_root := Node3D.new()
	audio_root.name = "SpatialWaterAudio"
	parent.add_child(audio_root)
	var specs := [
		["RiverStreamAudio3D", river_pos, 18.0, 42.0, -16.0, 0.65],
		["WaterfallFallAudio3D", fall_pos, 22.0, 52.0, -13.0, 0.82],
		["WaterfallPlungeAudio3D", plunge_pos, 24.0, 58.0, -11.5, 0.95],
	]
	for sp in specs:
		var p3d := AudioStreamPlayer3D.new()
		p3d.name = str(sp[0])
		p3d.position = sp[1]
		p3d.unit_size = float(sp[2])
		p3d.max_distance = float(sp[3])
		p3d.volume_db = float(sp[4])
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = 16000.0
		gen.buffer_length = 0.25
		p3d.stream = gen
		p3d.set_meta("water_timbre", float(sp[5]))
		audio_root.add_child(p3d)
