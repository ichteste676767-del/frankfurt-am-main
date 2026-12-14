shader_type spatial;
render_mode cull_disabled, sss_mode_skin;
#include "res://fx/innenlicht.gdshaderinc"
#include "res://humans/haut.gdshaderinc"

// The face, eyelids, wet margins, corneas, brows, lashes and teeth are one
// skinned surface. Every response here sees the same street lights and probes.
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D neck_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 iris_left;
uniform vec4 iris_right;
uniform vec2 iris_bias = vec2(.17);
uniform vec2 iris_centre = vec2(.0);
uniform float span = .068;
instance uniform vec4 expression = vec4(0.);
instance uniform float wet = 0.0;
instance uniform vec4 mimic = vec4(0.);
instance uniform float vergence = 0.;
instance uniform vec3 character = vec3(.0);
instance uniform vec4 head_frame = vec4(.0,.0,.0,1.);
instance uniform vec4 accent = vec4(.0);
varying vec4 portrait_uv;
varying vec4 feature;
varying vec3 diffuse_normal;
varying vec4 response;

// Rotate a small anatomical offset by the exact skinning transform of
// the head. This stays in actor space for both the colour and shadow pass.
vec3 turn(vec4 rotation,vec3 v){
    return v+2.*cross(rotation.xyz,cross(rotation.xyz,v)+rotation.w*v);
}

void vertex(){
    portrait_uv=CUSTOM0;
    feature=CUSTOM1;
    float index=round(CUSTOM2.w*255.);
    if(index>=8.){
        float round_lips=max(.0,accent.w);
        float lift=.0001*(index-8.)*expression.w*min(.98,.33+.88*round_lips);
        VERTEX+=turn(head_frame,vec3(.0,lift,.136*lift));
        index=2.;
    }
    float lid=expression.z;
    if(index>.5 && index<3.5){
        float side=(portrait_uv.x-.5*(iris_left.x+iris_right.x))/max(.01,iris_right.x-iris_left.x);
        float gain=index<1.5?accent.x:(index<2.5?accent.y:accent.z);
        float offset=gain*clamp(side*6.,-1.,1.);
        // An upward glance reveals the cornea. Keep lid, wet rim and iris
        // coordinates registered while the two lids meet and reopen.
        if(index<1.5){
            offset-=.079*smoothstep(.03,.31,-expression.y)*(1.-lid);
            lid+=offset;
        }
        vec3 sculpt=(CUSTOM2.xyz*255.-vec3(128.,176.,128.))*.0001;
        VERTEX+=turn(head_frame,sculpt*offset);
    }
    if(feature.x>.5 && feature.x<2.5){
        feature.z+=lid*portrait_uv.w+mimic.z*portrait_uv.z;
    }
    // Along the contact surfaces, round out the last fraction of a
    // millimetre of enamel. Otherwise the gaps grow into black bars as
    // soon as the mouth is only a dozen pixels wide in a street shot.
    if(feature.x>4.5&&feature.x<5.5){
        float contact=1.-smoothstep(.15,.92,abs(feature.y));
        VERTEX+=NORMAL*(.00042*contact);
        // Align the cutting edge with the upper lip. A vowel should reveal
        // the dark mouth below it before the lower row becomes visible.
        if(index>3.5){
            float rise=index<4.5?.00112:-.00032;
            VERTEX+=turn(head_frame,vec3(.0,rise,-.00035));
        }
    }
    if(feature.x>5.5&&feature.x<6.5){
        float tongue=expression.w*(1.+min(.0,accent.w));
        VERTEX+=turn(head_frame,vec3(.0,.0041*tongue,.0025*tongue));
    }
    if(COLOR.a<.99&&feature.x<.5)
        VERTEX+=NORMAL*((255.*COLOR.a-127.)/78000.);
}

// Coordinates in units of *this person's* pupil separation. A shallow fold
// beside each moving cheek and a pair of lines at the glabella only appear
// as those muscles contract. Follow the measured skin texture between them.
float furrow(vec2 q){
    float x=abs(q.x);
    float cheek=.268+.219*smoothstep(.525,1.144,q.y);
    float line=(x-cheek)/.024;
    float smile=smoothstep(.50,.75,q.y)*(1.-smoothstep(.89,1.29,q.y));
    float cheek_fold=(exp2(-line*line)-.36*exp2(-.52*(line-1.6)*(line-1.6)))*smile;
    float brow=(x-.084+.091*q.y)/.021;
    float forehead=exp2(-brow*brow-49.*(q.y+.30)*(q.y+.30));
    float fan=(x-.75);
    vec2 crow=(q.y-.012-vec2(.19,.62)*fan)*vec2(65.,51.);
    float canthus=dot(exp2(-crow*crow),vec2(.83,.56))*smoothstep(.0,.08,fan)*(1.-smoothstep(.095,.224,fan));
    float smile_side=clamp(mimic.y+sign(q.x)*accent.y,.0,1.);
    return cheek_fold*smile_side+forehead*mimic.w+canthus*mimic.z;
}

#include "res://humans/nahgrenze.gdshaderinc"
void fragment(){
    vec3 n=normalize(NORMAL);
    vec3 geometric=n;
    vec3 sceneP=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec4 sky=ffm_field(sceneP);
    vec3 base=texture(diffuse_map,UV).rgb;
    float part=feature.x;
    vec3 p=feature.yzw;
    vec2 uv=portrait_uv.xy;
    vec3 atlas=mix(base,texture(neck_map,UV).rgb,portrait_uv.w);
    vec3 pigment=texture(portrait,uv,-.63).rgb;
    vec3 color=base;
    vec3 sparkle=vec3(0.);
    float skin=0.,photo=0.,lip=0.,orbit=0.,eye=0.,lash=0.,mouth=0.,tear=0.;
    float rough=.64,spec=.24;
    vec2 dx=dFdx(uv),dy=dFdy(uv);
    vec2 eye_dx=dFdx(p.xy),eye_dy=dFdy(p.xy);
    vec2 eye_width=abs(eye_dx)+abs(eye_dy);
    vec3 sx=dFdx(VERTEX),sy=dFdy(VERTEX);
    vec3 t0=cross(sy,n),t1=cross(n,sx);
    vec3 tangent=t0*dx.x+t1*dy.x,bitangent=t0*dx.y+t1*dy.y;
    float area=dot(sx,t0);
    float d=sign(area)*inversesqrt(max(1.e-22,max(dot(tangent,tangent),dot(bitangent,bitangent))));
    float footprint=max(length(sx),length(sy));
    float curvature=clamp(.015*length(fwidth(n))/max(.00004,footprint),0.,1.);
    float pixel_size=max(length(dx),length(dy))*2048.;
    float detail_range=portrait_weight(VERTEX);
    vec2 centre=.5*(iris_left.xy+iris_right.xy);
    vec4 pup=uv.x<centre.x?iris_left:iris_right;
    vec2 q=(uv-centre)/max(.01,iris_right.x-iris_left.x);

    // Separate pigment, millimetre-scale relief, and the oily surface film.
    // Log ratios preserve a dark complexion. The last octave vanishes ahead
    // of minification, including on an oblique cheek during a head turn.
    vec3 weights=vec3(.27,.58,.15);
    float broad=dot(textureLod(portrait,uv,7.35).rgb,weights);
    float mid=dot(textureLod(portrait,uv,5.51).rgb,weights);
    float local=dot(textureLod(portrait,uv,3.98).rgb,weights);
    float raw=dot(pigment,weights);
    float relief=clamp(log2((.042+raw)/(.042+local)),-.64,.42)*(1.-smoothstep(6.,19.,pixel_size));
    float folds=clamp(log2((.057+local)/(.057+mid)),-.56,.345)*(1.-smoothstep(13.,42.,pixel_size));
    float resolve=1.-smoothstep(.0012,.0038,footprint);
    float muscle=furrow(q)*resolve;
    float brow=exp2(-8.*(q.y+.48)*(q.y+.48));
    float detail=relief*(1.+.69*mimic.x*brow)+.47*folds;
    float height=.00052*detail-.00038*muscle;
    vec2 gradient=vec2(dFdx(height),dFdy(height));
    vec3 tilt=(t0*gradient.x+t1*gradient.y)*(sign(area)/max(1.e-10,abs(area)));
    tilt*=inversesqrt(1.+21.*dot(tilt,tilt));
    // A repeat visitor has a stable pore field and complexion throughout
    // a shot. The variation is zero on both leads.
    vec4 grain=texture(skin_detail,q*(span/.028)+character.xz,-.24)-.5;

    if(part<-.5){
        color=base;
    }else if(part<.5){
        photo=clamp(portrait_uv.z,0.,1.);
        // The tightly combed hair underneath the individual guides gets
        // its fine flow from the forehead projection. Bound the blend to
        // the front of the scalp, away from hairlines and photo borders.
        float crown=smoothstep(.91,1.31,-q.y)*(1.-smoothstep(.71,1.09,abs(q.x)));
        crown*=smoothstep(.023,.081,uv.y)*(1.-smoothstep(.121,.277,mid))*(1.-photo);
        float flow=clamp((raw+.012)/(.012+mid),.56,1.73);
        atlas=mix(atlas,.68*atlas*flow+.32*min(pigment,atlas*1.72+.012),crown);
        float skin_atlas=scan_skin(atlas);
        atlas=scan_colour(atlas,detail_range*skin_atlas*(1.-crown));
        skin=mix(skin_atlas*(1.-crown),1.,photo);
        lip=p.z*photo;
        float lid=abs(p.x);
        vec2 o=(uv-pup.xy)*vec2(11.9,22.3);
        orbit=exp(-dot(o,o))*photo;
        // Suppress broad baked highlights while retaining small differences
        // in pigment and the colour of the individual lips and stubble.
        float exposure=mix(.225,.218,detail_range);
        pigment*=clamp(pow(exposure/(.050+broad),mix(.294,.375,detail_range)),mix(.76,.704,detail_range),1.37);
        pigment*=1.+.047*orbit+.509*detail-.127*muscle+.133*grain.b;
        pigment*=1.+grain.a*vec3(.142,-.103,-.154);
        float fold=exp(-94.*pow(abs(p.x-.51),2.));
        float closed=smoothstep(.57,.98,expression.z);
        float lower_lid=pow(max(.0,-p.x),4.)*closed;
        pigment*=1.-.44*pow(max(0.,p.x),7.)-.095*fold*expression.z-.35*lower_lid;
        pigment*=vec3(1.,.997,.989)+lip*vec3(.04,-.028,-.009);
        // Preserve the photographed local colour through the transition
        // from cheek to temple. At grazing angles a hard transition to a
        // small atlas island otherwise reads as a horizontal paint line.
        float edge=4.*photo*(1.-photo)*skin_atlas;
        vec3 chroma=pigment*(dot(atlas,weights)+.024)/(dot(pigment,weights)+.024);
        atlas=mix(atlas,clamp(chroma,.62*atlas,1.46*atlas),.68*edge);
        color=mix(atlas,pigment,photo);
        float cheek=exp2(-14.*(abs(q.x)-.605)*(abs(q.x)-.605)-12.*(q.y-.437)*(q.y-.437));
        float blood=photo*(cheek*(.47+.33*mimic.y)+.42*lip+.14*lid);
        color*=1.+vec3(.059,-.039,-.024)*blood;
        vec3 tint=vec3(.102,.097,.088)*character.x+vec3(.056,-.014,-.074)*character.y;
        color*=1.+photo*(tint+vec3(.089,-.053,-.036)*lip*character.z);
        // Select a few larger pigment clusters from the measured skin
        // footprint. They thin out naturally under the same mip filter.
        float flecks=smoothstep(.153,.336,.61*grain.a-.74*grain.b);
        flecks*=cheek*max(.0,character.z)*photo*resolve;
        color*=1.-flecks*vec3(.194,.276,.317);
        // Keep the nose and forehead distinct from matte cheeks, temples,
        // beards and the more reflective vermilion of the lips.
        float nose=exp2(-22.*q.x*q.x-5.*(q.y-.38)*(q.y-.38));
        float forehead=exp2(-3.9*q.x*q.x-8.3*(q.y+.52)*(q.y+.52));
        float oil=clamp(.88*nose+.64*forehead+.27*lid+.24*orbit,.0,1.);
        float natural=clamp(.553-.138*oil-.191*grain.b-.133*detail+.022*character.z,.345,.74);
        rough=mix(rough,natural,skin);
        // The individual evening makeup variant replaces the following
        // material operation. Keep its transfer point stable.
        rough=mix(rough,.39,lip);
        rough+=.11*grain.b*lip;
        spec=mix(.24,.344+.047*oil+.056*lip,skin)*(1.-.71*lid*closed);
        float below=smoothstep(.49,.81,q.y)*(1.-lip);
        float beard=scan_balance.w*below*(1.-photo)*(1.-smoothstep(.085,.232,dot(atlas,weights)));
        // The small sideburn islands lose their individual hairs much
        // earlier than the 2K front. Recover short fibres from the same
        // filtered relief as the cheeks. Never sharpen the silhouette.
        color*=1.+beard*resolve*(.728*grain.x+.522*grain.b);
        float stubble=photo*below*(1.-smoothstep(.012,.076,mid))+beard;
        rough=mix(rough,.665,stubble);
        spec=mix(spec,.19,stubble);
        vec3 pore=d*(grain.x*tangent+grain.y*bitangent)*.625;
        float porous=mix(.86*skin_atlas*(1.-crown),1.,photo);
        n=normalize(n+porous*pore-photo*tilt-.83*crown*tilt);
    }else if(part<2.5){
        eye=1.;
        pup=part<1.5?iris_left:iris_right;
        orbit=.86;
        // The middle ray follows the partner. The small opposing yaw is
        // derived from the distance to the target and actual eye spacing.
        vec2 gaze=expression.xy+vec2(part<1.5?vergence:-vergence,.0);
        vec2 axis=vec2(sin(gaze.x)*cos(gaze.y),-sin(gaze.y));
        float centre_x=part<1.5?iris_centre.x:iris_centre.y;
        float centre_y=part<1.5?iris_bias.x:iris_bias.y;
        vec2 rest_xy=(p.xy-vec2(centre_x,.0))/pup.w+vec2(.0,centre_y-.022);
        // The cornea is round even when very little of it is visible.
        // Reconstruct its normal in the head frame instead of deriving it
        // from the shrinking patch between the two animated eyelids.
        mat3 to_view=mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
        vec3 viewer=turn(vec4(-head_frame.xyz,head_frame.w),normalize(transpose(to_view)*VIEW));
        vec2 ball=rest_xy*.431;
        vec2 track=rest_xy-1.985*axis;
        vec2 lateral=viewer.xy-axis;
        // The iris lies behind the wet surface. Its apparent centre shifts
        // under the cornea at an oblique angle. The geometry already provides
        // most of the foreshortening, even in near profile.
        track-=.186*lateral;
        track+=.127*lateral*dot(track,lateral);
        float r=length(track);
        float aa=clamp(.395*length(eye_width)/pup.w,.025,.32);
        float bulge=1.-smoothstep(.81,1.48,r);
        vec3 cornea=vec3(ball,sqrt(max(.18,1.-dot(ball,ball))));
        cornea.xy+=bulge*.126*track;
        n=normalize(to_view*turn(head_frame,cornea));
        geometric=normalize(mix(geometric,n,.76));
        // Keep the colour of the scan under the lid, with a soft dark
        // rim, a warm collarette and a radial pattern fixed to the iris.
        vec2 radial=track/max(.32,r);
        vec2 it=vec2(radial.x,abs(radial.y))*clamp(r,.496,.837);
        vec3 iris=textureLod(portrait,pup.xy+it*pup.z,clamp(log2(max(pixel_size,1.)),0.,4.7)).rgb;
        iris=min(iris,vec3(.264,.284,.255));
        // Sample along the radius, without an angular seam. The collarette
        // breaks up into the same fibres as the iris, fixed to this eye.
        vec2 polar=radial*(.173+.048*r);
        vec2 fibre=textureLod(skin_detail,pup.xy+polar+character.xz,clamp(log2(aa*49.),.0,5.)).ba-.5;
        float rim=smoothstep(.737-aa,.956+aa,r+.073*fibre.y);
        float recess=.681+.649*smoothstep(-.42,.66,-track.y)-.591*rim;
        float daylight=smoothstep(.19,2.1,dot(ffm_direct.rgb,weights)*(.19+.81*sky.r));
        float pupil=mix(.331,.451,(1.-daylight)*step(.01,ffm_diffuse.a))+.018*character.z;
        float ring=r-pupil-.139-.177*fibre.y;
        float inner=exp2(-163.*ring*ring);
        iris*=vec3(1.+.226*character.x,1.+.162*character.z,1.-.207*character.x);
        iris*=1.+vec3(.226,.101,-.063)*inner+fibre.x*(1.12-.72*rim);
        iris=mix(vec3(.0032,.0027,.0025),iris*recess,smoothstep(pupil-.017-aa,pupil+.046+aa,r+.031*fibre.x));
        // The tear duct and the two lid shadows stay fixed in the socket.
        float med=part<1.5?rest_xy.x:-rest_xy.x;
        float side=smoothstep(.96,2.31,abs(med));
        float duct=smoothstep(1.66,2.19,med-.23*rest_xy.y);
        // Warm vessels thin towards the limbus. Anchor them to the globe,
        // not to the sliding shadow cast by the upper lid.
        vec2 vessel=vec2(.079*track.x,.198*track.y+.026*track.x*track.y);
        float vein=textureLod(skin_detail,vessel+pup.xy,clamp(log2(aa*44.),.0,5.)).a;
        float red=.47*side+.145*(1.-smoothstep(1.,1.43,r));
        red+=smoothstep(.692,.855,vein)*(.059+.158*side);
        vec3 white=mix(vec3(.236,.229,.226),vec3(.269,.143,.121),red);
        white=mix(white,vec3(.273,.076,.057),duct);
        float cover=(.199+.801*smoothstep(.017,.563,p.z))*(1.-.41*smoothstep(.692,1.,p.z));
        cover*=1.-.51*side;
        cover*=1.-.76*smoothstep(.28,1.,expression.z);
        color=mix(iris,.787*white,smoothstep(.926-aa,1.077+aa,r))*cover;
        // A film of tears smooths the meniscus under the lower lid.
        float meniscus=smoothstep(.842-aa*.19,.989,p.z)*smoothstep(.104,.65,cover);
        rough=.287+.148*aa-.118*bulge-.057*meniscus;
        spec=(.16+.125*bulge+.116*meniscus)*sqrt(cover);
        // The opening to the sky moves across the cornea. Integrate the
        // two reflections over a pixel to avoid star-like flashes at range.
        vec3 window_dir=mat3(VIEW_MATRIX)*vec3(sky.g*2.-1.,.55,sky.b*2.-1.);
        vec3 opening=normalize(VIEW+vec3(-.475,.283,.18)+.331*window_dir);
        vec3 half_ray=normalize(VIEW+opening);
        vec2 a=(n.xy-half_ray.xy)*1.91;
        float blur=min(.36,.116*dot(eye_width,eye_width)/(pup.w*pup.w));
        // The sharp opening sits inside a much softer reflection of the
        // skyline. Integrate both over a pixel before the eye gets small.
        vec2 portal=a*vec2(.79,1.29);
        float pin=exp2(-dot(portal,portal)/(.006+blur))*(.006/(.006+blur));
        vec2 edge=a-vec2(.171,.016);
        pin+=.39*exp2(-dot(edge,edge)/(.0017+blur))*(.0017/(.0017+blur));
        vec2 strip=a*vec2(.66,2.17);
        float sky_band=exp2(-4.4*dot(strip,strip));
        float sheen=pin*(3.75+11.7*aa)+.109*sky_band+.123*meniscus*(.52+vein);
        sparkle=vec3(.85,.935,1.)*sheen*sqrt(cover);
    }else if(part<4.5){
        color=vec3(.022,.0038,.0043)*(.72+.48*abs(p.y));mouth=1.;
    }else if(part<5.5){
        float ridge=.81+.19*smoothstep(.14,.92,p.x);
        float end=.62+.38*smoothstep(.06,.68,p.y)-.15*smoothstep(.81,1.,p.y);
        float value=(1.-.115*p.z)*(.419+.47*smoothstep(.039,.345,expression.w));
        float edge=smoothstep(.54,.94,p.y);
        color=mix(vec3(.463,.399,.326),vec3(.481,.455,.423),edge)*ridge*end*value;
        mouth=.62;
        rough=.42;
    }else if(part<6.5){
        color=vec3(.085,.012,.014);mouth=.93;
    }else if(part<7.5){
        color=vec3(.018,.009,.006)*(.5+2.*(1.-p.z)+1.2*p.x);lash=1.;
    }else if(part<8.5){
        color=pigment*(.26+.54*p.z+.17*p.x)+vec3(.003,.002,.001);lash=.93;
    }else{
        float upper=step(.0,p.y);
        color=mix(vec3(.226,.082,.065),vec3(.031,.009,.008),upper);
        tear=1.;
        sparkle=vec3(.124,.132,.149)*p.z*(1.-upper)*(1.-expression.z);
        float shut=smoothstep(.52,.96,expression.z);
        color=mix(color,vec3(.035,.013,.009),shut);
        spec=mix(.348,.044,shut);rough=mix(.23,.64,shut);
    }
    // Per-vertex exposure from the actual nose, eyelids, ears, hairline
    // and collar. Let red scatter further into the deepest recesses.
    float open=mix(dot(COLOR.rgb,vec3(.26,.41,.33)),1.,max(eye,max(mouth,lash)));
    float cavity=(1.-open);
    float pale=smoothstep(.18,.67,dot(color,weights));
    color*=.894-.125*skin-.145*pale*skin+.037*orbit;
    ALBEDO=max(color*(1.-cavity*vec3(.21,.35,.397)),vec3(.0005));
    // The thin film reflects fine texture. Scattered light samples a more
    // diffuse normal over several pores. Use that normal for probes too.
    diffuse_normal=normalize(mix(geometric,n,.382));
    vec3 smoothN=mat3(INV_VIEW_MATRIX)*diffuse_normal;
    float indirect=ffm_light(sky,smoothN);
    vec4 bounce=ffm_people(sceneP,smoothN);
    float grazing=1.-clamp(abs(dot(n,VIEW)),0.,1.);
    float scatter=skin*(.094+.209*grazing+.128*(1.-indirect))+.106*orbit;
    bounce.rgb*=(1.+vec3(1.18,.917,.71)*scatter)*(1.+.17*smoothN.y);
    // At night a fraction of the broad illumination has already scattered
    // through the tissue. Retain the local colour of the window and sky.
    float night=smoothstep(.02,.47,-ffm_direct.a);
    float diffuse_level=dot(bounce.rgb,weights);
    bounce.rgb+=vec3(.245,.062,.025)*diffuse_level*skin*night;
    IRRADIANCE=bounce;
    AO=mix(.62+.095*skin,1.,indirect)*(1.-.81*cavity);
    AO_LIGHT_AFFECT=.29;
    NORMAL=n;
    float film=wet*skin*(.49+.51*smoothstep(-.28,.6,smoothN.y));
    ROUGHNESS=clamp(rough-.134*film,.179,.87);
    SPECULAR=(spec+.044*film)*(1.-.82*(lash+mouth));
    // At the seam the original neck atlas meets the body shader. Return
    // to its direct response over the same band as the colour transition.
    // Curvature is only used on skin. Elsewhere this component is free
    // to signal how deep a tooth lies behind the moving lips.
    response=vec4(skin*(.14+.86*photo),mouth>.0?-mouth:curvature,eye+tear,.16*SPECULAR*SPECULAR);
    float reflected=mix(.422,clamp(dot(bounce.rgb,vec3(.58,1.42,.39)),.17,1.18),bounce.a);
    EMISSION=sparkle*reflected;
    SSS_STRENGTH=(.139+.1*detail_range)*skin;
    if (passer_mask>0.0 && hide_passer_pixel(FRAGCOORD.xy)) discard;
}

// GGX distribution times height-correlated visibility, with 1/pi already
// accounted for in the light's irradiance. Broaden the second lobe below
// the oily film without washing out stubble or the wet edge of an eyelid.
float microfacet(float roughness,float nl,float nv,float nh){
    float a=roughness*roughness;
    float a2=a*a;
    float den=nh*nh*(a2-1.)+1.;
    float vis=nl*sqrt((1.-a2)*nv*nv+a2)+nv*sqrt((1.-a2)*nl*nl+a2);
    return .5*a2/max(.0000001,den*den*vis);
}

void light(){
    vec3 energy=LIGHT_COLOR*ATTENUATION/PI;
    float facing=dot(diffuse_normal,LIGHT);
    // A redder penumbra on sharply curved flesh, e.g. ear, nostril or
    // eyelid. A broad, flat forehead still receives a directional light.
    vec3 width=response.x*(.49+.51*max(.0,response.y))*vec3(.253,.153,.104);
    vec3 diffuse=max(vec3(.0),(facing+width)/(1.+width));
    // Broad interreflection within the mouth softens the transition
    // from a lit incisor to its occluded neighbour under hard sunlight.
    float inside=max(.0,-response.y);
    diffuse=mix(diffuse,vec3(.35,.293,.276),.48*inside);
    float incident=max(.0,facing)*dot(energy,vec3(.27,.58,.15));
    // Keep red and orange shop lights from clipping the skin's red
    // channel while the other two channels are still in mid-tones.
    vec3 hot=mix(vec3(incident),energy*max(.0,facing),.47);
    diffuse/=1.+(.186*response.x+.141*response.z)*max(vec3(.0),hot-.62);
    // A red shop light behind the actor also reaches the unlit cheek.
    // Use this lamp's attenuation, including its shadow, for transmission.
    float through=max(.0,-facing)*response.x*(.68+.46*response.y);
    diffuse+=vec3(.068,.021,.014)*through;
    DIFFUSE_LIGHT+=energy*diffuse;

    vec3 h=normalize(LIGHT+VIEW+vec3(.00001));
    float nl=max(.0,dot(NORMAL,LIGHT));
    float nv=max(.045,dot(NORMAL,VIEW));
    float nh=clamp(dot(NORMAL,h),.0,1.);
    float f=1.-clamp(dot(VIEW,h),.0,1.);
    float fresnel=mix(response.w,.52,f*f*f*f*f);
    float lobe=microfacet(ROUGHNESS,nl,nv,nh);
    float broad=microfacet(min(.88,ROUGHNESS+.212),nl,nv,nh);
    float highlight=nl*fresnel*mix(lobe,broad,.36*response.x);
    // At low angles a broad warm glint passes through fine facial hair.
    // Use this particular source's colour, occlusion and relative angle.
    float edge=1.-nv;
    float veil=response.x*edge*edge*edge*smoothstep(.26,.86,f);
    SPECULAR_LIGHT+=energy*vec3(.049,.031,.019)*veil;
    SPECULAR_LIGHT+=energy*highlight/(1.+highlight*mix(2.24,.71,response.z));
}
