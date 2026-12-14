shader_type spatial;
render_mode depth_draw_never,cull_back,specular_schlick_ggx;
#include "res://genuss/fenster.gdshaderinc"
uniform float amount=0.;
uniform vec3 up_axis=vec3(0.,1.,0.);
uniform float level=.0;
varying vec3 local;
void vertex() {local=VERTEX;}
void fragment() {
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.3);
    vec3 r=glazing(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    vec3 edge=glazing(mat3(INV_VIEW_MATRIX)*(-reflect(-VIEW,NORMAL)));
    float thick=1.-smoothstep(.002,.013,min(.134-local.y,local.y));
    float facet=step(.02,abs(NORMAL.y));
    vec3 ice=vec3(.17,.254,.293);
    float depth=dot(local-vec3(0.,.0102,0.),up_axis)-level;
    float wet=(1.-smoothstep(-.001,.001,depth))*step(.003,amount);
    float waterline=(1.-smoothstep(.00022,.0016,abs(depth)))*step(.003,amount);
    vec3 beer=mix(ice,vec3(.336,.122,.009),wet*.91);
    float shine=max(max(r.r,r.b),edge.r*.58);
    ALBEDO=beer;
    ROUGHNESS=.105;
    SPECULAR=.74;
    EMISSION=(r+edge*.49)*(.39+.47*rim+.28*thick)*(1.-wet*.28)+beer*.067;
    EMISSION+=vec3(.89,.59,.19)*waterline*.34;
    ALPHA=clamp(.043+.41*rim+.185*thick+.236*shine+facet*.019+waterline*.22,.043,.86);
}
