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
varying flat float reach;
varying flat float rim;
varying vec3 world_point;
float cell_distance(vec2 center, float height) {
	vec2 d = abs(center - attack_origin.xz);
	return max(max(d.x,d.y),abs(height-attack_origin.y));
}
varying vec4 surface_color;
void vertex() {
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
void fragment() {
	float distance_meters = length(world_point.xz-focus_position.xz);
	float fade = 1.0-smoothstep(max(0.0,radius_meters-4.0),radius_meters,distance_meters);
	float elevation = mix(1.0,other_height_opacity,smoothstep(0.5,1.5,abs(world_point.y-focus_position.y)));
	ALBEDO = contrast_mode ? surface_color.rgb : line_color.rgb;
	ALPHA = opacity * fade * elevation;
	if (reach > 0.0 && opacity > 0.0) {
		// El alcance queda ligado a las aristas de las casillas transitables.
		float edge = abs(UV.y);
		float core = 1.0 - smoothstep(0.24, 0.73, edge);
		vec3 hue = reach == 1.0 ? vec3(0.12,0.87,0.72) : vec3(1.0,0.50,0.10);
		vec3 enamel = mix(hue, vec3(1.0,0.81,0.39), rim * 0.77);
		ALBEDO = mix(vec3(0.013,0.039,0.051), enamel, mix(0.86,core,rim));
		ALPHA = min(0.98,opacity * 2.25 + rim * 0.52) * fade * mix(0.5,1.0,elevation)
			* (1.0 - smoothstep(0.68,1.0,edge));
	}
	if (ALPHA < 0.005) { discard; }
}
