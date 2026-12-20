shader_type canvas_item;
// Upgraded Oar Water-Contact & Wet Timber Shader:
// Preserves exact rowlock split math (`inboard`, `rowlock_px`, `grip_px`, `shaft_axis`, `surface_world_y`)
// while adding wet-blade glossy sheen on recovery, white foamy water meniscus right at the entry line,
// underwater teal refraction, and localized nocturnal bow-lantern wood bounce.

uniform bool inboard = false;
uniform float rowlock_px = 0.0;
uniform vec2 grip_px;
uniform vec2 shaft_axis;
uniform bool water_contact = false;
uniform float surface_world_y = 0.0;
uniform float blade_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float bow_light_strength : hint_range(0.0, 1.0) = 0.0;

varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float along = dot(UV / TEXTURE_PIXEL_SIZE - grip_px, shaft_axis);
	if (inboard != (along < rowlock_px)) {
		discard;
	}
	vec3 col = COLOR.rgb * env_tint.rgb;
	// Nocturnal sky dimming harmonized with boat & crew
	col = mix(col, col * vec3(0.46, 0.54, 0.72), darkness * 0.58);
	// Warm amber bounce on oar shaft from bow lantern at night/dusk
	if (bow_light_strength > 0.01) {
		col += vec3(0.28, 0.16, 0.06) * bow_light_strength * (0.28 + darkness * 0.35);
	}

	if (water_contact && !inboard) {
		float depth = world_point.y - surface_world_y;
		float submerged = smoothstep(-0.3, 5.0, depth);
		float ripples = sin(world_point.x * 0.28 + depth * 0.62 - TIME * 3.8) * 0.5 + 0.5;
		float ripples2 = cos(world_point.x * 0.52 - depth * 0.45 + TIME * 2.6) * 0.5 + 0.5;

		// Glossy wet-blade highlight on freshly lifted wet oak just above the water
		if (blade_wetness > 0.02 && depth < 1.0) {
			float wet_zone = smoothstep(rowlock_px + 20.0, rowlock_px + 125.0, along);
			float luma = dot(col, vec3(0.299, 0.587, 0.114));
			col *= mix(1.0, 0.84, wet_zone * blade_wetness * 0.45);
			vec3 spec_col = mix(vec3(0.80, 0.92, 0.98), vec3(0.95, 0.78, 0.52), bow_light_strength * 0.55);
			col += spec_col * smoothstep(0.32, 0.75, luma) * wet_zone * blade_wetness * (0.26 + 0.14 * ripples2);
		}

		// Crisp white-aqua foamy water meniscus ring right where blade pierces the sea
		float meniscus = exp(-pow((depth - 0.3) / 1.7, 2.0)) * (0.62 + 0.38 * ripples);
		vec3 foam_c = mix(vec3(0.90, 0.97, 0.99), vec3(0.48, 0.58, 0.70), darkness * 0.65);
		col = mix(col, foam_c, meniscus * 0.62);

		// Underwater marine teal absorption & dancing caustic shimmer below surface_world_y
		vec3 through_water = col * vec3(0.25, 0.54, 0.61) + vec3(0.022, 0.068, 0.078) * (ripples * 0.7 + ripples2 * 0.3);
		col = mix(col, through_water, submerged);
		COLOR.a *= mix(1.0, 0.27, smoothstep(0.0, 17.5, depth));
	}
	COLOR.rgb = clamp(col, 0.0, 1.0);
}
