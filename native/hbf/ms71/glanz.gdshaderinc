// Abstract the station's bright glass bays and dark roof ribs in the curved
// enamel and glazing. The reflection belongs to the hall, not to the moving
// carriage. A separate strip runs along the cabin ceiling on the inside.
uniform vec2 climate = vec2(0.7,0.0);
uniform vec3 journey = vec3(-77.5,0.0,0.0); // nose X, wheel angle, door opening
instance uniform vec3 coach : instance_index(0) = vec3(0.,1.,0.); // offset, direction, number
uniform sampler2D samples : filter_linear_mipmap,repeat_enable;

float ms_band(float x,float period,float width,float blur){
    float d=abs(fract(x/period+.5)-.5)*period;
    return 1.-smoothstep(width,width+blur,d);
}
vec3 station(vec3 p,vec3 r,float rough){
    vec3 at=vec3(journey.x+coach.x+p.x*coach.y,p.y,3.68+p.z*coach.y);
    vec3 dir=r*vec3(coach.y,1.,coach.y);
    float t=min(27./max(.16,dir.y),18./max(.21,abs(dir.z)));
    vec3 q=at+dir*t;
    float blur=.07+rough*1.94;
    float bay=1.-ms_band(q.x+.86,7.18,.108,blur);
    float brace=1.-ms_band(q.x+.86,1.795,.037,blur*.72);
    float skylight=1.-ms_band(q.z+q.y*.67,3.22,.047,blur);
    float frame=smoothstep(.04,.31,dir.y);
    float lamps=ms_band(q.y,8.52,.184,blur*1.51)*(.22+.78*bay);
    float trestle=ms_band(q.x+.86,14.36,.41,blur);
    vec3 overcast=vec3(.69,.85,.98)*mix(.112,.91,climate.x);
    vec3 hall=mix(vec3(.065,.092,.116),overcast,frame*(.24+.56*bay+.13*brace+.07*skylight));
    vec3 glint=vec3(1.,.693,.37)*lamps*(.25+.72*(1.-climate.x));
    hall+=glint-vec3(.037*trestle);
    hall*=mix(.18,1.,smoothstep(-.31,-.023,dir.y));
    return max(vec3(.008),hall);
}
vec3 cabin_reflection(vec3 p,vec3 ray,float rough){
    float t=(3.548-p.y)/max(.001,ray.y);
    float d=abs(abs(p.z+t*ray.z)-.568);
    float line=(1.-smoothstep(.032,.067+rough*.374,d))*smoothstep(.02,.232,ray.y);
    float z=(sign(ray.z)*1.391-p.z)/max(.04,abs(ray.z))*sign(ray.z);
    float h=abs(p.y+z*ray.y-2.27);
    float window=(1.-smoothstep(.42,.58+rough*.42,h))*smoothstep(.17,.56,abs(ray.z));
    float bars=ms_band(p.x+z*ray.x+11.265,1.96,.044,.061+.47*rough);
    return vec3(1.,.784,.519)*line*1.65+vec3(.52,.78,.97)*window*(1.-bars)*(.12+.37*climate.x);
}
