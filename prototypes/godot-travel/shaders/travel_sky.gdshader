shader_type canvas_item;

uniform vec4 zenith_color : source_color = vec4(0.18, 0.38, 0.62, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.70, 0.82, 0.88, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform vec2 celestial_uv = vec2(0.72, 0.28);
uniform float celestial_radius = 0.045;
uniform float celestial_glow = 0.55;
uniform float star_strength : hint_range(0.0, 1.0) = 0.0;
uniform float overcast_amount : hint_range(0.0, 1.0) = 0.08;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float curve = pow(v, 0.75);
	vec3 sky = mix(zenith_color.rgb, horizon_color.rgb, curve);

	// Soft horizon haze band
	float haze = smoothstep(0.55, 1.0, v) * (0.14 + overcast_amount * 0.28);
	sky = mix(sky, horizon_color.rgb * 1.06, haze);

	// Subtle quantized stars at night/dusk
	if (star_strength > 0.02 && v < 0.72) {
		vec2 cell = floor(UV * vec2(260.0, 140.0));
		float n = hash21(cell);
		if (n > 0.992) {
			float twinkle = 0.65 + 0.35 * sin(TIME * (1.8 + n * 4.0) + n * 19.0);
			sky += vec3(0.85, 0.92, 1.0) * star_strength * twinkle * (1.0 - smoothstep(0.35, 0.72, v));
		}
	}

	// Sun / Moon disc + atmospheric halo
	vec2 aspect_diff = (UV - celestial_uv) * vec2(1.77, 1.0);
	float dist = length(aspect_diff);
	float disc = 1.0 - smoothstep(celestial_radius * 0.85, celestial_radius * 1.15, dist);
	float halo = exp(-dist * 7.5) * celestial_glow;
	sky += sun_color.rgb * (disc * (1.0 - overcast_amount * 0.85) + halo * (1.0 - overcast_amount * 0.6));

	// Lightning flash in storm
	sky += vec3(0.75, 0.85, 1.0) * storm_flash * 0.45;
	COLOR = vec4(sky, 1.0);
}
