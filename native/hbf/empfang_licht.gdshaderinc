// The glass and cast roof are opaque to the exterior shadow cascades.
// Project secondary light through the clerestory and the opening to the
// train shed in the direction of the city's sun. All lengths are metres.
uniform vec4 sun_local = vec4(-.79,.138,-.59,.67);

float hall_edge(float d,float w,float blur) {
    return 1.-smoothstep(w-blur,w+blur,abs(d));
}

float hall_pier(float x) {
    vec3 a=abs(x+vec3(3.25,13.55,22.3));
    vec3 b=abs(x+vec3(31.35,41.7,51.75));
    vec3 d=min(a,b);
    return min(d.x,min(d.y,d.z));
}

float hall_dusk() {
    return (1.-smoothstep(.096,.53,sun_local.y))*smoothstep(-.1,.034,sun_local.y);
}

vec3 borrowed_light(vec3 p,vec3 n) {
    if(sun_local.w<.006 || p.y>8.38) {
        return vec3(0.);
    }
    vec3 dir=sun_local.xyz;
    float dusk=hall_dusk();
    float dist_z=(16.64-sign(dir.z)*p.z)/max(.001,abs(dir.z));
    float dist_x=(dir.x<0.?56.+p.x:-p.x)/max(.001,abs(dir.x));
    float dist_y=(10.38-p.y)/max(.001,dir.y);
    float t=min(min(dist_x,dist_z),dist_y);
    vec3 at=p+t*dir;
    float blur=.051+.014*t;
    float amount;
    if(t==dist_y) {
        float rib=hall_edge(hall_pier(at.x),.284,blur);
        float mullion=hall_edge(mod(at.z+.44,.88)-.44,.051,blur);
        amount=hall_edge(at.z,5.977,blur)*(1.-.91*rib)*(1.-.52*mullion)*.675;
    } else if(t==dist_z) {
        float brick=hall_edge(mod(at.x+4.,8.)-4.,.341,blur);
        float sash=hall_edge(mod(at.x+.454,.908)-.454,.08,blur);
        amount=hall_edge(at.y-5.548,1.128,blur)*(1.-brick)*(1.-.45*sash);
    } else if(dir.x<0.) {
        float bay=hall_edge(mod(at.z+3.4,6.8)-3.4,.48,blur);
        amount=hall_edge(at.z,15.9,blur)*smoothstep(.92,1.6,at.y)*(1.-.72*bay);
        amount*=1.-smoothstep(8.,29.,t);
    } else {
        float door=hall_edge(mod(at.z+4.535,9.07)-4.535,3.271,blur);
        amount=door*(1.-smoothstep(2.97,3.46,at.y));
    }
    float across=(6.22*sign(dir.z)-p.z)/(abs(dir.z)<.001?.001:dir.z);
    if(across>.0 && across<t) {
        vec3 pillar=p+across*dir;
        float obstruction=hall_edge(hall_pier(pillar.x),.58,blur);
        amount*=1.-.878*max(obstruction,smoothstep(5.426,7.37,pillar.y));
    }
    vec3 tint=mix(vec3(1.,.823,.622),vec3(1.43,.611,.201),dusk);
    float face=.314+.686*max(.0,dot(n,dir));
    return tint*(.24+.98*dusk)*amount*face*sun_local.w;
}
