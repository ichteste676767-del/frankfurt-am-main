shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
varying vec2 flash;
void vertex() {
    flash=INSTANCE_CUSTOM.xy;
}
void fragment() {
    if(!FRONT_FACING) NORMAL=-NORMAL;
    ALBEDO=COLOR.rgb;
    ROUGHNESS=mix(.43,.11,flash.y);
    METALLIC=.32+.41*flash.y;
    float glint=pow(1.-abs(dot(NORMAL,VIEW)),4.)*flash.y;
    EMISSION=COLOR.rgb*flash.x+vec3(.29,.33,.38)*glint;
}
