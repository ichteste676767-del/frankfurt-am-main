shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

// The carving and its small fittings share one opaque draw per street front.
// R and G store a normal, B the raised metal. No transparency or screen copy.
uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lamps;
uniform float wetness;
uniform vec4 hands = vec4(0.,-1.,1.,0.);
varying vec3 world_pos;
varying vec3 outward;
varying flat int part;

void vertex() {
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    outward=MODEL_NORMAL_MATRIX*NORMAL;
    part=int(COLOR.a*16.+.5);
}

float hand(vec2 p,vec2 axis,float radius,float width,float aa) {
    vec2 ends=vec2(-.15,radius);
    float along=clamp(dot(axis,p),ends.x,ends.y);
    float d=length(p-axis*along);
    float edge=width*(1.-.49*along);
    return 1.-smoothstep(edge-aa,edge+aa,d);
}

void fragment() {
    vec3 n=normalize(NORMAL);
    vec3 pixel=texture(relief,UV).rgb;
    vec3 col=texture(finish,UV).rgb;
    float metal=pixel.b;
    vec3 normal_world=normalize(outward);
    float wet=wetness*mix(.18,.75,max(.0,normal_world.y));
    // The bevels are geometry. Perturb only the finer embossed tooling.
    vec3 right=cross(dFdy(VERTEX),n),up=cross(n,dFdx(VERTEX));
    vec2 a=dFdx(UV),b=dFdy(UV);
    vec3 x=right*a.x+up*b.x;
    vec3 y=right*a.y+up*b.y;
    float scale=inversesqrt(max(1.e-19,max(dot(x,x),dot(y,y))));
    vec2 chisel=pixel.rg*2.-1.;
    n=normalize(n+scale*(x*chisel.x-y*chisel.y)*.85);
    float warmth=.52;
    vec3 glow=vec3(0.);
    if(part==4) {
        vec2 p=COLOR.rg*2.-1.;
        float aa=clamp(fwidth(p.x)+fwidth(p.y),.004,.095)*.52;
        float mark=max(hand(p,hands.xy,.63,.079,aa),hand(p,hands.zw,.93,.056,aa));
        mark=max(mark,1.-smoothstep(.078-aa,.078+aa,length(p)));
        col=mix(col,vec3(1.,.809,.385),mark);
        warmth=1.93;
        metal*=.47;
    } else {
        col*=COLOR.rgb;
        if(part==1) {
            // Grazing light picks out the rosettes even under the balcony.
            col*=.92+.19*chisel.y;
            warmth=.74+1.23*metal;
        } else if(part==2) {
            // The dark diamond lattice crosses a warm transom in a sealed door.
            float opening=(1.-smoothstep(.016,.052,col.g))*(1.-smoothstep(.015,.18,metal));
            glow+=vec3(.454,.186,.061)*opening*(.031+lamps*.89);
            warmth=.66;
        } else if(part==3) {
            warmth=.14+.46*smoothstep(.22,2.61,world_pos.y)-.32*smoothstep(9.,23.,world_pos.y);
            col*=.69+.31*smoothstep(.18,1.6,world_pos.y);
            metal*=.36;
        } else if(part==6) {
            warmth=.94;
            metal*=.63;
        } else if(part==5) {
            warmth=.84;
            metal*=.39;
        }
    }
    vec4 room=ffm_field(world_pos+normal_world*.82);
    AO=ffm_light(room,normal_world);
    IRRADIANCE=ffm_irradiance(world_pos+normal_world*.82,normal_world);
    AO_LIGHT_AFFECT=.257;
    NORMAL=n;
    ALBEDO=col*(1.-wet*.16);
    ROUGHNESS=clamp(.758-.437*metal-wet*.145,.169,.92);
    METALLIC=metal*.76;
    SPECULAR=.43;
    EMISSION=glow+col*vec3(1.,.643,.346)*warmth*lamps;
}
