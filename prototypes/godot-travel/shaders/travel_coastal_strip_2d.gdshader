shader_type canvas_item;
// EXP01-R3 / CORRECCIÓN 03 (Pass 4 — Island Continuity) Continuous Stormwreck Isle Coastal Strip Shader.
// 100% OPAQUE terrain harmonized pixel-for-pixel with Retiro del Dragón's 3D->2D volcanic basalt,
// coastal moss-pine slopes, western coastal trail continuation, live day/dusk/night modulate, and aerial haze!
//
// Vertex attribute contract (set by TravelCoastalStrip):
//   UV.x = world_x (pixels)
//   UV.y = normalized height from waterline (0.0 = shoreline, 1.0 = ridge crest)
//   COLOR = live parent modulate (day/dawn/sunset/dusk/night/fog!)

uniform sampler2D tex_basalt : source_color, filter_linear_mipmap, repeat_enable;
uniform float is_back_layer : hint_range(0.0, 1.0) = 0.0;
uniform bool pleamar = false;
uniform float retiro_x = 316.8;
uniform float playa_x = 2937.6;
uniform float coast_dir = 1.0;
uniform vec4 basalt_dark : source_color = vec4(0.21, 0.26, 0.31, 1.0);
uniform vec4 basalt_mid  : source_color = vec4(0.36, 0.42, 0.47, 1.0);
uniform vec4 basalt_lit  : source_color = vec4(0.51, 0.57, 0.62, 1.0);
uniform vec4 moss_dark   : source_color = vec4(0.25, 0.34, 0.21, 1.0);
uniform vec4 moss_lit    : source_color = vec4(0.41, 0.50, 0.30, 1.0);
uniform vec4 trail_earth : source_color = vec4(0.66, 0.54, 0.35, 1.0);
uniform vec4 cove_sand   : source_color = vec4(0.58, 0.50, 0.36, 1.0);
uniform vec4 foam_color  : source_color = vec4(0.86, 0.94, 0.97, 1.0);
uniform float ridge_tint_mix : hint_range(0.0, 0.7) = 0.0;
uniform vec3 horizon_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float haze_strength : hint_range(0.0, 0.75) = 0.08;
uniform float rim_strength : hint_range(0.0, 0.8) = 0.18;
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
	float is_back = is_back_layer;
	float slope_v = clamp(0.52 + cos(wx * 0.0042 + 0.6) * 0.24 - sin(wx * 0.0096 - 1.1) * 0.18 + cos(wx * 0.021 + 2.3) * 0.10, 0.12, 0.95);
	float cove1_x = mix(retiro_x, playa_x, 0.37);
	float cove2_x = mix(retiro_x, playa_x, 0.73);
	float cove1_m = exp(-pow((wx - cove1_x) / 115.0, 2.0));
	float cove2_m = exp(-pow((wx - cove2_x) / 96.0, 2.0));
	float playa_bowl = exp(-pow((wx - playa_x) / 225.0, 2.0));
	float s = (wx - retiro_x) * coast_dir;
	float s_playa = (playa_x - retiro_x) * coast_dir;
	float cove_m = clamp(max(cove1_m * 0.92, max(cove2_m * 0.75, playa_bowl * 0.95)), 0.0, 1.0) * (1.0 - smoothstep(s_playa + 640.0, s_playa + 980.0, s));

	// World-space rock texture sampling matching Retiro D3's crisp volcanic basalt granularity
	vec2 rock_uv = vec2(wx * 0.0038, (1.0 - vy) * 1.15);
	vec3 tex_col = texture(tex_basalt, rock_uv).rgb;
	float tex_luma = dot(tex_col, vec3(0.299, 0.587, 0.114));

	// Sharp angular volcanic basalt columnar ribs, stepped horizontal strata & vertical shadow fissures (matches Retiro D3!)
	float n_macro = fbm(vec2(wx * 0.011, vy * 4.2));
	float n_col = vnoise(vec2(wx * 0.085 + n_macro * 1.2, vy * 2.1));
	float n_col_fine = vnoise(vec2(wx * 0.19, vy * 5.6 + n_macro * 1.4));
	float n_crag = vnoise(vec2(wx * 0.24 - vy * 1.6, vy * 12.0));
	float col_rib = abs(fract(wx * 0.026 + n_macro * 0.65) - 0.5) * 2.0;
	float col_crack = 1.0 - smoothstep(0.0, 0.14, col_rib);
	float strata = sin(vy * 24.0 + n_macro * 4.8 + wx * 0.014) * 0.5 + 0.5;
	// En Pleamar el frente se fractura por columnas. La junta cambia de
	// altura en cada bloque en vez de dibujar franjas a través de la isla.
	float joint = 0.0;
	float ledge = 0.0;
	float grain = 0.0;
	if (pleamar && is_back < 0.5) {
		float rib = wx * 0.054 + 0.72 * n_macro + 0.24 * n_crag + 0.95 * vy;
		float seed = hash21(vec2(floor(rib), 1.0));
		float level = vy * (3.4 + seed * 1.7) + seed * 4.0 + n_macro * 0.55 + n_crag * 0.12;
		float seam = min(fract(rib), 1.0 - fract(rib));
		joint = 1.0 - smoothstep(0.0, 0.105, seam);
		ledge = (1.0 - smoothstep(0.0, 0.067, fract(level))) * smoothstep(0.28, 0.64, n_col);
		grain = vnoise(vec2(wx * 0.53, vy * 96.0 + n_crag));
		strata = mix(seed, fract(level), 0.38);
	}
	float facet = smoothstep(0.26, 0.72, n_col * 0.44 + n_col_fine * 0.24 + strata * 0.20 + n_crag * 0.12);

	vec3 rock = mix(basalt_dark.rgb, basalt_mid.rgb, clamp(facet * 0.68 + tex_luma * 0.42, 0.0, 1.0));
	float sun_face = clamp(slope_v * 0.60 + facet * 0.50 + n_col_fine * 0.18 - (1.0 - vy) * 0.14, 0.0, 1.0);
	rock = mix(rock, basalt_lit.rgb, smoothstep(0.46, 0.86, sun_face) * 0.62);
	rock *= (1.0 - col_crack * 0.34);

	// Crisp stepped basalt-to-moss cliff lip & warm dappled Stormwreck olive turf with painterly grass brushwork (matches boat detail!)
	float moss_line = 0.54 + (n_macro - 0.5) * 0.24 + (n_col - 0.5) * 0.09 - cove_m * 0.22;
	if (pleamar) {
		moss_line += 0.17 + 0.12*sin(wx*0.008) + 0.10*(n_col_fine-0.5);
		rock *= mix(vec3(0.67,0.72,0.76), vec3(1.20,1.11,0.99), facet);
		if (is_back < 0.5) {
			moss_line += 0.11 * (grain - 0.5) + 0.09 * (strata - 0.5);
			rock *= (0.82 + 0.36 * grain) * (1.0 - joint * 0.58);
			rock += sun_color * ledge * 0.15 * (1.0 - darkness);
		}
	}
	float moss_w = smoothstep(moss_line - 0.045, moss_line + 0.075, vy);
	float lip_shadow = exp(-pow((vy - (moss_line - 0.025)) / 0.032, 2.0)) * (1.0 - cove_m * 0.7);
	vec3 moss = mix(moss_dark.rgb, moss_lit.rgb, clamp(n_macro * 0.55 + slope_v * 0.38 + n_crag * 0.22, 0.0, 1.0));
	float moss_grain = vnoise(vec2(wx * 0.22, vy * 34.0));
	float tuft_micro = vnoise(vec2(wx * 0.48 + n_macro * 2.2, vy * 58.0));
	float rock_rib = smoothstep(0.56, 0.86, n_col_fine) * (1.0 - vy * 0.32);
	moss = mix(moss * mix(0.78, 1.16, moss_grain * 0.58 + tuft_micro * 0.42), rock * 0.94, rock_rib * 0.42);

	if (pleamar && is_back < 0.5) {
		moss *= mix(0.58, 1.28, smoothstep(0.24, 0.76, 0.34 * tuft_micro + 0.66 * n_crag));
	}
	vec3 col = mix(rock, moss, moss_w * (1.0 - is_back * 0.65));
	col *= (1.0 - lip_shadow * 0.28 * (1.0 - is_back));

	// Natural continuation of Retiro's West Coastal Trail (golden-ochre stepped cliffside ledge heading west!)
	if (is_back < 0.5) {
		float west_env = smoothstep(retiro_x - 1080.0, retiro_x - 740.0, wx) * (1.0 - smoothstep(retiro_x - 420.0, retiro_x - 260.0, wx));
		if (west_env > 0.01) {
			float trail_y = 0.18 + sin(wx * 0.013) * 0.028 + (n_macro - 0.5) * 0.03;
			float trail_band = exp(-pow((vy - trail_y) / 0.042, 2.0)) * west_env * (0.72 + 0.28 * n_crag);
			float ledge_under = exp(-pow((vy - (trail_y - 0.052)) / 0.028, 2.0)) * west_env;
			col *= (1.0 - ledge_under * 0.34);
			col = mix(col, trail_earth.rgb * mix(0.84, 1.14, moss_grain), clamp(trail_band * 0.84, 0.0, 0.84));
		}
	}

	// Natural small intermediate coves: golden-ochre wet sand & coastal pebbles at the shoreline
	float cove_band = cove_m * (1.0 - smoothstep(0.18, 0.50, vy));
	if (cove_band > 0.01 && is_back < 0.5) {
		vec3 sand = cove_sand.rgb * mix(0.82, 1.08, n_macro);
		col = mix(col, sand, clamp(cove_band * 0.88, 0.0, 0.88));
	}

	// Subtle glistening cliff-face seepage rivulet around km ~0.98 (natural freshwater runoff from the upland pine slope)
	if (is_back < 0.5) {
		float riv_x = mix(retiro_x, playa_x, 0.26);
		float dx_riv = wx - riv_x - sin(vy * 14.0) * 3.8;
		float riv_wet = exp(-pow(dx_riv / 16.0, 2.0)) * (1.0 - smoothstep(0.62, 0.84, vy));
		float riv_stream = exp(-pow(dx_riv / 4.2, 2.0)) * (1.0 - smoothstep(0.58, 0.78, vy));
		float riv_flow = 0.55 + 0.45 * sin(vy * 36.0 + TIME * 5.2 + n_col * 3.0);
		float riv_splash = exp(-pow(dx_riv / 14.0, 2.0)) * (1.0 - smoothstep(0.0, 0.075, vy));
		col *= (1.0 - riv_wet * 0.32);
		vec3 water_sheen = mix(vec3(0.72, 0.86, 0.92), foam_color.rgb, 0.55 * riv_flow) * (1.0 - darkness * 0.48);
		col = mix(col, water_sheen, clamp(riv_stream * 0.62 * riv_flow + riv_splash * 0.48 * riv_flow, 0.0, 0.78));
	}

	// Wet dark brine splash band at immediate waterline (vy 0.0..0.11)
	float wet_band = (1.0 - smoothstep(0.0, 0.11, vy)) * (1.0 - is_back * 0.85);
	col *= mix(1.0, 0.58, wet_band);

	// Delicate broken coastal surf lace strictly along shoreline (matches Retiro D3/D4 lacy surf!)
	float surf_n = vnoise(vec2(wx * 0.10 + TIME * 0.45, vy * 20.0));
	float surf_wave = 0.45 + 0.55 * sin(wx * 0.055 + TIME * 1.4 + n_macro * 3.8);
	float surf_mask = (1.0 - smoothstep(0.0, 0.026 + surf_wave * 0.014, vy)) * (0.45 + 0.55 * surf_n) * (1.0 - is_back);
	col = mix(col, foam_color.rgb, surf_mask * (0.44 + cove_m * 0.32) * (1.0 - darkness * 0.45));

	// Subtle painterly basalt crevices (NO harsh black cartoon outline on crest!)
	float crease = smoothstep(0.66, 0.92, abs(strata - 0.5) * 2.0 * (1.0 - moss_w * 0.65));
	col = mix(col, vec3(0.09, 0.13, 0.17), crease * 0.24 * (1.0 - is_back * 0.65));

	// Distant Stormwreck back mountain ridge grading matching Retiro D1's exact blue-slate atmospheric pine slope!
	if (is_back > 0.5) {
		float slope_tex = vnoise(vec2(wx * 0.12, vy * 18.0)) * 0.55 + n_macro * 0.45;
		vec3 d1_slope_dark = mix(vec3(0.28, 0.38, 0.48), horizon_color * 0.72, 0.38);
		vec3 d1_slope_lit  = mix(vec3(0.41, 0.52, 0.62), horizon_color * 0.92, 0.46);
		vec3 d1_col = mix(d1_slope_dark, d1_slope_lit, clamp(slope_tex * 0.65 + (1.0 - vy) * 0.30, 0.0, 1.0));
		col = mix(col, d1_col, 0.78);
		float valley_m = smoothstep(0.36, 0.0, vy) * 0.26 * (1.0 - darkness * 0.45);
		col = mix(col, mix(vec3(0.42, 0.54, 0.64), horizon_color, 0.55), clamp(valley_m, 0.0, 0.34));
	} else {
		float main_haze = clamp(ridge_tint_mix + haze_strength, 0.0, 0.45) * (1.0 - darkness * 0.25);
		vec3 moody_slate = mix(vec3(0.28, 0.39, 0.49), horizon_color, 0.55);
		col = mix(col, moody_slate, main_haze);
		float crest_rim = smoothstep(0.93, 1.0, vy) * rim_strength * mix(0.16, 0.08, darkness);
		col = clamp(col + sun_color * crest_rim, vec3(0.0), vec3(1.0));
	}

	// STRICTLY OPAQUE TERRAIN multiplied by live day/dusk/night/fog parent modulate!
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0) * v_modulate;
}
