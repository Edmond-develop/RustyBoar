shader_type spatial;
uniform sampler2D planks:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wear:repeat_enable,filter_linear_mipmap;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=VERTEX;
	n=NORMAL;
}
void fragment(){
	// Each finish uses the same units across cabins and stove parts.
	vec3 weights=n*n;
	weights*=weights;
	weights/=max(.001,dot(weights,vec3(1.)));
	vec3 a=texture(wear,p.zy*.89).rgb;
	vec3 b=texture(wear,p.xz*.89).rgb;
	vec3 c=texture(wear,p.xy*.89).rgb;
	vec3 grain=a*weights.x+b*weights.y+c*weights.z;
	vec3 albedo=COLOR.rgb;
	float rough=UV.y;
	if(abs(rough-.81)<.008){
		vec2 uv=vec2(dot(abs(n.xz),abs(n.xz))>.15?(abs(n.x)>abs(n.z)?p.z:p.x):p.z,abs(n.y)>.7?p.x:p.y);
		float streak=texture(planks,uv*vec2(.35,.91)).r;
		float grainline=sin(uv.y*310.+grain.r*11.+sin(uv.x*3.1)*2.);
		albedo*=clamp(.65+streak*2.7+grainline*.065,.45,1.4);
		albedo*=.77+.23*smoothstep(-.1,.42,p.y);
	} else if (UV.x<1.){
		albedo*=.69+.66*grain.r;
		albedo=mix(albedo,vec3(.39,.166,.054),smoothstep(.65,.9,grain.r)*UV.x);
	}
	vec3 bump=(a.bbg-.5)*vec3(0,1,1)*weights.x+(b.ggb-.5)*vec3(1,0,1)*weights.y+(c.gbg-.5)*vec3(1,1,0)*weights.z;
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(MODEL_NORMAL_MATRIX*bump,0.)).xyz*.52);
	ROUGHNESS=clamp(rough+(grain.r-.5)*.24,.15,1.);
	METALLIC=UV.x>1.?0.:UV.x;
	ALBEDO=albedo;
	EMISSION=albedo*max(UV.x-1.,0.)*2.3;
}
