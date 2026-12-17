shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Kelp submarino con vaivén suave en GPU (anclado en UV.y = 0, libre en UV.y = 1)
uniform sampler2D frond_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(0.24, 0.48, 0.32, 1.0);
uniform float sway_strength = 0.14;
uniform float sway_speed = 1.05;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float pin = clamp(UV.y, 0.0, 1.0);
	float flex = pin * pin;
	float phase = wp.x * 0.55 + wp.z * 0.47;
	VERTEX.x += sin(TIME * sway_speed + phase + pin * 2.8) * sway_strength * flex;
	VERTEX.z += cos(TIME * sway_speed * 0.82 - phase + pin * 2.3) * sway_strength * 0.72 * flex;
}

void fragment() {
	vec4 tex = texture(frond_tex, v_uv);
	if (tex.a < 0.42) { discard; }
	float grad = mix(0.68, 1.24, clamp(v_uv.y, 0.0, 1.0));
	ALBEDO = tex.rgb * tint_color.rgb * grad * 2.1;
	ROUGHNESS = 0.36;
	SPECULAR = 0.32;
	EMISSION = tint_color.rgb * 0.06 * v_uv.y;
}
