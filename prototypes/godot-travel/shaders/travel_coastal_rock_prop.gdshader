shader_type canvas_item;
// EXP01-R3 AAA Coastal Rock & Islet Material Harmonizer + Organic Fractured Edge Blending (07fab9f9):
// Unifies coastal cliff props into Stormwreck Isle's cool volcanic blue-slate basalt + olive-sage turf,
// eliminates straight vertical 90-degree cutout edges via jagged basalt-strata geological fracture masks,
// and adds wet brine splash, animated lacy waterline surf foam, directional crest rim, and live haze.

uniform vec3 horizon_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float haze_strength : hint_range(0.0, 0.75) = 0.12;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float waterline_uv : hint_range(0.50, 1.0) = 0.975;
uniform float surf_foam_strength : hint_range(0.0, 1.0) = 0.56;
// Geological jagged rock-strata fracture taper for lateral coastal buttresses (0.0 = disabled, 0.22..0.38 = organic stepped cliff slope)
uniform float edge_fracture_left : hint_range(0.0, 0.45) = 0.0;
uniform float edge_fracture_right : hint_range(0.0, 0.45) = 0.0;
uniform float edge_slope_bias : hint_range(0.0, 0.55) = 0.28;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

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
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		discard;
	}

	float final_a = tex.a;
	// 0. Organic fractured basalt-strata contour on outer buttress edges (eliminates straight vertical cutout seams!)
	if (edge_fracture_left > 0.001 || edge_fracture_right > 0.001) {
		float step_n = vnoise(vec2(UV.y * 14.0, 3.1)) * 0.58 + vnoise(vec2(UV.y * 32.0, 7.7)) * 0.28 + sin(UV.y * 28.0) * 0.14;
		float slope_pull = (1.0 - UV.y) * edge_slope_bias; // Top recedes naturally further inward like a real stepped cliff shoulder!
		if (edge_fracture_left > 0.001) {
			float cut_l = edge_fracture_left * (0.42 + step_n * 0.65) + slope_pull * edge_fracture_left * 1.45;
			final_a *= smoothstep(cut_l - 0.024, cut_l + 0.018, UV.x);
		}
		if (edge_fracture_right > 0.001) {
			float cut_r = edge_fracture_right * (0.42 + step_n * 0.65) + slope_pull * edge_fracture_right * 1.45;
			final_a *= smoothstep(cut_r - 0.024, cut_r + 0.018, 1.0 - UV.x);
		}
		if (final_a < 0.02) {
			discard;
		}
	}

	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float green_ex = tex.g - max(tex.r, tex.b);
	float fol_mask = smoothstep(0.015, 0.12, green_ex);

	// 1. Harmonize rock into Stormwreck cool volcanic blue-slate basalt with crisp strata micro-tooth
	float crag = vnoise(UV * vec2(32.0, 24.0)) * 0.65 + vnoise(UV * vec2(68.0, 48.0)) * 0.35;
	float basalt_t = clamp(smoothstep(0.06, 0.84, luma) + (crag - 0.5) * 0.16, 0.0, 1.0);
	vec3 storm_basalt = mix(vec3(0.16, 0.21, 0.26), vec3(0.50, 0.57, 0.63), basalt_t);
	vec3 rock_col = mix(tex.rgb, storm_basalt, 0.66);
	float strata = sin(UV.y * 46.0 + crag * 3.6 + UV.x * 5.0) * 0.5 + 0.5;
	rock_col *= mix(0.88, 1.08, smoothstep(0.25, 0.78, strata * 0.55 + crag * 0.45));

	// 2. Harmonize foliage/scrub into Retiro-matching Stormwreck olive-sage coastal turf
	float moss_t = clamp(smoothstep(0.10, 0.78, luma), 0.0, 1.0);
	vec3 storm_scrub = mix(vec3(0.19, 0.27, 0.17), vec3(0.41, 0.50, 0.30), moss_t);
	vec3 fol_col = mix(tex.rgb, storm_scrub, 0.66);

	vec3 col = mix(rock_col, fol_col, fol_mask);

	// Soften & turf-blend the fractured hillside seam so rock strata merge naturally into the green coastal hillside
	if (edge_fracture_left > 0.001 || edge_fracture_right > 0.001) {
		float edge_prox = 0.0;
		if (edge_fracture_left > 0.001) {
			edge_prox = max(edge_prox, 1.0 - smoothstep(edge_fracture_left * 0.4, edge_fracture_left * 1.45, UV.x));
		}
		if (edge_fracture_right > 0.001) {
			edge_prox = max(edge_prox, 1.0 - smoothstep(edge_fracture_right * 0.4, edge_fracture_right * 1.45, 1.0 - UV.x));
		}
		float hillside_blend = edge_prox * (1.0 - smoothstep(0.42, 0.72, UV.y)) * smoothstep(0.24, 0.76, crag);
		vec3 hillside_moss = mix(vec3(0.24, 0.33, 0.20), vec3(0.39, 0.48, 0.29), crag);
		col = mix(col, hillside_moss, hillside_blend * 0.68);
	}

	// 3. Dark wet brine splash band along the lower tidal base
	float wet_band = smoothstep(waterline_uv - 0.14, waterline_uv, UV.y);
	col *= mix(1.0, 0.56, wet_band);

	// 4. Animated lacy white coastal surf hugging the rock waterline
	if (surf_foam_strength > 0.01) {
		float surf_env = exp(-pow((UV.y - (waterline_uv - 0.012)) / 0.024, 2.0)) * smoothstep(0.35, 0.85, final_a);
		float surf_n = vnoise(vec2(UV.x * 26.0 + TIME * 0.55, UV.y * 38.0));
		float surf_w = 0.45 + 0.55 * sin(UV.x * 18.0 + TIME * 1.65 + crag * 3.0);
		float foam_m = clamp(surf_env * (0.45 + 0.55 * surf_n) * (0.55 + 0.45 * surf_w) * surf_foam_strength * (1.0 - darkness * 0.48), 0.0, 0.72);
		col = mix(col, vec3(0.86, 0.94, 0.97), foam_m);
	}

	// 5. Subtle sun/moon directional crest rim along upper silhouette
	float above_a = texture(TEXTURE, clamp(UV + vec2(0.0, -0.014), vec2(0.0), vec2(1.0))).a;
	float top_rim = smoothstep(0.85, 0.15, above_a) * (1.0 - smoothstep(0.45, 0.82, UV.y));
	col = clamp(col + sun_color * top_rim * rim_strength * mix(0.22, 0.12, darkness), vec3(0.0), vec3(1.0));

	// 6. Live coastal aerial perspective haze (100% opaque — never washes out interior alpha!)
	float haze_w = clamp(haze_strength * (1.0 - darkness * 0.30) + (1.0 - UV.y) * 0.04, 0.0, 0.55);
	vec3 slate_haze = mix(vec3(0.28, 0.39, 0.49), horizon_color, 0.62);
	col = mix(col, slate_haze, haze_w);

	COLOR = vec4(clamp(col, 0.0, 1.0), final_a) * v_modulate;
}
