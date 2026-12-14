shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool fibres = false;
instance uniform float wetness = .0;
varying vec3 world_p;
varying float height;
varying vec3 coat_n;

void vertex() {
    world_p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    height = VERTEX.y;
    coat_n = MODELVIEW_NORMAL_MATRIX*NORMAL;
    if (fibres) {
        // At a distance the strand colour converges to the underlying coat.
        // Pull the tips inside before the short-range draw is culled.
        float d = smoothstep(2.2, 4.1, distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD));
        VERTEX -= NORMAL * (.013*d+.00081*wetness);
    }
}

void fragment() {
    vec3 n = normalize(coat_n);
    vec3 world_n = mat3(INV_VIEW_MATRIX)*n;
    vec3 fur = texture(coat, UV, -.31).rgb;
    if (fibres) {
        fur *= mix(.49,1.55,COLOR.r*COLOR.r);
    }
    float edge = 1.-clamp(dot(n,VIEW),0.,1.);
    float velvet = edge*edge*edge;
    float ground = smoothstep(.001,.074,height);
    float damp = wetness*(.38+.62*smoothstep(-.4,.74,world_n.y))*(.61+.39*(1.-ground));
    ALBEDO = fur*(.64+.36*ground)*(1.-.19*damp)+vec3(.039,.032,.024)*velvet;
    IRRADIANCE = ffm_people(world_p,world_n);
    // Keep an edge on dark stripes in the gaps between lamp probes.
    float night = 1.-smoothstep(.025,.25,ffm_direct.r);
    EMISSION = night*ground*(fur*.023+velvet*vec3(.0051,.0059,.0072));
    AO = (.71+.29*ground)*mix(.54,1.,ffm_light(ffm_field(world_p),world_n));
    AO_LIGHT_AFFECT = .23;
    ROUGHNESS = .78-.27*damp;
    SPECULAR = .215+.115*damp;
    RIM = .107;
    RIM_TINT = .71;
    NORMAL = n;
}

