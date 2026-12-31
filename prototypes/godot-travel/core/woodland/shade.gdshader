shader_type canvas_item;
render_mode unshaded;
uniform float lean = 0.57;
instance uniform float object_height;
instance uniform float softness = 0.012;
varying float elevation;
void vertex(){
	elevation = clamp(-VERTEX.y/object_height,0.,1.);
	VERTEX.x += object_height*elevation*(lean+0.026*sin(TIME*1.32+MODEL_MATRIX[3].x*.023));
	VERTEX.y *= -0.37;
}
void fragment(){
	vec2 r = vec2(softness*(0.6+elevation),0.);
	float a = texture(TEXTURE,UV).a*.28;
	a += .18*(texture(TEXTURE,UV+r).a+texture(TEXTURE,UV-r).a+
		texture(TEXTURE,UV+r.yx).a+texture(TEXTURE,UV-r.yx).a);
	COLOR=vec4(.025,.051,.070,a*(.44-elevation*.23));
}
