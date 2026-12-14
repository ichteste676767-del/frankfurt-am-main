shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stain_map : filter_linear_mipmap, repeat_enable;
uniform float wetness : hint_range(0.0,1.0);
uniform bool is_grate;
varying vec3 world;
varying float seed;

void vertex() {
    world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    seed=INSTANCE_CUSTOM.x;
}

void fragment() {
    vec2 p=world.xz;
    vec3 n=texture(grain_map,p/2.49).rgb;
    float stain=texture(stain_map,p/1.15).b;
    float grit=clamp(0.66+n.b*0.47+seed*0.21,0.57,1.21);
    float rust=clamp(0.74*stain+seed*0.21,0.0,1.0);
    float polished=0.0;
    float hole=0.0;
    float stone=0.0;
    if(is_grate) {
        hole=1.0-smoothstep(0.010,0.013,world.y);
        polished=1.0-hole;
    } else {
        vec2 st=UV*19.7;
        st.x+=0.5*mod(floor(st.y),2.0);
        float radius=length(UV);
        float aa=clamp(fwidth(radius)*0.55,0.0007,0.055);
        vec2 r=abs(fract(st)-0.5);
        float pattern=1.0-smoothstep(0.235,0.32+aa*7.0,max(r.x,r.y*1.63));
        float reveal=1.0-smoothstep(0.004,0.018,aa);
        polished=pattern*reveal*smoothstep(0.055,0.064,radius)*(1.0-smoothstep(0.24,0.266,radius));
        polished=max(polished,1.0-smoothstep(0.003,0.006+aa,abs(radius-0.288)));
        polished=max(polished,1.0-smoothstep(0.026,0.031+aa,radius));
        hole=1.0-smoothstep(0.003,0.008+aa,abs(radius-0.309));
        hole=max(hole,1.0-smoothstep(0.001,0.004+aa,abs(radius-0.264)));
        vec2 bolt=abs(UV)-vec2(0.201,0.201);
        hole=max(hole,1.0-smoothstep(0.007,0.012+aa,length(bolt)));
        stone=smoothstep(0.314,0.322,radius);
    }
    vec3 iron=mix(vec3(0.058,0.054,0.048),vec3(0.147,0.067,0.025),rust);
    iron+=polished*vec3(0.083,0.077,0.069);
    ALBEDO=mix(iron,vec3(0.18,0.17,0.15),stone)*grit*(1.0-0.92*hole)*(1.0-0.24*wetness);
    METALLIC=(1.0-stone)*0.64*(1.0-rust);
    ROUGHNESS=clamp(0.66+0.14*stone-0.25*polished-0.24*wetness+0.19*hole,0.12,0.95);
    vec3 bump=vec3(n.x-0.5,0.0,0.5-n.y);
    NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(bump,0.0)).xyz*0.72);
    AO=1.0-hole*0.88;
    AO_LIGHT_AFFECT=0.64;
}
