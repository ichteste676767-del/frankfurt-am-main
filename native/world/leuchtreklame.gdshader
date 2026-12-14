shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float illumination;
varying flat vec4 finish;
varying vec3 world_p;
void vertex(){
    UV.x=UV.x*.0625+INSTANCE_CUSTOM.x;
    finish=CUSTOM0;
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 ink=pow(COLOR.rgb,vec3(2.2));
    if(finish.w>.5){
        ink=texture(sheet,UV).rgb;
        // The enamel stays visible in the sun, with the brightest
        // tube cores spilling into the existing HDR bloom at dusk.
        EMISSION=ink*mix(2.46,4.14,illumination);
    }
    ALBEDO=ink;
    METALLIC=finish.y;
    ROUGHNESS=finish.x;
    IRRADIANCE=ffm_irradiance(world_p+n*.28,n);
}
