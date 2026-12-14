shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
instance uniform vec3 beam;
varying float height;
void vertex(){
    height=clamp(.5-VERTEX.y,0.,1.);
}
void fragment(){
    float rim=clamp(dot(normalize(NORMAL),VIEW),0.,1.);
    float density=pow(1.-height,.84)*smoothstep(0.,.14,height);
    ALBEDO=beam;
    ALPHA=rim*rim*density*.124;
}
