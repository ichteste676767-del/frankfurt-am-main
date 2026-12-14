shader_type spatial;
render_mode cull_disabled;
#include "res://genuss/fenster.gdshaderinc"
uniform float slope=0.;
uniform float clock=0.;
uniform float flow=0.;
varying vec3 neck;
void vertex(){
    // The inside of the neck is open down to the shoulders at 149 mm.
    float spill=smoothstep(.22,1.66,slope);
    float head=mix(.162,.197,spill);
    float y=head-(VERTEX.x+.0304)*slope;
    float wave=.00069*flow*sin(clock*37.+VERTEX.z*226.);
    VERTEX.y=max(.145,min(.197,y+wave));
    neck=VERTEX;
    NORMAL=normalize(vec3(slope,1.,.0));
}
void fragment(){
    float rim=length(neck.xz);
    if(neck.y<.151||rim>.0312)discard;
    float meniscus=smoothstep(.026,.0312,rim);
    vec3 shine=glazing(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    vec3 honey=mix(vec3(.107,.027,.001),vec3(.58,.26,.026),smoothstep(.15,.193,neck.y));
    ALBEDO=honey;
    EMISSION=honey*(.075+.27*flow)+shine*(.158+meniscus*.31);
    ROUGHNESS=.171;
}
