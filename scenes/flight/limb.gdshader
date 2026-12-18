shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_front,fog_disabled;
void fragment(){
	float edge=abs(dot(NORMAL,VIEW));
	ALBEDO=vec3(.11,.47,1.)*1.9;
	ALPHA=smoothstep(.02,.26,edge);
}
