// Passenger launches, workboats and small craft use the existing Main mesh.
// Position / bow vector, half length / half beam / speed / retained power,
// and two earlier transom positions in world XZ. No extra transparent sheet.
uniform int service_count = 0;
uniform vec4 service_hulls[4];
uniform vec4 service_drive[4];
uniform vec4 service_trails[4];
uniform vec4 service_break; // XZ, age and energy of a rail strike

void schifffahrt(vec2 p, float d, inout float height, inout vec2 gradient, inout vec3 white) {
    if(service_break.w>.0 && d<62.){
        vec2 delta=p-service_break.xy;
        float rad=length(delta);
        float t=service_break.z;
        float edge=rad-(.46+3.46*t);
        float packet=service_break.w*(1.-smoothstep(.2,2.4,t));
        float crest=packet*exp(-1.27*edge*edge);
        height+=.18*crest*cos(3.21*edge);
        gradient-=.18*crest*(2.54*edge*cos(3.21*edge)+3.21*sin(3.21*edge))*delta/max(rad,.16);
        white.x+=.93*crest;
        white.y+=packet*exp(-rad*rad/(.88+8.*t));
    }
    for (int i=0; i<4; i++) {
        if (i>=service_count) break;
        vec4 ship=service_hulls[i];
        vec2 delta=p-ship.xy;
        if (dot(delta,delta)>1600.) continue;
        vec4 drive=service_drive[i];
        vec2 axis=ship.zw;
        vec2 flank=vec2(axis.y,-axis.x);
        float along=dot(delta,axis);
        float side=dot(delta,flank);
        float bow=drive.x-along;
        float range_fade=1.-smoothstep(68.,207.,d);
        float close_up=1.-smoothstep(39.,92.,d);
        if (abs(along)<drive.x+2. && abs(side)<drive.y+4.) {
            float t=clamp((bow+.28)/(.82*drive.x),0.,1.);
            float width=drive.y*(.14+.87*t*t*(3.-2.*t));
            vec2 outside=max(vec2(abs(side)-width,abs(along)-drive.x*.93),vec2(0.));
            float contact=1.-smoothstep(.0,1.14,length(outside));
            white.z=max(white.z,contact*close_up);
            // The bent crest starts at the stem and peels away from the chine.
            float envelope=smoothstep(-.41,.4,bow)*(1.-smoothstep(.34*drive.x,1.37*drive.x,bow));
            float off=abs(side)-width-.087*bow;
            float peak=exp(-off*off*mix(1.37,6.51,close_up))*drive.z*envelope*range_fade;
            float slope=.087+6.*.87*drive.y*t*(1.-t)/(.82*drive.x);
            vec2 normal=sign(side)*flank+slope*axis;
            height+=.084*peak*close_up;
            gradient-=1.09*peak*close_up*off*normal;
            if (peak>.002) {
                float streak=textureLod(froth,(p+vec2(.65,-.13)*time_s)*.139,1.4).g;
                white.x+=peak*(.18+.59*smoothstep(.29,.72,streak));
            }
        }
        if (drive.w<.002 || along>-.48*drive.x) continue;
        // Project onto two advected sections of the real track. The screw
        // wash remains in the bend, including after stopping for a swimmer.
        vec4 trail=service_trails[i];
        vec2 stern=ship.xy-axis*(drive.x*.89);
        vec2 first=trail.xy-stern, last=trail.zw-trail.xy;
        float s=clamp(dot(first,p-stern)/max(.001,dot(first,first)),0.,1.);
        float t=clamp(dot(last,p-trail.xy)/max(.001,dot(last,last)),0.,1.);
        vec2 a=p-stern-s*first, b=p-trail.xy-t*last;
        bool early=dot(a,a)<dot(b,b);
        vec2 diff=early?a:b;
        float age=early?.43*s:.43+.57*t;
        float radius=length(diff);
        float jet=drive.y*.36+.28+1.31*age;
        float edge=radius-drive.y*(1.07+.45*age)-4.32*age;
        float energy=drive.w*range_fade*(1.-smoothstep(.15,1.,age))*smoothstep(-.44,1.4,-along-.9*drive.x);
        float pulse=energy*exp(-.82*edge*edge)*smoothstep(.0,.13,age);
        float crest=cos(3.*edge);
        float split=1.-.46*exp(-12.*radius*radius-4.9*age);
        white.y+=.81*energy*split*exp(-radius*radius/(jet*jet));
        white.x+=(.34+.3*crest)*pulse;
        height+=.176*pulse*crest*close_up;
        gradient-=.176*pulse*close_up*(1.64*edge*crest+3.*sin(3.*edge))*diff/max(.12,radius);
    }
}
