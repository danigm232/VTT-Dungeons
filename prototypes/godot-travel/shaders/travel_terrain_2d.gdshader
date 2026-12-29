shader_type canvas_item;
// V3 Terrain Surface Shader: handles atmospheric grade, directional sun/moon lighting,
// realistic rain wetness darkening + trail puddles & sky reflections, and subtle dawn/sunset rim warmth.

uniform vec4 env_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.16, 0.22, 0.36, 1.0);
uniform vec4 puddle_sky_color : source_color = vec4(0.55, 0.68, 0.78, 1.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float warm_graze : hint_range(0.0, 1.0) = 0.0;
uniform float storm_flash : hint_range(0.0, 1.0) = 0.0;
uniform float trail_uv_y : hint_range(0.15, 0.55) = 0.30;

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

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 base = tex * COLOR;
	// Horizontal tiling also wraps V. Ignore the transparent top margin
	// where filtering would otherwise pick up the bottom row of rock.
	if (UV.y < 0.01 || base.a < 0.02) {
		discard;
	}

	vec3 col = base.rgb * env_tint.rgb;

	// True nocturnal color palette (deep cool indigo shadows on rock face, readable trail surface)
	float rock_face = smoothstep(trail_uv_y + 0.06, trail_uv_y + 0.28, UV.y);
	vec3 night_col = mix(col * shadow_tint.rgb * 1.45, col * shadow_tint.rgb * 0.92, rock_face);
	col = mix(col, night_col, darkness * 0.76);

	// Grazing golden dawn / sunset sunlight catching upper trail rim & cliff edge
	if (warm_graze > 0.01) {
		float top_rim = 1.0 - smoothstep(trail_uv_y - 0.14, trail_uv_y + 0.12, UV.y);
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		col += vec3(1.0, 0.66, 0.34) * top_rim * smoothstep(0.32, 0.78, luma) * warm_graze * 0.28;
	}

	// Realistic rain wetness: wet rock/earth darkens & saturates; subtle sky-reflecting puddles form on trail
	if (wetness > 0.02) {
		col *= mix(1.0, 0.72, wetness * (0.55 + rock_face * 0.45));
		float trail_band = exp(-pow((UV.y - trail_uv_y) / 0.075, 2.0));
		float p_noise = vnoise(vec2(UV.x * 5.2, UV.y * 18.0));
		float puddle = smoothstep(0.56, 0.76, p_noise) * trail_band * wetness;
		float ripple = 0.5 + 0.5 * sin(UV.x * 65.0 + TIME * 5.5 + p_noise * 12.0);
		vec3 refl = mix(puddle_sky_color.rgb * 0.82, puddle_sky_color.rgb * 1.18, ripple * 0.35);
		col = mix(col, refl, puddle * 0.44);
		// Subtle wet rock sheen on sunlit rock facets
		float rock_luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		col += puddle_sky_color.rgb * smoothstep(0.54, 0.88, rock_luma) * wetness * (0.14 + rock_face * 0.08);
	}

	// Brief lightning illumination on upper cliff edge during storm flashes
	if (storm_flash > 0.01) {
		float flash_top = 1.0 - smoothstep(trail_uv_y - 0.12, trail_uv_y + 0.34, UV.y);
		col += vec3(0.55, 0.70, 0.96) * storm_flash * (0.16 + flash_top * 0.28);
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), base.a);
}
