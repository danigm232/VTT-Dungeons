shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Proyección animada AAA de cáusticas submarinas en la Bodega Sumergida C9 (-6.4m)
// Red cáustica orgánica refinada sin saturación a blanco puro.

uniform vec4 caustic_tint : source_color = vec4(0.24, 0.76, 0.88, 0.34);
uniform float light_energy = 0.42;

varying vec3 v_world_pos;

float web(vec2 p, float t) {
	float a = sin(p.x * 2.05 + t * 1.15 + sin(p.y * 1.65 - t * 0.80));
	float b = cos(p.y * 2.35 - t * 0.98 + cos(p.x * 1.85 + t * 0.68));
	float c = sin((p.x - p.y) * 1.45 + t * 0.62);
	return clamp(1.0 - abs(a + b + c * 0.35) * 0.50, 0.0, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float w1 = pow(web(v_world_pos.xz * 0.72, TIME * 0.72), 3.0);
	float w2 = pow(web(v_world_pos.xz * 1.18 + vec2(3.7, 1.9), -TIME * 0.58), 3.4);
	float sparkle = pow(clamp(w1 * w2 * 1.9, 0.0, 1.0), 1.8);
	float web_val = clamp(w1 * 0.52 + w2 * 0.38 + sparkle * 0.34, 0.0, 1.0);

	// Focos orgánicos de mayor claridad marina en brecha P16 (-26, 0), pozo P14 (-17.5, -3.2) y escalera P15 (13.2, 2.25)
	float f_p16 = exp(-dot(v_world_pos.xz - vec2(-26.0, 0.0), v_world_pos.xz - vec2(-26.0, 0.0)) * 0.018);
	float f_p14 = exp(-dot(v_world_pos.xz - vec2(-17.5, -3.2), v_world_pos.xz - vec2(-17.5, -3.2)) * 0.036);
	float f_p15 = exp(-dot(v_world_pos.xz - vec2(13.2, 2.25), v_world_pos.xz - vec2(13.2, 2.25)) * 0.032);
	float focal_boost = 0.42 + clamp(f_p16 * 0.78 + f_p14 * 0.62 + f_p15 * 0.58, 0.0, 0.88);

	vec3 col = mix(caustic_tint.rgb, vec3(0.58, 0.90, 0.96), sparkle * 0.35);
	ALBEDO = col * web_val * focal_boost;
	ALPHA = clamp(caustic_tint.a * web_val * light_energy * focal_boost, 0.0, 0.38);
}
