shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_back,diffuse_burley,specular_schlick_ggx;
uniform float daylight=1.;
uniform float wet=0.;
uniform sampler2DArray shops : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2DArray facades : source_color,filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"
varying flat vec4 spec;
varying vec3 world;
void vertex(){
    spec=CUSTOM0;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    vec2 wave=vec2(sin(UV.x*3.13+world.y*.34),cos(world.y*1.7+UV.x*.34))*.006;
    NORMAL=normalize(NORMAL+vec3(wave,0.));
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    RADIANCE=street_reflection(world+n*.37,reflect(normalize(world-CAMERA_POSITION_WORLD),n),length(VERTEX),spec.x);
    float dark=1.-smoothstep(.125,.25,spec.y-.13);
    float ground=1.-smoothstep(4.32,5.,world.y);
    vec3 tint=pow(COLOR.rgb,vec3(2.2));
    ALBEDO=tint*.284;
    ROUGHNESS=spec.x+.033*wet;
    METALLIC=.432+spec.y*.62;
    SPECULAR=.698;
    // Keep the atrium and the highlights from the street visible together.
    EMISSION=daylight*tint*(.194+.14*rim);
    ALPHA=clamp(.344+.246*daylight+.31*rim-.064*ground-.06*dark,.2,.9);
}
