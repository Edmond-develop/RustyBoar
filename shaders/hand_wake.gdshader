shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age=0.;
void fragment(){
	vec2 pos=(UV-.5)*vec2(2.16,1.94);
	float angle=atan(pos.y,pos.x+.00001);
	float radius=length(pos)+.018*sin(angle*7.+age*4.)+.009*cos(angle*15.-age*2.);
	float wave=radius-(.10+.86*age-.17*age*age);
	float fold=exp(-abs(wave)*42.)+.46*exp(-abs(wave+.142)*58.);
	float foam=exp(-abs(wave+.053)*18.)*(.54+.46*sin(angle*25.4+radius*28.))*max(0.,1.-age*2.7);
	float light=clamp(.65+.26*sin(angle*3.1)+.09*cos(angle*11.),0.,1.);
	ALBEDO=mix(vec3(.12,.32,.41),vec3(.84,.97,1.),clamp(fold*1.86+foam,0.,1.));
	ALPHA=min(1.,fold+foam)*light*(1.-smoothstep(.23,1.,age))*smoothstep(0.,.04,age);
}
