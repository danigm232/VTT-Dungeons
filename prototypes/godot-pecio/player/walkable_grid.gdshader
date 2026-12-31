shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 line_color : source_color = vec4(0.78,0.81,0.76,1.0);
uniform float opacity = 0.22;
uniform float thickness = 1.0;
uniform bool contrast_mode = true;
uniform vec3 focus_position = vec3(0.0);
uniform float radius_meters = 50.0;
uniform float other_height_opacity = 0.3;
uniform vec3 attack_origin;
uniform vec2 attack_range = vec2(0.0);
uniform float clip_y_min = -999.0;
uniform float clip_y_max = 999.0;
uniform float clip_hull_scale = 0.0;
uniform float clip_alpha_mul = 1.0;
varying flat float reach;
varying flat float rim;
varying vec3 world_point;
varying vec3 local_point;
float cell_distance(vec2 center, float height) {
	vec2 d = abs(center - attack_origin.xz);
	return max(max(d.x,d.y),abs(height-attack_origin.y));
}
varying vec4 surface_color;
void vertex() {
	local_point = VERTEX;
	world_point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	surface_color = COLOR;
	reach = 0.0;
	rim = 0.0;
	if (attack_range.y > 0.0) {
		// UV2 holds the full side midpoint. Test both neighboring 1.5 m cells.
		vec2 half_step = abs(NORMAL.x) > abs(NORMAL.z) ? vec2(0.0,0.75) : vec2(0.75,0.0);
		float a = cell_distance(UV2-half_step, VERTEX.y);
		float b = cell_distance(UV2+half_step, VERTEX.y);
		float near_cell = min(a,b);
		reach = near_cell <= attack_range.x+0.15 ? 1.0 : (near_cell <= attack_range.y+0.15 ? 2.0 : 0.0);
		rim = reach > 0.0 && max(a,b) > (reach == 1.0 ? attack_range.x : attack_range.y)+0.15 ? 1.0 : 0.0;
	}
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_point,1.0);
	vec4 end_clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_point + (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz,1.0);
	vec2 direction = (end_clip.xy/end_clip.w - clip.xy/clip.w) * VIEWPORT_SIZE;
	vec2 side = normalize(vec2(-direction.y,direction.x) + vec2(0.00001));
	clip.xy += side * UV.y * (thickness + rim * 2.85 + step(0.5,reach)*0.85) / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}
float pecio_beam_at(float lx) {
	const float S = 41.0 / 42.0;
	vec2 pts[12] = vec2[](
		vec2(-31.5 * S, 4.2 * S),
		vec2(-30.0 * S, 6.35 * S),
		vec2(-27.0 * S, 8.8 * S),
		vec2(-22.0 * S, 10.1 * S),
		vec2(-18.0 * S, 10.5 * S),
		vec2(0.0 * S, 10.55 * S),
		vec2(14.0 * S, 10.5 * S),
		vec2(20.0 * S, 10.3 * S),
		vec2(24.0 * S, 8.4 * S),
		vec2(28.0 * S, 5.2 * S),
		vec2(30.0 * S, 2.4 * S),
		vec2(31.5 * S, 0.12 * S)
	);
	if (lx < pts[0].x || lx > pts[11].x) { return 0.0; }
	for (int i = 1; i < 12; i++) {
		if (lx <= pts[i].x) {
			float t = (lx - pts[i - 1].x) / max(0.0001, pts[i].x - pts[i - 1].x);
			return mix(pts[i - 1].y, pts[i].y, t);
		}
	}
	return pts[11].y;
}
void fragment() {
	if (local_point.y < clip_y_min || local_point.y > clip_y_max) { discard; }
	if (clip_hull_scale > 0.01) {
		float hb = pecio_beam_at(local_point.x) * clip_hull_scale;
		if (abs(local_point.z) > hb) { discard; }
	}
	float distance_meters = length(world_point.xz-focus_position.xz);
	float fade = 1.0-smoothstep(max(0.0,radius_meters-4.0),radius_meters,distance_meters);
	float elevation = mix(1.0,other_height_opacity,smoothstep(0.5,1.5,abs(world_point.y-focus_position.y)));
	ALBEDO = contrast_mode ? surface_color.rgb : line_color.rgb;
	ALPHA = opacity * fade * elevation * clip_alpha_mul;
	if (reach > 0.0 && opacity > 0.0) {
		// El alcance queda ligado a las aristas de las casillas transitables.
		float edge = abs(UV.y);
		float core = 1.0 - smoothstep(0.24, 0.73, edge);
		vec3 hue = reach == 1.0 ? vec3(0.12,0.87,0.72) : vec3(1.0,0.50,0.10);
		vec3 enamel = mix(hue, vec3(1.0,0.81,0.39), rim * 0.77);
		ALBEDO = mix(vec3(0.013,0.039,0.051), enamel, mix(0.86,core,rim));
		ALPHA = min(0.98,opacity * 2.25 + rim * 0.52) * fade * mix(0.5,1.0,elevation)
			* (1.0 - smoothstep(0.68,1.0,edge)) * clip_alpha_mul;
	}
	if (ALPHA < 0.005) { discard; }
}
