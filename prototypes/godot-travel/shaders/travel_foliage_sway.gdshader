shader_type canvas_item;

uniform float wind_strength : hint_range(0.0, 2.0) = 0.35;
uniform float gust_strength : hint_range(0.0, 1.5) = 0.0;
uniform float phase_offset = 0.0;
uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.84, 0.58, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float light_dir_x : hint_range(-1.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float world_phase = MODEL_MATRIX[3].x * 0.008 + MODEL_MATRIX[3].y * 0.004 + phase_offset;
	float eff_wind = wind_strength + gust_strength * 0.85;
	float gust = sin(TIME * (1.55 + eff_wind * 1.15) + world_phase) * 0.68
		+ sin(TIME * 3.1 + world_phase * 1.7 + VERTEX.x * 0.015) * 0.32;
	// Directional bend during strong wind gusts (trees lean coherently with wind!)
	float lean = gust_strength * 8.5 + max(0.0, wind_strength - 0.5) * 6.0;
	float sway = gust * (9.5 * eff_wind) + lean;
	VERTEX.x += sway * height_factor * height_factor;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb * COLOR.rgb * env_tint.rgb;
	// Nocturnal silhouette deepening on pines & coastal shrubs
	col = mix(col, col * vec3(0.32, 0.38, 0.56), darkness * 0.58);
	// Localized grazing dawn/sunset/moon crown highlight on foliage facing the light source
	if (rim_strength > 0.02) {
		float crown = (1.0 - smoothstep(0.08, 0.62, UV.y));
		float side = clamp(0.5 + (UV.x - 0.5) * light_dir_x * 1.6, 0.0, 1.0);
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		col += rim_color.rgb * crown * side * smoothstep(0.18, 0.62, luma) * rim_strength * 0.38;
	}
	if (storm_flash > 0.02) {
		col += vec3(0.55, 0.68, 0.92) * storm_flash * (1.0 - UV.y) * 0.25;
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a * COLOR.a * env_tint.a);
}
