shader_type canvas_item;
render_mode blend_add;
// CORRECCIÓN 03 (Pass 3b) — Pixel-Locked Emissive Twin Shader for `RetiroMaritimeSanctuary/EmissiveOverlay`.
// Uses the EXACT SAME 4-step smoothed-depth inverse warp as `travel_retiro_depth_25d.gdshader`!

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float cam_parallax_uv : hint_range(-0.06, 0.06) = 0.0;
uniform float cam_parallax_y : hint_range(-0.03, 0.03) = 0.0;
uniform float approach_fan : hint_range(0.0, 0.05) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float sample_smooth_depth(vec2 uv, vec2 px) {
	float c = texture(depth_tex, uv).r;
	float l = texture(depth_tex, clamp(uv + vec2(-px.x * 2.5, 0.0), vec2(0.0), vec2(1.0))).r;
	float r = texture(depth_tex, clamp(uv + vec2( px.x * 2.5, 0.0), vec2(0.0), vec2(1.0))).r;
	float u = texture(depth_tex, clamp(uv + vec2(0.0, -px.y * 2.0), vec2(0.0), vec2(1.0))).r;
	float d = texture(depth_tex, clamp(uv + vec2(0.0,  px.y * 2.0), vec2(0.0), vec2(1.0))).r;
	float w = 2.0;
	float acc = c * 2.0;
	if (l > 0.01) { acc += l; w += 1.0; }
	if (r > 0.01) { acc += r; w += 1.0; }
	if (u > 0.01) { acc += u; w += 1.0; }
	if (d > 0.01) { acc += d; w += 1.0; }
	return acc / w;
}

vec2 compute_relief_uv(vec2 uv, vec2 px, float p_x, float p_y, float fan, float pivot, float strength) {
	float px_local = p_x + (uv.x - 0.5) * fan;
	if (abs(px_local) < 0.00004 && abs(p_y) < 0.00004) {
		return uv;
	}
	vec2 p = vec2(px_local, p_y) * strength;
	float d = sample_smooth_depth(uv, px);
	if (d <= 0.01) {
		return uv;
	}
	for (int i = 0; i < 4; i++) {
		vec2 tuv = clamp(uv + p * (d - pivot), vec2(0.0005), vec2(0.9995));
		float dn = sample_smooth_depth(tuv, px);
		if (dn > 0.01) {
			d = mix(d, dn, 0.58);
		}
	}
	return clamp(uv + p * (d - pivot), vec2(0.0005), vec2(0.9995));
}

void fragment() {
	vec2 uv_f = compute_relief_uv(UV, TEXTURE_PIXEL_SIZE, cam_parallax_uv, cam_parallax_y, approach_fan, depth_pivot, relief_strength);
	vec4 em = texture(TEXTURE, uv_f);
	if (em.a < 0.005) {
		discard;
	}
	COLOR = em * v_modulate;
}
