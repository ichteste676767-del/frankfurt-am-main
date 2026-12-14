shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

// Same atlas response as fern.gdshader. Distant accessories ride in the
// *same* draw and skeleton buffer. On the scan W=0, XY are the cut masks.
// On disjoint accessory triangles W is roughness and RGB linear pigment.
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
#include "res://humans/silhouette.gdshaderinc"
#include "res://humans/annaeherung.gdshaderinc"
uniform vec3 thread_tint = vec3(1.);
varying vec4 section;

void vertex(){
    photo_uv=vec3(COLOR.rg,COLOR.b*(1.-COLOR.a));
    section=CUSTOM0;
}

void fragment(){
    vec3 n=NORMAL;
    vec3 base=texture(diffuse_map,UV).rgb;
    float exposed_area=0.;
    if(section.w>.01 && dot(n,VIEW)<.0)n=-n;
    vec3 worldN=mat3(INV_VIEW_MATRIX)*n;
    if(section.w>.01){
        ALBEDO=section.rgb*thread_tint*vec3(.94,.93,.92);
        ROUGHNESS=section.w;
        SPECULAR=mix(.47,.31,smoothstep(.48,.79,section.w));
    }else{
        street_scan(base,section.xyz,worldN,dot(n,VIEW),ALBEDO,ROUGHNESS,SPECULAR,AO);
        AO_LIGHT_AFFECT=.28;
        exposed_area=section.y;
    }
    street_portrait(section.z,ALBEDO,ROUGHNESS,SPECULAR);
    vec3 sceneP=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec4 bounce=ffm_people(sceneP,worldN);
    bounce.rgb*=1.+.23*worldN.y*(1.-exposed_area);
    IRRADIANCE=bounce;
    NORMAL=n;
}
