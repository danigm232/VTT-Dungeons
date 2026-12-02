shader_type canvas_item;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.56, 0.60, 1.0);
uniform vec4 mid_sea_color : source_color = vec4(0.11, 0.36, 0.49, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.19, 0.31, 1.0);
uniform vec4 horizon_mist_color : source_color = vec4(0.76, 0.87, 0.91, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 0.99, 0.92);
uniform vec4 shimmer_color : source_color = vec4(0.32, 0.92, 0.84, 0.65);
uniform vec4 sun_reflect_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float choppiness : hint_range(0.0, 1.5) = 0.28;
uniform float tide_height : hint_range(0.0, 1.0) = 0.25;
uniform float sun_glint : hint_range(0.0, 1.5) = 0.65;
uniform float pleamar_iridescence : hint_range(0.0, 1.0) = 0.0;
uniform float horizon_sun_x : hint_range(0.0, 1.0) = 0.68;
uniform float world_scroll_x = 0.0;
uniform float mist_amount : hint_range(0.0, 1.0) = 0.22;
uniform float shore_foam_amount : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm_waves(vec2 p) {
	float s = 0.0;
	float a = 0.56;
	for (int k = 0; k < 3; k++) {
		s += vnoise(p) * a;
		p = p * vec2(2.08, 1.92) + vec2(13.7, 7.3);
		a *= 0.48;
	}
	return s;
}

void fragment() {
	float y = clamp(UV.y, 0.0, 1.0);
	// True optical perspective compression near horizon (y->0 has dense distant ripples, y->1 broad coastal swells)
	float persp_y = pow(max(y, 0.002), 0.52);
	float z_depth = 1.0 / (y * 2.8 + 0.14);
	float wx = UV.x * 16.0 + world_scroll_x * (0.00055 * (0.35 + y * 1.15));

	// Depth-graded ocean color: misty horizon -> deep sea -> coastal turquoise -> sandy shallows
	vec3 sea = mix(deep_color.rgb, mid_sea_color.rgb, smoothstep(0.04, 0.46, y));
	sea = mix(sea, shallow_color.rgb, smoothstep(0.42, 0.92, y));

	// Multi-scale painterly ocean swells & visual currents (ZERO rectangular pixel blocks!)
	float t = TIME * (0.55 + choppiness * 0.65);
	float swell_far = fbm_waves(vec2(wx * 1.4 - t * 0.35, z_depth * 2.6 + t * 0.22));
	float swell_mid = fbm_waves(vec2(wx * 3.1 + t * 0.48, z_depth * 5.2 - t * 0.32));
	float ripple_fine = vnoise(vec2(wx * 9.5 - t * 1.15, z_depth * 14.0 + t * 0.65));

	float current_band = sin(wx * 0.65 + swell_far * 2.8 - t * 0.25) * 0.5 + 0.5;
	sea = mix(sea, sea * 0.84, current_band * 0.22 * (1.0 - y * 0.4));

	float wave_h = swell_far * 0.48 + swell_mid * 0.34 + ripple_fine * 0.18;
	float crest_mask = smoothstep(0.56 - choppiness * 0.14, 0.82, wave_h);
	float trough_mask = smoothstep(0.42, 0.18, wave_h);
	sea = mix(sea, sea * 0.72, trough_mask * 0.35);
	sea = mix(sea, mix(shallow_color.rgb * 1.32, foam_color.rgb, 0.36), crest_mask * (0.28 + choppiness * 0.35) * smoothstep(0.02, 0.25, y));

	// Broken painterly sun/moon reflection column tapering toward horizon
	float sun_dx = abs(UV.x - horizon_sun_x);
	float column_width = mix(0.035, 0.16, persp_y);
	float sun_env = exp(-pow(sun_dx / column_width, 2.0));
	float broken_ribbon = smoothstep(0.52, 0.84, swell_mid * 0.6 + ripple_fine * 0.4 + sin(z_depth * 18.0 + TIME * 2.4) * 0.15);
	float sparkle_peak = smoothstep(0.74, 0.94, ripple_fine * 0.65 + swell_mid * 0.35);
	sea += sun_reflect_color.rgb * sun_env * (broken_ribbon * 0.26 + sparkle_peak * 0.42) * sun_glint * (1.0 - y * 0.35);

	// Animated painterly horizontal whitecaps & optional coastal shore foam (zero vertical streaks on open ocean!)
	float whitecap = smoothstep(0.76 - choppiness * 0.14, 0.93, wave_h) * smoothstep(0.16, 0.80, y) * (1.0 - smoothstep(0.84, 1.0, y)) * (0.20 + choppiness * 0.44);
	float surf_wave = sin(y * 22.0 - TIME * 1.6 + swell_far * 3.2) * 0.5 + 0.5;
	float surf_shore = shore_foam_amount * smoothstep(0.84 - tide_height * 0.10, 0.98, y + (swell_far - 0.5) * 0.04) * (0.48 + surf_wave * 0.42);
	sea = mix(sea, foam_color.rgb, clamp(whitecap + surf_shore * 0.72, 0.0, 0.85));

	// Pleamar iridescent cavern shimmer
	if (pleamar_iridescence > 0.01) {
		float hue_shift = 0.5 + 0.5 * sin(wx * 2.4 - TIME * 1.4 + z_depth * 2.2);
		vec3 irid = mix(shimmer_color.rgb, vec3(0.56, 0.48, 0.95), hue_shift);
		sea += irid * pleamar_iridescence * smoothstep(0.12, 0.85, y) * (0.22 + crest_mask * 0.36);
	}

	// Atmospheric marine mist blending horizon cleanly into sky
	float horizon_haze = exp(-y * 14.0) * clamp(0.45 + mist_amount * 0.55, 0.0, 0.92);
	sea = mix(sea, horizon_mist_color.rgb, horizon_haze);

	// Electric storm flash catching wave crests across dark ocean swells
	if (storm_flash > 0.01) {
		sea += vec3(0.55, 0.72, 0.96) * storm_flash * (0.14 + crest_mask * 0.42) * (1.0 - horizon_haze * 0.4);
	}

	COLOR = vec4(clamp(sea, 0.0, 1.0), 1.0);
}
