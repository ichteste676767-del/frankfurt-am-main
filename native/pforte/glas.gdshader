shader_type spatial;
render_mode cull_disabled,depth_draw_never,specular_disabled;
uniform float daylight = 1.;
uniform sampler2D korn : filter_linear_mipmap,repeat_enable;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
    float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    vec2 dir=VIEW.xy+vec2(.5,.4);
    float haze=texture(korn,p.xy*.643).r;
    float bar=1.-smoothstep(.028,.145,abs(fract(4.*dir.x)-.5));
    vec3 sky=mix(vec3(.11,.136,.185),vec3(.36,.525,.647),daylight);
    ALBEDO=sky*(.36+.28*haze);
    ROUGHNESS=.138+.038*haze;
    METALLIC=.46;
    EMISSION=sky*(.111+rim*.512)+vec3(.32,.276,.161)*bar*smoothstep(.72,1.02,dir.y);
    ALPHA=.084+.412*rim+.059*haze;
}
