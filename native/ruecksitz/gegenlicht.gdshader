shader_type spatial;
render_mode unshaded, fog_disabled;

// A narrow defocused strip behind Nuri. The window jamb stays on the
// car while shop windows and sodium lamps recede with the odometer.
uniform vec3 street; // distance, daylight, streetlights
uniform vec3 viewer;
varying vec2 side;

void vertex() {
    side=VERTEX.xy;
}

void fragment() {
    vec3 sky=mix(vec3(.006,.013,.028),vec3(.067,.093,.132),street.y);
    float height=smoothstep(-.26,.19,side.y);
    vec3 c=sky*(.32+.59*height);
    for(int i=0;i<2;i++) {
        float layer=float(i);
        float x=side.x+street.x*(.059+.038*layer);
        float id=floor(x*1.6+.5);
        float pick=fract(sin(id*32.1+layer*7.)*313.67);
        vec2 p=vec2((fract(x*1.6+.5)-.5)/1.6,side.y-.125*pick+.042*layer);
        float d=length(p);
        vec3 light=mix(vec3(1.,.32,.078),vec3(.34,.72,.95),smoothstep(.59,.77,pick));
        c+=light*(.072+.25*street.z)*(.39*(1.-smoothstep(.021,.043,d))+.22*exp(-29.*d));
        c+=sky*smoothstep(.22,.31,abs(p.x))*.36;
    }
    float jamb=(1.-smoothstep(.032,.086,abs(side.x+.17)));
    c=mix(c,vec3(.006,.004,.004),jamb);
    c=mix(c,vec3(.023,.016,.014),1.-smoothstep(-.162,-.093,side.y));
    // At the inboard edge a corner of the brown driver's headrest
    // occludes the window. Project at the actual front of the upholstery.
    vec3 ray=vec3(.748,side.y+1.14,side.x)-viewer;
    vec2 pad=viewer.xy+ray.xy*((-.104-viewer.z)/min(-.001,ray.z));
    vec2 d=abs(pad-vec2(.4,1.22))-vec2(.118,.081);
    float seam=length(max(d,vec2(.0)))+min(max(d.x,d.y),.0);
    c=mix(c,vec3(.027,.014,.011)*(.71+.5*street.y),1.-smoothstep(.012,.035,seam));
    ALBEDO=c;
}
