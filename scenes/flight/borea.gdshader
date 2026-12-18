shader_type spatial;
render_mode unshaded,fog_disabled;
uniform sampler2D weather : filter_linear_mipmap,repeat_enable;
varying vec3 p;
void vertex(){p=normalize(VERTEX);}
void fragment(){
	vec3 n=normalize(p);
	vec2 uv=vec2(atan(n.z,n.x)/6.2831853,asin(n.y)/3.1415927);
	vec3 base=texture(weather,uv*vec2(4.,2.)).rgb;
	vec3 ridge=texture(weather,uv*vec2(13.,6.)+base.rg*.12).rgb;
	float height=.53*base.r+.34*ridge.g+.13*texture(weather,uv*36.).r;
	float land=smoothstep(.52,.539,height);
	float frost=smoothstep(.36,.65,height*.5+abs(n.y)*.65+ridge.r*.13);
	vec3 rock=mix(vec3(.032,.11,.14),vec3(.86,.95,1.),frost)*(.78+.46*ridge.b);
	vec3 ocean=mix(vec3(.003,.026,.13),vec3(.009,.34,.49),smoothstep(.18,.59,height));
	vec2 wind=uv*vec2(6.,7.)+vec2(TIME*.0017,.12*sin(uv.x*18.85+1.6*base.g));
	float cover=texture(weather,wind).r*.74+.26*texture(weather,wind*2.+ridge.rg*.06).g;
	vec3 surface=mix(mix(ocean,rock,land),vec3(.88,.96,1.),smoothstep(.39,.66,cover)*.94);
	float lit=dot(n,normalize(vec3(-.84,.49,.26)));
	float edge=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	vec3 col=surface*(vec3(.012,.024,.059)+max(lit,0.)*vec3(1.05,1.,.93));
	col+=vec3(.12,.47,1.)*(.081+pow(edge,3.)*1.25)*smoothstep(-.28,.6,lit);
	col+=vec3(.034,.12,.32)*pow(edge,6.);
	ALBEDO=col;
}
