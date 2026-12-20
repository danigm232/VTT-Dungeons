shader_type canvas_item;
render_mode blend_add;
// CORRECCIÓN 03 (Pass 3 — HD-2D Living Diorama) — Inter-Plane Additive Volumetric God Rays & Floating Bokeh Motes.
//   mode = 0: Slanted volumetric sunlit/moonlit crepuscular shafts sandwiched BETWEEN D1->D2 and D2->D4
//             (so Temple A5 & basalt cliffs physically occlude glowing light beams behind them during panning!)
//   mode = 1: Delicate drifting sunlit sea-spray / golden diorama bokeh motes floating between D5 pier & D6 rocks!

uniform int mode = 0;
uniform vec3 tint_color : source_color = vec3(1.0, 0.93, 0.76);
uniform float opacity : hint_range(0.0, 1.0) = 0.24;
uniform float ray_slope : hint_range(-1.2, 1.2) = -0.42;
uniform float speed : hint_range(0.0, 3.0) = 0.35;
uniform float seed_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void fragment() {
	if (opacity <= 0.004) {
		discard;
	}
	vec2 uv = UV;
	float alpha = 0.0;
	vec3 col = tint_color;

	if (mode == 0) {
		float ex = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x);
		float ey = smoothstep(0.0, 0.16, uv.y) * pow(1.0 - smoothstep(0.36, 0.98, uv.y), 1.15);
		float coord = uv.x * 11.5 + uv.y * ray_slope * 5.2 + seed_offset;
		float b1 = max(0.0, sin(coord + TIME * speed * 0.22));
		float b2 = max(0.0, cos(coord * 0.56 - TIME * speed * 0.14 + 1.7));
		float b3 = 0.68 + 0.32 * sin(coord * 1.95 - TIME * speed * 0.31);
		float shaft = pow(b1 * b2, 1.32) * b3;
		float glow = shaft * 1.35 + pow(b2, 2.2) * 0.22;
		alpha = ex * ey * glow * opacity;
	} else {
		// Soft tiled grid of gently drifting glowing bokeh motes (zero particle-node overhead!)
		vec2 grid = vec2(26.0, 7.0);
		vec2 p = uv * grid + vec2(TIME * speed * 0.18 + seed_offset, -TIME * speed * 0.12);
		vec2 id = floor(p);
		vec2 f = fract(p) - 0.5;
		float rnd = hash21(id + seed_offset * 3.1);
		if (rnd > 0.64) {
			float r2 = hash21(id * 1.7 + 9.2);
			float r3 = hash21(id * 2.3 + 4.7);
			vec2 jitter = vec2(sin(TIME * (0.6 + r2) + rnd * 18.0) * 0.22, cos(TIME * (0.5 + r3) + r2 * 14.0) * 0.22);
			vec2 d = (f - jitter) * vec2(1.0, grid.x / grid.y * 0.32);
			float radius = mix(0.055, 0.135, r2);
			float dist = length(d) / radius;
			if (dist < 1.0) {
				float twinkle = 0.45 + 0.55 * sin(TIME * (1.8 + r3 * 2.2) + rnd * 25.0);
				float ex = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
				float ey = smoothstep(0.0, 0.20, uv.y) * smoothstep(1.0, 0.80, uv.y);
				alpha = pow(1.0 - dist, 2.1) * twinkle * ex * ey * opacity;
			}
		}
	}

	if (alpha <= 0.004) {
		discard;
	}
	COLOR = vec4(col, clamp(alpha, 0.0, 0.90));
}
