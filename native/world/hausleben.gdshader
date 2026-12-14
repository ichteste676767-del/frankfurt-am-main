shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D furnishings : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;
uniform float daylight = 1.;
uniform float wetness = 0.;
uniform bool hinged = false;
uniform bool pavilion = false;

varying flat vec4 finish;
varying flat float variation;
varying flat vec3 pigment;
varying vec3 local_p;
varying vec3 world_p;
varying vec3 surface_n;

void vertex() {
    local_p=VERTEX;
    finish=CUSTOM0;
    variation=pavilion?.5:INSTANCE_CUSTOM.a;
    vec3 dye=COLOR.rgb;
    if(finish.w>.5&&finish.w<4.5)dye*=INSTANCE_CUSTOM.rgb;
    pigment=pow(dye,vec3(2.2));
    if(hinged&&(finish.w==1.||finish.w==2.||finish.w==6.)) {
        // Swing the leaf on the street side of the pin. The fixed hinge
        // plates are inside the pivot and remain against the jamb.
        float side=sign(local_p.x);
        float angle=.104+.18*variation;
        if(side>0.)angle+=2.56*smoothstep(.762,.912,variation);
        else angle+=1.17*(1.-smoothstep(.0,.076,variation));
        float a=cos(angle),b=side*sin(angle);
        mat2 turn=mat2(vec2(a,b),vec2(-b,a));
        vec2 pivot=vec2(.59*side,.167);
        VERTEX.xz=pivot+turn*(VERTEX.xz-pivot);
        NORMAL.xz=turn*NORMAL.xz;
    }
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    surface_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
    vec3 n=normalize(surface_n)*(FRONT_FACING?1.:-1.);
    vec3 col=pigment;
    float rough=finish.r;
    float metal=finish.g;
    int mode=int(finish.w+.5);
    float lights=1.-smoothstep(.12,.83,daylight);
    float shine=finish.b*(.09+lights*1.41);
    float contact=1.;
    vec2 face=vec2(dot(world_p.xz,vec2(n.z,-n.x)),world_p.y);
    vec2 pixel=fwidth(face);
    float aa=max(.0006,pixel.y);
    float near=1.-smoothstep(.022,.082,min(pixel.x,pixel.y));
    vec3 trace=texture(weathering,face*vec2(.57,-.42)+variation).rgb;
    float dust=trace.r*.21+trace.g*.17;
    if(mode==1||mode==2) {
        float grain=trace.b-.5;
        col*=1.-dust+.58*grain*near;
        rough+=.18*grain;
        if(mode==2) {
            // Fixed wooden louvres in the recessed fields of both leaves.
            float slat=fract(local_p.y*26.);
            float rate=1.-smoothstep(.011,.033,aa);
            float joint=1.-smoothstep(.02,.23,slat);
            col*=.79+rate*(.39*(slat-.5)-.38*joint);
            n.y+=rate*(.41-.75*joint);
        }
    } else if(mode==3||mode==4) {
        // Fade the narrow selvage first. A broad stripe or the terry
        // towel's woven end remains visible across the street.
        float u=mode==3?local_p.x*8.:UV.y*5.;
        float du=max(.002,fwidth(u)*.6);
        float stripe=abs(fract(u+.5)-.5);
        float border=1.-smoothstep(.16-du,.18+du,stripe);
        float pin=1.-smoothstep(.008-du,.017+du,abs(stripe-.241));
        float yarn=mode==3?border*.79+.47*pin:step(.81,UV.y)*(.63*border+.39*pin);
        float bleached=smoothstep(.4,.96,variation);
        col=mix(col,vec3(.785,.708,.55),yarn*(.92-.51*bleached));
        col*=1.-dust-.096*trace.g+.16*bleached;
        contact=.76+.24*smoothstep(.0,.74,local_p.z);
    } else if(mode==5) {
        col*=1.-dust-.22*trace.r+.16*variation;
        contact=.61+.39*smoothstep(.0,.55,local_p.z);
    } else if(mode==7) {
        col*=.71+.61*variation;
        contact=.51+.49*smoothstep(.55,1.63,local_p.y);
        n.y+=.32;
    } else if(mode==8) {
        col*=texture(furnishings,UV).rgb*(1.-dust*.57);
        rough+=.068*trace.g;
    } else if(mode==9) {
        float x=abs(fract(UV.x*13.)-.5);
        float fins=smoothstep(.27,.44,x)*(1.-smoothstep(.02,.06,aa));
        float head=smoothstep(.57,.98,UV.y);
        col=mix(col,vec3(.185,.219,.212),(.23+.6*fins)*head);
        shine+=lights*head*(.26+.54*fins);
    } else if(mode==10) {
        // Limestone rainscreen, recessed joints, light returns and a
        // narrow dirt line on the exposed lower edges of each panel.
        float u=face.x/1.26;
        float d=fract(u+.5)-.5;
        float joint=(1.-smoothstep(.002-aa,.006+aa,abs(d)))*near;
        float panel=fract(floor(u)*.38197);
        col*=1.-dust-.31*joint+.099*(panel-.5)+.046*trace.b;
        n.xz+=vec2(n.z,-n.x)*joint*sign(d)*.15;
        contact=.82+.18*n.y;
    } else {
        col*=1.-dust*(1.-.6*metal);
    }
    n=normalize(n);
    float rain=wetness*(1.-.78*metal);
    ALBEDO=col*contact*(1.-rain*.154);
    SPECULAR=.41;
    METALLIC=metal;
    ROUGHNESS=clamp(rough*(1.-rain*.29),.088,.96);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    AO=contact*ffm_light(ffm_field(world_p+n*.68),n);
    AO_LIGHT_AFFECT=.27;
    IRRADIANCE=ffm_irradiance(world_p+n*.68,n);
    EMISSION=col*shine;
}
