shader_type canvas_item;
uniform float suit=0.;
void fragment(){
	vec2 p=abs((UV-.5)*2.);
	float v=pow(p.x,4.)+pow(p.y,4.);
	float rim=smoothstep(.86,1.51,v);
	float seal=smoothstep(1.11,1.17,v);
	float line=exp(-abs(v-1.05)*116.);
	COLOR=vec4(mix(vec3(.028,.12,.19),vec3(.008,.015,.05),seal)+vec3(.053,.43,.71)*line,(.56*rim+.37*seal+.38*line)*suit);
}
