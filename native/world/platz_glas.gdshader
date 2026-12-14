shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap;
uniform float lamps;
uniform float wet;
varying vec3 world_pos;
varying vec3 world_n;
varying float strength;
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
    strength=CUSTOM0.b;
}
void fragment(){
    vec3 n=normalize(world_n);
    vec3 v=normalize(world_pos-CAMERA_POSITION_WORLD);
    float angle=pow(1.-abs(dot(n,v)),3.);
    vec2 st=abs(n.y)>.72?world_pos.xz:vec2(dot(world_pos.xz,vec2(n.z,-n.x)),world_pos.y);
    vec3 wipe=texture(patina,st*.75).rgb;
    float dirt=wipe.r-.39;
    vec3 ray=reflect(v,n);
    float sky=smoothstep(.025,.43,ray.y);
    vec3 c=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
    ALBEDO=c*(.35+.30*sky+dirt*.1);
    EMISSION=c*(.055+.26*sky)*(1.-.88*lamps);
    METALLIC=.255;
    SPECULAR=.715;
    ROUGHNESS=clamp(.104+.12*dirt-.05*wet,.055,.23);
    ALPHA=clamp(strength+.27*angle+.1*sky+.116*dirt,.14,.81);
}
