shader_type canvas_item;
// CORRECCIÓN 03 (Pass 2) — Lightweight Multi-Mode Atmospheric & Cove VFX Shader for Retiro del Dragón.
//   mode = 0: Soft drifting volumetric valley mist veil sandwiched BETWEEN D1->D2 and D2->D3 depth planes
//   mode = 1: Animated rising misty spray plume right at the base of the Retiro waterfall
//   mode = 2: Soft translucent turquoise-emerald cove shallows & lagoon glow inside the breakwater arc

uniform int mode = 0;
uniform vec3 tint_color : source_color = vec3(0.76, 0.88, 0.93);
uniform float opacity : hint_range(0.0, 1.0) = 0.24;
uniform float speed : hint_range(0.0, 3.0) = 0.35;
uniform float seed_offset = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.54;
	for (int k = 0; k < 3; k++) {
		s += vnoise(p) * a;
		p = p * 2.03 + vec2(5.2, 9.7);
		a *= 0.48;
	}
	return s;
}

void fragment() {
	vec2 uv = UV;
	float alpha = 0.0;
	vec3 col = tint_color;

	if (mode == 0) {
		// Horizontal drifting volumetric mist band separating D1->D2 or D2->D3
		float ex = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x);
		float ey = smoothstep(0.0, 0.52, uv.y) * smoothstep(1.0, 0.38, uv.y);
		float n1 = fbm(vec2(uv.x * 5.5 - TIME * speed * 0.14 + seed_offset, uv.y * 2.6 + seed_offset));
		float n2 = fbm(vec2(uv.x * 9.8 + TIME * speed * 0.09 - seed_offset, uv.y * 3.8));
		float wisp = smoothstep(0.24, 0.78, n1 * 0.65 + n2 * 0.35);
		alpha = ex * ey * wisp * opacity * (1.0 - darkness * 0.48);
	} else if (mode == 1) {
		// Rising turbulent waterfall plunge spray plume
		vec2 p = (uv - vec2(0.5, 0.72)) * vec2(2.05, 1.45);
		float rad = clamp(1.0 - length(p), 0.0, 1.0);
		float n1 = fbm(vec2(uv.x * 5.2 + sin(TIME * 0.7) * 0.2, uv.y * 4.6 + TIME * speed * 1.45));
		float n2 = vnoise(vec2(uv.x * 11.0 - TIME * 0.35, uv.y * 9.0 + TIME * speed * 2.1));
		float puff = smoothstep(0.22, 0.80, n1 * 0.62 + n2 * 0.38);
		float base_core = exp(-pow(length((uv - vec2(0.5, 0.82)) * vec2(2.4, 3.6)), 2.0)) * 0.65;
		alpha = clamp((pow(rad, 1.35) * puff + base_core) * opacity * (1.0 - darkness * 0.58), 0.0, 0.82);
	} else {
		// Soft sunlit turquoise-emerald cove shallows & lagoon glow inside breakwater bay
		vec2 p = (uv - vec2(0.5, 0.44)) * vec2(2.05, 2.35);
		float rad = clamp(1.0 - length(p), 0.0, 1.0);
		float ripple = fbm(vec2(uv.x * 7.5 + TIME * speed * 0.30, uv.y * 5.5 - TIME * speed * 0.18));
		float caustic = 0.78 + 0.30 * ripple;
		float shape = pow(rad, 1.45) * smoothstep(0.0, 0.22, uv.y);
		alpha = shape * caustic * opacity * (1.0 - darkness * 0.72);
	}
	if (alpha < 0.004) {
		discard;
	}
	COLOR = vec4(col, alpha);
}
