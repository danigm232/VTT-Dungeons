shader_type canvas_item;
// EXP01-R3 Continuous Coastal Strip Shader (100% OPAQUE — ZERO edge-hiding fades or alpha blends!)
// Renders Stormwreck Isle's continuous volcanic basalt cliffs, pine-moss upper slopes,
// small intermediate coves, wet tidal rockline, and crisp HD-2D painterly lighting/ink.
//
// Vertex attribute contract (set by TravelCoastalStrip):
//   UV.x = world_x (pixels)
//   UV.y = normalized height from waterline (0.0 = shoreline, 1.0 = ridge crest)
//   COLOR.r = slope / shading variation (0..1)
//   COLOR.g = cove sand/pebble beach mask (0 = basalt cliff, 1 = natural coastal cove)
//   COLOR.b = back-ridge atmospheric layer flag (0.0 = foreground coastal cliff, 1.0 = secondary back ridge)

uniform sampler2D tex_basalt : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 basalt_dark : source_color = vec4(0.14, 0.17, 0.19, 1.0);
uniform vec4 basalt_mid  : source_color = vec4(0.24, 0.28, 0.30, 1.0);
uniform vec4 basalt_lit  : source_color = vec4(0.36, 0.40, 0.42, 1.0);
uniform vec4 moss_dark   : source_color = vec4(0.14, 0.23, 0.14, 1.0);
uniform vec4 moss_lit    : source_color = vec4(0.27, 0.38, 0.22, 1.0);
uniform vec4 cove_sand   : source_color = vec4(0.60, 0.52, 0.37, 1.0);
uniform vec4 foam_color  : source_color = vec4(0.88, 0.94, 0.96, 1.0);
uniform float ridge_tint_mix : hint_range(0.0, 0.6) = 0.0;
uniform vec4 ridge_haze_color : source_color = vec4(0.32, 0.41, 0.48, 1.0);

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

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.54;
	for (int k = 0; k < 3; k++) {
		s += vnoise(p) * a;
		p = p * vec2(2.05, 1.95) + vec2(7.3, 13.1);
		a *= 0.48;
	}
	return s;
}

void fragment() {
	float wx = UV.x;
	float vy = clamp(UV.y, 0.0, 1.0);
	float slope_v = COLOR.r;
	float cove_m = COLOR.g;
	float is_back = COLOR.b;

	// World-space rock texture sampling (zero tile borders along the entire 5000px coastline!)
	vec2 rock_uv = vec2(wx * 0.0024, (1.0 - vy) * 0.88);
	vec3 tex_col = texture(tex_basalt, rock_uv).rgb;
	float tex_luma = dot(tex_col, vec3(0.299, 0.587, 0.114));

	// Angular volcanic basalt columnar fractures & horizontal coastal erosion ledges
	float n_macro = fbm(vec2(wx * 0.0085, vy * 3.8));
	float n_col = vnoise(vec2(wx * 0.048 + n_macro * 1.4, vy * 2.2));
	float strata = sin(vy * 22.0 + n_macro * 5.6 + wx * 0.012) * 0.5 + 0.5;
	float facet = smoothstep(0.25, 0.78, n_col * 0.55 + strata * 0.45);

	// Base Stormwreck dark volcanic cliff matching Retiro 3D & Campamento Playa 3D exactly
	vec3 rock = mix(basalt_dark.rgb, basalt_mid.rgb, facet * 0.78 + tex_luma * 0.35);
	// Directional sunlit cliff facets (front-left 3/4 matching 3D capture light!)
	float sun_face = clamp(slope_v * 0.72 + facet * 0.42 - (1.0 - vy) * 0.18, 0.0, 1.0);
	rock = mix(rock, basalt_lit.rgb, smoothstep(0.45, 0.92, sun_face) * 0.55);

	// Upper Stormwreck coastal moss & grassy slope cap (irregular organic drip over cliff rim)
	float moss_line = 0.58 + (n_macro - 0.5) * 0.24 - cove_m * 0.18;
	float moss_w = smoothstep(moss_line - 0.10, moss_line + 0.14, vy);
	vec3 moss = mix(moss_dark.rgb, moss_lit.rgb, clamp(n_macro * 0.65 + slope_v * 0.45, 0.0, 1.0));
	// Subtle heather/pine-needle variation on upper slope
	float moss_grain = vnoise(vec2(wx * 0.08, vy * 18.0));
	moss *= mix(0.88, 1.10, moss_grain);

	vec3 col = mix(rock, moss, moss_w * (1.0 - is_back * 0.18));

	// Natural small intermediate coves: golden-ochre wet sand & coastal pebbles at the shoreline!
	float cove_band = cove_m * (1.0 - smoothstep(0.18, 0.52, vy));
	if (cove_band > 0.01) {
		vec3 sand = cove_sand.rgb * mix(0.82, 1.08, n_macro);
		col = mix(col, sand, clamp(cove_band * 0.92, 0.0, 0.92));
	}

	// Wet dark brine splash band at immediate waterline (vy 0.0..0.14)
	float wet_band = 1.0 - smoothstep(0.0, 0.15, vy);
	col *= mix(1.0, 0.56, wet_band);

	// Animated crisp coastal surf line strictly along shoreline (vy 0.0..0.055)
	float surf_wave = 0.5 + 0.5 * sin(wx * 0.065 + TIME * 1.6 + n_macro * 4.0);
	float surf_mask = (1.0 - smoothstep(0.0, 0.042 + surf_wave * 0.022, vy)) * (1.0 - is_back);
	col = mix(col, foam_color.rgb, surf_mask * (0.48 + cove_m * 0.36));

	// Subtle HD-2D painterly crease darkening & crisp 1.5px silhouette outline along ridge crest
	float crease = smoothstep(0.68, 0.94, abs(strata - 0.5) * 2.0 * (1.0 - moss_w * 0.6));
	col = mix(col, vec3(0.07, 0.09, 0.11), crease * 0.24);
	float top_ink = smoothstep(0.965, 1.0, vy);
	col = mix(col, vec3(0.08, 0.10, 0.11), top_ink * 0.55);

	// Secondary back coastal ridge: cool atmospheric depth tint ONLY (100% OPAQUE!)
	float back_mix = clamp(is_back * 0.42 + ridge_tint_mix, 0.0, 0.62);
	col = mix(col, ridge_haze_color.rgb, back_mix);

	// STRICTLY OPAQUE TERRAIN (ALPHA = 1.0 ALWAYS — ZERO translucent fades!)
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
