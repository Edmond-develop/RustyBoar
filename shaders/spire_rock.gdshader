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

#include "res://shaders/stone.gdshaderinc"
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = surface_normal(mat3(MODEL_MATRIX), NORMAL);
}

void fragment() {
	vec3 N = normalize(world_normal);
	vec2 uv = (world_pos.xz + (COLOR.r < 0.9 ? world_pos.y * vec2(0.55,0.28) : vec2(0.0))) * 0.34;
	vec3 pert;
	float detail = 1.0-smoothstep(80.,260.,length(CAMERA_POSITION_WORLD-world_pos));
	float region=.5+.24*sin(dot(world_pos,vec3(.048,.12,.08)))+.2*sin(dot(world_pos,vec3(.031,-.066,.054)));
	vec3 rc=exposed_stone(rock_tex,rock_nrm,world_pos,N,rock_scale*.68,detail,region,pert);
	float lum = dot(rc, vec3(0.3, 0.5, 0.2));
	vec3 grit=vec3(.13+region*.18)+rc*.22;
	float veins = smoothstep(0.16,0.57,lum*0.72+grit.g*0.47);
	vec3 granite = mix(vec3(lum),rc,0.28) * mix(vec3(0.67,0.78,0.93),vec3(1.25,1.23,1.2),veins);
	granite *= 0.78 + 1.42 * grit;
	float bed=world_pos.y*2.2+dot(world_pos.xz,vec2(.73,-.41))+2.6*grit.y+.7*sin(world_pos.x*.83);
	float shear=abs(sin(bed+.35*sin(2.25*bed)+rc.r*2.6));
	granite*=.92+.135*sin(bed*.32)+.17*shear;
	granite*=1.-.33*(1.-smoothstep(.023,.105,shear))*detail;
	float bank = smoothstep(0.62,0.93,N.y + clamp(pert.y,-0.23,0.23)*0.63 + (grit.r-0.28)*0.48);
	float up = max(bank,1.0-smoothstep(0.2,0.83,COLOR.r + (grit.g-0.25)*0.5));
	vec3 crust = vec3(1.);
	vec2 micro = vec2(0.);
	if (up > 0.001) {
		crust = texture(snow_tex,uv).rgb;
		micro = texture(snow_n,uv).rg * 2.0 - 1.0;
	}
	vec3 snow = mix(vec3(0.84),crust,0.81)*snow_tint*1.16;
	snow*=.94+.12*crust.r+.09*micro.y;
	vec3 col = mix(granite, snow, up);
	col *= mix(0.23,1.0,smoothstep(-50.,-7.,world_pos.y - MODEL_MATRIX[3].y));
	vec3 nw = normalize(N + mix(pert * normal_strength * 1.17,vec3(micro.x,0.,micro.y)*0.52,up));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	EMISSION = col * (1.0 - COLOR.r) * 0.17;
	ROUGHNESS = mix(0.89, 0.74, up);
	SPECULAR = mix(0.28, 0.46, up);
}
