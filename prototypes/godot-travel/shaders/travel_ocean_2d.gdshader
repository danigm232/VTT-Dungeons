shader_type canvas_item;
// HD-2D Coastal Ocean Shader (V3.1 Retiro Maritime Fix):
// True logarithmic optical perspective rows (ZERO vertical stretching/streaking at foreground bottom!),
// rich depth-graded marine palette, drifting depth current patches, crisp horizontal wavelets & broken glints.

uniform vec4 shallow_color : source_color = vec4(0.14, 0.44, 0.52, 1.0);
uniform vec4 mid_sea_color : source_color = vec4(0.09, 0.28, 0.40, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.17, 0.28, 1.0);
uniform vec4 horizon_mist_color : source_color = vec4(0.76, 0.87, 0.91, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 0.99, 0.92);
uniform vec4 shimmer_color : source_color = vec4(0.32, 0.92, 0.84, 0.65);
uniform vec4 sun_reflect_color : source_color = vec4(1.0, 0.94, 0.82, 1.0);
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
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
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

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.54;
	for (int k = 0; k < 3; k++) {
		s += vnoise(p) * a;
		p = p * vec2(2.04, 1.96) + vec2(11.3, 5.7);
		a *= 0.48;
	}
	return s;
}

void fragment() {
	float y = clamp(UV.y, 0.0, 1.0);
	float persp = pow(max(y, 0.001), 0.58);

	// Logarithmic perspective wave rows: dense near horizon, naturally spaced horizontal swells in foreground (ZERO vertical smear!)
	float row_y = log(1.0 + y * 28.0) * 5.8;
	float col_x = (UV.x - 0.5) * mix(22.0, 6.4, persp) + world_scroll_x * (0.00038 * (0.30 + y * 1.35));

	// Natural depth-graded sea base: distant misty slate -> mid harbor teal-blue -> richer deeper foreground water
	vec3 sea = mix(deep_color.rgb * 1.18, mid_sea_color.rgb, smoothstep(0.03, 0.36, y));
	sea = mix(sea, shallow_color.rgb * 0.90, smoothstep(0.28, 0.62, y) * (1.0 - smoothstep(0.68, 0.98, y) * 0.45));
	sea = mix(sea, deep_color.rgb * 0.86, smoothstep(0.64, 1.0, y) * 0.52);

	float t = TIME * (0.48 + choppiness * 0.58);

	// Large-scale subtle ocean depth/current patches (breaks uniformity without fake stripes)
	float patch_n = fbm(vec2(col_x * 0.42 - t * 0.08, row_y * 0.48 + t * 0.05));
	float depth_band = smoothstep(0.28, 0.78, patch_n);
	sea = mix(sea * 0.84, sea * 1.12, depth_band * (0.42 + y * 0.25));

	// Anisotropic horizontal ocean swells & calm harbor ripples (wide in X, crisp in Y!)
	float swell_broad = fbm(vec2(col_x * 0.85 - t * 0.22, row_y * 2.15 + t * 0.16));
	float swell_mid = fbm(vec2(col_x * 2.10 + t * 0.34, row_y * 5.20 - t * 0.24));
	float ripple_fine = vnoise(vec2(col_x * 4.80 - t * 0.62, row_y * 12.5 + t * 0.45));
	// Gentle horizontal directional wave ridge matching Imagen B's sleek marine ripples
	float ridge = sin(row_y * 9.5 + swell_broad * 4.2 - t * 1.05 + col_x * 0.45) * 0.5 + 0.5;

	float wave_h = swell_broad * 0.40 + swell_mid * 0.32 + ripple_fine * 0.16 + ridge * 0.12;
	float crest_mask = smoothstep(0.58 - choppiness * 0.10, 0.86, wave_h);
	float trough_mask = smoothstep(0.44, 0.18, wave_h);

	// Crisp shadowed wave troughs & softly sky-lit wave backs (horizontal orientation guaranteed!)
	sea = mix(sea, sea * 0.72, trough_mask * (0.34 + y * 0.16));
	vec3 crest_tint = mix(shallow_color.rgb * 1.24, horizon_mist_color.rgb, 0.34);
	sea = mix(sea, crest_tint, crest_mask * (0.24 + choppiness * 0.26) * smoothstep(0.02, 0.24, y));

	// Natural broken horizontal sun/moon glint on wave crests (soft, never a vertical smear!)
	float sun_dx = abs(UV.x - horizon_sun_x);
	float col_w = mix(0.05, 0.22, persp);
	float sun_env = exp(-pow(sun_dx / col_w, 2.0));
	float glint_ripple = smoothstep(0.60, 0.88, swell_mid * 0.48 + ripple_fine * 0.32 + ridge * 0.20);
	float glint_spark = smoothstep(0.78, 0.95, ripple_fine * 0.55 + ridge * 0.45);
	sea += sun_reflect_color.rgb * sun_env * (glint_ripple * 0.18 + glint_spark * 0.28) * sun_glint * (1.0 - y * 0.42);

	// Delicate horizontal whitecaps (stronger in choppy weather, subtle in calm harbor) + optional coastal beach surf
	float whitecap = smoothstep(0.79 - choppiness * 0.13, 0.94, wave_h) * smoothstep(0.14, 0.84, y) * (0.14 + choppiness * 0.38);
	float surf_wave = sin(row_y * 4.0 - TIME * 1.5 + swell_broad * 2.8) * 0.5 + 0.5;
	float surf_shore = shore_foam_amount * smoothstep(0.84 - tide_height * 0.10, 0.98, y + (swell_broad - 0.5) * 0.04) * (0.48 + surf_wave * 0.42);
	sea = mix(sea, foam_color.rgb, clamp(whitecap + surf_shore * 0.72, 0.0, 0.82));

	// Pleamar iridescent cavern shimmer (only active near Pleamar/Hot Springs)
	if (pleamar_iridescence > 0.01) {
		float hue_shift = 0.5 + 0.5 * sin(col_x * 1.6 - TIME * 1.4 + row_y * 1.1);
		vec3 irid = mix(shimmer_color.rgb, vec3(0.56, 0.48, 0.95), hue_shift);
		sea += irid * pleamar_iridescence * smoothstep(0.12, 0.85, y) * (0.20 + crest_mask * 0.34);
	}

	// Atmospheric marine horizon mist blending ocean cleanly into sky
	float horizon_haze = exp(-y * 15.0) * clamp(0.42 + mist_amount * 0.52, 0.0, 0.90);
	sea = mix(sea, horizon_mist_color.rgb, horizon_haze);

	// Electric storm flash catching wave crests
	if (storm_flash > 0.01) {
		sea += vec3(0.55, 0.72, 0.96) * storm_flash * (0.12 + crest_mask * 0.38) * (1.0 - horizon_haze * 0.4);
	}

	COLOR = vec4(clamp(sea, 0.0, 1.0), 1.0);
}
