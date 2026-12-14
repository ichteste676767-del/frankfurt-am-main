shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D finish : filter_linear_mipmap,repeat_enable;
uniform bool leaves;
uniform bool ceramic;
uniform float wet;
varying vec3 world_pos;
varying vec3 world_n;
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
    if(leaves){
        VERTEX.x+=.014*smoothstep(.38,.86,VERTEX.y)*sin(TIME*1.77+world_pos.x*3.+world_pos.z*2.);
    }
}
void fragment(){
    vec4 base=ceramic?vec4(.76,.703,.671,1.):texture(pigment,UV);
    vec4 orm=ceramic?vec4(.5,.5,.24,0.):texture(finish,UV);
    if(leaves && base.a<.42)discard;
    vec3 n=normalize(NORMAL);
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec2 du=dFdx(UV),dv=dFdy(UV);
    vec3 tx=cross(dy,n)*du.x+cross(n,dx)*dv.x;
    vec3 ty=cross(dy,n)*du.y+cross(n,dx)*dv.y;
    float scale=inversesqrt(max(1.e-14,max(dot(tx,tx),dot(ty,ty))));
    vec2 b=orm.xy*2.-1.;
    n=normalize(n+(tx*b.x-ty*b.y)*scale*.63);
    vec3 normal_world=normalize(world_n);
    float foot=mix(.75,1.,smoothstep(.0,.48,world_pos.y));
    ALBEDO=base.rgb*foot*(1.-.116*wet);
    if(leaves)BACKLIGHT=base.rgb*.31;
    METALLIC=orm.a*.87;
    ROUGHNESS=clamp(orm.b*(1.-wet*.32),.126,.95);
    SPECULAR=.39;
    AO=ffm_light(ffm_field(world_pos+normal_world*.38),normal_world);
    IRRADIANCE=ffm_irradiance(world_pos+normal_world*.45,normal_world);
    AO_LIGHT_AFFECT=.38;
    NORMAL=n;
}
