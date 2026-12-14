shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
varying vec3 local;
void vertex() { local=VERTEX; }

void fragment() {
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    float cloth=1.-step(.5,COLOR.a);
    float bright=step(.93,COLOR.a);
    float closeup=1.-smoothstep(2.,6.,length(VERTEX));
    vec2 weave=vec2(local.x+local.z,local.y)*1520.;
    float yarn=sin(weave.x)*sin(weave.y);
    float fold=sin(local.z*55.+local.y*13.)*sin(local.y*46.-local.x*8.);
    ALBEDO=COLOR.rgb*(1.+cloth*(fold*.042+yarn*.09*closeup));
    ROUGHNESS=mix(.63,.78,cloth)-bright*.31;
    SPECULAR=.31+bright*.15;
    IRRADIANCE=ffm_irradiance(p,n);
    EMISSION=COLOR.rgb*bright*(.07+.19*pow(max(0.,dot(NORMAL,VIEW)),6.));
}
