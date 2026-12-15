shader_type canvas_item;
// HD-2D Layered Water Reflection Shader (Upgraded for Boat/Oar/Lantern VFX):
// Multi-frequency horizontal swell ripple distortion, soft horizontal & depth feathering,
// water-facet caustics, and warm bow lantern reflection tint.

uniform vec4 water_tint : source_color = vec4(0.14, 0.40, 0.50, 0.48);
uniform float wave_amp : hint_range(0.0, 0.05) = 0.013;
uniform float wave_freq = 28.0;
uniform float waterline_uv = -1.0;
uniform float vessel_opacity = 1.0;
uniform float lantern_x_uv = 0.75;
uniform float lantern_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float reflection_top = waterline_uv >= 0.0 ? waterline_uv : 1.0;
	vec2 uv = vec2(UV.x, reflection_top - UV.y);
	// Dual-harmonic wave break so reflected hulls/wrecks undulate organically on water swells
	float ripple_a = sin(UV.y * wave_freq + TIME * 3.0 + UV.x * 6.0);
	float ripple_b = cos(UV.y * (wave_freq * 1.85) - TIME * 2.2 - UV.x * 9.0) * 0.45;
	float ripple_c = sin(UV.y * (wave_freq * 3.1) + TIME * 4.1 - UV.x * 14.0) * 0.20;
	uv.x += (ripple_a + ripple_b + ripple_c) * wave_amp * (0.35 + UV.y * 1.25);

	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	float edge_x = smoothstep(0.0, 0.06, UV.x) * (1.0 - smoothstep(0.94, 1.0, UV.x));
	float fade = (1.0 - smoothstep(0.16, 0.96, UV.y)) * edge_x;
	if (waterline_uv >= 0.0) {
		fade *= smoothstep(0.0, 0.028, uv.y) * (1.0 - smoothstep(0.02, 0.74, UV.y));
	}
	// Organic water-trough facet shimmer breaking solid silhouettes into rippling sea reflections
	float facet = 0.74 + 0.26 * (0.5 + 0.5 * ripple_a);
	float caustic = pow(0.5 + 0.5 * (ripple_a * 0.6 + ripple_b), 4.0) * 0.14 * (1.0 - UV.y);
	vec3 col = mix(tex.rgb * 0.76, water_tint.rgb, 0.46 + UV.y * 0.30) * facet + water_tint.rgb * caustic;
	if (lantern_strength > 0.01) {
		float l_dx = abs(UV.x - lantern_x_uv);
		float l_band = exp(-pow(l_dx / 0.16, 2.0)) * (1.0 - smoothstep(0.04, 0.78, UV.y));
		float l_spark = 0.55 + 0.45 * pow(0.5 + 0.5 * ripple_a, 2.0);
		col += vec3(0.95, 0.62, 0.24) * l_band * l_spark * lantern_strength * 0.42;
	}
	COLOR = vec4(col, tex.a * water_tint.a * fade * vessel_opacity);
}
