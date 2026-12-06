shader_type canvas_item;

uniform bool inboard = false;
uniform float rowlock_px = 0.0;
uniform vec2 grip_px;
uniform vec2 shaft_axis;
uniform bool water_contact = false;
uniform float surface_world_y = 0.0;

varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float along = dot(UV / TEXTURE_PIXEL_SIZE - grip_px, shaft_axis);
	if (inboard != (along < rowlock_px)) {
		discard;
	}
	if (water_contact && !inboard) {
		float depth = world_point.y - surface_world_y;
		float submerged = smoothstep(-0.3, 5.0, depth);
		float ripples = sin(world_point.x * 0.26 + depth * 0.61 - TIME * 3.5) * 0.5 + 0.5;
		vec3 through_water = COLOR.rgb * vec3(0.27, 0.53, 0.59) + vec3(0.011, 0.039, 0.046) * ripples;
		COLOR.rgb = mix(COLOR.rgb, through_water, submerged);
		COLOR.a *= mix(1.0, 0.29, smoothstep(0.0, 17.0, depth));
	}
}
