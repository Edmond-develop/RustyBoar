shader_type sky;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
float stars(vec3 d,float density) {
	vec3 cell=d*density;
	float r=fract(sin(dot(floor(cell),vec3(127.1,311.7,74.7)))*4375.21);
	return smoothstep(.93,1.,r)*(1.-smoothstep(.028,.16,length(fract(cell)-.5)));
}

void sky(){
	vec3 ray=EYEDIR;
	vec3 key=normalize(vec3(-.84,.51,.24));
	vec3 core=normalize(vec3(-.32,-.63,-1.));
	float radius=.578;
	float t=dot(ray,core);
	vec3 tangent=ray*max(t,0.)-core;
	float dist=length(tangent)/radius;
	float dust=textureLod(weather,ray.xy*.54+ray.z*.2,1.).r;
	vec3 col=vec3(.001,.003,.013)+vec3(.058,.096,.19)*pow(dust,3.)*exp(-abs(ray.y-.36*ray.x-.16)*9.);
	col+=vec3(.86,.92,1.)*(stars(ray,84.)*2.7+stars(ray,203.)*.83);
	float day=smoothstep(-.2,.72,dot(normalize(tangent),key));
	vec3 air=vec3(.12,.48,1.)*day;
	col+=air*(.34*exp(-abs(dist-1.)*38.)+1.6*exp(-abs(dist-1.)*255.));
	if(dist<1.){
		float depth=sqrt(max(0.,1.-dist*dist));
		vec3 n=normalize(tangent/radius-ray*depth);
		vec2 uv=vec2(atan(n.z,n.x),asin(n.y))*vec2(.51,.87);
		float w=textureLod(weather,uv,0.).r;
		float ice=textureLod(weather,uv*2.13,0.).r;
		float land=smoothstep(.48,.53,w*.67+ice*.33);
		float haze=textureLod(weather,uv*vec2(1.7,4.2)+.052*ice,0.).r;
		float cloud=smoothstep(.37,.69,haze+.18*(ice-.5));
		float nl=dot(n,key);
		vec3 ocean=mix(vec3(.006,.057,.14),vec3(.014,.22,.33),w);
		vec3 rock=mix(vec3(.039,.105,.14),vec3(.84,.9,1.),smoothstep(.33,.64,ice+.23*w));
		vec3 planet=mix(mix(ocean,rock,land),vec3(.86,.95,1.),cloud);
		planet*=vec3(.015,.028,.06)+vec3(1.,.94,.83)*max(nl,0.)*1.52;
		planet+=air*(pow(1.-depth,3.)*1.64+.086);
		col=mix(planet,col,smoothstep(.999,1.,dist));
	}
	COLOR=col;
}
