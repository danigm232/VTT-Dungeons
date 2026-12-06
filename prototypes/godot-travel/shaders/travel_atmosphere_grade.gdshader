shader_type canvas_item;

uniform vec4 grade_tint : source_color = vec4(1.0, 0.99, 0.97, 1.0);
uniform vec4 ray_color : source_color = vec4(1.0, 0.92, 0.74, 1.0);
uniform float sun_screen_x : hint_range(0.0, 1.0) = 0.70;
uniform float fog_veil : hint_range(0.0, 0.65) = 0.06;
uniform vec4 fog_color : source_color = vec4(0.70, 0.80, 0.86, 1.0);
uniform float god_rays_strength : hint_range(0.0, 0.6) = 0.14;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.20;
uniform float letterbox_ratio : hint_range(0.0, 0.16) = 0.0;
uniform float horizon_uv_y : hint_range(0.2, 0.75) = 0.42;
uniform float rainbow_strength : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Directional crepuscular sunlight shafts radiating softly from actual sun X position
	float dx = UV.x - sun_screen_x;
	float dy = max(0.04, UV.y + 0.18);
	float angle = dx / dy;
	float ray = max(0.0, sin(angle * 8.5 + TIME * 0.14)) * max(0.0, cos(angle * 4.2 - TIME * 0.08));
	ray = pow(ray, 1.9);
	float sun_cone = exp(-abs(dx) * 1.45);
	float upper_fade = (1.0 - smoothstep(0.06, 0.68, UV.y));
	vec3 rays = ray_color.rgb * ray * sun_cone * god_rays_strength * 0.62 * upper_fade;

	float horizon_mist = exp(-pow((UV.y - horizon_uv_y) * 4.8, 2.0)) * fog_veil;
	vec3 out_col = mix(rays, fog_color.rgb, clamp(horizon_mist, 0.0, 0.68)) * grade_tint.rgb;

	// Subtle optical post-rain rainbow arc over the ocean horizon
	float rb_alpha = 0.0;
	if (rainbow_strength > 0.01 && UV.y < horizon_uv_y + 0.05) {
		vec2 rc = (UV - vec2(0.56, horizon_uv_y + 0.12)) * vec2(1.55, 1.0);
		float rdist = length(rc);
		float band = (rdist - 0.34) / 0.055;
		if (band > 0.0 && band < 1.0) {
			float arc_fade = sin(band * 3.14159) * smoothstep(horizon_uv_y + 0.04, horizon_uv_y - 0.12, UV.y);
			vec3 rb = vec3(
				0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.00)),
				0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.33)),
				0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.67))
			);
			rb_alpha = arc_fade * rainbow_strength * 0.24;
			out_col = mix(out_col, mix(out_col, rb, 0.85), clamp(rb_alpha * 2.5, 0.0, 1.0));
		}
	}

	float edge_dist = length((UV - vec2(0.5)) * vec2(1.12, 1.0));
	float vig = smoothstep(0.48, 0.98, edge_dist) * vignette_strength;
	float flash_a = storm_flash * 0.18;
	float alpha = clamp(horizon_mist * 0.48 + ray * sun_cone * god_rays_strength * 0.48 + vig * 0.58 + rb_alpha + flash_a, 0.0, 0.84);

	vec3 final_col = mix(out_col, vec3(0.03, 0.04, 0.06), clamp(vig / max(alpha, 0.001), 0.0, 1.0));
	final_col = mix(final_col, vec3(0.76, 0.86, 1.0), clamp(flash_a / max(alpha, 0.001), 0.0, 0.75));

	if (letterbox_ratio > 0.002 && (UV.y < letterbox_ratio || UV.y > 1.0 - letterbox_ratio)) {
		final_col = vec3(0.02, 0.025, 0.035);
		alpha = 0.96;
	}

	COLOR = vec4(final_col, alpha);
}
