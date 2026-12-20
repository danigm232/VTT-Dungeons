shader_type canvas_item;
// CORRECCIÓN 03 (Pass 3) — Depth-Synced HD-2D Rippled Bay Water Reflection Shader for Retiro del Dragón.
// Optionally reads `depth_tex` + `cam_parallax_uv` so waterfall, temple & headland reflections stay
// 100% locked horizontally beneath their POM-shifted landmarks during strong lateral parallax panning!

uniform vec4 water_tint : source_color = vec4(0.10, 0.34, 0.44, 0.72);
uniform float wave_amp : hint_range(0.0, 0.04) = 0.0085;
uniform float wave_freq = 36.0;
uniform float waterline_uv = 0.888;
uniform float reflection_strength : hint_range(0.0, 1.5) = 0.85;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform bool use_depth_parallax = false;
uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float cam_parallax_uv : hint_range(-0.06, 0.06) = 0.0;
uniform float approach_fan : hint_range(0.0, 0.05) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	float reflection_top = waterline_uv;
	float y_sample = UV.y * (1.0 + UV.y * 0.25);
	vec2 uv = vec2(UV.x, reflection_top - y_sample);
	if (uv.y <= 0.008 || uv.y >= reflection_top + 0.01) {
		discard;
	}

	if (use_depth_parallax) {
		float px_local = cam_parallax_uv + (uv.x - 0.5) * approach_fan;
		if (abs(px_local) > 0.00004) {
			float d0 = texture(depth_tex, clamp(uv, vec2(0.0005), vec2(0.9995))).r;
			if (d0 > 0.01) {
				float u1 = clamp(uv.x + px_local * (d0 - depth_pivot) * relief_strength, 0.0005, 0.9995);
				float d1 = texture(depth_tex, vec2(u1, uv.y)).r;
				float de = (d1 > 0.01) ? mix(d0, d1, 0.6) : d0;
				uv.x = clamp(uv.x + px_local * (de - depth_pivot) * relief_strength, 0.0005, 0.9995);
			}
		}
	}

	float r1 = sin(UV.y * wave_freq + TIME * 2.4 + UV.x * 18.0);
	float r2 = cos(UV.y * (wave_freq * 2.15) - TIME * 1.8 - UV.x * 29.0) * 0.42;
	float r3 = sin(UV.y * (wave_freq * 3.8) + TIME * 3.1 + UV.x * 47.0) * 0.16;
	float wave = r1 + r2 + r3;
	uv.x += wave * wave_amp * (0.28 + UV.y * 1.15);

	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	if (tex.a < 0.08) {
		discard;
	}

	vec4 tex_b = texture(TEXTURE, clamp(uv + vec2(0.0, -0.009), vec2(0.0), vec2(1.0)));
	vec3 ref_rgb = mix(tex.rgb, tex_b.rgb, 0.35 * tex_b.a);

	vec3 night_mul = mix(vec3(0.84, 0.88, 0.92), vec3(0.18, 0.26, 0.40), darkness);
	ref_rgb *= night_mul;

	float sea_mix = clamp(0.24 + UV.y * 0.56 + darkness * 0.18, 0.0, 0.86);
	vec3 col = mix(ref_rgb, water_tint.rgb, sea_mix);

	float trough = 0.78 + 0.22 * (0.5 + 0.5 * r1);
	float glint = pow(clamp(0.5 + 0.5 * (r1 * 0.65 + r2), 0.0, 1.0), 5.0) * 0.12 * (1.0 - UV.y) * (1.0 - darkness * 0.65);
	col = col * trough + mix(water_tint.rgb * 1.25, vec3(0.75, 0.90, 0.96), 0.35) * glint;

	float edge_x = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.96, 1.0, UV.x));
	float fade_y = (1.0 - smoothstep(0.08, 0.86, UV.y)) * smoothstep(0.0, 0.025, uv.y);
	float rip_mask = mix(1.0, 0.52 + 0.48 * smoothstep(-0.6, 0.55, r1 + r2 * 0.5), smoothstep(0.12, 0.72, UV.y));
	float out_a = clamp(tex.a * water_tint.a * reflection_strength * fade_y * edge_x * rip_mask, 0.0, 0.82);
	COLOR = vec4(col, out_a);
}
