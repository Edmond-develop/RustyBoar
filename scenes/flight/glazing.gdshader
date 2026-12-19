shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D wear : repeat_enable,filter_linear_mipmap;
void fragment(){
    vec2 nearest=min(UV,1.-UV);
    float edge=min(nearest.x*1.6,nearest.y);
    float gasket=1.-smoothstep(.012,.017,edge);
    float lip=1.-smoothstep(.021,.025,edge);
    float grime=1.-smoothstep(.016,.14,edge);
    float grain=texture(wear,UV*vec2(4.,1.5)).r;
    float fresnel=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    vec3 glass=vec3(.014,.055,.092)+fresnel*vec3(.07,.14,.21);
    ALBEDO=mix(mix(glass,vec3(.21,.32,.4),lip),vec3(.013,.023,.04),gasket);
    SPECULAR=0.;
    METALLIC=.31*lip;
    ROUGHNESS=.14+.25*grime*grain+.25*gasket;
    ALPHA=clamp((FRONT_FACING?.63:.034)+grime*.19*grain+fresnel*.42+lip,.0,1.);
}
