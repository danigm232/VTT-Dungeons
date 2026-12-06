shader_type canvas_item;

uniform vec4 zenith_color : source_color = vec4(0.14, 0.34, 0.58, 1.0);
uniform vec4 mid_sky_color : source_color = vec4(0.40, 0.62, 0.78, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.82, 0.90, 0.93, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform vec2 celestial_uv = vec2(0.72, 0.28);
uniform float celestial_radius = 0.022;
uniform float celestial_glow = 0.62;
uniform float aspect_ratio = 2.708;
uniform float star_strength : hint_range(0.0, 1.0) = 0.0;
uniform float overcast_amount : hint_range(0.0, 1.0) = 0.08;
uniform float storm_deck : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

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

float storm_fbm(vec2 p) {
	float s = 0.0;
	float a = 0.55;
	for (int k = 0; k < 3; k++) {
		s += vnoise(p) * a;
		p = p * vec2(2.1, 1.85) + vec2(7.3, 4.1);
		a *= 0.48;
	}
	return s;
}

void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	// Smooth 3-stop Rayleigh atmospheric gradient (no banding, no flat sky slab)
	vec3 upper = mix(zenith_color.rgb, mid_sky_color.rgb, smoothstep(0.0, 0.52, v));
	vec3 sky = mix(upper, horizon_color.rgb, smoothstep(0.42, 0.96, v));

	// Warm horizon scattering & subtle marine mist veil near sea line
	float hor_band = smoothstep(0.62, 1.0, v);
	float sun_horiz = exp(-abs(UV.x - celestial_uv.x) * 2.6) * hor_band;
	sky = mix(sky, mix(horizon_color.rgb, sun_color.rgb, 0.32), sun_horiz * 0.38 * (1.0 - overcast_amount * 0.7));
	sky = mix(sky, horizon_color.rgb * 1.04, hor_band * (0.12 + overcast_amount * 0.32));

	// Crisp high-resolution pin-point stars (visible across entire upper camera sky band v=0.45..0.88)
	if (star_strength > 0.02 && v < 0.90) {
		vec2 grid = UV * vec2(680.0, 290.0);
		vec2 cid = floor(grid);
		vec2 fuv = fract(grid) - 0.5;
		float n = hash21(cid);
		if (n > 0.988) {
			float d = length(fuv);
			float star = smoothstep(0.36, 0.04, d);
			float twinkle = 0.65 + 0.35 * sin(TIME * (1.4 + n * 5.0) + n * 41.0);
			float alt_fade = 1.0 - smoothstep(0.56, 0.89, v);
			vec3 scol = mix(vec3(0.84, 0.92, 1.0), vec3(1.0, 0.95, 0.82), fract(n * 31.7));
			sky += scol * star * star_strength * 1.35 * twinkle * alt_fade * (1.0 - overcast_amount * 0.88);
		}
	}

	// True circular Sun / Moon disc corrected for exact ColorRect aspect ratio
	vec2 diff = (UV - celestial_uv) * vec2(aspect_ratio, 1.0);
	float dist = length(diff);
	float vis = 1.0 - overcast_amount * 0.82;
	float disc = 1.0 - smoothstep(celestial_radius * 0.88, celestial_radius * 1.12, dist);
	float inner_halo = exp(-dist * 16.0) * 0.45 * celestial_glow;
	float outer_halo = exp(-dist * 4.5) * 0.22 * celestial_glow;
	sky += sun_color.rgb * (disc * 0.95 * vis + (inner_halo + outer_halo) * (1.0 - overcast_amount * 0.55));

	// Heavy bruised storm cloud deck sweeping across upper/mid sky in rain & tempest
	if (storm_deck > 0.02) {
		float t = TIME * 0.06;
		float deck_a = storm_fbm(vec2(UV.x * 5.2 + t, UV.y * 2.8 + 0.4));
		float deck_b = storm_fbm(vec2(UV.x * 9.5 + t * 1.8 + 3.1, UV.y * 4.5));
		float cloud_mass = smoothstep(0.28, 0.78, deck_a * 0.65 + deck_b * 0.35) * (1.0 - smoothstep(0.72, 0.99, v));
		vec3 dark_belly = mix(zenith_color.rgb * 0.42, vec3(0.06, 0.09, 0.14), 0.55);
		vec3 rim_belly = mix(mid_sky_color.rgb * 0.72, vec3(0.24, 0.30, 0.40), 0.50);
		vec3 storm_col = mix(dark_belly, rim_belly, smoothstep(0.45, 0.88, deck_b));
		// Momentary lightning glow backlighting storm cloud fissures!
		float bolt_pocket = smoothstep(0.55, 0.85, deck_b) * exp(-abs(UV.x - 0.58) * 2.2);
		storm_col += vec3(0.66, 0.78, 1.0) * storm_flash * (0.35 + bolt_pocket * 0.95);
		sky = mix(sky, storm_col, clamp(cloud_mass * storm_deck * 0.92, 0.0, 0.95));
	}

	// Subtle procedural high-altitude atmospheric dither to prevent 8-bit banding
	float dither = (hash21(FRAGCOORD.xy) - 0.5) / 255.0;
	sky += vec3(0.68, 0.80, 1.0) * storm_flash * 0.36 + vec3(dither);
	COLOR = vec4(clamp(sky, 0.0, 1.0), 1.0);
}
