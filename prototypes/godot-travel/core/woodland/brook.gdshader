shader_type canvas_item;
render_mode unshaded;
uniform sampler2D clouds : repeat_enable, filter_linear;
uniform sampler2D bed : repeat_enable, filter_linear_mipmap, source_color;
void fragment() {
	vec2 p = UV;
	float t = TIME;
	float depth = smoothstep(0.,.21,min(p.x,1.-p.x));
	float wave = texture(clouds,vec2(p.x*.62,p.y*.81-t*.034)).r;
	vec2 flow = p + vec2(.062,.04)*(wave-.5);
	float ripple = texture(clouds,flow*vec2(1.4,2.77)-vec2(.02,.19)*t).r;
	float sky = texture(clouds,vec2(p.x*.46,p.y*.41)+.059*ripple).r;
	vec3 floor_color = texture(bed,flow+vec2(.006*ripple,-t*.04)).rgb;
	vec3 pool = mix(vec3(.056,.136,.136),vec3(.04,.40,.45),depth);
	pool += vec3(.27,.40,.49)*smoothstep(.41,.72,sky+.097*ripple)*depth;
	vec3 water = mix(pool,floor_color*vec3(.73,1.18,1.20),.22+.26*wave);
	float crest = smoothstep(.66,.80,ripple*.72+wave*.28);
	float rocks = texture(clouds,vec2(p.x*.9,p.y*.82)).r;
	float foam = smoothstep(.50,.68,rocks)*smoothstep(.41,.70,ripple)*(1.-depth);
	water += vec3(.66,.85,.82)*(crest+.59*foam);
	COLOR=vec4(water,1.);
}
