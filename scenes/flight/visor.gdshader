shader_type canvas_item;
uniform float suit=0.;
uniform float cold=0.;
uniform sampler2D crystals : repeat_enable,filter_linear_mipmap;
void fragment(){
	vec2 p=abs((UV-.5)*2.);
	float v=pow(p.x,4.)+pow(p.y,4.);
	float rim=smoothstep(.86,1.51,v);
	float seal=smoothstep(1.11,1.17,v);
	float line=exp(-abs(v-1.05)*116.);
	COLOR=vec4(mix(vec3(.028,.12,.19),vec3(.008,.015,.05),seal)+vec3(.053,.43,.71)*line,(.56*rim+.37*seal+.38*line)*suit);
	if(cold>0.){
		vec2 uv=UV*vec2(1.78,1.);
		vec3 base=texture(crystals,uv*.84).rgb;
		vec3 layer=texture(crystals,uv*2.7+base.rg*.18).rgb;
		vec3 detail=texture(crystals,uv*6.3+layer.gb*.11).rgb;
		float ice=.4*layer.g+.35*base.r+.25*detail.b;
		float veins=1.-smoothstep(.0,.046,abs(layer.r-.42+.16*(detail.g-.5)));
		float edge=smoothstep(.87,1.29,length(p*vec2(.91,1.))+(ice-.5)*.57+cold*.31);
		float pulse=.5+.5*sin(TIME*3.);
		vec3 tint=mix(vec3(.016,.03,.13),vec3(.48,.86,1.),smoothstep(.29,.77,ice)*edge);
		COLOR=vec4(tint+vec3(.42,.51,.55)*veins*edge,cold*(.09+.055*pulse+edge*.72));
	}
}
