shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D source_tex : source_color, filter_linear_mipmap;
uniform vec4 source_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 source_pixels = vec2(256.0);
uniform vec4 visible_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 body_aspect = vec2(0.58, 1.0);
uniform bool flip_h = false;
uniform int effect_bits = 0;
uniform float clock = 0.0;
uniform float intensity = 0.85;
uniform vec4 weights_a = vec4(1.0);
uniform vec4 weights_b = vec4(1.0);
uniform float fear_weight = 1.0;
uniform vec4 weights_c = vec4(0.0);
uniform vec4 weights_d = vec4(0.0);
uniform vec2 head_anchor = vec2(0.5, 0.12);
uniform float inherited_alpha = 1.0;
uniform int treatment = 2;
uniform vec2 padding = vec2(0.06);
uniform bool bound_mesh = false;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float mineral_edges(vec2 p) {
	vec2 cell = floor(p), f = fract(p);
	float nearest = 10.0, second = 10.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 point = offset + vec2(hash(cell + offset), hash(cell + offset + vec2(41.7, 13.9))) - f;
			float d = dot(point, point);
			if (d < nearest) { second = nearest; nearest = d; }
			else if (d < second) { second = d; }
		}
	}
	return second - nearest;
}
vec4 source(vec2 uv) {
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return vec4(0.0);
	vec2 half_px = 0.5 / max(source_pixels, vec2(1.0));
	return texture(source_tex, source_region.xy + clamp(uv, half_px, 1.0 - half_px) * source_region.zw);
}
void vertex() {
	if (!bound_mesh) {
		vec3 up = normalize(MODEL_MATRIX[1].xyz);
		vec3 right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		vec3 back = normalize(cross(right, up));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
			vec4(back, 0.0),
			MODEL_MATRIX[3]
		);
	}
}
void fragment() {
	vec2 uv = UV * (1.0 + 2.0 * padding) - padding;
	if (flip_h) uv.x = 1.0 - uv.x;
	vec4 original = source(uv);
	float a = original.a;
	vec2 px = 1.8 / max(source_pixels, vec2(1.0));
	float outer = max(
		max(source(uv + vec2(px.x, 0.0)).a, source(uv - vec2(px.x, 0.0)).a),
		max(source(uv + vec2(0.0, px.y)).a, source(uv - vec2(0.0, px.y)).a)
	);
	float rim = max(outer - a, 0.0);
	if (treatment == 0) a = 0.0;
	if (treatment == 1) rim = 0.0;

	// Aspect-corrected body coordinates so patterns & head masks fit EVERY anatomy proportionally!
	vec2 q = (uv - visible_bounds.xy) / max(visible_bounds.zw, vec2(0.001));
	vec2 asp = vec2(clamp(body_aspect.x, 0.30, 2.60), 1.0);
	vec2 p = q * asp;
	float grain = noise(p * 42.0);
	float cloud = noise(p * 8.0 + vec2(0.0, clock * 0.16));
	vec2 head = (q - head_anchor) * asp;
	float head_mask = 1.0 - smoothstep(0.09, 0.19, length(head));

	vec3 color = vec3(0.0);
	float coverage = 0.0;

	// 1: Poisoned (venomous green veins + toxic rim)
	if ((effect_bits & 1) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float veins = pow(1.0 - abs(sin(p.x * 46.0 + noise(p * 14.0) * 9.0 + p.y * 15.0)), 14.0);
		float stain = smoothstep(0.36, 0.74, cloud) * 0.34;
		float k = (veins * 0.85 + stain) * a;
		color += vec3(0.24, 0.78, 0.10) * k + vec3(0.42, 0.94, 0.18) * rim * 0.85;
		coverage += k + rim * 0.85;
		color = mix(prev_c, color, weights_a.x);
		coverage = mix(prev_k, coverage, weights_a.x);
	}
	// 4: Frosted (crystalline ice facets + glacial rim)
	if ((effect_bits & 4) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float facets = pow(1.0 - abs(sin(p.x * 68.0 + p.y * 52.0)), 12.0) * smoothstep(0.42, 0.88, grain);
		float k = (facets * 0.88 + smoothstep(0.56, 0.82, cloud) * 0.28) * a;
		color += vec3(0.26, 0.74, 0.98) * k + vec3(0.62, 0.94, 1.0) * rim * 0.95;
		coverage += k + rim * 0.95;
		color = mix(prev_c, color, weights_a.z);
		coverage = mix(prev_k, coverage, weights_a.z);
	}
	// 8: Burned (charred ember cracks + rising hot glow)
	if ((effect_bits & 8) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float cracks = pow(1.0 - abs(sin(p.x * 58.0 + noise(p * 11.0) * 13.0)), 15.0);
		float pulse = 0.65 + 0.25 * sin(clock * 3.5 + p.y * 8.0);
		float k = (0.28 + grain * 0.20) * a;
		color += mix(original.rgb * 0.18, vec3(1.0, 0.34, 0.04), cracks * pulse) * k + vec3(1.0, 0.45, 0.08) * rim * 0.78;
		coverage += k + rim * 0.78;
		color = mix(prev_c, color, weights_a.w);
		coverage = mix(prev_k, coverage, weights_a.w);
	}
	// 16: Cursed (deep necrotic purple veins + dark violet aura)
	if ((effect_bits & 16) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float veins = pow(1.0 - abs(sin(p.x * 48.0 + noise(p * 9.0) * 11.0 + p.y * 18.0)), 18.0);
		float k = veins * a * 0.88;
		color += vec3(0.14, 0.03, 0.24) * k + vec3(0.56, 0.22, 0.78) * rim * 0.72;
		coverage += k + rim * 0.72;
		color = mix(prev_c, color, weights_b.x);
		coverage = mix(prev_k, coverage, weights_b.x);
	}
	// 32: Invisible (ethereal cyan shimmer rim)
	if ((effect_bits & 32) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float k = rim * (0.68 + 0.18 * sin(p.y * 22.0 + clock * 1.6));
		color += vec3(0.42, 0.84, 0.96) * k;
		coverage += k;
		color = mix(prev_c, color, weights_b.y);
		coverage = mix(prev_k, coverage, weights_b.y);
	}
	// 64: Paralysed (crackling electric arcs along body contour)
	if ((effect_bits & 64) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float lightning = pow(1.0 - abs(sin(p.x * 34.0 + floor(p.y * 24.0 + clock * 3.0) * 1.9)), 20.0);
		float k = lightning * a * (0.78 + 0.16 * sin(clock * 4.0));
		color += vec3(0.32, 0.68, 1.0) * k + vec3(0.48, 0.82, 1.0) * rim * 0.88;
		coverage += k + rim * 0.88;
		color = mix(prev_c, color, weights_b.z);
		coverage = mix(prev_k, coverage, weights_b.z);
	}
	// 128: Charmed (rose-magenta hypnotic weave + rim)
	if ((effect_bits & 128) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float knot = pow(0.5 + 0.5 * cos(p.y * 32.0 + p.x * 10.0 - clock * 0.8), 8.0);
		float k = (knot * 0.28) * a + rim * 0.84;
		color += vec3(0.94, 0.28, 0.60) * k;
		coverage += k;
		color = mix(prev_c, color, weights_b.w);
		coverage = mix(prev_k, coverage, weights_b.w);
	}
	// 256: Frightened (brooding violet-indigo shadow mist + rim)
	if ((effect_bits & 256) != 0) {
		vec3 prev_c = color; float prev_k = coverage;
		float k = (smoothstep(0.38, 0.72, cloud) * 0.30) * a + rim * 0.62;
		color += vec3(0.32, 0.16, 0.56) * k;
		coverage += k;
		color = mix(prev_c, color, fear_weight);
		coverage = mix(prev_k, coverage, fear_weight);
	}
	// 512: Blinded (dark eye-band across real head_anchor)
	if ((effect_bits & 512) != 0) {
		float band = exp(-pow((head.y - 0.012) * 32.0, 2.0)) * head_mask;
		float k = band * a * 0.88 * weights_c.x;
		color += vec3(0.06, 0.05, 0.12) * k + vec3(0.62, 0.44, 0.82) * rim * head_mask * 0.55 * weights_c.x;
		coverage += k + rim * head_mask * 0.55 * weights_c.x;
	}
	// 1024: Deafened (resonant sonic arcs flanking real head_anchor)
	if ((effect_bits & 1024) != 0) {
		float arcs = pow(0.5 + 0.5 * sin(length(head * vec2(1.4, 1.0)) * 96.0 - clock * 2.2), 10.0);
		float side = smoothstep(0.035, 0.085, abs(head.x)) * head_mask;
		float k = (a * 0.28 + rim * 0.95) * side * arcs * weights_c.y;
		color += vec3(0.88, 0.74, 0.26) * k;
		coverage += k;
	}
	// 2048: Stunned (spinning golden vortex around real head_anchor)
	if ((effect_bits & 2048) != 0) {
		float spiral = pow(0.5 + 0.5 * cos(atan(head.y, head.x) * 3.0 + length(head) * 82.0 - clock * 2.8), 12.0);
		float k = (spiral * 0.65 * a + rim * 0.72) * head_mask * weights_c.z;
		color += vec3(1.0, 0.76, 0.22) * k;
		coverage += k;
	}
	// 4096: Unconscious (muted cold slate tint)
	if ((effect_bits & 4096) != 0) {
		float k = (a * 0.22 + rim * 0.34) * (0.85 + 0.08 * sin(clock * 1.2)) * weights_c.w;
		color += vec3(0.20, 0.30, 0.44) * k;
		coverage += k;
	}
	// 8192: Exhaustion (desaturated sepia fatigue grain)
	if ((effect_bits & 8192) != 0) {
		float k = a * (grain * 0.16 + smoothstep(0.42, 0.75, cloud) * 0.22) * weights_d.x;
		color += vec3(0.39, 0.30, 0.24) * k;
		coverage += k;
	}
	// 16384: Incapacitated (pale lavender haze)
	if ((effect_bits & 16384) != 0) {
		float k = (a * 0.14 + rim * 0.32) * weights_d.y;
		color += vec3(0.50, 0.40, 0.58) * k;
		coverage += k;
	}
	// 32768: Prone (earthy dust along lower body)
	if ((effect_bits & 32768) != 0) {
		float ground = smoothstep(0.62, 0.95, q.y);
		float k = (a * 0.16 + rim * 0.34) * ground * weights_d.z;
		color += vec3(0.56, 0.46, 0.30) * k;
		coverage += k;
	}
	// 65536: Hidden (stealth shadow veil)
	if ((effect_bits & 65536) != 0) {
		float k = (a * 0.22 * cloud + rim * 0.22) * weights_d.w;
		color += vec3(0.12, 0.20, 0.24) * k;
		coverage += k;
	}
	// 2: Petrified (highest-priority stone surface with aspect-true mineral cracks)
	if ((effect_bits & 2) != 0) {
		float cracks = 1.0 - smoothstep(0.008, 0.034, mineral_edges(p * 18.0));
		float grey = dot(original.rgb, vec3(0.3, 0.59, 0.11));
		float k = a * 0.97 + rim * 0.55;
		vec3 mineral = mix(vec3(0.46, 0.49, 0.47) * (grey + 0.4) * (0.88 + grain * 0.17), vec3(0.10, 0.13, 0.14), cracks * 0.72);
		color = mix(color, mineral * k, weights_a.y);
		coverage = mix(coverage, k, weights_a.y);
	}

	float effective_alpha = max(inherited_alpha, weights_b.y * 0.65);
	coverage = clamp(coverage, 0.0, 0.98) * intensity * effective_alpha;
	if (coverage < 0.005) discard;
	ALBEDO = clamp(color / max(coverage / max(intensity * effective_alpha, 0.001), 0.001), vec3(0.0), vec3(1.0));
	ALPHA = coverage;
}
