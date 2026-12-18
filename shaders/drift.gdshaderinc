#include "res://shaders/stone.gdshaderinc"
uniform sampler2D bedding: repeat_enable, filter_linear_mipmap;
uniform sampler2D moraine: repeat_enable, filter_linear_mipmap;

// A second, much larger fracture system sits underneath the photo grain.
vec3 fault_plane(vec2 uv, float weight) {
	if(weight<=.0001) return vec3(0.);
	return (texture(bedding,uv).rgb-.5)*weight;
}
float bedrock(vec3 p, vec3 n, float strength, inout vec3 pert) {
	vec3 w=plane_weights(n);
	vec3 q=vec3(p.x,p.y+.13*p.x-.07*p.z,p.z)*.044;
	vec3 a=fault_plane(q.zy,w.x);
	vec3 b=fault_plane(q.xz,w.y);
	vec3 c=fault_plane(q.xy,w.z);
	vec3 d=vec3(b.g+c.g,a.b+c.b,a.g+b.b);
	pert+=(d-n*dot(n,d))*.97*strength;
	return a.r+b.r+c.r;
}
uniform sampler2D drift : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wind_field : repeat_enable, filter_linear_mipmap;

// Field coordinates are in world metres. Drift changes direction between
// ridges; both samples have their slopes returned to the terrain axes.
void wind_crust(vec3 pos, float coverage, float lod, inout vec3 col, inout vec3 pert) {
	vec3 air = texture(wind_field,pos.xz*.00083+pos.y*.00023).rgb;
	float shade = smoothstep(.30,.69,air.r*.72+air.g*.28);
	col *= mix(vec3(.96,.97,.99),vec3(.62,.71,.83),shade);
	if (coverage>.002) {
		vec2 uv = vec2(.93*pos.x-.36*pos.z,.36*pos.x+.93*pos.z);
		vec2 shear = texture(wind_field,uv*.0067+vec2(.13,.74)).gb-.5;
		vec3 dunes = texture(drift,uv*.037+shear*.55+air.gb*.27).rgb-.5;
		vec2 n=dunes.gb*.66;
		float whiteness=.53+1.4*dunes.r+.44*(air.b-.5);
		if(lod>.02) {
			vec2 secondary=vec2(.76*uv.x+.65*uv.y,.76*uv.y-.65*uv.x);
			vec3 grain = texture(drift,secondary*.58+shear*2.7).rgb-.5;
			n+=vec2(.76*grain.g-.65*grain.b,.65*grain.g+.76*grain.b)*.56;
			whiteness+=grain.r*.42*lod;
		}
		pert.xz += vec2(.93*n.x+.36*n.y,-.36*n.x+.93*n.y)*coverage*lod;
		col *= mix(vec3(1.),mix(vec3(.59,.72,.87),vec3(1.09,1.04,.99),clamp(whiteness,0.,1.)),coverage);
	}
}

// Two independent snow fields. Bend UVs gradually in metres and break up
// repeating snow islands with a continuous mask shared by colour and normals.
void snowfield(vec3 p, float micro, float valley, out vec3 snow, out vec2 slope) {
	vec2 xz = p.xz + p.y*vec2(.17,-.28);
	vec3 shifts = textureLod(wind_field,xz*.0033+vec2(.26,.64),3.).rgb-.5;
	vec2 offset = shifts.gb*.39;
	vec2 a = xz*(ground_scale*.66)+offset;
	vec2 b = vec2(.64*xz.x-.768*xz.y,.768*xz.x+.64*xz.y)*(ground_scale*.387)-offset*.72;
	float pack_ice = smoothstep(.16,.88,.42+shifts.r*.86+shifts.g*.48+valley*.11+smoothstep(80.,290.,p.y)*.13)*snow2_on;
	vec3 old = texture(snow_tex,a).rgb;
	vec3 new_snow = texture(snow2_tex,b).rgb;
	snow = mix(old,new_snow*1.04,pack_ice)*snow_tint;
	snow *= mix(vec3(.86,.91,.98),vec3(1.07,1.04,.97),clamp(.5+shifts.g+.63*shifts.b,0.,1.));
	slope=vec2(0.);
	if(micro>.01) {
		vec2 na=texture(snow_nrm,a).rg*2.-1.;
		vec2 nb=texture(snow2_nrm,b).rg*2.-1.;
		nb=vec2(.64*nb.x+.768*nb.y,-.768*nb.x+.64*nb.y);
		slope=mix(na,nb*1.05,pack_ice)*micro;
	}
}
