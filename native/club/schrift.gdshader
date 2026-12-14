shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Light passing through a printed lacquered panel. The dark enamel remains
// opaque even at night. No white emission term behind the entire artwork.
uniform sampler2D print_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gain=1.;
void fragment(){
    vec3 ink=texture(print_map,UV).rgb;
    float bright=max(ink.r,max(ink.g,ink.b));
    float light=smoothstep(.011,.64,bright);
    ALBEDO=ink*mix(.58,.14,light);
    ROUGHNESS=.53;
    SPECULAR=.13;
    EMISSION=ink*gain*mix(.22,1.,light);
}
