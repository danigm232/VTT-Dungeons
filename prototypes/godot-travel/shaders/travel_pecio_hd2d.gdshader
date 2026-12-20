shader_type canvas_item;
// EXP01-R3 AAA 500m Pass — Monumental Pecio & Ancient Dragon Bones HD-2D Shader:
//   layer_role = 0 : Volcanic Reefs (lifts crushed black shadows into sculpted wet slate-blue basalt facets + rim)
//   layer_role = 1 : Compass Rose Galleon Hull (weathered oak grain contrast, brine waterline darkening, mast/deck rim)
//   layer_role = 2 : Ancient Dragon Skull & Ribs (calcified ivory crown highlights, cool slate sockets, tidal algae base)

uniform int layer_role = 0;
uniform vec3 horizon_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float haze_strength : hint_range(0.0, 0.65) = 0.09;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float waterline_uv : hint_range(0.50, 1.0) = 0.89;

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
	if (tex.a < 0.02) {
		discard;
	}

	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float above_a = texture(TEXTURE, clamp(UV + vec2(0.0, -0.008), vec2(0.0), vec2(1.0))).a;
	float left_a = texture(TEXTURE, clamp(UV + vec2(-0.004, -0.004), vec2(0.0), vec2(1.0))).a;
	float top_rim = clamp(smoothstep(0.85, 0.15, min(above_a, left_a)) * (1.0 - smoothstep(waterline_uv - 0.06, waterline_uv + 0.02, UV.y)), 0.0, 1.0);
	float wet_base = smoothstep(waterline_uv - 0.10, waterline_uv + 0.02, UV.y);

	if (layer_role == 0) {
		// VOLCANIC REEFS: Rescue crushed black basalt into sculpted wet slate-blue facets
		float n1 = vnoise(UV * vec2(84.0, 32.0));
		float n2 = vnoise(UV * vec2(180.0, 72.0));
		float strata = sin(UV.y * 92.0 + n1 * 4.5 + UV.x * 16.0) * 0.5 + 0.5;
		float facet = smoothstep(0.22, 0.78, n1 * 0.45 + n2 * 0.30 + strata * 0.25);
		float lift = clamp(smoothstep(0.0, 0.36, luma) * 0.52 + facet * 0.48, 0.0, 1.0);
		vec3 slate_basalt = mix(vec3(0.11, 0.16, 0.22), vec3(0.35, 0.43, 0.51), lift);
		col = mix(col, slate_basalt, 0.74);
		// Wet sea-sheen on upper rock facets
		float sheen = smoothstep(0.62, 0.92, facet) * (1.0 - wet_base * 0.4) * (1.0 - darkness * 0.55);
		col += mix(vec3(0.32, 0.44, 0.54), sun_color, 0.35) * sheen * 0.14;
		col *= mix(1.0, 0.62, wet_base);
		col = clamp(col + sun_color * top_rim * rim_strength * mix(0.34, 0.18, darkness), vec3(0.0), vec3(1.0));
	} else if (layer_role == 1) {
		// COMPASS ROSE HULL: Crisp weathered oakplank contrast + brine waterline + mast/deck rim
		float grain = vnoise(UV * vec2(140.0, 80.0));
		float plank = sin(UV.y * 185.0 + grain * 2.4) * 0.5 + 0.5;
		col = mix(vec3(luma), col, 1.10);
		col *= mix(0.95, 1.06, plank * 0.6 + grain * 0.4);
		// Subtle cool shadow lift in deepest hull recesses so deck planking stays legible
		float shadow_lift = (1.0 - smoothstep(0.05, 0.24, luma)) * (1.0 - darkness * 0.5);
		col = mix(col, vec3(0.16, 0.21, 0.26), shadow_lift * 0.24);
		col *= mix(1.0, 0.68, wet_base);
		col = clamp(col + sun_color * top_rim * rim_strength * mix(0.34, 0.18, darkness), vec3(0.0), vec3(1.0));
	} else {
		// ANCIENT DRAGON SKULL & RIBS: Unified calcified ivory + cool slate recesses + tidal algae base
		// Neutralizes warm yellow cast on approach bones so ALL Clyssavar bones share one ancient bleached ivory palette!
		float bone_tooth = vnoise(UV * vec2(110.0, 52.0));
		vec3 bleached_neutral = vec3(luma) * vec3(0.96, 0.94, 0.87);
		col = mix(col, bleached_neutral, 0.44);
		float crown_w = smoothstep(0.30, 0.74, luma);
		float recess_w = 1.0 - smoothstep(0.12, 0.42, luma);
		vec3 warm_ivory = mix(vec3(0.84, 0.81, 0.72), vec3(0.95, 0.92, 0.84), bone_tooth);
		vec3 cool_socket = vec3(0.18, 0.27, 0.34);
		col = mix(col, warm_ivory, crown_w * 0.34);
		col = mix(col, cool_socket, recess_w * 0.34);
		// Wet tidal kelp/brine patina at sea-level rib bases
		col = mix(col, col * vec3(0.46, 0.56, 0.52), wet_base * 0.68);
		col = clamp(col + sun_color * top_rim * rim_strength * mix(0.38, 0.20, darkness), vec3(0.0), vec3(1.0));
	}

	// Unified northern sea atmospheric haze (100% opaque — never washes out alpha!)
	float hz = clamp(haze_strength * (layer_role == 0 ? 0.85 : 0.62) * (1.0 - darkness * 0.28), 0.0, 0.42);
	col = mix(col, mix(vec3(0.28, 0.39, 0.49), horizon_color, 0.62), hz);

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a) * v_modulate;
}
