shader_type canvas_item;
render_mode unshaded;

// El color de la atmósfera cambia la profundidad sin transparentar el relieve.
uniform float distance_haze;
uniform float fog;
varying vec2 hillside;
uniform vec3 light_color = vec3(1.0);
void vertex() {
	hillside = VERTEX;
}
void fragment() {
	vec4 art = COLOR;
	float depth = distance_haze;
	float hollow = smoothstep(-235.0, 220.0, hillside.y + 32.0*sin(hillside.x*0.008));
	float u = hillside.x + hillside.y*0.46;
	float gap = 0.5 + 0.5*cos(u*0.012 + sin(u*0.021)*0.43);
	float sun = gap*gap*(0.66 + 0.34*cos(u*0.055));
	vec3 greens = art.rgb * vec3(0.85, 1.14, 1.13);
	vec3 mist = mix(vec3(0.24,0.47,0.43),vec3(0.69,0.81,0.85),depth*1.35);
	mist += vec3(0.23,0.18,0.088)*sun*(1.0-smoothstep(0.46,0.67,depth));
	mist = mix(mist, vec3(0.59,0.72,0.82), smoothstep(0.51,0.67,depth));
	vec3 color = mix(greens, mist, clamp(depth + 0.19*hollow + 0.08*sun,0.0,0.95));
	color = mix(color, vec3(0.76,0.82,0.84),fog*(0.36+0.65*depth));
	// A distancia, la última cresta se pierde en la bruma del collado.
	if (depth > 0.6) {
		vec3 rock = art.rgb * vec3(0.62, 0.83, 0.96);
		color = mix(rock, mist, 0.49 + 0.51*smoothstep(-235.0, 76.0, hillside.y));
		color = mix(color, vec3(0.76,0.82,0.84),fog*0.82);
	}
	COLOR = vec4(color * light_color,art.a);
}
