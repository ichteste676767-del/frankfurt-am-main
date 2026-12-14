shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
varying flat vec3 finish;
varying vec3 tint;
void vertex(){
    finish=CUSTOM0.xyz;
    tint=pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
    if(!FRONT_FACING) NORMAL=-NORMAL;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 base=tint;
    int slot=int(finish.z+.5);
    float rough=finish.x;
    float glow=0.;
    if(slot>=12){
        base=texture(signs,UV).rgb;
        glow=slot==13?.77:.154;
    }else if(slot==1){
        glow=1.28;
    }else if(slot==2){
        vec4 speck=texture(grain,p.xz*.87);
        vec4 detail=texture(grain,p.xz*4.3);
        float noise=.36*(speck.g-.5)+.22*(detail.r-.5);
        base*=.98+noise;
        rough+=noise;
    }
    ALBEDO=base;
    METALLIC=finish.y;
    ROUGHNESS=clamp(rough,.08,.966);
    EMISSION=base*glow;
    AO=COLOR.a*ffm_light(ffm_field(p+n*.13),n);
    IRRADIANCE=ffm_irradiance(p+n*.13,n);
}
