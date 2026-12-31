shader_type canvas_item;
// AAA Boat-Water Grounding & Fine Wake VFX Shader (Review 10832408 — Pure 2D, 60 FPS MX350):
// vfx_mode = 0: Deep dark contact-occlusion shadow hugging the keel waterline, crisp organic foam meniscus,
//               delicate broken idle ripples, fine stern drift bubbles, bow-wave foam chevron & lantern glint.
// vfx_mode = 1: Crisp, fine, lacy Kelvin V-wake foam filaments & sparkling aerated stern bubbles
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
uniform float waterline_shear = 0.0;
uniform vec4 water_tint : source_color = vec4(0.14, 0.42, 0.50, 1.0);
uniform vec4 foam_tint : source_color = vec4(0.92, 0.97, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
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
	vec3 churn_col = mix(water_tint.rgb * vec3(1.42, 1.78, 1.70), foam_col, 0.42);

	if (vfx_mode == 0) {
		// === MODE 0: DEEP HULL CONTACT AO SHADOW, CRISP LAPPING MENISCUS, BOW WAVE & DELICATE RIPPLES ===
		vec2 p_raw = UV * 2.0 - 1.0;
		float border_fade = smoothstep(0.0, 0.09, UV.x) * (1.0 - smoothstep(0.91, 1.0, UV.x))
			* smoothstep(0.0, 0.09, UV.y) * (1.0 - smoothstep(0.91, 1.0, UV.y));

		vec2 p = vec2(p_raw.x, p_raw.y - p_raw.x * waterline_shear);

		// 1. Deep, tight ambient-occlusion contact shadow hugging the submerged hull belly (true grounding!)
		vec2 core_p = vec2((p.x + light_dir_x * 0.04) * 1.24, (p.y + 0.04) * 3.10);
		float core_ao = pow(clamp(1.0 - dot(core_p, core_p), 0.0, 1.0), 1.35) * mix(0.88, 0.62, darkness);
		// Secondary softer cast-shadow apron extending slightly beneath the keel into deep water
		vec2 soft_p = vec2((p.x + light_dir_x * 0.09) * 1.08, (p.y - 0.10) * 1.92);
		float soft_ao = pow(clamp(1.0 - dot(soft_p, soft_p), 0.0, 1.0), 1.75) * mix(0.54, 0.36, darkness);
		float shadow_a = clamp(max(core_ao, soft_ao), 0.0, 0.90);
		vec3 shadow_col = mix(vec3(0.008, 0.032, 0.056), vec3(0.015, 0.052, 0.088), clamp((soft_ao - core_ao * 0.6), 0.0, 1.0));

		// 2. Organic waterline footprint hugging the exact curved keel
		vec2 hull_p = vec2(p.x * 1.24, p.y * 2.52);
		float d_hull = length(hull_p);

		float n_lap = noise2(vec2(p.x * 10.5 - t * 0.95 * facing_sign, p.y * 6.5 + t * 0.45));
		float n_fin = noise2(vec2(p.x * 22.0 + t * 1.45, p.y * 14.0 - t * 0.72));
		float wave_wobble = (n_lap - 0.5) * 0.15 + (n_fin - 0.5) * 0.07;
		// Tight, crisp sunlit foam meniscus hugging the planks (thin & sharp, not thick blurry rings!)
		float collar_dist = abs((d_hull + wave_wobble) - 0.78);
		float collar_band = exp(-pow(collar_dist / (0.068 + chop * 0.025), 2.0));
		float collar_break = smoothstep(0.32, 0.74, n_lap * 0.58 + n_fin * 0.52);
		float collar_a = collar_band * collar_break * (0.48 + row_strength * 0.34 + chop * 0.16);

		// 3. Delicate organic broken ripples (replaces rigid concentric circles!)
		float ripple_r = d_hull - 0.78;
		float ripple_mask = smoothstep(0.02, 0.12, ripple_r) * (1.0 - smoothstep(0.24, 0.72, ripple_r));
		float ripple_break = smoothstep(0.28, 0.76, n_lap * 0.72 + n_fin * 0.38);
		float ripple_wave = pow(0.5 + 0.5 * sin(ripple_r * 30.0 - t * 2.6 + n_lap * 2.8), 4.2);
		float idle_ripple_a = ripple_mask * ripple_wave * ripple_break * mix(0.24, 0.14, row_strength) * (1.0 - reduced_effects * 0.85);

		// 4. Fine trailing stern foam flecks & micro-wake tail even during gentle drift/glide
		float stern_x = -facing_sign * mix(0.70, 0.0, heading_norm);
		vec2 sp = p - vec2(stern_x, 0.04);
		float behind_s = clamp(-sp.x * facing_sign, 0.0, 0.65);
		float stern_w = 0.09 + behind_s * 0.28;
		float stern_env = smoothstep(0.0, 0.06, behind_s) * (1.0 - smoothstep(0.18, 0.52, behind_s)) * exp(-pow(sp.y / stern_w, 2.0));
		float stern_flecks = stern_env * smoothstep(0.56, 0.82, n_fin * 0.65 + n_lap * 0.35) * (0.28 + row_strength * 0.56) * (1.0 - heading_norm * 0.7);

		// 5. Crisp narrow bow-wave foam chevron slicing forward when rowing
		float fwd_row = row_strength * (1.0 - is_reversing * 0.82);
		float bow_x = facing_sign * mix(0.68, 0.0, heading_norm);
		float bow_y = mix(0.0, -0.20, heading_norm);
		vec2 bp = p - vec2(bow_x, bow_y);
		float chev_x = mix(bp.x * facing_sign, -bp.y * 1.45, heading_norm);
		float chev_y = mix(bp.y * 2.0, bp.x * 1.25, heading_norm);
		float v_curve = abs(abs(chev_y) - clamp(-chev_x * 0.74 + 0.04, 0.0, 0.54));
		float bow_region = smoothstep(-0.44, 0.03, chev_x) * (1.0 - smoothstep(0.05, 0.22, chev_x));
		float bow_foam = exp(-pow(v_curve / (0.062 + chop * 0.022), 2.0)) * bow_region * smoothstep(0.32, 0.76, n_fin * 0.6 + n_lap * 0.4);
		float bow_a = bow_foam * fwd_row * 0.84;

		float wash_a = clamp(collar_a * 0.44 + bow_a * 0.48 + stern_flecks * 0.42, 0.0, 0.56);
		float white_a = clamp(collar_a * 0.86 + bow_a * 0.96 + idle_ripple_a + stern_flecks * 0.82, 0.0, 0.94);

		float bow_prox = 1.0 - smoothstep(0.10, 0.65, length(p - vec2(bow_x, bow_y)));
		vec3 lit_foam = mix(foam_col, vec3(1.0, 0.82, 0.48), lantern_warmth * bow_prox * 0.62);

		vec3 out_rgb = shadow_col;
		float out_a = shadow_a;
		out_rgb = mix(out_rgb, churn_col, clamp(wash_a / max(0.001, out_a + wash_a), 0.0, 1.0));
		out_a = max(out_a, wash_a);
		out_rgb = mix(out_rgb, lit_foam, clamp(white_a / max(0.001, out_a * 0.6 + white_a), 0.0, 1.0));
		out_a = clamp(max(out_a, white_a), 0.0, 0.94) * border_fade;

		COLOR = vec4(out_rgb, out_a * COLOR.a);
	} else {
		// === MODE 1: FINE LACY KELVIN V-WAKE FILAMENTS & SPARKLING STERN BUBBLE TRAIL ===
		float u_lat = facing_sign > 0.0 ? (1.0 - UV.x) : UV.x;
		float v_lat = (UV.y - 0.5) * 2.0 - u_lat * waterline_shear * 0.65;
		float u_dep = UV.y;
		float v_dep = (UV.x - 0.5) * 2.0;

		float dep_mix = smoothstep(0.45, 0.92, heading_norm);
		float along = mix(u_lat, u_dep, dep_mix);
		float across = mix(v_lat, v_dep, dep_mix);

		float border_fade = smoothstep(0.0, 0.09, UV.x) * (1.0 - smoothstep(0.91, 1.0, UV.x))
			* smoothstep(0.0, 0.09, UV.y) * (1.0 - smoothstep(0.91, 1.0, UV.y));

		float len_env = smoothstep(0.05, 0.16, along) * pow(clamp(1.0 - along, 0.0, 1.0), 1.18);

		float spread = mix(0.11, mix(0.60, 0.74, dep_mix), pow(max(0.0, along - 0.04), 0.70));
		float flow_dir = mix(1.0, -0.65, is_reversing);
		float flow = t * (3.2 + chop * 1.2) * flow_dir;

		float turb_a = noise2(vec2(along * 9.5 - flow * 0.72, across * 7.2 + 1.3));
		float turb_b = noise2(vec2(along * 22.0 - flow * 1.35, across * 16.5 - 0.7));
		float bubbles = noise2(vec2(along * 46.0 - flow * 1.90, across * 34.0 + 3.1));
		float turb = turb_a * 0.52 + turb_b * 0.48;

		// Fine, crisp outer Kelvin foam threads + delicate secondary inner ripple filaments
		float arm_dist = abs(abs(across) - spread + (turb - 0.5) * (0.07 + along * 0.08));
		float arm_width = mix(0.036, 0.092, along);
		float arm_foam = exp(-pow(arm_dist / arm_width, 2.0)) * smoothstep(0.28, 0.72, turb + 0.14);

		float inner_dist = abs(abs(across) - spread * 0.52 + (turb_b - 0.5) * 0.06);
		float inner_arm = exp(-pow(inner_dist / (arm_width * 0.72), 2.0)) * 0.54 * smoothstep(0.36, 0.76, turb_b + 0.10);

		// Fine bubbly stern vortex streak & crisp sparkling micro-bubbles trailing in the V-trough!
		float inside_v = 1.0 - smoothstep(spread * 0.80, spread * 1.10, abs(across));
		float center_streak = exp(-pow(across / mix(0.12, 0.24, along), 2.0)) * smoothstep(0.46, 0.78, turb_b * 0.65 + bubbles * 0.35);
		float bubble_specks = inside_v * smoothstep(0.72, 0.90, bubbles) * (0.55 + 0.45 * (1.0 - along));
		float stern_boil = exp(-pow((along - 0.11) / 0.11, 2.0)) * exp(-pow(across / 0.26, 2.0)) * smoothstep(0.32, 0.74, turb_b);

		float aqua_a = clamp((inside_v * turb_a * 0.36 + stern_boil * 0.40 + arm_foam * 0.32) * len_env, 0.0, 0.58);
		float crest_a = clamp((arm_foam * 0.96 + inner_arm * 0.62 + center_streak * 0.54 + stern_boil * 0.72 + bubble_specks * 0.86) * len_env, 0.0, 0.94);

		vec3 wake_rgb = mix(churn_col, foam_col, clamp(crest_a / max(0.001, aqua_a * 0.55 + crest_a * 0.65), 0.0, 1.0));
		float wake_a = clamp(max(aqua_a, crest_a), 0.0, 0.90) * row_strength * border_fade * mix(1.0, 0.62, is_reversing);
		COLOR = vec4(wake_rgb, wake_a * COLOR.a);
	}
}
