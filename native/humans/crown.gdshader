shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
#include "res://fx/innenlicht.gdshaderinc"

// The historical "crown" atlas contains both hands. Match the wrist's
// diffuse response even inside the indirect light of a shop doorway.
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_detail : filter_linear_mipmap_anisotropic, repeat_enable;

#include "res://humans/nahgrenze.gdshaderinc"
void fragment(){
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec4 bounce=ffm_people(p,n);
    bounce.rgb*=vec3(1.137,1.099,1.075)*(1.+.15*n.y);
    IRRADIANCE=bounce;
    vec3 c=texture(diffuse_map,UV).rgb;
    float value=dot(c,vec3(.213,.715,.072));
    float pale=smoothstep(.23,.89,value);
    // Let creases and nail beds catch the same lights as the face.
    // The pore normal follows the hand UVs after every finger joint;
    // filter it out before a moving hand is only a few pixels wide.
    vec3 sx=dFdx(VERTEX),sy=dFdy(VERTEX);
    vec3 right=cross(sy,NORMAL),up=cross(NORMAL,sx);
    float area=dot(sx,right);
    float close=1.-smoothstep(.0008,.0032,max(length(sx),length(sy)));
    vec2 dx=dFdx(UV),dy=dFdy(UV);
    vec3 tangent=right*dx.x+up*dy.x,bitangent=right*dx.y+up*dy.y;
    float scale=sign(area)*inversesqrt(max(1.e-21,max(dot(tangent,tangent),dot(bitangent,bitangent))));
    vec3 grain=(texture(skin_detail,UV*9.).xyz-.5)*close;
    float average=dot(textureLod(diffuse_map,UV,3.).rgb,vec3(.213,.715,.072));
    float detail=clamp((value-average)/(average+.043),-.57,.49)*close;
    vec3 crease=(right*dFdx(detail)+up*dFdy(detail))*(.000187*sign(area)/max(abs(area),1.e-10));
    vec3 pore=.473*scale*(tangent*grain.x+bitangent*grain.y);
    NORMAL=normalize(NORMAL+pore-crease*inversesqrt(1.+27.*dot(crease,crease)));
    ALBEDO=c*(.848-.137*pale)*vec3(.94,.93,.92)*(1.+.27*detail+.127*grain.z);
    AO=mix(.58,1.,ffm_light(ffm_field(p),n));
    AO_LIGHT_AFFECT=.28;
    SPECULAR=.31;
    ROUGHNESS=clamp(.554-.136*grain.z-.093*detail,.381,.69);
    SSS_STRENGTH=.105;
    if (passer_mask>0.0 && hide_passer_pixel(FRAGCOORD.xy)) discard;
}
