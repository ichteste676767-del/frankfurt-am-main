shader_type spatial;
render_mode blend_add,unshaded,depth_draw_never,cull_disabled,shadows_disabled;
uniform float amount;
varying vec3 tint;
void vertex(){
    tint=INSTANCE_CUSTOM.rgb;
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz,0.),vec4(INV_VIEW_MATRIX[1].xyz,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]);
    VERTEX.xy*=INSTANCE_CUSTOM.w;
    VERTEX.z+=.206;
}
void fragment(){
    vec2 p=2.*UV-1.;
    float d=dot(p,p);
    ALBEDO=tint;
    ALPHA=amount*(.65*exp(-31.*d)+.139*exp(-6.*d))*smoothstep(1.,4.,length(VERTEX));
}
