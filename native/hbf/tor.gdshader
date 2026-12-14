shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://hbf/tor.gdshaderinc"

void fragment() {
    vec3 n=FRONT_FACING?world_n:-world_n;
    vec3 axis=mat3(MODEL_MATRIX)[0];
    vec3 across=mat3(MODEL_MATRIX)[2];
    float head=abs(dot(n,axis));
    float outward=smoothstep(.04,.43,stock.x);
    float y=stock.y;
    float low=1.-smoothstep(.06,.31,y);
    float damp=climate.y*outward*(.19+.57*low);
    float night=1.-smoothstep(.075,.897,climate.x);
    float distance_m=length(VERTEX);
    vec2 p=abs(n.y)>.62?stock.zx:(head>.62?stock.zy:stock.xy);
    vec4 wear=texture(patina,p*vec2(.55,.38));
    vec4 brush=texture(patina,p*vec2(.41,2.13));
    float close=1.-smoothstep(6.,22.,distance_m);
    float grit=close*(brush.b-.5);
    float stain=smoothstep(.6,.95,wear.a+.121*low);
    vec3 base=COLOR.rgb;
    base*=1.+.117*grit-.094*stain-.15*low-.063*damp;
    float rough=finish.x+.077*grit+.089*stain-.093*damp;
    float metal=finish.y;
    vec3 glow=vec3(0.);
    if(finish.z< -1.5) {
        // The small destination plates have raised lettering on enamel.
        base=texture(print_mask,UV).rgb;
        glow=base*(.38+1.26*night);
    }else if(finish.z<-.5){
        float sensor=smoothstep(.0,.14,slide);
        base=mix(vec3(.29,.084,.013),vec3(.041,.61,.29),sensor);
        glow=base*(1.91+sensor);
    }else if(finish.z>.0){
        glow=base*finish.z*(.33+1.18*night);
    }else{
        n=normalize(n+(across*(brush.r-.5)+vec3(0.,brush.g-.5,0.))*(.026+.037*low)*close);
        float edge=pow(1.-clamp(dot(n,normalize(CAMERA_POSITION_WORLD-world_p)),.0,1.),3.);
        // Concealed light above the sill reflects in the chamfered
        // arrises. Broad indirect fill reaches the inside of the rebate.
        float lip=.12+.74*max(n.y,.0)+.21*head+.22*edge;
        float falloff=1./(1.+2.24*pow(abs(y-2.73),2.));
        vec3 pool=vec3(1.,.679,.347)*(.052+.372*lip*falloff);
        glow=base*(pool*(.75+night)+vec3(.081,.109,.127)*(.7+.24*(1.-outward)));
        glow+=vec3(.17,.13,.084)*metal*edge*(.44+.4*night);
    }
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ALBEDO=base;
    METALLIC=metal;
    ROUGHNESS=clamp(rough,.115,.96);
    SPECULAR=.43;
    EMISSION=glow;
    AO=.98-.13*low;
}
