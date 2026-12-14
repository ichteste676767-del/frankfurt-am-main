// Station-local metres. A second sky is needed here because the original
// city shell (including its opaque skylight) still encloses the platforms.
uniform mat4 hall_inverse;
uniform vec4 sky = vec4(1.,.0,16.4,.05); // daylight, drops, hours, cloud
uniform vec3 sun = vec3(-.72,.59,.36);
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying vec3 normal_h;
varying flat vec3 eye;
varying flat vec4 finish;
varying vec4 tint;

void vertex(){
    p=(hall_inverse*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_h=normalize(mat3(hall_inverse)*MODEL_NORMAL_MATRIX*NORMAL);
    eye=(hall_inverse*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
    finish=CUSTOM0;
    tint=vec4(pow(COLOR.rgb,vec3(2.2)),COLOR.a);
}

float sq(float a){return a*a;}
float edge(float a){return abs(fract(a+.5)-.5);}
float line_aa(float a,float w){
    float px=max(1e-5,.65*fwidth(a));
    return (1.-smoothstep(w-px,w+px,edge(a)))*(1.-smoothstep(.19,.62,px));
}
float hash21(vec2 a){
    vec3 t=fract(vec3(a.xyx)*vec3(.1031,.1030,.0973));
    t+=dot(t,t.yzx+33.33);
    return fract((t.x+t.y)*t.z);
}
float sunset(){
    return sky.x*(1.-smoothstep(.06,.48,sun.y))*(1.-.86*sky.w);
}
float lamp_level(){
    return max(.21+.79*(1.-sky.x),max(sunset()*.88,.72*sky.y));
}
vec3 sky_color(){
    vec3 day=mix(vec3(.605,.832,1.04),vec3(.649,.704,.742),sky.w);
    return mix(vec3(.025,.055,.116),day,sky.x)+vec3(.52,.086,-.14)*sunset();
}
vec3 sun_color(){
    return mix(vec3(1.,.906,.757),vec3(1.,.428,.127),sunset());
}
// A sun projection across the purlins, with soft edges from wired glass.
// Blend out before the light reaches the underside of the western bridge.
float panes(vec3 v){
    float d=(31.89-v.y)/max(.21,sun.y);
    vec2 uv=v.xz+d*sun.xz;
    float half_chord=abs(uv.y-.70);
    float field=(1.-smoothstep(12.,17.,half_chord))+smoothstep(18.,19.,half_chord)*(1.-smoothstep(22.,25.,half_chord));
    field*=smoothstep(-241.,-234.,uv.x)*(1.-smoothstep(-60.,-52.,uv.x));
    float bars=smoothstep(.014,.073,edge((uv.x+58.)/14.375));
    bars*=.67+.33*smoothstep(.002,.061,edge((uv.x+58.)/7.1875));
    bars*=.76+.24*smoothstep(.002,.119,edge(uv.y/1.704));
    float morning=smoothstep(-71.,-55.,uv.x)*smoothstep(.29,.83,sun.x);
    float row=1.-smoothstep(23.3,25.9,abs(v.z+.31*v.x-uv.y*.325));
    float high=max(field*bars,morning*row*(.47+.53*smoothstep(.014,.165,edge((v.z-v.x*.214)/4.21))));
    // At low elevations the cross-light comes through the adjacent sheds.
    // The projected jambs and rails lengthen along the route to the exit.
    float s=v.x+58.+.714*(v.z-.7035)+(.92-v.y)*1.514+sun.z*29.12;
    float low=smoothstep(.053,.102,edge(s/14.375));
    low*=1.-smoothstep(.275,.398,edge(s/14.375));
    low*=.39+.61*smoothstep(.006,.137,edge((s+.971)/3.594));
    low*=1.-smoothstep(8.,17.,v.y);
    return mix(low,high,smoothstep(.227,.624,sun.y))*smoothstep(.014,.088,sun.y)*sky.x*(1.-sky.w);
}
// Pool spacing corresponds to the actual fixture rows. A local positional
// light reaches passengers too, but most of the vault never needs a light.
float lateral(float z){
    return min(abs(z+3.18),min(abs(z-13.08),abs(z+16.67)));
}
float lamps(vec3 v){
    float row=lateral(v.z);
    float t=edge((v.x+58.)/14.375);
    float power=(.49+.51*(1.-smoothstep(.025,.49,t)))/(1.+.117*sq(row));
    float cross_area=1.-smoothstep(.071,.594,edge((v.z-5.7)/14.365));
    return mix(power,.31+.66*cross_area,smoothstep(-75.,-67.,v.x));
}
vec3 hall_light(vec3 v,vec3 n){
    float up=n.y*.5+.5;
    float shed=smoothstep(-239.,-228.,v.x);
    float row=lamps(v);
    float end_light=smoothstep(-102.,-56.,v.x);
    float cone=1./(1.+.062*sq(v.y-4.1));
    float side=.76+.24*smoothstep(.0,18.,24.6-abs(v.z));
    float warm=lamp_level();
    vec3 spill=sky_color()*(.139+up*.251+.063*end_light)*side;
    vec3 bounce=vec3(1.,.612,.312)*(.049+warm*.192)*(.251+row*1.968)*cone;
    bounce+=vec3(.14,.059,.022)*(.2+.8*warm)*smoothstep(8.,18.,v.y)*(1.-up);
    vec3 key=sun_color()*panes(v)*(.64+1.07*max(.0,dot(n,sun)));
    vec3 room=vec3(.027,.043,.076)*(.56+.58*up);
    float angle=1.-smoothstep(4.,13.14,v.y);
    float ridge=1.-smoothstep(.0,.206,edge((v.x+58.-v.z*.129)/14.375));
    return (room+spill*(1.-.281*angle*ridge)+bounce+key)*(.07+.93*shed);
}
vec3 hall_reflection(vec3 r){
    float field=smoothstep(.04,.62,r.y);
    float streak=1.-smoothstep(.002,.097,abs(r.y-.13));
    return sky_color()*(.102+.697*field)+vec3(.46,.29,.187)*(.28+.62*lamp_level())*(.156+streak);
}

