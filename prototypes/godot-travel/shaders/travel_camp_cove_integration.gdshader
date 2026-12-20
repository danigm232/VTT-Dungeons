shader_type canvas_item;
// EXP01-R3 AAA 500m Pass — Campamento Playa Volcanic Cliff & Ridge Integration Shader:
// Sculpts Stormwreck volcanic basalt strata, olive coastal moss, and subtle atmospheric ridge haze
// onto the smooth dark charcoal upper domes of `v4_camp_playa_cove.png` (UV.y < 0.48) while keeping
// the golden sandy cove, pebbles, camp props, stranded wreck, and opaque alpha strictly intact!

uniform vec3 horizon_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float haze_strength : hint_range(0.0, 0.75) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.20;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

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

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.54;
	for (int k = 0; k < 3; k++) {
		s += vnoise(p) * a;
		p = p * vec2(2.04, 1.96) + vec2(5.1, 9.7);
		a *= 0.48;
	}
	return s;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		discard;
	}

	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float cmax = max(col.r, max(col.g, col.b));
	float cmin = min(col.r, min(col.g, col.b));
	float sat = (cmax - cmin) / max(0.001, cmax);
	float green_ex = col.g - max(col.r, col.b);

	// Target smooth neutral-grey/charcoal upper boulder domes (UV.y < 0.55) while preserving pines, sand & wreck!
	float upper_band = 1.0 - smoothstep(0.36, 0.56, UV.y);
	float is_not_foliage = 1.0 - smoothstep(0.015, 0.06, green_ex);
	float dome_tone = (1.0 - smoothstep(0.38, 0.64, luma)) * (1.0 - smoothstep(0.14, 0.34, sat));
	float dome_mask = clamp(upper_band * dome_tone * is_not_foliage, 0.0, 1.0);

	if (dome_mask > 0.01) {
		float n_macro = fbm(vec2(UV.x * 18.0, UV.y * 14.0));
		float n_col = vnoise(vec2(UV.x * 54.0 + n_macro * 1.4, UV.y * 16.0));
		float n_fine = vnoise(vec2(UV.x * 108.0, UV.y * 42.0 + n_macro * 1.2));
		float col_rib = abs(fract(UV.x * 30.0 + n_macro * 0.55) - 0.5) * 2.0;
		float crack = 1.0 - smoothstep(0.0, 0.16, col_rib);
		float strata = sin(UV.y * 62.0 + n_macro * 4.5 + UV.x * 9.0) * 0.5 + 0.5;
		float facet = smoothstep(0.22, 0.76, n_col * 0.44 + n_fine * 0.28 + strata * 0.28);

		vec3 basalt_dark = vec3(0.19, 0.24, 0.29);
		vec3 basalt_mid = vec3(0.34, 0.40, 0.46);
		vec3 basalt_lit = vec3(0.47, 0.54, 0.60);
		vec3 rock = mix(basalt_dark, basalt_mid, clamp(facet * 0.76 + luma * 0.45, 0.0, 1.0));
		rock = mix(rock, basalt_lit, smoothstep(0.54, 0.88, facet + (0.38 - UV.y) * 0.6) * 0.48);
		rock *= (1.0 - crack * 0.34);

		// Dappled olive-sage Stormwreck moss capping the upper lip of the basalt headlands
		float moss_cap = smoothstep(0.42, 0.14, UV.y + (n_macro - 0.5) * 0.16) * smoothstep(0.26, 0.72, n_macro + n_fine * 0.3);
		vec3 moss_col = mix(vec3(0.23, 0.32, 0.19), vec3(0.39, 0.48, 0.28), clamp(n_macro * 0.6 + n_fine * 0.4, 0.0, 1.0));
		vec3 sculpted = mix(rock, moss_col, moss_cap * 0.76);

		// Gentle ridge haze tying the domes seamlessly into CoastalBackRidgeMesh behind Campamento Playa
		vec3 ridge_haze = mix(vec3(0.32, 0.43, 0.53), horizon_color, 0.58);
		sculpted = mix(sculpted, ridge_haze, clamp(0.16 + haze_strength * 0.75, 0.0, 0.50) * (1.0 - darkness * 0.30));

		col = mix(col, sculpted, dome_mask * 0.90);
	}

	// Crisp upper silhouette sunlight/moonlight rim matching surrounding continuous cliffs
	float above_a = texture(TEXTURE, clamp(UV + vec2(0.0, -0.012), vec2(0.0), vec2(1.0))).a;
	float crest_rim = smoothstep(0.85, 0.15, above_a) * upper_band;
	col = clamp(col + sun_color * crest_rim * rim_strength * mix(0.20, 0.10, darkness), vec3(0.0), vec3(1.0));

	// Subtle unified maritime haze over entire cove so beach & wreck sit naturally in the coastal air
	float cove_haze = clamp(haze_strength * (0.35 + upper_band * 0.45), 0.0, 0.38) * (1.0 - darkness * 0.30);
	col = mix(col, mix(vec3(0.30, 0.41, 0.51), horizon_color, 0.62), cove_haze);

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a) * v_modulate;
}
