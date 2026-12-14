shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

// UV2 selects the material and, for the vibrating parts, the struck note.
// No scene colour copy, transparent sorting or screen-space refraction.
uniform sampler2D druck : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float lamps;
uniform float wet;
uniform float puls;
uniform vec4 low;
uniform vec4 middle;
uniform vec4 high;
uniform vec4 top;
varying vec3 world;
varying vec3 ort;
varying vec3 axis;
varying float hit;

void vertex(){
    int n = int(round(UV2.y));
    int kind = int(round(UV2.x));
    hit = .0;
    if(n >= 0 && n < 16){
        if(kind == 5){
            hit = puls*(.38+.086*float(n));
        }else if(n < 4){
            hit = low[n];
        }else if(n < 8){
            hit = middle[n-4];
        }else if(n < 12){
            hit = high[n-8];
        }else{
            hit = top[n-12];
        }
    }
    ort=VERTEX;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    axis=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment(){
    vec3 n=normalize(axis);
    vec3 norm=normalize(NORMAL);
    vec3 pigment=pow(max(COLOR.rgb,vec3(.001)), vec3(2.2));
    int kind=int(round(UV2.x));
    float shine=.0;
    float metal=.0;
    float spec=.47;
    float rough=COLOR.a;
    vec3 energy=vec3(0.);
    float contact=1.;
    float detail=1.-smoothstep(3.,16.,length(VERTEX));
    vec2 st=vec2(ort.x+ort.z*.59,ort.y+ort.z*.32);
    vec3 dust=texture(patina,st*3.).rgb-.5;
    float grain=dot(dust,vec3(.21,.14,.12));
    if(kind==1 || kind==8){
        // Brushed copper, seams and tarnished brass.
        float smear=texture(patina,st*vec2(3.2,17.)).r;
        pigment*=.90+.17*smear+grain;
        rough+=.18*dust.g+.098*(smear-.49);
        metal=kind==8?.61:.75;
        energy=pigment*(.04+lamps*.1);
        norm=normalize(norm+detail*vec3(dust.xy,.0)*.061);
    }else if(kind==2){
        float wood=texture(patina,vec2(st.x*.85,st.y*14.+dust.r*.03)).b;
        float bands=sin((st.y+wood*.0023)*263.+sin(st.x*30.)*.28);
        pigment*=.57+.77*wood+grain+.074*bands*detail;
        // Tight local contact under the arc of bottles and the guest keys.
        // Screen-space AO alone loses these thin interfaces at street range.
        if(n.y>.9 && abs(ort.y-.7305)<.004 && abs(ort.x)<.585){
            float x=clamp(round(ort.x/.099+.5)-.5,-4.5,4.5)*.099;
            float radius=length(ort.xz-vec2(x,.59-.48*x*x));
            contact=.38+.62*smoothstep(.031,.094,radius);
            pigment*=contact;
        }
        rough+=grain;
    }else if(kind==3 || kind==9 || kind==10){
        pigment=texture(druck,UV).rgb;
        if(kind==10) energy=pigment*(.29+1.23*lamps+.125*puls);
        if(kind==9){
            // Baked contact under the cases and frame, including shoe soles.
            float r=length((ort.xz-vec2(-.88,.11))*vec2(2.8,3.8));
            r=min(r,length((ort.xz-vec2(.89,.41))*vec2(2.93,3.53)));
            r=min(r,length((ort.xz-vec2(-.81,.72))*vec2(4.72,4.72)));
            r=min(r,length((ort.xz-vec2(.0,.55))*vec2(1.37,2.77)));
            r=min(r,length((ort.xz-vec2(.0,.02))*vec2(2.68,3.73)));
            contact=.38+.62*smoothstep(.04,1.3,r);
            pigment*=contact;
            rough=.91;
        }
    }else if(kind==4){
        // Bottle wall and meniscus, two narrow reflections from the long
        // shop fronts, denser colour below the liquid line.
        float edge=pow(1.-clamp(abs(dot(norm,VIEW)),.0,1.),2.);
        float id=round(UV2.y);
        float fill=id<9.5?.904-id*.013:.59-.008*(id-10.);
        // The struck glass shivers and the surface settles under gravity.
        float oscillation=sin(7.7*log(max(.0001,hit))+.42*UV.y);
        fill+=sqrt(max(.0,hit))*.006*oscillation;
        float water=1.-smoothstep(fill-.002,fill+.002,ort.y);
        float band=1.-smoothstep(.0,.0045+fwidth(ort.y),abs(ort.y-fill));
        float bar=pow(clamp(1.-abs(norm.x-.44),.0,1.),19.);
        float strip=pow(clamp(1.-abs(norm.x+.66),.0,1.),23.);
        vec3 bright=mix(pigment,vec3(.87,.968,1.),.29*edge);
        pigment=bright*(.88-.36*water)+vec3(.061)*band;
        energy=bright*(.22+.12*water+.56*band+hit*(2.45+water));
        energy+=vec3(.95,.88,.71)*(bar*.42+strip*.32+edge*.32);
        rough=.118+grain*.16;
        spec=.78;
        metal=.31;
    }else if(kind==5 || kind==6){
        shine=(kind==5?1.13: .35)+lamps*1.67+hit*4.3;
    }else if(kind==7){
        // Fine nap on the felt cap and wound mallet heads.
        vec3 fibre=texture(patina,(ort.xy+ort.z*vec2(.34,.71))*15.).rgb-.5;
        float rim=1.-max(.0,dot(VIEW,norm));
        pigment*=1.+grain*.51+fibre.g*.21;
        norm=normalize(norm+fibre*.12*detail);
        RIM=.21+rim*.09;
        RIM_TINT=.72;
        rough=.79;
    }else if(kind==11){
        vec2 cord=cos(st*vec2(719.,492.));
        pigment*=.71+.21*(cord.x+cord.y)*detail+grain;
        metal=.39;
    }else{
        pigment*=1.+grain*.52;
        rough+=.074*dust.g;
    }
    vec4 field=ffm_field(world+n*.32);
    AO=ffm_light(field,n)*contact;
    AO_LIGHT_AFFECT=.63;
    IRRADIANCE=ffm_irradiance(world+n*.42,n);
    ALBEDO=pigment*(1.-wet*.12);
    EMISSION=energy+pigment*shine;
    SPECULAR=spec;
    METALLIC=metal;
    ROUGHNESS=clamp(rough*(1.-wet*.24),.065,1.);
    NORMAL=norm;
}
