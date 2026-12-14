shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://fx/lichtraum.gdshaderinc"

// The architectural scans are shared with the other monuments. COLOR.rgb
// is sRGB modulated by baked visibility, COLOR.a holds the material number.
uniform sampler2D plaster_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D boards : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D weathering : filter_linear_mipmap_anisotropic;
uniform float lamps = 0.;
uniform float wet = 0.;
uniform vec2 hands = vec2(0.);
varying flat int surface;
varying vec3 wpos;
varying vec3 wn;
varying vec3 local;
varying float spill;

float hash2(vec2 p) {
    vec3 q = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash2(i),hash2(i+vec2(1.,0.)),f.x),
               mix(hash2(i+vec2(0.,1.)),hash2(i+vec2(1.)),f.x),f.y);
}

// Facade floodlights. The falloff broadens towards the eaves. Real lights
// under the entrance cornices also reach nearby players and paving.
float wash(vec3 p,vec3 n) {
    vec2 v=p.xz-vec2(21.705,-4.978);
    bool tower=abs(v.x)<4.87 && (v.y<4.227 || p.y>16.) && v.y<5.;
    float lateral=abs(n.x)>.7?p.z-2.41:p.x-3.52;
    float d=abs(fract(lateral/5.79+.5)-.5)*5.79;
    float reach=.68+.197*p.y;
    float beam=exp(-d*d/(reach*reach));
    float stone=(.136+.593*beam)*smoothstep(.15,2.4,p.y)*(1.-smoothstep(10.,16.6,p.y));
    if(tower){
        float axis=abs(n.x)>.7?v.y:v.x;
        float edge=abs(abs(axis)-3.36);
        float fan=exp(-edge*edge/(1.59+.157*p.y));
        stone=(.162+.424*fan)*smoothstep(.2,3.54,p.y);
        stone+=.37*exp(-.027*(p.y-31.)*(p.y-31.));
        stone*=1.-smoothstep(40.,48.,p.y);
    }
    return stone*mix(.73,1.,1.-abs(n.y));
}
void vertex() {
    surface=int(COLOR.a*255.+.5);
    if(surface==11 || surface==12){
        vec2 axis=VERTEX.xz-vec2(21.705,-4.978);
        vec3 right=abs(axis.x)>abs(axis.y)?vec3(0.,0.,-sign(axis.x)):vec3(sign(axis.y),0.,0.);
        float a=surface==11?hands.x:hands.y;
        mat2 spin=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)));
        vec2 delta=vec2(dot(vec3(axis.x,0.,axis.y),right),VERTEX.y-31.13);
        vec2 shift=spin*delta-delta;
        VERTEX+=shift.x*right+vec3(0.,shift.y,0.);
        vec2 h=vec2(dot(NORMAL,right),NORMAL.y);
        vec2 k=spin*h-h;
        NORMAL+=k.x*right+vec3(0.,k.y,0.);
    }
    local=VERTEX;
    wpos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=MODEL_NORMAL_MATRIX*NORMAL;
    spill=wash(VERTEX,NORMAL);
}
void fragment() {
    vec3 c=pow(max(COLOR.rgb,vec3(.0001)),vec3(2.2));
    vec3 n=normalize(wn);
    vec3 T=abs(n.y)<.999?normalize(cross(vec3(0.,1.,0.),n)):vec3(.889293,0.,-.457338);
    vec3 B=cross(n,T);
    vec2 bump=vec2(0.);
    float r=.814,metal=.0,spec=.35;
    float close=1.-smoothstep(21.,77.,length(VERTEX));
    float moisture=wet*mix(.51,1.,smoothstep(.0,.8,n.y));
    vec3 glow=vec3(0.);
    int part=surface;
    vec2 uv=UV;
    if(part<=3 || part==13) {
        float grit=noise2(uv*.847);
        float detail=noise2(uv*vec2(3.12,.622));
        float old=noise2(uv*vec2(6.875,.764)+detail*.83);
        float ground=1.-smoothstep(.02,.83+detail*.517,wpos.y);
        // Scan channels are flaked lime, pore cavities and fine aggregate.
        // Splash dirt starts above the stone plinth. Rain streaks darken
        // inside corners and the lower ends of the window reveals.
        vec3 wear=texture(weathering,uv*.473+vec2(.219,.037)).rgb;
        float splash=1.-smoothstep(.657,1.049+.919*detail+.32*grit,wpos.y+.204*wear.r);
        float pore=clamp(wear.g+.73*wear.r,.0,1.);
        if(part==0){
            vec3 run=texture(weathering,uv*vec2(.829,.102)+vec2(.231,.11)*grit).rgb;
            float corner=1.-smoothstep(.731,.947,COLOR.r);
            float streak=smoothstep(.34,.869,run.r+.19*old);
            float stain=(.081+.204*corner+.332*splash)*(.337+wear.r+.333*pore);
            float splash_edge=smoothstep(.629,.831,pore+.116*detail)*splash;
            float grime=stain+.109*streak+.176*splash_edge+.061*(.5-wear.b);
            c*=vec3(1.,.945,.873);
            c*=1.-min(.642,grime)*vec3(.923,.966,.998);
            c=mix(c,vec3(.259,.211,.134),(.102*corner+.116*splash)*pore);

            vec2 st=uv*.385;
            vec3 scan=texture(plaster_map,st).rgb;
            float lime=dot(scan,vec3(.32,.54,.14));
            c*=.257+.942*lime;
            c*=1.047-.094*grit-.131*smoothstep(.563,.953,old)*(.4+.6*close);
            bump=(texture(plaster_n,st).rg*2.-1.)*.716;
            bump+=vec2(wear.b-.5,wear.g-.286)*(.083+.118*splash)*close;
            r=.87;
        }else if(part==3){
            // Tiles are metrically sized on each hip, including the vertical
            // facets of the two slate-covered caps above the octagon.
            vec2 st=uv*vec2(.244,.331);
            vec3 scan=texture(slate_map,st).rgb;
            c*=.262+dot(scan,vec3(.893,1.31,.45));
            c*=.89+.209*grit;
            bump=(texture(slate_n,st).rg*2.-1.)*.644;
            r=.623+.129*detail;
            metal=.055;
        }else{
            vec2 st=uv*(part==2?.635:.424);
            float fleck=dot(texture(stone_map,st).rgb,vec3(.317,.521,.162));
            c*=.553+.702*fleck;
            c*=1.048-.067*grit-.121*smoothstep(.509,.99,old);
            bump=(texture(stone_n,st).rg*2.-1.)*.468;
            if(part==13){
                vec2 block=uv*vec2(1.14,2.31);
                block.x+=.5*mod(floor(block.y),2.);
                vec2 line=min(fract(block),1.-fract(block));
                float joint=1.-smoothstep(.002,.021,min(line.x,line.y));
                c*=.887+.163*hash2(floor(block));
                c=mix(c,vec3(.562,.362,.298),joint*.643);
            }
            float splash_mark=splash*(.108+.223*wear.r+.137*old);
            c*=1.-splash_mark+.25*(wear.b-.5)-.095*pore;
            c*=vec3(1.016,.972,.933);
            bump+=vec2(wear.b-.5,wear.g-.29)*.158*close;
            r=part==2?.758:.837;
        }
        c*=1.-ground*(.203+.211*old);
        r+=.089*(grit-.5);
    }else if(part==7){
        // Fine lead came, differently tinted sheets and gently uneven glass.
        // Leave the actual sky and surrounding façades to native reflections.
        vec2 pane=uv*vec2(6.84,5.63);
        vec2 tile=floor(pane);
        float k=hash2(tile);
        vec2 line=min(fract(pane),1.-fract(pane));
        vec2 aa=max(vec2(.003),.46*fwidth(pane));
        vec2 edge=smoothstep(vec2(.021)-aa,vec2(.024)+aa,line);
        float visible=1.-smoothstep(.139,.677,max(aa.x,aa.y));
        float came=(1.-edge.x*edge.y)*visible;
        float swirl=noise2(uv*vec2(1.235,.604)+.56);
        vec3 tint=mix(vec3(.498,.704,.805),vec3(.86,.442,.244),swirl);
        c=mix(c*(.58+.46*k),vec3(.018,.014,.017),came);
        r=.126+.061*k+.376*came;
        spec=.716;
        metal=.106+.149*came;
        bump=vec2(k-.5,hash2(tile+3.546)-.5)*.021*visible;
        bump.x+=(swirl-.5)*.017;
        float interior=(.131+.583*noise2(uv*.527))*(.609+.254*k);
        float viewAngle=abs(dot(normalize(CAMERA_POSITION_WORLD-wpos),n));
        glow=tint*vec3(1.,.633,.391)*interior*(.022+lamps*1.377)*(1.-came*.975)*smoothstep(.05,.81,viewAngle);
    }else if(part==8){
        float grain=noise2(uv*vec2(46.,2.7)+noise2(uv*3.1));
        float fiber=noise2(uv*vec2(219.,5.73)+grain*3.);
        c*=.706+.355*grain+.292*fiber;
        r=.492+.147*grain;
        bump.x=(fiber-.5)*.079;
    }else if(part==9){
        glow=c*(.053+lamps*2.83);
        r=.182;
    }else if(part==4 || part==6){
        float age=noise2(uv*3.16);
        c*=.796+.317*age;
        if(part==4)c=mix(c,vec3(.076,.124,.103),smoothstep(.716,.955,age)*.467);
        r=.38+.226*age;
        metal=part==4?.698:.582;
    }else if(part==15){
        c*=texture(boards,uv).rgb;
        r=.181;
        spec=.56;
        glow=lamps*c*.239;
    }else if(part==10){
        r=.519;
        metal=.103;
    }else if(part==5 || part==11 || part==12){
        r=.29;metal=.72;
        glow=c*lamps*(local.y>30.?1.187:.098);
    }
    vec4 sky=ffm_field(wpos+n*.947);
    AO=ffm_light(sky,n);
    IRRADIANCE=ffm_irradiance(wpos+n*1.04,n);
    AO_LIGHT_AFFECT=.19;
    if(part!=7 && part!=9)glow+=lamps*spill*c*vec3(1.,.612,.297);
    ALBEDO=max(vec3(.001),c*(1.-.185*moisture));
    ROUGHNESS=clamp(r*(1.-.32*moisture),.061,.958);
    METALLIC=metal;
    SPECULAR=spec;
    EMISSION=glow;
    NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+T*bump.x+B*bump.y));
}
