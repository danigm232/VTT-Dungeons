shader_type canvas_item;
render_mode blend_add;
// CORRECCIÓN 03 — Pixel-Locked Emissive Twin Shader for `RetiroMaritimeSanctuary/EmissiveOverlay`.
// Applies the EXACT SAME 2-step 3D Z-depth UV parallax warp as `travel_retiro_depth_25d.gdshader`
// so every nocturnal window, Temple A5 brazier, A1 campfire, A3/A4 hearth & A2 lantern stays
// 100% locked to its architectural surface while panning!

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float cam_parallax_uv : hint_range(-0.04, 0.04) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float d0 = texture(depth_tex, UV).r;
	float shift0 = cam_parallax_uv * (d0 - depth_pivot) * relief_strength;
	vec2 uv1 = clamp(UV + vec2(shift0, 0.0), vec2(0.0005), vec2(0.9995));
	float d1 = texture(depth_tex, uv1).r;
	float d_eff = mix(d0, d1, 0.55);
	float shift_f = cam_parallax_uv * (d_eff - depth_pivot) * relief_strength;
	vec2 uv_f = clamp(UV + vec2(shift_f, 0.0), vec2(0.0005), vec2(0.9995));

	vec4 em = texture(TEXTURE, uv_f);
	if (em.a < 0.005) {
		discard;
	}
	COLOR = em * v_modulate;
}
