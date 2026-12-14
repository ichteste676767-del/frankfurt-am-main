shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
varying vec4 shape;
varying vec4 tint;
void vertex() {
    // Stretch in world up, face the listener. Puffs always have a finite
    // CPU-side lifetime, including paused gameplay and manual replays.
    shape=INSTANCE_CUSTOM;
    tint=COLOR;
    vec3 centre=(VIEW_MATRIX*MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz;
    vec2 span=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
    POSITION=PROJECTION_MATRIX*vec4(centre+vec3(VERTEX.xy*span,0.),1.);
}
float grain(vec2 p) {
    vec3 a=fract(p.xyx*vec3(.103,.116,.109));
    a+=dot(a,a.zyx+31.71);
    return fract((a.x+a.y)*a.z);
}
float vapour(vec2 p) {
    vec2 i=floor(p);
    vec2 u=fract(p);
    u=u*u*(3.-2.*u);
    return mix(mix(grain(i),grain(i+vec2(1.,0.)),u.x),
               mix(grain(i+vec2(0.,1.)),grain(i+vec2(1.)),u.x),u.y);
}
void fragment() {
    vec2 p=UV-.5;
    float a=shape.x+shape.y*shape.z;
    vec2 q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
    vec2 uv=q*4.8+vec2(shape.x,shape.z*1.6);
    float billow=vapour(uv)*.64+vapour(uv*2.9+shape.z)*.36;
    float cloud=1.-smoothstep(.0,.48,length(p)+.31*(.5-billow));
    ALBEDO=tint.rgb;
    ALPHA=tint.a*cloud*smoothstep(.19,.82,billow)*shape.w;
}
