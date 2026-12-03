shader_type canvas_item;
// Subtle organic coastal surf & shallow-water contact layer anchored pixel-exact to Retiro's real 3D coastline.
// RGB carries turquoise shallow tint + crisp surf foam; A carries soft contact mask.

uniform float choppiness : hint_range(0.0, 1.5) = 0.25;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	float t = TIME * (1.2 + choppiness * 0.8);
	// Gentle horizontal lapping ripple along the shoreline contour (never moves rocks, only water/foam pixels!)
	vec2 uv = UV;
	float lap = sin(UV.x * 46.0 + t * 1.15) * 0.0022 + cos(UV.x * 92.0 - t * 1.65) * 0.0012;
	uv.y = clamp(UV.y + lap * (0.65 + choppiness * 0.65), 0.0, 1.0);
	vec4 tex = texture(TEXTURE, uv);
	// Foam pixels are bright/desaturated; shallow turquoise pixels are teal-tinted
	float is_foam = smoothstep(0.72, 0.90, (tex.r + tex.g + tex.b) / 3.0);
	float pulse = 0.84 + 0.16 * sin(UV.x * 34.0 - t * 1.35);
	vec3 col = tex.rgb * tint_color.rgb;
	col = mix(col, col * (1.0 - darkness * 0.62), 1.0 - is_foam * 0.35);
	float a = tex.a * mix(0.92, pulse, is_foam) * (1.0 - darkness * 0.22);
	COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
