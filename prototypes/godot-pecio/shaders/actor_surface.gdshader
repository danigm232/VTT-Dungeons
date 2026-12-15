shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform sampler2D frame_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 frame_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 silhouette = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 wet_lower = vec4(0.0);
uniform vec4 wet_upper = vec4(0.0);
uniform vec4 bounce_color : source_color = vec4(1.0);
uniform float bounce_energy = 0.14;

varying vec3 v_view_right;
varying vec3 v_view_up;
varying vec3 v_view_front;
varying vec2 v_sil_uv;
varying vec2 v_tex_uv;

void vertex() {
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 cross_right = cross(up, MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
	vec3 right = length(cross_right) > .001 ? normalize(cross_right) : MAIN_CAM_INV_VIEW_MATRIX[0].xyz;
	vec3 front = normalize(cross(right, up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
		vec4(front, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, front);
	v_view_right = normalize((VIEW_MATRIX * vec4(right, 0.0)).xyz);
	v_view_up = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	v_view_front = normalize((VIEW_MATRIX * vec4(front, 0.0)).xyz);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), greaterThan(COLOR.rgb, vec3(.04045)));
	}
	vec2 frame_uv = clamp((UV - frame_region.xy) / max(frame_region.zw, vec2(0.0001)), vec2(0.0), vec2(1.0));
	v_sil_uv = clamp((frame_uv - silhouette.xy) / max(silhouette.zw, vec2(0.001)), vec2(0.0), vec2(1.0));
	v_tex_uv = UV;
}

float moisture_at(int band) {
	return band < 4 ? wet_lower[band] : wet_upper[band - 4];
}

void fragment() {
	vec2 tex_sz = vec2(textureSize(frame_texture, 0));
	vec2 half_texel = .5 / max(tex_sz, vec2(1.0));
	vec2 r_min = frame_region.xy + half_texel;
	vec2 r_max = frame_region.xy + frame_region.zw - half_texel;
	vec2 uv = clamp(v_tex_uv, r_min, r_max);
	vec4 frame = texture(frame_texture, uv);
	if (frame.a * COLOR.a < .5) { discard; }
	vec3 paint = frame.rgb * COLOR.rgb;
	float wet = 0.0;
	if (dot(wet_lower + wet_upper, vec4(1.0)) > .045) {
		vec2 frame_uv = (UV - frame_region.xy) / max(frame_region.zw, vec2(0.0001));
		vec2 body_uv = (frame_uv - silhouette.xy) / max(silhouette.zw, vec2(.001));
		float level = clamp((.955 - body_uv.y) * 8.0, 0.0, 7.0);
		int band = int(floor(level));
		wet = mix(moisture_at(band), moisture_at(min(band + 1, 7)), smoothstep(.12, .88, fract(level)));
		float tone = dot(paint, vec3(.21, .72, .07));
		float fabric = smoothstep(.10, .45, tone);
		vec3 soaked = paint * vec3(.63, .73, .79) + vec3(.012, .023, .030) * (.42 + .58 * fabric);
		paint = mix(paint, soaked, wet);
	}
	float flip_s = dFdx(v_tex_uv.x) < 0.0 ? -1.0 : 1.0;
	vec2 body_xy = vec2((v_sil_uv.x - 0.5) * 2.0 * flip_s, (0.5 - v_sil_uv.y) * 2.0);
	vec2 px_step = 1.35 / max(tex_sz, vec2(1.0));
	float gx = dot(texture(frame_texture, clamp(uv + vec2(px_step.x, 0.0), r_min, r_max)).rgb - texture(frame_texture, clamp(uv - vec2(px_step.x, 0.0), r_min, r_max)).rgb, vec3(0.299, 0.587, 0.114)) * flip_s;
	float gy = dot(texture(frame_texture, clamp(uv - vec2(0.0, px_step.y), r_min, r_max)).rgb - texture(frame_texture, clamp(uv + vec2(0.0, px_step.y), r_min, r_max)).rgb, vec3(0.299, 0.587, 0.114));
	float cyl_x = clamp(body_xy.x * 0.68 - gx * 0.25, -0.84, 0.84);
	float cyl_y = clamp(body_xy.y * 0.34 + 0.22 + gy * 0.22, -0.35, 0.68);
	float cyl_z = sqrt(max(0.18, 1.0 - cyl_x * cyl_x - cyl_y * cyl_y));
	NORMAL = normalize(normalize(v_view_right) * cyl_x + normalize(v_view_up) * cyl_y + normalize(v_view_front) * cyl_z);
	ALBEDO = paint * .82;
	EMISSION = paint * bounce_color.rgb * (bounce_energy * 0.55);
	ROUGHNESS = mix(.92, .52, wet);
	SPECULAR = mix(.08, .18, wet);
}

void light() {
	vec3 vr = normalize(v_view_right);
	vec3 vu = normalize(v_view_up);
	vec3 vf = normalize(v_view_front);
	float ndotl = dot(NORMAL, LIGHT);
	vec2 tex_sz = vec2(textureSize(frame_texture, 0));
	vec2 half_texel = 0.5 / max(tex_sz, vec2(1.0));
	vec2 r_min = frame_region.xy + half_texel;
	vec2 r_max = frame_region.xy + frame_region.zw - half_texel;
	float flip_s = dFdx(v_tex_uv.x) < 0.0 ? -1.0 : 1.0;
	vec2 body_xy = vec2((v_sil_uv.x - 0.5) * 2.0 * flip_s, (0.5 - v_sil_uv.y) * 2.0);
	vec2 l2d = vec2(dot(LIGHT, vr) * flip_s, -dot(LIGHT, vu));
	float l2d_len = length(l2d);
	vec2 rim_dir = (l2d_len > 0.06) ? (l2d / l2d_len) : vec2(0.0, -1.0);
	vec2 step_uv = rim_dir * frame_region.zw * vec2(0.020, 0.020);
	float a1 = texture(frame_texture, clamp(v_tex_uv + step_uv, r_min, r_max)).a;
	float a2 = texture(frame_texture, clamp(v_tex_uv + step_uv * 2.2, r_min, r_max)).a;
	float rim_edge = clamp(1.0 - min(a1, a2), 0.0, 1.0) * smoothstep(0.04, 0.35, l2d_len);

	if (LIGHT_IS_DIRECTIONAL) {
		float sun_wrap = clamp((ndotl + 0.32) / 1.32, 0.0, 1.0);
		float hemi_up = clamp(dot(vu, LIGHT) * 0.58 + 0.42, 0.0, 1.0);
		float dir_factor = mix(sun_wrap, hemi_up, 0.28) * ATTENUATION;
		float sun_rim = rim_edge * ATTENUATION * 0.38;
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (dir_factor * 0.96 + sun_rim) / PI;
	} else {
		float local_wrap = clamp((ndotl + 0.62) / 1.62, 0.0, 1.0);
		vec3 side_vec = normalize(vr * (body_xy.x * 0.90) + vu * (body_xy.y * 0.42) + vf * 0.18);
		float side_match = clamp(dot(side_vec, LIGHT) * 0.55 + 0.45, 0.0, 1.0);
		float flame_rim = rim_edge * (0.45 + 0.55 * side_match) * 0.88;
		float prox = pow(clamp(ATTENUATION, 0.0, 1.0), 0.70) * 1.48;
		float total_lit = (local_wrap * (0.68 + 0.56 * side_match) + flame_rim) * prox;
		vec3 contrib = ALBEDO * LIGHT_COLOR * total_lit * (0.72 / PI);
		DIFFUSE_LIGHT += contrib / (vec3(1.0) + contrib * 0.26);
	}
}
