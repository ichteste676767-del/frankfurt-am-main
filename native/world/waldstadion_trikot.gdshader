shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas: source_color, filter_linear_mipmap;
uniform sampler2D kit: source_color, filter_linear_mipmap_anisotropic;
uniform float flood;
void fragment(){
    vec3 c=texture(atlas,UV).rgb;
    if(UV.x<.33333&&UV.y<.5)c=texture(kit,UV*vec2(3.,2.)).rgb;
    ALBEDO=c;
    float top=max(.0,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
    EMISSION=c*vec3(.97,.98,1.)*(.034+.48*flood)*(.4+.9*top);
    ROUGHNESS=.72;
    NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
