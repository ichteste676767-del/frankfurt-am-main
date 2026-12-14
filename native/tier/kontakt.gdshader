shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;

// One small instanced pass, shared by body shadow, moving contact
// lobes and the four toes and three-lobed heel of each wet print.
varying flat vec3 mark;

void vertex() {
    mark = INSTANCE_CUSTOM.xyz;
}

float oval(vec2 p, vec2 inv_size) {
    vec2 d = p*inv_size;
    return dot(d,d);
}

void fragment() {
    vec2 p = UV*2.-1.;
    float d = dot(p,p);
    float shadow = exp(-d*4.34)*(1.-smoothstep(.12,1.,d));
    if (mark.y<.5) {
        p.x *= mark.z>.5 ? 1. : -1.;
        float toe = min(oval(p-vec2(-.443,.17),vec2(7.5,5.4)),
                        oval(p-vec2(-.18,.428),vec2(7.,5.44)));
        toe = min(toe, oval(p-vec2(.124,.486),vec2(7.1,5.27)));
        toe = min(toe, oval(p-vec2(.418,.226),vec2(7.63,5.43)));
        float pad = min(oval(p-vec2(.0,-.214),vec2(3.13,3.54)),
                        oval(vec2(abs(p.x)-.232,p.y+.314),vec2(5.3,5.48)));
        pad = min(pad,oval(p-vec2(.0,-.396),vec2(6.6,6.45)));
        float dd = min(toe,pad);
        float aa = clamp(fwidth(dd),.16,1.9);
        float print_ink = 1.-smoothstep(.81-aa,1.04+aa,dd);
        shadow = print_ink/(1.+3.*fwidth(p.x))+.11*shadow;
    }
    ALBEDO = vec3(.0012,.0014,.0020);
    ALPHA = clamp(mark.x*shadow,.0,.76);
}
