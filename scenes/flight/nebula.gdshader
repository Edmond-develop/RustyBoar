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
	float specks=stars(ray,186.,.54)*(.43+scatter)+stars(ray,97.,.84)*1.36+stars(ray,52.,.96)*2.87;
	col+=mix(vec3(.56,.78,1.),vec3(1.,.74,.44),f.b)*specks;
	COLOR=col+vec3(.00028,.00065,.0025);
}
