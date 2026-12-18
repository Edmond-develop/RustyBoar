shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled;
uniform sampler2D field : repeat_enable;
uniform float heat;
void fragment(){
	vec2 uv=UV;
	vec2 gust=texture(field,vec2(uv.x*2.7,uv.y*.48-TIME*.55)).rg;
	float ripples=texture(field,vec2(uv.x*10.,uv.y-TIME*1.46)+gust*.09).r;
	float edge=1.-smoothstep(.0,.56,abs(uv.x-.5));
	float smoke=1.-smoothstep(.12,1.,uv.y+gust.x*.61-.22);
	float k=pow(ripples+.13,2.)*smoke*edge*heat;
	ALBEDO=mix(vec3(1.,.026,.004),vec3(1.,.51,.072),smoke*smoke)*3.;
	ALPHA=k;
}
