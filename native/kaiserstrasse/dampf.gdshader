shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, world_vertex_coords;

// Warm vapour above the griddle, gently curling out of the roof vent.
// One small transparent batch. No particles, lights or screen texture.
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform float lamps;
varying flat vec3 source;
varying float fade;

void vertex(){
    source=CUSTOM0.yzw;
    float offset=(UV.x-.5)*CUSTOM0.x;
    vec3 side=vec3(NORMAL.z,0.,-NORMAL.x);
    vec3 centre=VERTEX-offset*side;
    vec3 to_camera=CAMERA_POSITION_WORLD-centre;
    float distance_to_camera=length(to_camera);
    vec3 across=normalize(vec3(to_camera.z+.00001,0.,-to_camera.x));
    VERTEX=centre+across*offset;
    float drift=(1.-UV.y)*(1.-UV.y);
    VERTEX.xz+=drift*CUSTOM0.x*vec2(.195,.058);
    fade=1.-smoothstep(14.,29.,distance_to_camera);
}

void fragment(){
    vec2 p=vec2(UV.x-.5,1.-UV.y);
    float t=TIME*source.x;
    float phase=source.y;
    float lift=p.y-t;
    vec2 q=vec2(p.x*1.17+phase+.036*t,lift*.548);
    vec2 a=texture(wash,q).ab-.5;
    float flow=texture(wash,q*.53+vec2(.103*t+.37,.03*t)).a;
    float curve=sin(8.*lift+phase)*.054+sin(11.*p.y-2.8*t)*.071;
    float width=.054+p.y*.182;
    float x=(p.x-(curve+a.x*.25)*(.28+p.y))/width;
    float strength=exp(-x*x)*smoothstep(.0,.13,p.y)*(1.-smoothstep(.14,.986,p.y));
    strength*=smoothstep(.075,.67,.67*flow+.58*a.y+.168);
    ALBEDO=mix(vec3(.74,.768,.79),vec3(.86,.619,.414),lamps);
    ALPHA=strength*source.z*fade;
}
