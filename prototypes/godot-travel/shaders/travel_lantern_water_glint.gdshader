shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float strength = 0.0;
uniform float wave_phase = 0.0;

void fragment() {
	float depth = UV.y;
	float drift = sin(depth * 22.0 + wave_phase) * (0.017 + depth * 0.058);
	float width = mix(0.045, 0.27, depth);
	float lateral = (UV.x - 0.5 + drift) / width;
	float ribbon = exp(-lateral * lateral * 2.6);
	float crests = pow(0.5 + 0.5 * sin(depth * 73.0 - wave_phase + lateral * 1.1), 5.0);
	float fade = smoothstep(0.0, 0.10, depth) * (1.0 - smoothstep(0.12, 0.96, depth));
	vec3 gold = mix(vec3(1.0, 0.54, 0.14), vec3(1.0, 0.78, 0.39), crests);
	COLOR = vec4(gold, strength * ribbon * fade * (0.055 + 0.38 * crests));
}
