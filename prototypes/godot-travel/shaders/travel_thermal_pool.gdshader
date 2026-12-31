shader_type canvas_item;
render_mode unshaded;
uniform float motion = 1.0;

void fragment() {
	vec2 p = UV * vec2(752.0,302.0) - vec2(376.0,246.0);
	float t = TIME * motion;
	float rim = 4.0*sin(p.x*0.047) + 1.8*cos(p.x*0.13) + 1.2*sin(p.x*0.091+t);
	float r = length((p + vec2(0.0,43.0+rim)) / vec2(329.0,57.0));
	float swell = sin(p.x*0.042 + t) * sin(p.y*0.19 - 2.0*t);
	float edge = 1.0 - smoothstep(0.94,1.04,r + swell*0.034);
	float foam = smoothstep(0.82,0.97,r + swell*0.03);
	float wave = sin(37.0*r - 2.2*t + 2.1*swell) + sin(p.y*0.68 + p.x*0.046 + 1.1*t + 2.0*swell)*0.43;
	vec3 water = mix(vec3(0.18,0.77,0.70),vec3(0.07,0.43,0.48),r);
	water += vec3(0.09,0.17,0.18)*(wave*0.31 + foam + 0.3*swell);
	float alpha = edge * (1.0-smoothstep(-47.0,28.0,p.y));
	float steam = 0.0;
	float flow = 0.0;
	for(int i=0; i<4; i++) {
		float x = (float(i)-1.5)*118.0;
		float y = -83.0 + abs(x)*0.092;
		vec2 d = p - vec2(x,y);
		float fall = -d.y / (68.0 + 12.0*sin(x*0.15));
		float dist = abs(d.x - fall*fall*8.0 - 0.55*sin(p.y*0.19-t*6.0));
		float width = mix(5.1,2.4,clamp(fall,0.0,1.0));
		float jet = (1.0-smoothstep(width-1.6,width+1.6,dist)) * smoothstep(-0.07,0.02,fall) * (1.0-smoothstep(0.94,1.0,fall));
		float ripple = length(d * vec2(1.0,3.8));
		float ring = (0.5+0.5*sin(ripple*0.49-t*5.0))*(1.0-smoothstep(4.0,45.0,ripple));
		flow = max(flow, jet*(0.74+0.14*cos(d.y*0.21-t*9.0)+0.09*sin(d.x*2.7+t)) + ring*0.72);
		d.x += sin(t*0.59+float(i))*13.0 + 0.24*d.y;
		steam += max(0.0, 1.0-length((d+vec2(0.0,22.0))/vec2(68.0,63.0))) * (0.27+0.09*sin(d.y*0.11+t));
	}
	float white = min(1.0,flow+steam);
	COLOR *= vec4(mix(water,vec3(0.84,0.98,1.0),white), max(alpha,white));
}
