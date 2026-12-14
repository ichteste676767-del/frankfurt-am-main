shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;

// Project the space under the dressed limbs onto the real depth of the
// quilt, loose cushions, piping and floor. No flat shadow quads above a
// wrinkled surface and no modification to the apartment's baked materials.
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 links[24];
void fragment(){
    float depth=textureLod(depth_map,SCREEN_UV,0.).x;
    vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
    vec3 surface=(INV_VIEW_MATRIX*vec4(view.xyz/view.w,1.)).xyz-MODEL_MATRIX[3].xyz;
    if(any(greaterThan(abs(surface),vec3(1.48,1.22,1.48)))){discard;}
    float shade=0.;
    for(int i=0;i<24;i+=2){
        vec4 a=links[i];
        vec4 b=links[i+1];
        vec3 span=b.xyz-a.xyz;
        vec3 delta=surface-a.xyz;
        delta-=span*clamp(dot(delta,span)/max(.0001,dot(span,span)),0.,1.);
        float below=1.-smoothstep(-.51*a.w,.16*a.w,delta.y);
        float extent=dot(delta,delta)/(a.w*a.w);
        float core=(1.-smoothstep(.75,4.35,extent))*.52;
        float falloff=(1.-smoothstep(.81,9.42,extent))*.26;
        shade+=(core+falloff)*below*b.w;
    }
    ALBEDO=vec3(.011,.005,.009);
    ALPHA=min(.732,shade/(.87+shade));
}
