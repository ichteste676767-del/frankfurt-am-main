shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D gravel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform float rain : hint_range(0.,1.);
uniform float daylight : hint_range(0.,1.) = 1.;
varying vec3 world_p;
varying vec3 soft_normal;

void vertex(){
    // Außenring und Schraubfüße passen zur Fuge im Pflaster. Nur der
    // stehende Teil zieht sich um einen schmaleren Stamm enger zusammen.
    float upright=smoothstep(.064,.395,VERTEX.y);
    VERTEX.xz*=mix(1.,INSTANCE_CUSTOM.x,upright);
    float dist=distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz,MODEL_MATRIX[3].xyz);
    float fade=smoothstep(51.,76.,dist);
    VERTEX.y=mix(VERTEX.y,-.014,fade);
    VERTEX.xz*=1.-fade*fade;
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    soft_normal=mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment(){
    vec3 n=normalize(soft_normal+vec3(.00001));
    vec3 grain=texture(gravel,world_p.xz*.78+world_p.y*vec2(.1,.683)).rgb;
    float wear=clamp(.17+grain.g*1.7,.0,1.);
    vec3 c=COLOR.rgb;
    if(UV.x< -1.){
        vec3 leaf=texture(leaves,UV+vec2(3.,.0)).rgb;
        c*=mix(leaf,vec3(1.67,.88,.34)*dot(leaf,vec3(.23,.71,.06)),.64);
        c*=1.-rain*.31;
        SPECULAR=.114+.09*rain;
        ROUGHNESS=.86-.32*rain;
    }else if(UV.x>1.){
        // Lack an den oberen, abgeriebenen Kanten. Am Fuß sitzt Rost.
        vec3 up=mat3(VIEW_MATRIX)*vec3(.0,1.,.0);
        float rim=smoothstep(.57,.98,dot(n,up));
        float rust=(1.-smoothstep(.0,.32,world_p.y))*wear;
        c*=mix(vec3(.74)+grain*.64,vec3(1.42,.65,.36),rust);
        c+=rim*vec3(.052,.057,.061)*(.58+wear);
        METALLIC=.61-.43*rust;
        ROUGHNESS=.52+.17*rust-.21*rain;
        SPECULAR=.41;
    }else{
        float r=length(UV);
        if(r<.543){
            // Feuchter Humus am Stamm, Kantenmulde unter der Lippe.
            vec3 soil=texture(gravel,world_p.xz*2.9+vec2(.34,.82)).rgb;
            float occlusion=(.27+.73*smoothstep(.22,.485,r))*(1.-.48*smoothstep(.488,.539,r));
            c*=(vec3(.015,.011,.008)+grain*vec3(.21,.17,.12))*(.63+1.6*soil);
            c*=occlusion*(1.-.33*rain);
            SPECULAR=.087;
            ROUGHNESS=.91-.24*rain;
        }else{
            float a=atan(UV.y,UV.x);
            float bar=abs(fract(a*10.185916+.5)-.5);
            // Zwei radiale Schlitzreihen. Bei Unterabtastung gleitet
            // das Muster in seine mittlere Helligkeit.
            float fw=max(.002,fwidth(a)*9.6);
            float slit=1.-smoothstep(.16-min(.15,fw),.19+min(.15,fw),bar);
            slit=mix(slit,.35,smoothstep(.16,.44,fw));
            float bands=min(abs(r-.648),abs(r-.784));
            float width=clamp(fwidth(r),.001,.067);
            float gap=slit*(1.-smoothstep(.042-width,.051+width,bands));
            float join=1.-smoothstep(.004,.012+width,min(abs(UV.x),abs(UV.y)));
            c*=vec3(.094,.085,.076)*(.7+grain*.87)*(1.-.91*gap)*(1.-.67*join);
            METALLIC=.49*(1.-gap);
            SPECULAR=.325+.17*rain;
            ROUGHNESS=.71-.21*rain;
        }
    }
    NORMAL=n;
    ALBEDO=c*(.96+.04*daylight);
    vec3 world_n=mat3(INV_VIEW_MATRIX)*n;
    IRRADIANCE=ffm_irradiance(world_p+world_n*.28,world_n);
}
