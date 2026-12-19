shader_type sky;
uniform sampler2D clouds : repeat_enable,filter_linear_mipmap;
float stars(vec3 d,float k,float threshold) {
	vec3 v=d*k;
	vec3 cell=floor(v);
	float hash=fract(sin(dot(cell,vec3(127.1,311.7,74.7)))*4375.21);
	vec3 p=fract(v)-.5;
	float r=length(p);
	return smoothstep(threshold,1.,hash)*(exp(-r*r*240.)*2.+exp(-r*9.)*.4);
}
// Project along all three axes. The weights fall to zero at grazing angles.
vec3 cloud_field(vec3 ray,float frequency,vec2 warp){
	vec3 w=ray*ray;
	w*=w;
	w/=dot(w,vec3(1.));
	return w.x*textureLod(clouds,ray.zy*frequency+warp,0.).rgb
	     + w.y*textureLod(clouds,ray.xz*frequency+warp+.34,0.).rgb
	     + w.z*textureLod(clouds,ray.xy*frequency+warp+.72,0.).rgb;
}
void sky(){
	vec3 ray=normalize(EYEDIR);
	vec3 f=cloud_field(ray,.82,vec2(0.));
	vec3 g=cloud_field(ray,1.55,f.rg*.16);
	vec3 h=cloud_field(ray,3.8,g.gb*.071);
	float vein=sin(ray.x*3.4+ray.z*1.15)*.15;
	float band=ray.y-ray.x*.34+vein+.27*(f.g-.52)+.11*(g.r-.5);
	float scatter=exp(-abs(band)*4.1);
	float structure=f.r*.46+g.g*.33+h.b*.21;
	float gas=smoothstep(.22,.74,structure)*scatter;
	float filament=smoothstep(.47,.67,structure+.13*g.b)*exp(-abs(band+.06)*7.);
	vec3 deep=vec3(.001,.002,.014)+vec3(.032,.026,.097)*scatter;
	vec3 tint=mix(vec3(.028,.35,.76),vec3(.65,.086,.37),smoothstep(-.7,.3,ray.x+.65*(g.r-.5)));
	vec3 col=deep+tint*gas*.91+vec3(.32,.23,.62)*scatter*scatter*structure;
	col+=mix(vec3(.19,.88,1.),vec3(1.,.51,.19),smoothstep(-.46,.7,ray.x))*filament*.56;
	col*=.22+.78*smoothstep(.24,.56,g.b*.55+f.r*.45);
	float specks=stars(ray,194.,.84)+stars(ray,94.,.93)*1.8+stars(ray,46.,.964)*4.2;
	col+=mix(vec3(.6,.81,1.),vec3(1.,.78,.53),f.b)*specks;
	vec3 axis=normalize(vec3(-.463,.221,-.858));
	float r=length(ray-axis);
	vec3 along=normalize(cross(axis,vec3(0.,1.,0.)));
	vec3 up=cross(along,axis);
	float streak=exp(-abs(dot(ray,up))*540.-r*8.);
	col+=vec3(.85,.54,.25)*(3.1*exp(-r*26.)+.096*exp(-r*3.)+12.*(1.-smoothstep(.013,.014,r)));
	col+=vec3(1.,.66,.25)*streak*.68;
	// Departure world behind the courier. Intersect the sky ray with its sphere.
	vec3 pole=normalize(vec3(-.411,-.092,1.));
	float view_dot=dot(ray,pole);
	float limb=view_dot-.803;
	col=mix(col,vec3(.001,.003,.008)+vec3(.41,.6,1.)*specks*.88,smoothstep(.35,.76,ray.z)*.96);
	if(limb>-.064) {
		float near_t=view_dot-sqrt(max(0.,view_dot*view_dot-.803*.803));
		vec3 n=normalize(ray*near_t-pole);
		vec3 land=cloud_field(n*1.6,.98,vec2(.121));
		vec3 swirls=cloud_field(n,6.37,land.rg*.18);
		float field=cloud_field(n,15.1,swirls.gb*.1).r;
		float air=smoothstep(.435,.663,.51*land.g+.34*swirls.r+.15*field);
		float sun=max(dot(n,normalize(vec3(-.25,.84,-.51))),.0);
		vec3 sea=mix(vec3(.006,.026,.084),vec3(.071,.231,.436),land.r);
		vec3 rock=mix(sea,vec3(.378,.349,.294),smoothstep(.59,.664,land.b+.103*field));
		vec3 globe=mix(rock,vec3(.96,.982,1.),air)*(.035+sun*sun*.89);
		float horizon=exp(-abs(limb)*76.)*smoothstep(-.064,-.017,limb);
		globe+=vec3(.083,.32,.76)*sun*horizon;
		col=mix(col,globe,smoothstep(-.0008,.0008,limb));
		col+=vec3(.102,.381,.96)*horizon*sun+vec3(.51,.89,1.)*exp(-abs(limb)*448.)*sun*2.7;
	}
	COLOR=col;
}
