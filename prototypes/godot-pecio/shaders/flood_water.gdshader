shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Shader AAA de Agua Inundada protegida para Sentina C8 (15-45cm) y Lámina Superior de Bodega C9.
// - En C8: agua salobre translúcida y natural que muestra las tablas mojadas y el gradiente 15->45 cm.
// - En C9: velo cenital cristalino de superficie sumergida con destellos suaves sin tapar el fondo.

uniform vec4 color_shallow : source_color = vec4(0.068, 0.162, 0.146, 0.34);
uniform vec4 color_deep : source_color = vec4(0.026, 0.092, 0.106, 0.54);
uniform float is_deep_hold = 0.0;
uniform float surface_visibility = 0.85;
uniform float caustic_energy = 0.14;
#include "res://shaders/swimmer_visibility.gdshaderinc"

varying vec3 v_world_pos;

float caustic_pattern(vec2 p, float t) {
	float a = sin(p.x * 1.45 + t * 0.42 + cos(p.y * 1.25 - t * 0.31));
	float b = cos(p.y * 1.60 - t * 0.36 + sin(p.x * 1.35 + t * 0.25));
	float ridge = 1.0 - clamp(abs(a + b) * 0.68, 0.0, 1.0);
	return pow(ridge, 3.0);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wp.x * 0.72 + TIME * 0.48) * 0.0028
		+ cos(wp.z * 0.88 - TIME * 0.36) * 0.0022
		+ sin((wp.x - wp.z) * 1.4 + TIME * 0.62) * 0.0010;
	VERTEX.y += wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	float r1 = sin(v_world_pos.x * 1.85 + t * 0.55 + v_world_pos.z * 1.05);
	float r2 = cos(v_world_pos.z * 2.15 - t * 0.44 - v_world_pos.x * 0.95);
	float r3 = sin((v_world_pos.x + v_world_pos.z) * 3.4 - t * 0.82);
	float nx = (r1 * 0.52 + r3 * 0.26) * 0.038;
	float nz = (r2 * 0.52 - r3 * 0.26) * 0.038;

	// Babor (-Z) más profundo (45 cm) que Estribor (+Z, 15 cm)
	float depth_grad = clamp((-v_world_pos.z + 4.8) / 9.6, 0.0, 1.0);
	float c_web = caustic_pattern(v_world_pos.xz * 0.68, t * 0.40) * 0.62
		+ caustic_pattern(v_world_pos.xz * 1.15 + vec2(4.1, -2.3), -t * 0.30) * 0.38;

	vec3 world_n = normalize(vec3(nx, 1.0, nz));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	float ndotv = clamp(dot(view_n, normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0);

	// Focos naturales de brillo cenital bajo escotillas/boquetes de C8 y aberturas de C9
	float pool_p11 = exp(-dot(v_world_pos.xz - vec2(1.5, 5.15), v_world_pos.xz - vec2(1.5, 5.15)) * 0.14);
	float pool_p12 = exp(-dot(v_world_pos.xz - vec2(-4.5, -5.65), v_world_pos.xz - vec2(-4.5, -5.65)) * 0.16);
	float pool_p13 = exp(-dot(v_world_pos.xz - vec2(-17.5, -3.2), v_world_pos.xz - vec2(-17.5, -3.2)) * 0.16);
	float c8_pools = clamp(pool_p11 + pool_p12 + pool_p13, 0.0, 1.1);

	float pool_p16 = exp(-dot(v_world_pos.xz - vec2(-27.0, 0.0), v_world_pos.xz - vec2(-27.0, 0.0)) * 0.045);
	float pool_p15 = exp(-dot(v_world_pos.xz - vec2(13.2, 2.25), v_world_pos.xz - vec2(13.2, 2.25)) * 0.09);
	float c9_pools = clamp(pool_p16 + pool_p15 + pool_p13 * 0.85, 0.0, 1.1);

	// C8: agua de sentina realista — reflejo suave y transparencia alta para ver el entablado mojado
	vec4 c8_base = mix(color_shallow, color_deep, depth_grad * 0.85);
	vec3 c8_col = c8_base.rgb
		+ vec3(0.11, 0.24, 0.22) * c_web * (0.08 + c8_pools * 0.28)
		+ vec3(0.10, 0.22, 0.24) * fresnel * 0.42;
	float c8_alpha = clamp(mix(0.24, 0.48, depth_grad) * surface_visibility + fresnel * 0.14 + c_web * c8_pools * 0.04, 0.20, 0.58);

	// C9: velo de superficie cristalino que enmarca la inmersión sin ocultar el fondo
	vec3 c9_col = vec3(0.05, 0.20, 0.27)
		+ vec3(0.18, 0.58, 0.70) * c_web * (0.24 + c9_pools * 0.45)
		+ vec3(0.14, 0.38, 0.48) * fresnel * 0.42;
	float c9_alpha = clamp(0.045 + fresnel * 0.09 + c_web * (0.030 + c9_pools * 0.040), 0.04, 0.16);

	vec3 world_ray = normalize((INV_VIEW_MATRIX * vec4(-normalize(VIEW), 0.0)).xyz);
	float swimmer_clear = swimmer_visibility_at(v_world_pos, world_ray) * is_deep_hold;
	c9_alpha = mix(c9_alpha, 0.02, swimmer_clear);

	ALBEDO = mix(c8_col, c9_col, is_deep_hold);
	ALPHA = mix(c8_alpha, c9_alpha, is_deep_hold);
	ROUGHNESS = mix(0.24, 0.16, is_deep_hold);
	SPECULAR = mix(0.46, 0.52, is_deep_hold);
	METALLIC = 0.02;
	CLEARCOAT = mix(0.28, 0.20, is_deep_hold);
	CLEARCOAT_ROUGHNESS = 0.18;
	EMISSION = mix(
		vec3(0.09, 0.22, 0.21) * c_web * caustic_energy * (0.08 + c8_pools * 0.55),
		vec3(0.14, 0.48, 0.60) * c_web * caustic_energy * (0.22 + c9_pools * 0.65),
		is_deep_hold
	);
	NORMAL = view_n;
}
