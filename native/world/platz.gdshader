shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D slate : source_color, repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D atlas : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform float lamps;
uniform float wet;
uniform float hours = 16.4;
uniform vec4 dial;
uniform vec4 circle;
varying vec3 world_pos;
varying vec3 world_n;
varying vec4 coating;

void vertex() {
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
    coating=CUSTOM0;
}
float hand(vec2 p,float a,float l,float w){
    vec2 d=vec2(sin(a),-cos(a));
    return 1.-smoothstep(w,w+max(.001,fwidth(p.y)*.65),length(p-d*clamp(dot(p,d),-.051,l)));
}
void fragment(){
    vec3 n=normalize(world_n)*(FRONT_FACING?1.:-1.);
    vec3 normal=normalize(NORMAL);
    vec3 base=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
    float rough=coating.r;
    float metal=coating.g;
    float power=coating.b;
    int type=int(coating.a+.5);
    float detail=1.-smoothstep(20.,74.,length(VERTEX));
    vec3 tangent=abs(n.y)>.76?vec3(1.,0.,0.):normalize(vec3(n.z,0.,-n.x));
    vec3 up=cross(n,tangent);
    vec2 st=vec2(dot(tangent,world_pos),dot(up,world_pos));
    float acc=smoothstep(.0,.54,abs(world_pos.y));
    if(type==11){
        vec3 tile=texture(slate,UV).rgb;
        base*=.26+dot(tile,vec3(.923));
        base*=.893+.263*texture(patina,st*.316).g;
    }else if(type==5 || type==9 || type==10){
        base*=texture(atlas,UV).rgb;
        if(type==10){vec2 s=(UV-circle.xy)/circle.zw-.5;if(dot(s,s)>.247)discard;}
        if(type==9){
            vec2 p=(UV-dial.xy)/dial.zw-.5;
            if(dot(p,p)>.249)discard;
            float hour=hand(p,hours*.5235988,.237,.019);
            float minute=hand(p,hours*6.2831853,.37,.012);
            base=mix(base,vec3(.009,.013,.018),max(hour,minute));
            base=mix(base,vec3(.23,.061,.025),1.-smoothstep(.028,.035,length(p)));
        }
    }else{
        vec3 relief=texture(patina,st*.565).rgb;
        vec3 grain=texture(patina,st*2.7).rgb;
        float soil=(relief.r-.48)*.28+(grain.g-.5)*.14;
        rough+=soil;
        base*=.98+soil*.6-(1.-acc)*.19;
        if(type==1){
            float freckles=texture(patina,st*6.1).g;
            vec2 sweep=vec2(dot(tangent,world_pos),world_pos.y);
            float leach=texture(patina,sweep*vec2(.679,.124)).r;
            float blotch=texture(patina,st*vec2(.182,.231)).g;
            float runoff=1.-smoothstep(.096,.72,abs(n.y));
            float worn=smoothstep(.04,.64,abs(world_pos.y));
            float line=runoff*smoothstep(.39,.92,leach+.19*relief.g);
            float splash=max(.0,.53-blotch)*(.337+runoff*.48);
            base*=clamp(.922+.573*(relief.g-.5)+.616*(grain.g-.5)+.495*(freckles-.5)-splash,.49,1.34);
            base*=1.-line*(.134+.116*(1.-worn))-.144*(1.-worn);
            rough+=.19*(grain.g-.5);
            vec3 perturb=tangent*(grain.g-.5)+up*(freckles-.5);
            normal=normalize(normal+mat3(VIEW_MATRIX)*perturb*.25*detail);
        }else if(type==2){
            float lines=sin(st.y*481.+grain.r*3.1)*.025*detail;
            base*=.924+lines+soil*.55;
            float grime=texture(patina,st*vec2(.41,.208)).r;
            base*=1.-smoothstep(.41,.89,grime)*.119;
            rough+=.05*(.5-relief.g);
        }else if(type==3){
            base*=.52+texture(patina,st*vec2(.31,1.52)).b*.91;
        }else if(type==4){
            float weave=.024*sin(st.x*231.)*cos(st.y*341.)*detail*(1.-smoothstep(2.,6.,length(VERTEX)));
            base*=.955+.131*(grain.g-.5)+weave;
            BACKLIGHT=base*vec3(.213,.184,.157);
        }else if(type==7){
            base*=.871+.493*grain.g;
            BACKLIGHT=base*vec3(.39,.49,.21);
        }
    }
    vec4 field=ffm_field(world_pos+n*.43);
    float level=1.-.45*smoothstep(.24,2.1,-world_pos.y);
    AO=ffm_light(field,n)*level;
    IRRADIANCE=ffm_irradiance(world_pos+n*.571,n);
    AO_LIGHT_AFFECT=.4;
    ALBEDO=base*(1.-wet*.126)*level;
    EMISSION=base*power*(.155+lamps*1.72);
    ROUGHNESS=clamp(rough*(1.-wet*.27),.072,.98);
    METALLIC=metal;
    SPECULAR=.43;
    NORMAL=normal;
}
