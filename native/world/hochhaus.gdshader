shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform float daylight = 1.;
uniform float rain = 0.;
uniform sampler2D plates : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D paver : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D granit : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D blech : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D kies : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D holz : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D ao_boden : filter_linear_mipmap,repeat_disable;
uniform sampler2D ao_koerper : filter_linear_mipmap,repeat_disable;
uniform sampler2D innen : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D etagen : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec4 finish;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){
    finish=CUSTOM0;
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
}
// Integrate the larger beams over a pixel even when the much thinner
// physical uprights at this distance are barely resolved.
float trellis(vec2 uv){
    vec2 grid=uv*vec2(7.,4.);
    vec2 width=clamp(fwidth(grid),vec2(.004),vec2(1.));
    vec2 span=vec2(.067,.093);
    vec2 d=abs(fract(grid+.5)-.5);
    vec2 bar=clamp((.5*(span+width)-d)/width,vec2(.0),min(vec2(1.),span/width));
    bar=mix(bar,span,smoothstep(vec2(.46),vec2(.98),width));
    return 1.-.52*max(bar.x,bar.y);
}
// A common coordinate system across the seven curved panels of each
// winter garden. Both planting beds move behind the steel lattice.
vec3 atrium(vec2 uv,vec2 slope,float lod,float level){
    vec2 back=uv+slope*7.7;
    float corner=smoothstep(.0,.14,min(uv.x,1.-uv.x));
    float beam=1.-smoothstep(.0,.57,abs(fract(back.x*5.)-.5));
    float strip=1.-smoothstep(.0,.051+.006*lod,abs(uv.y-.938));
    float top=smoothstep(.6,.972,uv.y);
    vec3 facing=vec3(1.,.51,.086)*(.49+.33*beam+.64*top);
    vec3 foliage=vec3(.234,.177,.034);
    for(int k=0;k<2;k++){
        float distance_m=k==0?6.3:2.07;
        vec2 st=uv+slope*distance_m;
        float v=st.y*(k==0?1.34:1.81);
        float u=fract(st.x*1.95+level*.32+float(k)*.27);
        vec4 leaves=textureLod(innen,vec2((float(k)+u)*.25,1.-clamp(v,.017,.981)*.25),lod);
        float mask=leaves.a*(1.-smoothstep(.88,1.,v))*smoothstep(-.07,.009,v);
        facing=mix(facing,foliage*(.51+.58*top)+leaves.rgb*vec3(1.24,.89,.53),mask);
    }
    float planter=1.-smoothstep(.059,.143,uv.y);
    return facing*(.54+.46*corner)*(1.-.53*planter)+vec3(1.,.72,.229)*(.89*strip+.34*planter);
}
void fragment(){
    vec3 col=pow(COLOR.rgb,vec3(2.2));
    vec3 emit=col*finish.z;
    vec3 n=normalize(world_n);
    vec3 view_dir=normalize(CAMERA_POSITION_WORLD-world_p);
    // At 20:30 most of the sky is still bright, but the office louvres
    // and the crown lighting should already stand out on the shaded side.
    float dark=1.-smoothstep(.085,1.,daylight);
    float dusk=max(dark,.34*(1.-smoothstep(.89,1.,daylight)));
    float wet=rain*(.4+.6*max(0.,n.y));
    float spec=finish.x;
    float metal=finish.y;
    float form=floor(finish.w+.5);
    vec2 local=world_p.xz+vec2(116.93,297.35);
    bool bank=world_p.y>31.&&dot(local,local)<1400.;
    bool cylinder=bank&&world_p.y>156.9&&form==.0&&abs(n.y)<.2&&finish.y>.549;
    if(cylinder){
        // Brushed faces of the lift shafts between the existing gold fins.
        float floor_line=abs(fract((world_p.y-.25)/4.14)-.5);
        float width=clamp(fwidth(world_p.y)*.17,.007,.3);
        float opening=1.-smoothstep(.227-width,.227+width,floor_line);
        col=mix(vec3(.219,.238,.233),vec3(.027,.057,.083),opening);
        metal=.39;
        spec=.209;
        emit=vec3(.24,.138,.047)*(.61-.37*opening);
        dark=dusk;
    }else if(form==1.){
        // A slow obstruction light. Leave a dim filament between pulses.
        float pulse=.41+.59*smoothstep(-.4,.51,sin(TIME*2.15));
        // The small beacons otherwise disappear under atmospheric haze.
        emit*=pulse*(1.+1.4*smoothstep(220.,1200.,distance(CAMERA_POSITION_WORLD,world_p)));
        dark=.26+.74*dusk;
    }else if(form==2.){
        float cap=n.z>.5?216.72:n.x>.1?210.11:224.61;
        vec2 cell=vec2(dot(local,vec2(n.z,-n.x))*.5,(cap-world_p.y)/4.2);
        vec4 office=texture(etagen,(cell+vec2(42.,29.))/vec2(128.,256.));
        float fw=clamp(fwidth(cell.y),.004,.39);
        float opening=smoothstep(.133-fw,.133+fw,abs(fract(cell.y+.5)-.5));
        float edge=min(fract(cell.x),1.-fract(cell.x));
        float mullion=mix(smoothstep(.016,.11,edge),.87,smoothstep(.17,.57,fwidth(cell.x)));
        float sky=smoothstep(.0,.25,-view_dir.y);
        // Partial blinds behind the existing ribs. The room silhouettes
        // stay attached to the gallery as the player walks the deck.
        float shade=1.-smoothstep(office.b-fw,office.b+fw,fract(cell.y));
        float fade=1.-smoothstep(.086,.46,fw);
        shade=mix(office.b,shade,fade);
        vec3 behind=vec3(.021,.048,.077)*(.59+.56*sky+.66*office.a);
        behind+=vec3(.076,.081,.078)*shade;
        col=mix(vec3(.089,.112,.129),behind,opening)*(.67+.33*mullion);
        spec=.101+.061*office.a;
        metal=.422;
        vec3 slope=vec3(n.z,.0,-n.x)*(.021*(office.a-.5)+.011*(fract(cell.x)-.5));
        NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+slope*fade*opening));
        vec3 lamp=vec3(1.,.732,.424)*office.r+vec3(.614,.812,1.)*office.g;
        emit=(lamp*.59*(1.-.49*shade)+vec3(.013,.029,.045))*opening*mullion;
        dark=dusk;
    }else if(form==11.){
        // Backlit equipment bays. Resolve individual blades up close and
        // integrate their coverage where they fall below a pixel.
        float rows=UV.y*8.;
        float opening=mix(.24+.76*smoothstep(.15,.29,fract(rows)),.78,smoothstep(.12,.6,fwidth(rows)));
        float shade=clamp(dot(view_dir,n),0.,1.);
        emit*=opening*(.33+.67*shade)*(.34+.99*UV.y);
        col*=vec3(.17,.18,.21)*opening;
        dark=dusk;
    }else if(form==12.){
        float grazing=UV.y*UV.y;
        emit*=.047+.95*grazing+.57*grazing*grazing;
        col*=bank?.62+.25*UV.y:.36+.37*UV.y;
        dark=dusk;
    }else if(form==13.){
        float strip=abs(fract(UV.y*8.)-.5);
        float seam=1.-smoothstep(.432,.49,strip);
        float beam=1.-smoothstep(.14,.55,abs(UV.x-.5));
        float wash=beam*pow(1.-UV.y,1.3);
        col*=.6+.4*seam;
        emit=vec3(1.,.693,.439)*finish.z*(.067+.92*wash)*(.43+.57*seam);
        dark=dusk;
    }else if(form==14.){
        // The narrow vertical light washes both flanges. Integrate the
        // warm centre into a wider low-contrast channel in a long view.
        float width=clamp(fwidth(UV.x),.01,.92);
        float centre=1.-smoothstep(.137,.488,abs(UV.x-.5));
        float spread=mix(centre,.579,smoothstep(.19,.62,width));
        float up=smoothstep(.0,.97,UV.y);
        col=mix(vec3(.217,.219,.206),vec3(.039,.052,.059),spread);
        emit*=spread*(.14+.68*up*up);
        dark=dusk;
    }else if(form>20.5){
        float band=form-21.;
        col=texture(plates,vec2(UV.x,(band+UV.y)/3.)).rgb;
        metal=.24;
        spec=.385;
        emit=col*vec3(.572,.499,.381);
    }else if(form>4.5){
        bool core=form>14.5;
        int role=int(form)-(core?10:0);
        float contact=core?texture(ao_koerper,finish.xy).r:texture(ao_boden,finish.xy).r;
        emit=vec3(0.);
        metal=0.;
        spec=finish.z;
        if(role==5 || role==6){
            col=role==5?texture(paver,UV).rgb:texture(granit,UV).rgb;
            spec=clamp(.36+col.g*1.7,.38,.9);
        }else if(role==7){
            col=texture(blech,UV).rgb;
            metal=.42;
        }else if(role==8){
            col=texture(kies,UV).rgb;
        }else if(role==9){
            col=texture(holz,UV).rgb;
        }
        // Unlit geometry has no local probe. Reintroduce the baked occlusion
        // of the rails and glazed lift vestibule around the edge of the deck.
        col*=.49+.51*contact;
        AO=.13+.87*contact;
        AO_LIGHT_AFFECT=.19;
        if(!core){
            float outer=smoothstep(12.05,14.55,length(world_p.xz+vec2(270.8,435.7)));
            emit=col*vec3(.69,.421,.218)*outer;
        }
    }else if(form==4.){
        vec2 axis=n.z>.5?vec2(1.,.0):vec2(-.5,-sign(n.x)*.8660254);
        float u=dot(local,axis)/31.64+.5;
        vec2 slope=-vec2(dot(view_dir.xz,axis),view_dir.y)/max(.26,dot(view_dir,n))/vec2(31.64,16.46);
        float lod=clamp(log2(.017*distance(CAMERA_POSITION_WORLD,world_p)),.0,4.3);
        float level=floor((world_p.y+3.)/17.25);
        vec3 garden=atrium(vec2(u,UV.y),slope,lod,level)*trellis(vec2(u,UV.y));
        col=vec3(.023,.037,.046)+garden*vec3(.128,.182,.193);
        metal=.26;
        spec=.135;
        emit=garden*vec3(1.64,1.37,1.06);
        dark=.148+.852*dusk;
    }
    if(bank&&form==.0&&finish.y>.5){
        // The garden rails project to a fraction of a pixel from the river.
        // Backlight the rails there to retain the integrated luminance of
        // the glass behind them as the raster sample moves across the bay.
        float side=.8660254*abs(local.x)-.5*local.y;
        float apron=max(side,local.y);
        float across=local.y>=side?abs(local.x):abs(.5*abs(local.x)+.8660254*local.y);
        float phase=local.y>=side?82.7:local.x>.0?48.2:65.45;
        float centre=phase+clamp(round((world_p.y-phase)/51.75),.0,2.)*51.75;
        float height=(world_p.y-centre)/16.46+.5;
        if(apron>19.81&&across<16.41&&height>=-.038&&height<1.035){
            float blend=smoothstep(95.,485.,distance(CAMERA_POSITION_WORLD,world_p));
            vec3 wash=mix(vec3(.36,.226,.069),vec3(1.29,.706,.144),smoothstep(.26,.97,height));
            emit=mix(emit,wash*trellis(vec2(across/31.64+.5,height)),.87*blend);
            dark=.148+.852*dusk;
        }
    }
    ALBEDO=col*(1.-.24*wet);
    EMISSION=emit*dark;
    METALLIC=metal;
    ROUGHNESS=max(.053,spec*(1.-wet*.51));
    SPECULAR=.5;
}
