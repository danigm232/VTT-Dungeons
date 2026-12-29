shader_type canvas_item;
// AAA Crisp Animated Breaking-Wave Surf & Cellular Sea-Foam Shader (Review 20d0b1ba):
// Replaces soft blurry white airbrush patches with razor-sharp HD-2D animated breaking ocean waves:
//   - Deep turquoise-navy wave trough shadow under curling wave lip
//   - Crisp arched breaking wave crests marching inward and crashing against volcanic rock bases
//   - High-contrast cellular Voronoi/Worley foam lace filaments receding across dark water
//   - Discrete crisp windward sea-spray droplets & arcing splash plumes (ZERO blurry white smear!)

uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.80);
uniform vec3 sea_tint : source_color = vec3(0.14, 0.34, 0.42);
uniform float choppiness : hint_range(0.0, 1.5) = 0.45;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float seed_phase : hint_range(0.0, 20.0) = 0.0;
uniform float crash_side : hint_range(-1.0, 1.0) = -1.0;
uniform float intensity : hint_range(0.2, 1.8) = 1.0;
uniform float reduced_effects : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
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

// Cellular Worley ridge distance -> crisp lacy bubbly sea-foam filaments (NEVER soft blurry clouds!)
float foam_cells(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void fragment() {
	vec2 uv = UV;
	float speed = mix(1.0, 0.34, reduced_effects) * (0.86 + choppiness * 0.48);
	float t = TIME * speed + seed_phase;

	float nx = (uv.x - 0.5) * 2.0; // -1..+1
	float rock_span = 1.0 - smoothstep(0.42, 0.92, abs(nx));
	// Organic multi-frequency coastal contour (NEVER a rigid straight horizontal bar!)
	float wl_y = 0.62 + sin(nx * 4.6 + seed_phase) * 0.036 + cos(nx * 9.8 - seed_phase * 1.3) * 0.018 + sin(nx * 16.0 + seed_phase * 0.7) * 0.009;
	float dy = uv.y - wl_y; // < 0 above waterline (splashes/crests), > 0 below waterline (surf/lace)

	// Periodic real-sea wave impact cycle (waves surge inward, curl, crash crisply, and drain back in lacy webs!)
	float cyc_a = fract(t * 0.28 + 0.12);
	float cyc_b = fract(t * 0.28 + 0.62);
	float crash_pulse = pow(sin(clamp(cyc_a * 1.45, 0.0, 1.0) * 3.14159), 1.6);
	float crash_pulse_b = pow(sin(clamp(cyc_b * 1.45, 0.0, 1.0) * 3.14159), 1.8);

	// Crisp cellular sea-foam lace pattern flowing and stretching organically with wave wash
	float w_warp = vnoise(vec2(uv.x * 11.0 - t * 0.42 * crash_side, uv.y * 8.0 + t * 0.30));
	float cell_edge = foam_cells(vec2(uv.x * 26.0 - t * 0.65 * crash_side + w_warp * 0.8, dy * 34.0 - t * 1.15));
	float cell_fine = foam_cells(vec2(uv.x * 48.0 + t * 0.45, dy * 58.0 - t * 1.65));
	// Sharp bubbly foam web lines (1.0 on crisp foam threads, 0.0 in dark open water cells!)
	float web_major = 1.0 - smoothstep(0.06, 0.24, cell_edge);
	float web_fine = 1.0 - smoothstep(0.05, 0.20, cell_fine);
	float foam_web = clamp(web_major * 0.85 + web_fine * 0.45, 0.0, 1.0);

	// 1. Dark wet rock-base water trough & shadow directly under breaking waves (grounds rock into sea!)
	float trough_band = smoothstep(-0.04, 0.02, dy) * (1.0 - smoothstep(0.06, 0.20, dy)) * rock_span;
	float trough_a = trough_band * (0.48 + 0.16 * crash_pulse) * (1.0 - darkness * 0.26);

	// 2. Two crisp animated marching wave crests rolling inward toward the rock base!
	float wave_pos_a = mix(0.24, -0.015, pow(cyc_a, 0.78)) + (w_warp - 0.5) * 0.042;
	float wave_pos_b = mix(0.25, -0.010, pow(cyc_b, 0.78)) + (w_warp - 0.5) * 0.036;
	float env_a = sin(cyc_a * 3.14159) * rock_span;
	float env_b = sin(cyc_b * 3.14159) * rock_span * 0.86;

	// Crisp arched wave lip (sharp bright top edge + deep aqua-teal shadow directly below lip!)
	float lip_a = smoothstep(0.028, 0.005, abs(dy - wave_pos_a)) * env_a * smoothstep(0.24, 0.52, w_warp + 0.25);
	float lip_b = smoothstep(0.024, 0.004, abs(dy - wave_pos_b)) * env_b * smoothstep(0.26, 0.54, 1.0 - w_warp + 0.28);
	float under_lip_a = smoothstep(0.050, 0.012, dy - wave_pos_a) * smoothstep(-0.002, 0.012, dy - wave_pos_a) * env_a;
	float under_lip_b = smoothstep(0.044, 0.010, dy - wave_pos_b) * smoothstep(-0.002, 0.010, dy - wave_pos_b) * env_b;
	float aqua_trough = clamp(under_lip_a + under_lip_b, 0.0, 1.0);

	// 3. Crisp surging & receding cellular foam collar right along the rock waterline (NEVER a solid white blob!)
	float collar_reach = 0.13 + (crash_pulse * 0.65 + crash_pulse_b * 0.35) * 0.09;
	float collar_zone = smoothstep(-0.045, 0.004, dy) * (1.0 - smoothstep(0.02, collar_reach, dy)) * rock_span;
	// Solid crisp contact line broken organically by wave surges + cellular web trailing behind it
	float rim_break = smoothstep(0.26, 0.62, w_warp * 0.72 + foam_web * 0.42);
	float contact_rim = smoothstep(0.030, 0.006, abs(dy + 0.004 + (w_warp - 0.5) * 0.028)) * rock_span * rim_break;
	float trailing_lace = collar_zone * smoothstep(0.30, 0.58, foam_web + (1.0 - clamp(dy / max(0.05, collar_reach), 0.0, 1.0)) * 0.36);

	// 4. Crisp crashing splash arcs & discrete airborne water droplets on the windward rock shoulder!
	float wind_x = crash_side * 0.34;
	float crash_env = exp(-pow((nx - wind_x) / 0.34, 2.0)) * rock_span;
	float splash_h = 0.16 + crash_pulse * 0.22 * (0.78 + choppiness * 0.42);
	float up_t = clamp(-dy / max(0.06, splash_h), 0.0, 1.0);
	float in_splash = smoothstep(0.02, -0.008, dy) * (1.0 - smoothstep(0.18, 0.98, up_t));
	// Discrete arcing spray fingers & crisp flying droplet flecks (sharp smoothstep threshold -> zero blurry fog!)
	float finger_n = vnoise(vec2((nx - wind_x) * 28.0 - up_t * 3.2 * crash_side, up_t * 7.5 - t * 2.4));
	float spray_fingers = in_splash * crash_env * smoothstep(0.48, 0.64, finger_n + (1.0 - up_t) * 0.24) * crash_pulse;
	// Crisp round airborne sea-spray beads shooting above the crest
	vec2 drop_grid = vec2(uv.x * 58.0 - t * 1.4 * crash_side, uv.y * 42.0 + t * 4.2);
	vec2 dg_id = floor(drop_grid);
	vec2 dg_f = fract(drop_grid) - 0.5;
	float dg_rnd = hash21(dg_id);
	float drop_dot = smoothstep(0.30, 0.10, length(dg_f)) * step(0.74, dg_rnd);
	float spray_beads = in_splash * crash_env * drop_dot * smoothstep(0.10, 0.85, up_t) * crash_pulse * 0.95;

	// Smaller secondary breaking crest on leeward side for balanced realism
	float opp_env = exp(-pow((nx + wind_x * 0.88) / 0.28, 2.0)) * rock_span;
	float opp_splash = smoothstep(0.015, -0.008, dy) * (1.0 - smoothstep(0.05, 0.18, -dy)) * opp_env * smoothstep(0.50, 0.66, finger_n) * crash_pulse_b * 0.72;

	// Crisp aerated turquoise splash body beneath the white crest
	float aqua_body = clamp((aqua_trough * 0.72 + collar_zone * (1.0 - foam_web) * 0.26 + spray_fingers * 0.32) * intensity, 0.0, 0.78);
	// Razor-sharp bright white foam crest & droplets
	float crisp_white = clamp((contact_rim * 0.92 + lip_a * 0.96 + lip_b * 0.88 + trailing_lace * 0.78 + spray_fingers * 0.88 + spray_beads + opp_splash) * intensity, 0.0, 1.0);

	float border_fade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x) * smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.84, uv.y);

	vec3 trough_col = mix(vec3(0.02, 0.09, 0.14), sea_tint * 0.42, 0.42) * (1.0 - darkness * 0.55);
	vec3 aqua_col = mix(sea_tint * vec3(1.18, 1.56, 1.48), vec3(0.34, 0.74, 0.78), 0.44) * (1.0 - darkness * 0.62);
	vec3 foam_lit = mix(vec3(0.82, 0.92, 0.95), vec3(0.97, 0.99, 1.0) * mix(vec3(1.0), sun_color, 0.28), smoothstep(0.35, 0.82, crisp_white));
	foam_lit = mix(foam_lit, foam_lit * vec3(0.40, 0.54, 0.70), darkness * 0.72);

	vec3 col = trough_col;
	float a = trough_a;
	col = mix(col, aqua_col, clamp(aqua_body / max(0.02, a + aqua_body), 0.0, 1.0));
	a = max(a, aqua_body);
	col = mix(col, foam_lit, clamp(crisp_white / max(0.02, a * 0.55 + crisp_white), 0.0, 1.0));
	a = clamp(max(a, crisp_white * 0.95) * border_fade, 0.0, 0.96);

	COLOR = vec4(clamp(col, 0.0, 1.0), a) * v_modulate;
}
