shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

// Dedicated to the two Römerberg fronts. In the survey COLOR.rgb already
// carries contact shade. COLOR.a is the baked lantern and uplight falloff.
uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tooling : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D ashlar : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : filter_linear_mipmap_anisotropic;
uniform float lamps;
uniform float wetness;
uniform float rough;
uniform float metalness;
uniform int surface;
varying vec3 world_pos;
varying vec3 outward;

void vertex() {
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    outward=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
    vec3 n=normalize(NORMAL);
    vec3 wn=normalize(outward);
    vec3 c=COLOR.rgb;
    vec3 w=world_pos;
    float exposure=wetness*mix(.36,1.,smoothstep(.0,.8,wn.y));
    float r=rough;
    vec2 uv=UV;
    vec2 slope=vec2(0.);
    if(surface==1 || surface==2) {
        uv*=surface==1?.72:1.;
        vec3 a=texture(finish,uv).rgb;
        if(surface==2 && wn.x>.77 && w.x<419. && w.z> -237. && w.z< -201.) {
            // Alternating red sandstone quoins and the plinth wrapping the
            // doors. The junction of the three houses is surveyed, in metres.
            float band=step(w.y,2.966);
            vec2 along=vec2(wn.z,-wn.x);
            vec2 blocks=vec2(dot(w.xz,along),-w.y);
            float corner=min(min(abs(w.z+201.6),abs(w.z+210.7)),
                             min(abs(w.z+225.3),abs(w.z+236.9)));
            float quoin=step(corner,.21+.234*mod(floor(w.y/.397),2.))*step(w.y,14.18);
            vec3 sandstone=texture(ashlar,blocks*vec2(.228,.25)).rgb;
            float dressing=max(band,quoin);
            vec3 face=mix(vec3(.47,.344,.316),vec3(.633,.428,.369),band);
            face*=.94+.14*texture(grain,blocks*.121).r;
            c*=mix(a*1.17,sandstone*face*1.45,dressing);
        } else {
            c*=a*(surface==1?1.31:1.17);
        }
        // Low-frequency mineral variation is prefiltered. No per-pixel
        // trilinear hash octaves, including on the distant roofline.
        vec3 wear=texture(grain,uv*vec2(.22,.31)).rgb;
        c*=.837+.283*wear.b-.129*smoothstep(.57,.917,wear.r);
        c*=.76+.24*smoothstep(.08,1.58,w.y);
        r+=.117*(wear.b-.56);
        slope=(texture(tooling,uv).rg*2.-1.)*(surface==2?.39:.49);
    } else {
        vec3 oak=texture(grain,uv*vec2(1.7,.95)).rgb;
        c*=.762+.398*oak.r+.093*oak.b;
        if(metalness>.38)c*=.78;
        slope=(oak.gb-.5)*vec2(.265,.099);
        r+=.17*(oak.r-.46);
    }
    vec3 right=cross(dFdy(VERTEX),n),up=cross(n,dFdx(VERTEX));
    vec2 a=dFdx(uv),b=dFdy(uv);
    vec3 x=right*a.x+up*b.x;
    vec3 y=right*a.y+up*b.y;
    float scale=inversesqrt(max(1.e-19,max(dot(x,x),dot(y,y))));
    n=normalize(n+scale*(x*slope.x-y*slope.y));
    vec4 room=ffm_field(w+wn*.82);
    AO=ffm_light(room,wn);
    IRRADIANCE=ffm_irradiance(w+wn*.82,wn);
    AO_LIGHT_AFFECT=.257;
    NORMAL=n;
    ALBEDO=max(vec3(.0005),c*(1.-exposure*.17));
    ROUGHNESS=clamp(r-exposure*.242,.065,.982);
    METALLIC=metalness;
    SPECULAR=.36;
    EMISSION=c*COLOR.a*lamps*vec3(1.,.563,.303);
}
