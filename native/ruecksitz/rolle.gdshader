shader_type spatial;
varying vec3 film;

void vertex() {
    film=VERTEX;
}

void fragment() {
    vec2 p=film.xz;
    float r=length(p);
    float a=atan(p.x,p.y+.0000001);
    float t=fract(a*5./TAU+.5)-.5;
    float d=length(vec2(t*.0129,r-.0098));
    if(d<.0034) discard;
    float ridge=smoothstep(.0034,.0042,d)*(1.-smoothstep(.0042,.0052,d));
    float rim=(1.-smoothstep(.0003,.0013,abs(r-.0147)));
    float hub=1.-smoothstep(.0022,.0033,r);
    vec3 gold=vec3(.53,.27,.078);
    ALBEDO=gold*(.81+.55*ridge+.36*rim-.41*hub);
    EMISSION=gold*(.079+.14*ridge+.08*rim);
    ROUGHNESS=.38-.115*rim;
    METALLIC=.59;
}
