shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Haces volumétricos subacuáticos y cenitales AAA con caída gaussiana sedosa y sin cortes horizontales rígidos
uniform vec4 shaft_color : source_color = vec4(0.30, 0.86, 0.96, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.22;
uniform float speed : hint_range(0.1, 3.0) = 0.48;

void fragment() {
	// Atenuación Fresnel suave que disuelve completamente los bordes laterales del cilindro desde cualquier cámara
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(clamp(ndotv, 0.0, 1.0), 3.25);

	// En Godot 4 CylinderMesh mapea el lateral en UV.y ∈ [0.0, 0.5]; normalizamos a [0, 1]
	float y_u = clamp(UV.y * 2.0, 0.0, 1.0);
	float top_fade = pow(smoothstep(0.0, 0.38, y_u), 1.3);
	float bot_fade = pow(1.0 - smoothstep(0.24, 0.98, y_u), 1.55);
	float v_fade = top_fade * bot_fade;

	// Filamentos de luz orgánica deslizándose suavemente por el haz
	float s1 = sin(UV.x * 25.1327 + TIME * speed * 0.85 + sin(y_u * 3.4 - TIME * speed * 0.48)) * 0.5 + 0.5;
	float s2 = cos(UV.x * 43.9823 - TIME * speed * 0.62 + y_u * 2.2) * 0.5 + 0.5;
	float s3 = sin(UV.x * 69.1150 + TIME * speed * 0.42 - y_u * 4.1) * 0.5 + 0.5;
	float streaks = 0.38 + 0.62 * pow(s1 * 0.48 + s2 * 0.34 + s3 * 0.18, 1.45);

	// Núcleo sutilmente más luminoso en el tercio superior
	vec3 core_col = mix(shaft_color.rgb, vec3(0.92, 0.98, 1.0), clamp((1.0 - y_u) * 0.28 * streaks, 0.0, 0.32));
	float alpha = clamp(edge_fade * v_fade * streaks * intensity, 0.0, 0.34);
	ALBEDO = core_col * (0.72 + 0.36 * streaks);
	ALPHA = alpha;
}
