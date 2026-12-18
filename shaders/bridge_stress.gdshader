shader_type spatial;
render_mode cull_disabled,unshaded;
uniform float progress=0.;
void fragment(){
	float edge=abs(UV.x);
	if(UV.y>progress || edge>smoothstep(UV.y,UV.y+.14,progress)) discard;
	ALBEDO=mix(vec3(.014,.062,.105),vec3(.39,.79,.92),smoothstep(.38,.93,edge));
}
