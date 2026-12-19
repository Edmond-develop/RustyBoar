shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler3D mist : repeat_enable, filter_linear;
uniform vec3 sun;
varying vec3 local;
void vertex(){ local=VERTEX; }
void fragment(){
	vec3 n=normalize(local);
	float mu=clamp(dot(NORMAL,VIEW),0.,1.);
	float phase=TIME*.012;
	vec3 q=n;
	q.xz=mat2(vec2(cos(phase),sin(phase)),vec2(-sin(phase),cos(phase)))*q.xz;
	// Elliptical storm carried by a retrograde jet.
	vec2 vortex=vec2(dot(q,vec3(.88,0.,.475)),q.y+.22)*vec2(4.,8.);
	float radius=length(vortex);
	float storm=(1.-smoothstep(.15,1.35,radius))*smoothstep(.2,.6,q.z);
	float swirl=storm*5.;
	q.y+=storm*(vortex.y*(cos(swirl)-1.)+vortex.x*sin(swirl))*.103;
	float flow=texture(mist,q*vec3(.75,2.,.75)).r;
	float frost=texture(mist,q*vec3(2.,11.,2.)+.13*flow).r;
	float lat=q.y+.054*(flow-.5)+.013*(frost-.5);
	vec3 bands=texture(grain,vec2(.4+lat*.012,lat*.61)).rgb;
	float streak=texture(grain,vec2(.19+flow*.035,lat*2.7)).r;
	float tone=clamp(.27+.22*cos(lat*21.+3.*bands.b)+.074*sin(lat*56.)+.24*frost+.41*bands.r-.2*streak,0.,1.);
	vec3 gas=mix(vec3(.032,.135,.26),vec3(.39,.64,.69),smoothstep(.12,.59,tone));
	gas=mix(gas,vec3(1.,.75,.48),smoothstep(.51,.89,tone));
	gas=mix(gas,vec3(.94,.38,.16),storm*clamp(.78+.18*sin(32.*radius+flow*7.),.1,1.));
	gas*=.68+.46*streak+.29*frost;
	float lit=dot(n,sun);
	float t=-n.y/sun.y;
	float ring=length(n+t*sun);
	float shade=smoothstep(1.23,1.3,ring)*(1.-smoothstep(2.17,2.24,ring))*step(0.,t);
	shade*=1.-smoothstep(1.79,1.835,ring)*(1.-smoothstep(1.87,1.91,ring));
	vec3 col=gas*(vec3(.012,.026,.067)+vec3(.91,.83,.8)*pow(max(0.,lit),.68)*(1.-.76*shade));
	col+=vec3(.11,.51,1.3)*pow(1.-mu,3.8)*(.08+smoothstep(-.35,.4,lit));
	ALBEDO=col;
}