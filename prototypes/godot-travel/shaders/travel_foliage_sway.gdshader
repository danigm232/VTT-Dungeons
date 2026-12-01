shader_type canvas_item;

uniform float wind_strength : hint_range(0.0, 2.0) = 0.35;
uniform float phase_offset = 0.0;
uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * (1.8 + wind_strength * 1.4) + phase_offset + VERTEX.x * 0.025) * 7.5 * wind_strength;
	VERTEX.x += sway * height_factor * height_factor;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb * env_tint.rgb;
	col = mix(col, col * vec3(0.42, 0.48, 0.65), darkness * 0.65);
	COLOR = vec4(col, tex.a * env_tint.a);
}
