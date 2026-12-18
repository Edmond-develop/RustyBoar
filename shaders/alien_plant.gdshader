shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform float sway=.09;
uniform float wind_speed=1.3;
uniform float glow=.86;
varying float phase;
varying vec3 local_p;

void vertex() {
	vec3 origin=MODEL_MATRIX[3].xyz;
	local_p=VERTEX;
	phase=origin.x*.35+origin.z*.27;
	float h=max(0.,VERTEX.y);
	float w=sin(TIME*wind_speed+phase)*.7+sin(TIME*wind_speed*2.3+phase*1.7)*.25;
	if(UV.x>1.5) {
		float flex=sin(TIME*3.2+phase+VERTEX.x*7.+VERTEX.z*4.);
		VERTEX.xz+=vec2(.055,-.032)*flex*h*UV.y;
		// Spatial colour variation per tuft rather than identical copies.
		COLOR.rgb*=mix(vec3(.74,.8,.93),vec3(1.16,1.02,.76),.5+.5*sin(phase*.56+origin.z*.8));
	}
	VERTEX.xz+=vec2(1.,.45)*w*sway*h*h;
}

void fragment() {
	vec3 c=COLOR.rgb;
	float gleam=0.;
	float rough=.79;
	if(UV.x>1.5) {
		float along=UV.y;
		float side=(UV.x-2.5)*2.;
		float vein=1.-smoothstep(.0,.125,abs(side));
		float edge=smoothstep(.71,.99,abs(side));
		float close=1.-smoothstep(4.,15.,-VERTEX.z);
		float fibers=sin(side*20.+along*5.+sin(along*4.))*.065*close;
		c*=.77+.38*along+.35*vein+fibers;
		c+=vec3(.11,.12,.035)*edge*along;
		rough=.64+side*.06;
		// Thin-leaf transmission, biased towards the lit tips.
		EMISSION=c*(.07+.17*along);
	} else {
		float glint=.5+.5*sin(local_p.y*106.+phase+sin(local_p.x*61.+local_p.z*28.)*3.);
		float pulse=.83+.17*sin(TIME*1.4+phase*3.);
		c*=.71+.28*glint;
		gleam=UV.x*glow*pulse*(.54+.46*glint);
		EMISSION=c*gleam;
	}
	ALBEDO=c;
	ROUGHNESS=rough;
	SPECULAR=.26;
}
