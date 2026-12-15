shader_type canvas_item;
// CORRECCIÓN 03 — Retiro del Dragón 2.5D Continuous 3D-Depth Relief Shader (100% 2D, 0 Node3D).
// Samples real linear 3D world-Z depth (`v4_retiro_d4_depth.png`, 0=far inland .. 1=near sea)
// captured pixel-aligned from `prototypes/godot-retiro/scenes/main.tscn` so Temple A5, terraces,
// staircases, basalt sea cliffs, waterfall & expanded beach shift smoothly in continuous 3D depth
// WITHOUT ever detaching staircases or foundations from their rock base!

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform float cam_parallax_uv : hint_range(-0.04, 0.04) = 0.0;
uniform float depth_pivot : hint_range(0.0, 1.0) = 0.62;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;
uniform float haze_amount : hint_range(0.0, 0.6) = 0.16;
uniform vec3 haze_color : source_color = vec3(0.66, 0.78, 0.87);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float waterfall_anim_strength : hint_range(0.0, 1.0) = 0.34;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// 2-step refined inverse parallax sampling using edge-dilated 3D Z-depth map:
	// Nearer cliffs (d > pivot) shift opposite camera motion; deeper recesses (d < pivot) lag behind smoothly.
	float d0 = texture(depth_tex, UV).r;
	float shift0 = cam_parallax_uv * (d0 - depth_pivot) * relief_strength;
	vec2 uv1 = clamp(UV + vec2(shift0, 0.0), vec2(0.0005), vec2(0.9995));
	float d1 = texture(depth_tex, uv1).r;
	float d_eff = mix(d0, d1, 0.55);
	float shift_f = cam_parallax_uv * (d_eff - depth_pivot) * relief_strength;
	vec2 uv_f = clamp(UV + vec2(shift_f, 0.0), vec2(0.0005), vec2(0.9995));

	vec4 col = texture(TEXTURE, uv_f);
	if (col.a < 0.01) {
		discard;
	}

	// Subtle animated downward cascade shimmer strictly on the bright cool-white waterfall pixels (x ~ 0.25..0.38)
	if (waterfall_anim_strength > 0.01 && uv_f.x > 0.22 && uv_f.x < 0.42 && uv_f.y > 0.35 && uv_f.y < 0.95) {
		float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float cool_white = smoothstep(0.54, 0.78, luma) * smoothstep(-0.02, 0.10, col.b - col.r * 0.88);
		if (cool_white > 0.02) {
			float s1 = sin(uv_f.y * 145.0 - TIME * 7.8 + uv_f.x * 92.0) * 0.5 + 0.5;
			float s2 = sin(uv_f.y * 230.0 - TIME * 11.4 - uv_f.x * 160.0) * 0.5 + 0.5;
			float shimmer = (s1 * 0.62 + s2 * 0.38 - 0.46) * cool_white * waterfall_anim_strength * (1.0 - darkness * 0.45);
			col.rgb = clamp(col.rgb + vec3(shimmer * 0.16, shimmer * 0.22, shimmer * 0.26), vec3(0.0), vec3(1.0));
		}
	}

	// Real 3D depth-graded opaque atmospheric perspective (deep recesses soften subtly into marine air; alpha strictly preserved!)
	float far_depth = clamp(1.0 - d_eff, 0.0, 1.0);
	float haze_w = clamp(far_depth * far_depth * haze_amount * (1.0 - darkness * 0.50), 0.0, 0.28);
	vec3 graded = mix(col.rgb, haze_color, haze_w);

	// Crisp foreground cliff micro-contrast boost so near basalt planes pop cleanly ahead of recessed terraces
	float near_pop = smoothstep(0.72, 0.98, d_eff) * 0.06 * (1.0 - darkness * 0.55);
	graded = clamp((graded - vec3(0.45)) * (1.0 + near_pop) + vec3(0.45), vec3(0.0), vec3(1.0));

	COLOR = vec4(graded, col.a) * v_modulate;
}
