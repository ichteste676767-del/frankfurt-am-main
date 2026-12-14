shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float depth;
void vertex(){depth=CUSTOM0.b;}
void fragment(){
    vec2 p=2.*UV-1.;
    float d=dot(p,p);
    float ink=.68*exp(-4.42*d)+.32*(1.-smoothstep(.015,.94,d));
    ALBEDO=vec3(.021,.017,.014);
    ALPHA=depth*ink*(1.-smoothstep(47.,90.,length(VERTEX)));
}
