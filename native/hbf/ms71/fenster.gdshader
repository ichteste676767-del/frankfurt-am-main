shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
#include "res://hbf/ms71/glanz.gdshaderinc"

varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
    vec3 p=local;
    if(journey.x+coach.x+p.x*coach.y< -238.95)discard;
    vec3 view=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
    vec3 n=vec3(0.,0.,sign(p.z));
    vec3 r=reflect(-view,n);
    float fresnel=pow(1.-abs(dot(n,view)),3.);
    vec2 q=vec2(p.x,p.y);
    vec4 film=texture(samples,q*vec2(.86,.64));
    float falloff=1.-smoothstep(3.,16.,length(VERTEX));
    float speck=film.a-.5;
    float drop=smoothstep(.812,.889,film.a)*falloff*climate.y;
    float wear=clamp(.15*speck+.011*(film.b-.5),-.05,.06)*falloff;
    r.xy+=vec2(drop*.034,speck*.006);
    bool outside=dot(n,view)>.0;
    vec3 light;
    float alpha;
    if(outside){
        light=station(p,r,.14);
        alpha=.153+.469*fresnel;
    }else{
        light=cabin_reflection(p,r,.153)*.61+vec3(.047,.085,.089);
        alpha=.062+.183*fresnel;
    }
    ALBEDO=light+vec3(.018,.035,.039);
    ALPHA=clamp(alpha+wear+.147*drop,.034,.687);
}
