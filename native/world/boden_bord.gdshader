shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D mineral : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D chips : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stain_map : filter_linear_mipmap, repeat_enable;
uniform float wetness : hint_range(0.0,1.0);
varying vec3 world;
varying vec2 block;

void vertex() {
    world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    block=INSTANCE_CUSTOM.xz;
}

void fragment() {
    float gutter=step(0.9,UV.y);
    float occlusion=fract(UV.y)*2.0;
    vec2 p=world.xz+world.y*vec2(0.62,0.93);
    vec3 grain=texture(mineral,p/2.63).rgb;
    vec2 facets=texture(chips,p/4.83).rg-0.5;
    float stains=texture(stain_map,p/2.23).b;
    float count=mix(1.0,4.0,gutter);
    float run=UV.x*count+facets.x*0.017;
    float edge=abs(fract(run+0.5)-0.5)/count;
    float aa=clamp(fwidth(UV.x)*0.46,0.001,0.071);
    float joint=(1.0-smoothstep(0.001,0.007+aa,edge))*min(1.0,0.013/aa);
    vec3 granite=mix(grain,vec3(grain.g),0.65)*vec3(1.0,1.018,1.05);
    float film=wetness*(0.62+0.38*gutter);
    granite*=mix(0.75,1.22,block.x)*mix(1.07,0.55,gutter);
    granite*=occlusion*(1.0-0.57*joint)*(1.0-stains*0.46)*(1.0-film*0.33);
    vec3 bump=vec3(facets.x,facets.x*0.29+facets.y*0.44,-facets.y);
    NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(bump,0.0)).xyz*(0.84-0.39*film));
    ALBEDO=granite;
    SPECULAR=0.43;
    ROUGHNESS=clamp(0.65+0.16*stains+0.19*joint-0.46*film,0.18,0.94);
    AO=min(1.0,occlusion)*(1.0-0.42*joint);
    AO_LIGHT_AFFECT=0.23;
}
