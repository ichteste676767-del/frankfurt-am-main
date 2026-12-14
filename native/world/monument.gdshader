shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2DArray facades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://world/zimmer.gdshaderinc"
#include "res://altstadt/stuben.gdshaderinc"
varying vec4 pane;
varying flat float pane_seed;
varying vec2 dining_uv;
uniform sampler2D tavern : source_color, filter_linear_mipmap,repeat_disable;
uniform bool has_tavern=false;

uniform sampler2D diffuse_map : source_color,hint_default_white,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic;
uniform int surface = 0;
uniform float metalness = .0;
uniform float rough = .78;
uniform float lamps = .0;
uniform float wetness = .0;
uniform vec3 tint = vec3(1.);
uniform float neon = .0;
varying vec3 world_pos;
varying vec3 wn;

float hsh(vec3 p) {
    vec3 q=fract(p*vec3(.1031,.103,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float grain(vec3 p) {
    vec3 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    vec2 u=vec2(0.,1.);
    return mix(mix(mix(hsh(i),hsh(i+u.yxx),f.x),mix(hsh(i+u.xyx),hsh(i+u.yyx),f.x),f.y),
               mix(mix(hsh(i+u.xxy),hsh(i+u.yxy),f.x),mix(hsh(i+u.xyy),hsh(i+u.yyy),f.x),f.y),f.z);
}
void vertex(){
    pane=CUSTOM0;
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=MODEL_NORMAL_MATRIX*NORMAL;
    vec3 centre=world_pos-normalize(cross(vec3(0.,1.,0.),wn)+vec3(1.e-5,0.,0.))*(pane.x-.5*pane.z)-vec3(0.,pane.y,0.);
    pane_seed=hsh(floor(centre*2.+.14));
    dining_uv=vec2(0.);
    if(surface==5&&pane.w<-.54){
        // The entire arcaded bay looks onto one plane 1.8 m inside.
        // Project its vertices once, without a separate image per arch.
        vec3 axis=normalize(cross(vec3(0.,1.,0.),wn));
        vec3 sight=world_pos-CAMERA_POSITION_WORLD;
        vec2 shift=vec2(dot(sight,axis),-sight.y)*1.8/max(.55,-dot(sight,wn));
        vec2 size=abs(pane.zw);
        dining_uv=.5+(vec2(pane.x,size.y-pane.y)-.5*size+shift)/(size+vec2(2.4,1.9));
    }
}

void fragment(){
    vec3 w=world_pos;
    vec3 n=normalize(NORMAL);
    vec3 c=COLOR.rgb*tint;
    vec3 world_normal=normalize(wn);
    float r=rough;
    float metal=metalness;
    vec3 glow=vec3(0.);
    float wet=wetness*mix(.4,1.,smoothstep(.0,.8,world_normal.y));
    if(surface>=1 && surface<=4){
        vec2 uv=UV*(surface==1?.72:1.);
        vec3 a=texture(diffuse_map,uv).rgb;
        if(surface==3) {
            c*=.235+dot(a,vec3(.560));
        }else{
            float k=surface==2?1.18:(surface==1?1.31:1.04);
            c*=a*k;
        }
        float grit=grain(w*.74);
        float streak=grain(w*vec3(3.43,.34,3.43));
        float near=1.-smoothstep(19.,69.,length(VERTEX));
        float grit2=near*(grain(w*7.)-.5);
        c*=.815+.318*grit-.173*smoothstep(.55,.88,streak)*near+grit2*.09;
        c*=.75+.25*smoothstep(.09,1.58,w.y);
        r+=.11*(grit-.56);
        vec3 right=cross(dFdy(VERTEX),n),up=cross(n,dFdx(VERTEX));
        vec2 a0=dFdx(uv),a1=dFdy(uv);
        vec3 T=right*a0.x+up*a1.x,B=right*a0.y+up*a1.y;
        float fix=inversesqrt(max(1.e-19,max(dot(T,T),dot(B,B))));
        vec2 xy=texture(normal_map,uv).rg*2.-1.;
        n=normalize(n+fix*(T*xy.x-B*xy.y)*(surface==2?.39:.49));
    }else if(surface==5){
        float lit=COLOR.r;
        vec3 X=normalize(cross(vec3(0.,1.,0.),world_normal)+vec3(1.e-5,0.,0.));
        // Avoid subtracting two half-precision survey positions in a
        // fragment. Even a small quantisation error jumps several texels.
        vec3 D=mat3(INV_VIEW_MATRIX)*(-VIEW);
        vec3 v=vec3(dot(D,X),D.y,max(-dot(D,world_normal),.068));
        vec2 span=vec2(2.28,3.12);
        vec2 cell=vec2(dot(w,X),w.y)/span;
        vec2 g=fract(cell)*span;
        float d=2.76/v.z;
        vec2 bound=mix(-g,span-g,step(vec2(0.),v.xy));
        vec2 hit=bound/(v.xy+vec2(.00003));
        float reach=min(d,min(hit.x,hit.y));
        float h=hsh(vec3(floor(cell),8.8));
        float curtains=step(min(g.x,span.x-g.x),.25+.4*h)*step(.36,fract(h*7.89));
        vec3 back=mix(vec3(.24,.152,.091),vec3(.087,.117,.13),h);
        vec3 room=reach>=d?back:((reach==hit.x)?back*.6:(v.y>0.?vec3(.325,.282,.242):vec3(.058,.041,.032)));
        vec2 q=g+v.xy*reach;
        float molding=smoothstep(.026,.06,min(q.x,span.x-q.x));
        room*=mix(.53,1.,molding);
        room=mix(room,vec3(.325,.278,.215)*(.85+.13*sin(g.x*54.)),curtains);
        c=room*.36;
        float on=smoothstep(.51,.68,lit);
        vec3 temp=mix(vec3(1.,.485,.17),vec3(1.,.799,.562),fract(lit*23.7));
        glow=temp*(lamps*on*(.23+1.12*fract(lit*11.3))+.026*step(.91,lit))*(room*2.15+.23);
        r=.114+.06*h;
        if(pane.z>.31 && abs(pane.w)>.54 && length(VERTEX)<106.){
            // Trace through the original arched openings. The floor, frame
            // and back wall have distinct depths even from the pavement.
            vec2 extent=abs(pane.zw);
            float seed=pane_seed;
            bool pub=pane.w<.0;
            int furnishing=pub?12:int(seed*7.99);
            float dist=length(VERTEX);
            float lod=clamp(log2(max(.36,dist*.079)),.0,4.7);
            vec3 inward=vec3(v.x,-v.y,v.z);
            vec2 origin=vec2(pane.x,extent.y-pane.y);
            vec3 inside;
            if(pub&&has_gaststuben&&COLOR.g>.064){
                inside=inn_room(origin,extent,inward,floor(COLOR.g*8.+.5)-1.,dist);
            }else if(pub&&has_tavern){
                vec2 st=dining_uv;
                vec2 edge=abs(st-.5);
                float shade=1.-.86*smoothstep(.33,.51,max(edge.x,edge.y));
                inside=textureLod(tavern,clamp(st,vec2(.02),vec2(.98)),lod+1.65).rgb*shade;
            }else{
                inside=room_at(origin,extent,inward,3.26,furnishing,seed>.51,lod);
            }
            float through=1.-smoothstep(.35,.91,1.-v.z);
            float t=pub?max(lamps,street_light.y):lamps;
            vec3 spill=pub?vec3(1.,.846,.72)*(.39+1.53*t):temp*(.114+2.82*t*on);
            vec3 reflected=reflect(D,world_normal);
            vec4 city=street_reflection(w,reflected,dist,.084);
            float fresnel=pow(1.-clamp(v.z,.0,1.),3.);
            vec3 light=inside*spill*(.31+.69*through)+city.rgb*city.a*(.092+.28*fresnel);
            float weight=1.-smoothstep(74.,106.,dist);
            glow=mix(glow,light,weight);
            c=mix(c,vec3(.009,.014,.017)+inside*.066,weight);
            r=mix(r,.092+.082*seed,weight);
            metal=mix(metal,.23,weight);
        }
    }else if(surface==6){
        glow=c*neon*(.15+lamps*1.12);
    }else if(surface==7){
        c=vec3(.042,.063,.071);
        r=.08+.039*sin(w.x+TIME*.43);
        n=normalize(n+vec3(.023*sin(w.x*18.+TIME*2.5),.03*cos(w.z*16.+TIME*1.95),0.));
    }else{
        c*=.95+.08*grain(w*4.68);
        if(metalness>.38)c*=.78;
    }
    if(surface!=5 && surface!=6 && surface!=7){
        float up=smoothstep(.25,2.1,w.y)*(1.-smoothstep(7.,24.,w.y));
        float facing=1.-abs(world_normal.y);
        float street=.5+.5*cos(w.x*.64+w.z*.6);
        glow+=lamps*c*vec3(1.,.51,.224)*up*facing*(.15+.48*street*street);
    }
    ALBEDO=max(vec3(.0005),c*(1.-wet*.17));
    vec4 ambient_profile=ffm_field(w+world_normal*.82);
    AO=ffm_light(ambient_profile,world_normal);
    IRRADIANCE=ffm_irradiance(world_pos+world_normal*.82,world_normal);
    AO_LIGHT_AFFECT=.257;
    EMISSION=glow;
    NORMAL=n;
    ROUGHNESS=clamp(r-wet*.242,.065,.982);
    METALLIC=metal;
    SPECULAR=surface==5?.66:.36;
}
