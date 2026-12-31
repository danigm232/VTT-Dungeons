shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// AAA Basalto volcánico erosionado PBR triplanar (Review 20d0b1ba — Pecio & Islotes Stormwreck):
// Textura fotográfica de basalto volcánico multi-escala, grietas geológicas finas e irregulares
// (SIN celdas hexagonales ni bordes blancos artificiales), estrías minerales, banda mareal mojada,
// percebes y parches definidos de musgo verde-oliva en repisas superiores.
uniform sampler2D basalt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 dry_tint : source_color = vec4(0.32, 0.37, 0.42, 1.0);
uniform vec4 wet_tint : source_color = vec4(0.06, 0.11, 0.15, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.18, 0.31, 0.16, 1.0);
uniform vec4 barnacle_tint : source_color = vec4(0.56, 0.55, 0.49, 1.0);
uniform float sea_level = -3.05;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int k = 0; k < 4; k++) {
		v += vnoise(p) * a;
		p = p * 2.04 + vec2(7.1, 13.7);
		a *= 0.48;
	}
	return v;
}

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 blend, float scale) {
	vec3 tx = texture(tex, wp.zy * scale).rgb;
	vec3 ty = texture(tex, wp.xz * scale).rgb;
	vec3 tz = texture(tex, wp.xy * scale).rgb;
	return tx * blend.x + ty * blend.y + tz * blend.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 blend = pow(abs(wn), vec3(4.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	// 3-scale photographic basalt albedo & micro-grain
	vec3 macro_tex = sample_triplanar(basalt_tex, v_world_pos, blend, 0.22);
	vec3 mid_tex = sample_triplanar(basalt_tex, v_world_pos + vec3(3.1, -1.7, 2.4), blend, 0.72);
	vec3 micro_tex = sample_triplanar(basalt_tex, v_world_pos + vec3(-4.2, 2.8, 1.1), blend, 2.10);
	float tex_l = clamp(dot(macro_tex * 0.40 + mid_tex * 0.36 + micro_tex * 0.24, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);

	// Natural irregular volcanic strata & eroded rock micro-fissures (domain-warped ridged FBM — organic, NEVER turtle-shell polygons!)
	vec2 f_uv = v_world_pos.xy * blend.z + v_world_pos.zy * blend.x + v_world_pos.xz * blend.y;
	float warp_a = fbm(f_uv * 0.42 + vec2(1.7, 4.3));
	float warp_b = fbm(f_uv * 1.15 - vec2(3.2, 2.1));
	float macro_var = fbm(v_world_pos.xz * 0.26 + vec2(v_world_pos.y * 0.20));
	float micro_grain = fbm(v_world_pos.xz * 4.5 + vec2(v_world_pos.y * 3.8));

	// Horizontal erosion ledges + steep irregular basalt fracture seams (dark hairline cracks ONLY, zero white outlines!)
	float strata_raw = fbm(vec2(f_uv.x * 0.35 + warp_a * 0.8, v_world_pos.y * 1.45 + warp_b * 0.45));
	float ledge_crack = pow(clamp(1.0 - abs(strata_raw * 2.0 - 1.0), 0.0, 1.0), 7.5);
	float vert_raw = fbm(vec2(f_uv.x * 1.05 + warp_b * 0.9, v_world_pos.y * 0.38 + warp_a * 0.6));
	float vert_crack = pow(clamp(1.0 - abs(vert_raw * 2.0 - 1.0), 0.0, 1.0), 9.0) * smoothstep(0.32, 0.75, warp_a);
	float fine_crack = pow(clamp(1.0 - abs(fbm(f_uv * 2.6 + warp_b * 1.2) * 2.0 - 1.0), 0.0, 1.0), 10.0) * 0.55;
	float fissure = clamp(ledge_crack * 0.68 + vert_crack * 0.78 + fine_crack, 0.0, 1.0);

	// Authentic dark Stormwreck volcanic basalt palette with rich mineral grain & weathered erosion facets
	vec3 charcoal = vec3(0.075, 0.095, 0.120);
	vec3 slate_mid = vec3(0.195, 0.236, 0.278);
	vec3 weathered_lip = vec3(0.335, 0.378, 0.412);
	float strata_shade = smoothstep(0.24, 0.78, strata_raw * 0.55 + tex_l * 0.45);
	float rock_v = clamp(tex_l * 0.66 + strata_shade * 0.22 + micro_grain * 0.22 - 0.08, 0.0, 1.0);
	vec3 rock_col = mix(charcoal, slate_mid, smoothstep(0.08, 0.66, rock_v));
	rock_col = mix(rock_col, weathered_lip, smoothstep(0.56, 0.92, rock_v) * 0.56);
	// Carve crisp dark geological cracks naturally into the basalt stone
	rock_col *= (1.0 - fissure * 0.64);

	// Subtle warm coastal lichen/mineral dust on sunlit horizontal top ledges
	float top_shelf = smoothstep(0.42, 0.86, wn.y);
	rock_col = mix(rock_col, vec3(0.30, 0.33, 0.30), top_shelf * smoothstep(0.34, 0.80, micro_grain) * 0.45);
	float under_ao = smoothstep(0.10, -0.68, wn.y);
	rock_col *= (1.0 - under_ao * 0.44);

	// Glossy dark wet tidal brine zone along rock foot + seaweed skirt
	float h_above_sea = v_world_pos.y - sea_level;
	float splash_noise = (fbm(v_world_pos.xz * 0.78) - 0.5) * 0.58;
	float wet_band = 1.0 - smoothstep(-0.05, 2.05, h_above_sea + splash_noise);
	float sub_dark = 1.0 - smoothstep(-1.6, 0.25, h_above_sea);
	float total_wet = clamp(max(wet_band, rain_wetness * 0.85), 0.0, 1.0);

	// Fine intertidal barnacle crust in splash band
	float barnacle_zone = smoothstep(-0.10, 0.18, h_above_sea + splash_noise * 0.5) * (1.0 - smoothstep(0.75, 1.35, h_above_sea + splash_noise * 0.5));
	float fine_grain = vnoise(v_world_pos.xz * 10.5 + v_world_pos.y * 8.2);
	float barnacle_mask = barnacle_zone * smoothstep(0.60, 0.86, micro_grain * 0.45 + fine_grain * 0.55) * (1.0 - smoothstep(0.68, 0.92, wn.y)) * 0.54;

	// Stormwreck olive coastal moss broken into organic patches (never flat solid green drum lids!)
	float moss_zone = smoothstep(0.95, 2.05, h_above_sea) * (1.0 - smoothstep(6.2, 9.8, h_above_sea));
	float moss_patch = smoothstep(0.42, 0.78, macro_var * 0.55 + warp_a * 0.30 + micro_grain * 0.25);
	float ledge_moss = smoothstep(0.50, 0.84, wn.y) * moss_zone * moss_patch * 0.72;
	float crack_moss = ledge_crack * moss_zone * smoothstep(0.42, 0.76, warp_a) * 0.45;
	float moss_mask = clamp(max(ledge_moss, crack_moss), 0.0, 0.76);

	vec3 col = mix(rock_col, rock_col * 0.30 + wet_tint.rgb * 0.24, wet_band * 0.90);
	col *= mix(1.0, 0.48, sub_dark * 0.75);
	col = mix(col, barnacle_tint.rgb * (0.72 + 0.28 * fine_grain), barnacle_mask);
	col = mix(col, moss_tint.rgb * (0.62 + 0.44 * micro_grain), moss_mask);
	col *= mix(1.0, 0.78, rain_wetness * (1.0 - wet_band * 0.6));

	vec3 n_coarse = sample_triplanar(normal_tex, v_world_pos, blend, 0.48);
	vec3 n_fine = sample_triplanar(normal_tex, v_world_pos, blend, 1.95);
	ALBEDO = col;
	NORMAL_MAP = mix(n_coarse, n_fine, 0.54);
	NORMAL_MAP_DEPTH = 2.35;
	ROUGHNESS = clamp(mix(0.88, 0.20, total_wet) + barnacle_mask * 0.18 + fissure * 0.10, 0.18, 0.98);
	SPECULAR = mix(0.24, 0.64, total_wet);
	METALLIC = 0.02;
	AO = clamp(0.64 + 0.36 * strata_shade * (0.65 + 0.35 * tex_l) - under_ao * 0.28 - fissure * 0.42, 0.22, 1.0);
}
