class_name RiverWaterfallKit
extends RefCounted

## Sistema modular y reutilizable de agua avanzada AAA optimizado para GeForce MX350:
## - Río de montaña con normales analíticas en espacio mundo XZ (cero estrías ni costuras de UV)
## - Cascada volumétrica 3D con contraste glaciar-espuma PBR (sin sobreexposición blanca)
## - Domo 3D de ebullición hidráulica, ondas de espuma expansivas y vapor FBM ascendente.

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

static func create_river_material(_norm_tex: Texture2D, opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform float flow_speed = 1.25;
uniform bool spillway_fade = false;
uniform vec3 color_shallow = vec3(0.085, 0.29, 0.275);
uniform vec3 color_deep = vec3(0.024, 0.115, 0.165);
uniform vec3 foam_color = vec3(0.84, 0.90, 0.93);
uniform float foam_intensity = 0.86;
uniform float storm_factor = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	vec2 q = mod(p, 64.0);
	vec3 r = fract(vec3(q.xyx) * 0.1031);
	r += dot(r, r.yzx + 33.33);
	return fract((r.x + r.y) * r.z);
}

float pnoise(vec2 p) {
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
	float v = 0.62 * pnoise(p);
	v += 0.38 * pnoise(p * 2.0 + vec2(13.0, 7.0));
	return v;
}

float water_h(vec2 wp, float t_wrap) {
	float a = fbm2(vec2(wp.x * 0.62, wp.y * 0.42 - t_wrap * 0.5));
	float b = pnoise(vec2(wp.x * 1.45 + (a - 0.5) * 1.15, wp.y * 0.92 - t_wrap * 1.0));
	return a * 0.62 + b * 0.38;
}

void vertex() {
	float edge_w = smoothstep(0.0, 0.26, min(UV.x, 1.0 - UV.x));
	float t_v = mod(TIME, 125.6637);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(wp.z * 1.65 - t_v * 3.5 + wp.x * 1.25) * 0.022 * (0.35 + COLOR.r * 0.80) * edge_w;
	VERTEX.y += ripple;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge_dist = min(UV.x, 1.0 - UV.x);
	float edge_fade = smoothstep(0.0, 0.14, edge_dist);
	// Tiempo estrictamente uniforme y periódico (cero multiplicación de TIME por variables espaciales:
	// inmune a aliasing/cizalladura incluso tras horas de partida!). El perfil parabólico V del cauce
	// se logra desplazando la coordenada estática wp.y aguas abajo.
	float t_wrap = mod(TIME * flow_speed, 256.0);
	float chevron = smoothstep(0.0, 0.50, edge_dist) * 0.95;
	vec2 wp = vec2(v_world_pos.x, v_world_pos.z - chevron);

	// Ondulaciones suaves e isotrópicas en mundo XZ (cero dependencia de tangentes ni costuras de quad)
	float eps = 0.22;
	float hc = water_h(wp, t_wrap);
	float hx = water_h(wp + vec2(eps, 0.0), t_wrap);
	float hz = water_h(wp + vec2(0.0, eps), t_wrap);
	float slope_amp = 0.36 + COLOR.r * 0.22 + COLOR.g * 0.16 + storm_factor * 0.18;
	vec3 world_n = normalize(vec3((hc - hx) * (2.1 * slope_amp), 1.0, (hc - hz) * (2.1 * slope_amp)));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	// Profundidad óptica real (Beer-Lambert sobre el lecho y espuma automática de choque contra cantos sumergidos)
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 0.65;
	if (depth_raw > 0.0001) {
		vec4 view_d = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
		if (abs(view_d.w) > 0.0001) {
			view_d.xyz /= view_d.w;
			water_depth = clamp(VERTEX.z - view_d.z, 0.0, 2.8);
		}
	}
	float depth_t = clamp(water_depth * 0.62 + smoothstep(0.06, 0.44, edge_dist) * 0.42, 0.0, 1.0);

	// Estelas fluidas finas y trenzadas en mundo XZ (cero parches borrosos ni aliasing), espuma de contacto en rocas, riberas y labio
	float warp = (hc - 0.5) * 1.15;
	float stream_a = fbm2(vec2(wp.x * 1.85 + warp, wp.y * 0.85 - t_wrap * 0.75));
	float stream_b = pnoise(vec2(wp.x * 3.85 - warp * 0.85, wp.y * 1.75 - t_wrap * 1.25));
	float filaments = smoothstep(0.60, 0.84, stream_a * 0.54 + stream_b * 0.46) * smoothstep(0.06, 0.34, edge_dist);
	float bank_lace = (1.0 - smoothstep(0.01, 0.22, edge_dist)) * smoothstep(0.38, 0.74, stream_a * 0.58 + stream_b * 0.42);
	float rock_contact = (1.0 - smoothstep(0.0, 0.32, water_depth)) * smoothstep(0.08, 0.22, edge_dist) * (0.50 + 0.50 * stream_b);
	float rapids_foam = smoothstep(0.22, 0.88, COLOR.r) * smoothstep(0.46, 0.78, stream_a * 0.48 + stream_b * 0.52);
	float lip_foam = smoothstep(0.16, 0.92, COLOR.g) * smoothstep(0.34, 0.74, stream_b * 0.58 + stream_a * 0.42);
	float storm_churn = storm_factor * smoothstep(0.54, 0.82, stream_b) * 0.28;
	float foam = clamp((filaments * 0.36 + bank_lace * 0.58 + rock_contact * 0.84 + rapids_foam * 0.36 + lip_foam * 0.72 + storm_churn) * foam_intensity, 0.0, 0.92);

	float caust = smoothstep(0.54, 0.84, stream_b * 0.55 + hc * 0.45) * (1.0 - depth_t * 0.64) * (1.0 - storm_factor * 0.55);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0);

	vec3 water_col = mix(color_shallow, color_deep, depth_t);
	water_col += vec3(0.065, 0.155, 0.14) * caust * 0.65;
	water_col = mix(water_col, water_col * vec3(0.70, 0.77, 0.84), storm_factor * 0.55);
	vec3 sky_tint = mix(vec3(0.36, 0.52, 0.58), vec3(0.20, 0.27, 0.34), storm_factor);
	water_col = mix(water_col, sky_tint, fresnel * 0.34 * (1.0 - foam * 0.78));

	ALBEDO = mix(water_col, foam_color, smoothstep(0.18, 0.80, foam));
	ROUGHNESS = mix(0.24, 0.82, foam);
	METALLIC = 0.01;
	SPECULAR = mix(0.30, 0.10, foam);
	// La malla de cabecera se solapa con la curva de la cascada.
	if (spillway_fade) edge_fade *= smoothstep(0.0, 0.63, COLOR.a);
	ALPHA = clamp(edge_fade * mix(0.68, 0.94, max(depth_t * 0.78, foam)), 0.0, 0.96);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if opts.has("flow_speed"): sm.set_shader_parameter("flow_speed", float(opts["flow_speed"]))
	if opts.has("color_shallow"): sm.set_shader_parameter("color_shallow", opts["color_shallow"])
	if opts.has("color_deep"): sm.set_shader_parameter("color_deep", opts["color_deep"])
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	return sm

static func create_waterfall_material(_norm_tex: Texture2D, opts: Dictionary = {}) -> ShaderMaterial:
	var is_outer := bool(opts.get("is_outer", false))
	var depth_mode := "depth_draw_never" if is_outer else "depth_draw_opaque"
	var sh := Shader.new()
	sh.code = ("""
shader_type spatial;
render_mode blend_mix, %s, cull_disabled, specular_schlick_ggx;

uniform float flow_speed = 1.85;
uniform vec3 color_core = vec3(0.025, 0.145, 0.205);
uniform vec3 color_aerated = vec3(0.15, 0.37, 0.44);
uniform vec3 foam_color = vec3(0.76, 0.84, 0.88);
uniform float foam_intensity = 0.78;
uniform float layer_opacity = 0.92;
uniform float billow_amp = 0.22;
uniform float ledge_v = 0.46;
uniform float edge_softness = 0.14;
uniform float storm_factor = 0.0;

float hash21(vec2 p) {
	vec2 q = mod(p, 64.0);
	vec3 r = fract(vec3(q.xyx) * 0.1031);
	r += dot(r, r.yzx + 33.33);
	return fract((r.x + r.y) * r.z);
}

float pnoise(vec2 p) {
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
	float v = 0.62 * pnoise(p);
	v += 0.38 * pnoise(p * 2.0 + vec2(9.0, 15.0));
	return v;
}

void vertex() {
	// Ondulación física descendente de masa volumétrica bajo gravedad + golpe en repisa intermedia
	float fall_mask = smoothstep(0.02, 0.16, UV.y) * smoothstep(1.0, 0.92, UV.y);
	float side_w = clamp(COLOR.r, 0.15, 1.0);
	float t_v = mod(TIME, 125.6637);
	float surge_a = sin(UV.y * 10.0 - t_v * 6.5 + UV.x * 5.0);
	float surge_b = cos(UV.y * 18.0 - t_v * 9.5 - UV.x * 8.5);
	float ledge_kick = exp(-pow((UV.y - ledge_v) * 6.2, 2.0)) * 0.24 * (0.78 + 0.22 * sin(t_v * 5.0 + UV.x * 9.0));
	float disp = ((surge_a * 0.62 + surge_b * 0.38) * billow_amp + ledge_kick) * (1.0 + storm_factor * 0.25) * fall_mask * side_w;
	VERTEX += NORMAL * disp;
}

void fragment() {
	// Tiempo estrictamente uniforme y periódico (cero degradación en sesiones largas)
	float t_wrap = mod(TIME * flow_speed, 256.0);
	float grav_v = pow(max(UV.y, 0.001), 1.32) * 1.42 + UV.y * 0.28;

	// Filamentos verticales desgarrados de alta energía (cero aspecto de tubo plástico liso!)
	float w_lat = (pnoise(vec2(UV.x * 5.0, grav_v * 1.8 - t_wrap * 0.75)) - 0.5) * 0.18;
	float ux = UV.x + w_lat * (0.35 + UV.y * 0.75);

	float mass_clumps = fbm2(vec2(ux * 9.5, grav_v * 2.1 - t_wrap * 1.0));
	float white_roils = fbm2(vec2(ux * 20.0 + w_lat * 2.5, grav_v * 4.8 - t_wrap * 1.75));
	float fine_streaks = pnoise(vec2(ux * 36.0, grav_v * 8.0 - t_wrap * 2.5));

	// Silueta lateral orgánicamente flecada y turbulenta (rompe bordes rectos del cilindro)
	float ragged_pad = edge_softness * (0.55 + mass_clumps * 1.45);
	float edge_x = smoothstep(0.0, ragged_pad, UV.x) * smoothstep(1.0, 1.0 - ragged_pad, UV.x);
	float edge_y = smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.89, UV.y);

	// Contraste dramático: surcos profundos glaciar-esmeralda vs hebras blancas aireadas en caída libre (sin quemar a mediodía!)
	float ribbons = smoothstep(0.36, 0.80, mass_clumps * 0.42 + white_roils * 0.42 + fine_streaks * 0.16);
	float sharp_wisps = smoothstep(0.60, 0.88, white_roils * 0.60 + fine_streaks * 0.40);
	float lip_foam = (1.0 - smoothstep(0.0, 0.16, UV.y)) * (0.35 + 0.65 * white_roils) * 0.48;
	float ledge_explosion = exp(-pow((UV.y - ledge_v) * 5.2, 2.0)) * (0.32 + 0.68 * white_roils) * 0.58;
	float plunge_churn = smoothstep(0.74, 0.98, UV.y) * (0.40 + 0.60 * fine_streaks) * 0.72;
	float storm_extra = storm_factor * 0.16;
	float foam = clamp((ribbons * 0.48 + sharp_wisps * 0.28 + lip_foam + ledge_explosion + plunge_churn + storm_extra) * foam_intensity, 0.0, 0.90);

	vec3 body = mix(color_core * 0.75, color_aerated, smoothstep(0.20, 0.76, mass_clumps));
	body = mix(body, body * vec3(0.72, 0.79, 0.86), storm_factor * 0.45);
	vec3 col = mix(body, foam_color, smoothstep(0.28, 0.80, foam));

	// PBR mate/aireado (la espuma en caída difunde la luz; elimina brillos plásticos tipo celofán!)
	ALBEDO = col;
	ROUGHNESS = mix(0.42, 0.90, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.18, 0.06, foam);
	BACKLIGHT = vec3(0.08, 0.14, 0.16) * (0.35 + 0.65 * foam);
	float body_alpha = clamp(0.42 + ribbons * 0.38 + foam * 0.34, 0.0, 0.95);
	ALPHA = clamp(edge_x * edge_y * body_alpha * layer_opacity * COLOR.a, 0.0, 0.95);
}
""" % depth_mode)
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = int(opts.get("render_priority", 1 if is_outer else 0))
	if opts.has("flow_speed"): sm.set_shader_parameter("flow_speed", float(opts["flow_speed"]))
	if opts.has("color_core"): sm.set_shader_parameter("color_core", opts["color_core"])
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	if opts.has("layer_opacity"): sm.set_shader_parameter("layer_opacity", float(opts["layer_opacity"]))
	if opts.has("billow_amp"): sm.set_shader_parameter("billow_amp", float(opts["billow_amp"]))
	if opts.has("ledge_v"): sm.set_shader_parameter("ledge_v", float(opts["ledge_v"]))
	if opts.has("edge_softness"): sm.set_shader_parameter("edge_softness", float(opts["edge_softness"]))
	return sm

static func create_plunge_boil_dome_material(opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform vec3 aerated_teal = vec3(0.16, 0.40, 0.45);
uniform vec3 foam_color = vec3(0.78, 0.86, 0.90);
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

void vertex() {
	float spd = 1.0 + storm_factor * 0.35;
	float radial = clamp(COLOR.r, 0.0, 1.0);
	float pulse = sin(VERTEX.x * 2.4 + TIME * 5.4 * spd) * cos(VERTEX.z * 2.8 - TIME * 4.8 * spd);
	VERTEX.y += pulse * 0.20 * radial;
}

void fragment() {
	float spd = 1.0 + storm_factor * 0.35;
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 rad_dir = normalize(p + vec2(0.0001));
	float boil_a = vnoise(p * 4.5 - rad_dir * TIME * 2.2 * spd);
	float boil_b = vnoise(p * 9.5 - rad_dir * TIME * 3.4 * spd + vec2(4.2, 8.7));
	float foam = clamp(0.32 + boil_a * 0.46 + boil_b * 0.34 - r * 0.38, 0.0, 1.0);
	float edge_fade = (1.0 - smoothstep(0.55, 1.0, r)) * clamp(COLOR.a, 0.0, 1.0);
	ALBEDO = mix(aerated_teal, foam_color, smoothstep(0.28, 0.78, foam));
	ROUGHNESS = mix(0.28, 0.80, foam);
	METALLIC = 0.0;
	SPECULAR = 0.22;
	BACKLIGHT = vec3(0.08, 0.13, 0.15);
	ALPHA = clamp(edge_fade * (0.50 + 0.36 * foam), 0.0, 0.84);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 3
	if opts.has("storm_factor"): sm.set_shader_parameter("storm_factor", float(opts["storm_factor"]))
	return sm

static func create_plunge_foam_material(opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform float foam_intensity = 0.88;
uniform vec3 water_tint = vec3(0.07, 0.26, 0.29);
uniform vec3 foam_color = vec3(0.80, 0.88, 0.91);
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
	float spd = 1.0 + storm_factor * 0.36;

	float n_ang = vnoise(vec2(cos(ang) * 2.5 + TIME * 0.42 * spd, sin(ang) * 2.5 - TIME * 0.32 * spd));
	float r_warp = r + (n_ang - 0.5) * 0.20;
	vec2 radial_dir = normalize(d + vec2(0.0001));
	float n_boil = fbm2(d * 6.0 - radial_dir * TIME * 1.85 * spd);
	float n_lace = vnoise(d * 13.0 - radial_dir * TIME * 2.65 * spd);

	float ring_a = pow(sin(r_warp * 15.0 - TIME * 3.8 * spd + n_boil * 2.8) * 0.5 + 0.5, 2.0);
	float ring_b = pow(sin(r_warp * 23.0 - TIME * 5.1 * spd - n_lace * 2.4) * 0.5 + 0.5, 2.6);
	float core_boil = (1.0 - smoothstep(0.06, 0.48, r_warp)) * (0.60 + 0.40 * n_boil);
	float mid_rings = smoothstep(0.14, 0.38, r_warp) * (1.0 - smoothstep(0.46, 0.92, r_warp)) * smoothstep(0.28, 0.76, ring_a * 0.58 + ring_b * 0.42) * (0.58 + 0.42 * n_lace);
	float outer_bubbles = smoothstep(0.26, 0.52, r_warp) * (1.0 - smoothstep(0.58, 0.98, r_warp)) * smoothstep(0.48, 0.82, n_lace * 0.65 + n_boil * 0.35) * 0.55;

	float foam = clamp((core_boil * 0.92 + mid_rings * 0.74 + outer_bubbles) * foam_intensity, 0.0, 0.95);
	float soft_outer = 1.0 - smoothstep(0.50, 0.98, r);

	ALBEDO = mix(water_tint, foam_color, smoothstep(0.18, 0.80, foam));
	ROUGHNESS = mix(0.18, 0.76, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.36, 0.14, foam);
	ALPHA = clamp(foam * soft_outer * 0.84, 0.0, 0.84);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 2
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	return sm

static func create_vapor_plume_material(opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform vec3 vapor_color : source_color = vec3(0.86, 0.92, 0.95);
uniform float density_scale = 0.52;
uniform float storm_factor = 0.0;

varying float v_seed;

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

void vertex() {
	v_seed = INSTANCE_CUSTOM.x * 13.7 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].y * 0.51;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	mat4 bb = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = bb;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(INV_VIEW_MATRIX[0].xyz, INV_VIEW_MATRIX[1].xyz, INV_VIEW_MATRIX[2].xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r >= 1.0) discard;

	float t = mod(TIME * 0.48, 256.0);
	vec2 swirl = vec2(cos(v_seed), sin(v_seed)) * 1.4;
	float n1 = vnoise(p * 2.5 + swirl + vec2(t * 0.35, -t * 0.68));
	float n2 = vnoise(p * 5.1 - swirl + vec2(-t * 0.45 + n1 * 1.1, -t * 0.95));
	float wisp = smoothstep(0.20, 0.76, n1 * 0.62 + n2 * 0.38);
	float env = pow(clamp(1.0 - r, 0.0, 1.0), 1.85);
	float soft_depth = 1.0;
	float d_raw = texture(depth_tex, SCREEN_UV).r;
	if (d_raw > 0.0001) {
		vec4 vd = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d_raw, 1.0);
		if (abs(vd.w) > 0.0001) {
			vd.xyz /= vd.w;
			soft_depth = clamp((VERTEX.z - vd.z) * 0.55, 0.0, 1.0);
		}
	}
	float alpha = env * wisp * soft_depth * COLOR.a * density_scale * (1.0 + storm_factor * 0.34);
	if (alpha < 0.01) discard;

	ALBEDO = vapor_color * COLOR.rgb * mix(0.84, 1.06, smoothstep(0.25, 0.85, n1));
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.04;
	BACKLIGHT = vec3(0.20, 0.24, 0.27);
	ALPHA = clamp(alpha, 0.0, 0.64);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 4
	if opts.has("density_scale"): sm.set_shader_parameter("density_scale", float(opts["density_scale"]))
	if opts.has("vapor_color"): sm.set_shader_parameter("vapor_color", opts["vapor_color"])
	return sm

static func create_impact_vfx(parent: Node3D, base_pos: Vector3, width: float, opts: Dictionary = {}) -> Node3D:
	var vfx_root := Node3D.new()
	vfx_root.name = "WaterfallImpactVFX"
	vfx_root.position = base_pos
	parent.add_child(vfx_root)

	var quality: String = str(opts.get("quality_profile", "medium"))
	var q_mul := 0.58 if quality == "low" else (1.25 if quality == "high" else 1.0)
	var vapor_amt := maxi(12, int(round(float(opts.get("particle_count", 28)) * q_mul)))
	var drop_amt := maxi(24, int(round(float(opts.get("drop_count", 64)) * q_mul)))
	var mist_alpha := clampf(float(opts.get("mist_intensity", 0.48)), 0.14, 0.76)
	var is_plunge := bool(opts.get("is_plunge", true))

	var vapor_mat := create_vapor_plume_material({"density_scale": mist_alpha})
	var drop_tex := _make_soft_radial_texture(
		Color(0.95, 0.98, 1.0, 0.95),
		Color(0.86, 0.94, 0.98, 0.46),
		Color(0.82, 0.92, 0.96, 0.0),
		32
	)

	# 1. Nubes volumétricas de vapor FBM ascendiendo y arremolinándose alrededor de la poza
	var mist := GPUParticles3D.new()
	mist.name = "WaterfallPlungeMist"
	mist.position = Vector3(0.0, 0.45 if is_plunge else 0.15, 0.80)
	mist.amount = vapor_amt
	mist.lifetime = 3.8 if is_plunge else 2.6
	mist.preprocess = 2.0
	mist.visibility_aabb = AABB(Vector3(-12.0, -2.0, -8.0), Vector3(24.0, 16.0, 20.0))
	var mpm := ParticleProcessMaterial.new()
	mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mpm.emission_box_extents = Vector3(width * 0.56, 0.35, 1.45 if is_plunge else 0.85)
	mpm.direction = Vector3(0.0, 0.68, 0.73).normalized()
	mpm.spread = 52.0
	mpm.initial_velocity_min = 0.85 if is_plunge else 0.65
	mpm.initial_velocity_max = 2.35 if is_plunge else 1.75
	mpm.damping_min = 0.45
	mpm.damping_max = 0.85
	mpm.gravity = Vector3(0.0, 0.44 if is_plunge else 0.25, 0.12)
	mpm.scale_min = 1.65 if is_plunge else 1.15
	mpm.scale_max = 3.65 if is_plunge else 2.45
	var s_curve := Curve.new()
	s_curve.add_point(Vector2(0.0, 0.48))
	s_curve.add_point(Vector2(0.35, 1.0))
	s_curve.add_point(Vector2(1.0, 1.55))
	var s_tex := CurveTexture.new()
	s_tex.curve = s_curve
	mpm.scale_curve = s_tex
	var alpha_curve := Gradient.new()
	alpha_curve.colors = PackedColorArray([
		Color(0.92, 0.96, 0.99, 0.0),
		Color(0.91, 0.95, 0.98, 0.84),
		Color(0.87, 0.92, 0.96, 0.52),
		Color(0.84, 0.90, 0.94, 0.0)
	])
	alpha_curve.offsets = PackedFloat32Array([0.0, 0.18, 0.62, 1.0])
	var alpha_ramp := GradientTexture1D.new()
	alpha_ramp.gradient = alpha_curve
	mpm.color_ramp = alpha_ramp
	mist.process_material = mpm
	var mq := QuadMesh.new()
	mq.size = Vector2(2.55, 2.15) if is_plunge else Vector2(1.85, 1.55)
	mq.material = vapor_mat
	mist.draw_pass_1 = mq
	mist.add_to_group("river_water_fx")
	vfx_root.add_child(mist)

	# 2. Columna de bruma alta envolviendo el tercio medio/inferior del cañón (ligero para MX350)
	if is_plunge:
		var high_mist := GPUParticles3D.new()
		high_mist.name = "WaterfallCanyonVaporDrift"
		high_mist.position = Vector3(0.0, 2.2, 1.9)
		high_mist.amount = maxi(8, int(round(12.0 * q_mul)))
		high_mist.lifetime = 5.0
		high_mist.preprocess = 2.5
		high_mist.visibility_aabb = AABB(Vector3(-14.0, -2.0, -8.0), Vector3(28.0, 18.0, 24.0))
		var hpm := ParticleProcessMaterial.new()
		hpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		hpm.emission_box_extents = Vector3(width * 0.72, 1.4, 1.8)
		hpm.direction = Vector3(0.0, 0.48, 0.88).normalized()
		hpm.spread = 60.0
		hpm.initial_velocity_min = 0.45
		hpm.initial_velocity_max = 1.25
		hpm.gravity = Vector3(0.0, 0.24, 0.18)
		hpm.scale_min = 2.2
		hpm.scale_max = 4.2
		var h_alpha := Gradient.new()
		h_alpha.colors = PackedColorArray([
			Color(0.90, 0.95, 0.98, 0.0),
			Color(0.90, 0.95, 0.98, 0.42),
			Color(0.86, 0.92, 0.96, 0.24),
			Color(0.84, 0.90, 0.94, 0.0)
		])
		h_alpha.offsets = PackedFloat32Array([0.0, 0.24, 0.65, 1.0])
		var h_ramp := GradientTexture1D.new()
		h_ramp.gradient = h_alpha
		hpm.color_ramp = h_ramp
		high_mist.process_material = hpm
		var hq := QuadMesh.new()
		hq.size = Vector2(2.9, 2.4)
		hq.material = create_vapor_plume_material({"density_scale": mist_alpha * 0.60})
		high_mist.draw_pass_1 = hq
		high_mist.add_to_group("river_water_fx")
		vfx_root.add_child(high_mist)

	# 3. Chorros balísticos explosivos de gotas a alta velocidad lanzados por la fuerza del impacto
	var drops := GPUParticles3D.new()
	drops.name = "WaterfallSplashDrops"
	drops.position = Vector3(0.0, 0.28, 0.35)
	drops.amount = drop_amt
	drops.lifetime = 0.98 if is_plunge else 0.78
	drops.preprocess = 0.65
	drops.visibility_aabb = AABB(Vector3(-9.0, -3.0, -5.0), Vector3(18.0, 12.0, 14.0))
	var dpm := ParticleProcessMaterial.new()
	dpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dpm.emission_box_extents = Vector3(width * 0.50, 0.24, 0.95)
	dpm.direction = Vector3(0.0, 0.78, 0.62).normalized()
	dpm.spread = 54.0
	dpm.initial_velocity_min = 2.8 if is_plunge else 2.2
	dpm.initial_velocity_max = 6.2 if is_plunge else 4.8
	dpm.gravity = Vector3(0.0, -11.4, 0.0)
	dpm.scale_min = 0.26
	dpm.scale_max = 0.64
	var d_curve := Gradient.new()
	d_curve.colors = PackedColorArray([
		Color(0.90, 0.95, 0.98, 0.0),
		Color(0.90, 0.96, 0.99, 0.58),
		Color(0.84, 0.92, 0.96, 0.30),
		Color(0.82, 0.91, 0.96, 0.0)
	])
	d_curve.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	var d_ramp := GradientTexture1D.new()
	d_ramp.gradient = d_curve
	dpm.color_ramp = d_ramp
	drops.process_material = dpm

	var dq := QuadMesh.new()
	dq.size = Vector2(0.14, 0.56)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	dm.vertex_color_use_as_albedo = true
	dm.albedo_texture = drop_tex
	dm.albedo_color = Color(0.88, 0.94, 0.98, 0.58)
	dm.roughness = 0.85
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
