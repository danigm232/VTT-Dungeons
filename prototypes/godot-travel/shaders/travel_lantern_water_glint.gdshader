shader_type canvas_item;
render_mode unshaded, blend_add;
// Upgraded Bow Lantern Water Glint Shader:
// Soft warm underwater amber scatter + sharp multi-frequency horizontal wave-facet sparkles
// dancing organically across night, dusk, and foggy water swells.

uniform float strength = 0.0;
uniform float wave_phase = 0.0;

void fragment() {
	float depth = UV.y;
	float drift_a = sin(depth * 22.0 + wave_phase) * (0.018 + depth * 0.062);
	float drift_b = cos(depth * 37.0 - wave_phase * 1.35) * (0.008 + depth * 0.025);
	float width = mix(0.052, 0.30, depth);
	float lateral = (UV.x - 0.5 + drift_a + drift_b) / width;

	float core_ribbon = exp(-lateral * lateral * 2.5);
	float wide_scatter = exp(-lateral * lateral * 0.85) * 0.28;

	// Dual-harmonic wave crests producing sharp dancing amber sparkles on ocean troughs
	float crest_a = pow(0.5 + 0.5 * sin(depth * 76.0 - wave_phase * 1.1 + lateral * 1.2), 5.0);
	float crest_b = pow(0.5 + 0.5 * sin(depth * 124.0 + wave_phase * 1.65 - lateral * 2.1), 7.0);
	float sparkles = clamp(crest_a * 0.85 + crest_b * 0.55, 0.0, 1.25);

	float edge_x = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
	float fade = smoothstep(0.0, 0.08, depth) * (1.0 - smoothstep(0.14, 0.96, depth)) * edge_x;

	vec3 amber = mix(vec3(1.0, 0.50, 0.12), vec3(1.0, 0.86, 0.48), clamp(sparkles, 0.0, 1.0));
	float intensity = core_ribbon * (0.075 + 0.44 * sparkles) + wide_scatter * (0.06 + 0.14 * crest_a);
	COLOR = vec4(amber, strength * fade * intensity);
}
