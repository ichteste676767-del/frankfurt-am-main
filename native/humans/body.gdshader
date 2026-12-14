shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
#include "res://fx/innenlicht.gdshaderinc"
#include "res://humans/haut.gdshaderinc"


uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D skin_detail : filter_linear_mipmap_anisotropic, repeat_enable;
// Only bound by the two playable leads. RGB is a fitted albedo, A the
// finish. Zero leaves the scan untouched, including the salon hairline.
uniform sampler2D garment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D textile : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool dressed = false;
uniform bool use_normal = false;
uniform bool use_rough = false;
uniform bool tailored = false;
instance uniform vec3 top_tint = vec3(1.0);
instance uniform vec3 bottom_tint = vec3(1.0);
instance uniform float wet = 0.0;
instance uniform vec4 hem_anchor = vec4(0.0);
instance uniform vec4 hem_motion = vec4(0.0);
varying vec4 cloth;
varying float drape_roughness;
varying vec3 part;
varying vec4 panel;

// Each tailored panel is expressed in metres relative to the elbow, cuff,
// knee or ankle. Wrinkles remain attached when an arm swings or folds.
float pleat(float t) {
    float underside=1.48*(t+.95);
    return exp2(-1.6*t*t)-.72*exp2(-underside*underside);
}
float folds(vec4 cut,vec4 mask){
    float x=cut.x,y=cut.y,z=cut.z,w=cut.w;
    float wave=.007*sin(x*35.+1.8)+.005*sin(z*57.);
    float inner=smoothstep(-.044,.045,z+.28*x);
    float elbow=pleat((y+.039-.41*x+wave+.37*z)*45.)
               +.77*pleat((y-.026+.53*x+wave-.34*z)*39.);
    float cuff=.63*pleat((w-.076+.46*z+wave)*45.)+.44*pleat((w-.124-.21*x)*52.);
    float knee=pleat((y+.044+.36*x-.23*z+wave)*36.)
              +.68*pleat((y-.011-.32*x+.34*z+wave)*38.)
              +.41*pleat((y-.083+.39*x)*31.);
    float hem=.72*pleat((w-.104+.4*x+wave)*37.)+.53*pleat((w-.164-.34*z+wave)*45.);
    float leg=(hem+knee*(1.-.72*inner))*smoothstep(.10,.24,w-y);
    return mask.x*(mask.y*(cuff+elbow*(.43+.58*inner))+leg*mask.z)
          *smoothstep(.023,.055,w)*smoothstep(-.76,-.68,z);
}

void vertex() {
    // The two leads have aPart only. In both formats its Y component
    // protects skin, head and footwear. X separates trousers from jacket.
    part = tailored ? CUSTOM3.xyz : CUSTOM0.xyz;
    cloth = tailored ? CUSTOM0 : vec4(1.-CUSTOM0.y,0.,CUSTOM0.x,1.);
    drape_roughness = tailored ? CUSTOM2.w*.27 : 0.;
    panel=tailored?CUSTOM1:vec4(0.);
    if (hem_anchor.w>0.) {
        // Deform the skinned panel, in metres relative to the waist.
        // Taper before the waistband, hip seam, cuffs and shoulder yoke.
        vec3 p=VERTEX-hem_anchor.xyz;
        float flank=1.-smoothstep(.162,.233,abs(p.x));
        float back=1.-smoothstep(.157,.218,abs(p.z));
        float border=flank*back*cloth.x;
        float lift=smoothstep(.011,.097,p.y)*(1.-smoothstep(.131,.329,p.y));
        float tension=hem_motion.w;
        vec3 slack=hem_motion.xyz+vec3(p.z,-.47*p.x,-p.x)*tension;
        float fold=46.*p.y+8.*p.z+12.*p.x+18.*tension*p.x;
        float fullness=.18*hem_motion.y+.12*slack.z+(.023*tension)*p.x;
        float loose=border*lift;
        VERTEX+=loose*(slack+NORMAL*(fullness*sin(fold)));
        // Turn the fabric normal with the moving fold so highlights
        // follow the cloth through a camera pan.
        vec3 grad=vec3(12.+18.*tension,46.,8.)*(loose*fullness*cos(fold));
        NORMAL=normalize(NORMAL-(grad-NORMAL*dot(NORMAL,grad)));
    }
    if(COLOR.a<.99)
        VERTEX+=NORMAL*((255.*COLOR.a-127.)/78000.);
}

#include "res://humans/nahgrenze.gdshaderinc"
void fragment() {
    vec3 n=normalize(NORMAL);
    vec3 color=texture(diffuse_map,UV,-.34).rgb;
    float weave=clamp(cloth.x,0.,1.);
    float leg=clamp(cloth.z,0.,1.);
    vec3 weights=vec3(.213,.715,.072);
    float value=dot(color,weights);
    float dark=1.-smoothstep(.012,.11,value);
    float scalp=part.y*(1.-part.x)*dark;
    float skin=part.y*(1.-part.x)*(1.-dark);
    vec4 stock=vec4(0.);
    float worn=0.;
    if(dressed){
        stock=texture(garment,UV,-.28);
        worn=smoothstep(.094,.22,stock.a);
        skin*=1.-worn;
        scalp*=1.-worn;
    }
    float warm=scan_skin(color)*portrait_weight(VERTEX);
    if(!tailored){
        float neck=part.z*warm*smoothstep(.094,.221,color.g)*smoothstep(-.012,.045,color.g-color.b);
        neck*=1.-worn;
        weave*=1.-neck;
        skin=max(skin,neck);
    }
    float exposed=skin*warm*(1.-weave);
    float crease=0.;
    float rough=.78+drape_roughness;
    if(use_rough){
        float finish=texture(rough_map,UV).g;
        rough=mix(mix(.55,.74,leg),finish,.42);
    }

    // Keep relief on the animated UV islands. Only resolve individual
    // threads while they span several pixels, including at grazing angles.
    vec2 tx=dFdx(UV),ty=dFdy(UV);
    float footprint=max(length(tx),length(ty));
    float resolved=1.-smoothstep(.00047,.00123,footprint);
    vec2 yarn=UV*vec2(2450.,2760.);
    float fibres=.47*sin(yarn.x+.47*yarn.y)+.41*sin(yarn.y-.82*yarn.x);
    float pile=mix(fibres,sin(yarn.x+.52*yarn.y),leg)*resolved*weave*(1.-worn);
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec3 right=cross(dy,n),up=cross(n,dx);
    float area=dot(dx,right);
    float close=1.-smoothstep(4.,12.,length(VERTEX));
    float fabric_height=.0;

    if(use_normal){
        // The extra mip separates broad dye colour from the folds and
        // stitches recorded in the source. Bound it at atlas boundaries.
        float base=dot(textureLod(diffuse_map,UV,5.).rgb,weights);
        float local=clamp((value-base)/(.014+base),-.42,.48);
        crease=local*(1.-smoothstep(.006,.021,footprint))*weave*(1.-worn);
        vec3 tangent=right*tx.x+up*ty.x,bitangent=right*tx.y+up*ty.y;
        float scale=inversesqrt(max(1.e-18,max(dot(tangent,tangent),dot(bitangent,bitangent))));
        vec2 bump=texture(normal_map,UV).xy*2.-1.;
        bump*=mix(.45-.29*exposed,.88,weave);
        bump+=vec2(.073,.036)*pile;
        n=normalize(n+scale*(tangent*bump.x-bitangent*bump.y));
    }else if(tailored){
        // Recover material relief from the local dye variation as well
        // as the measured drape. Never emboss printed logos at a distance.
        float base=dot(textureLod(diffuse_map,UV,3.8).rgb,weights);
        float local=clamp(log2((value+.022)/(base+.022)),-.62,.52);
        float fold=folds(panel,cloth);
        crease=(.52*local*weave+.204*fold)*close;
        fabric_height=(.0037*fold+.00136*local*weave+.000094*pile)*close;
        vec3 tilt=(right*dFdx(fabric_height)+up*dFdy(fabric_height))*sign(area)/max(abs(area),1.e-10);
        n=normalize(n-tilt*inversesqrt(1.+5.36*dot(tilt,tilt)));
    }

    if(dressed){
        // The small tile resolves pebbled leather, denim twill, felt and
        // combed satin. The hardware mip chain suppresses the grain as
        // soon as it is too small to resolve. No screen-space noise.
        float finish=stock.a;
        vec4 micro=texture(textile,UV*9.,-.14)-.5;
        float smooth_grain=mix(micro.a,micro.r,smoothstep(.395,.49,finish));
        float yarn_height=mix(micro.b,micro.g,leg);
        float grain=mix(smooth_grain,yarn_height,smoothstep(.55,.735,finish));
        // Hard, polished threads sit proud of dull cloth. Limit the
        // slope at chart boundaries, and on the smallest triangles.
        float depth=.00242*finish-.00043*grain;
        vec3 slope=(right*dFdx(depth)+up*dFdy(depth))*(sign(area)/max(abs(area),1.e-10));
        n=normalize(n+slope*(worn*inversesqrt(1.+6.*dot(slope,slope))));
        pile+=worn*grain*1.18;
        rough=mix(rough,finish-.144*grain,worn);
    }

    // The scanned jacket has a median linear reflectance of .012.
    // Preserve the dye hue and cavities while restoring fibre scatter.
    float fibre=tailored?.046:mix(.167,.074,leg);
    vec3 dye=mix(vec3(.94,.97,1.),color/max(.006,value),.48);
    vec3 fabric=color+dye*(dark*fibre*sqrt(value));
    if(tailored){
        fabric=mix(fabric,vec3(clamp(sqrt(value),.11,1.)),.09);
    }
    color=mix(color,fabric*mix(top_tint,bottom_tint,leg),weave);
    color=mix(color,stock.rgb*mix(top_tint,bottom_tint,leg),worn);
    weave=max(worn,weave);
    color*=1.+.79*crease+.104*pile;
    // Continue the face's surface film down the neck. Use the sewn atlas
    // so the pattern follows a turning head and the stretching tendons.
    // Skip fully covered pixels and minified skin, including on the crowd.
    color=scan_colour(color,exposed);
    float finish_skin=.0;
    if(exposed>.001&&close>.0){
        vec4 grain=textureGrad(skin_detail,UV*27.,tx*27.,ty*27.)-.5;
        float strength=exposed*close;
        color*=1.+strength*(vec3(.092,-.069,-.101)*grain.a+.112*grain.b);
        vec3 t=right*tx.x+up*ty.x,b=right*tx.y+up*ty.y;
        float inv=sign(area)*inversesqrt(max(1.e-19,max(dot(t,t),dot(b,b))));
        n=normalize(n+strength*.182*inv*(t*grain.x+b*grain.y));
        finish_skin=.059*strength*grain.b;
    }
    float hollow=1.-dot(COLOR.rgb,vec3(.39,.35,.26));
    color*=1.-hollow*mix(.30,.19,weave);
    vec3 sceneP=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 worldN=mat3(INV_VIEW_MATRIX)*n;
    vec4 sky=ffm_field(sceneP);
    float indirect=ffm_light(sky,worldN);
    float grazing=1.-clamp(abs(dot(n,VIEW)),0.,1.);
    float sheen=grazing*grazing*(.5+.5*indirect)*(1.-.62*wet);
    float nap=smoothstep(.48,.84,rough);
    color+=vec3(.022,.024,.027)*sheen*weave*mix(1.,.63+nap*1.10,worn);
    color+=vec3(.008,.006,.005)*scalp*(.55+sheen);
    float bright=smoothstep(.23,.89,dot(color,weights));
    // The collar shares its texture and skin reflectance with the edge
    // of the portrait. Preserve pale fabric when adapting the exposed skin.
    color*=1.-.235*weave*bright-skin*(.152+.137*bright)-exposed*(.074+.225*bright);
    // Exposed shoulders collect more water than the undersides of sleeves.
    // Keep this in world space so turning the camera cannot wet a jacket.
    float damp=wet*(.63+.37*smoothstep(-.4,.34,worldN.y));
    float soak=1.+worn*(.44*nap-.245);
    ALBEDO=color*mix(vec3(.94,.93,.92),vec3(.65,.665,.71),damp*weave*soak);
    vec4 bounce=ffm_people(sceneP,worldN);
    // Orient the broad sky contribution with the actual perturbed folds.
    float opening=dot(worldN.xz,sky.gb*2.-1.);
    bounce.rgb*=1.+weave*(.28*worldN.y+.18*opening);
    bounce.rgb*=(1.+skin*vec3(.137,.099,.075))*(1.+skin*.15*worldN.y);
    IRRADIANCE=bounce;
    AO=mix(.65,1.,cloth.a)*mix(.58,1.,indirect)*(1.-.72*hollow);
    AO_LIGHT_AFFECT=.28;
    ROUGHNESS=clamp(mix(.68-.14*skin-.10*scalp,rough,weave)-damp*mix(.124,.231,weave)-.12*crease+.068*pile-finish_skin,.325-.064*worn,.93);
    SPECULAR=mix(mix(.31,mix(.384,.325,leg),weave),mix(.465,.286,nap),worn)+.032*damp;
    SSS_STRENGTH=.174*exposed;
    NORMAL=n;
    if (passer_mask>0.0 && hide_passer_pixel(FRAGCOORD.xy)) discard;
}
