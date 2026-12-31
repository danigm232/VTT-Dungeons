shader_type canvas_item;
// V3/V4 Cinematic Actor & Rowboat Integration Shader:
// Ground-foot AO, directional solar/lunar side shading, contextual rim light, under-canopy shade,
// wetness timber & armor sheen, calibrated localized bow-lantern glow (`bow_light_radius`),
// dynamic waterline patina + animated meniscus foam + nocturnal readability.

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
uniform float bow_light_radius = 0.70;
uniform bool vessel_sprite = false;
uniform bool hull_water_contact = false;
uniform float water_surface_world_y = 0.0;
uniform float waterline_slope = 0.0;
uniform float hull_center_world_x = 0.0;
uniform bool clip_to_hull_keel = false;

uniform vec4 actor_rect = vec4(0.0);
varying vec2 actor_uv;
varying vec4 sprite_modulate;
varying vec2 world_point;

void vertex() {
	sprite_modulate = COLOR;
	actor_uv = actor_rect.z > 0.0 ? (VERTEX - actor_rect.xy) / actor_rect.zw : UV;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Height of the near gunwale in the 360 x 114 V3 hull. The rear hull keeps the same drawing.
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
	// Recover fine eyes and seams after filtering. Keep transparent edges untouched.
	if (actor_rect.z > 0.0 && tex.a > 0.8) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 nearby = (texture(TEXTURE, UV + vec2(px.x, 0.0)) + texture(TEXTURE, UV - vec2(px.x, 0.0))
			+ texture(TEXTURE, UV + vec2(0.0, px.y)) + texture(TEXTURE, UV - vec2(0.0, px.y))) * 0.25;
		tex.rgb = clamp(tex.rgb + (tex.rgb - nearby.rgb) * smoothstep(0.75, 1.0, nearby.a) * 0.46, 0.0, 1.0);
	}
	// COLOR in fragment already contains tex. Use vertex tint to sample the hero only once.
	vec4 modulation = (vessel_sprite || actor_rect.z > 0.0) ? sprite_modulate : COLOR;
	vec3 col = tex.rgb * modulation.rgb * env_tint.rgb;
	float tex_luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));

	// Subtle ground-foot / lower-hull ambient occlusion
	float foot_ao = smoothstep(0.72, 0.99, actor_uv.y);
	col *= mix(1.0, 0.76, foot_ao * 0.50);

	// Directional key light shading across sprite silhouette (left at dawn, overhead at noon, right at sunset)
	float side_grad = (actor_uv.x - 0.5) * 2.0 * light_dir_x;
	float key_shade = clamp(1.0 + side_grad * 0.15 * (1.0 - darkness * 0.42), 0.83, 1.15);
	col *= key_shade;

	// Dappled shade occlusion when walking under dense pine canopies or basalt overhangs
	if (shade_factor > 0.01) {
		vec3 cool_shade = col * vec3(0.68, 0.74, 0.84);
		col = mix(col, cool_shade, shade_factor * (1.0 - darkness * 0.65));
	}

	// True nocturnal readability palette (deep cool lunar blue shadows, zero washed-out daytime look)
	vec3 night_floor = col * vec3(0.40, 0.49, 0.70);
	col = mix(col, night_floor, darkness * 0.65);
	if (actor_rect.z > 0.0) {
		// Avoid multiplying two night tints on faces and travelling clothes.
		vec3 moon = vec3(0.29, 0.35, 0.48) * darkness * (1.0 - shade_factor * 0.14);
		col = max(col, tex.rgb * sprite_modulate.rgb * moon);
	}

	// Contextual directional rim light ONLY when sun backlight, moonlight, or storm flash justifies it!
	float effective_rim = rim_strength * (1.0 - shade_factor * 0.75);
	if (effective_rim > 0.02) {
		vec2 px = TEXTURE_PIXEL_SIZE * 1.6;
		vec2 sample_dir = normalize(vec2(light_dir_x * 0.85, -0.55));
		float edge_a = texture(TEXTURE, clamp(UV + sample_dir * px, vec2(0.0), vec2(1.0))).a;
		float edge_mask = clamp((tex.a - edge_a) * 1.8, 0.0, 1.0) * (1.0 - smoothstep(0.58, 0.95, actor_uv.y));
		float top_catch = (1.0 - smoothstep(0.04, 0.34, actor_uv.y)) * 0.35;
		col += rim_color.rgb * (edge_mask * 0.64 + top_catch * 0.30) * effective_rim;
	}

	// Warm localized bounce from party torch, trail lanterns, or boat bow lantern on crew
	float warm_total = clamp(torch_boost * 0.72 + local_warm_light * 0.62, 0.0, 0.75);
	if (warm_total > 0.02) {
		float center_glow = 1.0 - clamp(length((actor_uv - vec2(0.5, 0.46)) * vec2(1.15, 1.0)) * 1.25, 0.0, 1.0);
		vec3 warm_bounce = mix(vec3(1.0, 0.62, 0.24), vec3(1.0, 0.80, 0.44), center_glow);
		col = mix(col, tex.rgb * vec3(1.08, 0.88, 0.66), warm_total * center_glow * darkness * 0.48);
		col += warm_bounce * (0.09 + center_glow * 0.17) * warm_total;
	}

	// Localized warm bow-lantern illumination across bow planks, grain ribs & davit (calibrated radius so stern stays cool!)
	if (bow_light_strength > 0.01) {
		float radius = max(0.16, bow_light_radius);
		float distance_to_lamp = length((UV - bow_light_uv) * vec2(1.0, 0.44));
		float falloff = pow(1.0 - smoothstep(0.04, radius, distance_to_lamp), 1.25);
		float grain_catch = smoothstep(0.16, 0.62, tex_luma);
		vec3 warmed_wood = tex.rgb * vec3(1.58, 1.03, 0.58) + vec3(0.125, 0.056, 0.016) * (0.65 + 0.55 * grain_catch);
		col = mix(col, warmed_wood, falloff * bow_light_strength * 0.80);
	}

	// Wet rain / sea-spray specular glint on oak gunwales, clinker lips, armor & cloaks
	if (wetness > 0.02) {
		float upper = 1.0 - smoothstep(0.10, 0.68, actor_uv.y);
		float wet_dark = vessel_sprite ? 0.34 : 0.45;
		col *= mix(1.0, 0.88, wetness * wet_dark);
		vec3 spec_tint = mix(vec3(0.32, 0.40, 0.50), vec3(0.45, 0.52, 0.62), 1.0 - darkness);
		col += spec_tint * smoothstep(0.36, 0.82, tex_luma) * wetness * (0.28 + upper * 0.30);
	}

	// Momentary cool lightning rim during storm flash
	if (storm_flash > 0.02) {
		float flash_top = 1.0 - smoothstep(0.05, 0.55, actor_uv.y);
		col += vec3(0.68, 0.82, 1.0) * storm_flash * (0.18 + flash_top * 0.35);
	}

	float alpha = tex.a * modulation.a * env_tint.a;
	float local_water_y = water_surface_world_y + (world_point.x - hull_center_world_x) * waterline_slope;
	if (clip_to_hull_keel && world_point.y > local_water_y - 3.5) {
		discard;
	}
	if (hull_water_contact) {
		float wave_lap = sin(world_point.x * 0.075 + TIME * 1.45) * 0.92 + cos(world_point.x * 0.16 - TIME * 1.05) * 0.42;
		float depth = world_point.y - local_water_y + wave_lap;
		// Wet salt-soaked dark timber band climbing ~8px above the lapping sea + satin wet specular sheen
		float wet_band = smoothstep(-8.5, 1.8, depth);
		col *= mix(vec3(1.0), vec3(0.44, 0.60, 0.70), wet_band);
		float satin_sheen = exp(-pow((depth + 3.8) / 2.6, 2.0)) * smoothstep(0.24, 0.68, tex_luma);
		col += mix(vec3(0.20, 0.28, 0.34), vec3(0.32, 0.22, 0.10), bow_light_strength * 0.5) * satin_sheen * (0.45 + wetness * 0.35);
		// Delicate animated broken waterline foam meniscus right where sea meets oak hull
		float foam_wave = 0.52 + 0.48 * sin(world_point.x * 0.26 + TIME * 2.2) * cos(world_point.x * 0.11 - TIME * 1.4);
		float foam_line = exp(-pow((depth + 0.5) / 1.45, 2.0)) * foam_wave;
		vec3 meniscus_col = mix(vec3(0.88, 0.96, 0.99), vec3(0.42, 0.50, 0.64), darkness * 0.68);
		col = mix(col, meniscus_col, foam_line * 0.46);
		alpha *= 1.0 - smoothstep(-0.7, 4.4, depth);
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), alpha);
}
