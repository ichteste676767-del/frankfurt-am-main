// Nearest point on the *drifting* transom path. Whole runs of five
// segments can be rejected conservatively in the moving fine grid.
uniform vec4 track_bounds[5];
uniform float turn_load=0.;
uniform float drive_sign=1.;
varying vec3 screw; // transverse metres, age, wash envelope

// Pressure has its own profile in schifffahrt_wasser. The skin of the
// passenger launches is fuller than that pressure front: approximate the
// two layers straddling zero in schifffahrt-werft (0.96 length and 0.97
// beam, quartic taper). Aerate the visible edge without moving the boat.
vec2 waterline(vec2 p) {
    vec2 wash=vec2(0.);
    for (int i=0;i<4;i++) {
        if (i>=service_count) break;
        vec4 ship=service_hulls[i];
        vec2 delta=p-ship.xy;
        vec4 size=service_drive[i];
        float u=dot(delta,ship.zw)/max(.1,.964*size.x);
        if (abs(u)>1.28) continue;
        float side=abs(dot(delta,vec2(ship.w,-ship.z)));
        float station=clamp(u,-1.,1.);
        float width=.97*size.y*(1.-(u<.0?.12:.94)*station*station*station*station);
        float band=1.-smoothstep(.05,.69,abs(side-width-.21));
        float bow=smoothstep(-.88,-.25,u)*(1.-smoothstep(.82,1.09,u));
        wash.x+=band*bow*size.z*(.14+.72*smoothstep(-.19,.67,u));
        float transom=smoothstep(.88,.97,-u)*(1.-smoothstep(.98,1.23,-u));
        wash.y+=.39*transom*size.w*(1.-smoothstep(.1,.82,side/max(.1,size.y)));
    }
    return wash;
}

void wake(vec2 p, inout float height, inout vec2 gradient, inout vec3 white, inout vec3 jet) {
    vec2 delta=p-vessel.xy;
    float along=dot(delta,vessel.zw);
    vec2 flank=vec2(vessel.w,-vessel.z);
    float side=dot(delta,flank);
    float bow=hull.x-along;
    if(hull.w>.5 && abs(along)<hull.x+1.6 && abs(side)<hull.y+1.5){
        // Waterline profile of MONA. Keep the wide transom aft even
        // with the propeller in reverse and the pressure wave reversed.
        float station=drive_sign*along/hull.x;
        float aft=clamp(-station,0.,1.);
        float stem=clamp(station,0.,1.);
        float beam=hull.y*(.9-.164*aft*aft-.815*stem*stem*stem);
        float clearance=length(max(vec2(abs(along)-hull.x*.9,abs(side)-beam),vec2(0.)));
        white.z=1.-smoothstep(.0,1.37,clearance);
        // Aerated seam at the actual waterline, inside the detached crest.
        float join=abs(side)-beam-.04;
        float contact=smoothstep(.15,1.35,bow)*(1.-smoothstep(1.86*hull.x,2.1*hull.x,bow));
        white.x+=.56*hull.z*contact*exp(-6.5*join*join);
    }
    if(hull.z>.001 && bow>-.6 && bow<2.6*hull.x && abs(side)<5.) {
        float bow_mask=smoothstep(-.48,.57,bow)*(1.-smoothstep(1.48*hull.x,2.6*hull.x,bow));
        float arc=clamp((bow+.17)/(hull.x+.17),0.,1.);
        float span=hull.y*(.24+.82*arc*arc*(3.-2.*arc))+.135*bow;
        float lateral=abs(side)-span;
        vec2 normal=sign(side)*flank+vessel.zw*(.135+hull.y*.82*6.*arc*(1.-arc)/(hull.x+.17));
        float outboard=1.-.34*turn_load*clamp(side*1.6,-1.,1.);
        float peak=bow_mask*hull.z*exp(-3.9*lateral*lateral)*outboard;
        float cosine=cos(3.*lateral);
        height+=.158*peak*cosine;
        gradient+=.158*peak*normal*(-7.8*lateral*cosine-3.*sin(3.*lateral));
        white.x+=peak*1.14;
    }
    if(track_size<2)return;
    float best=225.;
    vec4 at=vec4(0.);
    vec2 axis=vec2(0.);
    vec2 age_grade=vec2(0.);
    float signed_side=0.;
    for(int group=0;group<5;group++){
        int slot=group*5;
        if(slot+1>=track_size)break;
        vec4 box=track_bounds[group];
        vec2 gap=p-clamp(p,box.xy,box.zw);
        if(dot(gap,gap)>=best)continue;
        vec4 a=track[slot];
        for(int i=1;i<=5;i++){
            int k=slot+i;
            if(k>=track_size)break;
            vec4 b=track[k];
            vec2 line=b.xy-a.xy;
            vec2 r=p-a.xy;
            float inverse_length=1./max(.0001,dot(line,line));
            float t=clamp(dot(r,line)*inverse_length,0.,1.);
            vec2 off=r-t*line;
            float d2=dot(off,off);
            if(d2<best){
                best=d2;
                at=mix(a,b,t);
                axis=off;
                signed_side=sign(dot(off,vec2(-line.y,line.x)));
                age_grade=line*((a.z-b.z)*inverse_length);
            }
            a=b;
        }
    }
    if(best>=225.)return;
    float age=time_s-at.z;
    if(age<.0 || age>4.85)return;
    float spread=1.07+1.65*at.w;
    float cross_m=sqrt(best);
    float edge=cross_m-hull.y*1.49-age*spread;
    float energy=at.w*smoothstep(.0,.24,age)*(1.-smoothstep(2.4,4.85,age));
    float packet=energy*exp(-.39*age-.49*edge*edge);
    float crest=cos(3.86*edge);
    height+=.132*packet*crest;
    // The outer wave advances across the river and slopes back towards
    // the transom. Limit the derivative only for stalled, tiny segments.
    age_grade/=max(1.,length(age_grade)*3.);
    vec2 radial=axis/max(cross_m,.17);
    gradient+=.132*packet*(radial-spread*age_grade)*(-.98*edge*crest-3.86*sin(3.86*edge));
    white.x+=packet*(.48+.43*crest);

    float jet_width=hull.y*.81+.84*age;
    float breadth=best/(jet_width*jet_width);
    float churned=at.w*(1.-smoothstep(2.2,4.85,age))*exp(-.51*age-breadth);
    // The two sheets of entrained air fold into one plume as the initial
    // trench fills in. Add the short transverse wave to CPU queries too.
    float split=1.-.73*exp(-13.*best-2.95*age);
    white.y=churned*split;
    jet=vec3(signed_side*cross_m,age,churned);
    float amp=.051*churned*smoothstep(.0,.14,age);
    float phase=13.7*age+.94*breadth;
    float pulse=amp*sin(phase);
    height+=pulse;
    gradient+=amp*cos(phase)*13.7*age_grade+
        (amp*cos(phase)*.94-pulse)*axis*(2./(jet_width*jet_width));
}
