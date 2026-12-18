shader_type spatial;
render_mode cull_disabled,depth_draw_never,shadows_disabled;
uniform sampler2D weather : repeat_enable,filter_linear_mipmap;
varying vec2 drift;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	drift=p.xz*.19;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(p,1.));
	VERTEX.xy*=length(MODEL_MATRIX[0].xyz);
}
void fragment(){
	float fog=texture(weather,UV*.37+drift).r;
	float edge=1.-smoothstep(.06,.49,length(UV-.5));
	ALBEDO=vec3(.69,.85,.98);
	ALPHA=.28*edge*fog;
}
