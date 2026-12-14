// The south glazing is a curved strip of warm mullions against a tall sky.
// Evaluate it in world space so the highlights travel as the hand turns.
uniform float daylight = .72;
uniform float lamps = 1.;
vec3 glazing(vec3 axis) {
    vec3 r=normalize(axis);
    float a=atan(r.x,r.z);
    float strip=smoothstep(.03,.07,abs(fract(a*7.63944)-.5));
    float high=smoothstep(-.31,-.23,r.y)*(1.-smoothstep(.26,.41,r.y));
    float facing=smoothstep(-.35,.04,r.z);
    vec3 sky=mix(vec3(.18,.26,.45),vec3(.85,.96,1.14),daylight);
    vec3 result=sky*strip*high*facing;
    float bulb=pow(max(0.,dot(r,normalize(vec3(.23,.86,.37)))),52.);
    float panel=pow(max(0.,dot(r,normalize(vec3(.07,.46,-.92)))),77.);
    return result+lamps*(vec3(1.,.70,.41)*(bulb*1.41+panel*.85));
}
float hash21(vec2 p) {
    vec3 v=fract(p.xyx*vec3(.1231,.1432,.1744));
    v+=dot(v,v.zxy+31.75);
    return fract((v.x+v.z)*v.y);
}
float grain(vec2 p) {
    vec2 i=floor(p),u=fract(p);u=u*u*(3.-2.*u);
    return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),u.x),
        mix(hash21(i+vec2(0.,1.)),hash21(i+1.),u.x),u.y);
}
