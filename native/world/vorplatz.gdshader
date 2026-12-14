shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface : filter_linear_mipmap, repeat_enable;
uniform bool has_pavement=false;
uniform vec4 digits=vec4(1.,6.,2.,4.);
uniform vec4 numeral_rect;
uniform float lamps=.0;
uniform float wetness=.0;
uniform float daylight=1.;
varying flat vec4 finish;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 pigment;
varying float contact;

void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    finish=CUSTOM0;
    pigment=pow(COLOR.rgb,vec3(2.2));
    contact=COLOR.a;
    if(finish.z==19.){
        float at=fract(dot(MODEL_MATRIX[3].xz,vec2(.431,.839)));
        pigment=at<.31?vec3(.373,.037,.014):(at<.57?vec3(.021,.029,.035):(at<.73?vec3(.43,.384,.309):pigment));
    }
    // The four printed clock digit positions share the station clock.
    int digit=int(finish.z+.5)-20;
    if(digit>=0 && digit<4){
        UV.x=numeral_rect.x+(.10*(UV.x-numeral_rect.x))
          +.10*digits[digit]*(numeral_rect.z-numeral_rect.x);
    }
}
float cell_edge(float x){
    return abs(fract(x+.5)-.5);
}
void fragment(){
    vec3 n=normalize(world_n)*(FRONT_FACING?1.:-1.);
    vec3 right=abs(n.y)<.82?normalize(vec3(n.z,0.,-n.x)):vec3(1.,0.,0.);
    vec3 up=cross(n,right);
    vec2 p=vec2(dot(world_p,right),dot(world_p,up));
    float pixel=max(.00001,max(length(dFdx(p)),length(dFdy(p))));
    float micro=1.-smoothstep(.013,.079,pixel);
    vec4 stone=texture(surface,p*.92);
    vec4 stains=texture(surface,p*vec2(.397,.227));
    float crust=stains.a;
    float grit=stone.b-.5;
    float low=1.-smoothstep(.015,.42,world_p.y);
    float wet=wetness*(.63+.37*abs(n.y));
    vec3 base=pigment;
    float rough=finish.x;
    float metal=finish.y;
    float ao=contact*(1.-low*.105);
    int kind=int(finish.z+.5);
    float power=finish.w*(.115+1.414*lamps);
    float relief=.045;
    float coat=.0;
    float grain=grit*(1.-.44*wet);
    vec3 glint=vec3(.0);
    if(kind==5||kind==6||kind==10||kind>=20){
        base=texture(signs,UV).rgb;
        if(kind==10&&!FRONT_FACING)base=vec3(.006,.056,.031);
        if(kind==6||kind>=20){
            vec2 led=UV*vec2(830.,912.);
            float grille=smoothstep(.22,.51,length(fract(led)-.5));
            base*=1.-.46*grille*(1.-smoothstep(.34,.99,length(fwidth(led))));
            power=finish.w*(.902+.646*lamps);
            rough=.36;
        }else{
            base*=.98+.062*grain-.09*smoothstep(.62,.95,crust);
        }
        relief=.014;
    }else if(kind==1||kind==2||kind==19){
        // Electroplated rims and painted cast iron wear most at arrises
        // and in the splash zone. Exposed metal has its own microfinish.
        vec2 face_edge=min(UV,vec2(1.)-UV);
        float edge=(1.-smoothstep(.004,.075,min(face_edge.x,face_edge.y)))*micro;
        float chip=smoothstep(.73,.961,stone.a+.239*low+.162*grain)*edge;
        float drip=smoothstep(.64,.954,crust)*(.41+.58*low);
        vec3 old=mix(vec3(.253,.212,.142),vec3(.163,.061,.022),low);
        base=mix(base,old,chip*.63);
        base*=.963+.119*grain-.17*drip;
        if(kind==1){
            metal=mix(metal,.55,chip);
            coat=.28+.38*wet;
        }else{
            base*=.955+.094*stains.b;
        }
        rough+=.166*chip+.057*grain+.109*drip;
        ao*=1.-.18*drip;
        relief=.043;
    }else if(kind==3){
        float weave=sin(587.*p.x)*sin(587.*p.y)*(1.-smoothstep(.002,.006,pixel));
        base*=.942+.112*grain+.077*weave+.084*stains.a;
        BACKLIGHT=base*.29;
        relief=.087;
    }else if(kind==4){
        float fibre=sin(p.x*182.+stains.a*13.)*(1.-smoothstep(.004,.022,pixel));
        base*=.736+.414*stone.a+.234*grain+.064*fibre;
        relief=.152;
    }else if(kind==7){
        // Narrow standing seams run across the barrel, wide service joints
        // every second rib support. Filter both in screen space.
        float cycle=UV.x*14.15;
        float band=1.-smoothstep(.21,.56,fwidth(cycle));
        float rib=sin(6.283185*cycle)*band;
        float joint=1.-smoothstep(.001,.012+fwidth(UV.x)*.5,cell_edge(UV.x*.503));
        base*=.912+.064*rib+.14*grain-.31*joint*micro-.17*crust;
        n=normalize(n+vec3(.486,.0,.874)*(.132*rib));
        ao*=.921+.079*max(.0,n.y);
        rough+=.053*rib;
    }else if(kind==11){
        vec3 ray=reflect(normalize(world_p-CAMERA_POSITION_WORLD),n);
        float sky=smoothstep(.028,.39,ray.y);
        glint=vec3(.069,.129,.19)*sky*daylight;
        coat=.54;
        relief=.008;
    }else if(kind==12){
        vec2 tx=1./vec2(textureSize(signs,0));
        float stamp=pow(max(.00001,texture(signs,UV).r),.4545);
        float east=pow(max(.00001,texture(signs,UV+vec2(tx.x,0.)).r),.4545);
        float south=pow(max(.00001,texture(signs,UV+vec2(0.,tx.y)).r),.4545);
        base=mix(vec3(.051,.042,.038),vec3(.185,.174,.146),stamp);
        base*=.721+.512*stone.b;
        rough=.74-.311*stamp;
        metal=.56;
        ao*=.53+.47*stamp;
        n=normalize(n+vec3(stamp-east,0.,stamp-south)*.78*micro);
        relief=.17;
    }else if(kind==13||kind==15||kind==17){
        float y=kind==13?UV.y:dot(world_p.xz,vec2(.5194,.85445));
        float seam=1.-smoothstep(.001,.009+fwidth(y)*.29,cell_edge(y*.5));
        float border=1.-smoothstep(.002,.045,min(UV.x,1.-UV.x));
        float oiled=smoothstep(.58,.972,stains.a+.183*stains.b);
        base*=.92+.492*grain+.31*(stains.b-.5)-.207*oiled;
        ao*=1.-.24*border-.26*seam*micro;
        base*=ao;
        rough+=.21*grain-.174*oiled;
        relief=.43;
        wet*=1.24;
        if(kind==13){
            vec3 gravel=has_pavement?texture(pavement,world_p.xz/3.46).rgb:base;
            float side=abs(UV.x-.5);
            float joint=1.-smoothstep(.004,.036+fwidth(UV.x),abs(side-.354));
            float oil=smoothstep(.22,.526,side)*(.39+.61*crust);
            base=mix(base,gravel*vec3(.817,.87,.91),.847)*(.92+.269*grain);
            base*=1.-.172*oiled-.27*oil-.29*joint*micro-.17*seam*micro;
            base+=vec3(.027,.011,.004)*oil;
            rough-=.082*oil;
        }
        if(kind==15){
            float tire=abs(abs(UV.x-.5)-.319);
            base*=1.-.174*(1.-smoothstep(.032,.086,tire))*(.21+stains.a);
        }
        if(kind==17){
            float u=UV.y;
            float cell=cell_edge(u);
            float joint=(1.-smoothstep(.001,.019+.52*fwidth(u),cell))*(1.-smoothstep(.096,.69,fwidth(u)));
            base*=1.-.47*joint;
            ao*=1.-.33*joint;
        }
    }else if(kind==16||kind==18){
        // Tactile ridges or cross-slots of a slotted drain. UV in metres.
        float phase=(kind==16?UV.y:UV.x)*21.;
        float detail=1.-smoothstep(.113,.805,fwidth(phase));
        float gap=cell_edge(phase);
        float groove=(1.-smoothstep(.094,.246,gap))*detail;
        if(kind==16){
            float inset=smoothstep(.001,.023,min(UV.x,.175-UV.x));
            base*=1.-.83*groove*inset;
            ao*=1.-.46*groove*inset;
            metal*=1.-.7*groove;
        }else{
            base*=.94-.258*groove+.17*grain;
            n=normalize(n+vec3(.52,0.,.854)*sin(phase*6.2831853)*.318*detail);
        }
        relief=.132;
    }else{
        base*=.94+.186*grain-.091*low*crust;
        relief=kind==8?.294:.122;
    }
    n=normalize(n+(right*(stone.r-.5)+up*(stone.g-.5))*relief*micro*(1.-.59*wet));
    vec3 probe=world_p+n*.28;
    ALBEDO=max(vec3(.0),base)*(1.-wet*(.223-.174*metal));
    METALLIC=metal;
    ROUGHNESS=clamp(rough*(1.-.357*wet)+.039*grain,.089,.96);
    SPECULAR=.43;
    CLEARCOAT=coat;
    CLEARCOAT_ROUGHNESS=.235-.133*wetness;
    EMISSION=base*power+glint;
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    AO=ao*ffm_light(ffm_field(probe),n);
    AO_LIGHT_AFFECT=.38;
    IRRADIANCE=ffm_irradiance(probe,n);
}
