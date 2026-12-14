shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, skip_vertex_transform;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 burst; // elapsed seconds, energy, daylight
uniform float drift;
varying flat vec4 spray;
varying flat vec2 noise_offset;

void vertex() {
    vec4 r=INSTANCE_CUSTOM;
    bool mist=INSTANCE_ID<56;
    bool bead=INSTANCE_ID>=184;
    float sign_x=(INSTANCE_ID%2==0)?1.:-1.;
    float power=sqrt(burst.y);
    float t=burst.x-.124*r.w*r.w;
    float time=max(.0,t);
    float spread=time/(1.+.67*time);
    float speed=(3.1+5.88*r.z)*power;
    float height=(3.15+4.74*r.y)*power;
    if(mist)height*=.79;
    vec3 initial=vec3(sign_x*(.22+.43*r.x),.096,.18+.21*r.z);
    vec3 velocity=vec3(speed*sign_x+drift,height,(.57+3.46*r.x)*power);
    vec3 p=initial+velocity*vec3(spread,time,spread)-vec3(.0,4.905*time*time,.0);
    vec3 motion=velocity*vec3(1.,1.+.67*time,1.)-vec3(.0,9.81*time,.0);
    vec2 along=(mat3(MODELVIEW_MATRIX)*motion).xy;
    along/=max(.01,length(along));
    vec2 across=vec2(along.y,-along.x);
    float size=power*(.57+.65*r.w);
    float width=(bead?.017:mist?.21+.39*time:.061)*size;
    float length_m=(bead?.043:mist?.40+.31*time:.157)*size;
    vec3 view=(MODELVIEW_MATRIX*vec4(p,1.)).xyz;
    view.xy+=2.*(VERTEX.x*width*across+VERTEX.y*length_m*along);
    VERTEX=view;
    float alpha=smoothstep(.0,.049,t)*smoothstep(-.04,.18,p.y);
    alpha*=1.-smoothstep(.24,1.56,time);
    alpha*=smoothstep(.35,1.1,-view.z);
    spray=vec4((mist?.38:bead?.87:.72)*alpha,r.w,bead?1.:0.,mist?1.:.0);
    noise_offset=r.xz+vec2(.17*time,-.28*time);
}

void fragment() {
    vec2 p=2.*UV-1.;
    float rim=1.-dot(p,p);
    if(rim<=.0||spray.x<.006)discard;
    float froth=1.;
    if(spray.z<.5){
        vec2 st=noise_offset+UV*mix(.18,.39,spray.w);
        vec3 n=texture(grain,st).rgb;
        froth=smoothstep(.23,.71,.64*n.b+.36*n.g+.15*rim);
    }
    vec3 light=mix(vec3(.067,.098,.126),vec3(.82,.93,.97),burst.z);
    ALBEDO=light*(.66+.23*spray.y+.24*froth);
    ALPHA=spray.x*froth*smoothstep(.0,.86-.45*spray.z,rim);
}
