shader_type canvas_item;
// V3 Cinematic Actor Integration Shader:
// Ground-foot AO, directional solar/lunar side shading, contextual rim light ONLY when a real source
// justifies it (zero permanent artificial halo!), under-canopy shade occlusion, wetness sheen,
// localized warm lantern/campfire/torch bounce, and true nocturnal palette readability.

uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.90, 0.72, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float light_dir_x : hint_range(-1.0, 1.0) = 0.0;
uniform float shade_factor : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float torch_boost : hint_range(0.0, 1.0) = 0.0;
uniform float local_warm_light : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;
uniform bool hull_foreground = false;
uniform vec2 bow_light_uv = vec2(0.0, 0.0);
uniform float bow_light_strength = 0.0;
uniform bool vessel_sprite = false;
uniform bool hull_water_contact = false;
uniform float water_surface_world_y = 0.0;

varying vec4 sprite_modulate;
varying vec2 world_point;

void vertex() {
	sprite_modulate = COLOR;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Height of the near gunwale in the 360 × 114 V3 hull. The rear hull keeps the same drawing.
float hull_rim_y(float x) {
	if (x < 0.18) {
		return mix(0.32, 0.478, x / 0.18);
	}
	if (x < 0.45) {
		return mix(0.478, 0.498, (x - 0.18) / 0.27);
	}
	if (x < 0.73) {
		return mix(0.498, 0.433, (x - 0.45) / 0.28);
	}
	return mix(0.433, 0.082, (x - 0.73) / 0.27);
}

void fragment() {
	if (hull_foreground && UV.y < hull_rim_y(UV.x)) {
		discard;
	}
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec4 modulation = vessel_sprite ? sprite_modulate : COLOR;
	vec3 col = tex.rgb * modulation.rgb * env_tint.rgb;

	// Subtle ground-foot ambient occlusion anchoring boots into trail surface
	float foot_ao = smoothstep(0.72, 0.99, UV.y);
	col *= mix(1.0, 0.76, foot_ao * 0.50);

	// Directional key light shading across sprite silhouette (left at dawn, overhead at noon, right at sunset)
	float side_grad = (UV.x - 0.5) * 2.0 * light_dir_x;
	float key_shade = clamp(1.0 + side_grad * 0.14 * (1.0 - darkness * 0.45), 0.84, 1.14);
	col *= key_shade;

	// Dappled shade occlusion when walking under dense pine canopies or basalt overhangs
	if (shade_factor > 0.01) {
		vec3 cool_shade = col * vec3(0.68, 0.74, 0.84);
		col = mix(col, cool_shade, shade_factor * (1.0 - darkness * 0.65));
	}

	// True nocturnal readability palette (deep cool lunar blue shadows, zero washed-out daytime look)
	vec3 night_floor = col * vec3(0.42, 0.50, 0.70);
	col = mix(col, night_floor, darkness * 0.64);

	// Contextual directional rim light ONLY when sun backlight, moonlight, or storm flash justifies it!
	float effective_rim = rim_strength * (1.0 - shade_factor * 0.75);
	if (effective_rim > 0.02) {
		vec2 px = TEXTURE_PIXEL_SIZE * 1.6;
		// Check alpha towards the directional light source to light only true facing silhouette edges
		vec2 sample_dir = normalize(vec2(light_dir_x * 0.85, -0.55));
		float edge_a = texture(TEXTURE, clamp(UV + sample_dir * px, vec2(0.0), vec2(1.0))).a;
		float edge_mask = clamp((tex.a - edge_a) * 1.8, 0.0, 1.0) * (1.0 - smoothstep(0.58, 0.95, UV.y));
		float top_catch = (1.0 - smoothstep(0.04, 0.34, UV.y)) * 0.35;
		col += rim_color.rgb * (edge_mask * 0.62 + top_catch * 0.28) * effective_rim;
	}

	// Warm localized bounce from party torch, trail lanterns, or crackling campfires (clamped to prevent overbright blowouts!)
	float warm_total = clamp(torch_boost * 0.72 + local_warm_light * 0.58, 0.0, 0.72);
	if (warm_total > 0.02) {
		float center_glow = 1.0 - clamp(length((UV - vec2(0.5, 0.46)) * vec2(1.15, 1.0)) * 1.25, 0.0, 1.0);
		vec3 warm_bounce = mix(vec3(1.0, 0.64, 0.26), vec3(1.0, 0.78, 0.42), center_glow);
		col = mix(col, tex.rgb * vec3(1.05, 0.88, 0.68), warm_total * center_glow * darkness * 0.45);
		col += warm_bounce * (0.09 + center_glow * 0.16) * warm_total;
	}

	if (bow_light_strength > 0.01) {
		float distance_to_lamp = length((UV - bow_light_uv) * vec2(1.0, 0.34));
		float falloff = 1.0 - smoothstep(0.06, 0.70, distance_to_lamp);
		vec3 warmed_wood = tex.rgb * vec3(1.55, 1.00, 0.59) + vec3(0.105, 0.045, 0.014);
		col = mix(col, warmed_wood, falloff * bow_light_strength * 0.76);
	}

	// Wet rain / sea-spray specular glint on armor, cloaks, and shoulders
	if (wetness > 0.02) {
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float upper = 1.0 - smoothstep(0.10, 0.68, UV.y);
		col *= mix(1.0, 0.90, wetness * 0.45);
		col += vec3(0.26, 0.34, 0.44) * smoothstep(0.42, 0.85, luma) * wetness * (0.28 + upper * 0.25);
	}

	// Momentary cool lightning rim during storm flash
	if (storm_flash > 0.02) {
		float flash_top = 1.0 - smoothstep(0.05, 0.55, UV.y);
		col += vec3(0.68, 0.82, 1.0) * storm_flash * (0.18 + flash_top * 0.35);
	}

	float alpha = tex.a * modulation.a * env_tint.a;
	if (hull_water_contact) {
		float wave_lap = sin(world_point.x * 0.072 + TIME * 1.35) * 0.85 + cos(world_point.x * 0.14 - TIME * 0.9) * 0.35;
		float depth = world_point.y - water_surface_world_y + wave_lap;
		// Wet dark timber waterline band + soft marine meniscus edge so hull sits IN the ocean
		col *= mix(vec3(1.0), vec3(0.48, 0.64, 0.74), smoothstep(-6.5, 2.2, depth));
		// Delicate broken waterline foam catch right along the water contact meniscus
		float foam_line = exp(-pow((depth + 0.6) / 1.4, 2.0)) * (0.55 + 0.45 * sin(world_point.x * 0.24 + TIME * 2.1));
		col = mix(col, vec3(0.86, 0.94, 0.97) * mix(1.0, 0.46, darkness), foam_line * 0.34);
		alpha *= 1.0 - smoothstep(-0.8, 4.6, depth);
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), alpha);
}
