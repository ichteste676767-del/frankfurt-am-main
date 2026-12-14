shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx;
#include "res://club/glanz.gdshaderinc"

// The coloured liquid inside each glass is a separate, opaque lathed mesh.
void fragment(){
    vec3 n=normalize(NORMAL);
    float edge=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.);
    vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    vec3 light=room_gloss(room_point,ray,1.3);
    float gleam=max(light.r,max(light.g,light.b));
    ALBEDO=vec3(.17,.21,.25);
    EMISSION=light*.85+vec3(.41,.44,.53)*edge;
    ALPHA=clamp(.17+.52*edge+.27*gleam,0.,.86);
    ROUGHNESS=.083;
    SPECULAR=.65;
}
