shader_type spatial;
// Opaque glacier ice. Local height controls the deep blue absorption.
uniform sampler2D ice : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ice_n : filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying vec3 wn;

void vertex() {
	p = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 w = n*n;
	vec2 u = p.zy * vec2(0.39, 0.14);
	vec2 v = p.xy * vec2(0.39, 0.14);
	vec3 a = texture(ice,u).rgb*w.x + texture(ice,v).rgb*w.z + texture(ice,p.xz*0.36).rgb*w.y;
	vec2 x = texture(ice_n,u).rg*2.0-1.0;
	vec2 z = texture(ice_n,v).rg*2.0-1.0;
	vec3 grain = vec3(0.,x.y,x.x)*w.x + vec3(z,0.)*w.z;
	vec3 norm = normalize(n + grain*0.48);
	NORMAL = normalize((VIEW_MATRIX * vec4(norm,0.0)).xyz);
	float rim = 1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0);
	float frost = smoothstep(0.48,0.92,n.y + grain.y*0.21);
	float cap = max(frost,1.0-smoothstep(0.05,0.92,COLOR.r));
	float milk = clamp(0.16 + a.g*0.62 + rim*rim*0.43 + 0.24*smoothstep(-3.,0.,p.y),0.,1.);
	vec3 deep = mix(vec3(0.016,0.092,0.17),vec3(0.33,0.66,0.79),milk);
	float streak = texture(ice,p.xy * vec2(1.7,0.065) + p.zy * vec2(1.45,0.)).g;
	deep += vec3(0.20,0.23,0.24) * streak * streak;
	vec3 col = mix(deep*(0.8+a*0.46),vec3(0.77,0.86,0.93),cap);
	ALBEDO = col;
	EMISSION = (col * vec3(0.10,0.19,0.24) + vec3(0.026,0.06,0.075)*rim*rim) * (1.-cap);
	ROUGHNESS = mix(0.24+grain.y*0.10,0.78,cap);
	SPECULAR = 0.57;
}
