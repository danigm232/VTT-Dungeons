shader_type canvas_item;
// CORRECCIÓN 03 (Pass 4 — Island Continuity) — Rippled Bay Water Reflection Shader for Stormwreck Continuous Coast.
// Matches `travel_retiro_water_reflection.gdshader` so Retiro's bay reflections extend seamlessly under
// the flanking volcanic cliffs & pines of Stormwreck Isle without any sudden cutoff at Retiro's edges.

uniform float retiro_x = 316.8;
uniform float playa_x = 2937.6;
uniform vec4 water_tint : source_color = vec4(0.10, 0.34, 0.44, 0.72);
uniform vec3 cliff_tint : source_color = vec3(0.24, 0.31, 0.37);
uniform vec3 moss_tint  : source_color = vec3(0.22, 0.33, 0.24);
uniform float wave_amp : hint_range(0.0, 0.04) = 0.008;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float wx = UV.x;
	float vy = clamp(UV.y, 0.0, 1.0);
	float cove1_x = mix(retiro_x, playa_x, 0.37);
	float cove2_x = mix(retiro_x, playa_x, 0.73);
	float cove1_m = exp(-pow((wx - cove1_x) / 115.0, 2.0));
	float cove2_m = exp(-pow((wx - cove2_x) / 96.0, 2.0));
	float playa_bowl = exp(-pow((wx - playa_x) / 225.0, 2.0));
	float cove_m = clamp(max(cove1_m * 0.92, max(cove2_m * 0.75, playa_bowl * 0.95)), 0.0, 1.0);

	float r1 = sin(vy * 36.0 + TIME * 2.4 + wx * 0.024);
	float r2 = cos(vy * 74.0 - TIME * 1.8 - wx * 0.041) * 0.44;
	float wave = r1 + r2;

	// Blend reflected dark volcanic cliff near shore -> upper mossy slope further out -> bay water
	vec3 ref_rgb = mix(cliff_tint, moss_tint, smoothstep(0.32, 0.78, vy) * (1.0 - cove_m * 0.7));
	vec3 night_mul = mix(vec3(0.84, 0.88, 0.92), vec3(0.18, 0.26, 0.40), darkness);
	ref_rgb *= night_mul;

	float sea_mix = clamp(0.28 + vy * 0.54 + darkness * 0.20, 0.0, 0.88);
	vec3 col = mix(ref_rgb, water_tint.rgb, sea_mix);
	float trough = 0.78 + 0.22 * (0.5 + 0.5 * r1);
	col *= trough;

	float fade_y = (1.0 - smoothstep(0.06, 0.94, vy)) * smoothstep(0.0, 0.05, vy);
	float rip_mask = mix(1.0, 0.54 + 0.46 * smoothstep(-0.55, 0.55, wave), smoothstep(0.10, 0.75, vy));
	float a = clamp(water_tint.a * 0.68 * fade_y * rip_mask * mix(1.0, 0.55, darkness), 0.0, 0.64);
	if (a < 0.005) {
		discard;
	}
	COLOR = vec4(col, a * v_modulate.a);
}
