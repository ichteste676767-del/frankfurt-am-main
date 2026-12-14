shader_type spatial;
varying vec3 seat;

void vertex() {
    seat=VERTEX;
}

void fragment() {
    vec2 p=seat.xy;
    vec2 edge=abs(p)-vec2(.102,.063);
    float seam=length(max(edge,vec2(0.)))+min(max(edge.x,edge.y),.0)-.018;
    float aa=max(.00025,fwidth(seam));
    float trim=1.-smoothstep(.0008,.0016+aa,abs(seam));
    float s=abs(p.x)<.102 || (abs(p.y)>.063 && edge.y>edge.x)?p.x:p.y;
    float stitch=smoothstep(.22,.37,abs(fract(s*149.)-.5));
    float inset=1.-smoothstep(-.013,-.009,seam);
    vec2 grid=p*vec2(181.,190.);
    grid.x+=mod(floor(grid.y),2.)*.5;
    float hole=(1.-smoothstep(.073,.159+aa*137.,length(fract(grid)-.5)))*inset;
    // Continue the grain around the side wall. Projecting the broad
    // face onto it used to draw long horizontal stripes by the window.
    float side=smoothstep(.121,.138,abs(seat.x));
    vec2 cover=vec2(p.x+seat.z*side,p.y);
    float grain=fract(52.982*fract(dot(floor(cover*1070.),vec2(.06711056,.00583715))));
    vec3 leather=vec3(.082,.043,.027)*(.79+.16*inset+.105*grain-.54*hole);
    ALBEDO=mix(leather,vec3(.018,.012,.008),trim);
    ALBEDO+=vec3(.265,.166,.080)*trim*stitch;
    float welt=abs(seat.z+.029);
    float roll=1.-smoothstep(.001,.002+fwidth(welt),welt);
    float thread=1.-smoothstep(.00031,.00083+fwidth(welt),abs(welt-.004));
    ALBEDO*=1.-.52*roll*side;
    ALBEDO+=side*thread*vec3(.074,.042,.022)*smoothstep(.19,.33,abs(fract(seat.y*149.)-.5));
    ROUGHNESS=.72-.05*grain+.08*hole;
    SPECULAR=.26;
}
