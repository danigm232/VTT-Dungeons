shader_type canvas_item;
// Dynamic Coastal Tidal Walkway Shader for P2.4 (Pleamar B1 Low-Tide Causeway).
// Smoothly transitions the natural basalt stepping causeway from dry/damp exposed rock (tide=0.0)
// through rising surf wash & foaming puddles (tide=0.5) to convincingly submerged beneath
// animated turquoise ocean water, ripples & breaking white surf foam (tide=1.0).

uniform float tide_height : hint_range(0.0, 1.0) = 0.12;
uniform float choppiness : hint_range(0.0, 1.5) = 0.35;
uniform vec4 water_shallow_color : source_color = vec4(0.16, 0.58, 0.62, 1.0);
uniform vec4 water_deep_color : source_color = vec4(0.08, 0.30, 0.42, 1.0);
uniform vec4 foam_color : source_color = vec4(0.90, 0.96, 0.98, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.75, 0.88, 0.94, 1.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		discard;
	}

	float t = TIME * (1.25 + choppiness * 0.95);
	// Waterline climbs upward across the causeway UV.y (1.0 = bottom base, 0.0 = top stone crest)
	float wave_undul = sin(UV.x * 16.0 - t * 2.1) * 0.035
		+ sin(UV.x * 31.0 + t * 1.45) * 0.018
		+ (vnoise(vec2(UV.x * 12.0 - t * 0.6, UV.y * 6.0)) - 0.5) * 0.05;
	// At tide_height=0.0 water stays below y=0.86; at tide_height=1.0 water covers up to y=0.04!
	float water_y = mix(0.88, 0.04, clamp(tide_height, 0.0, 1.0)) + wave_undul * (0.6 + choppiness * 0.7);
	float depth = clamp((UV.y - water_y) / 0.34, 0.0, 1.0);
	float wet_band = smoothstep(water_y - 0.16, water_y + 0.02, UV.y);

	vec3 col = tex.rgb;
	// 1) Wet darkened basalt above waterline (capillary spray & damp sheen)
	col = mix(col, col * vec3(0.68, 0.74, 0.78), wet_band * 0.55);

	// 2) Submerged turquoise-teal water refraction, caustics & color attenuation
	if (depth > 0.001) {
		float ripple = vnoise(vec2(UV.x * 24.0 - t * 1.4, UV.y * 12.0 + t * 0.5));
		float caustic = smoothstep(0.54, 0.84, ripple) * (1.0 - depth * 0.35) * (1.0 - darkness * 0.60);
		vec3 w_col = mix(water_shallow_color.rgb * 1.25, water_deep_color.rgb * 1.15, clamp(depth * 0.95, 0.0, 1.0));
		// Refracted stone shows dimly through bright turquoise coastal surf wash!
		vec3 submerged = mix(col * vec3(0.42, 0.78, 0.86), w_col, clamp(0.45 + depth * 0.45, 0.0, 0.90));
		submerged += sky_reflect_color.rgb * (0.14 + caustic * 0.34) * (1.0 - darkness * 0.5);
		col = mix(col, submerged, smoothstep(0.0, 0.14, depth));
	}

	// 3) Breaking white surf foam ribbon right along the moving tide line + turbulent crests across flooded stones
	float foam_dist = abs(UV.y - water_y);
	float foam_noise = vnoise(vec2(UV.x * 24.0 + t * 1.6, UV.y * 14.0 - t * 0.7));
	float foam_band = smoothstep(0.14, 0.0, foam_dist) * smoothstep(0.28, 0.62, foam_noise + choppiness * 0.25);
	float surf_lines = smoothstep(0.56, 0.84, sin(UV.y * 22.0 + foam_noise * 4.5 - t * 2.4) * 0.5 + 0.5) * depth * 0.68;
	float wash = smoothstep(0.60, 0.86, vnoise(vec2(UV.x * 16.0 - t * 1.9, UV.y * 9.0))) * depth * (0.42 + choppiness * 0.38);
	float foam_mask = clamp((foam_band * 0.96 + surf_lines + wash) * (0.35 + tide_height * 0.95), 0.0, 0.95);
	vec3 lit_foam = mix(foam_color.rgb * 1.06, foam_color.rgb * vec3(0.45, 0.58, 0.76), darkness * 0.75);
	col = mix(col, lit_foam, foam_mask);

	// Brief storm lightning highlight on wet foam
	col += vec3(0.24, 0.28, 0.36) * storm_flash * (0.4 + wet_band * 0.6);

	COLOR = vec4(col, tex.a) * COLOR;
}
