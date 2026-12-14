shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://kaiser/innen.gdshaderinc"

uniform sampler2DArray ink : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D walnut : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D granules : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
instance uniform float layer=0.;

void fragment(){
    vec3 p=local_point;
    vec3 n=normalize(local_normal);
    vec3 d=abs(n);
    vec2 uv=d.y>.56?p.xz:(d.x>d.z?p.zy:p.xy);
    vec3 paint=pow(max(COLOR.rgb,vec3(.0)),vec3(2.2));
    vec3 dirt=texture(stains,uv*vec2(.362,.401)+vec2(.324,.917)).rgb;
    float patina=clamp(dirt.r*.82+dirt.g*.37-.33,-.19,.47);
    int kind=int(coating.w+.5);
    float rough=coating.x;
    float glow=coating.z;
    float metal=coating.y;
    float depth=-p.z;
    float entrance=min(depth,98.-depth);
    float indoor=studio?1.:smoothstep(-.41,.63,entrance);
    float damp=(1.-smoothstep(.0,6.2,entrance))*wetness;
    vec2 bump=vec2(.0);
    if(kind==1){
        paint*=texture(ink,vec3(UV,layer)).rgb*(1.-.058*patina);
    }else if(kind==2||kind==4){
        vec2 st=uv*(kind==2?vec2(1.25,1.25):vec2(4.,8.));
        if(kind==4)st.x+=step(.5,fract(st.y*.5))*.5;
        vec2 dd=clamp(fwidth(st),vec2(.0001),vec2(.5));
        vec2 near_edge=fract(st+.5)-.5;
        vec2 edge=smoothstep(vec2(.0),dd+(kind==2?.004:.037),abs(near_edge));
        float seam=(1.-min(edge.x,edge.y))*(1.-smoothstep(.02,.23,max(dd.x,dd.y)));
        float fleck=texture(granules,uv*.783).r;
        paint*=kind==2?clamp(.674+.728*fleck,.66,1.36):1.+.045*patina;
        paint=mix(paint,paint*.396+vec3(.012),seam*.79);
        rough=rough+seam*.24+.168*patina-damp*.126;
        bump=sign(near_edge)*(vec2(1.)-edge)*(.11*(kind==4?1.:.28))+(dirt.rb-.33)*.05;
    }else if(kind==3){
        vec3 timber=texture(walnut,uv*vec2(.56,.82)).rgb;
        paint*=timber*vec3(4.42,8.35,12.41);
        rough+=.13*patina;
        bump=(texture(grain,uv*vec2(.56,.82)).rg*2.-1.)*.221;
    }else{
        vec2 relief=texture(grain,uv*1.713).rg*2.-1.;
        float strength=kind==9?.27:(kind==5?.33:(kind==7?.08:.04));
        bump=relief*strength;
        rough+=patina*.197+.116*relief.x;
        paint*=1.-.169*patina+.065*relief.x;
        if(kind==5)paint+=paint*.31*pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),3.);
    }
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec2 u=dFdx(uv),v=dFdy(uv);
    vec3 tx=cross(dy,NORMAL),ty=cross(NORMAL,dx);
    vec3 tangent=tx*u.x+ty*v.x,bitangent=tx*u.y+ty*v.y;
    float strength=inversesqrt(max(1.e-14,max(dot(tangent,tangent),dot(bitangent,bitangent))));
    NORMAL=normalize(NORMAL+(tangent*bump.x-bitangent*bump.y)*strength);
    vec3 indirect=local_light();
    IRRADIANCE=vec4(indirect,indoor);
    RADIANCE=vec4(gloss(n,rough),indoor);
    ALBEDO=paint*(1.-.12*damp);
    METALLIC=metal;
    SPECULAR=.424;
    ROUGHNESS=clamp(rough,.06,.96);
    EMISSION=paint*(glow+.23*(1.-indoor)*indirect);
}
