shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;

uniform vec2 cabin; // ceiling lamp, daylight
varying vec3 seat;

void vertex() {
    VERTEX.y-=.088*VERTEX.x*VERTEX.x;
    seat=VERTEX;
}

float rect(vec2 p,vec2 size,float r) {
    vec2 d=abs(p)-size+r;
    return length(max(d,vec2(0.)))+min(max(d.x,d.y),.0)-r;
}

float soft(float edge,float w) {
    return 1.-smoothstep(-w,w,edge);
}

void fragment() {
    float x=abs(seat.x);
    vec2 p=vec2(x,seat.z);
    float aa=max(.0004,.56*length(fwidth(p)));
    float grain=fract(52.982*fract(dot(floor(p*1090.),vec2(.06711056,.00583715))));
    vec3 warm=vec3(1.,.616,.342);
    vec3 wool=mix(vec3(.013,.012,.013),vec3(.029,.026,.025),cabin.y);
    float shade=1.-.50*smoothstep(.45,.64,x)-.22*smoothstep(.83,1.3,-p.y);
    // Fitted sun visors along the header, recessed seams and clip.
    vec2 v=p-vec2(.363,.928);
    float flap=rect(v,vec2(.211,.111),.023);
    shade*=1.-.48*soft(abs(flap)-.003,aa)-.12*soft(flap,.024);
    shade+=.28*soft(abs(flap+.007)-.0023,aa);
    shade*=1.-.42*soft(abs(rect(v-vec2(.04,-.015),vec2(.10,.059),.011))-.0019,aa);
    shade+=.39*soft(rect(v-vec2(.08,-.075),vec2(.036,.004),.003),aa);
    vec3 c=wool*shade*(.975+.17*(grain-.5));
    // Moulded overhead console with a slotted grille, two prismatic
    // lenses and a dim pilot light. All in the same curved roof surface.
    vec2 q=p-vec2(.0,.878);
    float housing=rect(q,vec2(.117,.136),.031);
    float shadow=soft(housing,.013);
    c*=1.-.66*shadow;
    float bezel=soft(housing+.007,aa);
    c=mix(c,wool*1.25,bezel);
    c+=wool*.72*soft(abs(housing+.012)-.0022,aa);
    float grille=soft(rect(q-vec2(.0,.052),vec2(.076,.03),.008),aa);
    c*=1.-grille*smoothstep(.13,.41,abs(fract(q.x*141.)-.5))*.69;
    vec2 bulb=q-vec2(.057,-.043);
    float lens=rect(bulb,vec2(.04,.053),.014);
    float glass=soft(lens,aa);
    float detail=.45+.55*abs(sin(bulb.x*664.));
    c*=1.-.86*soft(lens-.006,aa);
    c+=mix(wool*1.65,warm*1.86,cabin.x)*glass*(.77+.23*detail);
    c+=warm*(.005+.18*cabin.x)*exp(-6.*length(q));
    c+=warm*.272*soft(length(q-vec2(.059,.104))-.0034,aa);
    ALBEDO=c;
}
