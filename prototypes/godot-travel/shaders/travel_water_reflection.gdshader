shader_type canvas_item;
// AAA HD-2D Distorted Water Reflection Shader (Review 10832408 — Waterline-Locked Hull, Crew & Landmarks):
// Multi-frequency animated horizontal wave-slice distortion, crisp waterline mirror with organic depth breakup,
// preserved recognizable wood/clothing hues near waterline fading smoothly into marine depth + warm lantern shimmer!

uniform vec4 water_tint : source_color = vec4(0.14, 0.40, 0.50, 0.72);
uniform float wave_amp : hint_range(0.0, 0.06) = 0.015;
uniform float wave_freq = 36.0;
uniform float waterline_uv = -1.0;
uniform float vessel_opacity = 1.0;
uniform float lantern_x_uv = 0.75;
uniform float lantern_strength : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float reflection_fade_end : hint_range(0.25, 1.0) = 0.88;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float reflection_top = waterline_uv >= 0.0 ? waterline_uv : 1.0;
	// Slight perspective stretch downward into deeper water
	float y_sample = waterline_uv >= 0.0 ? UV.y * (1.0 + UV.y * 0.16) : UV.y;
	vec2 uv = vec2(UV.x, reflection_top - y_sample);
	if (uv.y <= 0.004 || uv.y > reflection_top + 0.008) {
		discard;
	}

	// Expressive tri-harmonic ocean swell slice distortion (breaks reflected hull & heroes cleanly on live waves!)
	float ripple_a = sin(UV.y * wave_freq + TIME * 2.9 + UV.x * 9.5);
	float ripple_b = cos(UV.y * (wave_freq * 1.92) - TIME * 2.2 - UV.x * 16.5) * 0.48;
	float ripple_c = sin(UV.y * (wave_freq * 3.45) + TIME * 4.1 - UV.x * 27.0) * 0.22;
	float wave = ripple_a + ripple_b + ripple_c;
	uv.x += wave * wave_amp * (0.24 + UV.y * 1.38);

	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	if (tex.a < 0.05) {
		discard;
	}
	vec4 tex_b = texture(TEXTURE, clamp(uv + vec2(0.0, -0.009), vec2(0.0), vec2(1.0)));
	vec3 ref_rgb = mix(tex.rgb, tex_b.rgb, 0.28 * tex_b.a) * v_modulate.rgb;
	// Darken reflection naturally like real water absorption while preserving recognizable hull oak & hero colors!
	ref_rgb *= mix(vec3(0.74, 0.82, 0.88), vec3(0.38, 0.48, 0.64), darkness);

	float edge_x = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.96, 1.0, UV.x));
	float fade = (1.0 - smoothstep(0.06, reflection_fade_end, UV.y)) * edge_x;
	if (waterline_uv >= 0.0) {
		fade *= smoothstep(0.0, 0.022, uv.y);
	}
	// Slice deeper parts of reflection organically across wave troughs and crests
	float rip_mask = mix(1.0, 0.48 + 0.52 * smoothstep(-0.62, 0.52, ripple_a + ripple_b * 0.55), smoothstep(0.08, 0.68, UV.y));

	// Keep reflection recognizable near the waterline (sea_mix 0.16), melting progressively into water_tint below!
	float sea_mix = clamp(0.16 + UV.y * 0.56 + darkness * 0.16, 0.0, 0.84);
	float facet = 0.78 + 0.22 * (0.5 + 0.5 * ripple_a);
	float caustic = pow(clamp(0.5 + 0.5 * (ripple_a * 0.6 + ripple_b), 0.0, 1.0), 4.2) * 0.14 * (1.0 - UV.y) * (1.0 - darkness * 0.62);
	vec3 col = mix(ref_rgb, water_tint.rgb, sea_mix) * facet + mix(water_tint.rgb * 1.25, vec3(0.78, 0.92, 0.98), 0.34) * caustic;
	if (lantern_strength > 0.01) {
		float l_dx = abs(UV.x - lantern_x_uv);
		float l_band = exp(-pow(l_dx / 0.16, 2.0)) * (1.0 - smoothstep(0.04, 0.82, UV.y));
		float l_spark = 0.55 + 0.45 * pow(0.5 + 0.5 * ripple_a, 2.0);
		col += vec3(0.98, 0.66, 0.26) * l_band * l_spark * lantern_strength * 0.48;
	}
	float out_a = clamp(tex.a * water_tint.a * v_modulate.a * fade * rip_mask * vessel_opacity, 0.0, 0.86);
	COLOR = vec4(col, out_a);
}
