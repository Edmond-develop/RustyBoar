shader_type spatial;
render_mode cull_disabled;
uniform sampler2D metal : repeat_enable,filter_linear_mipmap;
uniform float progress;
uniform bool arc;
void vertex(){
    float u=abs(UV.y-.5)*2.;
    float weld=1.-smoothstep(progress-.02,progress+.005,UV.x);
    float v=(UV.y-.5)*2.;
    vec3 smooth_normal=normalize(vec3(1.,v*18.*exp(-v*v*98.),.08*sin(UV.x*308.)*exp(-v*v*98.)));
    NORMAL=normalize(mix(NORMAL,smooth_normal,weld));
    VERTEX.x=mix(VERTEX.x,5.917+.021*exp(-u*u*98.)*(.92+.08*cos(UV.x*308.)),weld);
}
void fragment(){
    vec3 grain=texture(metal,UV*vec2(1.38,.26)).rgb;
    float u=abs(UV.y-.5)*2.;
    float width=u+.095*(grain.x-.5);
    float weld=1.-smoothstep(progress-.019,progress+.005,UV.x);
    float exposed=smoothstep(.096,.205,width);
    float edge=smoothstep(.25,.68,width);
    vec3 slag=mix(vec3(.004,.002,.003),vec3(.118,.066,.049),exposed);
    vec3 steel=mix(vec3(.1,.081,.13),vec3(.275,.319,.365),edge);
    float ripple=.84+.16*sin(UV.x*308.+16.*u);
    vec3 tint=mix(vec3(.22,.125,.064),vec3(.113,.145,.2),smoothstep(.1,.34,width));
    vec3 seam=mix(vec3(.52,.58,.61)*ripple,tint,smoothstep(.076,.135,width));
    ALBEDO=mix(mix(slag,steel,smoothstep(.19,.42,width)),seam,weld)*(.47+grain.r);
    ALPHA=1.-smoothstep(mix(.39,.155,weld),mix(.92,.44,weld),width);
    ROUGHNESS=.36+.39*grain.g;
    METALLIC=.3+.48*max(exposed,weld);
    float fire=exp(-abs(progress-UV.x)*34.-u*7.);
    float trail=exp(-max(0.,progress-UV.x)*21.-u*u*82.)*weld;
    EMISSION=vec3(2.6,.38,.034)*trail*(arc?1.:.0)
            +vec3(3.2,5.8,8.)*fire*fire*(arc?1.:.0)
            +vec3(.19,.035,.01)*(1.-exposed)*(1.-weld);
}
