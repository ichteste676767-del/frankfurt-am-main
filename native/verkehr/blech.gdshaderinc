// All panels share the same four rest-space imprints. Keep the pristine
// path to one uniform branch. Never make per-car materials or clone meshes.
instance uniform vec4 broken_lamps : instance_index(6);
instance uniform vec4 bruise_a : instance_index(7);
instance uniform vec4 cut_a : instance_index(8);
instance uniform vec4 bruise_b : instance_index(9);
instance uniform vec4 cut_b : instance_index(10);
instance uniform vec4 bruise_c : instance_index(11);
instance uniform vec4 cut_c : instance_index(12);
instance uniform vec4 bruise_d : instance_index(13);
instance uniform vec4 cut_d : instance_index(14);

float broken_lens(vec3 p) {
    vec2 ends=p.z>0.?broken_lamps.xy:broken_lamps.zw;
    return p.x>0.?ends.x:ends.y;
}

float chip_hash(vec2 p) {
    vec3 a=fract(p.xyx*vec3(.1031,.103,.0973));
    a+=dot(a,a.yzx+19.19);
    return fract((a.x+a.y)*a.z);
}

// Compress depth into the shell. A fold travels upward through the bonnet
// or deck lid. Side panels have much less free travel than crumple zones.
// The same mapping runs on paint, mouldings, plate, lamps and transparent
// covers *before* opening the door and articulating the suspension.
void fold(vec3 p,vec4 m,vec4 c,inout vec3 bend,inout vec3 slope) {
    vec3 d=p-m.xyz;
    vec2 along=vec2(-c.y,c.x);
    float u=dot(d.xz,along);
    float run=abs(c.z);
    float edge=max(0.,abs(u)-run);
    float depth=dot(d.xz,c.xy);
    float end=abs(c.y);
    float power=max(.0,m.w-.035);
    float reach=.22+power*(.24+end*.75);
    vec2 q=vec2(edge/(.18+power*.57),d.y/(.26+power*.58));
    float w=power*(1.-smoothstep(.018,1.15,dot(q,q)));
    w*=smoothstep(-reach,.105,depth);
    float high=smoothstep(.04,.31,d.y);
    // One diagonal compression ridge. Keep its slope continuous through
    // the panel seams even on the simplified meshes.
    float crease=depth+.306+.19*u+.041*sin(9.*u+d.y*3.);
    float crown=1.-smoothstep(.0,.245,abs(crease));
    float crush=.103+.226*end+.023*sin(11.*u+depth*3.)+.026*high;
    float arch=end*smoothstep(.55,.89,abs(p.x));
    bend.xz-=c.xy*(crush*w*(1.-arch*.41));
    bend.y+=w*(.173*high*end*crown-.03+.018*sin(8.*u+5.*depth))*(1.-.81*arch);
    slope.xz+=w*(along*(sin(11.*u+depth*3.)*.147-.24*sign(u)*edge)+c.xy*(.43*sign(crease)*crown*high));
    slope.y+=w*(.11*sin(13.*d.y+u*5.)-.29*d.y);
}
void buckle(inout vec3 p,inout vec3 n) {
    vec3 delta=vec3(0.);
    vec3 slope=vec3(0.);
    fold(p,bruise_a,cut_a,delta,slope);
    if(bruise_b.w>0.) fold(p,bruise_b,cut_b,delta,slope);
    if(bruise_c.w>0.) fold(p,bruise_c,cut_c,delta,slope);
    if(bruise_d.w>0.) fold(p,bruise_d,cut_d,delta,slope);
    p+=clamp(delta,vec3(-.19,-.104,-.46),vec3(.19,.205,.46));
    n=normalize(n+clamp(slope,vec3(-.42),vec3(.42)));
}
