shader_type canvas_item;
// HD-2D Coastal Ocean Shader (EXP01-R2 Fase 5 — Octopath Traveler II Marine Craft):
// Three distinct optical depth bands (distant hazy horizon sea -> mid coastal currents -> deep foreground swells),
// multi-angle FBM wave facets breaking horizontal repetition, seamless horizon-to-sky mist transition,
// organic wave-normal specular glints, coastal shallow variations, and warm bow-lantern water reflection.

uniform vec4 shallow_color : source_color = vec4(0.14, 0.46, 0.54, 1.0);
uniform vec4 mid_sea_color : source_color = vec4(0.08, 0.29, 0.42, 1.0);
uniform vec4 deep_color : source_color = vec4(0.05, 0.16, 0.27, 1.0);
uniform vec4 horizon_mist_color : source_color = vec4(0.78, 0.88, 0.92, 1.0);
uniform vec4 foam_color : source_color = vec4(0.93, 0.98, 1.0, 0.92);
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
uniform float lantern_screen_x : hint_range(0.0, 1.0) = 0.50;
uniform float lantern_screen_y : hint_range(0.0, 1.0) = 0.48;
uniform float lantern_glow : hint_range(0.0, 1.5) = 0.0;
uniform vec4 lantern_color : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform float depth_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float open_sea_exposure : hint_range(0.0, 1.0) = 0.0;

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
	float persp = pow(max(y, 0.001), 0.56);

	// True perspective wave coordinates: dense fine ripples near horizon, broad tactile swells near camera
	// EXP01-R3 Fase 9.2: Progressive forward perspective shift as the boat turns 90 deg and rows into depth!
	float row_y = log(1.0 + y * mix(30.0, 40.0, depth_ratio)) * mix(5.6, 6.4, depth_ratio) - depth_ratio * 3.8;
	float col_x = (UV.x - 0.5) * mix(24.0, 6.2, persp) + world_scroll_x * (0.00038 * (0.28 + y * 1.42));

	// Three-zone marine depth palette:
	// 1) Far open-sea atmospheric slate-blue (0.00..0.24)
	// 2) Mid coastal turquoise-teal bay band (0.20..0.64)
	// 3) Deep foreground marine sapphire-teal with crisp contrast behind boat (0.60..1.00)
	vec3 far_sea = mix(mid_sea_color.rgb * 1.06, horizon_mist_color.rgb * 0.76, 0.28);
	vec3 sea = mix(far_sea, mid_sea_color.rgb, smoothstep(0.04, 0.26, y));
	float shallow_band = smoothstep(0.14, 0.44, y) * (1.0 - smoothstep(0.56, 0.92, y) * 0.55);
	sea = mix(sea, shallow_color.rgb * 0.92, shallow_band * 0.78);
	sea = mix(sea, deep_color.rgb * 0.84, smoothstep(0.58, 1.0, y) * 0.58);

	float t = TIME * (0.38 + choppiness * 0.88 + tide_height * 0.22);

	// Organic marine currents, shoal patches & cloud shadows across water (eliminates flat uniformity!)
	float current_a = fbm(vec2(col_x * 0.34 - t * 0.07, row_y * 0.42 + t * 0.04));
	float current_b = fbm(vec2(col_x * 0.68 + t * 0.05 + 4.3, row_y * 0.74 - t * 0.03));
	float shoal_mask = smoothstep(0.32, 0.76, current_a * 0.65 + current_b * 0.35);
	sea = mix(sea * 0.82, mix(sea * 1.10, shallow_color.rgb * 1.04, 0.26 * shallow_band), shoal_mask * (0.45 + y * 0.25));

	// Cross-angled dual ocean swells (breaks artificial parallel horizontal stripes!)
	vec2 p_swell1 = vec2(col_x * 0.78 + row_y * 0.16 - t * 0.20, row_y * 2.05 + t * 0.15);
	vec2 p_swell2 = vec2(col_x * 1.65 - row_y * 0.28 + t * 0.28, row_y * 4.40 - t * 0.22);
	float swell_broad = fbm(p_swell1);
	float swell_mid = fbm(p_swell2);
	float ripple_fine = vnoise(vec2(col_x * 4.90 - t * 0.58 + swell_broad * 1.4, row_y * 12.2 + t * 0.42));
	float ripple_micro = vnoise(vec2(col_x * 9.20 + t * 0.48, row_y * 21.0 - t * 0.36));

	// Organic broken directional swell crest (modulated by FBM so crests fragment naturally like real waves)
	float ridge = sin(row_y * 8.4 + swell_broad * 5.2 + col_x * 0.62 - t * 1.02) * 0.5 + 0.5;
	ridge *= smoothstep(0.24, 0.78, swell_mid);

	float wave_h = swell_broad * 0.36 + swell_mid * 0.32 + ripple_fine * 0.18 + ridge * 0.14;
	// Pseudo wave slope for Fresnel sky reflection & sparkling facets
	float slope_y = (swell_mid - swell_broad) + (ripple_fine - 0.5) * 0.55;
	float crest_mask = smoothstep(0.56 - choppiness * 0.10, 0.84, wave_h);
	float trough_mask = smoothstep(0.44, 0.16, wave_h);

	// Crisp shadowed wave troughs & sky-reflecting wave backs (dramatic storm chop + open-sea exposure vs glassy low-tide calm)
	float eff_chop = clamp(choppiness + open_sea_exposure * 0.24, 0.0, 1.5);
	float relief_scale = smoothstep(0.02, 0.28, y) * mix(0.78, 1.48, clamp(eff_chop * 0.72 + tide_height * 0.30, 0.0, 1.0));
	sea = mix(sea, deep_color.rgb * mix(0.64, 0.38, clamp(eff_chop, 0.0, 1.0)), trough_mask * (0.34 + y * 0.26 + open_sea_exposure * 0.08) * relief_scale);
	vec3 sky_facet = mix(shallow_color.rgb * 1.18, horizon_mist_color.rgb, 0.42 + (1.0 - y) * 0.22);
	sea = mix(sea, sky_facet, crest_mask * (0.20 + eff_chop * 0.34) * relief_scale);

	// Subtle underwater turquoise caustic shimmer in foreground clear shallow-mid water
	float caustic = smoothstep(0.68, 0.92, ripple_fine * 0.52 + ripple_micro * 0.48) * smoothstep(0.45, 0.92, y) * (1.0 - mist_amount * 0.6);
	sea += shallow_color.rgb * caustic * 0.08 * clamp(sun_glint, 0.15, 1.0);

	// Broken organic solar/lunar glitter path on tilted wave facets (ZERO straight horizontal bars!)
	float sun_dx = abs(UV.x - horizon_sun_x);
	float col_w = mix(0.06, 0.28, persp);
	float sun_env = exp(-pow(sun_dx / col_w, 2.0));
	float facet_catch = smoothstep(0.18, 0.56, slope_y + (ripple_micro - 0.5) * 0.45);
	float glint_soft = smoothstep(0.58, 0.88, swell_mid * 0.46 + ripple_fine * 0.34 + ridge * 0.20) * (0.55 + 0.45 * facet_catch);
	float glint_spark = smoothstep(0.76, 0.95, ripple_fine * 0.42 + ripple_micro * 0.38 + facet_catch * 0.20);
	sea += sun_reflect_color.rgb * sun_env * (glint_soft * 0.16 + glint_spark * 0.30) * sun_glint * (1.0 - y * 0.36);

	// Warm shimmering water reflection from boat bow lantern at dusk/night/fog!
	if (lantern_glow > 0.01) {
		float ldx = (UV.x - lantern_screen_x) / mix(0.055, 0.11, clamp((y - lantern_screen_y) * 2.5, 0.0, 1.0));
		float ldy = max(0.0, y - lantern_screen_y);
		float l_above = smoothstep(lantern_screen_y - 0.03, lantern_screen_y + 0.03, y);
		float l_falloff = exp(-ldx * ldx * 1.8) * exp(-ldy * 9.5) * l_above;
		float l_ripple = 0.55 + 0.45 * smoothstep(0.38, 0.82, ripple_fine * 0.65 + swell_mid * 0.35);
		sea += lantern_color.rgb * l_falloff * l_ripple * lantern_glow * 0.52;
	}

	// Organic foam wisps & storm/open-sea whitecaps + coastal cliff/shore surf (strictly gated when shore_foam_amount > 0.01)
	float wc_cut = clamp(0.84 - eff_chop * 0.26 - tide_height * 0.06, 0.44, 0.86);
	float whitecap = smoothstep(wc_cut, 0.92, wave_h + (ripple_micro - 0.5) * 0.14) * smoothstep(0.10, 0.80, y) * (0.06 + eff_chop * 0.64) * mix(0.80, 1.32, tide_height);
	float surf_wave = sin(row_y * 4.4 - TIME * (1.35 + choppiness * 1.25 + tide_height * 0.45) + swell_broad * 3.2) * 0.5 + 0.5;
	float shore_base = shore_foam_amount > 0.01 ? (shore_foam_amount + tide_height * 0.24 + choppiness * 0.20) : 0.0;
	float surf_shore = shore_base * smoothstep(0.86 - tide_height * 0.16 - choppiness * 0.06, 0.98, y + (swell_broad - 0.5) * 0.055) * (0.44 + surf_wave * 0.56);
	sea = mix(sea, foam_color.rgb, clamp(whitecap + surf_shore * 0.78, 0.0, 0.92));

	// Pleamar iridescent cavern shimmer (only active near Pleamar/Hot Springs)
	if (pleamar_iridescence > 0.01) {
		float hue_shift = 0.5 + 0.5 * sin(col_x * 1.6 - TIME * 1.4 + row_y * 1.1);
		vec3 irid = mix(shimmer_color.rgb, vec3(0.56, 0.48, 0.95), hue_shift);
		sea += irid * pleamar_iridescence * smoothstep(0.12, 0.85, y) * (0.20 + crest_mask * 0.34);
	}

	// Seamless two-band atmospheric horizon melt (eliminates sharp flat horizon cut!)
	float hor_near = exp(-y * 28.0) * 0.58;
	float hor_broad = exp(-y * 7.8) * clamp(0.30 + mist_amount * 0.58, 0.0, 0.88);
	float horizon_haze = clamp(hor_near + hor_broad, 0.0, 0.96);
	sea = mix(sea, horizon_mist_color.rgb, horizon_haze);

	// Electric storm flash catching wave crests
	if (storm_flash > 0.01) {
		sea += vec3(0.55, 0.72, 0.96) * storm_flash * (0.12 + crest_mask * 0.38) * (1.0 - horizon_haze * 0.4);
	}

	COLOR = vec4(clamp(sea, 0.0, 1.0), 1.0);
}
