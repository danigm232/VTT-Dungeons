shader_type canvas_item;
// Boat-Water Integration VFX Shader (Pure 2D, Forward+ & MX350 friendly):
// vfx_mode = 0: Directional hull contact shadow, diagonal-aware waterline foam collar,
//               idle bobbing ripples, bow-wave foam chevron, and nocturnal lantern kiss.
// vfx_mode = 1: Crisp animated dual-arm Kelvin V-wake + aerated turquoise stern churn
//               continuously morphing in perspective across 0..90 deg (outbound & return).

uniform int vfx_mode = 0;
uniform float row_strength : hint_range(0.0, 1.0) = 0.0;
uniform float heading_norm : hint_range(0.0, 1.0) = 0.0;
uniform float facing_sign = 1.0;
uniform float is_reversing : hint_range(0.0, 1.0) = 0.0;
uniform float chop : hint_range(0.0, 1.5) = 0.2;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float light_dir_x : hint_range(-1.0, 1.0) = 0.0;
uniform float reduced_effects : hint_range(0.0, 1.0) = 0.0;
uniform float lantern_warmth : hint_range(0.0, 1.0) = 0.0;
uniform float waterline_shear = 0.0; // Normalized vertical shear across hull length for 11..78 deg diagonal seating!
uniform vec4 water_tint : source_color = vec4(0.14, 0.42, 0.50, 1.0);
uniform vec4 foam_tint : source_color = vec4(0.92, 0.97, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float anim_mul = mix(1.0, 0.18, reduced_effects);
	float t = TIME * anim_mul;
	vec3 foam_col = foam_tint.rgb * mix(vec3(1.0), vec3(0.46, 0.54, 0.68), darkness * 0.74);
	vec3 churn_col = mix(water_tint.rgb * vec3(1.55, 1.85, 1.72), foam_col, 0.46);

	if (vfx_mode == 0) {
		// === MODE 0: DIAGONAL-SHEARED HULL CONTACT SHADOW, LAPPING FOAM COLLAR, BOW WAVE & IDLE RIPPLES ===
		vec2 p_raw = UV * 2.0 - 1.0; // x in [-1, 1], y in [-1, 1]
		float border_fade = smoothstep(0.0, 0.10, UV.x) * (1.0 - smoothstep(0.90, 1.0, UV.x))
			* smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.90, 1.0, UV.y));

		// Shear Y seamlessly along the exact 3D projected stern->bow keel slope so the hull NEVER floats at 11..78 deg!
		vec2 p = vec2(p_raw.x, p_raw.y - p_raw.x * waterline_shear);

		// Directional water shadow beneath the hull keel
		vec2 sh_p = vec2((p.x + light_dir_x * 0.07) * 1.15, (p.y - 0.04) * 2.15);
		float sh_ell = dot(sh_p, sh_p);
		float shadow_a = pow(clamp(1.0 - sh_ell, 0.0, 1.0), 1.65) * mix(0.62, 0.44, darkness);
		vec3 shadow_col = vec3(0.015, 0.065, 0.11);

		// Organic boat waterline footprint
		vec2 hull_p = vec2(p.x * 1.22, p.y * 2.40);
		float d_hull = length(hull_p);

		// Broken organic lapping foam collar hugging the entire stern->bow hull waterline
		float n_lap = noise2(vec2(p.x * 8.0 - t * 0.90 * facing_sign, p.y * 5.0 + t * 0.45));
		float n_fin = noise2(vec2(p.x * 16.5 + t * 1.35, p.y * 10.0 - t * 0.65));
		float wave_wobble = (n_lap - 0.5) * 0.18 + (n_fin - 0.5) * 0.08;
		float collar_dist = abs((d_hull + wave_wobble) - 0.80);
		float collar_band = exp(-pow(collar_dist / (0.12 + chop * 0.04), 2.0));
		float collar_break = smoothstep(0.24, 0.78, n_lap * 0.62 + n_fin * 0.48);
		float collar_a = collar_band * collar_break * (0.40 + row_strength * 0.34 + chop * 0.16);

		// Subtle concentric idle bobbing ripples radiating gently around the hull
		float ripple_r = d_hull - 0.76;
		float ripple_mask = smoothstep(0.0, 0.08, ripple_r) * (1.0 - smoothstep(0.24, 0.68, ripple_r));
		float ripple_wave = pow(0.5 + 0.5 * sin(ripple_r * 26.0 - t * 2.8 + n_lap * 2.2), 3.0);
		float idle_ripple_a = ripple_mask * ripple_wave * mix(0.26, 0.12, row_strength) * (1.0 - reduced_effects * 0.85);

		// Forward cutting bow-wave foam chevron hugging the prow while rowing forward
		float fwd_row = row_strength * (1.0 - is_reversing * 0.82);
		float bow_x = facing_sign * mix(0.68, 0.0, heading_norm);
		float bow_y = mix(0.0, -0.20, heading_norm);
		vec2 bp = p - vec2(bow_x, bow_y);
		float chev_x = mix(bp.x * facing_sign, -bp.y * 1.45, heading_norm);
		float chev_y = mix(bp.y * 2.0, bp.x * 1.25, heading_norm);
		float v_curve = abs(abs(chev_y) - clamp(-chev_x * 0.78 + 0.05, 0.0, 0.56));
		float bow_region = smoothstep(-0.46, 0.04, chev_x) * (1.0 - smoothstep(0.06, 0.24, chev_x));
		float bow_foam = exp(-pow(v_curve / (0.095 + chop * 0.03), 2.0)) * bow_region * (0.58 + 0.42 * n_fin);
		float bow_a = bow_foam * fwd_row * 0.76;

		// Aerated aqua wash + crisp foam crest
		float wash_a = clamp(collar_a * 0.58 + bow_a * 0.56, 0.0, 0.62);
		float white_a = clamp(collar_a * 0.82 + bow_a * 0.96 + idle_ripple_a, 0.0, 0.92);

		// Warm amber lantern glint kissing the foam collar near the bow at night/dusk
		float bow_prox = 1.0 - smoothstep(0.10, 0.65, length(p - vec2(bow_x, bow_y)));
		vec3 lit_foam = mix(foam_col, vec3(1.0, 0.82, 0.48), lantern_warmth * bow_prox * 0.60);

		vec3 out_rgb = shadow_col;
		float out_a = shadow_a;
		out_rgb = mix(out_rgb, churn_col, clamp(wash_a / max(0.001, out_a + wash_a), 0.0, 1.0));
		out_a = max(out_a, wash_a);
		out_rgb = mix(out_rgb, lit_foam, clamp(white_a / max(0.001, out_a + white_a * 0.5), 0.0, 1.0));
		out_a = clamp(max(out_a, white_a), 0.0, 0.92) * border_fade;

		COLOR = vec4(out_rgb, out_a * COLOR.a);
	} else {
		// === MODE 1: CRISP ANIMATED DUAL-ARM KELVIN V-WAKE & AERATED STERN CHURN ===
		float u_lat = facing_sign > 0.0 ? (1.0 - UV.x) : UV.x; // 0 = near stern, 1 = far wake tail
		float v_lat = (UV.y - 0.5) * 2.0 - u_lat * waterline_shear * 0.65;
		float u_dep = UV.y; // 0 = near stern transom, 1 = trailing toward foreground camera
		float v_dep = (UV.x - 0.5) * 2.0;

		float dep_mix = smoothstep(0.45, 0.92, heading_norm);
		float along = mix(u_lat, u_dep, dep_mix);
		float across = mix(v_lat, v_dep, dep_mix);

		float border_fade = smoothstep(0.0, 0.10, UV.x) * (1.0 - smoothstep(0.90, 1.0, UV.x))
			* smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.90, 1.0, UV.y));

		float len_env = smoothstep(0.08, 0.22, along) * pow(clamp(1.0 - along, 0.0, 1.0), 1.05);

		// Kelvin V-arm divergence (two crisp bright sunlit foam ribbons fanning cleanly behind the stern!)
		float spread = mix(0.14, mix(0.68, 0.80, dep_mix), pow(max(0.0, along - 0.06), 0.72));
		float flow_dir = mix(1.0, -0.65, is_reversing);
		float flow = t * (3.0 + chop * 1.2) * flow_dir;

		float turb_a = noise2(vec2(along * 7.2 - flow * 0.68, across * 5.0 + 1.3));
		float turb_b = noise2(vec2(along * 15.5 - flow * 1.20, across * 11.5 - 0.7));
		float turb = turb_a * 0.58 + turb_b * 0.42;

		// Primary outer Kelvin foam arms + delicate secondary inner ripple rails
		float arm_dist = abs(abs(across) - spread + (turb - 0.5) * (0.10 + along * 0.10));
		float arm_width = mix(0.078, 0.16, along);
		float arm_foam = exp(-pow(arm_dist / arm_width, 2.0)) * (0.45 + 0.55 * smoothstep(0.20, 0.74, turb));

		float inner_dist = abs(abs(across) - spread * 0.54 + (turb_b - 0.5) * 0.08);
		float inner_arm = exp(-pow(inner_dist / (arm_width * 0.85), 2.0)) * 0.52 * (0.4 + 0.6 * turb_a);

		// Aerated turquoise V-trough + rhythmic cross-swell churn behind the transom (zero harsh clip edge!)
		float inside_v = 1.0 - smoothstep(spread * 0.82, spread * 1.15, abs(across));
		float cross_rip = 0.5 + 0.5 * sin(along * 28.0 - flow * 1.85 + turb_a * 2.8);
		float center_churn = inside_v * (0.42 + 0.38 * turb_a) * (0.64 + 0.36 * cross_rip);
		float stern_boil = exp(-pow((along - 0.15) / 0.16, 2.0)) * exp(-pow(across / 0.34, 2.0)) * (0.55 + 0.45 * turb_b);

		float aqua_a = clamp((center_churn * 0.56 + stern_boil * 0.48 + arm_foam * 0.42) * len_env, 0.0, 0.74);
		float crest_a = clamp((arm_foam * 0.94 + inner_arm * 0.55 + stern_boil * 0.64 + center_churn * cross_rip * 0.36) * len_env, 0.0, 0.94);

		vec3 wake_rgb = mix(churn_col, foam_col, clamp(crest_a / max(0.001, aqua_a * 0.7 + crest_a * 0.55), 0.0, 1.0));
		float wake_a = clamp(max(aqua_a, crest_a), 0.0, 0.90) * row_strength * border_fade * mix(1.0, 0.62, is_reversing);
		COLOR = vec4(wake_rgb, wake_a * COLOR.a);
	}
}
