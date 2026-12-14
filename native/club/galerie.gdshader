shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D prints : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
void fragment(){
    vec3 ink=texture(prints,UV).rgb;
    vec2 sheet=fract(UV*vec2(4.,3.));
    vec2 offset=sheet-vec2(.5,.05);
    float lamp=1./(1.+dot(offset,offset)*2.6);
    ALBEDO=ink*.53;
    EMISSION=ink*(vec3(.39,.385,.41)+vec3(.56,.46,.32)*lamp);
    ROUGHNESS=.49;
    SPECULAR=.085;
}
