shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

instance uniform vec3 dye : source_color = vec3(1.);
varying vec3 local;
void vertex() {
    local = VERTEX;
}

void fragment() {
    // Coloured ABS, leather, printed paper, brushed metal and rubber in
    // the same surface. Distances are physical, so the grain can fade out.
    vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
    vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
    float close = 1. - smoothstep(.0012, .005, length(fwidth(local)));
    float grain = close * sin(local.x*1344. + local.z*885.) * sin(local.y*1380. + local.x*734.);
    ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.), dye, UV.x) * (1. + grain*.12);
    ROUGHNESS = UV.y + grain*.055;
    METALLIC = .65 * (1. - smoothstep(.29, .38, UV.y));
    NORMAL = n;
    IRRADIANCE = ffm_people(p, mat3(INV_VIEW_MATRIX) * n);
}
