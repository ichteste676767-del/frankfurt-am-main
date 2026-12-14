shader_type spatial;
render_mode ambient_light_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://hbf/empfang_licht.gdshaderinc"

// CUSTOM0 holds material family, roughness, metallic and light output.
// All geometry shares station-local coordinates, even inside shop windows.
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform sampler2D print_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 dial;
uniform vec4 hands;
uniform float daylight = .6;
varying flat vec4 finish;
varying vec3 pigment;
varying vec3 hall;
varying vec3 camera_ray;
varying vec3 surface;
varying float contact;

void vertex() {
    hall=VERTEX;
    camera_ray=hall-(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
    pigment=pow(COLOR.rgb,vec3(2.2));
    contact=COLOR.a;
    surface=NORMAL;
    finish=CUSTOM0;
}

float hand_ink(vec2 p,vec2 axis,float size,float radius,float pixel) {
    vec2 d=vec2(dot(p,axis.yx*vec2(1.,-1.)),dot(p,axis));
    float edge=max(abs(d.x)-radius,max(-.15-d.y,d.y-size));
    return 1.-smoothstep(-pixel,pixel,edge);
}

void fragment() {
    vec3 n=normalize(surface);
    vec3 t=abs(n.y)<.82?normalize(vec3(n.z,0.,-n.x)):vec3(1.,0.,0.);
    vec3 b=cross(n,t);
    vec2 uv=vec2(dot(hall,t),dot(hall,b));
    float px=length(fwidth(uv));
    float detail=1.-smoothstep(.012,.076,px);
    vec4 chip=texture(patina,uv*.84);
    vec4 mineral=texture(patina,uv*vec2(.36,.19));
    float fine=chip.b-.5;
    float low=1.-smoothstep(.0,1.3,hall.y);
    float shop=smoothstep(9.8,13.4,abs(hall.z));
    float skylight=smoothstep(3.,11.,hall.y)*.65+.35;
    float sill=1.-smoothstep(.0,3.8,hall.x+56.);
    float near_door=smoothstep(-6.3,-.24,hall.x)*(1.-smoothstep(2.3,4.7,abs(mod(hall.z+4.535,9.07)-4.535)));
    float rough=finish.y;
    float metal=finish.z;
    float relief=.13;
    float energy=finish.w;
    vec3 base=pigment;
    vec3 glint=vec3(0.);
    int style=int(finish.x+.5);
    float occlusion=contact*(1.-.235*low);
    vec3 eye=normalize(camera_ray);
    vec3 ref=reflect(eye,n);
    float grazing=pow(1.-clamp(dot(n,-eye),0.,1.),4.);
    float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
    if(style==1 || style==8) {
        // Sandstone and polished porphyry. Chips grow along exposed edges
        // and a dark band follows the height of hands on the plinth.
        float broken=smoothstep(.55,.9,chip.a+fine*.34);
        float rim=(1.-smoothstep(.002,.065,edge))*detail;
        float seam=sin(uv.y*42.+mineral.a*13.+chip.a*3.);
        float marks=smoothstep(.64,.97,mineral.a+.37*fine)*(.12+low*.53);
        base*=.79+.41*mineral.a+.28*fine+.052*seam*detail;
        base*=1.-marks-rim*broken*.25;
        rough+=.13*broken+.13*fine;
        relief=.29;
        if(style==8) {
            float vein=1.-smoothstep(.006,.16,abs(mineral.a+fine*.45-.624));
            base*=.67+chip.a*.63;
            base+=vec3(.11,.087,.058)*vein*detail;
            rough=.225+.18*marks+.052*fine;
            relief=.049;
            glint=vec3(.16,.145,.12)*(.24+grazing)*smoothstep(.08,.72,ref.y);
        }
    } else if(style==2) {
        float wear=smoothstep(.64,.92,chip.a+.26*fine+.104*low);
        float corner=1.-smoothstep(.005,.086,edge);
        float tarnish=smoothstep(.52,.92,mineral.a+.15*fine);
        float polished=detail*corner*wear;
        base=mix(base,vec3(.61,.404,.173),polished*.47);
        base*=.938+.23*fine+.29*polished-.24*tarnish;
        rough+=.212*tarnish-.142*polished+.082*fine;
        relief=.068;
        // A broad strip of roof light crossing curved castings and brightwork.
        vec3 key=mix(vec3(.149,.079,.031),vec3(.66,.81,.94),smoothstep(.0,.54,ref.y));
        float highlight=pow(max(0.,dot(ref,normalize(vec3(.18,.93,.29)))),12.);
        float band=1.-smoothstep(.037,.169,abs(ref.y-.19));
        glint=base*(key*(.26+.54*daylight)+vec3(1.,.8,.51)*(highlight*1.35+band*.52)+grazing*.25);
    } else if(style==3) {
        float knots=texture(patina,uv*vec2(.13,2.4)).a;
        float rings=sin(uv.y*232.+mineral.a*18.+knots*4.);
        base*=.59+.47*knots+.346*mineral.a+.145*rings*detail+.153*fine;
        rough+=.081*fine;
        relief=.148;
    } else if(style==4) {
        energy*=1.24-.38*daylight;
        base*=.92+.19*mineral.a;
        relief=.028;
    } else if(style==5) {
        float cloud=(.58+.47*mineral.a+.21*fine);
        float dirt=smoothstep(.63,.98,chip.a+.12*fine);
        vec3 tint=mix(vec3(.19,.317,.536),vec3(1.09,1.21,1.34),daylight);
        float sunset=hall_dusk()*sun_local.w;
        float west=1.-smoothstep(-56.,-9.,hall.x);
        tint=mix(tint,vec3(1.54,.821,.334),sunset*(.24+.72*west));
        base*=tint*cloud*(1.-.29*dirt);
        energy*=.6+.7*daylight;
        rough+=.21*dirt;
        relief=.054;
    } else if(style==6 || style==11) {
        base=texture(print_atlas,UV).rgb;
        base*=.975+.08*fine+.051*mineral.a;
        relief=.013;
        if(style==11) {
            // Backlit enamel stays below the night bloom threshold so the
            // black hands do not disappear into the dial from across the hall.
            energy*=.356+.285*daylight;
            vec2 q=2.*(UV-dial.xy)/(dial.zw-dial.xy)-1.;
            float pixel=max(.002,.48*length(fwidth(q)));
            float ink=max(hand_ink(q,hands.xy,.55,.055,pixel),hand_ink(q,hands.zw,.831,.037,pixel));
            base=mix(base,vec3(.004,.008,.01),ink);
            base=mix(base,vec3(.58,.018,.01),1.-smoothstep(.065-pixel,.065+pixel,length(q)));
        }
    } else if(style==12) {
        vec4 crumbs=texture(patina,uv*9.39);
        float toasted=1.-smoothstep(.0,.73,n.y);
        base*=.75+.54*crumbs.a+.58*(crumbs.b-.5)+.22*fine;
        base=mix(base,vec3(.17,.048,.009),.39*toasted);
        float sugar=smoothstep(.78,.93,crumbs.a+.24*(crumbs.b-.5));
        base+=vec3(.28,.164,.081)*sugar;
        n=normalize(n+(t*(crumbs.r-.5)+b*(crumbs.g-.5))*.34*detail);
        rough=.6+.24*crumbs.a;
    } else if(style==10) {
        vec2 st=uv*vec2(3.9,8.);
        st.x+=floor(st.y)*.5;
        vec2 delta=abs(fract(st)-.5);
        vec2 line=smoothstep(vec2(.454),vec2(.49),delta);
        float grout=max(line.x,line.y)*detail;
        base=mix(base*(.81+.38*mineral.a),vec3(.34,.3,.23),grout);
        rough+=grout*.42;
        relief=.044;
    } else {
        base*=.91+.18*mineral.a+.142*fine;
    }
    n=normalize(n+(t*(chip.r-.5)+b*(chip.g-.5))*detail*relief);
    vec3 sky=vec3(.716,.848,1.)*(.111+.363*daylight)*(.61+.39*n.y);
    vec3 bounce=vec3(.202,.142,.08)*(.91-.38*n.y);
    float pool=1.-smoothstep(1.,5.,abs(mod(hall.x+2.7,9.58)-4.79));
    bounce*=.72+.34*pool+.55*shop;
    vec3 fill=sky*(.52+.48*skylight)+bounce;
    fill+=vec3(1.,.585,.269)*(.55*near_door+.332*sill)*(.27+.89*daylight);
    if(style!=5 && style!=4 && style!=6 && style!=11) {
        fill+=borrowed_light(hall,n);
    }
    ALBEDO=base*(style==11?.112:.69)*occlusion;
    METALLIC=metal;
    ROUGHNESS=clamp(rough,.092,.969);
    SPECULAR=style==11?.048:.43;
    EMISSION=base*(fill*occlusion*(1.-metal*.55)+energy)+glint*occlusion;
    AO=occlusion;
    AO_LIGHT_AFFECT=.52;
    NORMAL=normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*n);
}
