shader_type canvas_item;
// CORRECCIÓN 03 (Pass 3b — HD-2D Living Diorama) — Artifact-Free 3D Z-Depth Relief, Tilt-Shift DOF & Atmosphere for D1/D2/D3.
// Uses a smooth 3-step iterative depth warp with GPU histogram remap (`depth_remap_min..max`) instead of vertical-wall
// POM extrusion — keeping every individual skyline pine tree razor-crisp (ZERO accordion/ribbon smearing!) while
// mountains, ridges & headlands turn gracefully in 3D depth with per-plane DOF blur, depth-graded mist & cloud shadows!

uniform bool use_depth_tex = false;
uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float depth_remap_min : hint_range(0.0, 0.95) = 0.05;
uniform float depth_remap_max : hint_range(0.1, 1.0) = 0.98;
uniform float cam_parallax_uv : hint_range(-0.06, 0.06) = 0.0;
uniform float cam_parallax_y : hint_range(-0.03, 0.03) = 0.0;
uniform float approach_fan : hint_range(0.0, 0.04) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.50;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.85;
uniform float blur_px : hint_range(0.0, 4.0) = 0.0;
uniform float depth_haze_boost : hint_range(0.0, 0.5) = 0.16;
uniform float cloud_shadow_strength : hint_range(0.0, 0.45) = 0.12;
uniform float cloud_speed_mult : hint_range(0.2, 2.0) = 0.8;

uniform vec3 horizon_color : source_color = vec3(0.68, 0.80, 0.87);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform float haze_strength : hint_range(0.0, 0.75) = 0.14;
uniform float valley_mist_strength : hint_range(0.0, 0.65) = 0.14;
uniform float valley_mist_start_v : hint_range(0.2, 0.95) = 0.54;
uniform float rim_strength : hint_range(0.0, 0.8) = 0.22;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float read_remapped_depth(vec2 uv) {
	float raw = texture(depth_tex, uv).r;
	if (raw <= 0.01) {
		return -1.0;
	}
	return clamp((raw - depth_remap_min) / max(0.04, depth_remap_max - depth_remap_min), 0.0, 1.0);
}

float sample_wide_depth(vec2 uv, vec2 px) {
	float c = read_remapped_depth(uv);
	float l = read_remapped_depth(clamp(uv + vec2(-px.x * 5.0, 0.0), vec2(0.0), vec2(1.0)));
	float r = read_remapped_depth(clamp(uv + vec2( px.x * 5.0, 0.0), vec2(0.0), vec2(1.0)));
	float d = read_remapped_depth(clamp(uv + vec2(0.0,  px.y * 4.0), vec2(0.0), vec2(1.0)));
	float w = 0.0;
	float acc = 0.0;
	if (c >= 0.0) { acc += c * 2.0; w += 2.0; }
	if (l >= 0.0) { acc += l; w += 1.0; }
	if (r >= 0.0) { acc += r; w += 1.0; }
	if (d >= 0.0) { acc += d; w += 1.0; }
	return (w > 0.0) ? (acc / w) : -1.0;
}

vec2 sample_relief_uv(vec2 uv, vec2 px) {
	if (!use_depth_tex) {
		return uv;
	}
	float px_local = cam_parallax_uv + (uv.x - 0.5) * approach_fan;
	if (abs(px_local) < 0.00004 && abs(cam_parallax_y) < 0.00004) {
		return uv;
	}
	float d = sample_wide_depth(uv, px);
	if (d < 0.0) {
		return uv;
	}
	vec2 p = vec2(px_local, cam_parallax_y) * relief_strength;
	// Smooth 3-step damped inverse warp — ZERO pine-tree skyline ribbon extrusion!
	for (int i = 0; i < 3; i++) {
		vec2 tuv = clamp(uv + p * (d - depth_pivot), vec2(0.0005), vec2(0.9995));
		float dn = sample_wide_depth(tuv, px);
		if (dn >= 0.0) {
			d = mix(d, dn, 0.55);
		}
	}
	return clamp(uv + p * (d - depth_pivot), vec2(0.0005), vec2(0.9995));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv_f = sample_relief_uv(UV, px);
	vec4 tex = texture(TEXTURE, uv_f);
	if (tex.a < 0.01) {
		discard;
	}

	vec3 col = tex.rgb;
	// Subtle alpha-weighted 5-tap diorama tilt-shift DOF blur (preserves exact opaque silhouette, zero dark halo!)
	if (blur_px > 0.05) {
		vec2 o = px * blur_px;
		vec4 s1 = texture(TEXTURE, clamp(uv_f + vec2( o.x,  o.y * 0.8), vec2(0.0), vec2(1.0)));
		vec4 s2 = texture(TEXTURE, clamp(uv_f + vec2(-o.x,  o.y * 0.8), vec2(0.0), vec2(1.0)));
		vec4 s3 = texture(TEXTURE, clamp(uv_f + vec2( o.x, -o.y * 0.8), vec2(0.0), vec2(1.0)));
		vec4 s4 = texture(TEXTURE, clamp(uv_f + vec2(-o.x, -o.y * 0.8), vec2(0.0), vec2(1.0)));
		float wsum = 1.8 + (s1.a + s2.a + s3.a + s4.a);
		col = (tex.rgb * 1.8 + s1.rgb * s1.a + s2.rgb * s2.a + s3.rgb * s3.a + s4.rgb * s4.a) / wsum;
	}

	float dc = use_depth_tex ? read_remapped_depth(uv_f) : 0.5;
	if (dc < 0.0) {
		dc = 0.5;
	}

	// Soft drifting diagonal cloud shadows across slopes
	if (cloud_shadow_strength > 0.005) {
		float w1 = sin((uv_f.x * 8.0 + uv_f.y * 1.5 - dc * 1.8) - TIME * 0.14 * cloud_speed_mult);
		float w2 = cos((uv_f.x * 4.6 - uv_f.y * 1.0 + 1.3) - TIME * 0.09 * cloud_speed_mult);
		float c_sh = smoothstep(0.20, 0.88, 0.5 + 0.30 * w1 + 0.20 * w2) * cloud_shadow_strength * (1.0 - darkness);
		col = mix(col, col * vec3(0.76, 0.83, 0.92), c_sh);
	}

	// Depth-graded live horizon aerial haze (farther sub-ridges recede deeper into atmospheric mist!)
	float far_d = clamp(1.0 - dc, 0.0, 1.0);
	float h_mix = clamp((haze_strength + far_d * far_d * depth_haze_boost) * (1.0 - darkness * 0.25), 0.0, 0.62);
	col = mix(col, horizon_color, h_mix);

	// Soft luminous valley-base mist pooled behind closer depth planes
	float vm = smoothstep(valley_mist_start_v, 0.92, uv_f.y) * valley_mist_strength * (1.0 - darkness * 0.42);
	col = mix(col, horizon_color * 1.04, clamp(vm, 0.0, 0.46));

	// Delicate backlit crest rim along upper mountain/forest skyline & internal protruding ridge edges
	float a_up = texture(TEXTURE, clamp(uv_f + vec2(0.0, -px.y * 2.5), vec2(0.0), vec2(1.0))).a;
	float crest = smoothstep(0.60, 0.08, a_up) * smoothstep(0.55, 0.12, uv_f.y);
	col = clamp(col + sun_color * crest * rim_strength * mix(0.28, 0.14, darkness), vec3(0.0), vec3(1.0));

	COLOR = vec4(col, tex.a) * v_modulate;
}
