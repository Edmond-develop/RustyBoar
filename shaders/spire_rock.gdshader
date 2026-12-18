shader_type spatial;
// Отвесные грани получают камень с двух сторон, верхние — снег сверху.
// На отвесах не выбираем карты снега, на плоской шапке используем снежную нормаль.

uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_n : filter_linear_mipmap, repeat_enable;
uniform float rock_scale = 0.12;
uniform vec3 snow_tint : source_color = vec3(0.72, 0.75, 0.82);
uniform float normal_strength = 1.1;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 N = normalize(world_normal);
	vec2 uv = (world_pos.xz + (COLOR.r < 0.9 ? world_pos.y * vec2(0.55,0.28) : vec2(0.0))) * 0.34;
	vec3 rp = world_pos * rock_scale;
	vec2 w = N.xz * N.xz;
	w *= w;
	w /= max(w.x + w.y, 0.001);
	vec3 rc = texture(rock_tex,rp.zy).rgb*w.x + texture(rock_tex,rp.xy).rgb*w.y;
	vec2 rnx = texture(rock_nrm,rp.zy).rg*2.0-1.0;
	vec2 rnz = texture(rock_nrm,rp.xy).rg*2.0-1.0;
	vec3 pert = vec3(0.0,rnx.y,rnx.x)*w.x + vec3(rnz,0.0)*w.y;
	// Пятнистая порода и мелкие сколы. Высота привязана к вершине столба.
	float lum = dot(rc, vec3(0.3, 0.5, 0.2));
	vec2 face = abs(N.x) > abs(N.z) ? rp.zy : rp.xy;
	vec3 grit = texture(rock_tex,face*4.1 + 0.37).rgb;
	float veins = smoothstep(0.16,0.57,lum*0.72+grit.g*0.47);
	vec3 granite = mix(vec3(lum),rc,0.28) * mix(vec3(0.67,0.78,0.93),vec3(1.25,1.23,1.2),veins);
	granite *= 0.78 + 1.42 * grit;
	float bank = smoothstep(0.47,0.84,N.y + clamp(pert.y,-0.23,0.23)*0.63 + (grit.r-0.28)*0.48);
	float up = max(bank,1.0-smoothstep(0.2,0.83,COLOR.r + (grit.g-0.25)*0.5));
	vec3 crust = vec3(1.);
	vec2 micro = vec2(0.);
	if (up > 0.001) {
		crust = texture(snow_tex,uv).rgb;
		micro = texture(snow_n,uv).rg * 2.0 - 1.0;
	}
	vec3 snow = mix(vec3(0.84),crust,0.56)*snow_tint*1.14;
	vec3 col = mix(granite, snow, up);
	col *= mix(0.23,1.0,smoothstep(-50.,-7.,world_pos.y - MODEL_MATRIX[3].y));
	vec3 nw = normalize(N + mix(pert * normal_strength * 1.17,vec3(micro.x,0.,micro.y)*0.52,up));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	EMISSION = col * (1.0 - COLOR.r) * 0.17;
	ROUGHNESS = mix(0.89, 0.74, up);
	SPECULAR = mix(0.28, 0.46, up);
}
