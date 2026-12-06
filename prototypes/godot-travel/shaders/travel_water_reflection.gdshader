shader_type canvas_item;
// HD-2D Layered Water Reflection Shader (EXP01-R2 Fase 5 & 6):
// Multi-frequency horizontal swell ripple distortion, depth attenuation & live ocean color blending.

uniform vec4 water_tint : source_color = vec4(0.14, 0.40, 0.50, 0.48);
uniform float wave_amp : hint_range(0.0, 0.05) = 0.013;
uniform float wave_freq = 28.0;
uniform float waterline_uv = -1.0;
uniform float vessel_opacity = 1.0;

void fragment() {
	float reflection_top = waterline_uv >= 0.0 ? waterline_uv : 1.0;
	vec2 uv = vec2(UV.x, reflection_top - UV.y);
	// Dual-harmonic wave break so reflected hulls/wrecks undulate organically on water swells
	float ripple_a = sin(UV.y * wave_freq + TIME * 3.0 + UV.x * 6.0);
	float ripple_b = cos(UV.y * (wave_freq * 1.85) - TIME * 2.2 - UV.x * 9.0) * 0.45;
	uv.x += (ripple_a + ripple_b) * wave_amp * (0.35 + UV.y * 1.15);
	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	float fade = (1.0 - smoothstep(0.18, 0.96, UV.y));
	if (waterline_uv >= 0.0) {
		fade *= smoothstep(0.0, 0.028, uv.y) * (1.0 - smoothstep(0.02, 0.72, UV.y));
	}
	// Subtle dark trough ripple modulation breaking solid reflection silhouettes into water facets
	float facet = 0.76 + 0.24 * (0.5 + 0.5 * ripple_a);
	vec3 col = mix(tex.rgb * 0.78, water_tint.rgb, 0.48 + UV.y * 0.28) * facet;
	COLOR = vec4(col, tex.a * water_tint.a * fade * vessel_opacity);
}
