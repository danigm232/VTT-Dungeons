shader_type canvas_item;
// HD-2D Layered Water Reflection Shader (AAA Waterline-Locked & Night-Coherent):
// Multi-frequency horizontal swell ripple distortion, waterline_uv zero-gap vertical mirror,
// organic trough breakup, water-facet caustics, nocturnal attenuation, and warm bow lantern glow.

uniform vec4 water_tint : source_color = vec4(0.14, 0.40, 0.50, 0.56);
uniform float wave_amp : hint_range(0.0, 0.05) = 0.011;
uniform float wave_freq = 32.0;
uniform float waterline_uv = -1.0;
uniform float vessel_opacity = 1.0;
uniform float lantern_x_uv = 0.75;
uniform float lantern_strength : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float reflection_fade_end : hint_range(0.25, 1.0) = 0.82;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float reflection_top = waterline_uv >= 0.0 ? waterline_uv : 1.0;
	// Subtle perspective stretch downward into deeper water when anchored via waterline_uv
	float y_sample = waterline_uv >= 0.0 ? UV.y * (1.0 + UV.y * 0.18) : UV.y;
	vec2 uv = vec2(UV.x, reflection_top - y_sample);
	if (uv.y <= 0.004 || uv.y > reflection_top + 0.008) {
		discard;
	}

	// Tri-harmonic wave break so reflected hulls/islets/wrecks undulate organically on sea swells
	float ripple_a = sin(UV.y * wave_freq + TIME * 2.8 + UV.x * 10.0);
	float ripple_b = cos(UV.y * (wave_freq * 1.95) - TIME * 2.1 - UV.x * 16.0) * 0.44;
	float ripple_c = sin(UV.y * (wave_freq * 3.35) + TIME * 3.8 - UV.x * 26.0) * 0.18;
	float wave = ripple_a + ripple_b + ripple_c;
	uv.x += wave * wave_amp * (0.28 + UV.y * 1.18);

	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	if (tex.a < 0.06) {
		discard;
	}
	vec4 tex_b = texture(TEXTURE, clamp(uv + vec2(0.0, -0.008), vec2(0.0), vec2(1.0)));
	vec3 ref_rgb = mix(tex.rgb, tex_b.rgb, 0.30 * tex_b.a) * v_modulate.rgb;
	ref_rgb *= mix(vec3(0.86, 0.90, 0.94), vec3(0.42, 0.52, 0.66), darkness);

	float edge_x = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.95, 1.0, UV.x));
	float fade = (1.0 - smoothstep(0.05, reflection_fade_end, UV.y)) * edge_x;
	if (waterline_uv >= 0.0) {
		fade *= smoothstep(0.0, 0.025, uv.y);
	}
	// Break solid reflection silhouettes organically into rippled horizontal water bands as depth grows
	float rip_mask = mix(1.0, 0.56 + 0.44 * smoothstep(-0.65, 0.55, ripple_a + ripple_b * 0.5), smoothstep(0.10, 0.72, UV.y));

	float sea_mix = clamp(0.28 + UV.y * 0.48 + darkness * 0.16, 0.0, 0.86);
	float facet = 0.76 + 0.24 * (0.5 + 0.5 * ripple_a);
	float caustic = pow(clamp(0.5 + 0.5 * (ripple_a * 0.6 + ripple_b), 0.0, 1.0), 4.5) * 0.12 * (1.0 - UV.y) * (1.0 - darkness * 0.65);
	vec3 col = mix(ref_rgb, water_tint.rgb, sea_mix) * facet + mix(water_tint.rgb * 1.2, vec3(0.75, 0.90, 0.96), 0.30) * caustic;
	if (lantern_strength > 0.01) {
		float l_dx = abs(UV.x - lantern_x_uv);
		float l_band = exp(-pow(l_dx / 0.16, 2.0)) * (1.0 - smoothstep(0.04, 0.78, UV.y));
		float l_spark = 0.55 + 0.45 * pow(0.5 + 0.5 * ripple_a, 2.0);
		col += vec3(0.95, 0.62, 0.24) * l_band * l_spark * lantern_strength * 0.42;
	}
	float out_a = clamp(tex.a * water_tint.a * v_modulate.a * fade * rip_mask * vessel_opacity, 0.0, 0.84);
	COLOR = vec4(col, out_a);
}
