shader_type canvas_item;
render_mode unshaded;

// xy = botas en coordenadas del mundo, z = altura, w = profundidad en planta.
uniform vec4 travellers[3];
instance uniform float anchor_z;
instance uniform float flex = 0.;
instance uniform bool wind_cut = false;
varying vec4 tint;
varying vec2 world;
varying float cover_alpha;
void vertex() {
	// El tronco y la raíz se quedan en su punto de apoyo.
	if(flex>0.){
		vec2 base = MODEL_MATRIX[3].xy;
		float t = TIME + base.x*.0031;
		float gust = sin(t*1.17)+.52*sin(t*2.13+base.y*.031);
		float sway = .015*flex*gust+.004*flex*sin(TIME*3.1+base.x*.019);
		if(flex>1.){
			for(int i=0;i<3;i++){
				vec2 gap=base-travellers[i].xy;
				if(travellers[i].z>0.){
					sway+=.48*clamp(gap.x/19.,-1.,1.)*(1.-smoothstep(14.,65.,length(gap)));
				}
			}
		}
		VERTEX.x -= VERTEX.y*sway;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	cover_alpha = COLOR.a;
	COLOR.a = 1.0;
	tint = COLOR;
}
void fragment() {
	if (flex == 1.) {
		float reach = abs(UV.x-.5)*smoothstep(.29,.76,1.-UV.y);
		float phase = TIME*2.7 + world.x*.022 + world.y*.039;
		vec2 uv = UV+vec2(sin(phase)*.008,cos(1.3*phase)*.004)*reach;
		COLOR=texture(TEXTURE,uv)*tint;
		if (wind_cut) COLOR.a*=1.-smoothstep(.95,.999,uv.x+.008*sin(uv.y*131.));
	}
	if (cover_alpha < 1.0) {
		float reveal = 0.0;
		for (int i = 0; i < 3; i++) {
			vec4 p = travellers[i];
			if (p.z > 0.0 && p.w < anchor_z) {
				vec2 delta = world - p.xy + vec2(0.0, p.z*0.52);
				vec2 radii = vec2(p.z*0.34 + 14.0, p.z*0.57 + 9.0);
				reveal = max(reveal, 1.0 - smoothstep(0.67,1.18,length(delta/radii)));
			}
		}
		// El contacto con el suelo sigue señalando el obstáculo.
		reveal *= 1.0 - smoothstep(0.87,0.995,UV.y);
		COLOR.a *= mix(1.0,cover_alpha,reveal);
	}
}
