shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D pattern : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform float limit = 205.;
uniform float wetness = .0;
uniform float daylight = 1.;
varying flat vec4 style;
varying vec3 world_p;
varying float fade;

void vertex() {
    style = INSTANCE_CUSTOM;
    vec3 centre = MODEL_MATRIX[3].xyz;
    fade = 1.-smoothstep(limit*.61,limit,distance(CAMERA_POSITION_WORLD,centre));
    // Erst die subpixelbreiten Striche verschmälern. Im letzten Drittel
    // reichen sie allmählich bis an die Auflösungsgrenze heran.
    VERTEX.z *= fade;
    world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
    vec2 p = world_p.xz;
    vec3 n = texture(grain,p/3.46).rgb;
    float grit = texture(patina,p.yx/1.76).b;
    vec3 age = texture(patina,p/4.29).rgb;
    vec2 edge = min(UV,1.-UV)*style.zw;
    float margin = 1.-smoothstep(.0,.034,min(edge.x,edge.y));
    float stamp = 1.;
    if (style.x>.5) {
        float tile = style.x-1.;
        vec2 st = (vec2(mod(tile,4.),floor(tile*.25))+vec2(UV.y,1.-UV.x))*.25;
        stamp = texture(pattern,st,-.18).r;
        margin = max(margin,1.-smoothstep(.56,.97,stamp));
    }
    // Kantenabbrüche nur aus der Nähe. Die alternde Farbe behält in der
    // Ferne eine gleichmäßige Silhouette, ohne zeitliches Dithering.
    float close = 1.-smoothstep(13.,47.,length(VERTEX));
    float damage = .54*grit+.50*age.b+.92*abs(n.r-.5)+.086*age.g;
    damage += close*(margin*(.116+.26*age.r)+.104*style.y);
    if(stamp<.46 || damage*close>.594 || min(edge.x,edge.y)<.0074*close*damage) discard;
    vec3 normal_world = normalize(vec3(n.r-.5,.505+.39*wetness,.5-n.g));
    vec3 binder = vec3(.638,.608,.537)*(.82+.21*style.y);
    float body = mix(.36,1.,fade)*mix(.48,1.,smoothstep(.45,1.,stamp));
    ALBEDO = binder*(1.-damage*.74)*(1.-wetness*.24)*body;
    NORMAL = mat3(VIEW_MATRIX)*normal_world;
    ROUGHNESS = clamp(.52+.28*damage-.31*wetness,.216,.88);
    SPECULAR = .385+.056*(1.-daylight);
    AO = ffm_light(ffm_field(world_p+vec3(.0,.11,.0)),normal_world);
    AO_LIGHT_AFFECT = .37;
    IRRADIANCE = ffm_irradiance(world_p+vec3(.0,.16,.0),normal_world);
}
