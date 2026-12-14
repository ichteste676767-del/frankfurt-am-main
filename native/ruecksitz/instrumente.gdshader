shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 instruments;
varying vec2 point;

void vertex() {
    point=VERTEX.xy;
}

void fragment() {
    vec2 p=vec2(point.x-sign(point.x)*.083,point.y-.001);
    float r=length(p);
    bool speed=point.x>.0;
    float angle=atan(p.x,p.y+.000001);
    float a=angle/4.64+.5;
    float range=1.-smoothstep(.49,.51,abs(a-.5));
    float tick=abs(fract(a*40.+.5)-.5);
    float major=abs(fract(a*8.+.5)-.5);
    float aa=max(.00045,fwidth(r));
    vec3 amber=vec3(.92,.394,.071);
    vec3 white=vec3(.487,.719,.72);
    vec3 ink=vec3(.002,.006,.009);
    vec3 c=ink+.022*white*exp(-r*22.);
    c+=white*.187*(1.-smoothstep(.0008,.001+aa,abs(r-.048)));
    c+=white*.616*range*smoothstep(.034,.036,r)*(1.-smoothstep(.043,.043+aa,r))*(1.-smoothstep(.14,.41,tick));
    c+=white*.47*range*smoothstep(.027,.031,r)*(1.-smoothstep(.042,.043+aa,r))*(1.-smoothstep(.027,.067,major));
    float target=speed?instruments.x:.12+instruments.y;
    float hand=(target-.5)*4.64;
    vec2 axis=vec2(sin(hand),cos(hand));
    float needle=abs(dot(p,vec2(axis.y,-axis.x)));
    c+=amber*1.3*(1.-smoothstep(.0009,.001+aa,needle))*step(-.006,dot(axis,p))*(1.-smoothstep(.037,.038+aa,r));
    c=mix(c,vec3(.048,.081,.099),1.-smoothstep(.004,.006,r));
    c+=vec3(.082,.83,.284)*smoothstep(.2,.8,-sign(point.x)*instruments.z)*(1.-smoothstep(.003,.005,length(vec2(abs(point.x)-.035,point.y-.037))));
    ALBEDO=c;
}
