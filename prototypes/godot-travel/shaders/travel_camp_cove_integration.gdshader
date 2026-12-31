shader_type canvas_item;
// AAA Campamento Playa Cove Integration Shader (Review 7fa0616a & b56c1c18):
// Seamless fusion of the high-res 3D->2D Campamento Playa cove into Stormwreck's continuous coastal hillside:
//   - Crisp 4-tap local sharpening so beach, stranded shipwreck, rocks & pines read with high clarity
//   - Exact olive-sage hillside palette & daylight unification matching TravelCoastalStrip (zero bright lime mismatch!)
//   - Organic fractured hillside feather on extreme outer flanks (x < 0.14 / x > 0.92 above beach, ZERO rectangular box seam!)
//   - Grounded ambient occlusion along the hillside toe & continuous atmospheric ridge perspective!

uniform vec3 horizon_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float haze_strength : hint_range(0.0, 0.75) = 0.11;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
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

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		discard;
	}

	// Crisp 4-tap local micro-sharpen so the cove, pine needles & stranded shipwreck stay razor-sharp at 1920x991!
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 n_l = texture(TEXTURE, UV + vec2(-px.x, 0.0));
	vec4 n_r = texture(TEXTURE, UV + vec2( px.x, 0.0));
	vec4 n_u = texture(TEXTURE, UV + vec2( 0.0, -px.y));
	vec4 n_d = texture(TEXTURE, UV + vec2( 0.0,  px.y));
	float n_min_a = min(min(n_l.a, n_r.a), min(n_u.a, n_d.a));
	vec3 avg_nb = (n_l.rgb + n_r.rgb + n_u.rgb + n_d.rgb) * 0.25;
	vec3 col = tex.rgb + (tex.rgb - avg_nb) * (0.34 * smoothstep(0.25, 0.85, n_min_a));
	col = clamp(col, 0.0, 1.0);

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float green_ex = col.g - max(col.r, col.b);
	float is_foliage = smoothstep(0.012, 0.085, green_ex);
	float upper_hill = 1.0 - smoothstep(0.50, 0.72, UV.y);

	// 1. Harmonize hillside grass & pines into Stormwreck's painterly olive-slate turf with crisp micro-brushwork matching the boat!
	float micro_n = vnoise(UV * vec2(74.0, 44.0));
	float fine_tuft = vnoise(UV * vec2(150.0, 96.0));
	float macro_n = vnoise(UV * vec2(18.0, 12.0));
	float slope_strata = vnoise(UV * vec2(28.0, 62.0) + vec2(macro_n * 1.4, 0.0));
	vec3 storm_olive = mix(vec3(0.19, 0.26, 0.18), vec3(0.36, 0.43, 0.27), clamp(smoothstep(0.10, 0.72, luma) + (macro_n - 0.5) * 0.16, 0.0, 1.0));
	// Blend subtle volcanic rock outcrops & crisp grass tuft strokes into smooth hillside grass (eliminates plastic smooth look!)
	vec3 hill_rock = mix(vec3(0.22, 0.27, 0.31), vec3(0.35, 0.40, 0.44), slope_strata);
	float tuft_relief = mix(0.84, 1.15, fine_tuft * 0.62 + micro_n * 0.38);
	float bright_grass = is_foliage * smoothstep(0.20, 0.54, luma);
	vec3 painterly_turf = mix(storm_olive * tuft_relief, hill_rock, smoothstep(0.68, 0.88, slope_strata) * 0.32);
	col = mix(col, painterly_turf, bright_grass * 0.82);
	vec3 deep_pine = mix(col, col * vec3(0.88, 0.95, 0.86) + vec3(0.015, 0.032, 0.018), 0.48) * mix(0.92, 1.07, fine_tuft);
	col = mix(col, deep_pine, is_foliage * (1.0 - bright_grass) * 0.62);

	// 1b. Subdue & weather the secondary stranded cove wreck (right corner) so it reads as an abandoned local wreck, NEVER competing with the Rosa de los Vientos!
	float wreck_zone = smoothstep(0.64, 0.74, UV.x) * smoothstep(0.46, 0.62, UV.y) * (1.0 - is_foliage);
	if (wreck_zone > 0.01) {
		float wl = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 weathered_wood = mix(vec3(wl), col, 0.62) * vec3(0.84, 0.86, 0.90);
		col = mix(col, weathered_wood, wreck_zone * 0.72);
	}

	// 2. Harmonize dark hillside boulder shadows into Stormwreck blue-slate basalt (prevents harsh black sticker contrast!)
	float dark_rock = upper_hill * (1.0 - is_foliage) * (1.0 - smoothstep(0.18, 0.42, luma));
	vec3 storm_slate = mix(vec3(0.19, 0.25, 0.31), vec3(0.34, 0.41, 0.47), smoothstep(0.06, 0.36, luma));
	col = mix(col, mix(col, storm_slate, 0.52), dark_rock);

	// 3. Natural hillside-toe ambient occlusion grounding the hill & boulders into the golden beach sand
	float toe_ao = exp(-pow((UV.y - 0.65) / 0.08, 2.0)) * (1.0 - smoothstep(0.52, 0.82, luma)) * 0.20;
	col *= (1.0 - toe_ao);

	// 4. Crisp upper crest solar/lunar rim matching surrounding continuous Stormwreck hills
	float above_a = texture(TEXTURE, clamp(UV + vec2(0.0, -0.008), vec2(0.0), vec2(1.0))).a;
	float crest_rim = smoothstep(0.85, 0.15, above_a) * upper_hill;
	col = clamp(col + sun_color * crest_rim * rim_strength * mix(0.20, 0.10, darkness), vec3(0.0), vec3(1.0));

	// 5. Continuous marine aerial perspective tying the upper hill cleanly into CoastalBackRidgeMesh
	float ridge_haze = clamp(haze_strength * (0.36 + upper_hill * 0.58), 0.0, 0.46) * (1.0 - darkness * 0.30);
	col = mix(col, mix(vec3(0.30, 0.42, 0.52), horizon_color, 0.66), ridge_haze);

	// 6. Seamless organic flank blend on outer hill edges ONLY (ZERO rectangular vertical seam or left sand corner!)
	float flank_n = (macro_n - 0.5) * 0.045;
	// Left flank: blend out the extreme left hillside tail & step corner cleanly behind the sculpted coastal headland
	float left_fade = smoothstep(0.085 + flank_n, 0.185 + flank_n, UV.x);
	float left_step_clean = mix(1.0, smoothstep(0.145, 0.195, UV.x), smoothstep(0.76, 0.86, UV.y));
	// Right flank: protect the AAA wooden shipwreck (non-foliage UV.y > 0.50) at 100% opaque while melting the right green hill edge seamlessly!
	float right_hill_mask = max(
		1.0 - smoothstep(0.46, 0.60, UV.y),
		smoothstep(0.20, 0.65, is_foliage) * (1.0 - smoothstep(0.72, 0.84, UV.y))
	);
	float right_fade = mix(1.0, smoothstep(0.990 + flank_n, 0.865 + flank_n, UV.x), right_hill_mask);

	// 7. Gentle wet-sand shore darkening right where the beach meets the turquoise bay
	float is_sand = (1.0 - is_foliage) * smoothstep(0.44, 0.72, luma) * smoothstep(0.74, 0.88, UV.y) * (1.0 - smoothstep(0.68, 0.74, UV.x));
	float below_a = texture(TEXTURE, clamp(UV + vec2(0.0, 0.014), vec2(0.0), vec2(1.0))).a;
	float wet_band = is_sand * smoothstep(0.92, 0.15, below_a);
	col = mix(col, col * vec3(0.76, 0.78, 0.80), wet_band * 0.62);

	float out_a = tex.a * left_fade * left_step_clean * right_fade;

	COLOR = vec4(clamp(col, 0.0, 1.0), out_a) * v_modulate;
}
