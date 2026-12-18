shader_type spatial;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D ice_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ice_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
#include "res://shaders/stone.gdshaderinc"
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=surface_normal(mat3(MODEL_MATRIX),NORMAL);
}
void fragment(){
	vec3 n=normalize(wn);
	float detail=1.-smoothstep(45.,160.,distance(wp,CAMERA_POSITION_WORLD));
	float slope=wp.y+.29*wp.x+.24*sin(wp.x*.78)+.43*wp.z;
	float band=.5+.24*sin(slope*.83)+.22*cos(slope*.327+wp.x*.43);
	vec3 grain;
	vec3 stone=exposed_stone(rock_tex,rock_nrm,wp,n,.133,detail,band,grain);
	float lum=dot(stone,vec3(.28,.55,.17));
	float seam=abs(sin(slope*3.1+stone.g*1.9+.38*sin(slope*5.)));
	float edge=1.-smoothstep(.025,.19,seam);
	vec3 granite=mix(stone,vec3(lum),.49)*mix(vec3(.48,.62,.8),vec3(.87,.86,.89),band);
	granite*=1.-edge*.35*detail;
	vec2 uv=vec2(wp.x+.41*wp.z,wp.y+.24*wp.z);
	float runnel=texture(ice_tex,uv*vec2(.26,.085)).g;
	float glaze=smoothstep(.57,.98,.44*runnel+.31*band+.31*lum+.28*edge);
	vec2 ripple=texture(ice_nrm,uv*.47).rg*2.-1.;
	float drift=smoothstep(.31,.77,n.y+.31*grain.y+.3*(runnel-.45)+.2*lum);
	vec3 crust=texture(snow_tex,wp.xz*.38+wp.y*.19).rgb;
	vec3 frost=vec3(.64,.82,1.)*(.44+crust*.61);
	vec3 wet=mix(granite,vec3(.14,.37,.52)*(.41+runnel),glaze*.76);
	ALBEDO=mix(wet,frost,drift);
	vec3 norm=normalize(n+grain*(1.15-.79*glaze-.64*drift)+vec3(ripple,0.)*.29*glaze);
	NORMAL=normalize((VIEW_MATRIX*vec4(norm,0.)).xyz);
	ROUGHNESS=mix(mix(.87,.23,glaze),.78,drift);
	SPECULAR=.26+.38*glaze;
}
