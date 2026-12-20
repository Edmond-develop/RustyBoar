shader_type spatial;
render_mode unshaded, cull_front, blend_premul_alpha, depth_draw_never, fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler3D mist : repeat_enable, filter_linear;
varying vec3 local;
varying vec3 eye;
void vertex(){
	local=VERTEX*2.7;
	eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz*2.7;
}
void fragment(){
	vec3 ray=normalize(local-eye);
	float t=-dot(eye,ray);
	float radius=length(eye+ray*max(t,0.));
	float core=1.-smoothstep(.056,.061,radius);
	float pulse=.84+.16*cos(TIME*3.1);
	vec3 col=vec3(.16,.56,1.)*pulse*(6.8*exp(-radius*25.)+.42*exp(-radius*4.6));
	col+=vec3(3.2,5.1,7.)*core;
	float opacity=core;
	// The point of closest approach between the view ray and the jet axis.
	vec3 axis=normalize(vec3(.091*cos(.62*TIME),1.,.091*sin(.62*TIME)));
	float k=dot(ray,axis);
	float tc=(t+k*dot(eye,axis))/max(.0001,1.-k*k);
	vec3 p=eye+ray*max(0.,tc);
	float height=abs(dot(axis,p));
	float w=.022+height*.069;
	float across=length(cross(axis,p))/w;
	float flow=texture(mist,p*1.35+vec3(0.,-sign(dot(axis,p))*TIME*.68,0.)).r;
	float knots=pow(.5+.5*cos(height*17.-TIME*5.+flow*2.),6.);
	float jet=exp(-across*across)*(.7+knots+flow*flow*3.)+exp(-across*.9)*.45;
	jet*=(1.-smoothstep(.06,2.4,height))*smoothstep(.0,.16,tc);
	col+=jet*mix(vec3(.055,.36,1.),vec3(.51,.91,1.),exp(-across*4.));
	// Differential rotation in the inflowing disk; a far-side intersection
	// cannot cover the neutron star or the near polar outflow.
	if(abs(ray.y)>.0001){
		float d=-eye.y/ray.y;
		vec2 uv=eye.xz+ray.xz*d;
		float r=length(uv);
		if(d>0. && r<1.12){
			float a=atan(uv.y,uv.x)+4.*log(r+.13)-TIME*.34/(.42+r);
			vec2 arc=vec2(cos(a),sin(a));
			float swirl=texture(mist,vec3(arc*.18,r*3.2)).r;
			float bands=textureLod(grain,vec2(.5+swirl*.022,r*1.56),0.).r;
			float plasma=.15+.82*swirl+.55*bands;
			float density=smoothstep(.058,.11,r)*(1.-smoothstep(.32,1.04,r+.11*swirl));
			float lum=plasma*plasma*(.16+.43/(r+.07))*(.9+.38*dot(ray.xz,vec2(-uv.y,uv.x)/max(.01,r)));
			vec3 disc=mix(vec3(.37,.082,.64),vec3(.45,.88,1.),exp(-r*3.1))*lum;
			float visible=density*(d<t?1.:1.-core);
			if(d<tc) col*=1.-visible*.81;
			col+=disc*visible;
			opacity=max(opacity,visible*.79);
		}
	}
	ALBEDO=col*(1.-smoothstep(2.35,2.65,radius));
	ALPHA=opacity;
}