shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler3D mist : repeat_enable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying float distance_r;
void vertex(){ local=VERTEX; distance_r=length(MODELVIEW_MATRIX[3].xyz)/length(MODEL_MATRIX[0].xyz); }
float heat(vec3 p){ return texture(mist,p).r; }
void fragment(){
	vec3 n=normalize(local);
	float mu=max(0.,dot(NORMAL,VIEW));
	vec3 q=n*.64+vec3(TIME*.003,.22,0.);
	float field=heat(q);
	float swirl=heat(q*2.7+field*.29);
	vec3 p=q+vec3(swirl,field,swirl-field)*.054;
	float flux=heat(p*4.+TIME*.008)*.6+heat(p*10.-TIME*.005)*.4;
	float cells=heat(p*23.+TIME*.022);
	float lace=1.-smoothstep(.0,.115,abs(cells-.46));
	float plage=smoothstep(.51,.79,.64*field+.36*swirl);
	float spot=smoothstep(.7,.82,.4*field+.46*swirl+.14*flux);
	float fire=clamp(.24*field+.62*flux+.26*cells-.17*lace+.18*plage,0.,1.);
	vec3 glow=mix(vec3(.58,.039,.004),vec3(3.9,1.04,.075),fire);
	glow+=vec3(2.,1.45,.42)*smoothstep(.55,.89,fire);
	glow*=vec3(.94,.61,.41)*(1.-spot*.96);
	glow*=.42+.64*sqrt(mu);
	glow+=vec3(2.4,.48,.06)*exp(-mu*13.);
	float distant=smoothstep(5.,22.,distance_r);
	ALBEDO=mix(glow,vec3(7.,4.7,2.1),distant*.86);
}