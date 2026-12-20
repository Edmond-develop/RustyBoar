shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled;
uniform sampler3D mist : repeat_enable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 eye;
void vertex(){
	local=VERTEX*3.8;
	eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz*3.8;
}
void fragment(){
	vec3 ray=normalize(local-eye);
	vec3 tangent=eye+ray*max(0.,-dot(ray,eye));
	float r=length(tangent);
	vec3 axis=tangent/max(.001,r);
	float h=max(0.,r-1.);
	float curl=texture(mist,axis*.79+vec3(0.,TIME*.007,0.)).r;
	float arc=texture(mist,tangent*1.72+curl*.25-TIME*.009).r;
	float thread=texture(mist,axis*3.8+arc*.087+h*.11).r;
	float jet=pow(max(.0,curl*.6+thread*.75),4.);
	float loop=exp(-abs(arc-.56)*48.)*smoothstep(.41,.72,curl);
	float plasma=exp(-h*12.)*(jet*4.+loop*8.)+exp(-h*52.)*3.;
	float far_glow=smoothstep(3.,21.,length(eye));
	vec3 col=vec3(1.,.165,.013)*plasma+vec3(1.,.53,.145)*(.17+jet*.64+far_glow)*exp(-h*2.7);
	col+=vec3(1.,.69,.31)*far_glow*exp(-h*1.35);
	ALBEDO=col;
	ALPHA=1.-smoothstep(2.8,3.7,r);
}