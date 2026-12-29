shader_type canvas_item;
// AAA Stratified Horizon Marine Mist + Gentle Global HD-2D Color Grading Shader (Review fb09d878):
//   - Applies a cohesive soft filmic Color Grading pass over the entire 2D travel world (below HUD!)
//     with gentle S-curve contrast, subtle cool-shadow / warm-highlight HD-2D split toning & vibrance unification
//   - Adds drifting atmospheric marine mist hugging the sea horizon & base of distant islands
//   - Preserves directional crepuscular rays, post-rain rainbow, lightning flash, subtle vignette & letterbox
//   - Strictly preserves `fog_veil` contract (B4-07: clear <= 0.145, mist > clear + 0.12) and keeps foreground boat crisp!

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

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
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float warm_graze : hint_range(0.0, 1.0) = 0.0;
uniform float color_grade_strength : hint_range(0.0, 1.0) = 0.68;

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

vec3 apply_hd2d_color_grade(vec3 src, float dark_f, float warm_f, vec3 tint) {
	// 1. Soft filmic S-curve contrast (preserves shadow legibility & highlight rolloff — Octopath II craft)
	vec3 s_curve = src * src * (3.0 - 2.0 * src);
	vec3 col = mix(src, s_curve, mix(0.18, 0.12, dark_f));

	// 2. Harmonized HD-2D split toning: cool deep marine-teal shadows + subtle warm sunlit ivory highlights
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float sh_w = 1.0 - smoothstep(0.04, 0.46, luma);
	float hi_w = smoothstep(0.46, 0.94, luma);
	vec3 cool_shadow_tint = mix(vec3(0.92, 0.98, 1.06), vec3(0.88, 0.95, 1.12), dark_f);
	vec3 warm_hi_tint = mix(vec3(1.04, 1.01, 0.95), vec3(1.10, 0.99, 0.87), warm_f);
	warm_hi_tint = mix(warm_hi_tint, vec3(0.92, 0.97, 1.06), dark_f * 0.82);
	col *= mix(vec3(1.0), cool_shadow_tint, sh_w * 0.55);
	col *= mix(vec3(1.0), warm_hi_tint, hi_w * 0.52);

	// 3. Controlled vibrance boost (unifies 3D->2D assets, ocean & clouds without oversaturating already-rich colors)
	float cmax = max(col.r, max(col.g, col.b));
	float cmin = min(col.r, min(col.g, col.b));
	float sat = (cmax - cmin) / max(0.001, cmax);
	float vib = mix(0.12, 0.05, dark_f) * (1.0 - sat * 0.75);
	float l2 = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l2), col, 1.0 + vib);
	col *= mix(vec3(1.0), tint, 0.22);
	return clamp(col, 0.0, 1.0);
}

void fragment() {
	if (letterbox_ratio > 0.002 && (UV.y < letterbox_ratio || UV.y > 1.0 - letterbox_ratio)) {
		COLOR = vec4(0.02, 0.025, 0.035, 0.98);
	} else {
		vec3 scene = texture(screen_tex, SCREEN_UV).rgb;

		// === 1. STRATIFIED HORIZON MARINE MIST & LAYERED LOW SEA-FOG ===
		float mist_drift = vnoise(vec2(UV.x * 3.6 + TIME * 0.032, UV.y * 5.0)) * 0.65
			+ vnoise(vec2(UV.x * 7.8 - TIME * 0.048 + 2.7, UV.y * 9.2)) * 0.35;
		float low_sea_drift = vnoise(vec2(UV.x * 5.2 - TIME * 0.044 + 4.1, UV.y * 12.0 + TIME * 0.015)) * 0.60
			+ vnoise(vec2(UV.x * 11.4 + TIME * 0.036, UV.y * 18.0)) * 0.40;
		// Delicate luminous sea-horizon haze ribbon always softly separating sky/far-islands from mid-sea!
		float hor_ribbon = exp(-pow((UV.y - horizon_uv_y) * 9.5, 2.0)) * (0.76 + 0.24 * mist_drift);
		float hor_core = exp(-pow((UV.y - horizon_uv_y) * 4.8, 2.0));
		float mid_sea_band = exp(-pow((UV.y - (horizon_uv_y + 0.15)) * 5.4, 2.0)) * (0.55 + 0.45 * mist_drift);
		// Creeping low sea-surface fog ribbons hugging the waterline & Pecio reefs ONLY when fog weather is active (fog_veil > 0.14)!
		float fog_active = smoothstep(0.14, 0.34, fog_veil);
		float low_sea_ribbon_a = exp(-pow((UV.y - (horizon_uv_y + 0.19)) * 11.5, 2.0)) * smoothstep(0.28, 0.78, low_sea_drift) * fog_active;
		float low_sea_ribbon_b = exp(-pow((UV.y - (horizon_uv_y + 0.28)) * 13.0, 2.0)) * smoothstep(0.32, 0.82, mist_drift) * fog_active;
		// Foreground stays crisp & clear around the boat (y > 0.70)!
		float fg_clear = 1.0 - smoothstep(0.66, 0.88, UV.y) * 0.88;
		float weather_mist = clamp((hor_core * 0.82 + mid_sea_band * 0.56 + low_sea_ribbon_a * 0.44 + low_sea_ribbon_b * 0.30) * fog_veil * fg_clear * (0.82 + 0.34 * mist_drift), 0.0, 0.64);
		float base_horizon_mist = hor_ribbon * mix(0.24, 0.12, darkness) * fg_clear;
		float total_mist = clamp(max(base_horizon_mist, weather_mist * 0.88), 0.0, 0.68);

		vec3 mist_tint = fog_color.rgb * mix(vec3(1.04, 1.05, 1.06), vec3(0.86, 0.92, 1.00), darkness);
		vec3 col = mix(scene, mist_tint, total_mist);

		// === 2. DIRECTIONAL CREPUSCULAR SUNLIGHT SHAFTS ===
		float dx = UV.x - sun_screen_x;
		float dy = max(0.04, UV.y + 0.18);
		float angle = dx / dy;
		float ray = max(0.0, sin(angle * 8.5 + TIME * 0.14)) * max(0.0, cos(angle * 4.2 - TIME * 0.08));
		ray = pow(ray, 1.9);
		float sun_cone = exp(-abs(dx) * 1.45);
		float upper_fade = (1.0 - smoothstep(0.06, 0.68, UV.y));
		float ray_mask = ray * sun_cone * god_rays_strength * upper_fade;
		col += ray_color.rgb * ray_mask * 0.26;

		// === 3. SUBTLE POST-RAIN RAINBOW ARC ===
		if (rainbow_strength > 0.01 && UV.y < horizon_uv_y + 0.05) {
			vec2 rc = (UV - vec2(0.56, horizon_uv_y + 0.12)) * vec2(1.55, 1.0);
			float rdist = length(rc);
			float band = (rdist - 0.34) / 0.055;
			if (band > 0.0 && band < 1.0) {
				float arc_fade = sin(band * 3.14159) * smoothstep(horizon_uv_y + 0.04, horizon_uv_y - 0.12, UV.y);
				vec3 rb_col = vec3(
					0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.00)),
					0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.33)),
					0.5 + 0.5 * cos(6.2831 * (band * 0.72 + 0.67))
				);
				col = mix(col, rb_col, arc_fade * rainbow_strength * 0.24);
			}
		}

		// === 4. GENTLE GLOBAL HD-2D COLOR GRADING PASS (UNIFIES ENTIRE SCENE!) ===
		vec3 graded = apply_hd2d_color_grade(col, darkness, warm_graze, grade_tint.rgb);
		col = mix(col, graded, color_grade_strength);

		// === 5. SUBTLE CINEMATIC PERIPHERAL VIGNETTE & STORM FLASH ===
		float edge_dist = length((UV - vec2(0.5)) * vec2(1.08, 1.0));
		float vig = smoothstep(0.56, 1.04, edge_dist) * vignette_strength * 0.42 * (1.0 - total_mist * 0.38);
		col *= (1.0 - vig);
		col += vec3(0.76, 0.86, 1.0) * storm_flash * 0.18;

		// Subtle dither eliminates 8-bit sky/mist banding cleanly
		col += vec3((hash21(FRAGCOORD.xy) - 0.5) / 255.0);

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
