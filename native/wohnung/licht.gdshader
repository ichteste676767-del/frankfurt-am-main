shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://wohnung/spiegel.gdshaderinc"
uniform sampler2D baked : filter_linear,repeat_disable;
uniform sampler2D anstrich : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D parquet : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D walnut : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D veins : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D nap : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D wear : filter_linear_mipmap,repeat_enable;
uniform sampler2D stone : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float running=.0;
uniform float air=.0;
uniform vec3 sun_axis=vec3(.0,1.,.0);
uniform vec3 sun_tint=vec3(1.);
vec3 detail(vec3 n,vec2 coord,vec2 slope,vec3 dx,vec3 dy){
    vec3 a=cross(dy,n),b=cross(n,dx);
    vec2 u=dFdx(coord),v=dFdy(coord);
    vec3 t=a*u.x+b*v.x,s=a*u.y+b*v.y;
    return normalize(n+(t*slope.x-s*slope.y)*inversesqrt(max(1.e-13,max(dot(t,t),dot(s,s)))));
}
float hash(vec2 p){
    vec3 t=fract(vec3(p.xyx)*vec3(.1473,.1231,.1831));
    t+=dot(t,t.zxy+29.7);
    return fract((t.x+t.y)*t.z);
}
float noise(vec2 p){
    vec2 q=floor(p),u=fract(p);
    u=u*u*(3.-2.*u);
    return mix(mix(hash(q),hash(q+vec2(1.,0.)),u.x),mix(hash(q+vec2(0.,1.)),hash(q+1.),u.x),u.y);
}
// Trace the low Frankfurt sun to the glass cylinder. Its position follows
// the game clock. A sloping falloff at the header and the mullion shadows
// prevent arbitrary shafts of sunlight in the lift or the windowless bath.
float window_sun(vec3 n){
    vec2 d=sun_axis.xz;
    float a=dot(d,d);
    float b=dot(point.xz,d);
    float t=(sqrt(max(.0,b*b+a*(242.11-dot(point.xz,point.xz))))-b)/max(.001,a);
    vec3 w=point+t*sun_axis;
    float feather=.028+.019*t;
    float beam=(1.-smoothstep(3.43-feather,3.43+feather,w.y))*smoothstep(-3.53,-3.12,w.z);
    float bay=abs(fract(atan(w.x,w.z)*7.639437)-.5)*2.035;
    float mullion=smoothstep(.001,.043+feather,bay);
    if(point.x< -4.01&&point.x> -8.62&&point.z<2.49)beam=.0;
    if(point.x< -6.61&&point.z<5.21)beam*=1.-smoothstep(5.1,5.25,w.z);
    if(point.x>6.54&&point.z<2.57)beam*=smoothstep(6.39,6.89,w.x);
    return beam*mullion*max(.0,dot(n,sun_axis));
}
void fragment(){
    vec3 n=normalize(axis),dom=abs(n);
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec2 uv=dom.y>.58?point.xz:(dom.x>dom.z?point.zy:point.xy);
    vec2 tc=uv,bump=vec2(.0);
    int mode=int(coat.w+.5);
    float rough=coat.x,metal=coat.y,glow=coat.z;
    vec3 base=pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
    vec3 wear_map=texture(wear,uv*.626).rgb;
    float dirt=wear_map.y-.35;
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    vec3 accent=vec3(.0);
    if((mode==2||mode==8)&&(dot(point.xz,point.xz)>246.49||(abs(point.x)<1.342&&point.z<2.6)))discard;
    if(mode==1){
        base*=texture(anstrich,UV).rgb;
        if(point.y<.024){
            tc=uv*1.97;
            bump=(texture(nap,tc).xy*2.-1.)*.31;
            base*=.895+.15*wear_map.y;
        }
    }else if(mode==2){
        tc=vec2(point.z,point.x)*.289;
        vec3 wood=texture(parquet,tc).rgb;
        base*=wood*vec3(21.3,25.9,29.3);
        bump=(texture(grain,tc).xy*2.-1.)*.42;
        rough=clamp(.431+.18*dirt-wood.r*2.7,.199,.558);
        base*=.942+.22*dirt;
    }else if(mode==3){
        tc=uv*vec2(.657,.793);
        vec3 wood=texture(walnut,tc).rgb;
        base*=wood*vec3(5.44,9.42,14.6);
        bump=(texture(veins,tc).xy*2.-1.)*.313;
        rough+=.059-.44*wood.r+.132*dirt;
    }else if(mode==4){
        tc=uv*vec2(.368,.45);
        float vein=texture(stone,tc).r;
        base*=mix(1.066,.301,smoothstep(.009,.34,vein))+.039*dirt;
        bump=(wear_map.xy-.5)*.043;
        rough+=.12*vein+.031*dirt;
    }else if(mode==5){
        tc=uv*1.473;
        bump=(texture(nap,tc).xy*2.-1.)*.47;
        base*=.93+bump.x*.29+dirt*.28;
        accent+=rim*(base*.22+vec3(.009,.006,.003));
        rough+=.125*dirt;
    }else if(mode==6||mode==8){
        tc=uv*.691;
        vec3 pores=texture(wear,tc).rgb;
        bump=(pores.xy-.49)*.082;
        base*=.928+.192*(pores.x-.25)+.067*dirt;
    }else if(mode==7){
        float ribs=abs(UV.x-.5);
        float mid=1.-smoothstep(.0,.044,ribs);
        base*=.91+.22*sin(UV.y*81.-ribs*21.)+.51*mid;
        accent+=rim*base*.18;
    }else if(mode==10){
        vec2 p=vec2(UV.x*11.,1.-UV.y);
        float t=air;
        float a=noise(p*vec2(.71,2.)-vec2(.0,t*1.7));
        float b=noise(p*vec2(2.7,4.7)-vec2(sin(t),t*3.47));
        float h=(a*.64+b*.43)*(1.-pow(abs(UV.x-.5)*2.,3.));
        if(p.y>h*.92)discard;
        base=mix(vec3(1.,.63,.091),vec3(.78,.087,.014),smoothstep(.0,.47,p.y));
        glow=2.2+1.23*b;
    }else if(mode==11){
        vec2 p=point.xz-vec2(4.38,3.04);
        float dotmark=length(p-.025*vec2(cos(motor),sin(motor)));
        base=mix(base,vec3(1.,.83,.4),1.-smoothstep(.006,.007,dotmark));
    }else if(mode==13){
        float d=distance(point.xz,vec2(-5.76,-2.16));
        float wave=sin(d*44.-air*6.)*exp(-d)*(.017+.153*running);
        bump=vec2(wave,cos(point.x*29.+air)*wave);
        n=normalize(n+vec3(bump.x,0.,bump.y));
        rough+=abs(wave)*.36;
    }else if(mode==18){
        base*=texture(relief,UV).rgb;
    }else if(mode==19){
        glow*=.19+.81*smoothstep(-.4,.51,sin(air*2.15));
    }else if(mode==17){
        if(running<.003)discard;
        base*=.89+.15*sin(point.y*107.+air*56.);
    }
    NORMAL=detail(normalize(NORMAL),tc,bump,dx,dy);
    vec4 gi=flux;
    if(gi.w<-.5){
        vec4 b=texture(baked,gi.xy);
        gi=b*b*vec4(4.,4.,4.,1.);
    }
    vec3 cool=vec3(.62,.768,1.)*gi.w*(.093+1.37*daylight);
    vec3 warm=gi.rgb*vec3(.89,.926,.99)*mix(.027,1.,switched);
    float lit=window_sun(n);
    vec3 diffuse=warm+cool+sun_tint*lit+vec3(.038,.044,.057)*(.33+1.42*daylight);
    vec3 shiny=interior(n,rough);
    IRRADIANCE=vec4(diffuse,1.);
    RADIANCE=vec4(shiny*1.24,1.);
    ALBEDO=base;
    METALLIC=metal;
    SPECULAR=.41;
    ROUGHNESS=clamp(rough,.06,.98);
    EMISSION=base*glow*switched+accent;
}
// Local light and window direct light are already combined above. Keeping
// the physical BRDF in fragment() preserves native specular and SSAO.
void light(){}
