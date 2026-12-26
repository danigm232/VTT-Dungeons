shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// AAA Hueso fósil antiguo de Clyssavar (Dragón de Oro):
// Marfil envejecido esculpido (rango PBR equilibrado sin sobreexposición blanca),
// estrías osteónicas longitudinales, grietas mineralizadas oscuras, sombra anatómica en cavidades,
// pátina salina húmeda y algas marinas en la línea de flotación.
uniform sampler2D bone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 bone_tint : source_color = vec4(0.66, 0.58, 0.44, 1.0);
uniform vec4 crevice_tint : source_color = vec4(0.22, 0.18, 0.12, 1.0);
uniform vec4 algae_tint : source_color = vec4(0.09, 0.18, 0.12, 1.0);
uniform float sea_level = -3.05;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float striation_scale = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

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
		p = p * 2.05 + vec2(5.3, 11.7);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 blend = pow(abs(wn), vec3(4.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec2 uv_a = v_world_pos.xz * (0.78 * striation_scale);
	vec2 uv_b = v_world_pos.xy * (0.78 * striation_scale);
	vec2 uv_c = v_world_pos.zy * (0.78 * striation_scale);
	vec3 grain = texture(bone_tex, uv_c).rgb * blend.x + texture(bone_tex, uv_a).rgb * blend.y + texture(bone_tex, uv_b).rgb * blend.z;
	vec3 n_coarse = texture(normal_tex, uv_c).rgb * blend.x + texture(normal_tex, uv_a).rgb * blend.y + texture(normal_tex, uv_b).rgb * blend.z;
	vec3 n_fine = texture(normal_tex, uv_c * 2.6).rgb * blend.x + texture(normal_tex, uv_a * 2.6).rgb * blend.y + texture(normal_tex, uv_b * 2.6).rgb * blend.z;

	// Estrías longitudinales de hueso fósil + surcos finos + micro-poros calcificados (SIN manchas tipo vaca!)
	float fiber = fbm(vec2(v_world_pos.x * 1.2 + v_world_pos.z * 1.2, v_world_pos.y * 5.2));
	float fine_striation = sin((v_world_pos.x + v_world_pos.z) * 6.5 * striation_scale + fiber * 4.0) * 0.5 + 0.5;
	float crack_n = abs(fbm(vec2(v_world_pos.x * 2.4 - v_world_pos.z * 2.1, v_world_pos.y * 1.5) + fiber * 0.9) - 0.5) * 2.0;
	float hairline_crack = 1.0 - smoothstep(0.0, 0.048, crack_n);
	float micro_pits = smoothstep(0.72, 0.92, vnoise(v_world_pos.xz * 12.0 + v_world_pos.y * 10.5));
	float subtle_age = fbm(v_world_pos.xz * 0.34 + vec2(v_world_pos.y * 0.28));

	// Tono marfil envejecido de museo / RPG triple A (nunca blanco quemado!)
	float grain_luma = clamp(dot(grain, vec3(0.333)), 0.0, 1.0);
	vec3 base_ivory = bone_tint.rgb * mix(0.68, 1.06, clamp(fiber * 0.45 + grain_luma * 0.35 + fine_striation * 0.20, 0.0, 1.0));
	// Pátina mineral ocre/ámbar natural por exposición marina secular
	base_ivory = mix(base_ivory * vec3(0.88, 0.82, 0.72), base_ivory * vec3(1.06, 1.03, 0.96), subtle_age);

	// Volumen anatómico limpio: cresta superior desgastada por sal y sol, zonas inferiores y oquedades en sombra fría-tierra
	float sun_crown = smoothstep(0.42, 0.94, wn.y) * smoothstep(0.9, 4.4, v_world_pos.y - sea_level);
	float underside_ao = smoothstep(0.28, -0.72, wn.y);
	float grime_patch = smoothstep(0.42, 0.80, fbm(v_world_pos.xz * 0.72 + vec2(v_world_pos.y * 0.65, -2.4)));
	vec3 col = mix(base_ivory, base_ivory * vec3(1.08, 1.06, 1.02), sun_crown * 0.28);
	col = mix(col, crevice_tint.rgb * vec3(0.84, 0.86, 0.92), underside_ao * 0.66);
	col = mix(col, crevice_tint.rgb * vec3(0.96, 0.90, 0.80), grime_patch * 0.30);

	// Grietas calcificadas y poros óseos con contraste rico
	col = mix(col, crevice_tint.rgb * 0.48, clamp(hairline_crack * 0.74 + micro_pits * 0.36, 0.0, 0.84));

	// Banda mareal oscura, humedad brillante, algas verdes, percebes y absorción submarina bajo sea_level
	float h_sea = v_world_pos.y - sea_level;
	float wave_n = (vnoise(v_world_pos.xz * 0.95) - 0.5) * 0.36;
	float wet_band = 1.0 - smoothstep(-0.08, 1.48, h_sea + wave_n);
	float algae_band = (1.0 - smoothstep(-0.35, 1.15, h_sea + wave_n * 0.85)) * smoothstep(0.30, 0.72, fbm(v_world_pos.xz * 2.2 + v_world_pos.y * 2.0));
	float barnacle_speck = smoothstep(-0.22, 0.24, h_sea) * (1.0 - smoothstep(0.62, 1.22, h_sea)) * smoothstep(0.60, 0.82, vnoise(v_world_pos.xz * 7.6 + v_world_pos.y * 6.4));
	float sub_absorb = smoothstep(0.02, -1.75, h_sea);

	col = mix(col, col * vec3(0.40, 0.46, 0.50), wet_band * 0.82);
	col = mix(col, algae_tint.rgb * (0.80 + 0.38 * fiber), algae_band * 0.82);
	col = mix(col, vec3(0.56, 0.54, 0.48), barnacle_speck * 0.68);
	col = mix(col, vec3(0.05, 0.13, 0.16), sub_absorb * 0.80);

	float total_wet = clamp(max(wet_band, rain_wetness * 0.75), 0.0, 1.0);
	ALBEDO = col * mix(1.0, 0.84, rain_wetness * (1.0 - wet_band * 0.5));
	NORMAL_MAP = mix(n_coarse, n_fine, 0.45);
	NORMAL_MAP_DEPTH = 1.65;
	ROUGHNESS = clamp(mix(0.78, 0.22, total_wet) + hairline_crack * 0.14 + barnacle_speck * 0.16, 0.20, 0.94);
	SPECULAR = mix(0.26, 0.56, total_wet);
	METALLIC = 0.02;
	AO = clamp(1.0 - underside_ao * 0.50 - hairline_crack * 0.42 - micro_pits * 0.20 - grime_patch * 0.14, 0.28, 1.0);
}
