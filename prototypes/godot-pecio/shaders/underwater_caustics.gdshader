shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Proyección submarina sutil en la Bodega Sumergida C9 (-6.4m)
// Sin efecto neón: cáusticas apagadas en azul-petróleo natural confinadas a la brecha de popa P16
// (y un susurro mínimo bajo el boquete P14), dejando el resto de la bodega oscuro según canon.

uniform vec4 caustic_tint : source_color = vec4(0.15, 0.40, 0.46, 0.24);
uniform float light_energy = 0.34;

varying vec3 v_world_pos;

float web(vec2 p, float t) {
	float a = sin(p.x * 2.02 + t * 0.85 + sin(p.y * 1.62 - t * 0.62));
	float b = cos(p.y * 2.31 - t * 0.76 + cos(p.x * 1.82 + t * 0.52));
	float c = sin((p.x - p.y) * 1.44 + t * 0.46);
	return clamp(1.0 - abs(a + b + c * 0.35) * 0.50, 0.0, 1.0);
}

float sample_caustic(vec2 p, float t) {
	float w1 = pow(web(p * 0.72, t * 0.62), 3.1);
	float w2 = pow(web(p * 1.18 + vec2(3.7, 1.9), -t * 0.50), 3.4);
	float sparkle = pow(clamp(w1 * w2 * 1.8, 0.0, 1.0), 2.1);
	return clamp(w1 * 0.52 + w2 * 0.36 + sparkle * 0.24, 0.0, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float t = TIME;
	vec2 disp = vec2(0.028, -0.018);
	float cr = sample_caustic(p + disp, t);
	float cg = sample_caustic(p, t);
	float cb = sample_caustic(p - disp, t);
	float avg = (cr + cg + cb) * 0.3333;

	// Solo la brecha submarina de popa P16 (-27.0, 0) deja pasar cáusticas naturales (+ susurro mínimo en P14)
	float f_p16 = exp(-dot(p - vec2(-27.0, 0.0), p - vec2(-27.0, 0.0)) * 0.024);
	float f_p14 = exp(-dot(p - vec2(-18.2, -3.2), p - vec2(-18.2, -3.2)) * 0.055);
	float focal_boost = clamp(f_p16 * 0.92 + f_p14 * 0.14, 0.0, 0.96);

	vec3 dispersed = vec3(cr * 0.80, cg * 0.98, cb * 1.04);
	vec3 col = mix(caustic_tint.rgb * dispersed, vec3(0.28, 0.56, 0.62) * dispersed, pow(avg, 2.2) * 0.22);
	ALBEDO = col * focal_boost;
	ALPHA = clamp(caustic_tint.a * avg * light_energy * focal_boost, 0.0, 0.22);
}
