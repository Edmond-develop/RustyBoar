shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D clouds : repeat_enable,filter_linear;
uniform vec4 tint : source_color;
void vertex(){
    float scale=length(MODEL_MATRIX[0].xyz);
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
    VERTEX*=scale;
}
void fragment(){
    vec2 v=UV-.5;
    float noise=texture(clouds,UV*.37+vec2(TIME*.061,TIME*.13)).g;
    float falloff=max(0.,1.-4.*dot(v,v));
    ALBEDO=tint.rgb;
    ALPHA=tint.a*falloff*falloff*smoothstep(.18,.79,noise);
}
