shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D opaque_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform mat4 hall_inverse;
uniform vec3 sun;
uniform vec4 sky;
varying flat vec3 eye;
void vertex(){
    eye=(hall_inverse*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}
// Integral along the camera ray clipped to both the opaque scene and a
// bundle of parallel rays through a sky panel. No depth sorting of cones,
// no per-pixel march and no fog inside the car when the viewer walks past.
float chord(vec2 a,vec2 v,float far_t,float mid_y,float rise,float width){
    float inv=1./max(.0001,dot(v,v));
    float t=-dot(a,v)*inv;
    vec2 gap=a+v*t;
    float fill=max(.0,1.-dot(gap,gap)/(width*width));
    float span=width*sqrt(fill*inv);
    float lo=max(.067,t-span),hi=min(far_t,t+span);
    float y=mid_y+.5*(hi+lo)*rise;
    float height=smoothstep(.35,6.6,y)*(1.-smoothstep(17.2,28.6,y));
    return fill*fill*min(max(hi-lo,.0),width*4.)*(.44+.56*height);
}
void fragment(){
    float depth=textureLod(opaque_depth,SCREEN_UV,.0).r;
    vec4 projected=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
    vec3 reach=mat3(hall_inverse*INV_VIEW_MATRIX)*(projected.xyz/projected.w);
    float end=length(reach);
    vec3 ray=reach/max(.001,end);
    // Always stop on the interior masonry even off the ends of the depth
    // buffer. This also keeps particles outside the pedestrian entrance.
    vec3 wall=mix(vec3(-238.8,.92,-26.44),vec3(-56.05,32.59,26.44),step(vec3(.0),ray));
    vec3 limits=(wall-eye)/(ray+vec3(.0000001));
    float far_t=min(end,min(limits.x,min(limits.y,limits.z)));
    vec2 slant=sun.xz/max(.667,sun.y);
    vec2 a=eye.xz-(eye.y-.92)*slant;
    vec2 v=ray.xz-ray.y*slant;
    float amount=chord(a-vec2(-67.91,2.38),v,far_t,eye.y,ray.y,3.196);
    amount+=.72*chord(a-vec2(-73.12,5.49),v,far_t,eye.y,ray.y,1.336);
    amount+=.91*chord(a-vec2(-82.33,-2.61),v,far_t,eye.y,ray.y,2.929);
    amount+=.61*chord(a-vec2(-96.71,3.31),v,far_t,eye.y,ray.y,3.184);
    amount+=.81*chord(a-vec2(-111.12,-6.34),v,far_t,eye.y,ray.y,4.35);
    float low=1.-smoothstep(.06,.597,sun.y);
    float forward=pow(max(.0,dot(ray,sun)),3.);
    vec3 hue=mix(vec3(.981,.89,.73),vec3(1.,.488,.153),low);
    float level=sky.x*(1.-.976*sky.w)*smoothstep(.005,.126,sun.y);
    float shed=smoothstep(-202.,-129.,eye.x)*(1.-smoothstep(-60.53,-56.14,eye.x));
    shed*=1.-smoothstep(24.6,26.44,abs(eye.z));
    ALBEDO=hue;
    ALPHA=clamp(amount*level*shed*(.0136+.014*forward+.007*low),.0,.326);
}
