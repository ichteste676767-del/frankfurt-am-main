shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
#include "res://wohnung/spiegel.gdshaderinc"
uniform bool crystal=false;
float salt(vec2 p){
    vec3 h=fract(vec3(p.xyx)*vec3(.1373,.1711,.11369));
    h+=dot(h,h.yzx+19.19);
    return fract((h.x+h.y)*h.z);
}
// Each streak lives on a pane. A slow pin-and-release slide leaves a
// thinning trace, while a second field of stationary beads catches light.
vec3 trails(vec2 coord,float t){
    vec2 grid=coord*vec2(15.,1.13);
    float x=floor(grid.x);
    float phase=salt(vec2(x,17.1));
    float cycle=t*(.251+.275*phase)+phase*1.67;
    grid.y-=cycle-.072*sin(cycle*6.2831853);
    vec2 id=floor(grid);
    float a=salt(id),b=salt(id+7.);
    vec2 d=fract(grid)-vec2(.21+a*.58,.64);
    d.x+=.037*sin(coord.y*13.+a*7.)+.013*cos(coord.y*43.+a);
    float live=smoothstep(.18,.37,b)*smoothstep(.0,.32,rain);
    float droplet=length(d*vec2(1.,8.));
    float head=(1.-smoothstep(.052,.098,droplet))*live;
    float tail=(1.-smoothstep(.004,.032,abs(d.x)))*smoothstep(-.57,-.061,d.y)*(1.-step(.0,d.y))*live;
    return vec3(head,tail,head*smoothstep(-.003,.009,-d.y));
}
void fragment(){
    vec3 n=normalize(axis);
    float fres=pow(1.-clamp(abs(dot(n,normalize(eye-point))),.0,1.),3.);
    vec3 reflected=interior(n,crystal?.108:.153);
    float visible=clamp(dot(reflected,vec3(.272,.625,.102)),.0,1.);
    float bead=.0,highlight=.0;
    if(!crystal&&rain>.001){
        float close=1.-smoothstep(3.,11.,length(point-eye));
        vec2 st=UV+vec2(floor(15.*atan(n.x,n.z))*.718,0.);
        vec3 flow=trails(st,TIME);
        vec2 uv=st*53.;
        vec2 cell=floor(uv);
        float hold=salt(cell);
        vec2 d=fract(uv)-vec2(.18+.64*hold,.23+.56*salt(cell+23.4));
        float drop=(1.-smoothstep(.047,.154,length(d)))*step(.38,hold);
        bead=(flow.r*.77+flow.g*.28+drop*.68)*close*rain;
        highlight=(flow.b+drop*smoothstep(-.04,.081,-d.y))*close*rain;
    }
    float tint=crystal?.175:.042;
    vec3 cool=vec3(.066,.133,.154)*(.22+.78*daylight);
    ALPHA=clamp(tint+.19*fres+.324*visible+.466*bead,.024,.72);
    ALBEDO=reflected*(.58+.18*fres)+cool*(.29+fres)+vec3(.65,.78,.85)*highlight;
}
