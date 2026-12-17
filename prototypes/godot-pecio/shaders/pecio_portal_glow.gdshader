shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Fondo oceánico retroiluminado suave para la brecha sumergida de popa P16 en C9 (sin borde rectangular)
uniform vec4 inner_color : source_color = vec4(0.32, 0.88, 0.98, 1.0);
uniform vec4 outer_color : source_color = vec4(0.05, 0.28, 0.38, 1.0);
uniform float portal_energy = 1.0;

void fragment() {
	vec2 uv = (UV - vec2(0.5, 0.44)) * vec2(1.0, 1.12);
	float dist = length(uv) * 2.0;
	float ray = sin(atan(uv.y, uv.x) * 7.0 + TIME * 0.35) * 0.5 + 0.5;
	float glow = pow(clamp(1.0 - smoothstep(0.0, 1.02, dist), 0.0, 1.0), 1.85);
	float core = pow(clamp(1.0 - smoothstep(0.0, 0.55, dist), 0.0, 1.0), 2.1);
	// Más luminoso hacia la superficie superior del océano
	float sky_bias = mix(0.68, 1.18, clamp(1.0 - UV.y, 0.0, 1.0));
	vec3 col = mix(outer_color.rgb, inner_color.rgb, core * 0.82 + ray * 0.14) * sky_bias;
	float alpha = clamp((glow * 0.72 + core * 0.32) * (0.86 + 0.14 * ray) * portal_energy, 0.0, 0.88);
	ALBEDO = col;
	ALPHA = alpha;
}
