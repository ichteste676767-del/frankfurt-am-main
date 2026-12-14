shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
#include "res://world/baum_wind.gdshaderinc"

uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D outlines : repeat_disable, filter_nearest;
uniform bool printed = false;
uniform float wetness = 0.;
varying vec3 world_p;
varying vec3 world_n;
varying flat vec3 patina;

void vertex() {
    if (printed) {
        vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
        float range_fade = 1. - smoothstep(16., 21., distance(CAMERA_POSITION_WORLD, p));
        VERTEX = mix(vec3(CUSTOM0.x, 0., CUSTOM0.y), VERTEX, range_fade);
        world_n = MODEL_NORMAL_MATRIX * NORMAL;
        patina = vec3(.0, wetness, COLOR.a);
    } else {
        vec3 root = MODEL_MATRIX[3].xyz;
        float size = length(MODEL_MATRIX[0].xz);
        float range_fade = 1. - smoothstep(11., 20., distance(CAMERA_POSITION_WORLD, root));
        vec4 shape = texelFetch(outlines, ivec2(int(UV.x+.5), int(INSTANCE_CUSTOM.x+.5)), 0);
        UV = shape.xy;
        vec2 st = shape.zw;
        float age = INSTANCE_CUSTOM.y;
        float damp = mix(INSTANCE_CUSTOM.z*.68, 1., wetness);
        float fold = INSTANCE_CUSTOM.w * (1.-.77*damp);
        // Der mittlere Kontaktpunkt bleibt stehen, die gewölbten Ränder
        // bewegen sich mit derselben Bö wie das Laub in den Kronen.
        float gust = max(.0, crown_wave(root.xz)-.764);
        float flick = gust * (1.-damp) * smoothstep(.5,.94,fold);
        float ridge = abs(st.x)*(.046+.237*fold) + st.y*st.y*(.15+.23*fold);
        float tip = max(.0,-st.y)*flick*(.47+.25*sin(TIME*6.37+root.z));
        VERTEX.xz = st*range_fade;
        VERTEX.y = (ridge+tip)*size*range_fade;
        vec2 slope = vec2(-sign(st.x)*(.046+.237*fold), -st.y*(.30+.46*fold));
        world_n = vec3(.0,1.,.0);
        world_n.xz = (MODEL_MATRIX[0].xz*slope.x + MODEL_MATRIX[2].xz*slope.y)/max(size,.001);
        patina = vec3(age,damp,INSTANCE_CUSTOM.x);
    }
    world_p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
    vec3 n = normalize(world_n);
    vec3 base = texture(atlas, UV, -.21).rgb;
    float damp = patina.y;
    float gloss;
    if (printed) {
        float coat = smoothstep(.3,1.,patina.z);
        base *= COLOR.rgb * (1.-damp*mix(.32,.08,coat));
        gloss = mix(.84,.47,coat) - damp*.24;
        SPECULAR = .154+.18*coat+.107*damp;
    } else {
        // Das Farbspiel kommt aus dem Foto. Die stärker verwitterten
        // Blätter bleiben heller an den Adern und fleckig an der Spreite.
        float age = patina.x;
        float dry = step(11.5,patina.z);
        float light = dot(base,vec3(.27,.64,.09));
        vec3 yellow = vec3(2.84,1.43,.235);
        vec3 rust = vec3(1.47,.61,.233);
        vec3 tint = mix(yellow,rust,smoothstep(.57,.98,age));
        vec3 autumn = light*tint;
        float faded = mix(smoothstep(.12,.67,age),.56,dry);
        base = mix(base,autumn,faded) * COLOR.rgb;
        base *= (.793+.292*fract(age*8.371))*(1.-damp*.334);
        gloss = .835-.372*damp;
        SPECULAR = .164+.142*damp;
    }
    AO = ffm_light(ffm_field(world_p + vec3(.0,.13,.0)),n);
    AO_LIGHT_AFFECT = .44;
    IRRADIANCE = ffm_irradiance(world_p + vec3(.0,.28,.0),n);
    ALBEDO = base;
    ROUGHNESS = gloss;
    NORMAL = mat3(VIEW_MATRIX)*n;
}
