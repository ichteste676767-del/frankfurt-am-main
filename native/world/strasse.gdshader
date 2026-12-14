shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D druck : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D patina : filter_linear_mipmap,repeat_enable;
uniform float night;
uniform float wet;
uniform float phase;
varying vec3 world_pos;
varying vec3 world_n;
varying vec4 finish;
varying vec4 info;
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
    finish=CUSTOM0;
    info=INSTANCE_CUSTOM;
}
void fragment(){
    vec3 n=normalize(world_n);
    vec3 base=pow(COLOR.rgb,vec3(2.2));
    float glow=finish.z*night;
    if(finish.w>3.5){
        float t=mod(phase+info.z,44.);
        bool on=finish.w<4.5?t>=20.:(finish.w<5.5?((t>=17.&&t<20.)||t>=43.):t<17.);
        glow=on?mix(3.9,2.1,night):0.;
        if(!on)base*=.056;
    }else if(finish.w>.5){
        base=texture(druck,UV+(finish.w>1.5?info.xy:vec2(0.))).rgb;
    }
    vec2 p=vec2(world_pos.x+world_pos.z,world_pos.y+.31*world_pos.z);
    vec2 dirt=texture(patina,p*.71).rg;
    float foot=mix(.59,1.,smoothstep(.0,.44,world_pos.y));
    float marks=mix(.95,1.04,dirt.y)*mix(.91,1.04,dirt.x);
    ALBEDO=base*marks*foot*(1.-wet*.09);
    EMISSION=base*glow;
    METALLIC=finish.y;
    SPECULAR=.43;
    ROUGHNESS=clamp((finish.x+.186*(dirt.x-.43))*(1.-wet*.39),.1,.94);
    AO=ffm_light(ffm_field(world_pos+n*.34),n);
    IRRADIANCE=ffm_irradiance(world_pos+n*.38,n);
    AO_LIGHT_AFFECT=.38;
}
