shader_type canvas_item;
// CORRECCIÓN 03 (Pass 3 — HD-2D Living Diorama) — Lightweight 9-Tap Shallow-DOF Bokeh Blur for D7 Foreground Framing Rocks.
// Gives extreme-bottom-edge silhouettes gliding at ~1.44x an unmistakable Octopath Traveler II miniature-lens feel!

uniform float blur_px : hint_range(0.0, 6.0) = 2.6;
uniform float darken_mult : hint_range(0.2, 1.0) = 0.62;
uniform vec3 cool_tint : source_color = vec3(0.46, 0.58, 0.68);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 o = TEXTURE_PIXEL_SIZE * blur_px;
	vec4 c0 = texture(TEXTURE, UV);
	vec4 c1 = texture(TEXTURE, clamp(UV + vec2( o.x,  0.0), vec2(0.0), vec2(1.0)));
	vec4 c2 = texture(TEXTURE, clamp(UV + vec2(-o.x,  0.0), vec2(0.0), vec2(1.0)));
	vec4 c3 = texture(TEXTURE, clamp(UV + vec2( 0.0,  o.y), vec2(0.0), vec2(1.0)));
	vec4 c4 = texture(TEXTURE, clamp(UV + vec2( 0.0, -o.y), vec2(0.0), vec2(1.0)));
	vec4 c5 = texture(TEXTURE, clamp(UV + vec2( o.x * 0.72,  o.y * 0.72), vec2(0.0), vec2(1.0)));
	vec4 c6 = texture(TEXTURE, clamp(UV + vec2(-o.x * 0.72,  o.y * 0.72), vec2(0.0), vec2(1.0)));
	vec4 c7 = texture(TEXTURE, clamp(UV + vec2( o.x * 0.72, -o.y * 0.72), vec2(0.0), vec2(1.0)));
	vec4 c8 = texture(TEXTURE, clamp(UV + vec2(-o.x * 0.72, -o.y * 0.72), vec2(0.0), vec2(1.0)));

	float a = (c0.a * 1.4 + c1.a + c2.a + c3.a + c4.a + (c5.a + c6.a + c7.a + c8.a) * 0.85) / 8.8;
	if (a < 0.012) {
		discard;
	}
	vec3 rgb = (c0.rgb * c0.a * 1.4 + c1.rgb * c1.a + c2.rgb * c2.a + c3.rgb * c3.a + c4.rgb * c4.a
		+ (c5.rgb * c5.a + c6.rgb * c6.a + c7.rgb * c7.a + c8.rgb * c8.a) * 0.85) / max(0.001, a * 8.8);
	float dm = mix(darken_mult, darken_mult * 0.65, darkness);
	rgb = mix(rgb, rgb * cool_tint, 0.36) * dm;
	COLOR = vec4(rgb, a) * v_modulate;
}
