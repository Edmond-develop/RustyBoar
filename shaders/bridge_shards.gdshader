shader_type spatial;
render_mode cull_disabled;
uniform float age=0.;
varying vec3 local_pos;
uniform vec3 impact;
void vertex(){
	local_pos=VERTEX;
	vec3 p=CUSTOM0.xyz;
	float r=CUSTOM0.w;
	float t=max(age-.035*length(p-impact),0.);
	vec3 axis=normalize(vec3(cos(r*31.),r-.5,sin(r*31.)));
	float a=t*(1.9+r*5.2);
	mat3 skew=mat3(vec3(0.,axis.z,-axis.y),vec3(-axis.z,0.,axis.x),vec3(axis.y,-axis.x,0.));
	mat3 rot=mat3(1.)+sin(a)*skew+(1.-cos(a))*skew*skew;
	NORMAL=rot*NORMAL;
	vec3 velocity=vec3(axis.x*.85,-1.7-2.9*r,axis.z*.85);
	velocity.xz+=(p.xz-impact.xz)*.34;
	VERTEX=p+rot*(VERTEX-p)+velocity*t-vec3(0.,4.905*t*t,0.);
}
void fragment(){
	float strata=sin(local_pos.y*41.+local_pos.x*4.+sin(local_pos.z*5.));
	float fleck=fract(sin(dot(floor(local_pos*84.),vec3(17.,31.,53.)))*245.7);
	ALBEDO=COLOR.rgb*(.71-.58*smoothstep(.35,1.56,age))*(.92+.113*strata+.11*fleck);
	ROUGHNESS=.42;
}
