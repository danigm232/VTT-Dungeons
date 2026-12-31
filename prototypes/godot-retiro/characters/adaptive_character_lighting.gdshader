shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// ==============================================================================
// HD-2D ADAPTIVE CHARACTER & NPC LIGHTING SHADER (Octopath Traveler II / BG3)
// - Sculpted 3D cylindrical/dome pseudo-normal + luminance micro-relief
// - Directional 2-tap silhouette rim-lighting aligned to EVERY real light source
// - Crisp PSSM real directional shadow reception (cool shade vs sunlit warmth)
// - Rich half-Lambert wrap for nearby OmniLight3D / SpotLight3D (candles, torches,
//   lanterns, braziers, campfires) even when the flame is beside or behind the sprite
// - Preserves AtlasTexture regions, flip_h, prone rot_z, alpha-scissor cast shadows,
//   stealth/invisibility Bayer dither, and optional Pecio wetness + area bounce.
// ==============================================================================

uniform sampler2D frame_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 frame_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 silhouette = vec4(0.0, 0.0, 1.0, 1.0);
uniform float flip_sign = 1.0;
uniform bool billboard_fixed_y = true;
uniform float albedo_gain = 0.90;
uniform vec4 bounce_color : source_color = vec4(0.62, 0.72, 0.84, 1.0);
uniform float bounce_energy = 0.088;
uniform vec4 wet_lower = vec4(0.0);
uniform vec4 wet_upper = vec4(0.0);
uniform float local_light_boost = 1.55;
uniform float rim_strength = 0.92;

varying vec3 v_view_right;
varying vec3 v_view_up;
varying vec3 v_view_front;
varying vec2 v_body_xy;
uniform vec4 cap_pigment : source_color = vec4(1.0);
uniform vec4 root_pigment : source_color = vec4(1.0);
uniform float cap_edge = 0.0;
varying vec2 v_tex_uv;

float bayer4x4(vec2 frag_xy) {
	int x = int(mod(frag_xy.x, 4.0));
	int y = int(mod(frag_xy.y, 4.0));
	int idx = x + y * 4;
	const float m[16] = float[16](
		0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
		3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[idx];
}

float moisture_at(int band) {
	return band < 4 ? wet_lower[band] : wet_upper[band - 4];
}

void vertex() {
	if (billboard_fixed_y) {
		vec3 up = normalize(MODEL_MATRIX[1].xyz);
		vec3 cross_right = cross(up, MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
		vec3 right = length(cross_right) > 0.001 ? normalize(cross_right) : MAIN_CAM_INV_VIEW_MATRIX[0].xyz;
		vec3 front = normalize(cross(right, up));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
			vec4(front, 0.0), MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, front);
		v_view_right = normalize((VIEW_MATRIX * vec4(right, 0.0)).xyz);
		v_view_up = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
		v_view_front = normalize((VIEW_MATRIX * vec4(front, 0.0)).xyz);
	} else {
		v_view_right = normalize(MODELVIEW_NORMAL_MATRIX[0]);
		v_view_up = normalize(MODELVIEW_NORMAL_MATRIX[1]);
		v_view_front = normalize(MODELVIEW_NORMAL_MATRIX[2]);
	}

	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), greaterThan(COLOR.rgb, vec3(0.04045)));
	}

	vec2 frame_uv = clamp((UV - frame_region.xy) / max(frame_region.zw, vec2(0.0001)), vec2(0.0), vec2(1.0));
	vec2 sil_uv = clamp((frame_uv - silhouette.xy) / max(silhouette.zw, vec2(0.001)), vec2(0.0), vec2(1.0));
	// sx: -1 on screen-left .. +1 on screen-right (corrected for flip_h); sy: -1 at feet .. +1 at head
	v_body_xy = vec2((sil_uv.x - 0.5) * 2.0 * flip_sign, (0.5 - sil_uv.y) * 2.0);
	v_tex_uv = UV;
}

void fragment() {
	vec2 tex_sz = vec2(textureSize(frame_texture, 0));
	vec2 half_texel = 0.5 / max(tex_sz, vec2(1.0));
	vec2 r_min = frame_region.xy + half_texel;
	vec2 r_max = frame_region.xy + frame_region.zw - half_texel;
	vec2 uv = clamp(v_tex_uv, r_min, r_max);
	vec4 frame = texture(frame_texture, uv);

	if (frame.a < 0.45) {
		discard;
	}
	if (COLOR.a < 0.95) {
		if (COLOR.a <= 0.02 || COLOR.a < bayer4x4(FRAGCOORD.xy)) {
			discard;
		}
	}

	vec3 paint = frame.rgb * COLOR.rgb;
	if (cap_edge > 0.0) {
		float local_y = (uv.y-frame_region.y)/max(0.001,frame_region.w);
		float crown = 1.0-smoothstep(cap_edge-0.085,cap_edge+0.045,local_y);
		vec3 pigment = mix(root_pigment.rgb,cap_pigment.rgb,crown);
		vec3 weights = vec3(0.2126,0.7152,0.0722);
		float value = dot(paint,weights);
		vec3 hue = pigment/max(dot(pigment,weights),0.065);
		float strength = mix(0.58,0.93,crown)*(1.0-smoothstep(0.52,1.0,value));
		paint = mix(paint,hue*value,strength);
	}
	float wet = 0.0;
	if (dot(wet_lower + wet_upper, vec4(1.0)) > 0.045) {
		vec2 frame_uv = (UV - frame_region.xy) / max(frame_region.zw, vec2(0.0001));
		vec2 body_uv = (frame_uv - silhouette.xy) / max(silhouette.zw, vec2(0.001));
		float level = clamp((0.955 - body_uv.y) * 8.0, 0.0, 7.0);
		int band = int(floor(level));
		wet = mix(moisture_at(band), moisture_at(min(band + 1, 7)), smoothstep(0.12, 0.88, fract(level)));
		float tone = dot(paint, vec3(0.21, 0.72, 0.07));
		float fabric = smoothstep(0.10, 0.45, tone);
		vec3 soaked = paint * vec3(0.63, 0.73, 0.79) + vec3(0.012, 0.023, 0.030) * (0.42 + 0.58 * fabric);
		paint = mix(paint, soaked, wet);
	}

	// Micro-relief normal derived from painted folds/highlights so candlelight catches fabric creases
	vec2 px_step = 1.35 / max(tex_sz, vec2(1.0));
	vec3 c_r = texture(frame_texture, clamp(uv + vec2(px_step.x, 0.0), r_min, r_max)).rgb;
	vec3 c_l = texture(frame_texture, clamp(uv - vec2(px_step.x, 0.0), r_min, r_max)).rgb;
	vec3 c_d = texture(frame_texture, clamp(uv + vec2(0.0, px_step.y), r_min, r_max)).rgb;
	vec3 c_u = texture(frame_texture, clamp(uv - vec2(0.0, px_step.y), r_min, r_max)).rgb;
	float gx = (dot(c_r - c_l, vec3(0.299, 0.587, 0.114))) * flip_sign;
	float gy = (dot(c_u - c_d, vec3(0.299, 0.587, 0.114)));

	// Sculpted 3D cylindrical torso + rounded head/shoulder normal in view space
	float cyl_x = clamp(v_body_xy.x * 0.70 - gx * 0.28, -0.86, 0.86);
	float cyl_y = clamp(v_body_xy.y * 0.34 + 0.16 + gy * 0.24, -0.40, 0.68);
	float cyl_z = sqrt(max(0.16, 1.0 - cyl_x * cyl_x - cyl_y * cyl_y));
	vec3 vr = normalize(v_view_right);
	vec3 vu = normalize(v_view_up);
	vec3 vf = normalize(v_view_front);
	NORMAL = normalize(vr * cyl_x + vu * cyl_y + vf * cyl_z);

	ALBEDO = paint * albedo_gain;
	EMISSION = paint * bounce_color.rgb * bounce_energy;
	ROUGHNESS = mix(0.90, 0.52, wet);
	METALLIC = 0.0;
	SPECULAR = mix(0.08, 0.20, wet);
}

void light() {
	vec3 vr = normalize(v_view_right);
	vec3 vu = normalize(v_view_up);
	vec3 vf = normalize(v_view_front);
	float ndotl = dot(NORMAL, LIGHT);

	// 2-tap directional silhouette rim probe along the exact incoming light direction!
	vec2 tex_sz = vec2(textureSize(frame_texture, 0));
	vec2 half_texel = 0.5 / max(tex_sz, vec2(1.0));
	vec2 r_min = frame_region.xy + half_texel;
	vec2 r_max = frame_region.xy + frame_region.zw - half_texel;
	vec2 l2d = vec2(dot(LIGHT, vr) * flip_sign, -dot(LIGHT, vu));
	float l2d_len = length(l2d);
	vec2 rim_dir = (l2d_len > 0.06) ? (l2d / l2d_len) : vec2(0.0, -1.0);
	vec2 step_uv = rim_dir * frame_region.zw * vec2(0.020, 0.020);
	float a1 = texture(frame_texture, clamp(v_tex_uv + step_uv, r_min, r_max)).a;
	float a2 = texture(frame_texture, clamp(v_tex_uv + step_uv * 2.2, r_min, r_max)).a;
	float rim_edge = clamp(1.0 - min(a1, a2), 0.0, 1.0) * smoothstep(0.04, 0.35, l2d_len);

	if (LIGHT_IS_DIRECTIONAL) {
		// Sun & Moon: real PSSM shadow reception (ATTENUATION=0 in shadow -> clear atmospheric shade!)
		float sun_wrap = clamp((ndotl + 0.32) / 1.32, 0.0, 1.0);
		float hemi_up = clamp(dot(vu, LIGHT) * 0.58 + 0.42, 0.0, 1.0);
		float dir_factor = mix(sun_wrap, hemi_up, 0.28) * ATTENUATION;
		// Crisp golden/silver sunlit contour rim ONLY when actually in direct sun/moonlight
		float sun_rim = rim_edge * ATTENUATION * 0.42 * rim_strength;
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (dir_factor * 0.96 + sun_rim) / PI;
	} else {
		// Local dynamic lights: Candles, Torches, Lanterns, Braziers, Campfires, Hearths, Shrine Glow!
		// Generous cylindrical wrap so flames beside or behind the character illuminate the facing side vividly
		float local_wrap = clamp((ndotl + 0.62) / 1.62, 0.0, 1.0);
		vec3 side_vec = normalize(vr * (v_body_xy.x * 0.90) + vu * (v_body_xy.y * 0.42) + vf * 0.18);
		float side_match = clamp(dot(side_vec, LIGHT) * 0.55 + 0.45, 0.0, 1.0);
		// Warm flickering flame rim kissing the exact edge of cloak/hair/armor facing the candle/fire
		float flame_rim = rim_edge * (0.45 + 0.55 * side_match) * 0.95 * rim_strength;
		// Smooth perceptual proximity curve so stepping near a candle/brazier creates unmistakable warm glow
		float att = clamp(ATTENUATION, 0.0, 1.0);
		float prox = pow(att, 0.68) * local_light_boost;
		float total_lit = (local_wrap * (0.68 + 0.58 * side_match) + flame_rim) * prox;
		vec3 contrib = ALBEDO * LIGHT_COLOR * total_lit * (0.74 / PI);
		// Soft filmic shoulder compression preserves vivid warm hue without clipping to flat white
		DIFFUSE_LIGHT += contrib / (vec3(1.0) + contrib * 0.26);
	}
}
