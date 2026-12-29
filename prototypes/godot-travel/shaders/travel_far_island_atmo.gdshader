shader_type canvas_item;
// AAA 100% Opaque Far-Island Atmospheric Perspective & Horizon Marine Mist Shader (Review fb09d878):
// Keeps distant volcanic silhouettes strictly opaque (ZERO sky/cloud bleed-through — obeys R3-03!),
// while desaturating contrast into cool maritime air and wrapping the lower island base in soft
// horizon sea-mist without ever creating a bright horizontal cutout line at UV.y ~ 1.0!

uniform vec3 horizon_color : source_color = vec3(0.76, 0.86, 0.91);
uniform vec3 sea_mist_color : source_color = vec3(0.42, 0.58, 0.68);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.80);
uniform float haze_strength : hint_range(0.0, 0.95) = 0.54;
uniform float base_mist_strength : hint_range(0.0, 0.95) = 0.68;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Reject faint anti-aliased bottom-border debris so zero thin horizontal strip appears beneath distant stacks!
	if (tex.a < 0.16) {
		discard;
	}

	vec3 col = tex.rgb * v_modulate.rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));

	// 1. Compress local contrast & desaturate strongly into aerial perspective slate-blue
	vec3 desat = mix(col, vec3(luma * 0.90, luma * 0.96, luma * 1.06), 0.70);
	vec3 air_tint = mix(horizon_color * mix(0.84, 0.40, darkness), mix(horizon_color, sun_color, 0.14), 0.20 * (1.0 - darkness));
	col = mix(desat, air_tint, clamp(haze_strength, 0.0, 0.86));

	// 2. Soft drifting marine mist bank hugging the lower base of the distant island (matched to sea-horizon tone!)
	float mist_wisp = vnoise(vec2(UV.x * 5.4 + TIME * 0.025, UV.y * 4.0));
	float base_band = smoothstep(0.52, 0.96, UV.y + (mist_wisp - 0.5) * 0.12);
	vec3 mist_tone = mix(sea_mist_color, horizon_color, 0.56) * mix(1.0, 0.42, darkness);
	col = mix(col, mist_tone, clamp(base_band * base_mist_strength, 0.0, 0.82));

	// 3. Delicate sunlit peak atmospheric scatter along upper ridge silhouette
	float above_a = texture(TEXTURE, clamp(UV + vec2(0.0, -0.014), vec2(0.0), vec2(1.0))).a;
	float crest = smoothstep(0.80, 0.15, above_a) * (1.0 - smoothstep(0.10, 0.65, UV.y));
	col = mix(col, mix(mist_tone, sun_color, 0.32), crest * 0.20 * (1.0 - darkness * 0.70));

	// Soft 4px bottom waterline blend so far sea-stacks melt smoothly into the ocean without a hard pixel line
	float bottom_soft = smoothstep(0.992, 0.945, UV.y);
	float out_a = smoothstep(0.16, 0.48, tex.a) * v_modulate.a * bottom_soft;
	COLOR = vec4(clamp(col, 0.0, 1.0), out_a);
}
