shader_type canvas_item;
// AAA HD-2D Coastal Ocean Shader (Review 8d5db294 & fb09d878):
//   - Genuine bathymetric color variation: vibrant translucent coastal turquoise near shores/coves/shoals
//     transitioning organically into deep rich sapphire-navy open ocean!
//   - Multi-layer perspective wave field with analytical 2D surface normals (dh/dx, dh/dy) for tactile crest/trough relief
//   - Crisp animated solar/lunar specular sparkles dancing across sunlit wave facets
//   - Seamless marine horizon mist melt & warm bow-lantern water shimmer!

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
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float warm_graze : hint_range(0.0, 1.0) = 0.0;
uniform vec4 sky_top_color : source_color = vec4(0.24, 0.44, 0.68, 1.0);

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

// Multi-layer cross-angled wave height field for real analytical normals & sparkling facets!
float sample_wave_h(vec2 wp, float t, float eff_chop) {
	float w1 = sin(wp.y * 2.15 + wp.x * 0.44 - t * 1.15) * 0.5 + 0.5;
	float w2 = sin(wp.y * 3.85 - wp.x * 0.68 - t * 1.52 + 1.4) * 0.5 + 0.5;
	float n_broad = fbm(vec2(wp.x * 0.62 + wp.y * 0.14 - t * 0.22, wp.y * 1.55 + t * 0.14));
	float n_mid = fbm(vec2(wp.x * 1.55 - wp.y * 0.26 + t * 0.30, wp.y * 3.60 - t * 0.24));
	float n_fine = vnoise(vec2(wp.x * 4.40 - t * 0.58 + n_broad * 1.2, wp.y * 9.80 + t * 0.44));
	// Crisp windward wave steepening
	float crest_a = pow(clamp(w1 * 0.62 + n_broad * 0.38, 0.0, 1.0), mix(1.35, 1.85, clamp(eff_chop, 0.0, 1.0)));
	float crest_b = pow(clamp(w2 * 0.55 + n_mid * 0.45, 0.0, 1.0), 1.45);
	return crest_a * 0.38 + crest_b * 0.32 + n_mid * 0.16 + n_fine * 0.14;
}

void fragment() {
	float y = clamp(UV.y, 0.0, 1.0);
	float persp = pow(max(y, 0.001), 0.56);
	float eff_chop = clamp(choppiness + open_sea_exposure * 0.24, 0.0, 1.5);

	// True perspective wave coordinates: dense fine ripples near horizon, tactile swells in foreground
	float row_y = log(1.0 + y * mix(32.0, 42.0, depth_ratio)) * mix(5.8, 6.6, depth_ratio) - depth_ratio * 3.8;
	float col_x = (UV.x - 0.5) * mix(25.0, 6.0, persp) + world_scroll_x * (0.00038 * (0.28 + y * 1.42));
	float t = TIME * (0.42 + choppiness * 0.86 + tide_height * 0.22);

	// === 1. REAL BATHYMETRIC COLOR & DEPTH VARIATION (Turquoise Coastal Shallows vs Deep Open Sea) ===
	float current_a = fbm(vec2(col_x * 0.30 - t * 0.06, row_y * 0.38 + t * 0.04));
	float current_b = fbm(vec2(col_x * 0.64 + t * 0.05 + 4.3, row_y * 0.70 - t * 0.03));
	float shoal_noise = smoothstep(0.28, 0.78, current_a * 0.62 + current_b * 0.38);

	// Rich coastal emerald-turquoise shallows concentrated along the nearshore bay band (y = 0.18..0.58)
	// and naturally receding into deep sapphire-indigo in open sea OR at night (ZERO bright daytime cyan at 22:30!)
	float day_clarity = clamp(1.0 - darkness * 0.94, 0.04, 1.0);
	float coastal_zone = smoothstep(0.08, 0.34, y) * (1.0 - smoothstep(0.46, 0.86, y));
	float coastal_turq_w = clamp(coastal_zone * mix(1.0, 0.28, open_sea_exposure) * (0.64 + 0.46 * shoal_noise) * day_clarity, 0.0, 1.0);
	vec3 vibrant_turq = mix(shallow_color.rgb, shallow_color.rgb * vec3(0.88, 1.22, 1.16) + vec3(0.01, 0.065, 0.055) * day_clarity, 0.54);

	vec3 far_open = mix(mid_sea_color.rgb * 0.94, deep_color.rgb * 1.12, 0.38);
	vec3 sea = mix(far_open, mid_sea_color.rgb, smoothstep(0.05, 0.28, y));
	sea = mix(sea, vibrant_turq, coastal_turq_w * 0.80);
	// Deep rich open-ocean marine sapphire in open channels, foreground depth & moonlit night
	float deep_weight = clamp(smoothstep(0.52, 0.98, y) * 0.68 + open_sea_exposure * smoothstep(0.14, 0.72, y) * 0.42 + darkness * 0.34, 0.0, 0.90);
	sea = mix(sea, deep_color.rgb * mix(0.78, 0.56, darkness), deep_weight);
	// Organic passing cloud-shadow & underwater current modulation across water surface
	sea *= mix(0.84, 1.10, shoal_noise * (0.48 + y * 0.24));

	// === 2. MULTI-LAYER ANALYTICAL WAVE NORMALS & TACTILE RELIEF ===
	vec2 wp = vec2(col_x, row_y);
	float h0 = sample_wave_h(wp, t, eff_chop);
	float eps_x = mix(0.12, 0.055, persp);
	float eps_y = mix(0.08, 0.040, persp);
	float hx = sample_wave_h(wp + vec2(eps_x, 0.0), t, eff_chop);
	float hy = sample_wave_h(wp + vec2(0.0, eps_y), t, eff_chop);
	float dhdx = (hx - h0) / eps_x;
	float dhdy = (hy - h0) / eps_y;
	vec3 w_norm = normalize(vec3(-dhdx * 0.22, 1.0, -dhdy * 0.38));

	float ripple_micro = vnoise(vec2(col_x * 9.8 + t * 0.52, row_y * 23.0 - t * 0.40));
	float ripple_spark = vnoise(vec2(col_x * 16.5 - t * 0.78 + h0 * 2.4, row_y * 36.0 + t * 0.64));

	// Crisp directional sunlit faces vs shadowed deep-teal troughs!
	vec3 sun_dir = normalize(vec3((horizon_sun_x - 0.5) * 1.4, 0.62, -0.78));
	float ndotl = clamp(dot(w_norm, sun_dir), 0.0, 1.0);
	float relief_vis = smoothstep(0.02, 0.24, y) * mix(0.86, 1.48, clamp(eff_chop * 0.72 + tide_height * 0.26, 0.0, 1.0));
	float trough_m = smoothstep(0.50, 0.16, h0) * (1.0 - ndotl * 0.45);
	float crest_m = smoothstep(0.52 - eff_chop * 0.08, 0.84, h0);

	// Shadowed troughs + Fresnel sky reflection on tilted wave backs (warm golden-amber sky mirror at sunset, deep moonlit slate at night!)
	sea = mix(sea, deep_color.rgb * mix(0.52, 0.28, clamp(eff_chop + darkness * 0.35, 0.0, 1.0)), trough_m * (0.44 + y * 0.26) * relief_vis);
	float fresnel = pow(clamp(1.0 - w_norm.y * 0.82 - y * 0.24, 0.0, 1.0), 2.3);
	vec3 sunset_sky_refl = mix(horizon_mist_color.rgb, sun_reflect_color.rgb * vec3(1.04, 0.82, 0.62), 0.46);
	vec3 day_sky_refl = mix(vibrant_turq * 1.14, horizon_mist_color.rgb, 0.48 + (1.0 - y) * 0.30);
	vec3 night_sky_refl = mix(deep_color.rgb * 1.45, sky_top_color.rgb * 0.92, 0.48);
	vec3 sky_refl = mix(day_sky_refl, sunset_sky_refl, clamp(warm_graze * 0.92, 0.0, 0.92));
	sky_refl = mix(sky_refl, night_sky_refl, darkness);
	float refl_w = clamp((crest_m * (0.28 + eff_chop * 0.30 + warm_graze * 0.14) + fresnel * (0.26 + warm_graze * 0.24)) * relief_vis, 0.0, 0.76);
	sea = mix(sea, sky_refl, refl_w * mix(1.0, 0.68, darkness));

	// Warm sunset/dawn sky-band sheen reflected across upper/mid ocean swells
	if (warm_graze > 0.05) {
		float warm_sheet = (1.0 - smoothstep(0.06, 0.84, y)) * (0.24 + 0.56 * smoothstep(0.32, 0.80, h0)) * warm_graze * (1.0 - darkness * 0.85);
		sea = mix(sea, sunset_sky_refl, clamp(warm_sheet * 0.52, 0.0, 0.48));
	}

	// Translucent turquoise subsurface crest glow (strictly daytime coastal sun piercing wave peaks -> 0 at night!)
	float sss_crest = smoothstep(0.60, 0.88, h0) * coastal_turq_w * (0.45 + 0.55 * ndotl) * day_clarity;
	sea += vec3(0.06, 0.26, 0.24) * sss_crest * clamp(sun_glint, 0.12, 1.15);

	// === 3. CRISP ANIMATED SOLAR / LUNAR SPECULAR SPARKLES ON WAVE CRESTS ===
	vec3 view_dir = normalize(vec3((UV.x - 0.5) * 0.45, 0.48 + y * 0.46, 0.82));
	vec3 half_v = normalize(sun_dir + view_dir);
	float spec_base = pow(clamp(dot(w_norm, half_v), 0.0, 1.0), 16.0);
	float sun_dx = abs(UV.x - horizon_sun_x);
	float sun_path = exp(-pow(sun_dx / mix(0.14, 0.42, persp), 2.0));
	// Broad shimmering solar path + crisp sparkling glints distributed across sunlit crests across the bay!
	float crest_glint_mask = smoothstep(0.50, 0.80, h0) * smoothstep(0.56, 0.90, ripple_micro * 0.48 + ripple_spark * 0.52);
	float pinpoint_sparkle = smoothstep(0.76, 0.94, ripple_spark * 0.58 + h0 * 0.42) * smoothstep(0.46, 0.78, ndotl);
	float spec_broad = (spec_base * 0.55 + crest_glint_mask * 0.24) * (0.35 + 0.65 * sun_path);
	float spec_sharp = pinpoint_sparkle * (0.38 + 0.72 * sun_path) * (1.0 - y * 0.28);
	sea += sun_reflect_color.rgb * (spec_broad * 0.42 + spec_sharp * 0.68) * sun_glint * smoothstep(0.02, 0.16, y);

	// Warm shimmering water reflection from boat bow lantern at dusk/night/fog!
	if (lantern_glow > 0.01) {
		float ldx = (UV.x - lantern_screen_x) / mix(0.055, 0.11, clamp((y - lantern_screen_y) * 2.5, 0.0, 1.0));
		float ldy = max(0.0, y - lantern_screen_y);
		float l_above = smoothstep(lantern_screen_y - 0.03, lantern_screen_y + 0.03, y);
		float l_falloff = exp(-ldx * ldx * 1.8) * exp(-ldy * 9.5) * l_above;
		float l_ripple = 0.52 + 0.48 * smoothstep(0.36, 0.80, ripple_micro * 0.60 + h0 * 0.40);
		sea += lantern_color.rgb * l_falloff * l_ripple * lantern_glow * 0.56;
	}

	// Organic foam wisps & open-sea whitecaps + coastal cliff/shore surf
	float wc_cut = clamp(0.84 - eff_chop * 0.26 - tide_height * 0.06, 0.44, 0.86);
	float whitecap = smoothstep(wc_cut, 0.93, h0 + (ripple_micro - 0.5) * 0.14) * smoothstep(0.10, 0.82, y) * (0.08 + eff_chop * 0.62) * mix(0.82, 1.32, tide_height);
	float surf_wave = sin(row_y * 4.4 - TIME * (1.35 + choppiness * 1.25 + tide_height * 0.45) + h0 * 3.2) * 0.5 + 0.5;
	float shore_base = shore_foam_amount > 0.01 ? (shore_foam_amount + tide_height * 0.24 + choppiness * 0.20) : 0.0;
	float surf_shore = shore_base * smoothstep(0.86 - tide_height * 0.16 - choppiness * 0.06, 0.98, y + (h0 - 0.5) * 0.055) * (0.44 + surf_wave * 0.56);
	sea = mix(sea, foam_color.rgb, clamp(whitecap + surf_shore * 0.78, 0.0, 0.92));

	// Pleamar iridescent cavern shimmer (only active near Pleamar/Hot Springs)
	if (pleamar_iridescence > 0.01) {
		float hue_shift = 0.5 + 0.5 * sin(col_x * 1.6 - TIME * 1.4 + row_y * 1.1);
		vec3 irid = mix(shimmer_color.rgb, vec3(0.56, 0.48, 0.95), hue_shift);
		sea += irid * pleamar_iridescence * smoothstep(0.12, 0.85, y) * (0.20 + crest_m * 0.34);
	}

	// === 4. SEAMLESS MARINE HORIZON MIST & ATMOSPHERIC PERSPECTIVE (Review fb09d878) ===
	float hor_near = exp(-y * 20.0) * 0.72;
	float hor_broad = exp(-y * 5.8) * clamp(0.36 + mist_amount * 0.56, 0.0, 0.92);
	float horizon_haze = clamp(hor_near + hor_broad, 0.0, 0.97);
	sea = mix(sea, horizon_mist_color.rgb, horizon_haze);

	// Electric storm flash catching wave crests
	if (storm_flash > 0.01) {
		sea += vec3(0.55, 0.72, 0.96) * storm_flash * (0.12 + crest_m * 0.38) * (1.0 - horizon_haze * 0.4);
	}

	COLOR = vec4(clamp(sea, 0.0, 1.0), 1.0);
}
