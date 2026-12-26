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

	// Reflejos orgánicos deformados de luz filtrada bajo aberturas (sin parches circulares artificiales!)
	vec2 pw = p + vec2(w1 - w3 * 0.7, w2 + w4 * 0.7) * 0.95;
	float d_p11 = dot((pw - vec2(1.5, 5.15)) * vec2(0.75, 1.15), (pw - vec2(1.5, 5.15)) * vec2(0.75, 1.15));
	float d_p12 = dot((pw - vec2(-4.5, -5.65)) * vec2(0.85, 1.10), (pw - vec2(-4.5, -5.65)) * vec2(0.85, 1.10));
	float d_p13 = dot((pw - vec2(-17.5, -3.2)) * vec2(0.72, 1.18), (pw - vec2(-17.5, -3.2)) * vec2(0.72, 1.18));
	float c8_pools = clamp((exp(-d_p11 * 0.085) + exp(-d_p12 * 0.095) + exp(-d_p13 * 0.085)) * (0.55 + 0.45 * c_web), 0.0, 0.72);

	// En C9 la luz natural entra SOLO por la brecha de popa P16 (el resto queda abisal y oscuro)
	float pool_p16 = exp(-dot(pw - vec2(-27.2, 0.0), pw - vec2(-27.2, 0.0)) * 0.036);
	float c9_pools = clamp(pool_p16, 0.0, 0.85);

	// C8: agua salobre verdosa realista con gradiente claro de calado (15 cm estribor -> 45 cm babor) y reflejo húmedo
	float murk_n = sin(p.x * 0.38 + cos(p.y * 0.44)) * 0.5 + 0.5;
	vec4 c8_base = mix(color_shallow, color_deep, clamp(depth_grad * 0.92 + murk_n * 0.10, 0.0, 1.0));
	vec3 sky_refl = vec3(0.08, 0.17, 0.18) * daylight_tint.rgb;
	vec3 c8_col = c8_base.rgb
		+ vec3(0.09, 0.19, 0.17) * daylight_tint.rgb * c_web * (0.04 + c8_pools * 0.28)
		+ sky_refl * fresnel * (0.34 + depth_grad * 0.22);
	float c8_alpha = clamp(mix(0.18, 0.58, pow(depth_grad, 0.90)) * surface_visibility + fresnel * 0.14 + c_web * c8_pools * 0.02, 0.16, 0.66);

	// C9: velo submarino oscuro y opresivo (sin neón cian; solo sutil claridad azul-petróleo en P16)
	vec3 c9_col = vec3(0.015, 0.055, 0.075)
		+ vec3(0.08, 0.24, 0.30) * c_web * (0.04 + c9_pools * 0.38)
		+ vec3(0.04, 0.12, 0.16) * fresnel * (0.14 + c9_pools * 0.34);
	float c9_alpha = clamp(0.025 + fresnel * 0.06 + c_web * c9_pools * 0.03, 0.02, 0.10);

	vec3 world_ray = normalize((INV_VIEW_MATRIX * vec4(-normalize(VIEW), 0.0)).xyz);
	float swimmer_clear = swimmer_visibility_at(v_world_pos, world_ray) * is_deep_hold;
	c9_alpha = mix(c9_alpha, 0.012, swimmer_clear);

	ALBEDO = mix(c8_col, c9_col, is_deep_hold);
	ALPHA = mix(c8_alpha, c9_alpha, is_deep_hold);
	ROUGHNESS = mix(mix(0.24, 0.18, depth_grad), 0.22, is_deep_hold);
	SPECULAR = mix(0.42, 0.28, is_deep_hold);
	METALLIC = 0.02;
	CLEARCOAT = mix(0.22, 0.08, is_deep_hold);
	CLEARCOAT_ROUGHNESS = 0.20;
	EMISSION = mix(
		vec3(0.05, 0.13, 0.12) * daylight_tint.rgb * c_web * caustic_energy * (0.04 + c8_pools * 0.50),
		vec3(0.05, 0.18, 0.22) * c_web * caustic_energy * c9_pools * 0.55,
		is_deep_hold
	);
	NORMAL = view_n;
}
