shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"


uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray facades : source_color, filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"
uniform sampler2D rooms : source_color, filter_linear_mipmap,repeat_disable;
uniform sampler2D stone : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal,filter_linear_mipmap_anisotropic;
uniform float lamps;
uniform float wet;
uniform bool quarter;
uniform bool flutter;
varying vec3 world_pos;
varying vec3 finish;
varying vec3 wn;

vec4 front_panel(int id){
    if(id==50)return vec4(.111,.463,.098,.328);
    if(id==51)return vec4(.217,.459,.094,.318);
    if(id==52)return vec4(.697,.452,.114,.351);
    if(id==53)return vec4(.816,.434,.088,.372);
    if(id==54)return vec4(.441,.449,.114,.341);
    if(id==55)return vec4(.081,.454,.117,.330);
    if(id==56)return vec4(.267,.452,.119,.330);
    if(id==57)return vec4(.621,.454,.116,.325);
    if(id==58)return vec4(.812,.448,.106,.332);
    if(id==59)return vec4(.051,.445,.079,.337);
    if(id==60)return vec4(.425,.449,.093,.326);
    if(id==61)return vec4(.15,.534,.119,.292);
    if(id==62)return vec4(.309,.557,.054,.265);
    if(id==63)return vec4(.644,.532,.129,.270);
    if(id==64)return vec4(.797,.538,.051,.277);
    if(id==65)return vec4(.312,.318,.08,.45);
    return vec4(.235,.411,.061,.365);
}
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    finish=CUSTOM0.xyz;
    wn=MODEL_NORMAL_MATRIX*NORMAL;
    if(flutter){
        float phase=world_pos.x*2.7+world_pos.y*1.6+TIME*2.13;
        VERTEX.x += .048*sin(phase)+.025*cos(phase*1.86);
        VERTEX.z += .065*sin(phase*.79)+.017*sin(phase*2.);
    }
}
void fragment(){
    vec3 n=normalize(NORMAL);
    vec3 c=COLOR.rgb;
    float light=finish.z;
    vec2 values=finish.xy*(quarter?.01:1.);
    float r=values.x;
    float m=values.y;
    vec3 glow=vec3(0.);
    int part=quarter?int(light+.5):0;
    vec2 uv=vec2(UV.x,1.-UV.y);
    vec3 normal_world=normalize(wn);
    vec3 T=normalize(cross(vec3(0.,1.,0.),normal_world)+vec3(1.e-6,0.,0.));
    vec3 B=cross(normal_world,T);
    vec2 st=vec2(dot(world_pos,T),dot(world_pos,B));
    if(abs(normal_world.y)>.68)st=world_pos.xz;
    float details=1.-smoothstep(26.,71.,length(VERTEX));
    RADIANCE=vec4(0.);
    vec3 texture_stone=texture(stone,st*.514).rgb;
    vec2 normal_stone=texture(stone_n,st*.514).xy*2.-1.;
    if(!quarter||part==5){
        c*=texture(signs,uv).rgb;
        if(!quarter)glow+=c*light*(.036+lamps*1.14);
    }
    if(part>=1&&part<=4||part==9){
        float str=part==2||part==9?.57:part==1?.193:.119;
        c*=mix(vec3(1.),texture_stone*1.54,str);
        c*=1.-.22*(1.-smoothstep(.0,.724,world_pos.y));
        vec3 offset=(T*normal_stone.x+B*normal_stone.y)*str*.71;
        n=normalize(n+(VIEW_MATRIX*vec4(offset,0.)).xyz);
        if(part==3){
            vec2 tile=st*vec2(4.5,6.1);
            tile.x+=mod(floor(tile.y),2.)*.5;
            vec2 t=fract(tile);
            float line=1.-t.y-1.42*(t.x-.5)*(t.x-.5);
            float edge=min(abs(line),min(t.x,1.-t.x));
            c*=1.-.41*details*(1.-smoothstep(.0,.062,edge));
        }else if(part==4){
            float fibers=sin(st.x*165.+sin(st.y*2.6)*2.1);
            c*=.93+fibers*.062*details;
        }
    }
    if(part==6){
        glow+=c*(.137+lamps*3.1);
    }else if(part==7||part==8){
        n=normalize(n+vec3(.052*sin(world_pos.x*18.+TIME*2.1),.035*cos(world_pos.z*16.+TIME*2.44),0.));
        r=.148;
    }else if(part>=10){
        int id=part>=50?(part>=61&&part<=64?12:part==59||part==60?14:15):(part-10)%16;
        bool shop=id>=12;
        vec3 eye=normalize(CAMERA_POSITION_WORLD-world_pos);
        float cos_a=max(.005,dot(eye,normal_world));
        vec3 ray=vec3(-dot(eye,T),dot(eye,B),cos_a*(shop?.65:.47));
        vec3 start=vec3(uv*2.-1.,0.);
        vec3 hit=start+ray*min(1./ray.z,min((1.-sign(ray.x)*start.x)/max(.0001,abs(ray.x)),(1.-sign(ray.y)*start.y)/max(.0001,abs(ray.y))));
        vec2 st2=clamp(.5+.5*hit.xy/(1.+hit.z),.012,.988);
        vec3 room=texture(rooms,(vec2(float(id%4),float(id/4))+st2)*.25).rgb;
        if(part>=50){
            int layer=part<55?14:part<59?2:part<61?8:part<65?13:15;
            vec4 tile=front_panel(part);
            vec2 here=tile.xy+clamp(.1+.8*uv+.096*ray.xy/max(.4,cos_a),.0,1.)*tile.zw;
            room=mix(room,texture(shops,vec3(here,float(layer))).rgb,.848);
        }
        float edge=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
        float night=(part>=26?.83:.046);
        float strength=mix(shop?.52:.16,night,max(lamps,street_light.y*.77));
        glow+=room*strength*(.5+.5*smoothstep(.0,.11,edge))*vec3(1.,.945,.862);
        c=vec3(.008,.015,.017);
        r=.137;
        m=.13;
        vec4 street=street_reflection(world_pos+normal_world*.38,reflect(-eye,normal_world),length(VERTEX),r);
        street.a*=.91;
        RADIANCE=street;
    }
    ALBEDO=c*(1.-.126*wet);
    AO=ffm_light(ffm_field(world_pos+normal_world*.57),normal_world);
    IRRADIANCE=ffm_irradiance(world_pos+normal_world*.79,normal_world);
    AO_LIGHT_AFFECT=.32;
    EMISSION=glow;
    METALLIC=m;
    ROUGHNESS=clamp(r*(1.-.284*wet),.074,.96);
    SPECULAR=.33;
    NORMAL=n;
}
