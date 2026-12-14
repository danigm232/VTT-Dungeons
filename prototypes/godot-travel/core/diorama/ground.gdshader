shader_type canvas_item;
render_mode unshaded;
uniform sampler2D distance_map : filter_linear, repeat_disable;
uniform sampler2D roots : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wall_art : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 field_size;
uniform vec2 field_origin;
uniform float edge;
uniform bool inspect = false;

float dist(vec2 p) {
	return texture(distance_map,(p-field_origin)/field_size).r;
}
float hash(vec2 p) {
	return fract(sin(dot(mod(p,vec2(71.0)),vec2(41.7,289.1)))*4375.3);
}
float noise(vec2 p) {
	vec2 g=floor(p);
	vec2 t=smoothstep(vec2(0.), vec2(1.),fract(p));
	return mix(mix(hash(g),hash(g+vec2(1,0)),t.x),mix(hash(g+vec2(0,1)),hash(g+vec2(1)),t.x),t.y);
}
void fragment(){
	vec2 p=UV;
	float d=dist(p);
	float cap=max(1.-smoothstep(0.,6.,p.x),smoothstep(edge-6.,edge,p.x));
	d=max(d,min(min(p.x,edge-p.x),2.-abs(p.y)));
	float f=noise(p*0.52)*0.54+noise(p*2.7)*0.30+noise(p*15.)*0.16;
	float coast=smoothstep(145.,240.,p.x+f*10.);
	float woodland=smoothstep(8.,65.,p.x)*(1.-smoothstep(148.,208.,p.x));
	float border=2.9+woodland*8.+1.65*f+cap*3.;
	vec2 tile=p/9.+.023*noise(p*.63);
	vec3 soil=texture(dirt,tile).rgb;
	vec3 stone=texture(rock,p/5.5).rgb;
	float shade=0.76+0.37*noise(p*0.22)+0.26*f;
	vec3 path=mix(soil*vec3(1.28,1.21,1.12),stone*vec3(1.31,1.19,1.06),0.08+coast*0.77);
	vec3 moss=texture(roots,p/11.).rgb*vec3(1.28,1.49,1.14)+vec3(.04,.073,.02)*f;
	vec3 rim=mix(moss,stone*.72,coast*.78+0.08);
	vec3 col=mix(rim,path,smoothstep(-.24,.92,d+f*.9-.34))*shade;
	col*=.54+.46*smoothstep(-border,0.,d);
	float land=d;
	if(cap>.01)land=max(land, -abs(p.y)*.65-abs(min(0.,min(p.x,edge-p.x)))*.32+cap*12.-11.);
	float coverage=smoothstep(-border-.2,-border+.25,land);
	if(woodland>.85) coverage=max(coverage,smoothstep(.86,.99,woodland));
	if(coverage<1.){
		// El frente de la cornisa continúa verticalmente hasta el mar.
		float top=0.;
		for(int i=1;i<=9;i++){
			float dy=float(i)*1.25;
			float back=dist(p-vec2(0.,dy));
			if(back>-border){top=dy+clamp(back+border,0.,1.25);break;}
		}
		if(top>0.){
			vec3 wall=texture(wall_art,vec2(p.x/14.,.37+.048*top)).rgb;
			col=mix(wall*vec3(.80,.86,.92),col,coverage);
			coverage=max(coverage,1.-smoothstep(8.,11.25,top));
		}
	}
	if(inspect){
		col=mix(col,d>0.30?vec3(.16,.88,.69):vec3(.68,.16,.12),.44);
		if(abs(d-.30)<.075) col=vec3(1.,.94,.56);
	}
	COLOR=vec4(col,coverage);
}
