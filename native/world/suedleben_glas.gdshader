shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform float daylight=1.;
uniform float wetness=0.;
void fragment(){
    float dirt=texture(patina,UV*vec2(1.7,.74)).a;
    float rim=1.-smoothstep(.008,.113,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
    float haze=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    ALBEDO=vec3(.102,.216,.204);
    ROUGHNESS=.248+.062*dirt-.099*wetness;
    EMISSION=vec3(.085,.124,.162)*daylight*(.28+haze);
    ALPHA=.124+.255*haze+.137*rim+.095*dirt;
}
