shader_type sky;
uniform sampler2D clouds : repeat_enable,filter_linear_mipmap;
float stars(vec3 d,float k,float threshold) {
	vec3 v=d*k;
	vec3 cell=floor(v);
	vec3 h=fract(cell*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yxz+33.33);
	h=fract((h.xxy+h.yxx)*h.zyx);
	vec3 p=fract(v)-.5-(h-.5)*.51;
	float r2=dot(p,p);
	float lum=fract(dot(h,vec3(19.2,47.7,62.1)));
	return smoothstep(threshold,1.,lum)*(exp(-r2*430.)*2.+exp(-r2*86.)*.076);
}
void sky(){
	vec3 ray=EYEDIR;
	vec3 pole=normalize(vec3(-.32,1.,.18));
	vec3 east=normalize(cross(pole,vec3(0.,0.,1.)));
	float lon=atan(dot(ray,east),dot(ray,cross(pole,east)))/6.2831853;
	float lat=dot(ray,pole);
	vec2 uv=vec2(lon*4.,lat*.84);
	vec3 f=textureLod(clouds,uv,0.).rgb;
	vec3 g=textureLod(clouds,uv*2.+f.rg*.18,0.).rgb;
	vec3 h=textureLod(clouds,uv*4.+g.gb*.072,0.).rgb;
	float band=lat+.27*(f.g-.52)+.11*(g.r-.5);
	float scatter=exp(-abs(band)*4.5)*(1.-smoothstep(.48,.98,abs(lat)));
	float structure=f.r*.46+g.g*.33+h.b*.21;
	float gas=smoothstep(.22,.74,structure)*scatter;
	float filament=smoothstep(.47,.67,structure+.13*g.b)*exp(-abs(band+.06)*7.);
	vec3 deep=vec3(.001,.002,.014)+vec3(.032,.026,.097)*scatter;
	vec3 tint=mix(vec3(.028,.35,.76),vec3(.65,.086,.37),smoothstep(-.7,.3,ray.x+.65*(g.r-.5)));
	vec3 col=deep+tint*gas*1.45+vec3(.32,.23,.62)*scatter*scatter*structure;
	col+=mix(vec3(.19,.88,1.),vec3(1.,.51,.19),smoothstep(-.46,.7,ray.x))*filament*.79;
	col*=.22+.78*smoothstep(.24,.56,g.b*.55+f.r*.45);
	col*=.026+.175*exp(-abs(band)*12.)*smoothstep(.32,.68,h.r);
	float specks=stars(ray,186.,.54)*(.43+scatter)+stars(ray,97.,.84)*1.36+stars(ray,52.,.96)*2.87;
	col+=mix(vec3(.56,.78,1.),vec3(1.,.74,.44),f.b)*specks;
	COLOR=col+vec3(.00028,.00065,.0025);
}
