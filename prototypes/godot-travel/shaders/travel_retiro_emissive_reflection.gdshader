shader_type canvas_item;
render_mode blend_add;
// CORRECCIÓN 03 (Pass 3) — Depth-Synced Additive Nocturnal/Dusk Water Reflection for Retiro Emissives.
// Applies the matching horizontal depth shift so golden glitter columns track POM-shifted windows & braziers!

uniform vec3 tint_color : source_color = vec3(1.0, 0.62, 0.20);
uniform float strength : hint_range(0.0, 2.0) = 0.0;
uniform float wave_amp : hint_range(0.0, 0.04) = 0.007;
uniform float wave_freq = 44.0;
uniform float waterline_uv = 0.888;
uniform bool use_depth_parallax = false;
uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float cam_parallax_uv : hint_range(-0.06, 0.06) = 0.0;
uniform float approach_fan : hint_range(0.0, 0.05) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	if (strength <= 0.005) {
		discard;
	}
	float y_sample = UV.y * (0.95 + UV.y * 0.22);
	vec2 uv = vec2(UV.x, waterline_uv - y_sample);
	if (uv.y <= 0.005 || uv.y >= waterline_uv + 0.02) {
		discard;
	}

	if (use_depth_parallax) {
		float px_local = cam_parallax_uv + (uv.x - 0.5) * approach_fan;
		if (abs(px_local) > 0.00004) {
			float d0 = texture(depth_tex, clamp(uv, vec2(0.0005), vec2(0.9995))).r;
			if (d0 > 0.01) {
				uv.x = clamp(uv.x + px_local * (d0 - depth_pivot) * relief_strength, 0.0005, 0.9995);
			}
		}
	}

	float r1 = sin(UV.y * wave_freq + TIME * 2.8 + UV.x * 19.0);
	float r2 = cos(UV.y * (wave_freq * 1.85) - TIME * 2.1 - UV.x * 31.0) * 0.45;
	uv.x += (r1 + r2) * wave_amp * (0.35 + UV.y * 1.15);

	float glow = 0.0;
	float luma_sum = 0.0;
	float w_sum = 0.0;
	for (int i = -3; i <= 3; i++) {
		float fi = float(i);
		float wt = exp(-fi * fi * 0.19);
		vec2 suv = clamp(uv + vec2(0.0, fi * 0.026), vec2(0.0), vec2(1.0));
		vec4 s = texture(TEXTURE, suv);
		glow += s.a * wt;
		luma_sum += dot(s.rgb, vec3(0.48, 0.38, 0.14)) * s.a * wt;
		w_sum += wt;
	}
	vec4 sl = texture(TEXTURE, clamp(uv + vec2(-0.0045, 0.0), vec2(0.0), vec2(1.0)));
	vec4 sr = texture(TEXTURE, clamp(uv + vec2( 0.0045, 0.0), vec2(0.0), vec2(1.0)));
	glow = glow / w_sum + (sl.a + sr.a) * 0.14;
	float avg_l = (luma_sum / max(0.001, glow * w_sum));
	float mask = glow * clamp(avg_l * 1.65 + 0.30, 0.25, 1.5);
	if (mask <= 0.006) {
		discard;
	}

	float spark = 0.42 + 0.58 * pow(clamp(0.5 + 0.5 * sin(UV.y * wave_freq * 1.55 - TIME * 3.6 + UV.x * 16.0), 0.0, 1.0), 1.35);
	float fade = (1.0 - smoothstep(0.06, 0.86, UV.y)) * smoothstep(0.0, 0.02, UV.y);
	float out_a = clamp(mask * spark * fade * strength * 0.92, 0.0, 0.95);
	vec3 col = mix(tint_color, vec3(1.0, 0.86, 0.54), pow(spark, 2.2) * 0.45);
	COLOR = vec4(col, out_a);
}
