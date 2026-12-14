shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D druck : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler3D visibility : filter_linear,repeat_disable;
uniform sampler2D floor_lights : filter_linear_mipmap,repeat_disable;
uniform float daylight = 0.81;
uniform float seconds = 0.;
uniform float opening = 0.;
uniform float welcome = 0.;
varying vec3 p;
varying vec3 n;
varying vec3 gaze;
varying flat vec4 finish;
void vertex(){
    finish=CUSTOM0;
    if(CUSTOM0.w>10.9 && CUSTOM0.w<11.1){
        // Folded wings rock by millimetres. Suspension stays above head height.
        float phase = seconds*1.14 + VERTEX.x*1.6 + VERTEX.z*.64;
        VERTEX.x += .018*sin(phase) + .008*cos(phase*1.53);
        VERTEX.y += .011*cos(phase*.84);
        NORMAL.x += .16*sin(phase);
    }
    p=VERTEX;
    n=NORMAL;
    gaze=(CAMERA_POSITION_WORLD - (MODEL_MATRIX*vec4(VERTEX,1.)).xyz)*mat3(MODEL_MATRIX);
}
float band(float x,float at,float w,float fuzz){
    return 1.-smoothstep(w,w+fuzz,abs(x-at));
}
float sq(vec2 v){return dot(v,v);}
// Finite floor and wall reflections of the brass-ring chandelier, clerestory,
// doorway and the paired sconces. No cubemap updates or second viewport.
vec3 reflected(vec3 origin,vec3 r,float rough){
    vec3 edge=mix(vec3(-4.26,.01,8.06),vec3(4.26,3.38,15.95),step(vec3(0.),r));
    vec3 t=(edge-origin)*(sign(r)/max(abs(r),vec3(.001)));
    vec3 pos=origin+r*min(min(t.x,t.y),t.z);
    float blur=.070+rough*rough*.83;
    vec3 light=vec3(.87,.564,.298);
    vec3 result=vec3(.065,.033,.019);
    vec3 weights=1.-smoothstep(vec3(.0),vec3(.21+rough),t-vec3(min(t.x,min(t.y,t.z))));
    weights/=max(dot(weights,vec3(1.)),.001);
    if(weights.y>.0 && r.y>0.){
        vec3 ceiling=origin+r*t.y;
        float rad=length(ceiling.xz-vec2(0.,11.722));
        float halo=band(rad,2.18,.022,blur)*1.48+band(rad,1.5,.32,blur)*.77;
        halo+=band(rad,.0,.55,blur)*2.1;
        vec2 down=vec2(abs(ceiling.x)-3.097,mod(ceiling.z-8.98+.907,1.815)-.907);
        result+=weights.y*light*(halo+2.55*band(length(down),0.,.079,blur)+1.15*band(abs(ceiling.x),4.201,.02,blur));
    }
    if(weights.z>.0){
        vec3 wall=origin+r*t.z;
        float x=abs(wall.x);
        if(r.z<0.){
            result+=weights.z*light*(.27*band(x,1.46,.337,blur)+.78*band(x,1.844,.039,blur));
            result+=weights.z*light*1.77*band(x,2.977,.069,blur*1.51)*band(wall.y,1.86,.446,blur*1.65);
            result+=weights.z*light*.4*band(wall.y,2.84,.147,blur)*band(x,0.,1.092,blur);
        }else{
            float outside=band(x,0.,2.74,blur+.18)*band(wall.y,1.56,1.37,blur+.25);
            outside*=1.-.56*band(x,1.48,.10,blur+.03);
            outside*=.76+.18*sin(17.*wall.x)+.08*cos(4.44*wall.x);
            outside*=smoothstep(-.05,.47,wall.y)*weights.z;
            result+=outside*mix(vec3(.096,.096,.105),vec3(.34,.45,.56),daylight);
            result+=outside*light*band(wall.y,1.21,.227,.28)*.18;
        }
    }
    result+=weights.x*light*band(pos.y,3.29,.033,.09+blur);
    result+=weights.x*vec3(.012,.036,.026)*band(pos.z,11.76,2.4,.08);
    return result;
}
void fragment(){
    vec3 norm=normalize(n)*(FRONT_FACING?1.:-1.);
    vec3 ray=normalize(gaze);
    int kind=int(floor(.5+finish.w));
    vec3 col=pow(COLOR.rgb,vec3(2.2));
    float rough=finish.x;
    float metal=finish.y;
    float gloss=0.;
    vec2 plane=abs(norm.y)>.68?p.xz:(abs(norm.x)>.68?p.zy:p.xy);
    vec3 grain=texture(korn,plane*.621).rgb;
    float detail=grain.b-.5;
    float contact=1.;
    if (p.z>7.23 && p.z<16.66 && abs(p.x)<4.68 && kind!=11){
        const vec3 size=vec3(9.6,4.8,9.6);
        vec3 probe=p+vec3(4.8,.4,-7.15);
        float near_ao=texture(visibility,(probe+norm*.076)/size).r;
        float wide_ao=texture(visibility,(probe+norm*.168)/size).r;
        contact=1.-.73*smoothstep(.193,.773,near_ao*.58+wide_ao*.42);
    }
    if(kind==1){
        vec3 rock=texture(korn,plane*vec2(.48,.561)).rgb;
        col*=.541+.811*rock.r+.178*detail;
        rough+=.164*detail;
        gloss=.123;
    }else if(kind==2){
        float cut=texture(korn,plane*vec2(.92,.357)).g;
        col*=.474+.955*cut+.121*detail;
        rough+=.117*detail;
    }else if(kind==3||kind==10||kind==13){
        col=texture(druck,UV).rgb*(1.+detail*.108);
        if(kind==10){
            float edge=fract((UV.x*1536.-4.)/26.);
            float v=fract((UV.y*1536.-4.)/26.);
            rough=.221+.041*detail;
            norm.z+=.096*(smoothstep(.88,.985,edge)-(1.-smoothstep(.03,.12,edge)));
            norm.y+=.123*(1.-smoothstep(.0,.11,v)-smoothstep(.92,.99,v));
            norm=normalize(norm);
            gloss=.14;
        }
        if(kind==13)col*=.66+.34*abs(sin(p.z*145.));
    }else if(kind==4){
        vec2 a=p.xz-vec2(0.,11.722);
        float radius=length(a);
        float aa=clamp(fwidth(radius),.00065,.08);
        vec2 widths=clamp(fwidth(a),vec2(.0009),vec2(.069));
        vec2 tile=abs(fract(a/.886+.5)-.5)*.886;
        vec2 grout=1.-smoothstep(vec2(.0016),vec2(.0021)+widths,tile);
        float seams=max(grout.x,grout.y);
        float edge=max(abs(a.x)-3.853,abs(a.y)-3.591);
        float circle=band(radius,2.054,.108,aa)+smoothstep(-.044,-.035+aa,edge);
        float brass=band(radius,2.189,.016,aa)+band(radius,1.914,.011,aa)+band(edge,-.107,.018,aa);
        float pool=.519+.532*grain.r+.173*grain.b+.136*detail;
        vec3 light_map=texture(floor_lights,(p.xz+vec2(4.8,-7.15))/9.6).rgb;
        float sun=smoothstep(8.,16.,p.z)*daylight*.32;
        float lit=.64*light_map.r+.36*light_map.b;
        contact*=.24+.76*mix(lit,light_map.g,sun);
        col=mix(col,vec3(.044,.075,.061),clamp(circle,.0,1.));
        col*=pool*(1.-.41*seams);
        col=mix(col,vec3(.812,.452,.183),clamp(brass,.0,1.));
        metal+=brass*.54;
        rough=.211+.111*seams+.058*detail+.072*grain.r;
        gloss=.74;
        // Stationary contact shadows remain even without screen-space AO.
        float sofa=length(max(abs(p.xz-vec2(-3.628,11.695))-vec2(.46,1.746),vec2(0.)));
        float desk=length(max(abs(p.xz-vec2(2.403,11.871))-vec2(.432,1.418),vec2(0.)));
        float wall=min(4.28-abs(p.x),p.z-8.04);
        contact*=.66+.34*smoothstep(-.05,.39,min(min(sofa,desk),wall));
        contact*=1.-.18*exp(-sq(p.xz-vec2(-2.506,11.685))*1.56);
        contact*=1.-.22*exp(-sq(p.xz-vec2(-3.757,14.129))*3.83);
    }else if(kind==5||kind==11){
        float brush=texture(korn,plane.yx*vec2(2.88,.37)).g;
        col*=.869+.255*brush+.145*detail;
        rough+=.162*(brush-.5);
        gloss=1.41;
    }else if(kind==6){
        col*=.9+.203*grain.b+.19*detail;
        rough+=.144*detail;
        gloss=.072;
    }else if(kind==7){
        col*=.66+.65*grain.r+.18*detail;
        gloss=.101;
    }else if(kind==15){
        // Enamel sky behind the bas-reliefs. It cools with the evening.
        float amber=1.-abs(daylight*2.-1.);
        vec3 blue=mix(vec3(.009,.032,.077),vec3(.083,.216,.247),daylight);
        vec3 rim=mix(vec3(.195,.143,.073),vec3(.721,.531,.289),daylight);
        col=mix(blue,rim,smoothstep(.22,.96,UV.y+.137*grain.r));
        col*=.851+.27*grain.r+.135*detail;
        col+=vec3(.141,.058,.007)*amber*grain.r;
    }else if(kind==16){
        col=mix(vec3(.917,.849,.542),vec3(.94,.499,.129),daylight);
    }else if(kind==17){
        col=mix(vec3(.936,.37,.036),vec3(.132,.98,.628),smoothstep(.0,.68,opening));
    }else if(kind==8){
        col*=.798+.387*grain.b;
    }

    float fresnel=pow(1.-clamp(dot(norm,ray),0.,1.),4.);
    vec3 bounce=vec3(.926,.645,.392);
    float wallwash=.94*exp(-sq(vec2(abs(p.x)-2.974,p.y-1.865)*vec2(1.82,.819)))*clamp(1.37-(p.z-8.02),.0,1.);
    float cove=max(.0,abs(p.x)-3.2)*max(.0,p.y-1.96);
    float ambient=(.111+.061*daylight)+.045*norm.y;
    float foot=.061*band(p.y,.1,.132,.256);
    float outside=smoothstep(14.86,16.35,p.z);
    vec3 indirect=bounce*(ambient+wallwash+.36*cove+.59*foot);
    indirect+=vec3(.128,.156,.198)*daylight*smoothstep(11.,16.12,p.z);
    indirect*=mix(1.,.51,outside);
    vec2 spread=vec2(abs(p.x)-3.097,mod(p.z-8.98+.907,1.815)-.907);
    float drop=max(.04,3.407-p.y);
    float spots=exp(-dot(spread,spread)/(.079+drop*drop*.189))*smoothstep(.0,.44,drop);
    indirect+=vec3(.99,.757,.488)*.34*spots;
    float lamp=exp(-sq(p.xz-vec2(2.267,10.949))*5.04);
    indirect+=vec3(1.,.742,.476)*lamp*.64*smoothstep(.65,1.52,p.y);
    float rib=abs(fract(p.y*11.64)-.5);
    float trim=.035*band(abs(p.x),2.977,.1,.041)*smoothstep(.0,.56,rib);
    indirect+=vec3(1.,.693,.342)*trim;
    vec3 cast=vec3(0.);
    if(gloss>.01 && p.z<15.9 && p.y<3.41 && abs(p.x)<4.26){
        vec3 ray_r=reflect(-ray,norm);
        ray_r.xz+=(grain.rg-.5)*vec2(.042,.028)*rough;
        cast=reflected(p,ray_r,rough)*gloss*(.089+.236*fresnel+.24*metal)*mix(vec3(1.),col,metal*.58);
    }
    ALBEDO=col*contact;
    ROUGHNESS=clamp(rough,.09,.968);
    METALLIC=clamp(metal,0.,1.);
    SPECULAR=.41;
    AO=(.324+.47*outside)*contact;
    float lamps=mix(.741+.259*welcome,1.,outside);
    EMISSION=((col*indirect*mix(1.,.91,metal)+cast)*contact+col*finish.z*(.91+.18*daylight))*lamps;
}
