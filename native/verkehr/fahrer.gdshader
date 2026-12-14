shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
instance uniform float footwell;
instance uniform bool passenger = false;
instance uniform vec2 pilot;
instance uniform float crown;
void vertex() {
    // The seat height differs per cabin. Keep feet over the floor without
    // changing the seated height, torso or hands that rest on the wheel.
    if (passenger) {
        // Relax the front passenger's forearms onto the thighs. The atlas
        // also supplies the drivers, whose wheel reach must stay unchanged.
        float lap = smoothstep(.14,.43,VERTEX.z) * smoothstep(.04,.20,VERTEX.y) * (1.-smoothstep(.42,.60,VERTEX.y));
        VERTEX.y -= .178*lap;
        VERTEX.z -= .058*lap;
    } else if(crown>.1 && VERTEX.y>crown-.43) {
        // The six seated scans have different heights. Keep the driver's
        // hands on the rim while the head looks into the bend.
        float neck=smoothstep(crown-.40,crown-.19,VERTEX.y);
        float gaze=-pilot.x*neck;
        mat2 turn=mat2(vec2(cos(gaze),sin(gaze)),vec2(-sin(gaze),cos(gaze)));
        VERTEX.xz=turn*VERTEX.xz;
        NORMAL.xz=turn*NORMAL.xz;
        VERTEX.z+=.68*neck*pilot.y;
    }
    VERTEX.y=max(VERTEX.y,footwell);
}
void fragment() {
    vec4 colour=texture(atlas,UV);
    if(colour.a<.43) discard;
    if(!FRONT_FACING) NORMAL=-NORMAL;
    ALBEDO=colour.rgb*vec3(.84,.80,.76);
    ROUGHNESS=.82;
    AO=.76;
}
