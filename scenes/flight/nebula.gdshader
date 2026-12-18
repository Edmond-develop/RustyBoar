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
void sky(){
	vec3 ray=EYEDIR;
	vec2 p=ray.xy+ray.z*vec2(.34,-.16);
	vec3 f=textureLod(clouds,p*.58,0.).rgb;
	vec3 g=textureLod(clouds,p*1.14+f.rg*.18,0.).rgb;
	vec3 h=textureLod(clouds,p*2.36+g.gb*.072,0.).rgb;
	float vein=sin(ray.x*3.4+ray.z*1.15)*.15;
	float band=ray.y-ray.x*.34+vein+.27*(f.g-.52)+.11*(g.r-.5);
	float scatter=exp(-abs(band)*4.1);
	float structure=f.r*.46+g.g*.33+h.b*.21;
	float gas=smoothstep(.22,.74,structure)*scatter;
	float filament=smoothstep(.47,.67,structure+.13*g.b)*exp(-abs(band+.06)*7.);
	vec3 deep=vec3(.001,.002,.014)+vec3(.032,.026,.097)*scatter;
	vec3 tint=mix(vec3(.028,.35,.76),vec3(.65,.086,.37),smoothstep(-.7,.3,ray.x+.65*(g.r-.5)));
	vec3 col=deep+tint*gas*1.45+vec3(.32,.23,.62)*scatter*scatter*structure;
	col+=mix(vec3(.19,.88,1.),vec3(1.,.51,.19),smoothstep(-.46,.7,ray.x))*filament*.79;
	col*=.22+.78*smoothstep(.24,.56,g.b*.55+f.r*.45);
	float specks=stars(ray,194.,.84)+stars(ray,94.,.93)*1.8+stars(ray,46.,.964)*4.2;
	col+=mix(vec3(.6,.81,1.),vec3(1.,.78,.53),f.b)*specks;
	vec2 sun=(ray.xy-vec2(-.463,.221));
	float r=length(sun);
	if(ray.z<0.){
		col+=vec3(.85,.54,.25)*(3.1*exp(-r*26.)+.096*exp(-r*3.)+12.*(1.-smoothstep(.013,.014,r)));
		col+=vec3(1.,.66,.25)*exp(-abs(sun.y)*560.-abs(sun.x)*8.)*.68;
	}
	COLOR=col;
}
