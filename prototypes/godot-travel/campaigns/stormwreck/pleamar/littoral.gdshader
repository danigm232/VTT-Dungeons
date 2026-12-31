shader_type canvas_item;
render_mode unshaded;

// La escala queda anclada al último peldaño. Solo el agua responde al oleaje.
uniform float tide = 0.45;
uniform float chop = 0.35;
uniform float night = 0.0;
uniform bool offshore = false;
uniform bool spray = false;
uniform bool tidal_path = false;
uniform float motion = 1.0;
varying vec2 atlas;
varying vec4 grade;

void vertex() {
	grade = COLOR;
	// Sangrado para el zoom del diorama y pantallas anchas.
	vec2 bleed = spray ? vec2(0.0) : (UV - 0.5) * vec2(0.52, 0.84);
	VERTEX += bleed / TEXTURE_PIXEL_SIZE;
	atlas = UV + bleed;
}

float waterline(float x) {
	float y = mix(1146.0,1255.0,smoothstep(0.0,660.0,x));
	y -= 99.0 * smoothstep(1220.0,1780.0,x);
	y += 183.0 * smoothstep(1800.0,1985.0,x);
	y += 129.0 * smoothstep(1980.0,2260.0,x);
	return y;
}

void fragment() {
	vec2 uv = clamp(atlas, vec2(0.001), vec2(0.999));
	// En barca se ve más superficie de agua en primer plano.
	if (offshore && atlas.y > 0.84) {
		uv.y = 0.84 + (atlas.y-0.84) * 0.59;
	}
	vec2 p = uv * vec2(2688.0,1512.0);
	float t = TIME * motion;
	float wash = 0.0;
	float breaker = 0.0;
	float line = waterline(p.x);
	float reach = p.y - line + (tide-0.42)*28.0;
	if (reach > -34.0) {
		// Dejar rígidos los bloques del primer plano y ambas escalinatas.
		float blocks = smoothstep(106.0,174.0,abs(p.x-323.0) + max(0.0,1290.0-p.y)*0.45);
		blocks *= smoothstep(86.0,141.0,length((p-vec2(1687.0,1437.0))*vec2(0.92,1.7)));
		float swell = sin(p.y*0.044+p.x*0.009+t*2.35+sin(p.x*0.016+t*0.64)*0.56);
		float ripple = sin(p.y*0.12-p.x*0.027+t*3.1);
		float crest = swell*0.74+ripple*0.26;
		float wet = smoothstep(-16.0,19.0,reach+12.0*crest)*blocks;
		vec2 drift = vec2(2.6*sin(p.y*0.057-t*1.6)+ripple,3.8*crest+7.0*(tide-0.45));
		uv += drift*TEXTURE_PIXEL_SIZE*wet*(0.78+chop*0.82);
		// El frente avanza hacia la roca y se abre alrededor de los bloques.
		float channel = sin(p.x*0.019 + ripple*0.55) + 0.45*cos(p.x*0.051-t*0.68);
		float cycle = fract(t*0.215 + channel*0.074 + reach/186.0);
		float front = smoothstep(0.56,0.84,cycle) * (1.0-smoothstep(0.84,1.0,cycle));
		float lace = sin(p.x*0.068+crest*2.7)*cos(p.y*0.145+t*1.76) + ripple;
		breaker = wet * front * (1.0-smoothstep(38.0,212.0,reach));
		breaker *= (0.32 + 0.68*smoothstep(-0.74,0.85,lace)) * (0.58+0.58*chop);
		wash = wet * smoothstep(0.41,1.0,crest) * (1.0-smoothstep(0.0,112.0,reach));
	}
	vec3 paint = texture(TEXTURE,uv).rgb;
	vec3 color = paint*grade.rgb;
	color += vec3(0.66,0.84,0.89)*wash*(0.21+0.28*chop)*grade.rgb;
	color = mix(color, vec3(0.84,0.95,0.98)*grade.rgb, min(0.86,breaker));
	// Las setas conservan color dentro del túnel incluso sin luz exterior.
	float cave = 1.0 - smoothstep(0.64,1.0,length((p-vec2(1610.0,1064.0))/vec2(319.0,174.0)));
	float glow = smoothstep(0.08,0.42,max(paint.g,paint.b)-paint.r*0.72);
	color += paint * cave*glow*(night*0.93+0.14+0.07*sin(t*1.7+p.x*0.03));
	// El cielo de la ruta se disuelve en la bruma, sin transparentar
	// los prismas de basalto ni proyectar nubes sobre la pared.
	float ridge = 757.0-127.0*smoothstep(0.0,126.0,p.x)
		-225.0*smoothstep(292.0,382.0,p.x)-60.0*smoothstep(405.0,554.0,p.x)
		+40.0*smoothstep(584.0,732.0,p.x);
	float cliff = smoothstep(ridge-14.0,ridge+13.0,p.y);
	float sky = smoothstep(0.005,0.232,atlas.x+0.013*sin(p.y*0.013)+0.007*cos(p.y*0.042));
	float edge = mix(sky,smoothstep(0.0,0.055,atlas.x),cliff);
	if (spray) {
		float cut = tidal_path ? 1300.0 : mix(1220.0,1010.0,smoothstep(220.0,810.0,p.x));
		cut += sin(p.x*0.024)*8.0+sin(p.x*0.071)*4.0;
		edge *= smoothstep(cut-42.0,cut+62.0,p.y);
	}
	edge *= smoothstep(-0.043,0.003,atlas.y);
	float shade = 1.0 - smoothstep(0.992,1.055,atlas.x)*0.86;
	float foot = offshore ? 1.105 : 1.0;
	color = mix(color, vec3(0.065,0.19,0.22)*grade.rgb, smoothstep(foot-0.013,foot+0.013,atlas.y));
	COLOR = vec4(color*shade,edge*grade.a);
}
