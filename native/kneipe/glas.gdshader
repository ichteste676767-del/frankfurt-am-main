shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,shadows_disabled,specular_schlick_ggx;
varying vec4 coating;
varying vec4 light_chart;
#include "res://kneipe/spiegel.gdshaderinc"
uniform sampler2DArray shops : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2DArray facades : source_color,filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"

uniform bool crystal=false;
uniform sampler2D grime : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D wear : filter_linear_mipmap,repeat_enable;

void fragment(){
    vec3 n=normalize(NORMAL);
    vec2 marks=texture(grime,room_point.xy*vec2(.65,.25)).xy*2.-1.;
    float fres=pow(1.-clamp(abs(dot(n,VIEW)),.0,1.),2.);
    float rough=.104+.051*abs(marks.x);
    vec3 light=gleis_gloss(room_point,normalize(room_normal+vec3(marks*.026,.0)),rough);
    float inside=crystal?1.:1.-smoothstep(-.23,.1,room_eye.z);
    float film=rain*(1.-inside);
    vec2 dust=texture(wear,room_point.xy*vec2(.87,1.09)).rg;
    float fog=clamp(dust.y-.18,.0,.81);
    float spot=clamp(dot(light,vec3(.29,.64,.07)),.0,1.);
    ALBEDO=crystal?vec3(.097,.107,.116):vec3(.029,.073,.06);
    ALPHA=clamp(.136+fres*.48+film*.047+abs(marks.x)*.051+inside*spot*.258+.074*fog,.0,.78);
    vec4 mirror=vec4(light,inside);
    vec3 street_glow=vec3(.0);
    if(!crystal && inside<.2){
        vec3 wall=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
        mirror=street_reflection(wall,ray,length(VERTEX),rough);
        float visibility=.113+.22*fres;
        street_glow=mirror.rgb*mirror.a*visibility;
        ALPHA=min(.877,ALPHA+visibility);
    }
    RADIANCE=mirror;
    SPECULAR=.66;
    ROUGHNESS=rough+fog*.148;
    EMISSION=street_glow+(.026+inside*.414)*light+vec3(.074,.091,.092)*fres;
}
