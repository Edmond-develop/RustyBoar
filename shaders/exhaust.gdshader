shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled;
void fragment(){
	float y=UV.y;
	float ripples=sin(UV.x*62.832+TIME*18.+sin(y*14.1-TIME*23.));
	float shock=.5+.5*cos(y*31.+.4*ripples);
	float fire=1.-smoothstep(.27,1.,y+.059*ripples);
	ALBEDO=mix(vec3(.43,.88,1.),vec3(.018,.19,.92),smoothstep(.05,.46,y))*(1.55+shock*2.);
	ALPHA=fire*(.67+.26*ripples);
}
