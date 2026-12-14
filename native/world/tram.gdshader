shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
#include "res://world/tram_bewegung.gdshaderinc"

uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D riders : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cabin_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform float ride_time = .0;
uniform float swing = .0;
uniform bool departed = false;
uniform bool returning = false;
uniform bool requested = false;
instance uniform bool driver_only : instance_index(1) = false;
instance uniform float swing_axis : instance_index(2) = 1.;
varying flat vec3 finish;
varying vec3 local;
varying vec3 tint;
varying float occlusion;

void vertex(){
    local=VERTEX;
    if(CUSTOM0.z==17.){
        float shift=.5+.5*sin(6.283*COLOR.a+ride_time*(.74+.65*COLOR.a));
        VERTEX+=CUSTOM0.xyw*shift;
        if(driver_only && local.z<2.64)VERTEX=vec3(0.);
        finish=vec3(.76,.0,17.);
        occlusion=.92;
    }else{
        running_gear(VERTEX,NORMAL,CUSTOM0.w);
        if(abs(abs(local.x)-.609)<.022 && local.y>1.92 && local.y<2.209){
            // End section B faces the other way.
            vec2 pivot=vec2(2.219,local.z);
            vec2 d=VERTEX.yz-pivot;
            VERTEX.yz=pivot+turn(swing*swing_axis)*d;
            NORMAL.yz=turn(swing*swing_axis)*NORMAL.yz;
        }
        finish=CUSTOM0.xyz;
        occlusion=COLOR.a;
    }
    tint=pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
    if(service.w<1. && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))))>service.w)discard;
    if(!FRONT_FACING)NORMAL=-NORMAL;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 base=tint;
    float rough=finish.x;
    float metal=finish.y;
    float night=weather.x;
    float wet=weather.y;
    float shade=occlusion;
    float cabin=0.;
    vec3 glow=vec3(0.);
    int slot=int(finish.z+.5);
    float road=1.-smoothstep(.08,.81,local.y);
    float range=length(VERTEX);
    if(slot==1){
        // Tinted clearcoat, longitudinal wash marks and dried splash-back
        // stay attached to the car when it turns. Neutral grazing highlights.
        vec2 meter=vec2(local.z+local.x,local.y+.054*local.z);
        vec4 dirt=texture(grime,meter*vec2(.803,.281));
        vec4 film=texture(grime,meter*vec2(3.41,1.56));
        float splash=road*(.16+.43*dirt.a+.31*film.b);
        float wear=smoothstep(.65,.97,dirt.a+.27*film.b)*road;
        float flicker=1.-smoothstep(.56,2.,length(fwidth(meter*88.)));
        float speckle=(film.g-.5)*flicker;
        float glancing=1.-abs(dot(NORMAL,VIEW));
        base*=.89+.157*glancing+.09*(dirt.b-.5)+.046*speckle;
        base=mix(base,vec3(.112,.089,.073),.28*splash+.10*wear);
        rough+=.18*splash+.027*speckle-.102*wet;
        shade*=1.-.33*road;
        CLEARCOAT=.71+.24*wet;
        CLEARCOAT_ROUGHNESS=.14+.26*splash-.075*wet;
    }else if(slot==2 || slot==10 || slot==17){
        if(slot==17){
            vec4 skin=texture(riders,UV);
            if(skin.a<.42)discard;
            base*=skin.rgb;
        }else{
            // Inside the car, warm fluorescent coves sit above cool, worn
            // flooring. Keep both textures attached to the sprung section.
            vec2 plane=vec2(local.z+local.x*.621,local.y+local.x*.74);
            vec4 fleck=texture(grime,plane*vec2(.744,1.317));
            vec4 grain=texture(grime,plane*vec2(4.21,6.12));
            float scale=1.-smoothstep(3.,9.,range);
            float low=1.-smoothstep(.39,1.89,local.y);
            float wear=(fleck.g-.5)*.094+(grain.g-.5)*.122;
            base*=1.+wear*(.55+.45*scale);
            rough+=.6*wear;
            shade*=.98-.26*low;
            if(slot==10){
                vec2 print_m=vec2(local.x*41.,(local.y+local.z)*37.);
                print_m.x+=.38*print_m.y;
                float tile=step(.59,fract((print_m.x+print_m.y)*.15));
                float yarn=1.-smoothstep(.24,.79,length(fwidth(print_m)));
                vec2 q=fract(print_m)-.5;
                float stitch=1.-smoothstep(.112,.312,length(q*vec2(.86,1.61)));
                base=mix(base,mix(vec3(.108,.32,.38),vec3(.73,.38,.14),tile),stitch*.56*scale*yarn);
            }
        }
        shade*=.78;
        float cove=smoothstep(.57,2.34,local.y);
        cabin=(.071+.363*night)*(.57+.60*cove);
        base*=.84;
    }else if(slot==3){
        glow=base*(.58+1.41*night);
    }else if(slot==6){
        glow=vec3(1.,.945,.799)*(.99+service.x*4.);
    }else if(slot==7){
        glow=vec3(1.,.014,.003)*(.62+night*.49+service.y*2.35);
    }else if(slot==8){
        glow=base*(.047+.29*night);
    }else if(slot==9){
        glow=vec3(.37,1.,.038)*(.075+1.02*smoothstep(.01,.24,travel.x));
    }else if(slot==11){
        shade*=.70;
        rough-=wet*.18;
    }else if(slot>=12 && slot<=15){
        vec3 print_color=texture(signs,UV).rgb;
        if(!FRONT_FACING && slot==12 && UV.x>1212./1536. && UV.y<158./1024.){
            // The door has a matching sticker on its interior face.
            print_color=texture(signs,vec2((1212.+1516.)/1536.-UV.x,UV.y)).rgb;
        }
        if(slot==14){
            // Masked ink directly on turquoise paint, no backing rectangle.
            if(print_color.r<.37)discard;
            base=vec3(.84,.898,.825);
        }else{
            base=print_color;
            if(slot==13)glow=base*(2.88-1.42*night);
            if(slot==15)glow=base*(.49+.43*night);
        }
    }else if(slot==16){
        glow=vec3(1.,.283,.009)*service.z*3.48;
    }else if(slot==18 || slot==19){
        // The next stop tiles are adjacent in the same mipmapped sheet.
        vec2 delta=slot==18?vec2(0.,164./1024.):vec2(436./1536.,0.);
        base=texture(signs,UV+(departed?delta:vec2(0.))).rgb;
        glow=base*(slot==18?.49+.43*night:2.88-1.42*night);
    }else if(slot>=20 && slot<=23){
        vec2 st=UV;
        if(slot==22 && departed!=returning)st.y+=144./1024.;
        base=texture(cabin_print,st).rgb;
        if(slot==23){
            base*=requested?1.:.118;
            glow=base*(requested?2.36:.05);
        }else{
            glow=base*(slot==22?1.19:(slot==21?.57:.135));
        }
    }else{
        rough-=wet*(.031+.105*max(.0,n.y));
    }
    vec3 probe=p+n*.17;
    ALBEDO=base;
    METALLIC=metal;
    ROUGHNESS=clamp(rough,.092,.969);
    SPECULAR=.49;
    AO=shade*ffm_light(ffm_field(probe),n);
    AO_LIGHT_AFFECT=.29;
    EMISSION=glow+base*vec3(1.,.865,.68)*cabin;
    IRRADIANCE=ffm_irradiance(probe,n);
}
