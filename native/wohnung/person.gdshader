shader_type spatial;
render_mode unshaded,shadows_disabled,fog_disabled,depth_draw_never;
// A solid clear colour retains the skin shader. Remove it per texel before
// interpolation to avoid a green fringe on hair or on the mirror's rim.
uniform sampler2D portrait : source_color,filter_nearest,repeat_disable;
uniform bool circle=true;
vec4 cutout(ivec2 p){
    vec3 c=texelFetch(portrait,p,0).rgb;
    float m=(c.g>.97&&c.r+c.b<.002)?0.:1.;
    return vec4(c*m,m);
}
void fragment(){
    vec2 s=UV-.5;
    if(circle&&dot(s,s)>.247)discard;
    vec2 dims=vec2(textureSize(portrait,0));
    vec2 p=clamp(vec2(1.-UV.x,UV.y)*dims-.5,vec2(.0),dims-1.001);
    ivec2 i=ivec2(p);
    vec2 w=fract(p);
    vec4 c=mix(mix(cutout(i),cutout(i+ivec2(1,0)),w.x),
        mix(cutout(i+ivec2(0,1)),cutout(i+ivec2(1,1)),w.x),w.y);
    ALBEDO=c.rgb*vec3(1.14,1.123,1.091)/max(c.a,.015);
    ALPHA=c.a*.986;
}
