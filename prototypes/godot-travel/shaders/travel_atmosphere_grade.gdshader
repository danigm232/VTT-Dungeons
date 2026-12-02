shader_type canvas_item;

uniform vec4 grade_tint : source_color = vec4(1.0, 0.99, 0.97, 1.0);
uniform float fog_veil : hint_range(0.0, 0.65) = 0.06;
uniform vec4 fog_color : source_color = vec4(0.70, 0.80, 0.86, 1.0);
uniform float god_rays_strength : hint_range(0.0, 0.6) = 0.14;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.20;
uniform float letterbox_ratio : hint_range(0.0, 0.16) = 0.0;
uniform float horizon_uv_y : hint_range(0.2, 0.75) = 0.42;

void fragment() {
	// Subtle soft diagonal atmospheric sunlight shafts from upper right/left
	float diag = UV.x * 0.62 - UV.y * 0.38;
	float ray = max(0.0, sin(diag * 7.5 + TIME * 0.18)) * max(0.0, cos(diag * 3.8 - TIME * 0.10));
	ray = pow(ray, 1.8);
	float upper_fade = (1.0 - smoothstep(0.05, 0.62, UV.y));
	vec3 rays = vec3(1.0, 0.94, 0.80) * ray * god_rays_strength * 0.48 * upper_fade;

	float horizon_mist = exp(-pow((UV.y - horizon_uv_y) * 5.2, 2.0)) * fog_veil;
	vec3 out_col = mix(rays, fog_color.rgb, clamp(horizon_mist, 0.0, 0.65)) * grade_tint.rgb;

	float edge_dist = length((UV - vec2(0.5)) * vec2(1.12, 1.0));
	float vig = smoothstep(0.48, 0.98, edge_dist) * vignette_strength;
	float alpha = clamp(horizon_mist * 0.48 + ray * god_rays_strength * 0.42 + vig * 0.58, 0.0, 0.82);

	vec3 final_col = mix(out_col, vec3(0.03, 0.04, 0.06), clamp(vig / max(alpha, 0.001), 0.0, 1.0));

	if (letterbox_ratio > 0.002 && (UV.y < letterbox_ratio || UV.y > 1.0 - letterbox_ratio)) {
		final_col = vec3(0.02, 0.025, 0.035);
		alpha = 0.96;
	}

	COLOR = vec4(final_col, alpha);
}
