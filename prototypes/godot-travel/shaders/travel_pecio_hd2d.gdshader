shader_type canvas_item;
// AAA Monumental Pecio, Ancient Dragon Bones & Sculpted Volcanic Reefs HD-2D Shader:
// Preserves 100% of real 3D PBR lighting, cast shadows, sculpted facets, dark skull cavities & bone striations!
//   layer_role = 0 : Volcanic Reefs & R1.3 Sculpted Sea-Stack Islets (crisp sunlit slate bevels + wet brine sheen + animated surf lap)
//   layer_role = 1 : Compass Rose Galleon Hull (weathered oak grain contrast, brine waterline darkening, mast/deck rim)
//   layer_role = 2 : Ancient Dragon Skull, Fangs, Horns & Ribs (crisp calcified ivory highlights, deep cool orbital/underside shadows, wet algae base)

uniform int layer_role = 0;
uniform vec3 horizon_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float haze_strength : hint_range(0.0, 0.65) = 0.08;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.26;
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
	float above_a = texture(TEXTURE, clamp(UV + vec2(0.0, -0.007), vec2(0.0), vec2(1.0))).a;
	float left_a = texture(TEXTURE, clamp(UV + vec2(-0.004, -0.004), vec2(0.0), vec2(1.0))).a;
	float top_rim = clamp(smoothstep(0.85, 0.15, min(above_a, left_a)) * (1.0 - smoothstep(waterline_uv - 0.06, waterline_uv + 0.02, UV.y)), 0.0, 1.0);
	float wet_base = smoothstep(waterline_uv - 0.11, waterline_uv + 0.02, UV.y);

	if (layer_role == 0) {
		// VOLCANIC REEFS & R1.3 3D SEA-STACKS (Review 20d0b1ba):
		// Razor-sharp unsharp detail + crisp eroded rock micro-cracks matching the illustrated clarity of the rowboat!
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 nl = texture(TEXTURE, UV + vec2(-px.x, 0.0));
		vec4 nr = texture(TEXTURE, UV + vec2( px.x, 0.0));
		vec4 nu = texture(TEXTURE, UV + vec2( 0.0, -px.y));
		vec4 nd = texture(TEXTURE, UV + vec2( 0.0,  px.y));
		float n_ok = smoothstep(0.35, 0.85, min(min(nl.a, nr.a), min(nu.a, nd.a)));
		vec3 sharp_c = col + (col - (nl.rgb + nr.rgb + nu.rgb + nd.rgb) * 0.25) * (0.42 * n_ok);
		col = clamp(sharp_c, 0.0, 1.0);

		float n_fine = vnoise(UV * vec2(165.0, 88.0));
		float n_crack = vnoise(UV * vec2(74.0, 38.0));
		float micro_fissure = (1.0 - smoothstep(0.0, 0.12, abs(n_crack - 0.5) * 2.0)) * smoothstep(0.30, 0.72, n_fine) * 0.22;
		// Subtle cool-indigo lift in deep shadow facets + crisp warm mineral sheen on sunlit 3D rock planes
		float deep_sh = 1.0 - smoothstep(0.04, 0.22, luma);
		float lit_face = smoothstep(0.34, 0.74, luma);
		col = mix(col, vec3(0.10, 0.16, 0.23), deep_sh * 0.24);
		col *= mix(0.92, 1.08, n_fine) * (1.0 - micro_fissure);
		col += mix(vec3(0.34, 0.42, 0.50), sun_color, 0.36) * lit_face * (1.0 - darkness * 0.55) * 0.07;
		// Glossy dark brine splash band + crisp sunlit surf lick along wet rock foot
		float splash_wave = sin(UV.x * 42.0 + TIME * 2.1 + n_fine * 3.0) * 0.014;
		float live_wet = smoothstep(waterline_uv - 0.13 + splash_wave, waterline_uv + 0.01, UV.y);
		col *= mix(1.0, 0.56, live_wet);
		float surf_lick = smoothstep(0.018, 0.004, abs(UV.y - (waterline_uv - 0.014 + splash_wave))) * smoothstep(0.40, 0.72, vnoise(vec2(UV.x * 42.0 + TIME * 0.9, UV.y * 32.0))) * (1.0 - darkness * 0.48);
		col = mix(col, vec3(0.90, 0.96, 0.99), clamp(surf_lick * 0.64, 0.0, 0.64));
		col = clamp(col + sun_color * top_rim * rim_strength * mix(0.40, 0.18, darkness), vec3(0.0), vec3(1.0));
	} else if (layer_role == 1) {
		// COMPASS ROSE HULL: Crisp weathered oakplank contrast + brine waterline + mast/deck rim
		float grain = vnoise(UV * vec2(140.0, 80.0));
		float plank = sin(UV.y * 185.0 + grain * 2.4) * 0.5 + 0.5;
		col = mix(vec3(luma), col, 1.10);
		col *= mix(0.95, 1.06, plank * 0.6 + grain * 0.4);
		float shadow_lift = (1.0 - smoothstep(0.05, 0.24, luma)) * (1.0 - darkness * 0.5);
		col = mix(col, vec3(0.16, 0.21, 0.26), shadow_lift * 0.24);
		col *= mix(1.0, 0.68, wet_base);
		col = clamp(col + sun_color * top_rim * rim_strength * mix(0.34, 0.18, darkness), vec3(0.0), vec3(1.0));
	} else {
		// ANCIENT DRAGON SKULL, FANGS, HORNS & RIBS: Preserve 100% of real 3D bone sculpting, dark cavities & lighting!
		float micro_grain = vnoise(UV * vec2(160.0, 76.0));
		// Keep dark eye/nasal/palate sockets genuinely deep & crisp (do NOT wash them out with grey!)
		float is_cavity = 1.0 - smoothstep(0.06, 0.18, luma);
		float lit_crown = smoothstep(0.42, 0.84, luma);
		float mid_shadow = smoothstep(0.14, 0.36, luma) * (1.0 - smoothstep(0.36, 0.58, luma));
		// Warm sunlit calcified ivory crown sheen + subtle cool marine bounce in anatomical mid-shadows
		col *= mix(0.96, 1.04, micro_grain);
		col = mix(col, mix(col, vec3(0.92, 0.88, 0.78), 0.18), lit_crown * (1.0 - darkness * 0.45));
		col = mix(col, col * vec3(0.86, 0.92, 1.02), mid_shadow * 0.28);
		col = mix(col, vec3(0.05, 0.08, 0.11), is_cavity * 0.40);
		// Wet tidal kelp/brine patina strictly at sea-level rib bases
		col = mix(col, col * vec3(0.46, 0.56, 0.54), wet_base * 0.58);
		col = clamp(col + sun_color * top_rim * rim_strength * mix(0.44, 0.22, darkness), vec3(0.0), vec3(1.0));
	}

	// Unified northern sea atmospheric haze (100% opaque — never washes out alpha!)
	float hz = clamp(haze_strength * (layer_role == 0 ? 0.72 : 0.52) * (1.0 - darkness * 0.28), 0.0, 0.36);
	col = mix(col, mix(vec3(0.28, 0.39, 0.49), horizon_color, 0.62), hz);

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a) * v_modulate;
}
