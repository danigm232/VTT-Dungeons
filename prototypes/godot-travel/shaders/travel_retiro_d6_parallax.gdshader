shader_type canvas_item;
// CORRECCIÓN 03 (Pass 3) — Per-Row Ground-Plane Perspective Parallax Shader for D6 Reef Boulders & Foam.
// Separates outer-breakwater boulders (lower UV.y ~ 0.95, faster) from inner-cove boulders (upper UV.y ~ 0.82, slower)
// so the breakwater arc pivots in true 3D depth across the bay while foam stays 100% locked to every rock!

uniform float y_parallax_uv : hint_range(-0.025, 0.025) = 0.0;
uniform float approach_fan : hint_range(0.0, 0.03) = 0.0;
uniform float y_min_uv = 0.818;
uniform float y_max_uv = 0.955;
uniform bool is_foam = false;
uniform float choppiness : hint_range(0.0, 1.5) = 0.25;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float row_t = clamp((UV.y - y_min_uv) / max(0.01, y_max_uv - y_min_uv), 0.0, 1.0) - 0.5;
	float shift_x = (y_parallax_uv + (UV.x - 0.5) * approach_fan) * row_t;
	vec2 uv = vec2(clamp(UV.x + shift_x, 0.0005, 0.9995), UV.y);

	if (is_foam) {
		float t = TIME * (1.2 + choppiness * 0.8);
		float lap = sin(uv.x * 46.0 + t * 1.15) * 0.0020 + cos(uv.x * 92.0 - t * 1.65) * 0.0010;
		uv.y = clamp(uv.y + lap * (0.65 + choppiness * 0.65), 0.0, 1.0);
	}

	vec4 tex = texture(TEXTURE, uv);
	if (tex.a < 0.008) {
		discard;
	}

	if (is_foam) {
		float t = TIME * (1.2 + choppiness * 0.8);
		float is_f = smoothstep(0.70, 0.88, (tex.r + tex.g + tex.b) / 3.0);
		float pulse = 0.84 + 0.16 * sin(uv.x * 34.0 - t * 1.35);
		vec3 col = tex.rgb * tint_color.rgb;
		col = mix(col, col * (1.0 - darkness * 0.62), 1.0 - is_f * 0.35);
		float a = tex.a * mix(0.92, pulse, is_f) * (1.0 - darkness * 0.22);
		COLOR = vec4(col, clamp(a, 0.0, 1.0)) * v_modulate;
	} else {
		// Subtle warm-vs-cool depth separation (outermost boulders pop crisper & slightly deeper!)
		float near_boost = clamp(row_t + 0.5, 0.0, 1.0);
		vec3 col = mix(tex.rgb * vec3(0.94, 0.97, 1.02), tex.rgb * vec3(0.88, 0.91, 0.96), near_boost * 0.35);
		COLOR = vec4(col, tex.a) * v_modulate;
	}
}
