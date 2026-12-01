shader_type canvas_item;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.56, 0.62, 1.0);
uniform vec4 deep_color : source_color = vec4(0.07, 0.21, 0.32, 1.0);
uniform vec4 foam_color : source_color = vec4(0.88, 0.95, 0.98, 0.85);
uniform vec4 shimmer_color : source_color = vec4(0.32, 0.92, 0.84, 0.65);
uniform float choppiness : hint_range(0.0, 1.5) = 0.28;
uniform float tide_height : hint_range(0.0, 1.0) = 0.25;
uniform float sun_glint : hint_range(0.0, 1.5) = 0.65;
uniform float pleamar_iridescence : hint_range(0.0, 1.0) = 0.0;
uniform float horizon_sun_x : hint_range(0.0, 1.0) = 0.68;

void fragment() {
	float depth_t = clamp(UV.y, 0.0, 1.0);
	// Pixel-grid snapped UV for clean HD-2D feel
	vec2 px_uv = floor(UV * vec2(380.0, 110.0)) / vec2(380.0, 110.0);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.0, 0.85, depth_t));

	float w1 = sin(px_uv.x * 46.0 + TIME * (1.4 + choppiness * 2.2) + px_uv.y * 12.0);
	float w2 = cos(px_uv.x * 84.0 - TIME * (1.9 + choppiness * 1.8) + px_uv.y * 24.0);
	float crest = w1 * 0.55 + w2 * 0.45;

	float highlight_band = smoothstep(0.55 - choppiness * 0.25, 0.88, crest);
	water = mix(water, shallow_color.rgb * 1.24, highlight_band * 0.48);

	// Specular sun/moon path across water
	float sun_dist = abs(px_uv.x - horizon_sun_x);
	float glitter = step(0.45, crest) * exp(-sun_dist * 9.5) * sun_glint;
	water += vec3(1.0, 0.94, 0.78) * glitter * 0.48;

	// Shoreline / wave foam
	float surf_line = smoothstep(0.84 - tide_height * 0.14, 0.98, depth_t + crest * 0.035);
	float crest_foam = smoothstep(0.78 - choppiness * 0.18, 0.95, crest) * choppiness * 0.42;
	water = mix(water, foam_color.rgb, clamp(surf_line * 0.68 + crest_foam, 0.0, 0.92));

	// Iridescent Pleamar shimmer on cavern approach
	if (pleamar_iridescence > 0.01) {
		float hue_shift = 0.5 + 0.5 * sin(px_uv.x * 30.0 - TIME * 2.1 + px_uv.y * 18.0);
		vec3 irid = mix(shimmer_color.rgb, vec3(0.58, 0.46, 0.96), hue_shift);
		water += irid * pleamar_iridescence * smoothstep(0.15, 0.85, depth_t) * 0.42;
	}

	COLOR = vec4(water, 1.0);
}
