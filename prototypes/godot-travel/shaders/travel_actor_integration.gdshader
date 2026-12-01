shader_type canvas_item;

uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.92, 0.78, 0.35);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float torch_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec3 col = tex.rgb * env_tint.rgb;

	// Subtle ground-foot occlusion so actors sit anchored in the terrain instead of floating
	float foot_ao = smoothstep(0.68, 0.98, UV.y);
	col *= mix(1.0, 0.76, foot_ao * 0.55);

	// Environmental night readability (never pure black silhouettes)
	vec3 night_floor = col * vec3(0.48, 0.54, 0.72);
	col = mix(col, night_floor, darkness * 0.62);

	// Directional rim light from sun/moon/cliff opening using alpha neighbor check
	float upper_rim = (1.0 - smoothstep(0.05, 0.42, UV.y));
	col += rim_color.rgb * rim_color.a * upper_rim * 0.32;

	// Warm lantern / torch bounce on front facing
	if (torch_boost > 0.01) {
		float center_glow = 1.0 - clamp(length(UV - vec2(0.5, 0.45)) * 1.4, 0.0, 1.0);
		col += vec3(1.0, 0.66, 0.30) * center_glow * torch_boost * 0.36;
	}

	// Moisture glint in rain or surf spray
	if (wetness > 0.02) {
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		col += vec3(0.22, 0.28, 0.34) * smoothstep(0.45, 0.85, luma) * wetness * 0.35;
	}

	COLOR = vec4(col, tex.a * env_tint.a);
}
