shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Haces volumétricos subacuáticos y cenitales AAA con atenuación Fresnel sedosa y filamentos de luz animados
uniform vec4 shaft_color : source_color = vec4(0.32, 0.82, 0.92, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.24;
uniform float speed : hint_range(0.1, 3.0) = 0.55;

void fragment() {
	// Atenuación Fresnel suave que disuelve completamente los bordes laterales del cilindro desde cualquier ángulo
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(clamp(ndotv, 0.0, 1.0), 2.85);

	// En Godot 4 CylinderMesh mapea el lateral en UV.y ∈ [0.0, 0.5]; normalizamos a [0, 1]
	float y_u = clamp(UV.y * 2.0, 0.0, 1.0);
	float top_fade = smoothstep(0.0, 0.28, y_u);
	float bot_fade = 1.0 - smoothstep(0.30, 0.96, y_u);
	float v_fade = top_fade * bot_fade;

	// Filamentos de luz orgánica deslizándose a lo largo del haz (sin bandas rígidas)
	float s1 = sin(UV.x * 31.4159 + TIME * speed * 0.95 + sin(y_u * 3.8 - TIME * speed * 0.55)) * 0.5 + 0.5;
	float s2 = cos(UV.x * 50.2655 - TIME * speed * 0.72 + y_u * 2.4) * 0.5 + 0.5;
	float s3 = sin(UV.x * 75.3982 + TIME * speed * 0.48 - y_u * 4.5) * 0.5 + 0.5;
	float streaks = 0.44 + 0.56 * pow(s1 * 0.50 + s2 * 0.32 + s3 * 0.18, 1.35);

	// Núcleo más cálido/luminoso en el tercio superior del haz
	vec3 core_col = mix(shaft_color.rgb, vec3(0.86, 0.97, 1.0), clamp((1.0 - y_u) * 0.35 * streaks, 0.0, 0.40));
	float alpha = clamp(edge_fade * v_fade * streaks * intensity, 0.0, 0.38);
	ALBEDO = core_col * (0.78 + 0.38 * streaks);
	ALPHA = alpha;
}
