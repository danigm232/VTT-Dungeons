shader_type canvas_item;

uniform vec4 water_tint : source_color = vec4(0.18, 0.48, 0.56, 0.46);
uniform float wave_amp : hint_range(0.0, 0.05) = 0.012;
uniform float wave_freq = 28.0;

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	uv.x += sin(UV.y * wave_freq + TIME * 3.1) * wave_amp * (0.4 + UV.y);
	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	float fade = (1.0 - smoothstep(0.25, 0.98, UV.y));
	vec3 col = mix(tex.rgb, water_tint.rgb, 0.55);
	COLOR = vec4(col, tex.a * water_tint.a * fade);
}
