shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D scan : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float daylight=1.;
uniform float wet=0.;
varying vec3 world;
varying vec3 normal_world;
varying flat vec4 spec;

void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world=MODEL_NORMAL_MATRIX*NORMAL;
    spec=CUSTOM0;
}
float h(vec2 p){
    vec3 n=fract(vec3(p.xyx)*vec3(.1031,.1027,.0993));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
void fragment(){
    vec3 n=normalize(normal_world);
    vec3 col=pow(COLOR.rgb,vec3(2.2));
    float rough=spec.x;
    float ao=1.;
    if(spec.w>.76&&spec.w<2.5){
        float top=step(1.6,spec.w);
        vec2 st=UV*mix(vec2(.493,1.533),vec2(.558,1.66),top);
        vec2 dx=dFdx(st),dy=dFdy(st);
        st.x+=mod(floor(st.y),2.)*.5*(1.-top);
        float variant=h(floor(st));
        float distance_fade=1.-smoothstep(.15,.55,length(dx)+length(dy));
        vec2 edge=min(fract(st),1.-fract(st));
        vec2 fw=max(vec2(.001),abs(dx)+abs(dy));
        vec2 line=1.-smoothstep(vec2(-.35),vec2(.68),(edge-vec2(.004,.012))/fw);
        float seam=max(line.x,line.y);
        vec2 puv=UV*vec2(.311,-.387);
        vec3 texture_colour=texture(scan,puv).rgb;
        vec3 sampled=texture(relief,puv).rgb;
        float age=texture(scan,UV*vec2(.245,.071)).r;
        vec3 across=vec3(n.z,0.,-n.x);
        vec2 bulge=(sampled.xy-.5)*.178;
        bulge+=sign(fract(st)-.5)*(1.-smoothstep(vec2(.004,.011),vec2(.011,.028),edge))*.145;
        if(abs(n.y)<.22)NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(bulge.x*across+bulge.y*vec3(0.,1.,0.))*distance_fade);
        col*=clamp(.827+texture_colour*.417+age*.124,vec3(.801),vec3(1.247))*(.924+variant*.137);
        col*=1.-seam*.427*distance_fade;
        float rim=smoothstep(.04,.49,abs(world.y-9.17));
        col*=.826+.174*rim;
        rough+=variant*.127-.058;
        ao-=.28*seam;
    }
    float night=1.-daylight;
    float energy=spec.z;
    if(spec.w>2.5&&spec.w<3.5)energy+=.304*daylight+.092*night;
    if(spec.w>3.5)energy+=night*1.94;
    float contact=ffm_light(ffm_field(world+n*.616),n);
    AO=ao*contact;
    IRRADIANCE=ffm_irradiance(world+n*.84,n);
    EMISSION=col*energy*mix(vec3(1.),vec3(1.,.857,.697),night);
    ALBEDO=col*(1.-wet*.155);
    METALLIC=spec.y;
    ROUGHNESS=clamp(rough*(1.-wet*.397),.044,.98);
    SPECULAR=.41;
}
