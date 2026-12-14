shader_type spatial;
render_mode cull_disabled;
uniform float clock=0.;
uniform float flow=0.;
uniform vec3 outlet=vec3(0.,.16,0.);
uniform bool coffee=false;
uniform float elapsed=0.;
varying float pressure;
void vertex(){
    // Parameter is time from the pour lip to the impact point. Acceleration
    // under gravity thins the jet and advances its front before the glass
    // begins to fill. The tail keeps falling after the jug tilts back.
    float velocity=coffee?.48:.73;
    float duration=(sqrt(velocity*velocity+19.62*max(.001,outlet.y))-velocity)/9.81;
    float flight=(1.-VERTEX.y)*duration;
    float emitted=elapsed-flight;
    float start=coffee?.668:1.101;
    float end=coffee?2.611:2.096;
    pressure=smoothstep(start,start+.078,emitted)*(1.-smoothstep(end-.104,end,emitted));
    float r=coffee?.00248:.00583;
    float swell=1.+.129*sin(clock*33.-flight*55.)+.083*sin(clock*57.-flight*116.);
    float taper=sqrt(velocity/(velocity+9.81*flight));
    float t=VERTEX.y;
    VERTEX=vec3(VERTEX.x*r,0.,VERTEX.z*r)*swell*taper*pressure;
    VERTEX+=vec3(outlet.x*t,outlet.y-velocity*flight-4.905*flight*flight,outlet.z*t);
    VERTEX.x+=sin(41.*clock-3.1*t)*.00072*(1.-t);
}
void fragment(){
    if(pressure<.023)discard;
    float ice=1.-clamp(dot(NORMAL,VIEW),0.,1.);
    ALBEDO=coffee?mix(vec3(.106,.025,.002),vec3(.48,.171,.029),flow*.54+ice*.36):vec3(.724,.365,.061);
    EMISSION=ALBEDO*(.128+ice*.17);
    ROUGHNESS=.113;
}
