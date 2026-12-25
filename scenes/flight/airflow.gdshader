shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;

uniform sampler3D mist : repeat_enable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform mat3 to_planet;
uniform vec3 origin;
uniform vec3 flow;
uniform float immersion;
uniform float heat;
varying vec3 sight;

void vertex() {
	sight = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz - CAMERA_POSITION_WORLD;
}

// Integrate a sunlit cloud deck in planet coordinates. Changing course rotates
// the line of sight, while the actual ship displacement drives the parallax.
float vapour(vec3 p) {
	float layer = 1. - smoothstep(22., 75., abs(length(p) - 611.));
	vec3 q = p * .005 + vec3(.0009 * TIME, 0., 0.);
	float w = textureLod(mist, q, 0.).r * .69 + textureLod(mist, q * 3.8, 0.).r * .31;
	return layer * smoothstep(.466, .67, w);
}
void fragment() {
	vec3 v = normalize(sight);
	vec3 ray = to_planet * v;
	vec3 sun = normalize(vec3(-.84, .49, .26));
	float facing = max(0., dot(ray, sun));
	float day = smoothstep(-.4,.42,dot(normalize(origin), sun));
	float shade = .37 + day*.63;
	float horizon = 1. - abs(dot(ray, normalize(origin)));
	vec3 sky = mix(vec3(.045,.21,.56),vec3(.55,.82,1.),horizon*horizon) * shade;
	float haze = smoothstep(0.,.9,immersion) * (.3+.65*horizon);
	vec3 light = sky * haze;
	float opacity = haze;
	float jitter = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))));
	float t = 2. + jitter * .68;
	for(int i=0; i<26; i++){
		vec3 p = origin + ray*t;
		if (length(p)<532. || opacity>.994) break;
		float step_len = 2.6 + t*.119;
		float w = vapour(p);
		if (w>.01) {
			float bright = clamp(.67 + (w - vapour(p + sun*8.))*1.28 - .44*vapour(p+sun*28.),0.,1.);
			vec3 tint = mix(vec3(.052,.126,.31),vec3(1.85,1.97,2.),bright)*shade;
			tint += vec3(1.,.77,.59)*pow(facing,12.)*.65;
			float a = (1.-opacity) * (1.-exp(-.087*w*step_len));
			light += a*tint;
			opacity += a;
		}
		t+=step_len;
	}
	float cover=smoothstep(0.,.29,immersion);
	opacity*=cover;
	light*=cover;

	// Ionised wake streaks diverge from the relative wind, clear in the centre.
	vec3 up = abs(flow.y)>.97 ? vec3(1.,0.,0.) : vec3(0.,1.,0.);
	vec3 side=normalize(cross(flow,up));
	vec2 xy=vec2(dot(v,side),dot(v,cross(side,flow)));
	float a=atan(xy.y,xy.x)/6.2831853;
	float d=length(xy*vec2(.94,1.47));
	float phase=TIME*1.12;
	float curl=texture(grain,vec2(a*4.,d*1.55-phase*.54)).g;
	float eddy=texture(grain,vec2(a*11.+curl*.42,d*2.9-phase*.8)).r;
	float wisps=texture(grain,vec2(a*18.+eddy*.52+curl*.33,d*1.37-phase)).r;
	float sparks=texture(grain,vec2(a*143.,d*3.1-phase*3.)).g;
	float cone=smoothstep(.32,.89,d+.35*(curl-.5))*smoothstep(-.4,.51,dot(flow,v));
	float q=heat*cone*(.13+smoothstep(.36,.74,wisps)*.89) * (.36+eddy);
	vec3 arc=mix(vec3(2.42,.12,.006),vec3(4.7,1.68,.22),smoothstep(.33,1.13,q));
	float glow=heat*smoothstep(.29,.83,d)*.13;
	light*=1.-min(.9,q*1.12+glow);
	light+=arc*q+vec3(1.,.23,.04)*glow + vec3(7.,3.1,.99)*smoothstep(.74,.91,sparks)*cone*heat;
	opacity = max(opacity,min(.88,q*.9+glow));
	ALBEDO=light/max(.005,opacity);
	ALPHA=clamp(opacity,0.,1.);
}