shader_type spatial;
render_mode cull_disabled;
uniform int kind;
uniform sampler2D sheet: source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shelter: repeat_disable, filter_linear;
uniform vec3 tint;
uniform float metal;
uniform float rough;
uniform float glow;
uniform float flood;
uniform float rain;
uniform float seconds;
uniform float cheer;
uniform float perimeter;
varying vec3 p;
varying vec3 local_normal;
varying vec3 eye;

// Coordinates in metres relative to the centre line of the E1 tunnel.
vec3 entrance(vec3 v){
    return vec3(-.9933*v.x-.115565*v.z,v.y,.115565*v.x-.9933*v.z);
}

float hash2(vec2 a) {
    vec3 n=fract(a.xyx*.1031);
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
float noise2(vec2 a) {
    vec2 i=floor(a),t=fract(a);
    t=t*t*(3.-2.*t);
    return mix(mix(hash2(i),hash2(i+vec2(1.,0.)),t.x),mix(hash2(i+vec2(0.,1.)),hash2(i+1.),t.x),t.y);
}
float rect_line(vec2 a,vec2 h) {
    vec2 q=abs(a)-h;
    return abs(length(max(q,0.))+min(max(q.x,q.y),0.));
}
vec3 pitch(vec2 at) {
    vec2 m=abs(at);
    float w=(noise2(at*.07)-.5)*.49+(noise2(at*1.3)-.5)*.095;
    float strips=sin((at.x+52.5+w)*.5984);
    float stripe=sin((at.y+34.+w)*.3696);
    float fine=noise2(at*vec2(24.,8.))*.65+noise2(at*54.)*.35;
    vec3 g=vec3(.033,.114,.032)*(.79+.21*smoothstep(-.06,.06,strips)+.09*smoothstep(-.09,.09,stripe));
    float wearing=1.-smoothstep(.2,6.,length((m-vec2(50.,0.))*vec2(1.,.51)));
    g*=.82+.19*noise2(at*.42)+.085*noise2(at*1.2)+.09*noise2(at*.08);
    g=mix(g,vec3(.157,.129,.054),wearing*.49);
    g*=1.+(fine-.5)*.84;
    // Four overlapping soft pools from the inner lighting truss. The apron
    // behind the goal and the space below the stand are appreciably darker.
    float reach=length((m-vec2(24.,15.))/vec2(29.,22.));
    g*=1.+flood*(.11-.31*smoothstep(.35,1.27,reach));
    float d=rect_line(at,vec2(52.5,34.));
    if(m.y<34.)d=min(d,m.x);
    d=min(d,abs(length(at)-9.15));
    d=min(d,max(length(at)-.18,0.));
    d=min(d,rect_line(m-vec2(44.25,0.),vec2(8.25,20.16)));
    d=min(d,rect_line(m-vec2(49.75,0.),vec2(2.75,9.16)));
    d=min(d,max(length(m-vec2(41.5,0.))-.068,0.));
    if(m.x<36.)d=min(d,abs(length(m-vec2(41.5,0.))-9.15));
    float ab=max(m.x-52.5,m.y-34.);
    if(ab<.0)d=min(d,abs(length(m-vec2(52.5,34.))-1.));
    float aa=max(fwidth(at.x),fwidth(at.y))*.58+.003;
    float paint=(1.-smoothstep(.066-aa,.066+aa,d))*clamp(.142/aa,.2,1.)*step(ab,.067);
    g=mix(g,vec3(.81,.825,.774)*(.81+.3*fine),paint);
    g=mix(g,vec3(.031,.077,.037)*(.72+.5*fine),smoothstep(2.38,2.52,ab));
    return mix(g,vec3(.145,.147,.152)*(.86+.26*noise2(at)),smoothstep(5.5,5.75,ab));
}
void vertex() {
    eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
    if(kind==17){
        float phase=INSTANCE_CUSTOM.x;
        if(UV2.x>.5){
            VERTEX.z+=.24*UV.x*sin(7.*UV.x-7.5*seconds+phase);
            VERTEX.y+=.11*UV.x*sin(5.*UV.x-6.*seconds+phase)-.24*UV.x*UV.x;
            UV.x=(UV.x+INSTANCE_CUSTOM.y)*.25;
        }
        float swing=sin(1.9*seconds+phase)*(.46+.21*cheer);
        float h=VERTEX.y-1.1;
        VERTEX.xy=vec2(VERTEX.x*cos(swing)+h*sin(swing),-VERTEX.x*sin(swing)+h*cos(swing)+1.1);
    }
    if(kind==10)VERTEX.x+=sign(VERTEX.x)*cheer*pow(abs(UV.y),.12)*.19*sin(46.*seconds+VERTEX.z);
    p=VERTEX;
    local_normal=NORMAL;
}
float seam(vec2 uv,vec2 size,float width){
    vec2 d=abs(fract(uv/size+.5)-.5)*size;
    float aa=.001+.40*length(fwidth(uv));
    return (1.-smoothstep(width-aa,width+aa,min(d.x,d.y)))*min(1.,width/aa);
}
// Mirror the view in the epoxy, then intersect that ray with the actual
// planes of the light bars. No extra camera or screen-space ray marching.
vec3 bars(vec3 a,vec3 viewer,float age){
    vec3 dir=a-viewer;
    dir.y=abs(dir.y);
    float side=(3.86-sign(dir.x)*a.x)/max(.001,abs(dir.x));
    float top=(5.39-a.y)/max(.001,dir.y);
    vec3 hit=a+dir*min(side,top);
    float id=clamp(round((hit.z-46.6)/5.25),0.,7.);
    float gap=abs(hit.z-46.6-5.25*id);
    float aa=clamp(fwidth(hit.z)*.6,.01,.95);
    float width=.10+.24*age+aa;
    float strip=exp(-gap/width)*.16/width+.06*exp(-gap*.95);
    vec3 red=vec3(1.,.026,.018),white=vec3(1.,.83,.68);
    if(side<top){
        strip*=1.-smoothstep(82.9,84.5,hit.z);
        float connector=exp(-abs(hit.y-1.65)/(.079+.13*age))*.58;
        return red*strip+white*connector*smoothstep(43.,45.,hit.z)*(1.-smoothstep(84.,85.,hit.z));
    }
    return strip*mix(red,white,mod(id,2.));
}
void passage(vec3 a, inout vec3 c, inout vec3 light, inout float gloss){
    vec2 face=a.y<.14||a.y>5.43?a.xz:vec2(a.z,a.y);
    float sand=noise2(face*vec2(17.,24.));
    float abrasion=noise2(face*vec2(1.7,.67))*.48+.52*sand;
    float foot=1.-smoothstep(.0,.32+.43*abrasion,a.y);
    float wall=max(.0,4.-abs(a.x));
    float rib=abs(mod(a.z-46.6+2.625,5.25)-2.625);
    float open=smoothstep(81.,86.,a.z)+(1.-smoothstep(43.,49.,a.z));
    vec3 red=vec3(1.,.028,.018);
    if(a.y<.14){
        // Rubber tread, concrete aggregate and expansion cuts.
        float joint=seam(a.xz+vec2(.41,.19),vec2(1.36,2.625),.009);
        float grit=noise2(face*83.);
        float worn=1.-smoothstep(.16,1.28,abs(abs(a.x)-.9)+.34*abrasion);
        float patina=(.61+.56*abrasion+.37*grit)*(1.-.61*joint);
        c*=patina*(1.+worn*.46);
        gloss=clamp(.65-.31*worn-.17*abrasion+.21*joint,.21,.87);
        if(a.z<86.){
            float contact=.34+.66*smoothstep(.0,.72,wall);
            vec3 spill=red*(.18/(1.+8.*wall)+.20/(1.+3.*(wall*wall+rib*rib)));
            vec3 reflected=bars(a,entrance(eye),abrasion);
            light+=(spill+reflected*(.075+.13*worn+.12*grit))*(1.-open)*patina*contact;
            light+=c*vec3(.61,.55,.49)*contact*(.42+.41/(1.+rib*rib));
        }
    }else if(a.z<85.&&abs(a.x)<4.7){
        float joint=seam(face+vec2(.02,.13),vec2(1.3125,.7),.009);
        float leaks=noise2(face*vec2(5.3,.52))*.65+.35*noise2(face*vec2(22.,1.4));
        c*= (.62+.54*abrasion+.22*leaks)*(1.-.56*joint)*(1.-.59*foot);
        float wash=1./(1.+rib*rib*5.);
        float rail=1./(1.+18.*pow(abs(a.y-1.65),2.));
        float bounce=1./(1.+6.*pow(abs(a.y-.21),2.));
        light+=c*(vec3(.26,.26,.23)+red*(2.88*wash+1.83*bounce)+vec3(1.,.81,.68)*1.48*rail);
        gloss=.53+.32*abrasion;
    }
}
void fragment(){
    vec2 st=vec2(UV.x,1.-UV.y);
    if(kind==12){
        float part=seconds/6.;
        st.x+=(floor(part)+smoothstep(.0,.13,fract(part)))*.125;
    }
    if(kind==19)st.x+=seconds*.012;
    if(kind==5)st=vec2(UV2.x/perimeter,1.-(floor(UV2.y+.5)+.5)/45.);
    vec4 tex=texture(sheet,st);
    if(tex.a<.14)discard;
    vec3 c=tint*tex.rgb;
    vec3 emissive=c*glow;
    float wet=rain;
    float roughness=rough;
    vec3 a=entrance(p);
    if(kind==1){
        float grout=max(step(.982,fract(UV.x/3.6)),step(.976,fract(UV.y/2.9)));
        float age=noise2(UV*vec2(2.4,.15));
        c*= (.80+.3*noise2(UV*1.7))*(1.-.33*grout)*(.83+.27*age)*(.66+.34*smoothstep(.0,1.6,UV.y));
        vec2 r=vec2(p.x+.11634*p.z,p.z);
        float logo=1.-smoothstep(8.,17.,abs(r.x));
        emissive+=c*vec3(1.,.048,.032)*flood*(.03+.48*logo*step(p.z,-72.)*(1.-smoothstep(8.,14.,p.y)));
    }else if(kind==2||kind==4||kind==6){
        float w=kind==2?4.1:2.4;
        vec2 a=kind==4?UV/vec2(1.5,3.9):vec2(UV.x/w,UV.y);
        vec2 cell=floor(a);
        float entropy=hash2(cell);
        float warm=.23+.72*hash2(cell+vec2(2.,11.));
        vec2 f=fract(a);
        float frame=max(step(.957,f.x),float(f.y<.067||f.y>.931));
        float person=smoothstep(.49,.7,noise2(a*vec2(7.5,3.7)))*(1.-smoothstep(.4,.68,f.y));
        vec3 light=mix(vec3(1.,.58,.27),vec3(.63,.74,1.),smoothstep(.66,.93,entropy));
        float lamp=(1.-smoothstep(.0,.043,abs(f.y-.86)))*(1.-smoothstep(.25,.36,abs(f.x-.5)));
        if(kind==2&&entropy<.3&&f.y>.65&&f.y<.82)light=vec3(1.45,.039,.015);
        c=mix(c,vec3(.23,.24,.25),frame);
        emissive+=light*(warm*(.36+f.y*.51)*(1.-person*.84)+lamp)*(.175+.72*flood)*(1.-frame);
    }else if(kind==3){
        float aisle=step(mod(UV.x+6.8,13.6),1.25);
        c*=.77+.34*noise2(p.xz*1.3);
        c=mix(c,vec3(.74,.49,.032),aisle*step(.85,fract(UV.y/.8)));
    }else if(kind==5){
        float edge=abs(fract(UV.x/.5)-.5)*2.;
        if(mod(UV2.x+6.8,13.6)<1.25)discard;
        if(fwidth(UV.x)<.22&&(edge>.84||UV.y>1.-.28*pow(edge/.84,6.)||(UV.y<.22&&edge>.16)))discard;
    }else if(kind==7){
        c=pitch(p.xz);
        roughness=.91-.24*rain;
    }else if(kind==8){
        float rib=abs(fract(UV.x+.5)-.5);
        c*=.82+.18*smoothstep(.0,.47,rib)-.18*(1.-smoothstep(.0,.017,rib));
        float falloff=1.-smoothstep(.79,1.15,length(p.xz/vec2(110.,85.)));
        float scallop=.5+.5*cos(6.283185*UV.x);
        float woven=noise2(p.xz*1.35);
        c*=(.33+.36*falloff+.08*scallop+.10*woven);
        emissive+=c*(vec3(.17,.198,.25)*falloff+vec3(.32,.0,.0)*cheer)*flood;
    }else if(kind==9){
        emissive+=c*vec3(.52,.079,.06)*flood*step(30.,p.y);
    }else if(kind==13){
        emissive=c*(1.34+.42*cheer);
    }else if(kind==14){
        c=vec3(1.);
        emissive=tint*(.08+2.6*flood);
    }else if(kind==17&&UV2.x<.5)c=vec3(.3);
    else if(kind==20){
        passage(a,c,emissive,roughness);
    }else if(kind==21){
        vec2 stp=a.xz;
        stp.x+=.30*mod(floor(stp.y/.32),2.);
        float mortar=seam(stp,vec2(.60,.32),.005);
        float block=hash2(floor(stp/vec2(.6,.32)));
        float grime=noise2(a.xz*.78)*.62+noise2(a.xz*6.4)*.38;
        float grit=noise2(a.xz*74.);
        vec2 kiosk=abs(vec2(abs(a.x)-13.,a.z-(a.x>.0?126.63:127.63)))-vec2(1.12,1.82);
        float contact=length(max(kiosk,.0));
        float ticket=length(max(abs(vec2(abs(a.x)-5.9,a.z-119.63))-vec2(.986,1.1),.0));
        float soil=(.26+.74*smoothstep(.0,.86,min(contact,ticket)));
        float dirt=smoothstep(.38,.84,grime+.12*grit);
        c*=(.40+.21*block+.58*grit+.29*grime)*(1.-.45*mortar)*soil;
        roughness=.79-.32*dirt-.29*wet+.08*mortar;
        emissive+=c*flood*vec3(1.,.51,.19)*.36/(1.+contact*contact*.66);
    }else if(kind==22){
        vec2 plank=vec2(a.x+a.z,p.y);
        float grain=noise2(plank*vec2(4.,24.));
        float split=seam(plank,vec2(.207,5.),.006);
        float stain=noise2(plank*vec2(1.3,4.7));
        c*= (.56+.62*grain+.39*stain)*(1.-.65*split)*(.51+.49*smoothstep(.05,.46,p.y));
        emissive+=c*vec3(1.,.486,.196)*(.21+.55*smoothstep(.3,2.24,p.y));
    }else if(kind==23){
        float tinting=noise2(UV*vec2(6.,1.6));
        emissive+=vec3(.24,.138,.062)*(.55+.83*tinting)*(.42+.68*UV.y);
        roughness=.132;
    }
    vec2 q=abs(p.xz)-vec2(47.,29.5);
    float d=length(max(q,.0))+min(max(q.x,q.y),.0)-14.;
    float cover=1.-smoothstep(32.,63.,d);
    vec2 baked=(d< -1.8||d>40.7||p.y>29.5)?vec2(1.):texture(shelter,vec2((d+2.)/44.,1.-p.y/30.)).rg;
    float pool=.15+.85*cover;
    vec3 n=FRONT_FACING?local_normal:-local_normal;
    float sky=.26+.74*baked.x;
    float energy=(.16+.68*max(.0,n.y)+.24*max(.0,dot(n.xz,-p.xz/max(length(p.xz),1.))))*(.37+.63*baked.y);
    float bowl=1.-smoothstep(6.,38.,d);
    float fill=kind==8?.12:(kind==20?.09:(kind==7?1.06:.84));
    emissive+=c*flood*fill*(pool*energy*(.35+.65*bowl)+vec3(.064,.052,.044));
    if(kind==3||kind==5){
        sky*=.37+.49*bowl;
        emissive*=.33+.53*bowl;
    }
    if(kind==7)sky*=.54+.46*bowl;
    if(kind==20&&a.z<85.)sky*=.31;
    if(kind==22||kind==21)sky*=.78;
    ALBEDO=c*sky;
    ROUGHNESS=clamp(roughness,.03,1.);
    METALLIC=metal;
    EMISSION=emissive;
    NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
