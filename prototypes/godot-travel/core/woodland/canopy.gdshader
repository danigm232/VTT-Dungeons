shader_type canvas_item;
render_mode unshaded, blend_mix;

// Una sola pasada sobre el mundo. La interfaz se pinta después, sin desenfoque.
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform vec2 fire;
uniform vec2 lantern;
uniform vec4 people[3];
uniform float sun = 1.0;
uniform float strength = 1.0;
uniform float wind = 1.0;
uniform float slope = 0.52;
uniform float moisture = 0.0;
uniform bool side_view;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy;
}
float sample_cloud(vec2 p) {
	return texture(clouds,p).r;
}
void fragment() {
	vec2 st = SCREEN_UV;
	float t = TIME*wind;
	vec2 p = world;
	float foot = 0.0;
	float portrait = 0.0;
	for(int i=0; i<3; i++){
		vec2 rel = (p-people[i].xy+vec2(0.,people[i].z*0.52))/vec2(78.,110.);
		foot = max(foot,(1.-smoothstep(.41,1.08,dot(rel,rel)))*people[i].w);
		vec2 head = (p-people[i].xy+vec2(0.,people[i].z*.82))/vec2(27.,33.);
		portrait = max(portrait,(1.-smoothstep(.21,1.08,dot(head,head)))*people[i].w);
	}
	float top = 1.-smoothstep(.01,.30,st.y);
	float near_mask = smoothstep(.78,1.03,st.y);
	float focus = (max(0.94*top,near_mask*1.35))*(1.-foot);
	vec3 raw = textureLod(frame,st,0.).rgb;
	vec3 blurred = textureLod(frame,st,1.55).rgb;
	vec3 scene = mix(raw,blurred,min(0.81,focus*.74));
	// Recuperar los detalles pequeños de pelo y ojos sin aclarar el fondo.
	float low_key = 1.-smoothstep(.23,.64,blurred.g);
	scene += portrait*low_key*sun*(.16*raw + .42*clamp(raw-blurred,vec3(-.12),vec3(.12)));
	// Las manchas siguen al mundo. Ramas altas y bajas oscilan a distinta velocidad.
	vec2 drift = vec2(5.3*sin(t*.71+p.y*.004), 2.8*cos(t*1.23+p.x*.004));
	vec2 ground = p+drift;
	float crown = sample_cloud(ground*vec2(.00089,.00125));
	float lace = sample_cloud(ground*.0036 + .041*sin(t*.5+ground.y*.003));
	float shade = smoothstep(.30,.68,0.70*crown+.30*lace);
	float pools = smoothstep(.495,.73,crown*.57+lace*.43);
	float axis = p.x-slope*p.y;
	float bank = sample_cloud(vec2(axis*.00046+.004*sin(t*.29), p.y*.00013));
	float shafts = sample_cloud(vec2(axis*.0024+.009*sin(t*.45),p.y*.00011));
	float thin = sample_cloud(vec2(axis*.0127+.013*sin(t*.37),.37));
	float beams = smoothstep(.47,.75,bank*.71+shafts*.29)*(.44+.48*shafts+.23*thin);
	beams *= side_view ? smoothstep(.03,.28,st.y)*(1.-smoothstep(.62,.85,st.y)) : 1.;
	beams *= (1.-.86*st.y)*sun;
	float sky = side_view ? smoothstep(.055,.41,st.y) : 1.;
	float openness = (0.28 + 0.57*shade + 0.27*pools);
	vec3 light = mix(vec3(.47,.67,.82),vec3(1.24,1.14,.96),openness);
	light += vec3(.14,.10,.045)*pools;
	light = mix(light,vec3(1.05,1.02,1.03),foot*.52);
	vec3 color = scene * (1.+.42*foot*(1.-sun)) * mix(vec3(.95,1.,1.05),light,sun*sky);
	float luma = dot(scene,vec3(.22,.68,.10));
	color += vec3(.001,.036,.053)*(1.-smoothstep(.09,.44,luma))*(.53+.47*sun);
	color += vec3(1.,.85,.49)*beams*(.25+.20*(1.-luma))*(1.-.54*foot);
	// Velos de aire frío en los huecos del dosel.
	float mist = smoothstep(.38,.72,sample_cloud(p*.00094+vec2(-.008*t,.46)));
	vec2 fog_pos = (p-fire)/vec2(820.,340.);
	float air = (top*.13+moisture*.085)*mist + .049*mist*exp(-dot(fog_pos,fog_pos));
	color = mix(color, vec3(.61,.79,.80)*(.40+.6*sun),air*(1.-foot));
	// Luz de la hoguera, a la altura de la olla, y farol del paso.
	vec2 df = (p-fire)/vec2(154.,93.);
	vec2 dl = (p-lantern)/vec2(62.,70.);
	float flicker = 1.+.06*sin(9.7*t)+.024*sin(21.3*t);
	float glow = exp(-dot(df,df))*flicker + exp(-dot(dl,dl))*.52;
	color += vec3(1.,.46,.085)*(1.-.73*foot)*glow*(.14+scene.r*.31)*(1.12-.33*sun);
	color += vec3(1.,.65,.21)*(1.-foot)*exp(-dot(df,df)*23.)*.35*flicker;
	vec3 soft = textureLod(frame,st,3.35).rgb;
	color += max(soft-vec3(.55,.53,.42),vec3(0.))*.18*sun;
	vec2 radius = (st-.5)*vec2(1.15,1.42);
	color *= 1.-.29*smoothstep(.22,.85,dot(radius,radius));
	COLOR = vec4(mix(raw,color,strength),1.);
}
