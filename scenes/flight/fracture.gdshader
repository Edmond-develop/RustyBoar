shader_type spatial;
render_mode cull_disabled;
uniform sampler2D metal : repeat_enable,filter_linear_mipmap;
uniform float progress;
uniform bool arc;
void vertex(){
    float u=abs(UV.y-.5)*2.;
    float weld=1.-smoothstep(progress-.02,progress+.005,UV.x);
    VERTEX.x=mix(VERTEX.x,5.917+.047*exp(-u*u*32.)*(.92+.08*cos(UV.x*409.)),weld);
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
    float ripple=.77+.23*sin(UV.x*414.+9.*u);
    vec3 seam=mix(vec3(.65,.73,.75)*ripple,steel,smoothstep(.12,.29,width));
    ALBEDO=mix(mix(slag,steel,smoothstep(.19,.42,width)),seam,weld)*(.47+grain.r);
    ALPHA=1.-smoothstep(.39,.92,width);
    ROUGHNESS=.36+.39*grain.g;
    METALLIC=.3+.48*max(exposed,weld);
    float fire=exp(-abs(progress-UV.x)*34.-u*7.);
    EMISSION=vec3(3.9,.51,.027)*fire*(arc?1.:.074)+vec3(.49,.056,.005)*(1.-exposed)*(1.-weld);
}
