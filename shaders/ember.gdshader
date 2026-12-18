shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform sampler2D eddy:repeat_enable,filter_linear;
uniform vec3 wind;
uniform float phase;
void vertex(){
	// Vertical camera-facing ribbon. Tilt increases with height above the coals.
	vec3 up=vec3(0.,1.,0.);
	vec3 right=normalize(cross(up,INV_VIEW_MATRIX[2].xyz+vec3(.0001,0.,0.)));
	vec3 pos=MODEL_MATRIX[3].xyz+VERTEX.x*right+up*VERTEX.y;
	float k=1.-UV.y;
	pos+=wind*k*k*.59;
	MODELVIEW_MATRIX=VIEW_MATRIX;
	VERTEX=pos;
}
void fragment(){
	float y=1.-UV.y;
	float t=TIME+phase;
	vec2 q=vec2(UV.x*1.52,UV.y*.94+t*.73);
	float swirl=texture(eddy,q*.51).g-.5;
	float detail=texture(eddy,q*1.24+vec2(.71,t*.2)).r-.5;
	float x=(UV.x-.5)*2.+swirl*.78*y+.055*sin(t*7.+y*4.);
	float edge=abs(x)+y*.71;
	float fuel=.69-edge+swirl*.36+detail*.32+.076*sin(22.*x+swirl*6.+t*3.);
	float flame=smoothstep(-.04,.105,fuel)*(1.-smoothstep(.59,.98,y))*smoothstep(0.,.14,y);
	vec3 heat=mix(vec3(1.,.092,.005),vec3(1.,.52,.053),smoothstep(.05,.4,fuel));
	heat=mix(heat,vec3(1.,.89,.44),smoothstep(.37,.61,fuel));
	ALBEDO=heat*2.7;
	ALPHA=flame*.89;
}