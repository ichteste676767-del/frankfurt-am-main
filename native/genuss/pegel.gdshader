shader_type spatial;
render_mode cull_back,depth_draw_never,specular_schlick_ggx;
#include "res://genuss/fenster.gdshaderinc"
uniform float clock=0.;
uniform float level=.06;
uniform float agitation=.0;
uniform float hot=.0;
uniform bool coffee=false;
uniform vec3 up_axis=vec3(0.,1.,0.);
varying vec3 local;
varying vec3 depth_info;
void vertex() {
    float base=.0102;
    float r=coffee?.0278:.0312;
    float taper=coffee?.122:.056;
    float h=coffee?.0542:.123;
    vec3 p=VERTEX;
    bool top=COLOR.r>.9;
    float slope=dot(p.xz,up_axis.xz);
    float y=(level-r*slope)/max(.034,up_axis.y+taper*slope);
    float height=clamp(y,.00005,h);
    float ring=length(p.xz);
    float ripples=sin(ring*23.-clock*29.)*agitation*.00082*(1.-ring*ring);
    float meniscus=smoothstep(.81,1.,ring)*.00074;
    float yy=p.y>.5?height+ripples+meniscus:.0;
    VERTEX=vec3(p.x*(r+taper*yy),base+yy,p.z*(r+taper*yy));
    if(top)NORMAL=normalize(up_axis+vec3(p.x,.0,p.z)*(.12*agitation*sin(ring*21.-clock*29.)-.16*smoothstep(.91,1.,ring)));
    local=VERTEX;
    depth_info=vec3(y,ring,top?1.:0.);
}
void fragment() {
    if(depth_info.x<.00014) discard;
    vec2 uv=local.xz;
    float t=clock;
    float edge=smoothstep(.88,.993,depth_info.y);
    float top=step(.6,depth_info.z);
    vec3 sun=glazing(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    if(coffee) {
        float swirl=length(uv)*136.+t*(.09+.22*agitation);
        vec2 st=uv*217.+vec2(sin(swirl),cos(swirl))*.57;
        float foam=grain(st)*.62+grain(st*2.9)*.26+grain(uv*1150.)*.12;
        float film=clamp(.27+.77*hot+edge*.48,.18,1.);
        float dark=1.-smoothstep(.091,.39,foam+edge*.31);
        vec3 caramel=mix(vec3(.216,.056,.008),vec3(.96,.54,.161),foam);
        vec3 crema=mix(caramel,vec3(.98,.73,.302),edge*.49);
        ALBEDO=mix(vec3(.052,.009,.002),crema,top*film*(1.-dark));
        EMISSION=ALBEDO*(.087+.088*lamps)+sun*.116;
        ROUGHNESS=.175+top*film*.125;
        ALPHA=1.;
    } else {
        vec2 coord=vec2(atan(local.x,local.z)*.034,local.y);
        vec2 bubble=coord*173.;
        bubble.y-=t*(2.3+hash21(vec2(floor(bubble.x),2.))*3.1);
        float air=1.-smoothstep(.053,.108,length(fract(bubble)-.5));
        air*=step(.64,hash21(floor(bubble)))*(1.-top);
        // Short rays at the rim take less colour than rays through the
        // centre. Let the moving fingers show through the clear cider.
        float path=clamp(dot(NORMAL,VIEW),0.,1.);
        vec3 amber=mix(vec3(.34,.094,.004),vec3(.68,.333,.032),.30+.19*top+.19*edge+.19*(1.-path));
        float scatter=.74+.25*pow(abs(sin(coord.x*431.+local.y*39.)),2.);
        float gloss=.13+.87*pow(1.-max(.0,dot(VIEW,NORMAL)),1.44);
        ALBEDO=mix(amber*scatter,vec3(.83,.68,.39),air*.69);
        EMISSION=ALBEDO*(.22*daylight+.179*lamps+.037)+sun*gloss*.43+air*.27;
        ROUGHNESS=.109;
        ALPHA=clamp(.69+.19*path+.15*air+.172*top,.0,.96);
    }
}
