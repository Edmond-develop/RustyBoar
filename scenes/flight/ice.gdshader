shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 sun;
varying vec3 local;
void vertex(){ local=VERTEX; }
void fragment(){
	float r=length(local);
	float a=texture(grain,vec2(.13,r*1.1)).r;
	float b=texture(grain,vec2(.52,r*4.2)).g;
	float lines=.68+.32*cos(144.*r+2.*a)+.15*sin(290.*r);
	float gap=1.-.97*smoothstep(1.79,1.81,r)*(1.-smoothstep(1.875,1.883,r));
	gap*=1.-.88*smoothstep(2.055,2.06,r)*(1.-smoothstep(2.08,2.085,r));
	float ice=smoothstep(1.22,1.39,r)*(1.-smoothstep(2.17,2.23,r))*gap;
	ice*=mix(.45,1.,smoothstep(1.46,1.5,r))*(.17+.52*a+.39*b);
	float d=length(local-min(0.,dot(local,sun))*sun);
	vec3 tint=mix(vec3(.32,.54,.79),vec3(1.,.82,.54),a);
	ALBEDO=tint*(.32+.45*b)*lines*mix(.055,1.,smoothstep(.97,1.035,d));
	ALPHA=clamp(ice,0.,.98);
}