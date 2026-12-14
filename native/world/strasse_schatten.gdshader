shader_type spatial;
render_mode blend_mix,unshaded,depth_draw_never,cull_disabled,shadows_disabled;
varying float strength;
void vertex(){strength=INSTANCE_CUSTOM.w;}
void fragment(){
    vec2 p=2.*UV-1.;
    ALBEDO=vec3(.014,.013,.012);
    ALPHA=strength*exp(-4.2*dot(p,p))*(1.-smoothstep(39.,63.,length(VERTEX)));
}
