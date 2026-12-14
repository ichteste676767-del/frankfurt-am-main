// The apartments face the street. Unlike a painting or a sign their
// occupants stay a fixed size in metres when the window changes width.
uniform sampler2D living : source_color, filter_linear_mipmap, repeat_disable;
uniform bool furnished_flats=false;

vec3 inhabited(vec3 room,vec2 p,vec2 size,vec2 slope,float choice,float orientation,
        float tenant,float lit,float distance_m,float aa,bool office) {
    // All four portraits are full scale, seen through the glass. The
    // horizon of the room behind them is independent of the window sill.
    bool person=!office&&choice<.161;
    float cell=person?floor(choice*24.84):office?12.+floor(choice*6.66):
        4.+floor((choice-.161)*15.38);
    float hand=orientation<.5?1.:-1.;
    float phase=orientation*61.47+tenant*24.51;
    float depth=person?.37+.34*orientation:.43+.42*tenant;
    vec2 st=p+slope*depth;
    float sill=clamp(.65*(2.76-size.y),.177,.987);
    st.y+=2.56-size.y-sill;
    st.x=(st.x-.5*size.x)*hand+1.28+size.x*.44*(tenant-.5);
    // In a tall opening suspend fittings relative to the head. Extend
    // their suspension up to the ceiling when the ray passes above it.
    if(!person&&cell!=8.&&cell!=9.&&cell!=10.)st.y=p.y+slope.y*depth+.237;
    if(person) {
        float shift=sin(TIME*.376991+phase);
        float sway=sin(TIME*.842994+phase)*.063;
        st.x+=shift*(orientation<.34?1.61:.24)+sway*(1.65-st.y);
        st.y+=.013*sin(TIME*1.633628+phase);
        // Backlight belongs to the whole room. Never slide a bright
        // rectangle through the window with the edge of a moving insert.
        room+=vec3(.113,.084,.063)*(.22+.78*lit)*(1.-smoothstep(41.,73.,distance_m));
    }
    st*=1./2.56;
    float border=min(min(st.x,1.-st.x),1.-st.y);
    float weight=(1.-smoothstep(41.,73.,distance_m))*smoothstep(.0,.046,border);
    if(weight<.003)return room;
    float lod=clamp(log2(max(1.,aa*212.)),0.,3.7);
    float guard=exp2(ceil(lod))/256.;
    vec2 tile=vec2(mod(cell,4.),floor(.25*cell));
    vec4 motif=textureLod(living,(tile+clamp(st,vec2(guard),vec2(1.-guard)))*.25,lod);
    vec3 surface=motif.rgb;
    if(person) {
        surface=room*.083+surface*.575;
    }else{
        float luminous=smoothstep(.57,.936,max(surface.r,surface.b));
        surface*=.74+luminous*(1.37*lit-.24);
        if(cell==8.||cell==9.) {
            // A soft change of programme behind an otherwise dark window.
            float tv=.92+.124*sin(phase+TIME*2.15)+.071*sin(phase+TIME*4.52);
            surface*=tv;
        }
    }
    return mix(room,surface,weight*motif.a);
}

// Pleated curtains are in front of the room but behind the glass. Treat
// both halves as one physical cloth with a varying draw and fold length.
// A few rooms over the clubs keep a coloured light in the evening.
vec3 curtains(vec3 interior,vec2 p,vec2 size,vec2 slope,float drape,float tenant,
        float owner,float aa,float neon) {
    vec2 fabric=p+slope*.157;
    float side=fabric.x/size.x-.5;
    float vertical=fabric.y/size.y;
    float pull=drape*drape*(.28+.07*side)+.049+.112*neon;
    float curve=4.*vertical*(1.-vertical);
    float edge=(.5-abs(side)-pull)*size.x+.091*curve-.035;
    float wave=fabric.x*(39.+23.*owner)+1.4*curve;
    float fade=1.-smoothstep(.008,.04,aa);
    float fold=.68+fade*(.231*cos(wave)+.092*cos(wave*2.+.72));
    float cloth=(1.-smoothstep(-aa,.017+aa,edge))*max(step(.29,owner),neon);
    vec3 linen=mix(vec3(.248,.162,.116),vec3(.633,.593,.524),tenant);
    if(tenant<.198)linen=vec3(.106,.212,.226);
    if(tenant>.819)linen=vec3(.365,.173,.137);
    vec3 silk=mix(vec3(.849,.047,.021),vec3(.652,.019,.337),drape);
    linen=mix(linen,silk*(.57+.61*curve),neon);
    return mix(interior,linen*fold,cloth*(.89+.098*neon));
}
