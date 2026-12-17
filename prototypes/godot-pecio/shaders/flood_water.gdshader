shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Shader AAA de Agua Inundada protegida para Sentina C8 (15-45cm) y Lámina Superior de Bodega C9.
// - Ondas isotrópicas rotadas (sin rayas paralelas ni fogonazos especulares puntuales).
// - En C8: agua salobre translúcida que deja ver entablado húmedo y gradiente 15->45 cm.
// - En C9: velo cenital cristalino de superficie sumergida con destellos suaves sin tapar el fondo.

uniform vec4 color_shallow : source_color = vec4(0.082, 0.195, 0.182, 0.30);
uniform vec4 color_deep : source_color = vec4(0.032, 0.112, 0.128, 0.50);
uniform vec4 daylight_tint : source_color = vec4(0.88, 0.96, 0.94, 1.0);
uniform float is_deep_hold = 0.0;
uniform float surface_visibility = 0.85;
uniform float caustic_energy = 0.16;
#include "res://shaders/swimmer_visibility.gdshaderinc"

varying vec3 v_world_pos;

float caustic_pattern(vec2 p, float t) {
	float a = sin(p.x * 1.42 + t * 0.40 + cos(p.y * 1.24 - t * 0.29));
	float b = cos(p.y * 1.56 - t * 0.34 + sin(p.x * 1.31 + t * 0.24));
	float ridge = 1.0 - clamp(abs(a + b) * 0.68, 0.0, 1.0);
	return pow(ridge, 3.1);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wp.x * 0.72 + wp.z * 0.31 + TIME * 0.46) * 0.0024
		+ cos(-wp.x * 0.44 + wp.z * 0.82 - TIME * 0.35) * 0.0019
		+ sin((wp.x * 0.86 - wp.z * 0.52) * 1.35 + TIME * 0.58) * 0.0009;
	VERTEX.y += wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 p = v_world_pos.xz;
	// 4 vectores de onda no alineados para normal isotrópica orgánica (cero patrón de cebra)
	float w1 = sin(dot(p, vec2(1.73, 0.82)) + t * 0.52);
	float w2 = cos(dot(p, vec2(-0.91, 1.94)) - t * 0.43);
	float w3 = sin(dot(p, vec2(2.35, -1.68)) + t * 0.68);
	float w4 = cos(dot(p, vec2(-2.12, -2.05)) - t * 0.61);
	float nx = (w1 * 0.34 - w2 * 0.22 + w3 * 0.24 - w4 * 0.20) * 0.032;
	float nz = (w1 * 0.20 + w2 * 0.36 - w3 * 0.20 - w4 * 0.24) * 0.032;

	// Babor (-Z) más profundo (45 cm) que Estribor (+Z, 15 cm)
	float depth_grad = clamp((-v_world_pos.z + 5.2) / 10.4, 0.0, 1.0);
	float c_web = caustic_pattern(p * 0.66, t * 0.38) * 0.62
		+ caustic_pattern(p * 1.12 + vec2(4.1, -2.3), -t * 0.28) * 0.38;

	vec3 world_n = normalize(vec3(nx, 1.0, nz));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	float ndotv = clamp(dot(view_n, normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);

	// Focos naturales de brillo cenital bajo escotillas/boquetes de C8 y aberturas de C9
	float pool_p11 = exp(-dot(p - vec2(1.5, 5.15), p - vec2(1.5, 5.15)) * 0.11);
	float pool_p12 = exp(-dot(p - vec2(-4.5, -5.65), p - vec2(-4.5, -5.65)) * 0.13);
	float pool_p13 = exp(-dot(p - vec2(-17.5, -3.2), p - vec2(-17.5, -3.2)) * 0.13);
	float c8_pools = clamp(pool_p11 + pool_p12 + pool_p13, 0.0, 1.05);

	float pool_p16 = exp(-dot(p - vec2(-27.0, 0.0), p - vec2(-27.0, 0.0)) * 0.042);
	float pool_p15 = exp(-dot(p - vec2(13.2, 2.25), p - vec2(13.2, 2.25)) * 0.085);
	float c9_pools = clamp(pool_p16 + pool_p15 + pool_p13 * 0.85, 0.0, 1.05);

	// C8: agua de sentina realista y legible (deja leer tablas húmedas, pasarelas y gradiente)
	vec4 c8_base = mix(color_shallow, color_deep, depth_grad * 0.86);
	vec3 sky_refl = vec3(0.11, 0.22, 0.24) * daylight_tint.rgb;
	vec3 c8_col = c8_base.rgb
		+ vec3(0.12, 0.25, 0.23) * daylight_tint.rgb * c_web * (0.06 + c8_pools * 0.30)
		+ sky_refl * fresnel * 0.38;
	float c8_alpha = clamp(mix(0.20, 0.44, depth_grad) * surface_visibility + fresnel * 0.12 + c_web * c8_pools * 0.03, 0.18, 0.52);

	// C9: velo de superficie cristalino que enmarca la inmersión sin tapar el fondo
	vec3 c9_col = vec3(0.05, 0.20, 0.27)
		+ vec3(0.18, 0.58, 0.70) * c_web * (0.20 + c9_pools * 0.42)
		+ vec3(0.13, 0.36, 0.46) * fresnel * 0.38;
	float c9_alpha = clamp(0.035 + fresnel * 0.08 + c_web * (0.025 + c9_pools * 0.035), 0.03, 0.14);

	vec3 world_ray = normalize((INV_VIEW_MATRIX * vec4(-normalize(VIEW), 0.0)).xyz);
	float swimmer_clear = swimmer_visibility_at(v_world_pos, world_ray) * is_deep_hold;
	c9_alpha = mix(c9_alpha, 0.015, swimmer_clear);

	ALBEDO = mix(c8_col, c9_col, is_deep_hold);
	ALPHA = mix(c8_alpha, c9_alpha, is_deep_hold);
	ROUGHNESS = mix(0.30, 0.18, is_deep_hold);
	SPECULAR = mix(0.36, 0.44, is_deep_hold);
	METALLIC = 0.02;
	CLEARCOAT = mix(0.14, 0.16, is_deep_hold);
	CLEARCOAT_ROUGHNESS = 0.24;
	EMISSION = mix(
		vec3(0.10, 0.24, 0.22) * daylight_tint.rgb * c_web * caustic_energy * (0.06 + c8_pools * 0.65),
		vec3(0.14, 0.48, 0.60) * c_web * caustic_energy * (0.20 + c9_pools * 0.60),
		is_deep_hold
	);
	NORMAL = view_n;
}
