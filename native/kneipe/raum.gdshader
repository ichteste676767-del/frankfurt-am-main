shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
varying vec4 coating;
varying vec4 light_chart;
#include "res://kneipe/spiegel.gdshaderinc"

uniform sampler2D ink : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D baked : filter_linear,repeat_disable;
uniform sampler2D parquet : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D walnut : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D veins : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D brick : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mortar : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D nap : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D wear : filter_linear_mipmap,repeat_enable;
uniform float beat=.0;
uniform float song=.0;

vec3 relief_normal(vec3 n,vec2 coord,vec2 slope,vec3 dp,vec3 dq){
    // Cotangent frame for the dominant local plane, including turned trim.
    vec3 x=cross(dq,n),y=cross(n,dp);
    vec2 u=dFdx(coord),v=dFdy(coord);
    vec3 t=x*u.x+y*v.x,b=x*u.y+y*v.y;
    float norm=inversesqrt(max(1.e-16,max(dot(t,t),dot(b,b))));
    return normalize(n+(t*slope.x-b*slope.y)*norm);
}

void fragment(){
    vec3 p=room_point;
    vec3 n=normalize(room_normal);
    vec3 dominant=abs(n);
    vec2 projected=dominant.y>.57?p.xz:(dominant.x>dominant.z?p.zy:p.xy);
    vec2 coord=projected;
    vec3 paint=pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec2 bump=vec2(.0);
    float fres=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    float finish=coating.x;
    float gloss=coating.y;
    float intensity=coating.z;
    int style=int(coating.w+.5);
    float inside=1.-smoothstep(-.19,.084,p.z);
    vec3 accent=vec3(.0);
    vec3 abrasion=texture(wear,projected*vec2(.52,.56)+vec2(.34,.217)).rgb;
    float prints=clamp(1.15*(abrasion.r-.2)+.64*(abrasion.g-.27),-.22,.68);
    if(style==1){
        paint*=texture(ink,UV).rgb;
        paint*=.978-.094*prints;
        if(intensity>.7){
            intensity*=.84+.16*inside;
        }
    }else if(style==2){
        coord=vec2(p.z,p.x)*.381;
        vec3 timber=texture(parquet,coord).rgb;
        paint*=timber*vec3(2.82,3.22,3.15);
        bump=(texture(grain,coord).xy*2.-1.)*.37;
        // A damp trail fades out a few paces past the threshold.
        float track=rain*(1.-smoothstep(.0,2.1,abs(p.x)))*smoothstep(-5.1,-.38,p.z);
        float worn=1.-smoothstep(.0,2.73,abs(p.x+.44*sin(p.z*1.4)));
        finish=clamp(.513-2.26*timber.r-.177*track-.051*worn+.215*prints,.116,.677);
        paint*=1.-.21*track+.148*worn+.282*prints;
        bump+=vec2(abrasion.b-.48,abrasion.r-.27)*.064;
    }else if(style==3){
        coord=projected*vec2(.677,.861);
        vec3 wood=texture(walnut,coord).rgb;
        paint*=wood*vec3(4.46,8.35,12.41);
        bump=(texture(veins,coord).xy*2.-1.)*.219;
        finish+=.03-.58*wood.r+.211*prints;
        paint*=1.-.271*prints;
        vec3 rim=abs(n);
        if(rim.y>.77)paint+=vec3(.06,.029,.008)*max(.0,prints);
    }else if(style==4){
        coord=projected*vec2(.512,-.512);
        vec3 clinker=texture(brick,coord).rgb;
        paint*=clinker*vec3(1.23,1.35,1.49);
        paint*=.762+.238*smoothstep(.854,1.562,p.y);
        bump=(texture(mortar,coord).xy*2.-1.)*.759;
    }else if(style==5){
        coord=projected*1.86;
        vec2 plush=texture(nap,coord).xy*2.-1.;
        bump=plush*.289+vec2(abrasion.b-.48,abrasion.r-.27)*.17;
        paint*=.81+plush.x*.14+prints*.143;
        finish+=.134*prints;
        accent+=fres*(paint*.228+vec3(.019,.007,.004));
    }else if(style==6){
        accent+=paint*(.041+.26*fres);
    }else if(style==7||style==8||style==9){
        coord=projected*vec2(1.47,1.81);
        vec2 patina=texture(veins,coord).xy*2.-1.;
        finish+=patina.y*.138+prints*.294;
        paint*=.95+patina.x*.085-prints*.3;
        bump=patina*(style==9?.227:.061);
    }else if(style==12){
        paint=mix(paint,vec3(.026,.62,.44),.43+.4*sin(p.y*4.77+beat));
        intensity*=.84+.5*song;
    }else if(style==14){
        float cs=cos(beat),sn=sin(beat);
        vec2 groove=mat2(vec2(cs,sn),vec2(-sn,cs))*(UV-.5)+.5;
        paint*=texture(ink,(vec2(3.,2371.)+groove*506.)/vec2(2048.,3072.)).rgb;
    }
    NORMAL=relief_normal(normalize(NORMAL),coord,bump,dx,dy);
    vec4 gi=light_chart;
    if(gi.a<-.5){
        vec4 stored=texture(baked,gi.xy);
        gi=stored*stored*vec4(4.,4.,4.,1.);
    }
    vec3 local_light=gi.rgb*vec3(.817,.867,.943)+vec3(.47,.617,.91)*gi.a*(.142+1.184*daylight);
    // Retain directional shadows and the street's weather on the frontage.
    // Inside, the sky contributes only through the survey opening.
    vec3 bounced=local_light+vec3(.021,.022,.028);
    IRRADIANCE=vec4(bounced,inside);
    vec3 reflection=gleis_gloss(p,n,finish);
    RADIANCE=vec4(reflection*1.186,inside);
    float wet=rain*(1.-inside);
    ALBEDO=paint*(1.-wet*.113);
    METALLIC=gloss;
    SPECULAR=style==6?.59:.376;
    ROUGHNESS=clamp(finish*(1.-.28*wet),.068,.94);
    EMISSION=paint*intensity+accent+paint*gi.rgb*.19*(1.-inside);
}
