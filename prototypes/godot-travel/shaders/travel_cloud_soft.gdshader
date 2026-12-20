shader_type canvas_item;
// HD-2D Soft Coastal Cloud Shader (EXP01-R2 Fase 7):
// Smoothly feathers outer sprite edges to eliminate rectangular canvas clipping on any cloud asset,
// and adds subtle directional solar/lunar rim-light vs cool cloud-belly depth shading.

uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float sun_dir_x : hint_range(-1.0, 1.0) = 0.25;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float cool_maritime_mix : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Soft elliptical-rectangular border feather so NO cloud can ever exhibit a straight box edge
	float fx = smoothstep(0.0, 0.11, UV.x) * smoothstep(1.0, 0.89, UV.x);
	float fy = smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.90, UV.y);
	float edge_feather = fx * fy;

	vec3 base_rgb = tex.rgb;
	// Neutralize overly warm sunset-peach pigment on midday northern sea cumulus so clouds match cool slate sky!
	if (cool_maritime_mix > 0.005) {
		float luma = dot(base_rgb, vec3(0.299, 0.587, 0.114));
		vec3 cool_cumulus = mix(vec3(luma * 0.88, luma * 0.94, luma * 1.03), base_rgb, 0.36);
		base_rgb = mix(base_rgb, cool_cumulus, clamp(cool_maritime_mix * 0.72, 0.0, 0.72));
	}
	vec3 col = base_rgb * v_modulate.rgb;
	// Subtle sculptural cloud-belly shade at bottom vs sunlit silver/golden crest at top
	float top_light = 1.0 - smoothstep(0.08, 0.72, UV.y);
	float side_light = clamp(0.5 + (UV.x - 0.5) * sun_dir_x * 1.4, 0.0, 1.0);
	float belly = smoothstep(0.54, 0.96, UV.y);
	col *= mix(1.0, 0.84, belly * (0.45 + darkness * 0.35));
	col += rim_color.rgb * top_light * (0.45 + 0.55 * side_light) * rim_strength * (1.0 - darkness * 0.65) * 0.28;

	float a = tex.a * v_modulate.a * edge_feather;
	COLOR = vec4(clamp(col, 0.0, 1.0), clamp(a, 0.0, 1.0));
}
