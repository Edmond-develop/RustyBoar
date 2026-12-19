shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_premul_alpha, fog_disabled;
uniform sampler3D mist : repeat_enable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform int kind;
uniform vec3 cool;
uniform vec3 hot;
varying vec3 local;
varying vec3 eye;
void vertex(){
	local=VERTEX;
	eye=(inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
}
float seed(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
float gas(vec3 p){return texture(mist,p).r;}
// Thin shock fronts within the diffuse volume. Analytic intersections keep
// sub-step dust tendrils sharp without increasing the volume sample count.
vec4 shock(vec3 ray,vec3 source,float layer){
	vec3 normal=normalize(vec3(.48*layer,.21-.35*layer,1.));
	float facing=dot(ray,normal);
	if(abs(facing)<.035) return vec4(0.);
	float travel=(layer*.19-dot(eye,normal))/facing;
	if(travel<=0.) return vec4(0.);
	vec3 point=eye+ray*travel;
	float dist=length(point);
	if(dist>=.98) return vec4(0.);
	vec2 uv=point.xy*.68+vec2(.132,.351)*layer+float(kind)*.226;
	vec3 x=textureLod(grain,uv+TIME*.00055,0.).rgb;
	vec3 y=textureLod(grain,uv*1.65+.14*x.rg,0.).rgb;
	vec3 z=textureLod(grain,uv*3.67+.062*y.gb,0.).rgb;
	float ridge=.53*x.r+.32*y.g+.15*z.b;
	float wave=ridge-.5;
	float path=abs(point.y-.39*point.x+.28*point.x*point.x+.06*layer+.49*wave);
	if(kind==1) path=abs(abs(point.x+.25*point.y+.28*wave)-.52*abs(point.y))+.09*abs(layer);
	if(kind==2) path=abs(length(point.xy*vec2(.79,1.17))-.51+.07*layer+wave*.41);
	float edge=abs(path-.082);
	float shell=exp(-edge*8.6)+exp(-edge*62.)*.85;
	float cover=(1.-smoothstep(.59,.96,dist))*smoothstep(.035,.38,abs(facing))*smoothstep(.04,.38,travel);
	float shade=smoothstep(.51,.72,ridge+.14*(z.g-.5));
	float filament=exp(-abs(ridge-.52)*21.)*(.29+1.3*z.r);
	float light=1./(.31+4.*distance(source,point));
	vec3 tint=mix(cool,hot,clamp(filament*.83+.24*light,0.,1.));
	return vec4(tint*cover*shell*(.065+filament*.78)*light,shade*cover*.92);
}
float beacon(vec3 dir,vec3 source){
	vec3 delta=source-eye;
	float d=length(delta-dir*max(0.,dot(delta,dir)));
	return (exp(-d*232.)*4.+.39*exp(-d*23.)+.06*exp(-d*7.))*(1.-smoothstep(7.,10.,length(delta)));
}
void fragment(){
	vec3 ray=normalize(local-eye);
	float t=-dot(eye,ray);
	float width=sqrt(max(0.,t*t+1.-dot(eye,eye)));
	float start=max(0.,t-width);
	float span=max(0.,t+width-start);
	int count=int(mix(44.,15.,smoothstep(1.7,4.4,length(eye))));
	float stride=span/float(count);
	float jitter=.37+.26*seed(FRAGCOORD.xy);
	vec3 p=eye+ray*(start+stride*jitter);
	vec3 rgb=vec3(0.);
	float through=1.;
	vec3 source=kind==0?vec3(-.19,.08,.08):(kind==1?vec3(.11,.2,-.12):vec3(0.));
	vec3 wind=vec3(.002,.0008,-.001)*TIME;
	for(int k=0;k<count;k++){
		float r=length(p);
		vec3 q=p+float(kind)*.316;
		float a=gas(q*.54+wind);
		float b=gas(q*1.14+a*.24-wind);
		float c=gas(q*3.1+vec3(b,a,a-b)*.36);
		float fine=gas(q*8.6+.17*c+wind);
		float f=.44*a+.31*b+.17*c+.08*fine;
		float ridge=0.;
		if(kind==0){
			// Curved sheets of shock-heated gas.
			ridge=abs(p.y-.34*p.x+.32*p.x*p.x+.28*p.z+.54*(a-.5))+.29*r;
		}else if(kind==1){
			// Two lobes separated by an absorbing dust lane.
			ridge=length(vec2(p.x+.21*p.y+.23*(b-.5),p.z))-.56*abs(p.y)+.41*r;
		}else{
			// Expanding shell with a hollow cavity.
			ridge=abs(length(p*vec3(.84,1.22,1.))-.54+.35*(a-.5))*1.56;
		}
		float envelope=(1.-smoothstep(.59,.98,r))*(1.-smoothstep(.12,.59,ridge));
		float cloud=smoothstep(.34,.72,f)*envelope;
		float dust=smoothstep(.55,.78,b*.67+c*.33)*envelope;
		if(kind==1) dust+=exp(-abs(p.y-.19*p.x+.18*(c-.5))*27.)*envelope;
		float light=1./(.15+dot(p-source,p-source)*6.);
		float rim=exp(-abs(f-.54)*35.);
		vec3 tone=mix(cool,hot,clamp(.19*light+.44*rim+.17*c,0.,1.));
		float extinction=cloud*2.+dust*8.;
		float transmission=exp(-stride*extinction);
		rgb+=through*stride*cloud*tone*(.12+light*.25+rim*.4)*(.47+fine);
		through*=transmission;
		if(through<.015) break;
		p+=ray*stride;
	}
	for(int j=0;j<3;j++){
		vec4 front=shock(ray,source,float(j-1));
		rgb=rgb*(1.-front.a)+front.rgb;
		through*=1.-front.a;
	}
	rgb+=mix(hot,vec3(1.),.6)*(.25+.75*through)*(beacon(ray,source)+.63*beacon(ray,source+vec3(.126,-.094,.12))+.4*beacon(ray,source+vec3(-.22,.13,-.09)));
	ALBEDO=rgb;
	ALPHA=1.-through;
}