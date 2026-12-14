shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,shadows_disabled;
uniform float clock=0.;
uniform float hot=0.;
uniform float breath=0.;
void vertex() {
    // Billboard at the liquid, with a gravity-aligned rise even in hand.
    vec3 right=normalize(cross(vec3(0.,1.,0.),INV_VIEW_MATRIX[2].xyz));
    vec3 center=MODEL_MATRIX[3].xyz;
    vec3 world=center+right*VERTEX.x+vec3(0.,VERTEX.y+.088,.0);
    POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}
void fragment() {
    float t=clock;
    float y=1.-UV.y;
    float w=UV.x-.5;
    float steam=0.;
    for(int i=0;i<4;i++) {
        float a=float(i)*1.571;
        float wave=sin(y*7.-t*3.+a);
        float drift=sin(y*5.-t*1.83+a)*(.074+y*.114)+sin(11.*y-t*3.2)*.082*y;
        drift+=breath*y*.23;
        float v=(w-drift)/(.027+y*.063+.021*wave);
        steam+=exp(-v*v)*(.64+.36*sin(t*3.66-y*12.+a));
    }
    ALBEDO=vec3(1.,.91,.775);
    ALPHA=steam*.137*hot*smoothstep(.0,.07,y)*(1.-smoothstep(.12,1.,y));
}
