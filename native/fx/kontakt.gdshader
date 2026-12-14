shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;

#include "res://humans/sohlenlicht.gdshaderinc"

varying flat vec4 weights;
void vertex(){
    weights=INSTANCE_CUSTOM;
    if (weights.w<0.) {
        float width=length(MODELVIEW_MATRIX[0].xyz);
        float span=length(MODELVIEW_MATRIX[2].xyz);
        across=vec4(MODELVIEW_MATRIX[0].xyz/width,width*.5);
        along=vec4(MODELVIEW_MATRIX[2].xyz/span,span*.5);
        center=vec4(MODELVIEW_MATRIX[3].xyz,length(MODELVIEW_MATRIX[1].xyz));
        POSITION=sole_quad(PROJECTION_MATRIX,VERTEX.xz*2.,across,along,center.xyz);
    } else {
        POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
    }
}
void fragment(){
    ALBEDO=vec3(.0012,.0014,.0020);
    if (weights.w<0.) {
        ALPHA=sole_light(SCREEN_UV,INV_PROJECTION_MATRIX,weights);
    } else {
        vec2 p=UV*2.-1.;
        float d=dot(p,p);
        float edge=1.-smoothstep(.12,1.,d);
        float body=min(1.,weights.y);
        float shadow=mix(exp(-d*2.35),exp(-d*4.34),body);
        // Offset at the heels and toes, softer towards the ball of the foot.
        float about=.59+.41*smoothstep(.0,.48,abs(p.y));
        ALPHA=clamp(weights.x*edge*shadow*mix(about,1.,body),.0,.76);
        if (weights.y>1.5) {
            // The softer body shadow must not span empty space at a ledge.
            vec3 hit=sole_surface(SCREEN_UV,INV_PROJECTION_MATRIX);
            float drop=dot(hit-VERTEX,VIEW_MATRIX[1].xyz);
            ALPHA*=1.-smoothstep(.028,.095,abs(drop));
        }
    }
}
