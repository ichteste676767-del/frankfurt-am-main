shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rain : hint_range(0.,1.);

void fragment(){
    vec3 chips=texture(gravel,UV).rgb;
    float soil=texture(gravel,UV.yx*.37+vec2(.45,.17)).g;
    float fade=COLOR.a;
    float grit=clamp(2.77*chips.g+.73*soil-.13,.0,1.25);
    ALBEDO=COLOR.rgb*(.133+chips*.62)*(.74+.52*soil)*(1.-rain*.31);
    ALPHA=clamp(fade+1.86*fade*(1.-fade)*(.44-grit),0.,1.);
    ROUGHNESS=.946-rain*.22;
    SPECULAR=.082+.076*rain;
}
