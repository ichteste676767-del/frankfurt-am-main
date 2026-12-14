shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

// CUSTOM0 = roughness, metallic, surface family, light output.
// The per-vertex alpha is local occlusion, including recessed stall fronts.
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform float lamps;
uniform float wetness;
uniform float daylight = 1.;
uniform vec4 dial;
uniform vec4 hands;
varying flat vec4 finish;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 pigment;
varying float contact;

void vertex(){
    finish=CUSTOM0;
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    pigment=pow(COLOR.rgb,vec3(2.2));
    contact=COLOR.a;
    // Flex only free tips. Keep the stalk and planter absolutely still.
    if(CUSTOM0.z==7.){
        float wind=sin(TIME*1.35+world_p.x*1.83+world_p.z*.65);
        VERTEX.x+=(.016+.011*wetness)*wind*wind*UV.y;
        VERTEX.z+=.013*wind*UV.y;
    }
}

float needle(vec2 p,vec2 dir,float span,float half_w,float px){
    vec2 d=vec2(dot(p,vec2(dir.y,-dir.x)),dot(p,dir));
    float edge=max(abs(d.x)-half_w,max(-.14-d.y,d.y-span));
    return 1.-smoothstep(-px,px,edge);
}

void fragment(){
    vec3 n=normalize(world_n)*(FRONT_FACING?1.:-1.);
    vec3 r=abs(n.y)<.8?normalize(vec3(n.z,0.,-n.x)):vec3(.894427,.0,-.447214);
    vec3 u=cross(n,r);
    vec2 p=vec2(dot(world_p,r),dot(world_p,u));
    float px=max(.00001,max(length(dFdx(p)),length(dFdy(p))));
    float close=1.-smoothstep(.016,.09,px);
    vec4 chip=texture(patina,p*.91);
    vec4 drip=texture(patina,p*vec2(.52,.213));
    float grain=chip.b-.5;
    float low=1.-smoothstep(.04,.52,world_p.y);
    float wet=wetness*(.53+.47*abs(n.y));
    vec3 base=pigment;
    float rough=finish.x;
    float metal=finish.y;
    float ao=contact*(1.-low*.16);
    int kind=int(finish.z+.5);
    float power=finish.w*(.115+1.49*lamps);
    float relief=.094;
    vec3 sheen=vec3(0.);
    if(kind==5||kind==6||kind==10){
        base=texture(signs,UV).rgb;
        base*=.98+.071*grain-.079*smoothstep(.64,.94,drip.a);
        rough=kind==6?.45:.61;
        relief=.015;
        if(kind==6){
            vec2 q=2.*(UV-dial.xy)/(dial.zw-dial.xy)-1.;
            float aa=max(.002,.56*length(fwidth(q)));
            float hand=max(needle(q,hands.xy,.55,.051,aa),needle(q,hands.zw,.826,.034,aa));
            base=mix(base,vec3(.009,.015,.017),hand);
            base=mix(base,vec3(.64,.037,.018),1.-smoothstep(.072-aa,.072+aa,length(q)));
        }
        if(kind==10){
            float fade=smoothstep(.0,.08,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
            base*=.96+.04*fade;
            power=finish.w*(.47+1.18*lamps);
        }
    }else if(kind==1||kind==2){
        vec2 rim=min(UV,vec2(1.)-UV);
        float edge=(1.-smoothstep(.002,.091,min(rim.x,rim.y)))*close;
        float wear=smoothstep(.693,.943,chip.a+.22*low+.24*grain)*edge;
        float stain=smoothstep(.59,.98,drip.a)*(.42+.51*low);
        base=mix(base,vec3(.244,.182,.123),wear*.61);
        base*=.96+.16*grain-.21*stain;
        rough+=.18*wear+.09*stain;
        ao*=1.-.21*stain;
        relief=.046;
    }else if(kind==3){
        float weave=sin(435.*p.x)*sin(435.*p.y)*(1.-smoothstep(.002,.009,px));
        base*=.82+.153*grain+.076*weave+.18*drip.a;
        BACKLIGHT=base*.39;
    }else if(kind==4){
        vec2 pl=abs(n.y)>.8?p.yx:p;
        float fibre=sin(pl.y*192.+chip.a*8.)*(1.-smoothstep(.004,.023,px));
        base*=.688+.456*drip.a+.234*grain+.114*fibre;
        relief=.14;
    }else if(kind==7){
        base*=.84+.25*chip.a;
        BACKLIGHT=base*.51;
        relief=.034;
    }else if(kind==8){
        base*=.798+.38*chip.a+.34*grain-.19*low*drip.a;
        rough+=.14*grain;
        relief=.39;
    }else if(kind==12||kind==13||kind==15){
        // The narrow inset is built of long granite sets and a slotted
        // cast drain. UV.x counts individual stone joints or iron slots.
        vec2 q=abs(fract(UV+.5)-.5);
        vec2 fw=max(fwidth(UV),vec2(.0001));
        vec2 visible=1.-smoothstep(vec2(.135),vec2(.89),fw);
        float edge=min(UV.y,1.-UV.y);
        float seam=(1.-smoothstep(.002,.018+fw.x*.52,q.x))*visible.x;
        float border=1.-smoothstep(.0,.049+fw.y*.33,edge);
        float seed=fract(sin(floor(UV.x)*17.118+2.6)*73.7);
        vec4 grit=texture(patina,p*3.4);
        float dirt=smoothstep(.53,1.04,chip.a+.27*drip.a+.12*(grit.a-.5));
        base*=.908+.31*(seed-.5)*visible.x+.43*grain+.15*drip.a+.54*(grit.b-.5);
        n=normalize(n+close*(r*(grit.r-.5)+u*(grit.g-.5))*.37);
        ao*=1.-.33*border-.36*seam;
        base*=1.-.33*border-.36*seam-.133*dirt;
        rough+=.126*grain-.14*dirt;
        relief=.38;
        if(kind==12){
            float slot=(1.-smoothstep(.12,.22+.38*fw.x,q.x))*visible.x;
            slot*=smoothstep(.07,.174,edge);
            base*=1.-.86*slot;
            ao*=.834-.57*slot;
            metal*=1.-.78*slot;
            relief=.119;
        }
        if(kind==15){
            // Six buttons across a 23 cm tile, 31 rows along its length.
            vec2 grid=UV*vec2(1.,31.);
            vec2 stud=fract(grid)-.5;
            float size=max(fwidth(grid.x),fwidth(grid.y));
            float dome=(1.-smoothstep(.176,.324+.4*size,length(stud)))*(1.-smoothstep(.24,.91,size));
            base*=.88+.375*dome;
            n=normalize(n+vec3(stud.x*.94,0.,-stud.y)*dome);
        }
    }else if(kind==14){
        vec2 step_uv=1./vec2(textureSize(signs,0));
        float a=texture(signs,UV).r;
        vec2 bump=vec2(a-texture(signs,UV+vec2(step_uv.x,0.)).r,a-texture(signs,UV+vec2(0.,step_uv.y)).r);
        n=normalize(n+vec3(bump.x,0.,bump.y)*1.58*close);
        base=vec3(.063,.056,.052)*(.718+3.06*a+.47*grain);
        rough=.67-.49*a;
        metal=.49;
        ao*=.77+.47*a;
        relief=.14;
    }else if(kind==11){
        vec3 ray=reflect(normalize(world_p-CAMERA_POSITION_WORLD),n);
        sheen=vec3(.093,.154,.196)*smoothstep(.0,.48,ray.y)*daylight;
        relief=.015;
    }else{
        base*=.96+.189*grain-.104*low*drip.a;
    }
    n=normalize(n+(r*(chip.r-.5)+u*(chip.g-.5))*relief*close*(1.-.63*wet));
    vec3 probe=world_p+n*.28;
    ALBEDO=max(vec3(.0),base)*(.635+.365*contact)*(1.-wet*(.223-.174*metal));
    METALLIC=metal;
    ROUGHNESS=clamp(rough*(1.-.36*wet)+.039*grain,.089,.959);
    SPECULAR=.43;
    EMISSION=base*power+sheen;
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    AO=ao*ffm_light(ffm_field(probe),n);
    AO_LIGHT_AFFECT=.38;
    IRRADIANCE=ffm_irradiance(probe,n);
}
