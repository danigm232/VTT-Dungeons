shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Menisco orgánico plateado-cian de bolsa de aire atrapada bajo el techo de C9 (sin aspecto de disco rígido)
uniform vec4 air_tint : source_color = vec4(0.68, 0.92, 0.96, 1.0);
uniform float opacity_max : hint_range(0.0, 0.6) = 0.28;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	float wobble = sin(UV.x * 11.0 + TIME * 1.45) * cos(UV.y * 10.0 - TIME * 1.15) * 0.024;
	float dome = clamp(1.0 - r * r, 0.0, 1.0) * 0.11;
	VERTEX.y += dome + wobble * clamp(1.0 - r, 0.0, 1.0);
}

void fragment() {
	vec2 c = v_uv - vec2(0.5);
	float ang = atan(c.y, c.x);
	float edge_noise = 0.82 + 0.10 * sin(ang * 3.0 + TIME * 0.6) + 0.06 * cos(ang * 5.0 - TIME * 0.85) + 0.04 * sin(ang * 7.0 + TIME * 0.4);
	float r = length(c) * 2.0 / max(edge_noise, 0.2);
	float mask = pow(clamp(1.0 - smoothstep(0.18, 0.98, r), 0.0, 1.0), 1.65);

	float rip = sin(v_uv.x * 18.0 + TIME * 1.8) * cos(v_uv.y * 16.0 - TIME * 1.4);
	float rim_ring = exp(-pow((r - 0.66) * 5.0, 2.0)) * 0.42;
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.0);

	ALBEDO = air_tint.rgb * (0.78 + 0.22 * rip + fresnel * 0.25);
	ROUGHNESS = 0.08;
	SPECULAR = 0.85;
	EMISSION = air_tint.rgb * (0.28 + rim_ring * 0.55 + fresnel * 0.28) * mask;
	ALPHA = clamp((mask * 0.72 + rim_ring * 0.45) * opacity_max * (1.0 - smoothstep(0.82, 1.0, r)), 0.0, 0.36);
}
