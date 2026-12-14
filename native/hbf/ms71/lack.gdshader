shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://hbf/ms71/glanz.gdshaderinc"

uniform sampler2D graphics : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 local;
varying vec3 pigment;
varying float contact;
varying flat vec4 finish;

void vertex(){
    local=VERTEX;
    finish=CUSTOM0;
    pigment=pow(COLOR.rgb,vec3(2.2));
    contact=COLOR.a;
    // The sprung shell never follows the rotation of the wheel bolts.
    if(CUSTOM0.w==19.){
        float a=journey.y*coach.y;
        mat2 spin=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)));
        VERTEX.xy=UV+spin*(VERTEX.xy-UV);
        NORMAL.xy=spin*NORMAL.xy;
    }
}
float square(float x){return x*x;}
// Front carriage windows pass under alternating ribs and hot pools of light.
// The pitch and x origin are those of the roof bays and platform pendants in
// Gleishalle. Sample in station space: the light settles as the train stops.
vec3 through_glass(vec3 p,vec3 n){
    float hall_x=journey.x+coach.x+p.x*coach.y;
    float wall=1.391+p.z;
    float ray=p.y+wall*.452;
    float aperture=1.-smoothstep(.275,.912,abs(ray-2.283));
    float bay=ms_band(hall_x+.387*wall+72.375,7.1875,.082,.459);
    float lamp=ms_band(hall_x+.273*wall+72.375,14.375,.172,1.661);
    float front=(1.-smoothstep(1.69,2.214,p.y))*smoothstep(.73,1.03,p.y);
    float exposure=(.18+.82*max(.0,dot(n,vec3(.276,.459,-.842))))*(.18+.82*aperture);
    float spill=exposure*lamp*(1.-smoothstep(1.49,3.,wall));
    return vec3(.473,.691,1.)*climate.x*exposure*(.204-.176*bay)
        +vec3(1.,.693,.393)*spill*(.139+.237*(1.-climate.x))*(1.+.27*front);
}
vec3 softlight(vec3 p,vec3 n,vec3 base,float rise){
    float d=abs(p.z);
    float edging=abs(d-.566);
    float y=max(.07,3.55-p.y);
    float strip=max(.0,dot(n,normalize(vec3(.0,(3.56-p.y),.57*sign(p.z)-p.z))));
    float halo=.23*strip/(.135+square(edging)+.42*y*y);
    float reading=mod(-p.x-10.64+.98,1.96)-.98;
    float down=.152/(.35+square(reading)+square(d-.881)+square(p.y-2.954));
    float slot=max(.0,dot(n,normalize(vec3(.0,2.896-p.y,sign(p.z)*1.148-p.z))));
    float led=.121*slot/(.146+square(d-1.144)+square(p.y-2.891));
    float port=(1.-smoothstep(.253,.88,abs(p.x+8.50)))*(1.-smoothstep(.0,1.42,abs(p.z+1.27)));
    float broad=.227+.183*rise+.114*n.y;
    float window=.13*climate.x*(1.-smoothstep(.15,.83,abs(p.y-2.263)));
    vec3 fill=vec3(1.,.774,.529)*(broad+halo+down+led+.146*port)+vec3(.542,.823,1.)*window;
    if(coach.z<.5)fill+=through_glass(p,n);
    return base*fill*mix(1.,.89,climate.x);
}
void fragment(){
    int k=int(finish.w+.5);
    float rough=finish.x;
    float metal=finish.y;
    float specular=.48;
    float energy=finish.z;
    vec3 p=local;
    if(journey.x+coach.x+p.x*coach.y< -238.95)discard;
    vec3 n=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 view=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
    vec3 ray=reflect(-view,n);
    float fresnel=pow(1.-clamp(dot(n,view),.0,1.),3.);
    float rise=smoothstep(.82,3.54,p.y);
    float dust=1.-smoothstep(.41,1.22,p.y);
    vec3 base=pigment;
    vec3 glow=vec3(0.);
    float shade=contact;
    float near=1.-smoothstep(12.,38.,length(VERTEX));
    vec2 side=vec2(p.x+p.z*.719,p.y+.273*p.z);
    if(k==1||k==2||k==3){
        vec4 field=texture(samples,side*vec2(.539,.411));
        float low=dust*(.13+.31*field.a);
        float wear=(field.b-.5)*.064;
        base*=1.+wear+.071*(field.a-.5);
        base=mix(base,vec3(.073,.057,.044),low*.43);
        rough+=.11*low+.4*wear-.053*climate.y;
        vec3 sheen=station(p,ray,rough);
        float clear=.027+.19*fresnel;
        if(k!=1){
            clear=.028+.123*fresnel;
            base*=.323;
            rough=.209;
            metal=.067;
            specular=.122;
        }
        glow=sheen*clear+base*((.169+.137*rise)*(.52+.48*climate.x));
        if(k==3){
            float top=smoothstep(2.175,3.669,p.y);
            glow+=mix(vec3(.005,.013,.017),vec3(.017,.041,.048),top)*(.34+.66*climate.x);
        }
        CLEARCOAT=k==1?.38+.207*climate.y:.045;
        CLEARCOAT_ROUGHNESS=.153+.176*low;
        shade*=.871-.282*dust;
    }else if(k==4||k==5||k==6||k==16||k==20){
        vec2 st=UV;
        if(k==6&&journey.z>.026)st.y+=280./2048.;
        if(k==20)st.x+=coach.z*(116./2048.);
        vec4 mark=texture(graphics,st);
        if(mark.a<.47)discard;
        base*=mark.rgb;
        if(k==5||k==6||k==20){
            vec2 dot_pitch=st*vec2(1024.,1024.);
            float grid=smoothstep(.72,.97,max(fract(dot_pitch).x,fract(dot_pitch).y));
            float visible=1.-smoothstep(.21,.76,length(fwidth(dot_pitch)));
            base*=1.-.248*grid*visible;
            energy*=.854+.273*climate.x;
        }
    }else if(k==7){
        float strip=.12+.34*fresnel;
        if(abs(p.z)<1.334&&p.y>.94&&p.y<3.622){
            glow=cabin_reflection(p,ray,rough)*strip+base*vec3(.206,.168,.132);
        }else{
            glow=station(p,ray,rough)*strip+base*.113;
        }
        rough+=(texture(samples,side*vec2(.43,3.74)).b-.5)*.032;
    }else if(k==8){
        base=mix(vec3(1.,.284,.035),vec3(.073,1.,.429),smoothstep(.013,.127,journey.z));
    }else if(k==9||k==19){
        shade*=.661;
        base*=.813+.217*texture(samples,side*2.15).a;
    }else if((k>=10&&k<=15)||k==21){
        float x=abs(p.z);
        vec2 uv=vec2(p.x*.716+p.z,p.y+.212*p.z);
        if(abs(n.x)>.68)uv=vec2(p.z,p.y);
        if(abs(n.y)>.68)uv=p.xz;
        if(k==11){
            // Quarter-cut veneer, rotated for the solid sill and the trays.
            vec2 wood=abs(n.y)>.54?uv.yx:uv;
            vec4 fleck=texture(samples,wood*vec2(1.59,.963));
            base*=vec3(.928,.958,1.)*(.636+.737*fleck.r+.097*(fleck.b-.5));
            rough+=(fleck.r-.5)*.14;
        }else if(k==12||k==13){
            vec4 fibre=texture(samples,uv*3.78);
            vec4 grain=texture(samples,uv*.996);
            if(k==12){
                // A fine herringbone follows each bolster rather than the
                // camera. Fade the narrow thread before temporal aliasing.
                float pitch=abs(fract(uv.x/.047)-.5);
                float stitch=ms_band(uv.y+.018*pitch,.024,.00039,.00078);
                float fade=1.-smoothstep(.0012,.006,length(fwidth(uv)));
                float yarn=(fibre.g-.5)*.521+(grain.a-.5)*.216+(fibre.b-.5)*.162;
                base*=1.+yarn+stitch*fade*.196;
                RIM=.21;
                RIM_TINT=.69;
            }else{
                base*=1.+.147*(fibre.b-.5)+.154*(grain.a-.5);
                rough+=.106*(fibre.b-.5);
            }
        }else if(k==14||k==15){
            vec4 thread=texture(samples,p.xz*1.41);
            vec4 grime=texture(samples,p.xz*.715);
            if(k==14){
                float row=mod(-p.x-10.64+.98,1.96)-.98;
                float at=length(vec2(row,max(.0,.733-x)*1.83));
                float under=1.-smoothstep(.017,.604,at);
                float side_wear=1.-smoothstep(.074,.41,x);
                float ribs=ms_band(p.z,.043,.0018,.0012);
                base*=1.+.112*side_wear+.205*(grime.a-.5)+.371*(thread.g-.5)+.222*(thread.b-.5);
                base*=1.-ribs*.136;
                shade*=1.-.652*under;
            }else{
                float rib=ms_band(p.x,.0136,.0012,.0012);
                base*=1.-rib*.31+.221*(grime.a-.5)+.191*(thread.b-.5);
            }
            shade*=1.-.47*smoothstep(1.06,1.286,x);
        }else if(k==21){
            float grille=ms_band(p.x,.012,.002,.0016);
            base*=mix(.39,1.,grille);
        }
        glow=softlight(p,n,base,rise);
        if(rough<.56){
            glow+=cabin_reflection(p,ray,rough)*(.011+.123*fresnel)*near;
        }
        base*=.83;
    }
    ALBEDO=base;
    ROUGHNESS=clamp(rough,.081,1.);
    METALLIC=metal;
    SPECULAR=specular;
    AO=shade;
    AO_LIGHT_AFFECT=.48;
    EMISSION=glow*shade+base*energy;
}
