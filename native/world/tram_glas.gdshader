shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://world/tram_bewegung.gdshaderinc"
uniform sampler2DArray shops : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2DArray facades : source_color,filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"
uniform vec2 runoff = vec2(0.);
instance uniform float swing_axis : instance_index(2) = 1.;
varying vec3 local;
varying flat float front;
varying vec3 room;

// Each lane has its own accumulating drop and time of release. The
// downward tracks stay on the pane while slipstream pulls the tips aft.
// No screen read or extra pass is needed for an eye close to the window.
vec3 rivulet(vec2 m,float rain){
    m.x-=m.y*runoff.y*swing_axis*.012;
    float lane=floor(m.x*25.);
    float seed=fract(sin(lane*13.715)*2471.12);
    float time=runoff.x*(.27+.32*seed)*(.45+.55*rain)+seed;
    float flow=floor(time)+smoothstep(.17,.8,fract(time));
    vec2 grid=vec2(m.x*25.,m.y*5.2+flow);
    vec2 id=floor(grid);
    vec2 rnd=fract(sin(vec2(dot(id,vec2(4.21,17.1)),dot(id,vec2(9.78,23.2))))*13274.1);
    vec2 q=fract(grid)-vec2(.26+.48*rnd.x,.19+.21*rnd.y);
    q.x+=sin(m.y*33.+lane)*.026;
    vec2 drop=q*vec2(8.7,23.6);
    float r=length(drop);
    float has_water=smoothstep(.86-.46*rain,.93-.41*rain,rnd.y);
    float trail=(1.-smoothstep(.004,.038,abs(q.x)))*smoothstep(.0,.046,q.y)*(1.-smoothstep(.08,.54,q.y));
    float bead=1.-smoothstep(.35,1.,r);
    float glint=(1.-smoothstep(.12,.6,length(drop-vec2(-.24,.39))));
    return vec3(bead,.53*trail,glint)*has_water;
}

void vertex(){
    local=VERTEX;
    front=step(4.5,CUSTOM0.z);
    running_gear(VERTEX,NORMAL,CUSTOM0.w);
    room=VERTEX;
}
void fragment(){
    float distance_m=length(VERTEX);
    bool inside=!FRONT_FACING;
    if(inside){
        if(distance_m>9.)discard;
        NORMAL=-NORMAL;
    }
    float edge=1.-abs(dot(NORMAL,VIEW));
    vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 ray=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),n);
    float veil=.0;
    vec3 stream=vec3(0.);
    float wet=weather.z;
    if(wet>.018 && distance_m<17.){
        vec2 grid=vec2(local.z+local.x,local.y)*vec2(87.,61.);
        float seed=fract(sin(dot(floor(grid),vec2(42.15,59.346)))*20375.317);
        vec2 drop=fract(grid)-vec2(.5,.32+.33*seed);
        float bead=(1.-smoothstep(.052,.265,length(drop)))*step(.68,seed);
        float wiped=front*step(length(vec2(local.x,local.y-1.155)),1.322)
          *smoothstep(1.27,1.43,local.y)*(1.-smoothstep(.66,.741,abs(local.x)));
        veil=bead*(1.-wiped*.87)*wet*(1.-smoothstep(5.,17.,distance_m));
        NORMAL=normalize(NORMAL+vec3(drop*.84,.0)*veil);
        if(inside && distance_m<3.42 && front<.5){
            stream=rivulet(local.zy,wet)*smoothstep(.018,.49,wet)*(1.-smoothstep(1.37,3.42,distance_m));
        }
    }
    if(!inside){
        RADIANCE=street_reflection(world_p,ray,distance_m,.103);
    }
    float board=front*smoothstep(2.529,2.62,local.y);
    float distance_tint=smoothstep(38.,58.,distance_m);
    float opacity=.434-.109*front+.418*edge*edge-.106*weather.x;
    opacity=mix(opacity,.16+.22*edge,board);
    opacity+=distance_tint*(1.-board)*.31;
    ALBEDO=pow(COLOR.rgb,vec3(2.2));
    ROUGHNESS=.086+.057*wet+.29*veil;
    SPECULAR=.82;
    METALLIC=.23;
    if(inside){
        vec3 local_ray=transpose(mat3(MODEL_MATRIX))*ray;
        // The luminous ceiling strips appear faintly in the door glass.
        // Project the reflected eye onto their actual plane in the car.
        vec3 hit=room+local_ray*clamp((2.526-room.y)/max(.001,local_ray.y),0.,10.);
        float cove=(1.-smoothstep(.037,.095,abs(abs(hit.x)-.86)))
            *smoothstep(.075,.21,local_ray.y)*(1.-smoothstep(4.18,4.52,abs(hit.z)));
        cove*=.88+.12*smoothstep(.016,.052,abs(fract(hit.z/1.705+.5)-.5));
        float ridge=smoothstep(.35,.514,abs(UV.x-.5))+.46*smoothstep(.41,.5,abs(UV.y-.5));
        float reflection=.086+.105*weather.x+.151*edge*edge;
        opacity=reflection+.07*ridge+cove*.139+.26*stream.x+.112*stream.y;
        EMISSION=vec3(1.,.877,.671)*cove*(.391+.418*weather.x);
        EMISSION+=vec3(.768,.874,1.)*(.44*stream.z+.101*stream.y+.066*veil);
        ROUGHNESS=.142+.126*ridge+.23*veil;
        SPECULAR=.26;
        METALLIC=.07;
        ALBEDO=vec3(.121,.15,.166);
    }
    ALPHA=clamp(opacity+.19*veil,.11,.953)*service.w;
}
