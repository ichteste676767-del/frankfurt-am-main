shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform float wet;
uniform float daylight = 1.;
varying vec3 world_p;
varying vec3 soft;
varying float light;

void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float phase=world_p.z*.482+world_p.x*1.72;
    float wave=sin(phase-TIME*2.15)+.37*sin(phase*1.731-TIME*4.77);
    float flex=clamp(1.-fract(UV.y*4.),.01,.99);
    VERTEX.xz+=vec2(.031,.017)*wave*(.31+.69*flex)*(1.+wet*.51);
    soft=normalize(MODEL_NORMAL_MATRIX*NORMAL*vec3(.62,.155,.62)+vec3(0.,.77,0.));
    light=(.709+flex*.38)*CUSTOM0.w;
}
void fragment(){
    vec4 leaf=texture(leaves,UV,-.57);
    vec3 n=normalize(soft);
    vec3 color=leaf.rgb*COLOR.rgb*light*(1.-wet*.217);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ALBEDO=color;
    BACKLIGHT=color*.371;
    SPECULAR=.191;
    ROUGHNESS=.824-.247*wet;
    ALPHA=leaf.a;
    ALPHA_SCISSOR_THRESHOLD=.361;
    AO=ffm_light(ffm_field(world_p+n*.321),n);
    IRRADIANCE=ffm_irradiance(world_p+n*.413,n);
}
