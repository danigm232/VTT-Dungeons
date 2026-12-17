shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Proyección animada AAA de cáusticas submarinas en la Bodega Sumergida C9 (-6.4m)
// Red doble octava con sutil dispersión cromática RGB (firma submarina) y refuerzo en P16/P14/cofre/P15.

uniform vec4 caustic_tint : source_color = vec4(0.24, 0.78, 0.90, 0.36);
uniform float light_energy = 0.52;

varying vec3 v_world_pos;

float web(vec2 p, float t) {
	float a = sin(p.x * 2.02 + t * 1.08 + sin(p.y * 1.62 - t * 0.76));
	float b = cos(p.y * 2.31 - t * 0.94 + cos(p.x * 1.82 + t * 0.64));
	float c = sin((p.x - p.y) * 1.44 + t * 0.58);
	return clamp(1.0 - abs(a + b + c * 0.35) * 0.50, 0.0, 1.0);
}

float sample_caustic(vec2 p, float t) {
	float w1 = pow(web(p * 0.70, t * 0.70), 3.0);
	float w2 = pow(web(p * 1.15 + vec2(3.7, 1.9), -t * 0.56), 3.3);
	float sparkle = pow(clamp(w1 * w2 * 2.0, 0.0, 1.0), 1.85);
	return clamp(w1 * 0.50 + w2 * 0.38 + sparkle * 0.34, 0.0, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float t = TIME;
	// Sutil dispersión cromática por refracción submarina
	vec2 disp = vec2(0.038, -0.024);
	float cr = sample_caustic(p + disp, t);
	float cg = sample_caustic(p, t);
	float cb = sample_caustic(p - disp, t);
	float avg = (cr + cg + cb) * 0.3333;

	// Focos orgánicos en brecha P16 (-26.5, 0), pozo P14 (-17.5, -3.2), cofre (-19.5, -3.2) y escalera P15 (13.2, 2.25)
	float f_p16 = exp(-dot(p - vec2(-26.5, 0.0), p - vec2(-26.5, 0.0)) * 0.016);
	float f_p14 = exp(-dot(p - vec2(-18.2, -3.2), p - vec2(-18.2, -3.2)) * 0.030);
	float f_p15 = exp(-dot(p - vec2(13.2, 2.25), p - vec2(13.2, 2.25)) * 0.028);
	float f_bow = exp(-dot(p - vec2(22.0, -0.5), p - vec2(22.0, -0.5)) * 0.032);
	float focal_boost = 0.44 + clamp(f_p16 * 0.85 + f_p14 * 0.72 + f_p15 * 0.60 + f_bow * 0.42, 0.0, 0.96);

	vec3 dispersed = vec3(cr * 0.82, cg * 1.04, cb * 1.12);
	vec3 col = mix(caustic_tint.rgb * dispersed, vec3(0.60, 0.92, 0.98) * dispersed, pow(avg, 2.0) * 0.38);
	ALBEDO = col * focal_boost;
	ALPHA = clamp(caustic_tint.a * avg * light_energy * focal_boost, 0.0, 0.42);
}
