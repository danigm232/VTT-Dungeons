shader_type canvas_item;
// Travel System 2D V3.1 — Physically Grounded Foliage Wind Shader
// - ZERO vertex shear / ZERO accordion quad distortion (sprite quad stays strictly rigid).
// - Per-pixel UV sway with strict root/base anchoring:
//     foliage_kind = 0 (trees/pines): roots & lower trunk (UV.y >= 0.62) 100% locked;
//                      upper trunk minimal flex; outer branches & canopy sway naturally.
//     foliage_kind = 1 (ferns/grass/shrubs): base (UV.y >= 0.80) 100% locked;
//                      upper fronds sway more flexibly, with anti-rock chroma protection.
// - Coherent predominant wind direction + per-instance phase variation (no synchronized metronome).

uniform float wind_strength : hint_range(0.0, 2.0) = 0.25;
uniform float gust_strength : hint_range(0.0, 1.5) = 0.0;
uniform float wind_dir : hint_range(-1.0, 1.0) = 1.0;
uniform int foliage_kind : hint_range(0, 1) = 0; // 0 = tree/pine, 1 = shrub/fern/grass
instance uniform float phase_offset = 0.0;
uniform float shadow_lift : hint_range(0.0, 1.0) = 0.0;
uniform float coastal_haze : hint_range(0.0, 0.92) = 0.0;
uniform vec3 coastal_haze_color : source_color = vec3(0.56, 0.70, 0.80);
uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.84, 0.58, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float light_dir_x : hint_range(-1.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

uniform bool forest_light = false;
uniform vec4 footsteps[3];
instance uniform bool brush = false;
instance uniform bool cut_tip = false;
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
	if (brush) {
		vec2 root = MODEL_MATRIX[3].xy;
		for (int i = 0; i < 3; i++) {
			vec2 delta = root - footsteps[i].xy;
			float pressure = (1.0 - smoothstep(20.0, 76.0, length(delta))) * footsteps[i].w;
			VERTEX.x -= VERTEX.y * 0.56 * pressure * clamp(delta.x / 23.0, -1.0, 1.0);
		}
	}
}

void fragment() {
	// Effective wind clamped so even storm gusts never turn foliage into jelly
	float eff_wind = clamp(wind_strength + gust_strength * 0.65, 0.0, 1.65);
	float calm_gate = smoothstep(0.03, 0.14, eff_wind);
	float h = clamp(1.0 - UV.y, 0.0, 1.0); // 0 = bottom (roots), 1 = top (crown tip)

	float flex_mask = 0.0;
	float max_uv_amp = 0.018;
	float freq = 1.55;
	if (foliage_kind == 0) {
		// Tree/pine: roots & lower trunk (h < 0.38 -> UV.y > 0.62) completely anchored!
		float trunk_guard = smoothstep(0.38, 0.64, h);
		float crown_zone = smoothstep(0.50, 0.94, h);
		// Outer branches sway more than central trunk spine
		float branch_reach = clamp(abs(UV.x - 0.5) * 1.9, 0.22, 1.0);
		flex_mask = trunk_guard * (0.28 + 0.72 * crown_zone) * (0.45 + 0.55 * branch_reach);
		max_uv_amp = 0.010;
		freq = 0.82;
	} else {
		// Grass/fern/heather: base (h < 0.20 -> UV.y > 0.80) anchored; upper blades more flexible
		float base_guard = smoothstep(0.20, 0.88, h);
		flex_mask = base_guard * base_guard;
		max_uv_amp = 0.026;
		freq = 2.25;
	}

	float local_phase = phase_offset + UV.y * 2.1 + UV.x * 1.3;
	// A changing gust must never rescale the entire time history.
	float wave_primary = sin(TIME * freq + local_phase);
	float wave_detail = sin(TIME * freq * 2.15 + local_phase * 1.63);
	float directional_lean = wind_dir * (max(0.0, eff_wind - 0.30) * 0.38 + gust_strength * 0.28);
	float uv_dx = ((wave_primary * 0.70 + wave_detail * 0.30) * (0.45 + eff_wind * 0.55) + directional_lean) * max_uv_amp * flex_mask * calm_gate;
	float uv_dy = abs(uv_dx) * 0.14; // subtle natural arc dip when branches bend

	// Sample base color first to protect any embedded grey basalt stone pixels at base of flora sprites
	vec4 base_sample = texture(TEXTURE, UV);
	float cmax = max(base_sample.r, max(base_sample.g, base_sample.b));
	float cmin = min(base_sample.r, min(base_sample.g, base_sample.b));
	float sat = (cmax > 0.001) ? ((cmax - cmin) / cmax) : 0.0;
	float stone_guard = 1.0 - (1.0 - smoothstep(0.08, 0.19, sat)) * smoothstep(0.45, 0.78, UV.y);
	uv_dx *= stone_guard;
	uv_dy *= stone_guard;

	vec2 sample_uv = clamp(UV - vec2(uv_dx, uv_dy), vec2(0.001), vec2(0.999));
	vec4 tex = texture(TEXTURE, sample_uv);
	if (cut_tip) tex.a *= 1.-smoothstep(.95,.999,sample_uv.x+.008*sin(sample_uv.y*131.));
	// Prevent edge smearing at sprite borders
	if (sample_uv.x <= 0.002 || sample_uv.x >= 0.998 || sample_uv.y <= 0.002 || sample_uv.y >= 0.998) {
		tex.a = 0.0;
	}

	vec3 col;
	float out_a;
	if (shadow_lift > 0.001 || coastal_haze > 0.001) {
		// Unsquared canvas_item path using pure vertex/parent v_modulate (no double-multiplication of tex.rgb!)
		vec3 base_rgb = tex.rgb;
		if (shadow_lift > 0.001) {
			vec3 lifted = base_rgb * vec3(0.84, 0.92, 0.80) + vec3(0.17, 0.24, 0.14);
			base_rgb = mix(base_rgb, clamp(lifted, vec3(0.0), vec3(1.0)), clamp(shadow_lift, 0.0, 1.0));
		}
		if (coastal_haze > 0.001) {
			vec3 haze_col = mix(vec3(0.35, 0.46, 0.56), coastal_haze_color, 0.44);
			base_rgb = mix(base_rgb, haze_col, clamp(coastal_haze, 0.0, 0.90) * (1.0 - darkness * 0.25));
		}
		col = base_rgb * v_modulate.rgb * env_tint.rgb;
		out_a = tex.a * v_modulate.a * env_tint.a;
	} else {
		// Con viento, COLOR ya contiene la textura inmóvil. En el bosque,
		// conservar el color del vértice para no superponer dos siluetas.
		vec4 pigment = forest_light ? v_modulate : COLOR;
		col = tex.rgb * pigment.rgb * env_tint.rgb;
		if (forest_light) {
			float depth = smoothstep(0.04, 0.82, UV.y);
			col *= mix(vec3(0.89, 0.92, 0.89), vec3(0.62, 0.71, 0.72), depth);
		}
		out_a = tex.a * pigment.a * env_tint.a;
	}
	// Nocturnal silhouette deepening on pines & coastal shrubs
	col = mix(col, col * vec3(0.32, 0.38, 0.56), darkness * 0.58);
	// Localized grazing dawn/sunset/moon crown highlight on foliage facing the light source
	if (rim_strength > 0.02) {
		float crown = (1.0 - smoothstep(0.08, 0.62, UV.y));
		float side = clamp(0.5 + (UV.x - 0.5) * light_dir_x * 1.6, 0.0, 1.0);
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		col += rim_color.rgb * crown * side * smoothstep(0.18, 0.62, luma) * rim_strength * 0.38;
	}
	if (storm_flash > 0.02) {
		col += vec3(0.55, 0.68, 0.92) * storm_flash * (1.0 - UV.y) * 0.25;
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), out_a);
}
