shader_type spatial;
render_mode cull_disabled;
uniform sampler2D sprig: source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D grain:source_color,repeat_enable,filter_linear_mipmap;
uniform int tier=0;
uniform vec2 breeze=vec2(1.,.2);
uniform vec4 contact[8];
uniform vec4 impulse[8];
uniform int contact_count=0;
varying vec3 local;
varying float tint;
void vertex(){
	local=VERTEX;
	vec3 root=MODEL_MATRIX[3].xyz;
	float phase=dot(root.xz,vec2(.31,.28));
	tint=.88+.16*sin(phase*18.3);
	float h=clamp(VERTEX.y*.264,0.,1.);
	float reach=length(VERTEX.xz);
	float branch=smoothstep(.065,.87,reach);
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 gust=breeze*(.75+.29*sin(TIME*1.72+phase)+.17*sin(TIME*2.9-phase*.4));
	vec3 move=vec3(gust.x,0.,gust.y)*h*h*.12;
	if(tier<2){
		// Lower, heavier snow-laden limbs move out of phase with the crown.
		float wave=sin(TIME*2.46+phase+VERTEX.y*2.3-reach*1.9);
		move+=branch*vec3(gust.x*.038,wave*(.044+.011*length(gust)),gust.y*.038);
		if((UV.x<1.1 || UV.x>2.5) && tier==0){
			move.y+=branch*(1.-UV.y)*sin(TIME*6.6+wp.x*.89+wp.z*1.67)*.034;
		}
		for(int j=0;j<contact_count;j++){
			vec3 delta=wp-contact[j].xyz;
			float attenuation=1.-smoothstep(.2,contact[j].w,length(delta));
			move+=impulse[j].xyz*attenuation*branch;
		}
	}
	VERTEX+=transpose(mat3(MODEL_MATRIX))*move/max(.01,dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz));
}
void fragment(){
	vec3 c=COLOR.rgb;
	if(UV.x<1.1 || UV.x>2.5){
		bool snowy=UV.x>2.5;
		vec2 uv=UV-vec2(snowy?3.:0.,0.);
		vec4 leaf=texture(sprig,uv);
		if(leaf.a<.32) discard;
		c*=leaf.rgb*tint*1.36;
		if(snowy){
			vec2 patch=local.xz*1.14+local.y*.62;
			float dust=texture(grain,patch).r;
			float cover=smoothstep(.17,.43,dust+leaf.g*.85+.093*sin(local.y*23.+local.x*7.)-.14*abs(uv.x-.5));
			c=mix(c,vec3(.58,.71,.86)*(.69+leaf.g*1.43),cover*smoothstep(.04,.31,uv.y));
		}
		EMISSION=c*.09;
	}else if(c.r>c.g*1.32 && tier<2){
		vec2 uv=vec2(atan(local.z,local.x)*.63662, local.y*.92);
		vec3 sample_col=texture(grain,uv).rgb;
		c*=clamp(.39+dot(sample_col,vec3(1.7,2.4,1.9))+.16*sin(uv.x*28.+sin(uv.y*4.)*2.),.27,1.92);
	}else if(c.b>.6){
		c*=.92+.08*smoothstep(.2,1.5,local.y);
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO=c;
	ROUGHNESS=.88;
	SPECULAR=.17;
}
