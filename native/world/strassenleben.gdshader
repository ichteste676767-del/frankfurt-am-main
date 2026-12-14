shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
#include "res://world/baum_wind.gdshaderinc"
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 world_pos;
varying vec4 finish;
varying vec2 variety;

void vertex(){
    finish=CUSTOM0;
    variety=INSTANCE_CUSTOM.xy;
    vec2 origin=MODEL_MATRIX[3].xz;
    if(finish.w>1.5 && finish.w<2.5){
        // Stoff zwischen zwei starren Auslegern. Die Phasen entsprechen
        // dem Wind in den Baumkronen, beide Stoffseiten bewegen sich gleich.
        float bow=cos((VERTEX.y-3.57)*2.031);
        float wave=VERTEX.y*6.2+VERTEX.x*3.1+variety.x*31.+TIME*3.86;
        float gust=crown_wave(origin);
        VERTEX.z+=.037*bow*(sin(wave)+.68*gust);
        NORMAL.xy-=NORMAL.z*.037*bow*cos(wave)*vec2(3.1,6.2);
        UV.x+=variety.y/3.;
    }else if(finish.w>2.5){
        VERTEX.xz+=wind_dir*.014*crown_wave(origin)*sin(TIME*3.+VERTEX.x*12.);
    }
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
    if(!FRONT_FACING) NORMAL=-NORMAL;
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 base=pow(COLOR.rgb,vec3(2.2));
    if(finish.w>.5 && finish.w<2.5){
        base=texture(atlas,UV).rgb;
    }else if(finish.w>3.5){
        base=mix(base,vec3(.39,.085,.53),smoothstep(.42,.71,variety.x));
    }
    ALBEDO=base*(1.-rain*.092);
    METALLIC=finish.y;
    ROUGHNESS=finish.x*(1.-rain*.37);
    SPECULAR=.43;
    float diffuse=finish.w>1.5?.036*daylight:finish.z;
    EMISSION=base*diffuse;
    AO=ffm_light(ffm_field(world_pos+n*.34),n);
    IRRADIANCE=ffm_irradiance(world_pos+n*.38,n);
    AO_LIGHT_AFFECT=.38;
}
