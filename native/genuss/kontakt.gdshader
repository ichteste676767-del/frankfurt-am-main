shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,shadows_disabled;
uniform float strength=.72;
void fragment() {
    float r=distance(UV,vec2(.5))*2.;
    ALBEDO=vec3(.014,.007,.003);
    ALPHA=strength*(1.-smoothstep(.255,.98,r));
}
