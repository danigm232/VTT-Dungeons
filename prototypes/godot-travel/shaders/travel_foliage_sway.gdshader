shader_type canvas_item;

uniform float wind_strength : hint_range(0.0, 2.0) = 0.35;
uniform float phase_offset = 0.0;
uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float world_phase = MODEL_MATRIX[3].x * 0.008 + MODEL_MATRIX[3].y * 0.004 + phase_offset;
	float gust = sin(TIME * (1.55 + wind_strength * 1.15) + world_phase) * 0.72
		+ sin(TIME * 2.9 + world_phase * 1.7 + VERTEX.x * 0.015) * 0.28;
	float sway = gust * 9.0 * wind_strength;
	VERTEX.x += sway * height_factor * height_factor;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb * COLOR.rgb * env_tint.rgb;
	col = mix(col, col * vec3(0.44, 0.50, 0.68), darkness * 0.62);
	COLOR = vec4(col, tex.a * COLOR.a * env_tint.a);
}
