shader_type canvas_item;
render_mode unshaded;
uniform sampler2D distance_map : filter_linear, repeat_disable;
uniform sampler2D graining : filter_linear, repeat_enable;
uniform sampler2D roots : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wall_art : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D loam : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 field_size;
uniform vec2 field_origin;
uniform float edge;
uniform bool inspect = false;

float dist(vec2 p) {
	return texture(distance_map,(p-field_origin)/field_size).r;
}
float noise(vec2 p) {
	return texture(graining,(p+.5)/256.).r;
}
void fragment(){
	vec2 p=UV;
	float d=dist(p);
	float cap=max(1.-smoothstep(0.,6.,p.x),smoothstep(edge-6.,edge,p.x));
	if(cap>0.) d=max(d,min(min(p.x,edge-p.x),2.-abs(p.y)));
	float f=noise(p*0.52)*0.54+noise(p*2.7)*0.30+noise(p*15.)*0.16;
	float coast=smoothstep(145.,240.,p.x+f*10.);
	float woodland=1.-smoothstep(169.,208.,p.x);
	float border=2.9+woodland*1.35+1.65*f+cap*3.;
	// La misma mancha de tierra continúa a través de los cruces y los recodos.
	vec2 q=p+vec2(.52*noise(p*.49),.8*noise(p*.31));
	vec2 skew=mat2(vec2(.74,-.67),vec2(.67,.74))*q;
	float wear=noise(p*.23)*.50+f*.50;
	float broad=smoothstep(.35,.68,wear);
	vec3 soil=mix(texture(dirt,q/9.).rgb,texture(dirt,skew/6.4).rgb,broad);
	vec3 humus=texture(loam,skew/5.).rgb;
	vec3 stone=texture(rock,p/5.5).rgb;
	float shade=0.73+0.38*noise(p*0.22)+0.29*f;
	soil=mix(soil,humus*vec3(1.05,.82,.64),woodland*(.15+.46*(1.-broad)));
	vec3 path=mix(soil*vec3(1.33,1.21,1.08),stone*vec3(1.31,1.19,1.06),0.08+coast*0.77);
	vec3 moss=mix(texture(roots,skew/12.).rgb,texture(roots,q/7.6).rgb,broad);
	moss=mix(moss,humus*vec3(.39,.55,.31),.35+.24*woodland);
	moss=moss*vec3(1.13,1.5,1.21)+vec3(.03,.055,.027)*f;
	vec3 rim=mix(moss,stone*.72,coast*.78+0.08);
	float rough=d+(f-.5)*1.48;
	vec3 col=mix(rim,path,smoothstep(-.32,1.19,rough))*shade;
	col*=.54+.46*smoothstep(-border-woodland*10.,0.,d);
	col*=.81+.19*smoothstep(-.22,1.1,abs(rough-.05));
	float land=d;
	if(cap>.01)land=max(land, -abs(p.y)*.65-abs(min(0.,min(p.x,edge-p.x)))*.32+cap*12.-11.);
	float coverage=smoothstep(-border-.2,-border+.25,land);
	// El suelo retrocede con el collado. La parte baja permanece cubierta.
	float rise = smoothstep(167.,188.,p.x);
	float ridge = p.y + mix(76.,12.5,rise) + 1.62*f + .65*sin(p.x*.87);
	float plateau = smoothstep(-.77,.72,ridge)*(1.-smoothstep(193.,208.,p.x));
	// Aire más frío en el borde lejano del collado.
	col = mix(col,vec3(.29,.44,.49),rise*(1.-smoothstep(-2.,7.,ridge))*.50);
	coverage=max(coverage,plateau);
	// Ventana hacia la garganta del Retiro, entre el camino alto y el bosque.
	float terrace = p.y + 4.12 + 1.3*f + .33*sin(p.x) + 33.*smoothstep(5.,21.,p.x);
	coverage *= max(smoothstep(-.30,.31,terrace),max(smoothstep(0.,.26,d),smoothstep(17.,25.,p.x)));
	if(coverage<1. && p.x>=191.){
		// El frente de la cornisa continúa verticalmente hasta el mar.
		float top=0.;
		for(int i=1;i<=9;i++){
			float dy=float(i)*1.25;
			float back=dist(p-vec2(0.,dy));
			if(back>-border){top=dy+clamp(back+border,0.,1.25);break;}
		}
		if(top>0.){
			vec3 wall=texture(wall_art,vec2(p.x/14.,.37+.048*top+.018*f)).rgb;
			col=mix(wall*vec3(.80,.86,.92),col,coverage);
			coverage=max(coverage,1.-smoothstep(8.,11.25,top));
		}
	}
	// El saliente termina al encontrar la escalera. La roca de la
	// ilustración sostiene el tramo inferior, sin una segunda meseta.
	float step_zone = smoothstep(edge-13.0,edge-5.0,p.x);
	float join_step = smoothstep(edge-5.22,edge-3.95,p.x+f*.23);
	float ledge = smoothstep(-3.2,-1.0,d+f*.5);
	coverage *= (1.0-join_step)*mix(1.0,ledge,step_zone);
	col *= mix(vec3(1.),vec3(.75,.79,.80),step_zone);
	if(inspect){
		coverage=max(coverage, 0.62*smoothstep(-0.2,0.0,d));
		col=mix(col,d>0.30?vec3(.16,.88,.69):vec3(.68,.16,.12),.44);
		if(abs(d-.30)<.075) col=vec3(1.,.94,.56);
	}
	COLOR=vec4(col,coverage);
}
