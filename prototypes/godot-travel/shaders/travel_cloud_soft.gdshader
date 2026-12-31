shader_type canvas_item;
// AAA Painterly Volumetric Coastal Cloud Shader (Review 26ae08e7):
// Dissolves flat vector/cel-shaded bands into soft painterly cumulus volume with:
//   - Multi-tap soft density reconstruction + organic FBM billow edges
//   - Directional solar illumination gradient & warm silver-lining rim lighting on sunlit crests
//   - Soft painterly blue-slate belly shadows (zero harsh vector steps)
//   - Progressive contrast reduction & marine-haze fusion as clouds approach the horizon!

uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.76, 0.86, 0.91, 1.0);
uniform float rim_strength : hint_range(0.0, 1.2) = 0.48;
uniform float sun_dir_x : hint_range(-1.0, 1.0) = 0.25;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float cool_maritime_mix : hint_range(0.0, 1.0) = 0.0;
uniform float horizon_uv_y : hint_range(0.20, 0.75) = 0.42;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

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
	float v = 0.0;
	float a = 0.54;
	for (int k = 0; k < 4; k++) {
		v += vnoise(p) * a;
		p = p * vec2(2.06, 1.94) + vec2(5.3, 8.7);
		a *= 0.48;
	}
	return v;
}

vec4 sample_soft_cloud(sampler2D tex, vec2 uv, vec2 px) {
	// 9-tap painterly kernel dissolves flat cel-shaded vector steps into plush atmospheric volume
	vec4 c = texture(tex, uv) * 0.24;
	c += texture(tex, uv + vec2( px.x,  0.0)) * 0.11;
	c += texture(tex, uv + vec2(-px.x,  0.0)) * 0.11;
	c += texture(tex, uv + vec2( 0.0,  px.y)) * 0.11;
	c += texture(tex, uv + vec2( 0.0, -px.y)) * 0.11;
	c += texture(tex, uv + vec2( px.x,  px.y) * 1.45) * 0.08;
	c += texture(tex, uv + vec2(-px.x,  px.y) * 1.45) * 0.08;
	c += texture(tex, uv + vec2( px.x, -px.y) * 1.45) * 0.08;
	c += texture(tex, uv + vec2(-px.x, -px.y) * 1.45) * 0.08;
	return c;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * 5.2;
	float t = TIME * 0.035;

	// Subtle organic cumulus billow warp breaks vector curves into hand-painted atmospheric puffs
	float billow_a = fbm(UV * vec2(6.5, 4.2) + vec2(t * 0.45, -t * 0.15));
	float billow_b = fbm(UV * vec2(14.0, 9.5) - vec2(t * 0.30, t * 0.12) + vec2(3.7, 2.1));
	vec2 warp_uv = clamp(UV + (vec2(billow_a, billow_b) - 0.5) * vec2(0.022, 0.026), vec2(0.002), vec2(0.998));

	vec4 soft = sample_soft_cloud(TEXTURE, warp_uv, px);
	if (soft.a < 0.015) {
		discard;
	}

	// Feather outer canvas box generously so zero rectangular clip ever appears
	float fx = smoothstep(0.0, 0.13, UV.x) * smoothstep(1.0, 0.87, UV.x);
	float fy = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);
	float edge_feather = fx * fy;

	// Sample optical density shifted toward the sun to compute authentic 3D-like volumetric self-shadowing & rim lighting!
	vec2 sun_step = vec2(-sun_dir_x * 0.038, -0.034);
	float density_sun = sample_soft_cloud(TEXTURE, clamp(warp_uv + sun_step, vec2(0.002), vec2(0.998)), px * 1.35).a;
	float density_far = sample_soft_cloud(TEXTURE, clamp(warp_uv + sun_step * 2.1, vec2(0.002), vec2(0.998)), px * 1.75).a;
	float density_below = sample_soft_cloud(TEXTURE, clamp(warp_uv + vec2(0.0, 0.048), vec2(0.002), vec2(0.998)), px * 1.3).a;

	// Softened structural luma from original cloud art blended with procedural painterly billow volume
	float art_luma = dot(soft.rgb, vec3(0.299, 0.587, 0.114));
	float soft_vol = clamp(mix(art_luma, 0.46 + billow_a * 0.36 + billow_b * 0.18, 0.52), 0.0, 1.0);

	// Direct sunlight scatter: bright where sunward side is open (low occlusion) & upper lobes billow outward
	float sun_open = clamp(1.0 - (density_sun * 0.65 + density_far * 0.35), 0.0, 1.0);
	float top_crown = 1.0 - smoothstep(0.08, 0.78, UV.y);
	float side_sun = clamp(0.54 + (UV.x - 0.5) * sun_dir_x * 1.15, 0.0, 1.0);
	float lit_factor = clamp(soft_vol * 0.48 + sun_open * 0.36 + top_crown * side_sun * 0.34 + (billow_b - 0.45) * 0.16, 0.0, 1.0);

	// Painterly cumulus palette: warm sunlit ivory/cream crest -> soft sky-tinted midtone -> gentle cool blue-slate belly
	vec3 shadow_belly = mix(vec3(0.46, 0.56, 0.68), horizon_color.rgb * 0.74, 0.38);
	vec3 mid_puff = mix(vec3(0.76, 0.82, 0.88), vec3(0.86, 0.88, 0.90), 0.45);
	vec3 lit_crest = mix(vec3(0.96, 0.97, 0.98), rim_color.rgb, 0.36);

	// Neutralize any harsh tinting on northern maritime day clouds while preserving golden sunset/dawn glow
	if (cool_maritime_mix > 0.005) {
		shadow_belly = mix(shadow_belly, vec3(0.45, 0.55, 0.66), cool_maritime_mix * 0.55);
		lit_crest = mix(lit_crest, vec3(0.95, 0.97, 0.99), cool_maritime_mix * 0.42);
	}

	float belly_depth = smoothstep(0.36, 0.94, UV.y) * smoothstep(0.18, 0.82, density_below);
	vec3 cloud_col = mix(shadow_belly, mid_puff, smoothstep(0.18, 0.62, lit_factor));
	cloud_col = mix(cloud_col, lit_crest, smoothstep(0.52, 0.92, lit_factor));
	// Gentle creamy belly shading (never flat dark-grey cardboard cutouts!)
	cloud_col = mix(cloud_col, shadow_belly * 0.90, belly_depth * (0.36 + darkness * 0.25));

	// Crisp yet luminous Mie silver-lining / solar rim lighting along thin sunlit cumulus edges!
	float edge_thin = smoothstep(0.10, 0.58, soft.a) * (1.0 - smoothstep(0.52, 0.94, density_sun));
	float rim_mask = clamp(edge_thin * (0.45 + 0.55 * top_crown) * (0.42 + 0.58 * side_sun), 0.0, 1.0);
	cloud_col += rim_color.rgb * rim_mask * rim_strength * (1.0 - darkness * 0.72) * 0.52;

	// Apply live time/weather/night cloud modulation (preserves B3-02 nocturnal darkening!)
	cloud_col *= v_modulate.rgb;

	// Progressive atmospheric perspective toward the horizon: lower clouds lose contrast & melt into marine haze!
	float hor_prox = smoothstep(horizon_uv_y - 0.28, horizon_uv_y + 0.01, SCREEN_UV.y);
	float cloud_luma = dot(cloud_col, vec3(0.299, 0.587, 0.114));
	vec3 low_contrast = mix(cloud_col, vec3(cloud_luma), hor_prox * 0.45);
	vec3 hor_target = mix(horizon_color.rgb * mix(1.0, 0.34, darkness), v_modulate.rgb * 0.85, 0.28);
	cloud_col = mix(low_contrast, hor_target, hor_prox * 0.68);

	// Soft billowy feathered alpha edge (eliminates crisp vector contour lines!)
	float fluffy_a = smoothstep(0.12, 0.76, soft.a + (billow_b - 0.5) * 0.26);
	// Gently dissolve cloud bottom right as it kisses the sea horizon line
	float hor_bottom_fade = 1.0 - smoothstep(horizon_uv_y - 0.055, horizon_uv_y + 0.015, SCREEN_UV.y) * 0.62;
	float out_a = clamp(fluffy_a * v_modulate.a * edge_feather * hor_bottom_fade, 0.0, 0.96);

	COLOR = vec4(clamp(cloud_col, 0.0, 1.0), out_a);
}
