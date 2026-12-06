shader_type canvas_item;
// HD-2D Stratified Atmospheric Post-Grade (EXP01-R2 Fase 7):
// Replaces uniform screen-wide fog tinting with depth-stratified drifting marine mist concentrated
// around the horizon & distant landmarks while keeping foreground actors & boat crisp and legible.

uniform vec4 grade_tint : source_color = vec4(1.0, 0.99, 0.97, 1.0);
uniform vec4 ray_color : source_color = vec4(1.0, 0.92, 0.74, 1.0);
uniform float sun_screen_x : hint_range(0.0, 1.0) = 0.70;
uniform float fog_veil : hint_range(0.0, 0.65) = 0.06;
uniform vec4 fog_color : source_color = vec4(0.76, 0.86, 0.91, 1.0);
uniform float god_rays_strength : hint_range(0.0, 0.6) = 0.14;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.18;
uniform float letterbox_ratio : hint_range(0.0, 0.16) = 0.0;
uniform float horizon_uv_y : hint_range(0.2, 0.75) = 0.42;
uniform float rainbow_strength : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	// Directional crepuscular sunlight shafts radiating softly from actual sun X position
	float dx = UV.x - sun_screen_x;
	float dy = max(0.04, UV.y + 0.18);
	float angle = dx / dy;
	float ray = max(0.0, sin(angle * 8.5 + TIME * 0.14)) * max(0.0, cos(angle * 4.2 - TIME * 0.08));
	ray = pow(ray, 1.9);
	float sun_cone = exp(-abs(dx) * 1.45);
	float upper_fade = (1.0 - smoothstep(0.06, 0.68, UV.y));
	float ray_mask = ray * sun_cone * god_rays_strength * upper_fade;
	vec3 rays = ray_color.rgb * ray_mask * 0.62;

	// Depth-stratified coastal mist: organic drifting wisps concentrated at horizon & mid-sea,
	// tapering cleanly toward foreground boat/heroes (y > 0.76) so actors NEVER muddy out!
	float mist_drift = vnoise(vec2(UV.x * 3.8 + TIME * 0.035, UV.y * 5.2)) * 0.65
		+ vnoise(vec2(UV.x * 7.6 - TIME * 0.055 + 2.7, UV.y * 9.0)) * 0.35;
	float hor_core = exp(-pow((UV.y - horizon_uv_y) * 5.2, 2.0));
	float mid_sea_band = exp(-pow((UV.y - (horizon_uv_y + 0.16)) * 5.6, 2.0)) * (0.58 + 0.42 * mist_drift);
	float fg_clear = 1.0 - smoothstep(0.70, 0.94, UV.y) * 0.68;
	float horizon_mist = clamp((hor_core * 0.82 + mid_sea_band * 0.56) * fog_veil * fg_clear * (0.82 + 0.34 * mist_drift), 0.0, 0.58);

	// Subtle optical post-rain rainbow arc over the ocean horizon
	float rb_alpha = 0.0;
	vec3 rb_col = vec3(0.0);
	if (rainbow_strength > 0.01 && UV.y < horizon_uv_y + 0.05) {
		vec2 rc = (UV - vec2(0.56, horizon_uv_y + 0.12)) * vec2(1.55, 1.0);
		float rdist = length(rc);
		float band = (rdist - 0.34) / 0.055;
		if (band > 0.0 && band < 1.0) {
			float arc_fade = sin(band * 3.14159) * smoothstep(horizon_uv_y + 0.04, horizon_uv_y - 0.12, UV.y);
			rb_col = vec3(
				0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.00)),
				0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.33)),
				0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.67))
			);
			rb_alpha = arc_fade * rainbow_strength * 0.24;
		}
	}

	float edge_dist = length((UV - vec2(0.5)) * vec2(1.10, 1.0));
	float vig = smoothstep(0.52, 1.02, edge_dist) * vignette_strength * (1.0 - horizon_mist * 0.45);
	float flash_a = storm_flash * 0.18;

	// Weighted alpha blend without darkening luminous fog with ray black!
	float ray_a = ray_mask * 0.44;
	float mist_a = horizon_mist * 0.66;
	float vig_a = vig * 0.48;
	float alpha = clamp(mist_a + ray_a + vig_a + rb_alpha + flash_a, 0.0, 0.76);
	vec3 accum = fog_color.rgb * grade_tint.rgb * mist_a
		+ rays * ray_a
		+ vec3(0.03, 0.04, 0.07) * vig_a
		+ rb_col * rb_alpha
		+ vec3(0.76, 0.86, 1.0) * flash_a;
	vec3 final_col = accum / max(alpha, 0.001);

	if (letterbox_ratio > 0.002 && (UV.y < letterbox_ratio || UV.y > 1.0 - letterbox_ratio)) {
		final_col = vec3(0.02, 0.025, 0.035);
		alpha = 0.96;
	}

	COLOR = vec4(clamp(final_col, 0.0, 1.0), alpha);
}
