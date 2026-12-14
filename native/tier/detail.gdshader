shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/innenlicht.gdshaderinc"

varying vec3 world_p;

void vertex() {
    world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 pigment = pow(COLOR.rgb, vec3(2.2));
    float brass = step(.8,COLOR.a);
    float fabric = step(.43,COLOR.a)*(1.-brass);
    float nose = step(.25,COLOR.a)*(1.-fabric)*(1.-brass);
    float whisper = step(.12,COLOR.a)*(1.-fabric)*(1.-brass)*(1.-nose);
    if (fabric>.5) {
        float motif = abs(fract(UV.x)-.5)*2.+abs(UV.y)*1.33;
        float aa = max(.057,fwidth(motif));
        float lines = 1.-smoothstep(.10,.10+aa,abs(motif-.74));
        float weave = .91+.09*sin(49.*UV.y)*cos(24.*UV.x);
        pigment = mix(pigment,vec3(.8,.87,.82),lines*.76/(1.+aa*3.))*weave;
    }
    IRRADIANCE = ffm_people(world_p,mat3(INV_VIEW_MATRIX)*n);
    ALBEDO = pigment;
    METALLIC = brass*.78;
    SPECULAR = .25+.24*nose+.3*brass;
    ROUGHNESS = .67-.36*brass-.29*nose-.10*whisper;
    EMISSION = (.049*whisper+.046*brass)*pigment;
}

