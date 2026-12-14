shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

void vertex() {
    float size = length(MODEL_MATRIX[0].xyz);
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size,
        INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
    vec2 p = (UV - .5) * 2.;
    float r = length(p);
    float a = atan(p.y, p.x + .00001) + TIME * 39.;
    float ray = pow(max(0., cos(5. * a + .63 * sin(7. * a))), 8.);
    float ember = .48 + .19 * sin(3. * a) + .21 * cos(9. * a);
    float flame = max(0., 1. - r / (.15 + ember * .21 + ray * .61));
    float glow = pow(max(0., 1. - r), 3.);
    ALBEDO = vec3(1., .32, .045) * glow + vec3(6., 3.1, .6) * flame;
    ALPHA = min(1., glow + flame * 3.);
}
