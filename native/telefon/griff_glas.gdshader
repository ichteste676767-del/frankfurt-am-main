shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The rim, glass, lenses and controls share one draw. UV2 carries the
// surface finish. UV is in portrait orientation on the display.
uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform float wake = 0.0;
uniform float open = 1.0;
varying float height;

void vertex() {
    height = VERTEX.y;
}

void fragment() {
    // Only the part above the pocket is exposed during the draw.
    if (height < .080 - .161 * open) discard;
    ALBEDO = COLOR.rgb;
    ROUGHNESS = UV2.x;
    METALLIC = max(0.0,UV2.y);
    if (UV2.y < -.5) {
        EMISSION = texture(artwork, UV).rgb * wake;
        SPECULAR = .135;
        ROUGHNESS += .09 + .10 * (1.-max(dot(NORMAL,VIEW),0.));
    }
}
