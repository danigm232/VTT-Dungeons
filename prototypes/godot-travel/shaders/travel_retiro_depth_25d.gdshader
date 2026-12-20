shader_type canvas_item;
// CORRECCIÓN 03 (Pass 3b — HD-2D Living Diorama) — Retiro del Dragón 2.5D Smooth Iterative Relief Shader.
// Replaces vertical-wall POM extrusion with a 4-step smoothed-depth inverse warp (ZERO thin-rock/tree brick
// smearing, 100% locked with `travel_retiro_emissive_depth_25d.gdshader`!), vertical pitch parallax,
// approach perspective fan, Contact AO, directional sun/moon sculpting, cloud shadows & animated waterfall!

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float cam_parallax_uv : hint_range(-0.06, 0.06) = 0.0;
uniform float cam_parallax_y : hint_range(-0.03, 0.03) = 0.0;
uniform float approach_fan : hint_range(0.0, 0.05) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;
uniform float haze_amount : hint_range(0.0, 0.6) = 0.20;
uniform vec3 haze_color : source_color = vec3(0.62, 0.76, 0.85);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.80);
uniform float light_dir_x : hint_range(-1.0, 1.0) = -0.35;
uniform float warm_graze : hint_range(0.0, 1.0) = 0.15;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.35;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_shadow_strength : hint_range(0.0, 0.5) = 0.16;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float waterfall_anim_strength : hint_range(0.0, 1.0) = 0.56;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float sample_smooth_depth(vec2 uv, vec2 px) {
	float c = texture(depth_tex, uv).r;
	float l = texture(depth_tex, clamp(uv + vec2(-px.x * 2.5, 0.0), vec2(0.0), vec2(1.0))).r;
	float r = texture(depth_tex, clamp(uv + vec2( px.x * 2.5, 0.0), vec2(0.0), vec2(1.0))).r;
	float u = texture(depth_tex, clamp(uv + vec2(0.0, -px.y * 2.0), vec2(0.0), vec2(1.0))).r;
	float d = texture(depth_tex, clamp(uv + vec2(0.0,  px.y * 2.0), vec2(0.0), vec2(1.0))).r;
	float w = 2.0;
	float acc = c * 2.0;
	if (l > 0.01) { acc += l; w += 1.0; }
	if (r > 0.01) { acc += r; w += 1.0; }
	if (u > 0.01) { acc += u; w += 1.0; }
	if (d > 0.01) { acc += d; w += 1.0; }
	return acc / w;
}

vec2 compute_relief_uv(vec2 uv, vec2 px, float p_x, float p_y, float fan, float pivot, float strength) {
	float px_local = p_x + (uv.x - 0.5) * fan;
	if (abs(px_local) < 0.00004 && abs(p_y) < 0.00004) {
		return uv;
	}
	vec2 p = vec2(px_local, p_y) * strength;
	float d = sample_smooth_depth(uv, px);
	if (d <= 0.01) {
		return uv;
	}
	// 4-step damped fixed-point iteration: crisp continuous parallax on stairs/temple/cliffs with ZERO brick extrusion!
	for (int i = 0; i < 4; i++) {
		vec2 tuv = clamp(uv + p * (d - pivot), vec2(0.0005), vec2(0.9995));
		float dn = sample_smooth_depth(tuv, px);
		if (dn > 0.01) {
			d = mix(d, dn, 0.58);
		}
	}
	return clamp(uv + p * (d - pivot), vec2(0.0005), vec2(0.9995));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv_f = compute_relief_uv(UV, px, cam_parallax_uv, cam_parallax_y, approach_fan, depth_pivot, relief_strength);
	vec4 col = texture(TEXTURE, uv_f);
	if (col.a < 0.01) {
		discard;
	}

	float dc = texture(depth_tex, uv_f).r;

	// Real-time depth-discontinuity Contact AO (SSAO-like crease shading along cliff ledges & terraces)
	float dl1 = texture(depth_tex, uv_f + vec2(-px.x * 2.8, 0.0)).r;
	float dr1 = texture(depth_tex, uv_f + vec2( px.x * 2.8, 0.0)).r;
	float du1 = texture(depth_tex, uv_f + vec2(0.0, -px.y * 2.8)).r;
	float dd1 = texture(depth_tex, uv_f + vec2(0.0,  px.y * 2.8)).r;
	float dl2 = texture(depth_tex, uv_f + vec2(-px.x * 6.5, -px.y * 3.0)).r;
	float dr2 = texture(depth_tex, uv_f + vec2( px.x * 6.5,  px.y * 3.0)).r;

	float occ = 0.0;
	occ += clamp((dl1 - dc - 0.020) * 4.0, 0.0, 1.0);
	occ += clamp((dr1 - dc - 0.020) * 4.0, 0.0, 1.0);
	occ += clamp((du1 - dc - 0.020) * 3.4, 0.0, 1.0);
	occ += clamp((dd1 - dc - 0.020) * 4.6, 0.0, 1.0);
	occ += clamp((dl2 - dc - 0.038) * 2.6, 0.0, 1.0) * 0.72;
	occ += clamp((dr2 - dc - 0.038) * 2.6, 0.0, 1.0) * 0.72;
	float ao = clamp(occ * 0.25 * ao_strength, 0.0, 0.50);

	// Smooth depth-gradient pseudo-normal for live directional sun/moon sculpting & raking rim light
	float gx = (dr1 - dl1);
	float gy = (dd1 - du1);
	vec3 n3 = normalize(vec3(-gx * 18.0, -gy * 13.0, 1.0));
	vec3 ldir = normalize(vec3(light_dir_x * 0.85 - 0.22, -0.58, 0.56));
	float ndl = dot(n3, ldir);
	float lit_boost = smoothstep(0.16, 0.86, ndl);
	float shadow_side = smoothstep(0.24, -0.52, ndl);
	float a_up = texture(TEXTURE, clamp(uv_f + vec2(0.0, -px.y * 2.2), vec2(0.0), vec2(1.0))).a;
	float crest_rim = smoothstep(0.65, 0.05, a_up) * smoothstep(0.18, 0.75, dc);
	float edge_rim = clamp(max(0.0, dc - min(dl1, dr1)) * 4.8, 0.0, 1.0) * (0.45 + 0.55 * lit_boost);

	vec3 graded = col.rgb;
	vec3 ao_tint = mix(vec3(0.07, 0.12, 0.19), vec3(0.03, 0.06, 0.12), darkness);
	graded = mix(graded, graded * 0.38 + ao_tint * 0.28, ao);
	vec3 cool_shadow = mix(vec3(0.16, 0.25, 0.38), vec3(0.06, 0.11, 0.22), darkness);
	graded = mix(graded, graded * 0.78 + cool_shadow * 0.12, shadow_side * (0.34 - darkness * 0.10));

	// Soft drifting diagonal cloud shadows sweeping across the sunlit sanctuary diorama
	float c_sh = 0.0;
	if (cloud_shadow_strength > 0.005) {
		float w1 = sin((uv_f.x * 9.5 + uv_f.y * 1.8 - dc * 1.4) - TIME * 0.14);
		float w2 = cos((uv_f.x * 5.2 - uv_f.y * 1.1 + 2.1) - TIME * 0.09);
		c_sh = smoothstep(0.18, 0.88, 0.5 + 0.30 * w1 + 0.20 * w2) * cloud_shadow_strength * (1.0 - darkness);
	}
	float sun_gain = (0.14 + warm_graze * 0.24) * (1.0 - darkness * 0.65) * (1.0 - c_sh * 1.6);
	graded = mix(graded, graded * (1.0 + sun_gain) + sun_color * (sun_gain * 0.38), lit_boost * 0.74);
	graded = mix(graded, graded * vec3(0.76, 0.82, 0.90), c_sh);

	float total_rim = clamp((crest_rim * 0.88 + edge_rim * 0.68) * (0.30 + rim_strength * 0.74 + warm_graze * 0.48), 0.0, 0.68);
	graded += sun_color * total_rim * mix(0.24, 0.16, darkness);

	// Dual-speed animated waterfall cascade ribbons (exact measured UV bounds u=0.350..0.398, v=0.465..0.855)
	if (waterfall_anim_strength > 0.01 && uv_f.x > 0.350 && uv_f.x < 0.398 && uv_f.y > 0.465 && uv_f.y < 0.855) {
		float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float cool_white = smoothstep(0.42, 0.72, luma) * smoothstep(-0.04, 0.08, col.b - col.r * 0.86);
		if (cool_white > 0.02) {
			float s1 = sin(uv_f.y * 165.0 - TIME * 8.4 + sin(uv_f.x * 240.0) * 1.4) * 0.5 + 0.5;
			float s2 = sin(uv_f.y * 280.0 - TIME * 12.6 - uv_f.x * 320.0) * 0.5 + 0.5;
			float streak = pow(s1 * 0.62 + s2 * 0.38, 1.35);
			float plunge = smoothstep(0.75, 0.84, uv_f.y) * (0.55 + 0.45 * sin(uv_f.x * 420.0 + TIME * 14.0));
			vec3 wf_tint = mix(vec3(0.84, 0.96, 1.0), mix(vec3(0.58, 0.74, 0.92), sun_color, warm_graze * 0.55), darkness * 0.55 + warm_graze * 0.30);
			float wf_add = (streak * 0.32 + plunge * 0.42 - 0.10) * cool_white * waterfall_anim_strength;
			graded = clamp(graded + wf_tint * wf_add, vec3(0.0), vec3(1.0));
		}
	}

	// Real 3D depth-graded opaque aerial perspective (deeper Observatory & west dome recede crisply into haze!)
	float far_depth = clamp(1.0 - dc, 0.0, 1.0);
	float haze_w = clamp(far_depth * far_depth * haze_amount * (1.0 - darkness * 0.38), 0.0, 0.36);
	graded = mix(graded, haze_color, haze_w);

	float near_pop = smoothstep(0.68, 0.98, dc) * 0.11 * (1.0 - darkness * 0.45);
	graded = clamp((graded - vec3(0.42)) * (1.0 + near_pop) + vec3(0.42), vec3(0.0), vec3(1.0));

	COLOR = vec4(graded, col.a) * v_modulate;
}
