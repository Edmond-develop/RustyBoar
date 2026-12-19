shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D screen_tex : source_color,filter_linear;
uniform sampler2D weather : repeat_enable,filter_linear_mipmap;
uniform bool order = true;
uniform bool rescue = false;
uniform float strength = 1.0;
float grain(vec2 p) {
    vec3 n=fract(p.xyx*vec3(.1031,.103,.0973));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
vec3 world(vec2 p,vec3 space){
    float r=length(p);
    vec3 n=vec3(p,sqrt(max(0.,1.-r*r)));
    vec2 uv=vec2(atan(n.x,n.z),asin(clamp(n.y,-1.,1.)))*vec2(.55,.65)+vec2(TIME*.006,.41);
    vec3 low=textureLod(weather,uv,.83).rgb;
    vec3 high=textureLod(weather,uv*2.7+low.rg*.106,1.3).rgb;
    float land=smoothstep(.47,.54,.64*low.r+.36*high.g);
    float mist=smoothstep(.498,.704,low.b*.43+high.r*.57);
    float day=clamp(dot(n,normalize(vec3(-.72,-.55,.47))),.0,1.);
    vec3 ocean=vec3(.007,.036,.13)+low.g*vec3(.015,.095,.21);
    vec3 col=mix(ocean,vec3(.291,.238,.169)*(.25+high.b),land);
    col=mix(col,vec3(.93,.968,1.),mist)*(.027+day*.83);
    col+=vec3(.046,.278,.72)*pow(1.-n.z,2.)*(.46+day);
    vec3 disc=mix(col,space,smoothstep(.993,1.008,r));
    return disc+vec3(.061,.441,1.)*(.23+day)*(exp(-abs(r-1.)*39.)+.24*exp(-abs(r-1.)*8.));
}
void fragment(){
    vec2 res=order?vec2(1440.,468.):(rescue?vec2(1248.,432.):vec2(1300.,400.));
    vec2 px=UV*res;
    vec2 edge=min(UV,1.-UV)*res;
    if(edge.x+edge.y<25.) discard;
    vec3 c=texture(screen_tex,UV).rgb;
    vec3 glow=vec3(0.);
    for(int i=0;i<8;i++){
        float a=float(i)*2.39996;
        vec2 shift=vec2(cos(a),sin(a))*(1.8+float(i)*.978);
        vec3 tap=texture(screen_tex,UV+shift/res).rgb;
        glow+=max(vec3(0.),tap-tap.r*.94);
    }
    float clouds=texture(weather,UV*vec2(1.7,.76)).g;
    c+=vec3(.0006,.004,.014)*smoothstep(.325,.78,clouds);
    float stars=grain(floor(px*.6));
    c+=vec3(.023,.081,.19)*smoothstep(.997,1.,stars);
    if(order){
        vec2 coord=(px-vec2(1197.,227.))/96.;
        if(length(coord)<1.48 && c.r<.76) c=world(coord,c);
        if(px.x<483. && px.x>110. && px.y>91.) c+=glow*vec3(.015,.028,.049);
        if(px.y>381. && px.x>1021.) c*=.845+.2*smoothstep(381.,449.,px.y);
    }else{
        vec2 rc=rescue?(px-vec2(260.,210.))/vec2(219.,175.):(px-vec2(631.,187.))/vec2(308.,165.);
        c+=vec3(.002,.17,.42)*exp(-length(rc)*5.);
        c+=vec3(.001,.036,.084)*exp(-abs(length(rc)-.98)*17.);
    }
    c+=glow*vec3(.011,.013,.018);
    c*=1.14+.034*sin(px.y*3.1416);
    ALBEDO=strength*c;
}
