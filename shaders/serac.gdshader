shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D fissures : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 p = world_pos;
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	// Project in world metres so the ice strata cross the seams between chunks.
	vec3 q = p * 0.139;
	q.y += sin(p.x * 0.67 + p.z * 0.48) * 0.035;
	vec3 x = texture(fissures, q.zy).rgb;
	vec3 y = texture(fissures, q.xz).rgb;
	vec3 z = texture(fissures, q.xy).rgb;
	vec3 data = x*w.x + y*w.y + z*w.z;
	float f = texture(fissures, (p.xz + p.y * vec2(0.3,1.0)) * 0.42).r;
	vec3 bump = (x.bbg-0.5)*vec3(0,1,1)*w.x + (y.ggb-0.5)*vec3(1,0,1)*w.y
			  + (z.gbg-0.5)*vec3(1,1,0)*w.z;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(bump,0.0)).xyz * 0.65);
	float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	float vein = smoothstep(0.57,0.88,data.r)*smoothstep(.21,.56,f);
	float striae = texture(fissures,vec2(p.x+p.z,p.y*5.0+sin(p.x*.75)+cos(p.z))*.125).r;
	float layer = smoothstep(0.15,0.74,data.r + 0.19*sin(q.y*32.0+f*1.6));
	float snow = smoothstep(0.36,0.84,n.y + 0.56*(f-.4) + 0.12*max(p.y-6.0,0.0));
	float top = smoothstep(-1.0,8.0,p.y);
	float district = .5+.5*sin(p.z*.066+p.x*.051);
	vec3 blue = mix(vec3(.008,.066,.19),vec3(.008,.21,.26),district);
	vec3 ice = mix(blue,vec3(.15,.55,.76),top*.55+layer*.28+rim*.16);
	ice = mix(ice,vec3(.63,.93,1.),vein*.68);
	ALBEDO = mix(ice*(.41+f*.46+striae*.68),vec3(.82,.93,.99),snow);
	ROUGHNESS = mix(.17+data.r*.22,.8,snow);
	SPECULAR = .54;
	EMISSION = ice*(.08+rim*.19+vein*.16)*(1.-snow);
}
