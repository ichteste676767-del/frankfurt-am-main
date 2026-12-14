shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint:source_color;
uniform float angle=0.;
uniform float level=1.;
uniform float ripple=0.;

void vertex() {
    // Decrease the liquid volume as the rim tips towards the mouth.
    // The top ring shears in the glass frame, remaining horizontal outside.
    float h = clamp((VERTEX.y + .048) / .084, 0., 1.);
    float spill = clamp(angle*angle*.009, 0., .013);
    VERTEX.y = -.048 + h * (.084 * level - spill - VERTEX.z *
               (tan(angle) + .13 * ripple));
    if (NORMAL.y > .8) {
        NORMAL = normalize(vec3(0.,1.,tan(angle) + .13 * ripple));
    }
}
void fragment() {
    float edge=pow(1.-abs(dot(NORMAL,VIEW)),2.3);
    ALBEDO=tint*(.61+.28*UV.y)+.08*edge;
    EMISSION=tint*(.089+.13*edge);
    ROUGHNESS=.154;
    SPECULAR=.67;
}
