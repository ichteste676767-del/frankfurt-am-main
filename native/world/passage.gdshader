shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler3D occupancy : filter_linear, repeat_disable;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float daylight = 1.;
uniform float wet = 0.;
varying vec3 world_p;
varying vec3 world_n;
varying flat vec4 finish;

void vertex() {
    world_p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    world_n = MODEL_NORMAL_MATRIX * NORMAL;
    finish = CUSTOM0;
}
float key(vec2 p) {
    vec3 n=fract(vec3(p.xyx)*vec3(.1031,.1027,.0993));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
vec3 spines(vec2 uv) {
    float x=uv.x*33.;
    float tone=key(vec2(floor(x),floor(world_p.y*2.)));
    float cover=key(vec2(floor(x)-52.,23.));
    float size=.62+.37*cover;
    vec3 c=mix(vec3(.632,.079,.023),vec3(.036,.131,.206),smoothstep(.26,.64,tone));
    c=mix(c,vec3(.93,.672,.418),step(.61,cover));
    float edge=abs(fract(x)-.5);
    float bound=1.-smoothstep(.434,.5,edge);
    float page=1.-smoothstep(size-.028,size,1.-uv.y);
    float label=1.-smoothstep(.022,.035,abs(uv.y-(1.-size+.092)));
    float letter=smoothstep(.35,.8,sin(uv.y*117.+tone*15.))*(1.-smoothstep(.15,.26,edge));
    c+=vec3(.571,.362,.154)*(label+.26*letter);
    return mix(vec3(.028,.014,.008),c,page*(.28+bound*.72));
}
const vec2 across=vec2(.94252252,-.33414262);
const vec2 outward=vec2(.33414262,.94252252);
vec3 local(vec3 pos) {
    vec2 delta=pos.xz-vec2(356.15625,-635.703125);
    float d=dot(delta,outward);
    return vec3(dot(delta,across)+(d<14.?2.:52.),pos.y+.23,d<14.?d+12.5:d-13.);
}
float contact(vec3 p,vec3 n) {
    vec3 scale=vec3(1./128.,1./5.,1./26.);
    float a=texture(occupancy,local(p+n*.155)*scale).r;
    float b=texture(occupancy,local(p+n*.327+vec3(.0,.09,.0))*scale).r;
    return clamp(1.34-1.071*a-.427*b,.21,1.);
}
void fragment() {
    vec3 n=normalize(world_n);
    vec3 t=abs(n.y)>.8?vec3(1.,0.,0.):normalize(vec3(n.z,0.,-n.x));
    vec3 b=cross(n,t);
    vec2 st=vec2(dot(t,world_p),dot(b,world_p));
    float near=1.-smoothstep(24.,65.,length(VERTEX));
    vec3 pigment=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
    float rough=finish.r;
    float metal=finish.g;
    float power=finish.b;
    int style=int(finish.a+.5);
    float night=1.-smoothstep(.08,.94,daylight);
    float dry=1.;
    if(style==4||style==10){
        pigment=texture(print_sheet,UV).rgb;
        if(style==10){
            float paper=dot(pigment,vec3(.24,.63,.13));
            power=(.189+.47*daylight)+smoothstep(.169,.734,paper)*(.294+1.314*night);
        }
    }else if(style==12){
        pigment=spines(UV);
    }else if(style!=6){
        vec3 wear=texture(patina,st*vec2(.575,.397)).rgb;
        vec3 fleck=texture(patina,st*vec2(2.31,1.836)).rgb;
        rough+=.108*(wear.r-.437)+.046*(fleck.g-.5);
        pigment*=.952+.113*wear.g;
        if(style==0){
            dry=1.-wet*(.32+.619*max(0.,n.y));
            pigment*=mix(.9,1.,dry);
            rough*=mix(.594,1.,dry);
        }else if(style==1||style==8){
            pigment*=.741+.428*wear.g+.111*fleck.g;
            vec3 perturb=t*(wear.g-.5)+b*(fleck.g-.5);
            NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*perturb*near*.182);
            if(style==8){
                vec2 tile=vec2(.941*world_p.x-.338*world_p.z,.338*world_p.x+.941*world_p.z)*1.44;
                vec2 edge=min(fract(tile),1.-fract(tile));
                float line=1.-smoothstep(.001,.009,min(edge.x,edge.y));
                pigment*=.998-.335*line*near;
            }
        }else if(style==2){
            float grain=texture(patina,st*vec2(.756,1.976)).b;
            pigment*=.643+grain*.696;
            NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*b*(grain-.5)*near*.081);
        }else if(style==3){
            float weave=.057*sin(st.x*304.)*cos(st.y*279.)*(1.-smoothstep(2.,6.,length(VERTEX)));
            pigment*=.93+weave+fleck.g*.144;
        }
    }
    // The visibility field includes actual counters, shelves, mannequins
    // and walls, so the lit displays remain anchored to their surrounds.
    float occlusion=1.;
    if(power>.001&&style!=6&&style!=10&&world_p.y<4.64){
        occlusion=mix(1.,contact(world_p,n),near);
        pigment*=mix(.68,1.,occlusion);
    }
    // Local shop lighting is directional, separate from the baked outdoor
    // visibility. Objects in the shade still catch the recessed track lights.
    float lit=1.;
    if(power>.001&&style!=6&&style!=10){
        vec3 point=local(world_p);
        float south=step(13.,point.z);
        vec2 axis=mix(outward,-outward,south);
        float bounce=clamp(dot(n,vec3(axis.x*.686,.71,axis.y*.686)),0.,1.);
        float toward=dot(n.xz,axis);
        vec2 area=vec2(fract(point.x/1.557+.05)-.5,
            fract((point.z-.905*south)/2.364)-.5);
        float pool=exp(-dot(area,area)*8.4);
        float track=1.-smoothstep(.0,.54,abs(area.x));
        float face=1.-smoothstep(.0,1.183,abs(world_p.y-1.66));
        lit=(.34+.87*bounce+.118*toward)*(.641+.798*pool+.136*track);
        lit*=.52+.48*smoothstep(.1,.695,world_p.y);
        lit*=.88+.261*face;
        lit*=occlusion;
        if(style==4)lit=mix(.984,lit,.46)*(.83+.16*occlusion);
        if(style==8)lit*=.57;
        if(style==3)lit*=1.33;
    }
    vec3 tint=mix(vec3(1.,.945,.862),vec3(1.,.836,.646),night);
    float energy=power*lit;
    if(style==6)energy*=.94+.34*night;
    else if(style!=10)energy*=1.48+.515*daylight;
    float sky=ffm_light(ffm_field(world_p+n*.513),n);
    ALBEDO=pigment;
    METALLIC=metal;
    ROUGHNESS=clamp(rough,.075,.968);
    SPECULAR=.43;
    EMISSION=pigment*tint*energy;
    AO=mix(sky,.68+.32*sky,step(.028,power))*occlusion;
}
