shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float wet;
uniform float night;
varying vec3 world_p;
varying vec3 world_n;
varying flat int material_id;

void vertex() {
    world_p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    world_n = MODEL_NORMAL_MATRIX * NORMAL;
    material_id = int(COLOR.a * 10. + .5);
}

void fragment() {
    vec3 n = normalize(world_n);
    vec3 normal = normalize(NORMAL);
    vec3 base = pow(max(COLOR.rgb, vec3(.001)), vec3(2.2));
    vec3 glow = vec3(.0);
    float metal = .0;
    float rough = .59;
    float rain = wet;
    float fine = 1. - smoothstep(13., 32., length(VERTEX));
    vec2 dx = dFdx(UV);
    vec2 dy = dFdy(UV);
    vec2 delta = max(abs(dx) + abs(dy), vec2(.0001));
    if (material_id == 1) {
        rough = .41;
        metal = .46;
    } else if (material_id == 2) {
        // Rolled aluminium, regular slits between laths. Suppress the
        // narrow grooves before their pitch falls below three pixels.
        float v = fract(UV.y / .049);
        float mask = 1. - smoothstep(.005, .017, delta.y);
        float seam = 1. - smoothstep(.0, .151, v);
        float ridge = sin(v * 6.2831853 - .94);
        float edge = min(UV.x, 1. - UV.x);
        base *= (.927 - .54 * seam * mask + .086 * ridge * mask)
                * (.61 + .39 * smoothstep(.0, .061, edge));
        normal = normalize(normal + VIEW_MATRIX[1].xyz * (.16 * ridge - .32 * seam) * mask);
        rough = .49;
        metal = .083;
    } else if (material_id == 3) {
        // Café curtains with a double woven hem and gathered folds.
        float fold = UV.x * 159.;
        float mask = 1. - smoothstep(.003, .015, delta.x);
        float hem = 1. - smoothstep(.003, .005 + delta.y, abs(UV.y - .058));
        float hem2 = 1. - smoothstep(.002, .004 + delta.y, abs(UV.y - .071));
        float drape = sin(fold) + .28 * sin(fold * 2. + .57);
        base *= (.71 + .183 * drape * mask - .18 * (hem + hem2) * fine)
                * (.68 + .32 * smoothstep(.0, .078, UV.y));
        vec3 side = vec3(n.z, .0, -n.x);
        normal = normalize(normal + mat3(VIEW_MATRIX) * side * cos(fold) * .32 * mask);
        rough = .9;
        rain = .0;
        glow = base * vec3(.29, .16, .08) * night;
    } else if (material_id == 5) {
        // Painted wood over the existing raised mouldings. A rubbed edge
        // around each field and lengthwise streaks break the flat colour.
        vec2 inset = min(UV, 1. - UV);
        float edge = min(inset.x, inset.y * 1.83);
        float bead = 1. - smoothstep(.004, .011 + delta.x, abs(edge - .058));
        float grain = sin(141. * UV.x + sin(UV.y * 3.2 + UV.x * 37.));
        base *= (.67 + .33 * smoothstep(.0, .104, edge))
                * (1. + (.063 * grain + .32 * bead) * fine);
        rough = .46;
    } else if (material_id == 4 || material_id >= 6) {
        base = textureGrad(atlas, UV, dx, dy).rgb;
        if (material_id == 4) {
            rough = .34;
            glow = base * vec3(.8, .61, .38) * night;
        } else if (material_id == 7) {
            rough = .4;
            metal = .31;
        } else {
            rough = .58;
        }
    }
    vec4 field = ffm_field(world_p + n * .43);
    AO = ffm_light(field, n);
    IRRADIANCE = ffm_irradiance(world_p + n * .571, n);
    AO_LIGHT_AFFECT = .4;
    ALBEDO = base * (1. - rain * .084);
    ROUGHNESS = rough * (1. - rain * .22);
    METALLIC = metal;
    EMISSION = glow;
    NORMAL = normal;
}
