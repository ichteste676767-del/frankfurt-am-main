shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,shadows_disabled,specular_schlick_ggx;
#include "res://kaiser/innen.gdshaderinc"

void fragment(){
    vec3 n=normalize(local_normal);
    vec3 p=local_point;
    vec3 grime=texture(stains,vec2(abs(n.x)>.68?p.z:p.x,p.y)*.482).rgb;
    float fres=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    vec3 tint=pow(COLOR.rgb,vec3(2.2));
    float rough=.05+.13*grime.x;
    vec3 refl=gloss(n,rough);
    ALBEDO=tint*.136;
    ROUGHNESS=rough;
    SPECULAR=.62;
    METALLIC=.43;
    EMISSION=refl*(.92+fres*.28)+local_light()*vec3(.024,.031,.038);
    ALPHA=clamp(.166+fres*.5+.108*grime.y,.1,.88);
}
