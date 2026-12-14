shader_type spatial;
#include "res://fx/innenlicht.gdshaderinc"

varying vec4 light_field;
varying vec3 local;
void vertex() {
    vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    light_field=ffm_people((MODEL_MATRIX*vec4(VERTEX,1.)).xyz,n);
    local=VERTEX;
}
void fragment() {
    // Canvas body, webbing, steel toggles and reflective transfer print.
    vec3 albedo=COLOR.rgb;
    float weave=sin(local.x*1256.+local.y*2021.)*sin(local.z*1325.-local.y*767.);
    float closeup=1.-smoothstep(.0012,.004,length(fwidth(local)));
    ALBEDO=albedo*(1.+.07*weave*closeup);
    METALLIC=UV.y;
    ROUGHNESS=mix(.72,.26,UV.y);
    EMISSION=albedo*(.035+UV.x*.34);
    IRRADIANCE=light_field;
}
