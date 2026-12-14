shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
float lobe(vec2 centre,vec2 size) {
    vec2 r=(p-centre)/size;
    return exp(-dot(r,r)*2.);
}
void fragment() {
    float a = lobe(vec2(0.,.464),vec2(1.21,1.08))*.35
            + lobe(vec2(.238,1.74),vec2(.86,1.31))*.32
            + lobe(vec2(.0,-.606),vec2(.592,.368))*.39
            + lobe(vec2(.0,.224),vec2(.273,.204))*.38;
    vec2 d = vec2(abs(p.x)-.675,p.y-.09);
    vec2 tail = p-vec2(.329,2.397);
    vec2 seat = abs(p-vec2(0.,-.607))-vec2(.291,.125);
    float r = min(dot(tail,tail),dot(d,d));
    a += .62*exp(-r*416.)+.35*exp(-r*64.);
    a += .76*exp(-dot(seat,seat)*985.)+.27*exp(-dot(seat,seat)*154.);
    ALBEDO=vec3(.008,.002,.001);
    ALPHA=min(.88,a);
}
