// Six overlapping 78° views of the physical street and ticket hall,
// each in daylight and after dark. The two radii approximate the first
// row of shops and the near columns, so moving sideways shifts the image
// across both the fixed panes and sliding pair without a screen read.
uniform sampler2D forecourt : source_color,hint_default_black,filter_linear_mipmap,repeat_disable;

vec3 reflected_gate_view(vec3 incident, vec3 origin, bool street, float night, float blur) {
    float face=street?1.:-1.;
    vec3 d=incident*vec3(face,1.,face);
    vec3 o=origin*vec3(face,1.,face)-vec3(.58,1.66,0.);
    float radius=street?56.:17.;
    float a=max(.01,dot(d.xz,d.xz));
    float b=dot(o.xz,d.xz);
    float c=dot(o.xz,o.xz)-radius*radius;
    float t=(-b+sqrt(max(.0,b*b-a*c)))/a;
    vec3 hit=o+t*d;
    float tile=sign(hit.z)*step(.57735*hit.x,abs(hit.z));
    vec2 axis=vec2(1.-.5*abs(tile),tile*.8660254);
    vec2 film_plane=vec2(dot(hit.xz,vec2(-axis.y,axis.x)),-hit.y);
    vec2 p=.5+film_plane*(.617448/max(.033,dot(hit.xz,axis)));
    vec2 margin=min(p,1.-p);
    float valid=smoothstep(.021,.083,min(margin.x,margin.y));
    p=clamp(p,vec2(.021),vec2(.979));
    vec2 uv=(p+vec2(tile+1.,street?.0:2.))*vec2(.33333333,.25);
    vec3 day=textureLod(forecourt,uv,blur).rgb;
    vec3 dusk=textureLod(forecourt,uv+vec2(.0,.25),blur).rgb;
    return mix(day,dusk,night)*valid;
}
