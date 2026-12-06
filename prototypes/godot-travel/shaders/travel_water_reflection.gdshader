shader_type canvas_item;

uniform vec4 water_tint : source_color = vec4(0.18, 0.48, 0.56, 0.46);
uniform float wave_amp : hint_range(0.0, 0.05) = 0.012;
uniform float wave_freq = 28.0;
uniform float waterline_uv = -1.0;
uniform float vessel_opacity = 1.0;

void fragment() {
	float reflection_top = waterline_uv >= 0.0 ? waterline_uv : 1.0;
	vec2 uv = vec2(UV.x, reflection_top - UV.y);
	uv.x += sin(UV.y * wave_freq + TIME * 3.1) * wave_amp * (0.4 + UV.y);
	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	float fade = (1.0 - smoothstep(0.25, 0.98, UV.y));
	if (waterline_uv >= 0.0) {
		fade *= smoothstep(0.0, 0.028, uv.y) * (1.0 - smoothstep(0.02, 0.70, UV.y));
	}
	vec3 col = mix(tex.rgb, water_tint.rgb, 0.55);
	COLOR = vec4(col, tex.a * water_tint.a * fade * vessel_opacity);
}
