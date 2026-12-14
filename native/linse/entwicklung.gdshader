shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Work on the resolved, tone-mapped image below all lettering. The small
// stationary grain is locked to the film gate, so a held frame stays still.
uniform sampler2D negative: hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D plate: source_color, repeat_disable, filter_linear;
uniform bool overlay=false;
uniform vec2 cover=vec2(1.0);
uniform vec4 subject=vec4(0.0);
uniform int stock=0;
uniform float gain=1.0;
uniform vec2 gate=vec2(1.0);

float grain(vec2 pixel){
    return fract(52.982*.997*fract(dot(pixel,vec2(.06711056,.00583715))))-.5;
}
void fragment(){
    vec2 uv=SCREEN_UV;
    vec2 axis=(uv-.5)/gate;
    float edge=dot(axis,axis);
    vec3 c=textureLod(negative,uv,.0).rgb;
    // Shift middle grey in logit space, with a shoulder for luminous signs.
    c=c*gain/(vec3(1.)+c*(gain-1.));
    if(overlay){
        // Two exposures on the same negative. Retain the highlight detail
        // of the live shot while the first picture develops in its shadows.
        vec3 first=textureLod(plate,axis*cover+.5,.0).rgb;
        float value=dot(c,vec3(.27,.65,.08));
        float reveal=1.-smoothstep(.10,.72,value);
        first=smoothstep(vec3(.051),vec3(.96),first);
        vec3 exposed=1.-(1.-c)*(1.-first*(.24+.53*reveal));
        // Dodge around the eyes in a portrait. The size of this soft mask
        // follows the projection and disappears in a pure landscape.
        float radius=length((uv-subject.xy)*subject.zw);
        float mask=subject.z>0.?mix(.13,1.,smoothstep(.27,1.21,radius)):1.;
        c=mix(c,clamp((exposed-.081)*1.084,0.,1.),mask);
    }
    float l=dot(c,vec3(.27,.65,.08));
    float low=1.-smoothstep(.06,.61,l);
    float mids=4.*l*(1.-l);
    float amount=.0;
    if(stock==1){
        c=mix(vec3(l),c,1.12);
        c=mix(vec3(.051,.052,.069),vec3(.995,.949,.844),c);
        c+=mids*vec3(.076,.03,-.028)+low*vec3(-.026,.004,.013);
        amount=.022;
    }else if(stock==2){
        float silver=dot(c,vec3(.38,.57,.05));
        silver=silver*.38+.62*smoothstep(.03,.94,silver);
        c=mix(vec3(.018,.021,.029),vec3(1.,.986,.951),silver);
        amount=.047;
    }else if(stock==3){
        c=mix(vec3(l),c,1.25);
        c+=vec3(-.055,.011,.078)*low*mids;
        c+=vec3(.101,-.035,.051)*(1.-low)*mids;
        c+=vec3(.011,.026,.067)*low;
        amount=.028;
    }else if(stock==4){
        vec2 shift=axis*edge*.043;
        c.r=mix(c.r,textureLod(negative,clamp(uv+shift,vec2(.0),vec2(1.)),.0).r,.67);
        c.b=mix(c.b,textureLod(negative,clamp(uv-shift,vec2(.0),vec2(1.)),.0).b,.67);
        c=mix(vec3(l),c,1.34);
        c+=vec3(.055,.014,.024)*mids;
        amount=.041;
    }
    if(stock>0){
        c*=1.-edge*edge*(stock==4?1.88:.84)*(1.-.78*l);
        vec2 pixel=floor(uv/SCREEN_PIXEL_SIZE);
        c+=amount*(.26+.74*mids)*(grain(pixel)+grain(pixel.yx+211.));
    }
    COLOR=vec4(clamp(c,.0,1.),1.);
}
