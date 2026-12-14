shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
#include "res://world/baum_wind.gdshaderinc"
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec4 style;
varying vec3 at;

void vertex(){
    style=CUSTOM0;
    if(style.w>1.5){
        // Fixed seams at both rails. Moving the two printed faces in
        // world space keeps their backs paired even when facing west.
        float phase=(VERTEX.y-2.83)*(3.141593/1.93);
        float wind=crown_wave(VERTEX.xz);
        float t=VERTEX.y*6.43+TIME*4.11+.03*VERTEX.x;
        VERTEX.xz+=wind_dir*sin(phase)*(.054*wind+.037*sin(t));
        NORMAL.y-=dot(NORMAL.xz,wind_dir)*(.235*cos(t)*sin(phase)+.087*wind*cos(phase));
    }
    at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 paint=pow(COLOR.rgb,vec3(2.2));
    if(style.w>.5)paint*=texture(atlas,UV).rgb;
    float foot=smoothstep(.0,.32,at.y);
    float wet=rain*(1.-.49*foot);
    ALBEDO=paint*(.79+.21*foot)*(1.-wet*.16);
    ROUGHNESS=style.x*(1.-wet*.37);
    METALLIC=style.y;
    EMISSION=paint*style.z*(1.-daylight*.64);
    AO=ffm_light(ffm_field(at+n*.26),n)*(.78+.22*foot);
    AO_LIGHT_AFFECT=.31;
    IRRADIANCE=ffm_irradiance(at+n*.31,n);
}
