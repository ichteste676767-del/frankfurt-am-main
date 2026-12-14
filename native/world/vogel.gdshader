shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D plumage : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool pigeon=false;
uniform bool duck=false;
varying float tint;
varying float spread;
varying float wing;
mat2 rot(float a){
    float c=cos(a), s=sin(a);
    return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
    // x is shoulder excursion, y is extension. The small knot at the
    // elbow leads the wing tips. z,w steer the neck when on the ground.
    vec4 cycle=INSTANCE_CUSTOM;
    tint=COLOR.a;
    spread=cycle.y;
    wing=abs(UV2.x)>1.5 ? 1. : 0.;
    if(wing>.5){
        float side=sign(UV2.x);
        float extent=abs(VERTEX.x)/(pigeon?.27:.60);
        float stretch=smoothstep(.0,.48,cycle.y);
        float a=side*(cycle.x*(1.-.205*extent)-.118*extent*extent);
        VERTEX.x*=stretch;
        VERTEX.xy=rot(a)*VERTEX.xy;
        NORMAL.xy=rot(a)*NORMAL.xy;
        VERTEX.x+=side*(pigeon?.043:.052);
        VERTEX.y+=pigeon?.128:.209;
        VERTEX.z+=.015-.069*extent*(1.-stretch);
    }else if(UV2.x>.5){
        vec3 base=vec3(.0,.14,.055);
        VERTEX-=base;
        VERTEX.yz=rot(cycle.z)*VERTEX.yz;
        NORMAL.yz=rot(cycle.z)*NORMAL.yz;
        VERTEX.xz=rot(cycle.w)*VERTEX.xz;
        NORMAL.xz=rot(cycle.w)*NORMAL.xz;
        VERTEX+=base;
        VERTEX.z+=.014*cycle.x*(1.-cycle.y);
    }else if(pigeon && VERTEX.y<.073 && UV.y>.943){
        float foot=sign(VERTEX.x)*cycle.w*(1.-cycle.y);
        float joint=1.-smoothstep(.006,.073,VERTEX.y);
        VERTEX.z+=joint*(.027*foot-cycle.y*.083);
        VERTEX.y+=joint*(.021*max(.0,foot)+.065*cycle.y);
    }else if(duck){
        float amount=smoothstep(.085,.14,VERTEX.y);
        VERTEX.xz=rot(cycle.w*amount)*(VERTEX.xz-vec2(.0,.114))+vec2(.0,.114);
        NORMAL.xz=rot(cycle.w*amount)*NORMAL.xz;
    }
}
void fragment(){
    if(wing>.5 && spread<.022)discard;
    vec3 n=FRONT_FACING ? NORMAL : -NORMAL;
    vec3 ink=COLOR.rgb;
    if(pigeon){
        ink=texture(plumage,UV).rgb;
        if(UV.y>.492 && UV.y<.665){
            float phi=pow(1.-clamp(dot(n,VIEW),0.,1.),1.3);
            ink*=mix(vec3(.79,1.22,1.),vec3(1.47,.73,1.24),phi);
        }
        ink*=.738+.574*tint;
    }
    vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 world=mat3(INV_VIEW_MATRIX)*n;
    vec4 env=ffm_field(p);
    NORMAL=n;
    ALBEDO=ink;
    AO=.39+.61*ffm_light(env,world);
    IRRADIANCE=ffm_irradiance(p,world);
    BACKLIGHT=ink*(wing*.16);
    ROUGHNESS=duck?.52:.716;
    SPECULAR=.245;
}
