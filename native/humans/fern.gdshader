shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
#include "res://humans/silhouette.gdshaderinc"
#include "res://humans/annaeherung.gdshaderinc"
uniform bool has_zones = true;
uniform float stature = 1.73;
varying vec3 zone;

void vertex(){
    photo_uv=vec3(COLOR.rg,COLOR.b*(1.-COLOR.a));
    // Older packed figures used only height to estimate garment boundaries.
    float h=VERTEX.y/stature;
    zone=has_zones?CUSTOM0.xyz:vec3(1.-smoothstep(.43,.58,h),1.-smoothstep(.037,.126,h)*(1.-smoothstep(.77,.854,h)),0.);
}

void fragment(){
    vec3 worldN=mat3(INV_VIEW_MATRIX)*NORMAL;
    street_scan(texture(diffuse_map,UV).rgb,zone,worldN,dot(NORMAL,VIEW),ALBEDO,ROUGHNESS,SPECULAR,AO);
    street_portrait(zone.z,ALBEDO,ROUGHNESS,SPECULAR);
    AO_LIGHT_AFFECT=.28;
    vec3 sceneP=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec4 bounce=ffm_people(sceneP,worldN);
    bounce.rgb*=1.+.23*worldN.y*(1.-zone.y);
    IRRADIANCE=bounce;
}
