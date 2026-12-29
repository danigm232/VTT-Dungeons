shader_type canvas_item;
render_mode unshaded;

// Una lámina estrecha entre las dos paredes del barranco. Los hilos
// se aceleran al caer, con espuma clara en el labio de basalto.
uniform float motion = 1.0;
void fragment() {
	float y = UV.y;
	float t = TIME*motion;
	float x = (UV.x-0.5) * (1.0+0.22*y);
	x += 0.009*sin(25.0*y-t*2.7)+0.01*cos(y*43.0-t*4.8);
	float thread = x + sin(x*23.0+0.3)*0.019 + sin(x*42.0+1.4)*0.012;
	float ribbon = 0.48 + 0.23*cos(thread*33.0) + 0.12*sin(thread*129.0) + 0.18*cos(x*259.0);
	float drop = sqrt(y+0.01)*31.0 - t*6.4;
	float fleck = pow(max(0.0,cos(drop+sin(thread*44.0)*2.1)),5.0);
	fleck += 0.35*pow(max(0.0,cos(drop*2.7 + sin(x*86.0)*2.1)),4.0);
	float white = smoothstep(0.56,1.08,ribbon+fleck*0.34);
	vec3 water = mix(vec3(0.11,0.31,0.37),vec3(0.45,0.72,0.74),ribbon);
	water = mix(water, vec3(0.78,0.9,0.86),white*0.57+0.41*exp(-y*32.0));
	water *= 1.0 - 0.32*smoothstep(0.293,0.32,y)*(1.0-smoothstep(0.32,0.39,y));
	float edge = 1.0-smoothstep(0.39,0.49,abs(x)+0.013*cos(drop));
	COLOR *= vec4(water,edge);
}
