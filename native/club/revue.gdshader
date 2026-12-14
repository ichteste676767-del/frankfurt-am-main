shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
#include "res://club/portraet_haut.gdshaderinc"

// Keep the local stage models' actual satin, straps, corset lacing, pumps,
// jewellery and shoulders. The fitted opaque shorts share the body weights.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 silk : source_color;
uniform int cut;
instance uniform vec3 tail;
instance uniform vec3 left_cuff;
instance uniform vec3 right_cuff;
varying vec3 rest;
varying float hand;

void vertex(){
    rest=CUSTOM0.xyz;
    hand=max(-CUSTOM0.w,0.);
    VERTEX+=max(CUSTOM0.w,.0)*tail;
    float cuff=smoothstep(.486,.511,abs(rest.x))*(1.-smoothstep(.525,.545,abs(rest.x)));
    VERTEX+=(rest.x>0.?left_cuff:right_cuff)*cuff*.12*(1.-step(.5,hand));
}

float piping(float d,float w){
    float px=max(fwidth(d)*.54,.0004);
    return 1.-smoothstep(w-px,w+px,abs(d));
}

void fragment(){
    vec3 n=normalize(NORMAL);
    float edge=pow(1.-clamp(dot(n,VIEW),0.,1.),2.);
    vec3 photo=texture(atlas,UV).rgb;
    float x=abs(rest.x),y=rest.y,z=rest.z;
    vec3 color=photo*vec3(.94,.89,.86);
    float metal=.0,rough=.57;
    // The local atlas is already dressed. Separate the colour of the woven
    // top from the skin beside it, retaining the original sewn borders.
    float colour=cut==1?photo.g-max(photo.r,photo.b):photo.r-photo.g*2.15;
    float satin=smoothstep(.008,.123,colour);
    if(cut==2)satin=smoothstep(.025,.19,photo.b-photo.g);
    float bodice=smoothstep(1.11,1.18,y)*(1.-smoothstep(1.36,1.45,y))*(1.-smoothstep(.145,.195,x));
    if(cut==3)bodice=smoothstep(.94,1.03,y)*(1.-smoothstep(1.26,1.34,y))*(1.-smoothstep(.166,.21,x));
    float trim=clamp(bodice*satin,0.,1.);
    float pump=1.-smoothstep(.133,.217,y);
    float heel=cut==1?.36:.71;
    float gloss=max(trim,heel*pump);
    if(cut==2){
        // Jade's sleeveless black stage trousers have sewn-in purple ribbons.
        float fabric=max(1.-smoothstep(1.31,1.39,y),bodice)*(1.-smoothstep(.18,.242,x));
        color=mix(color,photo*vec3(.59,.66,.82),fabric);
        color+=silk.rgb*satin*fabric*.23;
        gloss=max(gloss,fabric*(.18+.65*satin));
    }
    if(cut==3){
        float stocking=smoothstep(.119,.18,y)*(1.-smoothstep(.873,.895,y));
        color=mix(color,photo*vec3(.29,.25,.285)+vec3(.009,.005,.009),stocking);
    }
    // A continuous front and back panel on the hips. Its cut and border
    // stay in bind space through the entire performance, including squats.
    float upper=y-(cut==3?.992:cut==1?1.013:.987)-.039*smoothstep(.05,.16,x);
    float lower=y-(cut==3?.837:.828)-.085*smoothstep(.079,.211,x);
    // Raise the sides only. The opaque rear panel curves under the seat.
    lower+=.03*(1.-smoothstep(-.067,-.01,z))*(1.-smoothstep(.085,.18,x));
    upper+=.017*(1.-smoothstep(.04,.152,x));
    float shorts=step(.0,lower)*(1.-step(.0,upper))*(1.-step(.253,x));
    if(cut==2)shorts=0.;
    float hem=max(piping(upper+.008,.003),piping(lower-.008,.0025));
    float lacing=piping(upper+.016,.0018)+piping(lower-.015,.0016);
    float side_seam=piping(x-.157+.27*upper,.002);
    float brocade=0.5+.5*cos((x+.21*y)*163.+.9*sin(y*76.));
    float panel_glint=piping(abs(upper+.052)+.51*abs(x-.17)-.046,.0016);
    float panel=smoothstep(.126,.184,x);
    vec3 velvet=silk.rgb*(.54-.25*panel)+vec3(.012,.006,.014);
    velvet*=.88+.079*sin(114.*y+3.*sin(z*33.)+x*18.);
    velvet*=.89+.31*brocade;
    velvet+=.044*silk.rgb*(.5+.5*cos((x-.5*y)*351.));
    if(cut==1)velvet=mix(velvet,vec3(.012,.02,.031),smoothstep(.14,.155,x)*.57);
    if(cut==3)velvet=mix(velvet,vec3(.006,.003,.008),.53+.25*panel);
    velvet+=edge*(silk.rgb*.12+vec3(.015,.009,.017));
    // Tiny gold studs move with the seams rather than swimming in screen space.
    vec2 weave=vec2(atan(rest.x,rest.z+.00001)*8.,y*43.);
    weave.x+=.5*mod(floor(weave.y),2.);
    float footprint=max(length(dFdx(weave)),length(dFdy(weave)));
    float studs=(1.-smoothstep(.045,.157,length(fract(weave)-.5)))*(1.-smoothstep(.32,.92,footprint));
    float gems=studs*(.55*shorts+trim)*smoothstep(.11,.64,edge+.34*abs(n.y));
    if(cut==3){
        float luminance=dot(color,vec3(.3,.55,.15));
        color=mix(color,silk.rgb*(.18+2.35*luminance),.84*trim);
    }
    color=mix(color,velvet,shorts);
    float polish=smoothstep(.06,.22,hand)*(1.-smoothstep(.54,.77,hand));
    float bracelet=smoothstep(1.34,1.66,hand);
    float finger=smoothstep(.72,.93,hand)*(1.-bracelet);
    float crease=smoothstep(1.11,1.22,hand)*(1.-smoothstep(1.22,1.33,hand));
    float warmth=.5+.5*cos(31.*rest.x+8.*rest.z);
    color*=mix(vec3(1.),vec3(1.024,.945,.928)*(.94+.068*warmth),finger);
    color*=1.-.137*crease;
    vec3 lacquer=mix(vec3(.18,.009,.025),silk.rgb,.37);
    color=mix(color,lacquer,polish*.91);
    gloss=max(gloss,polish);
    color*=mix(vec3(1.),vec3(1.045,.941,.923),smoothstep(1.,1.06,hand)*(1.-bracelet));
    float thread=clamp((hem+.43*lacing+.29*side_seam+.57*panel_glint)*shorts+bracelet+gems,0.,1.);
    // The top tint follows fabric already identified in the costume atlas.
    float luma=dot(color,vec3(.28,.61,.11));
    color=mix(color,silk.rgb*(.24+2.65*luma),.55*trim);
    float garter=piping(y-.752-.017*cos(33.*x),.007);
    if(cut==3){
        color=mix(color,vec3(.012,.006,.014),garter*.95);
        thread=max(thread,.52*garter*piping(x-.118,.012));
    }
    color=mix(color,vec3(.67,.362,.129),thread);
    metal=clamp(.65*thread+.082*gloss,0.,.78);
    rough=mix(.57,.35,gloss);
    rough=mix(rough,.322-.068*panel+.048*brocade,shorts);
    // The scan includes the shoulder straps, stockings and hair. Restrict
    // the skin response to exposed regions and the fitted hand patches.
    float flesh=smoothstep(.029,.125,photo.r)*smoothstep(.007,.042,photo.r-photo.g);
    flesh*=smoothstep(.011,.059,photo.g)*smoothstep(-.013,.027,photo.g-photo.b);
    if(cut==3)flesh*=smoothstep(.89,.97,y);
    float neckline=smoothstep(1.423,1.475,y);
    flesh=mix(flesh,.53,neckline);
    float skin=mix(flesh,1.,step(.05,hand))*(1.-max(max(gloss,thread),shorts));
    skin*=1.-smoothstep(.06,.17,polish);
    float crown=smoothstep(1.61,1.654,y)*(1.-smoothstep(.107,.143,x));
    skin*=1.-crown;
    vec2 st=(rest.xy+rest.z*vec2(.561,-.373))*PORE_SCALE;
    float pixel=256.*max(length(dFdx(st)),length(dFdy(st)));
    float fade=1.-smoothstep(1.7,6.,pixel);
    float coverage=pore_weight(st,VERTEX);
    vec4 grain=(texture(pores,st)-.5)*coverage;
    vec4 patch=(texture(pores,st*.316+.29)-.5)*coverage;
    float hollow=clamp(1.-dot(COLOR.rgb,vec3(.36,.44,.2)),.0,1.);
    float shade=dot(photo,vec3(.25,.6,.15));
    float coarse=dot(textureLod(atlas,UV,3.8).rgb,vec3(.25,.6,.15));
    float fine=clamp(log2((shade+.058)/(coarse+.058)),-.5,.51);
    vec3 surface=skin_relief(n,VERTEX,st,grain.xy*.32*fade,.00018*fine*fade*(1.-neckline));
    color*=mix(vec3(1.),skin_tone(grain,patch,fade),skin);
    color*=1.+skin*(1.-neckline)*.086*fine*fade;
    color*=1.-hollow*mix(vec3(.153),vec3(.121,.173,.192),skin);
    NORMAL=normalize(mix(n,surface,skin));
    AO=1.-.68*hollow;
    AO_LIGHT_AFFECT=.27;
    BACKLIGHT=skin*vec3(.023,.011,.008);
    SSS_STRENGTH=.112*skin;
    rough=mix(rough,.528+.106*grain.a-.064*grain.b-.041*fine,skin*(1.-neckline));
    ALBEDO=color;
    SPECULAR=mix(.27+.14*max(thread,gloss)+.032*skin-.024*neckline,.115,crown);
    ROUGHNESS=mix(mix(mix(rough,.228,thread),.164,polish),.687,crown);
    METALLIC=metal;
    float sheen=(.024+.065*edge)*max(shorts,gloss);
    EMISSION=color*(.021+sheen)+gems*vec3(1.65,.91,.38);
}
