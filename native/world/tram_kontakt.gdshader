shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec4 footprint : instance_index(0);
uniform vec4 service;
uniform vec4 weather;
uniform vec4 travel;
varying vec2 point;

void vertex(){
    point=VERTEX.xz;
}
void fragment(){
    vec2 d=abs(point-vec2(0.,footprint.y))-vec2(1.11,footprint.x);
    float sd=length(max(d,vec2(.0)))+min(max(d.x,d.y),.0);
    float shade=.68*(1.-smoothstep(-.383,.534,sd));
    float side=point.x*footprint.z;
    float door=length(vec2((side+1.36)*.87,(point.y-footprint.w)*1.01));
    float spill=weather.x*(.087*(1.-smoothstep(.0,.97,abs(abs(side)-1.24)))+
        travel.x*.345*(1.-smoothstep(.09,1.26,door)));
    vec3 tint=mix(vec3(.006,.008,.009),vec3(.78,.574,.318),clamp(spill*4.,0.,1.));
    ALBEDO=tint;
    ALPHA=(shade+spill)*service.w*(1.-smoothstep(43.,81.,length(VERTEX)));
}
