shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
#include "res://club/portraet_haut.gdshaderinc"

// Skin, two eye openings, mouth cavity, teeth, tongue, lashes, brows and
// the tear line share one mesh and draw. Portrait UV follows the muscles.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 eye_a;
uniform vec4 eye_b;
instance uniform vec4 expression;
instance uniform vec3 lids;
varying vec3 portrait;
varying vec4 feature;

void vertex(){
    portrait=CUSTOM0.xyz;
    feature=CUSTOM1;
    if(feature.x>.5 && feature.x<2.5){
        float blink=expression.z+step(1.5,feature.x)*lids.x;
        feature.z+=dot(UV2,vec2(blink,lids.y))-.083*expression.y;
    }
}

float pin(vec2 p,float width,float footprint){
    float area=width+footprint;
    return exp(-dot(p,p)/area)*(width/area);
}

void fragment(){
    vec3 n=normalize(NORMAL);
    vec2 uv=portrait.xy;
    vec3 base=texture(atlas,UV,-.28).rgb;
    vec3 photo=texture(detail,uv,-.39).rgb;
    vec3 soft=textureLod(detail,uv,6.45).rgb;
    vec3 band=textureLod(detail,uv,4.0).rgb;
    float part=feature.x;
    vec3 p=feature.yzw;
    vec3 lum=vec3(.26,.6,.14);
    float center=.5*(eye_a.x+eye_b.x);
    vec4 pup=uv.x<center?eye_a:eye_b;
    float blink=expression.z+step(center,uv.x)*lids.x;
    float pixels=1280.*max(length(dFdx(uv)),length(dFdy(uv)));
    vec2 aperture=fwidth(p.xy);
    vec2 st=UV2*PORE_SCALE;
    float fade=1.-smoothstep(1.7,6.,256.*max(length(dFdx(st)),length(dFdy(st))));
    float coverage=pore_weight(st,VERTEX);
    vec4 grain=(texture(pores,st)-.5)*coverage;
    vec4 patch=(texture(pores,st*.316+.29)-.5)*coverage;
    float fine=clamp(log2((dot(photo,lum)+.051)/(dot(band,lum)+.051)),-.51,.44);
    float layer=clamp(portrait.z,0.,1.);
    float lip=clamp(p.z,0.,1.)*layer;
    float height=fine*(1.-smoothstep(4.,14.,pixels))*.000174*layer;
    vec3 detailed=skin_relief(n,VERTEX,st,grain.xy*.32*fade,height);

    float hair=COLOR.a*(1.-layer);
    vec3 color=base;
    vec3 sparkle=vec3(0.);
    float skin=.0,light=.019,rough=.57,spec=.245;
    float hollow=clamp(1.-dot(COLOR.rgb,vec3(.36,.44,.2)),0.,1.);
    if(part<.5){
        vec2 o=(uv-pup.xy)*vec2(12.,23.);
        float orbit=exp(-dot(o,o))*layer;
        float shining=exp(-abs(uv.x-center)*13.);
        float cheek=exp(-dot(o-vec2(.0,2.1),o-vec2(.0,2.1)));
        // Suppress broad studio shadows without erasing the individual
        // skin hue, freckles and lip colour. Re-light the eye socket.
        float studio=clamp(pow(.27/(.047+dot(soft,lum)),.161),.89,1.149);
        photo*=studio*(1.+.117*orbit+.091*fine*fade);
        photo*=1.-.33*pow(max(.0,p.x),7.)-.096*blink*exp(-96.*(p.x-.5)*(p.x-.5));
        color=mix(base*vec3(.94,.89,.86),photo*vec3(.944,.92,.905),layer);
        color*=1.-hollow*vec3(.121,.173,.192);
        skin=mix(.53,1.,layer)*(1.-hair);
        color*=mix(vec3(1.),skin_tone(grain,patch,fade),skin);
        n=normalize(mix(n,detailed,skin*(1.-.61*abs(p.x))));
        float zone=shining*.079+cheek*.041+.029*abs(p.x);
        rough=mix(.57,clamp(.564-zone+.108*grain.w-.081*grain.b-.093*fine,.37,.69),layer);
        rough=mix(rough,.384,lip);
        spec=.263+.021*layer+.054*lip;
        spec=mix(spec,.122,hair);
        rough=mix(rough,.697,hair);
        light+=.042*layer+.068*orbit;
    }else if(part<2.5){
        // The small opposing horizontal offsets converge both eyes on the
        // same moving person. The photographed iris follows the cornea,
        // with a separately lit shadow beneath the upper eyelid.
        pup=part<1.5?eye_a:eye_b;
        float side=part<1.5?1.:-1.;
        blink=expression.z+step(1.5,part)*lids.x;
        vec2 gaze=expression.xy+vec2(side*lids.z,.0);
        vec2 q=(p.xy-gaze*vec2(.194,-.201))/(pup.w*1.084);
        float radius=length(q);
        vec2 sample_uv=vec2(q.x,-q.y);
        sample_uv.y=mix(sample_uv.y,abs(sample_uv.y),1.-smoothstep(-.55,-.16,sample_uv.y));
        sample_uv*=min(.883/max(.0001,radius),.99);
        vec3 iris=textureLod(detail,pup.xy+sample_uv*pup.z,clamp(log2(max(pixels,1.)),0.,5.)).rgb;
        iris=min(iris,vec3(.214,.239,.214))*(.968-.549*smoothstep(.75,.99,radius));
        iris=mix(vec3(.004,.003,.003),iris,smoothstep(.356,.448,radius));
        float old=length(p.xy)/pup.w;
        float veins=smoothstep(.99,1.25,old)*(1.-smoothstep(1.86,2.28,old));
        vec3 white=mix(vec3(.32,.288,.27),clamp(photo,vec3(.107,.081,.075),vec3(.49,.46,.431)),.72*veins);
        white=mix(white,vec3(.41,.165,.118),.64*smoothstep(1.52,2.13,side*p.x/pup.w));
        float cover=(.15+.85*smoothstep(.0,.528,p.z))*(1.-.25*smoothstep(.81,1.,p.z));
        cover*=1.-.38*smoothstep(1.23,2.34,abs(p.x)/pup.w);
        cover*=1.-.74*smoothstep(.29,.99,blink);
        color=mix(iris,.77*white,smoothstep(.88,1.04,radius))*cover;
        float blur=min(.41,.071*dot(aperture,aperture)/(pup.w*pup.w));
        vec2 spot=q+vec2(.29,-.23)-n.xy*vec2(.39,.21)+gaze*vec2(.47,-.45);
        float reflected=pin(spot,.0086,blur)+.47*pin(spot-vec2(.289,.044),.0042,blur);
        sparkle=vec3(1.,.945,.872)*reflected*cover*1.18;
        spec=.155;
        rough=.261;
        light=.084;
        hollow=.0;
    }else if(part<6.5){
        float voice=smoothstep(.031,.37,expression.w);
        if(part<4.5){
            color=vec3(.015,.0028,.0038)*(.62+.52*abs(p.y));
        }else if(part<5.5){
            float crown=(.6+.4*smoothstep(.1,.94,p.x))*(.62+.38*smoothstep(.06,.57,p.y));
            color=vec3(.353,.285,.221)*crown*(1.-.187*p.z)*(.32+.68*voice);
        }else{
            color=vec3(.123,.025,.032);
        }
        rough=.503;
        spec=.082;
        hollow=.0;
        light=.065;
    }else if(part<8.5){
        if(part<7.5){
            color=vec3(.014,.007,.004)*(.73+1.6*(1.-p.z)+1.2*p.x);
        }else{
            color=photo*(.291+.52*p.z+.23*p.x)+vec3(.003,.002,.001);
        }
        spec=.079;
        rough=.685;
        hollow=.0;
    }else{
        color=mix(vec3(.237,.089,.073),vec3(.041,.009,.009),step(.0,p.y));
        spec=.249;
        rough=.271;
        hollow=.0;
    }
    NORMAL=n;
    ALBEDO=max(color,vec3(.0003));
    SPECULAR=spec;
    ROUGHNESS=rough;
    AO=1.-.68*hollow;
    AO_LIGHT_AFFECT=.27;
    BACKLIGHT=skin*vec3(.023,.011,.008);
    SSS_STRENGTH=.112*skin;
    EMISSION=color*light+sparkle;
}
